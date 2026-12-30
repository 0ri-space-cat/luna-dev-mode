extends SceneTree
# Physical pointer capture across the real virtual window, including release
# outside its viewport. The keyboard latch is a separate intentional gesture.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Sockets=preload("res://scripts/meadows/meadow_ability_sockets.gd")
var host:Node
var w:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func key(k:Key,down:bool):
	var e:=InputEventKey.new()
	e.keycode=k;e.physical_keycode=k;e.pressed=down
	root.push_input(e,true)
func tap(k:Key):
	key(k,true);key(k,false)
func aim(p:Vector2,held:=false):
	var e:=InputEventMouseMotion.new()
	e.position=p;e.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0
	root.push_input(e,true)
func mouse(p:Vector2,down:bool):
	var e:=InputEventMouseButton.new()
	e.position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down
	root.push_input(e,true)
func place(b:Node,p:Vector2):
	b.position=p;b.motion.reset_on_surface(p,0.)
	b.velocity=Vector2.ZERO;b.direction=Vector2.ZERO;b._impulse_velocity=Vector2.ZERO
	b._sync_projection()
func target()->Vector2:
	var s:Sprite2D=w._visual_for_target(w._fox.entity_id)
	return host.game_rect().position+s.get_global_transform_with_canvas()*Sockets.visible_bounds(s).get_center()
func prep():
	place(w.actor,Vector2(590,444));place(w._fox,Vector2(690,444))
	await frames(hz/2)
func proof(label:String):
	var dir:=OS.get_environment("LUNA_GRAVITY_CAPTURE_PROOF")
	if dir.is_empty() or DisplayServer.get_name()=="headless":return
	DirAccess.make_dir_recursive_absolute(dir)
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(dir.path_join(label+".png"))==OK)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,800) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1280" else Vector2i(1024,640)
	host=Session.instantiate()
	host.profile_path="user://gravity_capture_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	await frames(12);w=host.world
	assert(host.set_display_mode("WINDOWED"))
	await frames(4)
	assert(not host.desktop_unlocked())
	assert(w._fox.set_parameter("behavior_mode","IDLE") and w._fox.set_parameter("ai_enabled",false) and w._fox.set_parameter("mass",.5))
	assert(w.hud.activate_tool("gravity-gun"))
	w.cam.position_smoothing_enabled=false
	var u:Node=w.utility_artifacts
	await prep()
	var p:=target()
	aim(p);mouse(p,true)
	assert(u.pull_held() and not u._pull_key_latched)
	await frames(ceili(.19*hz))
	aim(Vector2(5,5),true)
	await frames(2)
	mouse(Vector2(5,5),false)
	await frames(3)
	print("GRAVITY CLIPPED EXIT captured=",u.pull_held()," age=",u._pull_age," clipped=",host._cursor_clipped)
	assert(not u.pull_held(),"Physical mouse release swallowed at locked window boundary")
	assert(w.hud.activate_tool("wand"))
	aim(host.game_rect().position+w.luna_screen())
	tap(KEY_H)
	await frames(3)
	assert(w._target=="PLAYER_CURSOR" and w.commit_target("PLAYER_CURSOR",{"WINDOW_LIMIT":false}))
	await frames(3)
	assert(host.desktop_unlocked())
	assert(w._fox.set_parameter("behavior_mode","IDLE") and w._fox.set_parameter("ai_enabled",false) and w._fox.set_parameter("mass",.5))
	assert(w.hud.activate_tool("gravity-gun"))
	w.cam.position_smoothing_enabled=false
	await prep()
	p=target()
	assert(host.game_rect().has_point(p),str(p))
	aim(p);mouse(p,true)
	assert(u.pull_held() and not u._pull_key_latched,"actual LMB must grab fox")
	await frames(ceili(.19*hz))
	assert(u.pull_held())
	await proof("01-held")
	# The native window remains focused, but the physical mouse moves to
	# the desktop. Its release may never reach the game viewport.
	aim(Vector2(5,5),true)
	await frames(2)
	print("GRAVITY EXIT captured=",u.pull_held()," age=",u._pull_age)
	assert(not u.pull_held(),"Pointer-held gravity continues applying force outside the game")
	mouse(Vector2(5,5),false)
	await frames(3)
	assert(not u.pull_held())
	await proof("02-outside-released")
	# Reacquire from the same world and release inside with no stale state.
	await prep()
	p=target();aim(p);mouse(p,true)
	assert(u.pull_held())
	mouse(p,false)
	assert(not u.pull_held())
	# F is an intentional latch, distinct from a missing mouse release.
	await prep()
	p=target();aim(p);tap(KEY_F)
	assert(u.pull_held() and u._pull_key_latched)
	aim(Vector2(5,5))
	await frames(2)
	assert(u.pull_held() and u._pull_key_latched,"keyboard latch is not a mouse capture")
	aim(p);tap(KEY_F)
	assert(not u.pull_held())
	await proof("03-latch-released")
	print("PASS gravity pointer capture: outside release, reacquire, inside release, distinct keyboard latch ",hz," ",root.size)
	quit()
