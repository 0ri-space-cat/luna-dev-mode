extends SceneTree
# Real outer session input. Pointed threshold and self-contained tool
# are separate explicit actions, including when a camera is still.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Lake=preload("res://scripts/meadows/meadow_lake_geometry.gd")
var host:Node
var w:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func aim(p:Vector2):
	var e:=InputEventMouseMotion.new()
	e.position=host.frame.position+p*host.frame.size/Vector2(host.game_viewport.size)
	root.push_input(e,true)
func e():
	for down in [true,false]:
		var k:=InputEventKey.new()
		k.keycode=KEY_E;k.physical_keycode=KEY_E;k.pressed=down
		Input.parse_input_event(k)
func place(p:Vector2):
	var a:Node=w.actor
	a.position=p
	a.motion.reset_on_surface(p,0.)
	a.velocity=Vector2.ZERO;a._impulse_velocity=Vector2.ZERO;a._sync_projection()
	w.cam.position_smoothing_enabled=false
	w._update_camera();w.cam.force_update_scroll()
func screen(p:Vector2,h:=0.)->Vector2:
	return w.get_viewport().get_canvas_transform()*(p-Vector2(0,h+24.))
func proof(label:String):
	var dest:=OS.get_environment("LUNA_GATE_CONTEXT_PROOF")
	if dest.is_empty() or DisplayServer.get_name()=="headless":return
	DirAccess.make_dir_recursive_absolute(dest)
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(dest.path_join(label+".png"))==OK)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,800) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1280" else Vector2i(1024,640)
	host=Session.instantiate()
	host.profile_path="user://gate_context_playfeel_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	await frames(12);w=host.world
	var u:Node=w.utility_artifacts
	var a:Node=w.actor
	var identity:String=a.entity_id
	place(Lake.MEADOW_GATE+Vector2(-35,10))
	await frames(6)
	assert(w.duplication_lake.interaction_candidate()=="ENTER_LAKE")
	assert(w.hud.activate_tool("camera"))
	aim(w.hud.tool_center());await frames(2)
	assert(w._interaction_context(w._aim_pointer)=="CAMERA")
	e();await frames(3)
	assert(u.camera_locked and not w.duplication_lake.inside())
	await proof("01-camera-lock-at-gate")
	var gate:=screen(Lake.MEADOW_GATE)
	assert(w.get_viewport_rect().has_point(gate) and w.hud.hit(gate).is_empty())
	aim(gate);await frames(3)
	assert(w._interaction_context(w._aim_pointer)=="LAKE")
	await proof("02-pointed-gate")
	e();await frames(10)
	assert(w.duplication_lake.inside() and a.entity_id==identity and not u.camera_locked)
	await proof("03-actual-entry")
	place(Lake.CAVE_GATE+Vector2(30,-8))
	await frames(6)
	assert(w.duplication_lake.interaction_candidate()=="EXIT_LAKE")
	assert(w.hud.activate_tool("compass"))
	aim(w.hud.tool_center());e();await frames(3)
	assert(u.gravity_index==1 and w.duplication_lake.inside())
	await proof("04-compass-near-exit")
	gate=screen(Lake.CAVE_GATE)
	assert(w.get_viewport_rect().has_point(gate) and w.hud.hit(gate).is_empty())
	aim(gate);await frames(2)
	assert(w._interaction_context(w._aim_pointer)=="LAKE")
	e();await frames(10)
	assert(not w.duplication_lake.inside() and a.entity_id==identity and u.gravity_index==1)
	await proof("05-actual-return")
	# A tool's rejected action does not become a portal or a step.
	place(Lake.MEADOW_GATE+Vector2(-160,10))
	await frames(4)
	assert(w.duplication_lake.interaction_candidate().is_empty())
	aim(screen(Lake.MEADOW_GATE));e();await frames(3)
	assert(not w.duplication_lake.inside() and u.gravity_index==2)
	print("PASS real Session E gate context: explicit camera and compass, real directed two-way travel, out of reach ",hz," ",root.size)
	quit()
