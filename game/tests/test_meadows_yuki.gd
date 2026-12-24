extends "res://tests/test_meadows_notebook.gd"

const Router = preload("res://scripts/runtime2d/location_router_2d.gd")
const Waves = preload("res://scripts/meadows/yuki_cat_waves.gd")


func _graph() -> void:
	var router := Router.new()
	for name in ["A","B","C","Hidden","Locked","Denied"]:
		assert(router.register_location(name,Entry.resource_path,{"entry":Vector2.ZERO},1 if name == "Denied" else 0))
		assert(router.register_door("to"+name,name))
	var doors := [{"id":"toB","source":"A"},{"id":"toB","source":"A"},{"id":"toA","source":"A"},
		{"id":"toHidden","source":"A","hidden":true},{"id":"toLocked","source":"A","locked":true},
		{"id":"toDenied","source":"A"},{"id":"noDoor","source":"A"},{"id":"toC","source":"B"}]
	var waves := Waves.new()
	var entry := {"enabled":true,"elapsed":0.0,"program":{"trigger":{"minutes":1}}}
	var seen := {}
	var place := func(id):
		assert(not seen.has(id))
		seen[id] = waves.room
		return true
	waves.advance(entry,1,"A",router,doors,place)
	assert(seen.values() == ["A"] and waves.pending.keys() == ["B"] and waves.pending.B.size() == 1)
	var reservation: String = waves.pending.B.front()
	waves.advance(entry,.6,"A",router,doors,place)
	waves.advance(entry,.2,"B",router,doors,place)
	assert(seen[reservation] == "B" and seen.size() == 2 and waves.pending.is_empty())
	waves.enter("A",place)
	waves.enter("B",place)
	assert(seen.size() == 2)
	waves.advance(entry,.2,"B",router,doors,place)
	assert(seen.size() == 3 and waves.pending.keys() == ["C"])
	var attempts := []
	var blocked := func(id):
		attempts.append(id)
		return false
	waves.enter("C",blocked)
	waves.enter("C",blocked)
	assert(attempts.size() == 1)
	for i in 50:
		waves.advance(entry,1,"A",router,doors,place)
	assert(waves.pending.B.size() == 4 and seen.values().count("A") == Waves.PER_ROOM)
	print("YUKI GRAPH OK")


func _wait_frames(n: int) -> void:
	for i in n:
		await physics_frame


func _test() -> void:
	_graph()
	var world := Entry.instantiate()
	world.qa_placeholder_cat = true
	root.add_child(world)
	await _wait_frames(3)
	var book = world.notebook
	var luna = world.actor
	var fox = world._fox
	assert(world.hud.activate_tool("laptop"))
	_key(world,KEY_ENTER)
	await _button(book,"new")
	await _button(book,"then")
	await _capture("action.png")
	await _button(book,"return")
	await _button(book,"back")
	await _button(book,"jump")
	await _button(book,"target")
	await _button(book,"species_player")
	await _button(book,"scope_one")
	var pos := _art_point(world,"LUNA")
	_aim(world,pos)
	_click(world,pos,true)
	assert(book.target_id == luna.entity_id)
	await _button(book,"code")
	book._code.text = "when  actor . jumped  then set Actor . gravity_scale = 0"
	await _button(book,"done")
	await _capture("float.png")
	await _button(book,"install")
	await _button(book,"back")
	await _button(book,"toggle_BOOK")
	_key(world,KEY_ESCAPE)
	_key(world,KEY_SPACE)
	assert(luna.gravity_scale == 1 and not luna.motion.grounded)
	await _wait_frames(70)
	assert(luna.motion.grounded)
	_key(world,KEY_ENTER)
	await _button(book,"toggle_BOOK")
	_key(world,KEY_ESCAPE)
	_key(world,KEY_SPACE)
	assert(luna.gravity_scale == 0 and fox.gravity_scale == 1)
	_key(world,KEY_SPACE)
	assert(book.runs == 1)
	await _wait_frames(42)
	var height: float = luna.motion.elevation
	assert(height > 30 and height < 100 and is_zero_approx(luna.motion.vertical_speed),str(height))
	var start: Vector2 = luna.position
	world._driven = true
	world._route_input = Vector2.RIGHT
	await _wait_frames(30)
	world._route_input = Vector2.ZERO
	assert(luna.position.x > start.x + 10 and is_equal_approx(height,luna.motion.elevation))
	await _capture("air.png")
	_key(world,KEY_ENTER)
	await _button(book,"toggle_BOOK")
	assert(luna.gravity_scale == 1 and luna.motion.elevation > height-5)
	_key(world,KEY_ESCAPE)
	await _wait_frames(50)
	assert(luna.motion.grounded)
	_key(world,KEY_ENTER)
	await _button(book,"toggle_BOOK")
	_key(world,KEY_ESCAPE)
	_key(world,KEY_SPACE)
	assert(luna.set_parameter("gravity_scale",.7))
	_key(world,KEY_ENTER)
	await _button(book,"delete_BOOK")
	assert(is_equal_approx(luna.gravity_scale,.7))
	await _button(book,"cats")
	await _capture("cat_cards.png")
	await _button(book,"install")
	assert(book.waves.created.is_empty())
	_key(world,KEY_ESCAPE)
	await _wait_frames(64)
	assert(book.waves.created.size() == 1,str(book.waves.created))
	var cat = world.entities.get_entity(book.waves.created.keys()[0])
	assert(cat.record.category == "cat" and cat.get_parameter("alive"))
	await _capture("cat.png")
	_key(world,KEY_ENTER)
	await _button(book,"toggle_BOOK")
	_key(world,KEY_ESCAPE)
	await _wait_frames(80)
	assert(book.waves.created.size() == 1 and is_instance_valid(cat))
	var donut = world.entities.get_entity("DONUT")
	world.hud.bag_open = true
	var point := _drop_point(world,donut)
	_drop(world,donut,point)
	for tick: int in 115:
		await physics_frame
		if donut.motion.grounded: break
	assert(donut.motion.grounded)
	world.hud.bag_open = false
	_aim(world,_art_point(world,"DONUT"))
	assert(world._preview_body(_art_point(world,"DONUT")).entity_id == "DONUT")
	_click(world,_art_point(world,"DONUT"),true)
	assert(book.mode == "transfer")
	await _drag_script(book,"BOOK")
	assert(donut.get_meta("yuki_scripts").DONUT.name == "Котопокалипсис")
	# Copies have no desktop app. The physical carrier is where they are managed.
	await _button(book,"toggle_DONUT")
	assert(not book.installed.DONUT.enabled and not book.installed.BOOK.enabled)
	await _button(book,"toggle_DONUT")
	assert(book.installed.DONUT.enabled and not book.installed.BOOK.enabled)
	assert(book.installed.BOOK.name == "Котопокалипсис" and not donut.get_parameter("alive"))
	_key(world,KEY_ESCAPE)
	await _wait_frames(64)
	assert(book.waves.created.size() == 2)
	_aim(world,_art_point(world,"DONUT"))
	_click(world,_art_point(world,"DONUT"),true)
	assert(book.mode == "transfer")
	await _button(book,"delete_DONUT")
	assert(donut.get_meta("yuki_scripts").is_empty() and book.installed.size() == 1)
	_key(world,KEY_ESCAPE)
	_key(world,KEY_ENTER)
	await _button(book,"new")
	await _button(book,"then")
	await _button(book,"float")
	await _button(book,"target")
	await _button(book,"species_fox")
	await _button(book,"scope_one")
	_click(world,_art_point(world,fox.entity_id),true)
	assert(book.target_id == fox.entity_id)
	await _button(book,"install")
	_key(world,KEY_ESCAPE)
	for i in 600:
		if fox.gravity_scale == 0:
			break
		await physics_frame
	assert(fox.gravity_scale == 0 and is_equal_approx(luna.gravity_scale,.7))
	world.queue_free()
	await process_frame
	print("YUKI MEADOWS OK")
	quit()
