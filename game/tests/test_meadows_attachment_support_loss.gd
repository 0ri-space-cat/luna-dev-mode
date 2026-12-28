extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Third="QA_SPATIAL_TEMPLATE"
const Bridge="QA_JUMP_FRAGILE"
const Height=38.
var w:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(t:float):
	for i in ceili(t*hz):await physics_frame
	await process_frame
func tap(code:Key):
	for pressed:bool in [true,false]:
		var e:=InputEventKey.new()
		e.pressed=pressed
		e.keycode=code
		e.physical_keycode=code
		root.push_input(e,true)
func place(body:Body,point:Vector2,height:=0.):
	assert(not body.is_attached() and not body.has_passenger())
	assert(Travel._place(w,body,point,0.,Third))
	if height>0.:
		assert(body.motion._has_support(point,height,body.surfaces,false))
		body.motion.elevation=height
		body._sync_projection()
func group(fox:Body):
	var a:Body=w.actor
	assert(fox.is_carried_by(a) and not fox.motion.grounded and fox.location_id==Third and a.location_id==Third)
	assert(fox.position.is_equal_approx(a.position) and is_equal_approx(fox.motion.elevation,a.motion.elevation+a._attachment_height(true)) and is_equal_approx(fox.motion.vertical_speed,a.motion.vertical_speed))
func active()->bool:return w.observation_surfaces.active.has(Bridge)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT").begins_with("1024") else Vector2i(1280,800)
	var host:=Session.instantiate()
	host.location_catalog_path="res://tests/fixtures/meadow_fragile_bridge_catalog.json"
	host.profile_path="user://group_support_loss.json"
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	var a:Body=w.actor
	var fox:Body=w._fox
	assert(Travel.move_to_address(w,a,Third))
	place(a,Vector2(5035,575))
	assert(w.hud.activate_tool("catalog"))
	var summons=w.utility_artifacts.summons
	assert(summons.begin({"id":"turtle","label":"Черепашка","studied":true,"available":true,"portrait":w.TURTLE_CELS[0]},"original",Vector2(5145,575)))
	var rain=summons.pending.get_child(0)
	rain.set_process(false)
	rain.advance(rain.LENGTH+.01)
	await frames(.15)
	var jumper:Body=w.entities.get_entity(summons.live_id)
	assert(is_instance_valid(jumper))
	assert(jumper.set_parameter("ai_enabled",false) and jumper.set_parameter("behavior_mode","IDLE"))
	tap(KEY_SPACE)
	await frames(1.25)
	assert(active() and a.motion.grounded and a.motion.elevation==Height)
	assert(fox.set_parameter("ai_enabled",false) and fox.set_parameter("behavior_mode","IDLE") and fox.set_parameter("size",.6) and fox.set_parameter("mass",.8) and fox.set_parameter("pickable",true))
	place(fox,Vector2(5058,575),Height)
	place(jumper,Vector2(5145,575),Height)
	w.moon.direction=&"east"
	await frames(.12)
	assert(jumper.motion.grounded and fox.motion.grounded)
	tap(KEY_F)
	await frames(.3)
	group(fox)
	var old:=a.position
	jumper.jump()
	await frames(.08)
	assert(not active() and not a.motion.grounded and a.motion.elevation<Height and a.motion.elevation>25.)
	assert(a.position.distance_to(old)<1.,"breaking a support is not the disappearance of a carrier")
	group(fox)
	var ids:Array=w.entities.list_ids()
	var fall_height:=a.motion.elevation
	var remaining:float=w.observation_surfaces.fragile_remaining[Bridge]
	assert(w.save_meadow_profile())
	assert(Profile.load_scene(host,host.profile_path))
	host=current_scene
	w=host.world
	a=w.actor
	fox=w._fox
	assert(not active() and not a.motion.grounded and is_equal_approx(a.motion.elevation,fall_height))
	group(fox)
	assert(is_equal_approx(w.observation_surfaces.fragile_remaining[Bridge],remaining))
	assert(w.world_clock.set_pace_scale(0.))
	await frames(.4)
	assert(a.motion.elevation==fall_height)
	group(fox)
	assert(w.world_clock.set_pace_scale(1.))
	await frames(1.0)
	assert(a.motion.grounded and a.motion.elevation==0. and not active())
	group(fox)
	tap(KEY_F)
	for i in hz*3:
		if fox.motion.grounded:break
		await physics_frame
	assert(not fox.is_attached() and fox.motion.grounded and fox.motion.elevation==0.)
	await frames(remaining)
	assert(active() and a.motion.elevation==0. and fox.motion.elevation==0. and w.entities.list_ids()==ids)
	print("PASS F6 ATTACHMENT SUPPORT LOSS: independent actual jump removes bridge, pair falls together; save, STOP, release and reformation ",hz," ",root.size)
	current_scene.queue_free()
	await process_frame
	quit()
