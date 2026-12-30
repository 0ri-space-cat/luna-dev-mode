extends SceneTree
# Physical pointer route in the real hosted session; no debug API to open editor.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
var w:Node
var host:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func button(p:Vector2,down:bool):
	var e:=InputEventMouseButton.new()
	e.position=p
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=down
	w.get_viewport().push_input(e,true)
func aim(p:Vector2,held:=true):
	var e:=InputEventMouseMotion.new()
	e.position=p
	e.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0
	w.get_viewport().push_input(e,true)
func key(k:Key,down:bool):
	var e:=InputEventKey.new()
	e.keycode=k
	e.physical_keycode=k
	e.pressed=down
	w.get_viewport().push_input(e,true)
func tap(k:Key):
	key(k,true)
	key(k,false)
func capture(label:String):
	var d:=OS.get_environment("LUNA_SELF_CLICK_PROOF")
	if d.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(d)
	root.get_texture().get_image().save_png(d.path_join(label+".png"))
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://self_click_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(9)
	w=host.world
	var a:Node=w.actor
	a.position=Vector2(590,444)
	a.motion.reset_on_surface(a.position,0.)
	a._sync_projection()
	w.cam.position_smoothing_enabled=false
	await frames(4)
	assert(w.hud.activate_tool("wand"))
	var p:Vector2=w._self_click_bounds().get_center()
	assert(w._self_click_zone(p) and w._can_hold_self_hack(p,true))
	button(p,true)
	assert(w._self_mouse_hold)
	await frames(2)
	button(p,false)
	assert(not w._self_mouse_hold and w._target.is_empty() and not w.click_walk.active)
	button(p,true)
	aim(p+Vector2(350,0))
	assert(not w._self_mouse_hold and w._target.is_empty())
	button(p+Vector2(350,0),false)
	button(p,true)
	aim(p,false)
	assert(not w._self_mouse_hold)
	button(p,false)
	button(p,true)
	tap(KEY_M)
	tap(KEY_M)
	assert(not w._self_mouse_hold)
	button(p,false)
	button(p,true)
	w.cancel_shell_pointer()
	assert(not w._self_mouse_hold)
	button(p,false)
	var mode:String=w.access.wand_mode
	w.access.wand_mode="PLAYFUL"
	button(p,true)
	assert(not w._self_mouse_hold)
	button(p,false)
	w.access.wand_mode=mode
	w.click_walk.cancel()
	key(KEY_SHIFT,true)
	button(p,true)
	assert(not w._self_mouse_hold)
	button(p,false)
	key(KEY_SHIFT,false)
	w.fire.cancel_windup()
	await frames(ceili(.25*hz))
	p=w._self_click_bounds().get_center()
	button(p,true)
	assert(w._self_mouse_hold)
	await frames(roundi((w.SELF_HACK_HOLD-.15)*hz))
	assert(w._self_mouse_hold and w._target.is_empty())
	await frames(roundi((w.SELF_HACK_WINDUP+.3)*hz))
	assert(not w._self_mouse_hold and w._target=="LUNA" and w.editor.visible)
	button(p,false)
	await frames(ceili(.4*hz))
	await capture("01-self-editor")
	assert(w.commit_target("LUNA",{"size":.7}))
	await frames(3)
	var small:Rect2=w._self_click_bounds()
	assert(small.size.y>0. and w._self_click_zone(small.get_center()))
	var outside:=small.get_center()+Vector2(small.size.y*.80,0)
	assert(not w._self_click_zone(outside))
	button(small.get_center(),true)
	assert(w._self_mouse_hold)
	button(small.get_center(),false)
	assert(not w._self_mouse_hold)
	print("PASS self-click actual hold, tap, move/lost/modal/focus/rights, Shift precedence, resized player ",hz," ",root.size)
	quit()
