extends SceneTree
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Runtime=preload("res://scripts/meadows/meadow_module_runtime.gd")
const FIRE:="FIRE_BREATH"
const FROST:="FROST"
const Geometry=preload("res://scripts/meadows/meadow_lake_geometry.gd")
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
	b.location_id=w._entity_location(p)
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
	key.physical_keycode=KEY_E
	key.pressed=true
	vp.push_input(key,true)
	key.pressed=false
	vp.push_input(key,true)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	if OS.get_environment("LUNA_FROST_HOST")=="1":
		host=Session.instantiate()
		host.profile_path="user://frost_%d.json"%OS.get_process_id()
		host.display_path="user://frost_display_%d.cfg"%OS.get_process_id()
		root.add_child(host)
		current_scene=host
		await frames(10)
		w=host.world
	else:
		w=Entry.instantiate()
		w.qa_turtle_enabled=true
		w.profile_path="user://frost_%d.json"%OS.get_process_id()
		root.add_child(w)
	await frames(6)
	var actor=w.actor
	var fox=w._fox
	var turtle=w._turtle
	if not is_instance_valid(turtle):
		# Normal F6 has no QA turtle. Materialize the approved real form
		# using the same Catalog transaction as a player-created body.
		place(actor,Vector2(550,530))
		await frames(3)
		var summons=w.utility_artifacts.summons
		assert(w.hud.activate_tool("catalog"))
		var form:Dictionary={"id":"turtle","label":"Черепашка","studied":true,"available":true,"portrait":w.TURTLE_CELS[0],"default_size":.8}
		var at:Vector2=summons.find_support(.8)
		assert(at.is_finite() and summons.begin(form,"original",at))
		for i in hz*4:
			if not summons.live_id.is_empty() and not is_instance_valid(summons.pending):break
			await physics_frame
		turtle=w.entities.get_entity(summons.live_id)
		assert(is_instance_valid(turtle) and turtle.record.category=="turtle")
		assert(w.hud.activate_tool("wand"))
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
	assert(Runtime.supports(FROST) and not active.request(turtle,FROST,fox))
	assert(turtle.record.set_component("ABILITY_SET",{"instances":{"FROST_TOKEN":{"ability_id":FROST,"enabled":true,"protected":false},"FIRE_TOKEN":{"ability_id":FIRE,"enabled":true,"protected":false}}}))
	place(turtle,Vector2(760,450))
	place(fox,Vector2(635,450))
	place(actor,Vector2(550,530))
	await frames(3)
	assert(active.request(turtle,FROST,fox))
	await frames(roundi(hz*.5))
	assert(fox.thermal_state.get("mode")=="frozen" and contacts.has([FROST,turtle.entity_id,fox.entity_id]))
	await frames(roundi(hz*.4))
	assert(active.request(turtle,FIRE,fox))
	await frames(roundi(hz*.8))
	assert(fox.thermal_state.is_empty())
	# The same module can be used by fox, then Luna holds the same token
	# temporarily. No body can create an ice platform on dry land.
	assert(bank.move_instance(actor.entity_id,turtle.entity_id,"FROST_TOKEN",true))
	assert(bank.move_instance(actor.entity_id,fox.entity_id,"FROST_TOKEN",false))
	place(fox,Vector2(635,450))
	place(turtle,Vector2(760,450))
	await frames(3)
	assert(active.request(fox,FROST,turtle))
	await frames(roundi(hz*.8))
	assert(turtle.thermal_state.get("mode")=="frozen")
	turtle.thermal_state={}
	assert(not active.request_water(fox,FROST,Vector3(740,450,0)))
	assert(bank.move_instance(actor.entity_id,fox.entity_id,"FROST_TOKEN",true))
	assert(bank.move_instance(actor.entity_id,turtle.entity_id,"FIRE_TOKEN",true))
	assert(w.hud.activate_tool("stamp") and stamp.load_template("FROST_TOKEN"))
	var self_at:Vector2=w._hack_pick_rect(actor).get_center()
	w._aim_pointer=self_at
	assert(stamp.start_self_hold(self_at) and stamp.step_self_hold(stamp.SELF_HOLD+.1))
	assert(actor.uses_module(FROST))
	# Ordinary cave approach and actual water target G. Cell is clipped to
	# authored water geometry, not an arbitrary temporary solid in the air.
	place(actor,Geometry.MEADOW_GATE-Vector2(45,0))
	assert(w.duplication_lake.travel(true))
	await frames(6)
	var contact:=Geometry.deep_contact(Geometry.ART.position.x+650)
	var shore:=Geometry.shore(contact)
	place(actor,shore)
	await frames(5)
	var point:Vector3=w.ice_support.water_at(contact,Geometry.ID)
	assert(point.is_finite() and w.ice_support.cells.is_empty())
	assert(not active.request_water(actor,FROST,Vector3(shore.x,shore.y,0)))
	var wall:Dictionary={"bounds":Rect2(Vector2(contact.x-20,contact.y+20),Vector2(40,10)),"height":130.0,"layer":1}
	w._walls.append(wall)
	assert(not active.request_water(actor,FROST,point))
	w._walls.erase(wall)
	assert(w.hud.activate_tool("wand"))
	var projected:Vector2=w.layer.get_global_transform_with_canvas()*Vector2(contact.x,contact.y-point.z)
	press_g(projected)
	assert(active.busy(),"Physical G on water must aim through camera")
	await frames(roundi(hz*.17))
	assert(w.ice_support.cells.is_empty())
	await frames(roundi(hz*.7))
	assert(w.ice_support.frozen_at(contact) and w.ice_support.cells.size()==1)
	assert(actor.motion._has_support(contact,point.z,w._surfaces,false) and not actor.motion._has_support(contact,point.z,w._surfaces,true))
	# Actual gravity lands the body on ice, without duplication or swimming.
	var count:int=w.entities.count_live()
	actor.position=contact
	actor.motion.elevation=35.0
	actor.motion.vertical_speed=-30.0
	actor.motion.grounded=false
	actor._sync_projection()
	await frames(roundi(hz*.4))
	assert(actor.motion.grounded and is_equal_approx(actor.motion.elevation,point.z) and actor._current_water()==null)
	assert(w.entities.count_live()==count)
	var remaining:float=w.ice_support.cells[w.ice_support.key(contact)].remaining
	assert(w.world_clock.set_pace_scale(0.0))
	await frames(roundi(hz*.3))
	assert(is_equal_approx(w.ice_support.cells[w.ice_support.key(contact)].remaining,remaining))
	assert(w.world_clock.set_pace_scale(1.0))
	var saved:Dictionary=Profile.make(w)
	assert(w.save_meadow_profile())
	var fresh:=Entry.instantiate()
	Profile.copy_world_blueprint(w,fresh)
	root.add_child(fresh)
	assert(fresh.restore_meadow_profile(saved))
	assert(fresh.ice_support.frozen_at(contact) and fresh.actor.motion.grounded and is_equal_approx(fresh.actor.motion.elevation,point.z))
	assert(not fresh.ice_support.restore({"0:0":9.0}))
	assert(fresh.ice_support.frozen_at(contact))
	# A thaw after loading must cause actual gravity into the water, not
	# recovery or movement to a new anchor. The clock stops expiry too.
	fresh.ice_support.cells[fresh.ice_support.key(contact)].remaining=.05
	await frames(roundi(hz*.35))
	assert(not fresh.ice_support.frozen_at(contact) and fresh.actor.position.distance_to(contact)<3.0 and fresh.actor.motion.elevation<point.z)
	fresh.queue_free()
	await process_frame
	# Melting via the physical fire module removes support; gravity returns
	# the body to actual water; it is not teleported onto a bank.
	place(actor,shore)
	stamp.tick(95.0)
	assert(stamp.unload_template())
	assert(w.hud.activate_tool("stamp") and stamp.load_template("FIRE_TOKEN"))
	self_at=w._hack_pick_rect(actor).get_center()
	w._aim_pointer=self_at
	assert(stamp.start_self_hold(self_at) and stamp.step_self_hold(stamp.SELF_HOLD+.1))
	assert(active.request_water(actor,FIRE,point))
	await frames(roundi(hz*.8))
	assert(not w.ice_support.frozen_at(contact) and not actor.motion._has_support(contact,point.z,w._surfaces,false))
	stamp.tick(95.0)
	assert(stamp.unload_template())
	assert(bank.amount(actor.entity_id,FROST)==1 and bank.amount(actor.entity_id,FIRE)==1)
	# Ordinary wand spell uses the exact same ice support, not another platform.
	assert(w.hud.activate_tool("wand") and w.magic.select_spell(1))
	projected=w.layer.get_global_transform_with_canvas()*Vector2(contact.x,contact.y-point.z)
	assert(w.request_cast_at(projected))
	await frames(roundi(hz*.75))
	assert(w.ice_support.frozen_at(contact) and w.fire.terminal==&"water")
	assert(w.magic.select_spell(0))
	await frames(roundi(hz*.4))
	assert(w.request_cast_at(projected))
	await frames(roundi(hz*.75))
	assert(not w.ice_support.frozen_at(contact))
	print("MEADOWS FROST OK creature freeze/thaw, exact token, real G water, timed dry support, saved ice, fire melt ",root.size," @",hz)
	if is_instance_valid(host):host.queue_free()
	else:w.queue_free()
	await process_frame
	quit(0)
