extends SceneTree
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Runtime=preload("res://scripts/meadows/meadow_module_runtime.gd")
const FIRE:="FIRE_BREATH"
const BOLT:="ELECTRICITY"
const RED:="TURNING_RED"
const Thermal=preload("res://scripts/skeleton/thermal_reactions_2d.gd")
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
	if b.get("spell_flee_remaining")!=null:
		b.spell_flee_remaining=0.0
		b.spell_fright_remaining=0.0
		b._panic_running=false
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
	if OS.get_environment("LUNA_RED_HOST")=="1":
		host=Session.instantiate()
		host.profile_path="user://red_%d.json"%OS.get_process_id()
		host.display_path="user://red_display_%d.cfg"%OS.get_process_id()
		root.add_child(host)
		current_scene=host
		await frames(10)
		w=host.world
	else:
		w=Entry.instantiate()
		w.qa_turtle_enabled=true
		w.profile_path="user://red_%d.json"%OS.get_process_id()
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
	await frames(4)
	var anger=w.module_runtime.anger
	var changed:Array=[]
	anger.transformed.connect(func(id,factor):changed.append([id,factor]))
	assert(Runtime.supports(RED))
	assert(fox.record.set_component("ABILITY_SET",{"instances":{"RED_TOKEN":{"ability_id":RED,"enabled":true,"protected":false}}}))
	assert(turtle.record.set_component("ABILITY_SET",{"instances":{"FIRE_TOKEN":{"ability_id":FIRE,"enabled":true,"protected":false},"BOLT_TOKEN":{"ability_id":BOLT,"enabled":true,"protected":false}}}))
	place(actor,Vector2(490,450))
	place(fox,Vector2(650,450))
	place(turtle,Vector2(805,450))
	await frames(roundi(hz*.3))
	var base:float=fox.get_parameter("size")
	var mass:float=fox._total_mass()
	assert(fox.turning_red_remaining==0.0 and is_equal_approx(fox.body_size,base))
	# A real hostile attack chooses the danger form, not mere proximity.
	# Narrow dry corridor physically fits the normal fox but no larger body.
	var r:float=fox.foot_radius()
	var wall_a:Dictionary={"bounds":Rect2(580,450-r-14,160,13.2),"height":200.0,"layer":1}
	var wall_b:Dictionary={"bounds":Rect2(580,450+r+.8,160,13.2),"height":200.0,"layer":1}
	w._walls.append(wall_a)
	w._walls.append(wall_b)
	assert(w.hud.activate_tool("wand") and w.magic.select_spell(0))
	assert(w.request_cast_at(w._hack_pick_rect(fox).get_center()))
	await frames(roundi(hz*.56))
	assert(fox.turning_red_remaining>0.0, "A confirmed fire hit must trigger the actual form lease")
	assert(fox.turning_red_factor<1.12 and is_equal_approx(fox.body_size,base),"No growth through solid geometry")
	w._walls.erase(wall_a)
	w._walls.erase(wall_b)
	place(fox,Vector2(650,450))
	fox.thermal_state={}
	await frames(roundi(hz*.38))
	assert(fox.turning_red_factor>4.5 and fox.body_size>base*4.5 and fox._total_mass()>mass*4.5)
	assert(is_equal_approx(fox.get_parameter("size"),base) and fox==w.entities.get_entity(fox.entity_id))
	assert(changed.any(func(row):return row[0]==fox.entity_id and row[1]>4.5))
	# Potion state is independent. A weaker size override cannot secretly
	# overwrite the real danger form; it still has its own expiration.
	assert(fox.can_apply_size_potion("TITAN"))
	fox.apply_size_potion("TITAN",.15)
	var large:float=fox.body_size
	await frames(roundi(hz*.3))
	assert(fox.titan_remaining==0.0 and is_equal_approx(fox.body_size,large))
	var time:float=fox.turning_red_remaining
	assert(w.world_clock.set_pace_scale(0.0))
	await frames(roundi(hz*.3))
	assert(is_equal_approx(fox.turning_red_remaining,time))
	assert(w.world_clock.set_pace_scale(1.0))
	# Real save while enlarged. Physical radius and safe anchor restored
	# before collision validation, not reconstructed after the fact.
	assert(w.save_meadow_profile())
	var data:Dictionary=Profile.make(w)
	var saved:Dictionary=data.world.entities.filter(func(row):return row.id==fox.entity_id)[0]
	assert(saved.turning_red.factor>4.5 and saved.movement.size==base)
	var fresh:=Entry.instantiate()
	fresh.qa_turtle_enabled=true
	root.add_child(fresh)
	assert(fresh.restore_meadow_profile(data))
	assert(is_equal_approx(fresh._fox.body_size,fox.body_size) and fresh._fox.turning_red_remaining>0.0)
	var invalid:Dictionary=saved.duplicate(true)
	invalid.turning_red.factor=999.0
	assert(fresh._build_saved_entity(invalid,6)==null)
	# End the actual saved lease through its clock, not a component edit.
	fresh._fox.turning_red_remaining=.05
	await frames(roundi(hz*.25))
	assert(is_equal_approx(fresh._fox.body_size,base) and fresh._fox.turning_red_recovery>0.0)
	fresh.queue_free()
	await process_frame
	# Removing the property cancels the real body form, retaining the
	# recovery on that body. The next bearer grows on its own actual hit.
	assert(bank.move_instance(actor.entity_id,fox.entity_id,"RED_TOKEN",true))
	await frames(3)
	assert(is_equal_approx(fox.body_size,base) and fox.turning_red_remaining==0.0 and fox.turning_red_recovery>0.0)
	assert(bank.move_instance(actor.entity_id,turtle.entity_id,"RED_TOKEN",false))
	assert(bank.move_instance(actor.entity_id,turtle.entity_id,"BOLT_TOKEN",true))
	assert(bank.move_instance(actor.entity_id,fox.entity_id,"BOLT_TOKEN",false))
	place(actor,Vector2(490,500))
	place(fox,Vector2(620,450))
	place(turtle,Vector2(780,450))
	await frames(4)
	var turtle_base:float=turtle.get_parameter("size")
	assert(active.request(fox,BOLT,turtle))
	await frames(roundi(hz*.65))
	assert(turtle.turning_red_factor>1.5 and turtle.body_size>turtle_base*1.5)
	await frames(roundi(hz*.3))
	assert(bank.move_instance(actor.entity_id,turtle.entity_id,"RED_TOKEN",true))
	await frames(3)
	assert(is_equal_approx(turtle.body_size,turtle_base))
	# Same physical law on Luna via the ordinary hidden self-stamp. No
	# permanent mutation of her SIZE, or separate sprite set.
	place(actor,Vector2(550,444))
	place(fox,Vector2(685,444))
	place(turtle,Vector2(860,470))
	await frames(4)
	assert(w.hud.activate_tool("stamp") and stamp.load_template("RED_TOKEN"))
	var self_at:Vector2=w._hack_pick_rect(actor).get_center()
	w._aim_pointer=self_at
	assert(stamp.start_self_hold(self_at) and stamp.step_self_hold(stamp.SELF_HOLD+.1))
	var hero_base:float=actor.get_parameter("size")
	assert(w.hud.activate_tool("wand") and active.request(fox,BOLT,actor))
	await frames(roundi(hz*.7))
	assert(actor.turning_red_factor>1.5 and actor.body_size>hero_base*1.5 and actor.get_parameter("size")==hero_base)
	assert(is_equal_approx(w.moon.body_visual_size,actor.body_size))
	assert(actor.record.get_component("ABILITY_SET").is_empty())
	# Ending the stamp removes the innate lease without clearing potion slots.
	stamp.tick(95.0)
	await frames(4)
	assert(is_equal_approx(actor.body_size,hero_base) and actor.turning_red_remaining==0.0)
	assert(stamp.unload_template() and bank.amount(actor.entity_id,RED)==1)
	assert(not actor.uses_module(RED))
	# Independent timed body effects were missing from F6. Test the same
	# actual world-clock gate on Luna and another body; neither the wand
	# nor the availability of a spell owns their expiration.
	actor.energy_remaining=1.0
	fox.energy_remaining=1.0
	actor.thermal_state={"mode":"burn","remaining":1.0}
	var initial_hp:int=actor.get_parameter("health")
	w.world_clock.affects_luna=false
	assert(w.world_clock.set_pace_scale(0.0))
	await frames(roundi(hz*.45))
	assert(actor.energy_remaining<.65 and is_equal_approx(fox.energy_remaining,1.0))
	await frames(roundi(hz*.65))
	assert(actor.energy_remaining==0.0 and actor.thermal_state.is_empty() and actor.get_parameter("health")<initial_hp)
	assert(w.world_clock.set_pace_scale(1.0))
	await frames(roundi(hz*.25))
	assert(fox.energy_remaining<.9)
	print("MEADOWS TURNING RED OK real danger, safe geometry, mass/size, potion independence, clock, profile, exact transfer/self-stamp ",root.size," @",hz)
	if is_instance_valid(host):host.queue_free()
	else:w.queue_free()
	await process_frame
	quit(0)
