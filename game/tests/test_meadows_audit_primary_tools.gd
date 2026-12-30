extends SceneTree
# Real session primary pointer controls after the author's Mac audit.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Sockets=preload("res://scripts/meadows/meadow_ability_sockets.gd")
var w:Node
var host:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func key(k:Key):
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.physical_keycode=k
		e.keycode=k
		e.pressed=down
		w.get_viewport().push_input(e,true)
func button(p:Vector2,down:bool):
	var e:=InputEventMouseButton.new()
	e.position=p
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=down
	w.get_viewport().push_input(e,true)
func click(p:Vector2):
	button(p,true)
	button(p,false)
func aim(p:Vector2,held:=false):
	var e:=InputEventMouseMotion.new()
	e.position=p
	e.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0
	w.get_viewport().push_input(e,true)
func at(body:Node)->Vector2:
	var s:Sprite2D=w._visual_for_target(body.entity_id)
	return s.get_global_transform_with_canvas()*Sockets.visible_bounds(s).get_center()
func place(body:Node,p:Vector2):
	body.position=p
	body.motion.reset_on_surface(p,0.)
	body.velocity=Vector2.ZERO
	body.direction=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body._sync_projection()
func capture(label:String):
	var d:=OS.get_environment("LUNA_PRIMARY_PROOF")
	if d.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(d)
	root.get_texture().get_image().save_png(d.path_join(label+".png"))
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://author_tools_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(9)
	w=host.world
	var a:Node=w.actor
	var fox:Node=w._fox
	var u:Node=w.utility_artifacts
	var start:=Vector2(590,444)
	place(a,start)
	place(fox,start+Vector2(100,0))
	fox.set_parameter("ai_enabled",false)
	fox.set_parameter("control_source","NONE")
	fox.set_parameter("mass",.5)
	w.cam.position_smoothing_enabled=false
	await frames(5)
	assert(w.hud.activate_tool("gravity-gun"))
	button(at(fox),true)
	assert(u.pull_held() and u._pull_body==fox and not w.click_walk.active)
	var dest:Vector2=w.get_viewport().get_canvas_transform()*(start+Vector2(45,0))
	aim(dest,true)
	await frames(roundi(.45*hz))
	assert(fox.position.distance_to(start)<85.)
	await capture("01-gravity")
	button(dest,false)
	assert(not u.pull_held())
	await frames(roundi(.7*hz))
	place(fox,start+Vector2(100,0))
	await frames(5)
	assert(w.seed_named_audit_donor())
	assert(not w.seed_named_audit_donor() and fox.uses_module("GLOW"))
	assert(w.hud.activate_tool("remote"))
	var p:=at(fox)
	click(p)
	assert(w.remote.mode=="appearance" and w.remote._target_body==fox and not w.click_walk.active)
	await capture("02-color")
	key(KEY_ESCAPE)
	await frames(3)
	# Enter is valid over the fox and over HUD; placing still checks occupancy.
	aim(p)
	key(KEY_ENTER)
	assert(w.remote.mode=="spawner" and w.remote.unlocked_props().size()==2)
	await capture("03-spawner")
	# Select an offered recipe and use the real pointer to print it. Menu
	# availability no longer depends on the cursor; world placement still does.
	w.remote.begin_placement("DONUT")
	assert(w.remote.mode=="place")
	var print_at:=Vector2.INF
	for i in 16:
		var point:Vector2=start+Vector2.from_angle(float(i)*TAU/16.)*110.
		var screen:Vector2=w.get_viewport().get_canvas_transform()*point
		if w.remote._placement_ok(screen,point,0.):print_at=screen;break
	assert(print_at.is_finite())
	click(print_at)
	await frames(roundi(2.0*hz))
	assert(w.remote.created==1 and is_instance_valid(w.entities.get_entity("REMOTE_DONUT_1")))
	await capture("03b-printed")
	await frames(3)
	aim(w.hud.tool_center())
	key(KEY_ENTER)
	assert(w.remote.mode=="spawner")
	key(KEY_ESCAPE)
	await frames(3)
	assert(w.hud.activate_tool("scanner"))
	click(at(fox))
	assert(u._scanner_open and u.scanner_session.target==fox and not w.click_walk.active)
	await capture("04-scanner")
	u.scanner_panel.extract_requested.emit(fox.entity_id,"GLOW")
	assert(not fox.uses_module("GLOW") and u.module_bank.amount(a.entity_id,"GLOW")==1)
	u.scanner_panel.embed_requested.emit(fox.entity_id,"GLOW")
	assert(fox.uses_module("GLOW") and u.module_bank.amount(a.entity_id,"GLOW")==0)
	key(KEY_ESCAPE)
	await frames(3)
	assert(w.hud.activate_tool("tamagotchi"))
	click(at(fox))
	assert(u.capsule.busy() and not w.click_walk.active)
	await frames(roundi(1.7*hz))
	assert(u.capsule.occupied() and u.capsule.body==fox)
	var release:Vector2=w.get_viewport().get_canvas_transform()*(start+Vector2(110,25))
	click(release)
	assert(u.capsule.busy() and not w.click_walk.active)
	await frames(roundi(1.7*hz))
	assert(not u.capsule.occupied() and not fox.stowed)
	await capture("05-released")
	# Empty ground remains a click route with a targeted tool.
	assert(w.hud.activate_tool("remote"))
	var free:Vector2=w.get_viewport().get_canvas_transform()*(start+Vector2(-85,30))
	assert(w.hud.hit(free).is_empty() and not is_instance_valid(w.remote.preview_target(free)))
	click(free)
	assert(w.click_walk.active and not w.remote.has_focus_mode())
	print("PASS AUTHOR PRIMARY: actual LMB pull, color, scanner transfer, capsule take/release, Enter on creature/HUD, empty click walk ",hz," ",root.size)
	quit()
