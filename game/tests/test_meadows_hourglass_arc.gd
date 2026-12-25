extends SceneTree
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
var w:Node

func _initialize() -> void: call_deferred("_test")
func _frames(n:int) -> void:
	for i in n: await physics_frame
	await process_frame
func _button(rate:float,down:bool) -> void:
	var e:=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=down
	e.position=w.hud.hourglass_arc_point(rate)
	root.push_input(e,true)
func _move(rate:float) -> void:
	var e:=InputEventMouseMotion.new()
	e.position=w.hud.hourglass_arc_point(rate)
	e.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(e,true)
	assert(is_equal_approx(w.world_clock.scale(),rate))
func _capture(name:String) -> void:
	var directory:=OS.get_environment("MEADOWS_HOURGLASS_ARC_CAPTURE")
	if directory.is_empty():return
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(directory.path_join(name+".png"))==OK)
func _test() -> void:
	var hz:=30 if OS.get_environment("LUNA_TIME_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_TIME_VIEWPORT")=="1024" else Vector2i(1280,800)
	w=Entry.instantiate()
	w.profile_path="user://hourglass_arc_%d.json"%OS.get_process_id()
	root.add_child(w)
	await _frames(5)
	assert(w.hud.activate_tool("hourglass"))
	assert(w.hud.hourglass_arc_visible() and w.hud.hit(w.hud.tool_center())=="WAND_SLOT")
	assert(w.hud.hit(w.hud.hourglass_arc_point(1.0))=="HOURGLASS_ARC")
	_button(1.0,true)
	assert(w.utility_artifacts.hourglass_dragging)
	_move(.5)
	_move(.13)
	_move(0.0)
	_button(0.0,false)
	assert(not w.utility_artifacts.hourglass_dragging and not w.utility_artifacts.has_window())
	await _frames(3)
	var before:Vector2=w.actor.position
	var fox:Vector2=w._fox.position
	var water:float=w._water_seconds
	w.set_test_input(Vector2.RIGHT)
	await _frames(roundi(hz*.2))
	assert(w.actor.position.distance_to(before)>5.0 and w._fox.position==fox and w._water_seconds==water)
	w.set_test_input(Vector2.ZERO)
	await _capture("01-stop")
	_button(0.0,true)
	_move(1.0)
	_move(3.14)
	_move(8.0)
	_button(8.0,false)
	assert(not w.utility_artifacts.hourglass_dragging and w.world_clock.scale()==8.0)
	await _frames(5)
	await _capture("02-max")
	_button(8.0,true)
	_move(1.0)
	var escape:=InputEventKey.new()
	escape.keycode=KEY_ESCAPE
	escape.pressed=true
	root.push_input(escape,true)
	assert(not w.utility_artifacts.hourglass_dragging and not w.utility_artifacts.has_window())
	_button(1.0,true)
	_button(1.0,false)
	assert(w.hud.activate_tool("wand") and not w.hud.hourglass_arc_visible())
	print("MEADOWS HOURGLASS ARC OK: actual input, STOP, custom pace, max, resume, cancel, no modal ",root.size," @",hz)
	w.queue_free()
	await process_frame
	quit(0)
