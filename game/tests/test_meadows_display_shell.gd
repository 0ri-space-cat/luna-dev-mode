extends SceneTree
const Shell = preload("res://scripts/meadows/meadow_display_shell.gd")
const Entry = preload("res://scenes/meadows/interface_demo.tscn")

func _initialize() -> void: call_deferred("_test")
func _frames(n: int) -> void:
	for i in n: await process_frame

func _mouse(point: Vector2, click: bool = false) -> void:
	var move := InputEventMouseMotion.new()
	move.position = point
	root.push_input(move,true)
	if click:
		for pressed: bool in [true,false]:
			var event := InputEventMouseButton.new()
			event.button_index = MOUSE_BUTTON_LEFT
			event.position = point
			event.pressed = pressed
			root.push_input(event,true)

func _key(k: Key) -> void:
	for pressed: bool in [true,false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = pressed
		root.push_input(e,true)

func _test() -> void:
	root.size = Vector2i(1280,800)
	var original_mode := root.mode
	var shell := Shell.new()
	root.add_child(shell)
	var world := Entry.instantiate()
	assert(shell.mount_game(world))
	await _frames(8)
	assert(world.get_viewport() == shell.game_viewport)
	assert(shell.game_rect().size == Vector2(1280,800))
	var actor = world.actor
	var fox = world._fox
	var origin := Vector2(570,450)
	actor.position = origin
	actor.motion.reset_on_surface(origin,0.0)
	fox.position = Vector2(675,450)
	fox.motion.reset_on_surface(fox.position,0.0)
	fox.set_parameter("ai_enabled",false)
	world.cam.position_smoothing_enabled = false
	world._update_camera()
	world.cam.force_update_scroll()
	assert(shell.set_display_mode(Shell.WINDOWED))
	await _frames(4)
	var rect := shell.game_rect()
	assert(rect.position.x > 0 and rect.position.y > 0 and rect.end.x < 1280 and rect.end.y < 800)
	assert(Vector2(shell.game_viewport.size) == rect.size)
	assert(root.mode == original_mode and world.actor == actor and world._fox == fox)
	assert(not shell.set_display_mode("LOCKED"))
	# Aim at actual game content through the host's window-offset mouse route.
	var local: Vector2 = shell.game_viewport.get_canvas_transform() * (fox.position-Vector2(0,36))
	_mouse(rect.position+local)
	await _frames(2)
	assert(world._aim_pointer.distance_to(local) < 2.0,"Mouse must be remapped into the real subviewport")
	assert(world.hud.activate_tool("wand"))
	assert(world.world_hit(local) == fox.entity_id)
	_aim_action(rect.position+local,KEY_Z)
	await _frames(2)
	assert(world._target == fox.entity_id,"Click through the viewport must open the real creature editor")
	_key(KEY_ESCAPE)
	await _frames(2)
	assert(world._target.is_empty())
	var target_before: String = world._target
	_mouse(Vector2(5,5),true)
	await _frames(2)
	assert(world._target == target_before,"Desktop click must not reach the game")
	assert(not world._aim_pointer.is_finite(),"Pointer exit should clear stale aim")
	# The game pause menu must still receive input inside the subviewport.
	_mouse(rect.position+Vector2(rect.size.x*.65,rect.size.y*.32),true)
	await _frames(2)
	_key(KEY_ESCAPE)
	await _frames(2)
	assert(paused and world._pause_menu.visible)
	var menu: Control = world._pause_menu
	_mouse(shell.game_rect().position+menu._buttons[3].get_global_rect().get_center(),true)
	await _frames(2)
	assert(menu._settings and menu._buttons[0].text == "Экран: оконный")
	_mouse(shell.game_rect().position+menu._buttons[0].get_global_rect().get_center(),true)
	await _frames(3)
	assert(shell.display_mode==Shell.FULLSCREEN and paused and root.mode==original_mode)
	assert(menu._buttons[0].text == "Экран: полный")
	_mouse(shell.game_rect().position+menu._buttons[0].get_global_rect().get_center(),true)
	await _frames(3)
	assert(shell.display_mode==Shell.WINDOWED and paused and root.mode==original_mode)
	_key(KEY_ESCAPE)
	await _frames(2)
	assert(paused and not menu._settings)
	_key(KEY_ESCAPE)
	await _frames(2)
	assert(not paused and not world._pause_menu.visible)
	# Keep actual game objects intact across a resolution change and return.
	root.size = Vector2i(1024,640)
	await _frames(4)
	# Godot's canvas_items stretch retains 1280x800 logical coordinates at
	# 1024x640 physical resolution; the rectangle follows the logical viewport.
	assert(root.size == Vector2i(1024,640))
	assert(shell.game_rect().end.x < root.get_visible_rect().size.x and Vector2(shell.game_viewport.size) == shell.game_rect().size)
	root.content_scale_size = Vector2i(1024,640)
	await _frames(4)
	assert(shell.game_rect().end.x < 1024 and Vector2(shell.game_viewport.size) == shell.game_rect().size)
	assert(shell.set_display_mode(Shell.FULLSCREEN))
	await _frames(4)
	assert(shell.game_rect().position == Vector2.ZERO and shell.game_rect().size == Vector2(1024,640))
	assert(world.actor == actor and world._fox == fox and root.mode == original_mode)
	print("PASS real subviewport, windowed/fullscreen, cursor offset, creature edit, exterior click, pause settings, resize, same world and OS mode")
	quit()

func _aim_action(point:Vector2,code:Key)->void:
	var move:=InputEventMouseMotion.new()
	move.position=point
	root.push_input(move,true)
	for down in [true,false]:
		var key:=InputEventKey.new()
		key.keycode=code
		key.physical_keycode=code
		key.pressed=down
		root.push_input(key,true)
