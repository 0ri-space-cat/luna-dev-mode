extends SceneTree
# One F6 instance. Drive its actual movement/input and never replace scene state
# between chapters. Optional full-viewport recording is enabled by an env path.
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
var scene
var hud
var fox
var capture := OS.get_environment("MEADOWS_TOUR_CAPTURE")
var video_frame := 0
var tick := 0

func _initialize() -> void:
	call_deferred("_tour")

func _beat(label: String) -> void:
	print("TOUR %.2f — %s" % [tick/60.0,label])

func _frames(n: int) -> void:
	for i in n:
		await physics_frame
		tick += 1
		if not capture.is_empty() and tick % 2 == 0:
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg(capture.path_join("%05d.jpg"%video_frame),.91)
			video_frame += 1

func _key(k: Key, shift: bool = false) -> void:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.pressed = true
	ev.shift_pressed = shift
	scene._input(ev)

func _key_up(k: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.pressed = false
	scene._input(ev)

func _mouse(p: Vector2, down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.position = p
	ev.pressed = down
	scene._input(ev)

func _motion(p: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = p
	scene._input(ev)

func _click(p: Vector2) -> void:
	_motion(p)
	_mouse(p,true)
	_mouse(p,false)

func _screen(world: Vector2) -> Vector2:
	return scene.get_viewport().get_canvas_transform() * world

func _slot(i: int) -> Vector2:
	return hud.screen(hud.slot_rect(i).get_center())

func _drag(from: Vector2, to: Vector2) -> void:
	_motion(from)
	_mouse(from,true)
	await _frames(34 if scene._tool_press_age >= 0.0 else 8)
	for i in range(1,13):
		_motion(from.lerp(to,float(i)/12.0))
		await _frames(2)
	_mouse(to,false)
	await _frames(12)

func _look(d: Vector2) -> void:
	_motion(_screen(scene.actor.position+d.normalized()*110.0))

func _walk(d: Vector2, frames: int, sprint: bool = false, aim: Vector2 = Vector2.ZERO) -> void:
	scene.set_test_input(d,sprint)
	for i in frames:
		_look(d if aim.is_zero_approx() else aim)
		await _frames(1)

func _near_fox(distance: float) -> void:
	for i in 360:
		var delta: Vector2 = fox.position - scene.actor.position
		_look(delta)
		if delta.length() <= distance and fox.motion.grounded:
			break
		scene.set_test_input(Vector2(delta.x,delta.y/.72).normalized())
		await _frames(1)
	scene.set_test_input(Vector2.ZERO)
	await _frames(10)
	var remaining: Vector2 = fox.position - scene.actor.position
	_look(remaining)
	await _frames(3)
	assert(remaining.length()<distance+4.0, "approach failed: %s"%remaining)

func _go(goal: Vector2) -> void:
	for i in 240:
		var delta: Vector2 = goal-scene.actor.position
		_look(fox.position-scene.actor.position)
		if delta.length() < 7.0:
			break
		scene.set_test_input(Vector2(delta.x,delta.y/.72).normalized())
		await _frames(1)
	scene.set_test_input(Vector2.ZERO)
	await _frames(14)
	assert(scene.actor.position.distance_to(goal) < 11.0)

func _switch(key: String, on: bool) -> void:
	for tab: String in scene.editor.entries:
		for field: Dictionary in scene.editor.entries[tab]:
			if field["id"] == key:
				scene.editor.show_tab(tab)
				await _frames(16)
				scene.editor.controls[key].button_pressed = on
				await _frames(12)
				return
	assert(false, "Missing edit field: "+key)

func _tour() -> void:
	root.content_scale_size = Vector2i(1280,720)
	root.size = Vector2i(1280,720)
	if not capture.is_empty():
		DirAccess.make_dir_recursive_absolute(capture)
	scene = Entry.instantiate()
	root.add_child(scene)
	await physics_frame
	hud = scene.hud
	fox = scene.entities.get_entity("MEADOWS_FOX")
	var initial := Vector2(505,435)
	scene.actor.position = initial
	scene.actor.motion.reset_on_surface(initial,0.0)
	scene.cam.position_smoothing_enabled = false
	await physics_frame
	_beat("восемь направлений ходьбы")
	await _frames(24)
	var checked := []
	for i in 8:
		var d := Vector2.from_angle(PI*i/4.0)
		await _walk(d,30)
		var heading: StringName = scene.moon.DIRECTIONS[i]
		var expected := "empty/walk/%s"%heading
		var art: bool = scene.moon.source_key == expected and scene.moon.visual_state == "walk"
		assert(art, "Expected live walk, not a held idle: "+expected)
		if art:
			checked.append(heading)
	scene.set_test_input(Vector2.ZERO)
	await _frames(12)
	print("TOUR walk banks: ",checked)
	_beat("бег и шаг независимо от указателя")
	await _walk(Vector2.RIGHT,41,true)
	assert(scene.actor.sprinting and scene.moon.visual_state == "run")
	await _walk(Vector2.LEFT,36,false,Vector2.RIGHT)
	assert(scene.moon.direction==&"west")
	scene.set_test_input(Vector2.ZERO)
	await _frames(16)

	_beat("карта, круг и каталог артефактов")
	_key(KEY_M)
	assert(hud.map_large)
	await _frames(54)
	_key(KEY_ESCAPE)
	_click(hud.tool_center())
	assert(hud.wheel_open)
	await _frames(43)
	var hub: Vector2 = hud.screen(hud.wheel_center())
	_motion(hub)
	await _frames(17)
	_click(hub)
	assert(hud.catalog_open and hud.available_tools.size()==19 and hud.available_tools.has("remote"))
	await _frames(80)
	_key(KEY_ESCAPE)
	assert(not hud.catalog_open)

	_beat("рюкзак, пончик и палочка")
	var bag: Vector2 = hud.screen(hud.bag_rect().get_center())
	_key(KEY_I)
	assert(hud.bag_open)
	await _frames(24)
	_mouse(_slot(1),true)
	assert(not scene._drag_id.is_empty())
	_key(KEY_I)
	assert(not hud.bag_open and scene._drag_id.is_empty() and hud.slot_selected == -1)
	_mouse(_slot(3),false)
	assert(hud.items[1]=="DONUT", "Closing mid-drag must leave the donut in its pocket.")
	_key(KEY_I)
	assert(hud.bag_open)
	await _frames(8)
	await _drag(_slot(1),_slot(3))
	assert(hud.items[3]=="DONUT")
	var ground: Vector2 = scene.actor.position + Vector2(-60,9)
	_look(Vector2.LEFT)
	await _frames(4)
	await _drag(_slot(3),_screen(ground))
	var donut = scene.entities.get_entity("DONUT")
	assert(not donut.stowed)
	for tick: int in 115:
		await physics_frame
		if donut.motion.grounded: break
	assert(donut.motion.grounded)
	var donut_art := donut.get_meta("loose_art") as Sprite2D
	await _drag(donut_art.get_global_transform_with_canvas().origin,_slot(4))
	assert(donut.stowed and hud.items[4]=="DONUT")
	await _drag(hud.tool_center(),_screen(ground+Vector2(-7,50)))
	assert(not scene.projection.carried)
	for tick: int in 70:
		await physics_frame
		if scene._wand_drop_motion.grounded: break
	assert(scene._wand_drop_motion.grounded)
	await _drag(scene._ground_wand.get_global_transform_with_canvas().origin,hud.tool_center())
	assert(scene.projection.carried)
	_click(bag)
	await _frames(18)

	_beat("выделение лисички, редактор и пауза мира")
	await _near_fox(26.0)
	_aim_action(scene._hack_pick_rect(fox).get_center(),KEY_H)
	assert(scene.editor.visible and scene._target=="MEADOWS_FOX")
	var old_water: int = scene._fall_frames[0].frame
	await _frames(50)
	assert(scene._fall_frames[0].frame==old_water)
	await _switch("rideable",true)
	await _switch("pickable",true)
	await _switch("ai_enabled",false)
	scene.editor.submitted.emit(scene.editor.id,scene.editor.pending.duplicate())
	assert(fox.get_parameter("rideable") and fox.get_parameter("pickable") and scene.pause_world.mode.is_empty())
	await _frames(20)
	_beat("езда и переноска")
	_look(fox.position-scene.actor.position)
	await _frames(3)
	_key(KEY_R)
	assert(scene.actor.is_riding())
	await _walk(Vector2.RIGHT,31)
	scene.set_test_input(Vector2.ZERO)
	await _frames(8)
	_key(KEY_R)
	assert(not scene.actor.is_riding())
	await _frames(17)
	await _near_fox(25.0)
	_key(KEY_F)
	assert(fox.is_carried_by(scene.actor))
	await _walk(Vector2(-1,-.38),36)
	scene.set_test_input(Vector2.ZERO)
	await _frames(15)
	_key(KEY_F)
	assert(not fox.is_carried_by(scene.actor))
	await _frames(25)
	# Back away to a measured distance inside the real floor-wind corridor.
	await _go(fox.position+Vector2(-145 if fox.position.x>475 else 145,0))
	print("TOUR spell distance: ",scene.actor.position.distance_to(fox.position))

	_beat("молния, ветер, лёд и огонь")
	_key(KEY_ENTER)
	assert(scene.tool_window.visible)
	await _frames(46)
	_key(KEY_ESCAPE)
	var last_health: int = fox.get_parameter("health")
	for slot in [2,3,1,0]:
		_key(KEY_1+slot)
		assert(scene.magic.selected==slot)
		var before: Vector2 = fox.position
		var p := _screen(fox.position-Vector2(0,39))
		assert(hud.hit(p).is_empty())
		_motion(p)
		var modifier:=InputEventKey.new()
		modifier.keycode=KEY_SHIFT
		modifier.physical_keycode=KEY_SHIFT
		modifier.pressed=true
		scene._input(modifier)
		_key(KEY_Q)
		modifier.pressed=false
		scene._input(modifier)
		assert(scene.fire.clock>=0.0, "cast rejected: %s distance %.1f"%[slot,scene.actor.position.distance_to(fox.position)])
		await _frames(58)
		if slot==3:
			assert(scene.fire.terminal==&"gust" and fox.position.distance_to(before)>2.0)
		else:
			assert(scene.fire.last_receiver==&"MEADOWS_FOX","spell %s missed (%s)"%[slot,scene.fire.terminal])
		if slot==2:
			assert(fox.get_parameter("health")<last_health)
		if slot==1:
			assert(fox.thermal_state.get("mode")=="frozen")
			await _frames(420)
	await _frames(54)
	assert(fox.thermal_state.get("mode")=="burn")
	_beat("готово")
	scene.queue_free()
	await process_frame
	print("MEADOWS UNIFIED TOUR OK")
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
