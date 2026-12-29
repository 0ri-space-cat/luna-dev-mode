extends SceneTree

const Entry = preload("res://scenes/meadows/interface_demo.tscn")
var meadow
var out := OS.get_environment("MEADOWS_METER_PROOF")


func _initialize() -> void:
	call_deferred("_test")


func _step(count: int) -> void:
	for i in count:
		await physics_frame


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event,true)


func _aim(point: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	root.push_input(event,true)


func _click(point: Vector2) -> void:
	for down: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = point
		root.push_input(event,true)


func _capture(name: String) -> void:
	if out.is_empty():
		return
	await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(out.path_join(name + ".png")) == OK)


func _open(id: String) -> void:
	var empty := root.get_visible_rect().size * Vector2(.42,.64)
	assert(meadow.press_tab(empty))
	meadow.hold_step(3.1)
	_click(meadow.hud.screen(meadow.hud.anchor_for(id)))
	assert(meadow._target == id and meadow.editor.visible)


func _submit(id: String, field: String, value: int) -> void:
	var slider := meadow.editor.controls[field] as Range
	assert(is_instance_valid(slider))
	slider.value = value
	assert(meadow.commit_target(id,meadow.editor.pending.duplicate()))


func _test() -> void:
	root.size = Vector2i(1024,640) if OS.has_environment("METER_COMPACT") else Vector2i(1280,800)
	meadow = Entry.instantiate()
	root.add_child(meadow)
	await _step(3)
	var luna = meadow.actor
	var hud = meadow.hud
	var fox = meadow._fox
	luna.position = Vector2(585,470)
	luna.motion.reset_on_surface(luna.position,0.0)
	fox.position = Vector2(750,525)
	fox.motion.reset_on_surface(fox.position,0.0)
	assert(fox.set_parameter("behavior_mode","IDLE"))
	meadow.cam.position_smoothing_enabled = false
	await _step(3)
	var screen_aim: Vector2 = root.get_canvas_transform() * (luna.position + Vector2(112,5))
	assert(meadow.magic.select(0))
	_open("MANA")
	assert(not meadow.commit_target("MANA",{"MANA":-1}))
	assert(not meadow.commit_target("MANA",{"MANA":9.75}))
	_submit("MANA","MANA",0)
	assert(meadow.mana == 0.0)
	_aim(screen_aim)
	_click(screen_aim)
	await _step(3)
	assert(meadow.fire.clock < 0 and not is_instance_valid(meadow.fire.shot) and meadow.fire.releases == 0)
	await _capture("01-маны-нет")
	await _step(157)
	assert(meadow.mana >= 10.0 and meadow.mana < 11.5)
	var before: float = meadow.mana
	_click(screen_aim)
	assert(meadow.fire.clock < 0.0)
	var cast := InputEventKey.new()
	cast.keycode = KEY_Q
	cast.pressed = true
	var modifier:=InputEventKey.new()
	modifier.keycode=KEY_SHIFT
	modifier.physical_keycode=KEY_SHIFT
	modifier.pressed=true
	root.push_input(modifier,true)
	root.push_input(cast,true)
	cast.pressed=false
	root.push_input(cast,true)
	modifier.pressed=false
	root.push_input(modifier,true)
	assert(meadow.fire.clock >= 0.0)
	for i in 28:
		await physics_frame
		if meadow.fire.releases > 0:
			break
	assert(meadow.fire.releases == 1 and meadow.mana < before-8.0 and meadow.mana >= 0.0)
	await _capture("02-каст")
	await _step(75)
	assert(meadow.fire.releases == 1)
	_open("MANA")
	_submit("MANA","MANA",100)
	assert(meadow.mana == 100.0)
	# Measure the real body on the rendered Meadows path, not only the bar.
	_open("STAMINA")
	assert(not meadow.commit_target("STAMINA",{"STAMINA":2.5}))
	_submit("STAMINA","STAMINA",3)
	meadow.set_test_input(Vector2.RIGHT,true)
	await _step(11)
	assert(luna.sprinting)
	var first_run: float = meadow.stamina
	await _step(3)
	assert(meadow.stamina < first_run)
	var running: float = luna.velocity.length()
	await _step(20)
	assert(not luna.sprinting and meadow._effort_exhausted)
	assert(luna.velocity.length() < running*.8)
	await _capture("03-переход-на-шаг")
	await _step(12)
	assert(not luna.sprinting and meadow.stamina > 0.0)
	meadow.set_test_input(Vector2.ZERO,false)
	await _step(2)
	assert(not meadow._effort_exhausted)
	meadow.set_test_input(Vector2.LEFT,true)
	await _step(11)
	assert(luna.sprinting)
	meadow.set_test_input(Vector2.ZERO,false)
	await _step(9)
	_open("STAMINA")
	_submit("STAMINA","STAMINA",100)
	assert(meadow.stamina == 100.0)
	var camera_zoom: Vector2 = meadow.cam.zoom
	var r0: Rect2 = hud.map_rect()
	var clock0: Rect2 = hud.clock_rect()
	var prev := r0
	await _capture("04-карта-0")
	for step: int in [1,2,3]:
		_open("MINIMAP")
		assert(not meadow.commit_target("MINIMAP",{"ZOOM":4}))
		assert(not meadow.commit_target("MINIMAP",{"ZOOM":2.5}))
		_submit("MINIMAP","ZOOM",step)
		var r: Rect2 = hud.map_rect()
		assert(r.size.x > prev.size.x and is_equal_approx(r.end.x,r0.end.x))
		assert(not hud.clock_rect().intersects(r) and hud.hit(r.get_center()) == "MINIMAP")
		assert(meadow.cam.zoom == camera_zoom)
		prev = r
	await _step(2)
	var map: Rect2 = hud.map_rect()
	assert(hud.clock_rect().position.y > clock0.position.y)
	assert(map.has_point(hud.map_screen_point(luna.position)))
	var player_anchor: Vector2 = hud._map_player_icon.position + hud._map_player_icon.size * Vector2(.5,.91)
	assert(player_anchor.distance_to(hud.map_screen_point(luna.position)) < 1.0)
	await _capture("05-карта-3")
	_key(KEY_M)
	assert(hud.map_large)
	_key(KEY_ESCAPE)
	assert(not hud.map_large and hud.zoom_steps == 3)
	_open("MINIMAP")
	_submit("MINIMAP","ZOOM",0)
	assert(hud.map_rect() == r0 and hud.clock_rect() == clock0)
	print("MEADOWS METERS OK: mana recovery and spell threshold; real sprint, exhaustion and recovery; all map steps and reset")
	quit(0)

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
