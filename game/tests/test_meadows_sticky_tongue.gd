extends SceneTree
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Runtime=preload("res://scripts/meadows/meadow_module_runtime.gd")
const ABILITY:="STICKY_TONGUE"
var w:Node
var host:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func place(b:Node,p:Vector2):
	b.position=p
	b.motion.reset_on_surface(p,0.0)
	b.velocity=Vector2.ZERO
	b._impulse_velocity=Vector2.ZERO
	b.direction=Vector2.ZERO
	b._sync_projection()
func press_g(at:Vector2):
	var vp:Viewport=w.get_viewport()
	var move:=InputEventMouseMotion.new()
	move.position=at
	vp.push_input(move,true)
	var key:=InputEventKey.new()
	key.physical_keycode=KEY_G
	key.pressed=true
	vp.push_input(key,true)
	key.pressed=false
	vp.push_input(key,true)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	if OS.get_environment("LUNA_TONGUE_HOST")=="1":
		host=Session.instantiate()
		host.profile_path="user://tongue_%d.json"%OS.get_process_id()
		host.display_path="user://tongue_display_%d.cfg"%OS.get_process_id()
		root.add_child(host)
		current_scene=host
		await frames(10)
		w=host.world
	else:
		w=Entry.instantiate()
		w.qa_turtle_enabled=true
		w.profile_path="user://tongue_%d.json"%OS.get_process_id()
		root.add_child(w)
	await frames(6)
	var actor=w.actor
	var fox=w._fox
	var turtle=w._turtle
	var bank=w.utility_artifacts.module_bank
	var stamp=w.utility_artifacts.reality_stamp
	var active=w.module_runtime.directed
	var contacts:Array=[]
	active.landed.connect(func(ability,source,target):contacts.append([ability,source,target]))
	w.cam.position_smoothing_enabled=false
	fox.set_parameter("behavior_mode","IDLE")
	turtle.set_parameter("behavior_mode","IDLE")
	place(actor,Vector2(490,410))
	place(fox,Vector2(620,450))
	place(turtle,Vector2(870,450))
	var item=w.create_meadow_consumable("TONGUE_TEST_ITEM","DONUT",Vector2(750,450),0.0)
	assert(is_instance_valid(item))
	await frames(4)
	assert(Runtime.supports(ABILITY) and not active.request(fox,ABILITY,item))
	assert(turtle.record.set_component("ABILITY_SET",{"instances":{"TONGUE_TOKEN":{"ability_id":ABILITY,"enabled":true,"protected":false}}}))
	assert(bank.move_instance(actor.entity_id,turtle.entity_id,"TONGUE_TOKEN",true))
	assert(bank.move_instance(actor.entity_id,fox.entity_id,"TONGUE_TOKEN",false))
	assert(fox.uses_module(ABILITY) and not turtle.uses_module(ABILITY))
	# One continuous physical movement of the existing item, no inventory clone.
	var old:Vector2=item.position
	assert(active.request(fox,ABILITY,item) and not active.request(fox,ABILITY,item))
	assert(not w._profile_quiet())
	await frames(roundi(hz*.75))
	assert(contacts.size()==1 and contacts[0]==[ABILITY,fox.entity_id,item.entity_id])
	print("FOX ITEM pull distance ",old.distance_to(item.position))
	assert(old.x-item.position.x>28.0 and item==w.entities.get_entity(item.entity_id) and not item.stowed)
	assert(not active.busy() and not fox.has_meta(&"module_aim"))
	# Give the very same module to a different creature. No skin swap.
	assert(bank.move_instance(actor.entity_id,fox.entity_id,"TONGUE_TOKEN",true))
	assert(bank.move_instance(actor.entity_id,turtle.entity_id,"TONGUE_TOKEN",false))
	place(turtle,Vector2(760,450))
	place(fox,Vector2(635,450))
	place(item,Vector2(520,510))
	await frames(3)
	var health:int=fox.get_parameter("health")
	var start:Vector2=fox.position
	assert(active.request(turtle,ABILITY,fox))
	await frames(roundi(hz*.75))
	assert(contacts.size()==2 and fox.get_parameter("health")<health and health-fox.get_parameter("health")<=4)
	assert(fox.position.x-start.x>15.0 and not fox.stowed)
	assert(bank.move_instance(actor.entity_id,turtle.entity_id,"TONGUE_TOKEN",true))
	# Ordinary G has no hidden global attack. Only actual stamped body.
	place(actor,Vector2(550,444))
	place(fox,Vector2(685,444))
	place(turtle,Vector2(860,470))
	await frames(4)
	press_g(w._hack_pick_rect(fox).get_center())
	assert(not active.busy())
	assert(w.hud.activate_tool("stamp") and stamp.load_template("TONGUE_TOKEN"))
	var self_at:Vector2=w._hack_pick_rect(actor).get_center()
	w._aim_pointer=self_at
	assert(stamp.start_self_hold(self_at) and stamp.step_self_hold(stamp.SELF_HOLD+.1))
	assert(actor.uses_module(ABILITY) and actor.record.get_component("ABILITY_SET").is_empty())
	assert(w.hud.activate_tool("wand"),"Ability is independent of held tool")
	# Real solid wall prevents reaching target, even on a direct API call.
	var wall:Dictionary={"bounds":Rect2(610,420,12,70),"height":130.0,"layer":1}
	w._walls.append(wall)
	assert(not active.request(actor,ABILITY,fox))
	w._walls.erase(wall)
	var old_scope:String=fox.location_id
	fox.location_id="ET_OTHER"
	assert(not active.request(actor,ABILITY,fox))
	fox.location_id=old_scope
	place(fox,Vector2(685,444))
	await frames(3)
	var expected:int=contacts.size()
	var screen:Vector2=w._hack_pick_rect(fox).get_center()
	press_g(screen)
	assert(active.busy(),"Physical G input must activate self-stamped property")
	var age:float=active.actions[actor.entity_id].age
	assert(w.world_clock.set_pace_scale(0.0))
	await frames(roundi(hz*.25))
	assert(absf(active.actions[actor.entity_id].age-age)<.04 and contacts.size()==expected)
	assert(w.world_clock.set_pace_scale(1.0))
	await frames(roundi(hz*.2))
	assert(contacts.size()==expected+1 and actor.has_meta(&"module_aim"))
	var art:Sprite2D=w._visual_for_target(actor.entity_id)
	var pin:Vector2=active.mouth_pin(actor)
	assert(art.get_rect().has_point(art.to_local(pin)))
	# Socket metadata is data-only: no new textures or bespoke animation.
	var sockets=preload("res://scripts/meadows/meadow_ability_sockets.gd")
	var bounds:Rect2=sockets.visible_bounds(art)
	art.set_meta(&"ability_sockets",{"mouth":Vector2(.23,.41)})
	var expected_uv:=Vector2(.77 if art.flip_h else .23,.59 if art.flip_v else .41)
	assert(active.mouth_pin(actor).distance_to(art.to_global(bounds.position+bounds.size*expected_uv))<.01)
	art.remove_meta(&"ability_sockets")
	await frames(roundi(hz*.6))
	assert(not active.busy() and w._profile_quiet())
	# Losing the stamp during windup cancels the real action before its hit.
	place(actor,Vector2(550,444))
	place(fox,Vector2(685,444))
	await frames(3)
	press_g(w._hack_pick_rect(fox).get_center())
	assert(active.busy())
	stamp.tick(95.0)
	await frames(4)
	assert(not active.busy() and contacts.size()==expected+1 and not actor.has_meta(&"module_aim"))
	assert(stamp.unload_template() and bank.amount(actor.entity_id,ABILITY)==1)
	# No permanently installed human property or fabricated token.
	assert(not actor.uses_module(ABILITY) and actor.record.get_component("ABILITY_SET").is_empty())
	# Combining active and defensive properties uses the same hostile-hit law.
	assert(bank.move_instance(actor.entity_id,fox.entity_id,"TONGUE_TOKEN",false))
	assert(turtle.record.set_component("ABILITY_SET",{"instances":{"TONGUE_DEFENSE":{"ability_id":"PARALYSIS","enabled":true,"protected":false}}}))
	place(fox,Vector2(620,450))
	place(turtle,Vector2(735,450))
	await frames(3)
	var before_defense:int=contacts.size()
	assert(active.request(fox,ABILITY,turtle))
	await frames(roundi(hz*.3))
	assert(contacts.size()==before_defense+1 and fox.paralysis_remaining>0.0 and not active.busy())
	assert(bank.move_instance(actor.entity_id,fox.entity_id,"TONGUE_TOKEN",true))
	assert(w.save_meadow_profile())
	print("MEADOWS STICKY TONGUE OK universal fox/turtle/Luna, real G input, physical target pull, nonlethal attack, freeze and exact token ",root.size," @",hz)
	if is_instance_valid(host):host.queue_free()
	else:w.queue_free()
	await process_frame
	quit(0)
