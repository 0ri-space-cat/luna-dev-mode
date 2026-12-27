extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Sockets=preload("res://scripts/meadows/meadow_ability_sockets.gd")
const Fixture:="res://tests/fixtures/meadow_bridge_catalog.json"
var hz:=60
var w:Node
var host:Node
func _initialize():call_deferred("_test")
func frames(seconds:float):
	for i in ceili(seconds*hz):await physics_frame
	await process_frame
func key(code:Key):
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=code
		e.physical_keycode=code
		e.pressed=down
		w._input(e)
func place(b:Node,p:Vector2,h:float):
	b.position=p
	b.motion.reset_on_surface(p,h)
	b.velocity=Vector2.ZERO
	b._impulse_velocity=Vector2.ZERO
	b._sync_projection()
func button(point:Vector2,down:bool):
	var e:=InputEventMouseButton.new()
	e.position=point
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=down
	w._input(e)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://pull_elevated_%d_%d.json"%[hz,root.size.x]
	host.display_path="user://pull_elevated_display_%d_%d.cfg"%[hz,root.size.x]
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	var actor=w.actor
	place(actor,Vector2(420,440),0.)
	key(KEY_E)
	await frames(.3)
	assert(actor.location_id=="QA_SPATIAL_TEMPLATE")
	w.cam.position_smoothing_enabled=false
	var anchor=w.entities.get_entity("LEVEL_QA_BRIDGE_DONUT")
	place(anchor,Vector2(5540,399),52.)
	assert(anchor.set_parameter("mass",6.0))
	var turtle=w.entities.get_entity("LEVEL_QA_BRIDGE_TURTLE")
	assert(turtle.set_parameter("ai_enabled",false) and turtle.set_parameter("control_source","NONE"))
	place(turtle,Vector2(5650,410),28.)
	place(actor,Vector2(5390,399),0.)
	w._update_camera()
	w.cam.force_update_scroll()
	assert(w.hud.activate_tool("gravity-gun"))
	await frames(.15)
	var sprite:Sprite2D=w._visual_for_target(anchor.entity_id)
	var aim:=sprite.get_global_transform_with_canvas()*Sockets.visible_bounds(sprite).get_center()
	var u=w.utility_artifacts
	button(aim,true)
	assert(u.pull_held() and u._pull_reverse)
	var maxz:=0.0
	for i in hz*2:
		await physics_frame
		maxz=maxf(maxz,actor.motion.elevation)
		if actor.motion.elevation>=52. and actor.position.x>5475.:break
	print("elevated ",actor.position," z ",actor.motion.elevation," max ",maxz," active ",u.pull_held())
	assert(u.pull_held() and maxz>=52. and actor.position.x>5475.)
	await frames(1.2)
	assert(u.pull_held() and actor.motion.elevation>=52. and anchor.position.distance_to(Vector2(5540,399))<1.)
	button(aim,false)
	await frames(1.2)
	print("settled ",actor.position," z ",actor.motion.elevation," grounded ",actor.motion.grounded," anchor ",anchor.position)
	assert(actor.motion.grounded and actor.motion.elevation==52.)
	assert(anchor.motion.elevation==52. and anchor.position.distance_to(Vector2(5540,399))<1.)
	assert(not u.pull_held())
	host.queue_free()
	await process_frame
	print("MEADOWS PULL ELEVATED OK: real higher anchor, physical air trajectory, upper one-way support")
	quit(0)
