extends SceneTree

const Entry = preload("res://scenes/meadows/interface_demo.tscn")
var meadow


func _initialize() -> void:
	call_deferred("_test")


func _click(point: Vector2) -> void:
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.position = point
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		root.push_input(click, true)


func _footer(prefix: String) -> Button:
	for child in meadow.editor.get_children():
		if child is Button and child.tooltip_text.begins_with(prefix):
			return child
	return null


func _open(body) -> void:
	var point: Vector2 = meadow._hack_pick_rect(body).get_center()
	_aim_action(point,KEY_H)
	assert(meadow._target == body.entity_id and meadow.editor.visible)
	for i in 3:
		await process_frame


func _test() -> void:
	root.size = Vector2i(1280,800)
	meadow = Entry.instantiate()
	root.add_child(meadow)
	for i in 4:
		await physics_frame
	var fox = meadow._fox
	var luna = meadow.actor
	meadow.cam.position_smoothing_enabled = false
	fox.position = Vector2(700,474)
	fox.motion.reset_on_surface(fox.position, 0)
	luna.position = Vector2(610,474)
	luna.motion.reset_on_surface(luna.position, 0)
	assert(fox.set_parameter("behavior_mode","IDLE"))
	assert(fox.set_parameter("size",1.24))
	assert(fox.set_parameter("mass",18.0))
	var hue = preload("res://scripts/meadows/remote_fox_palette.gd")
	hue.install(meadow._fox_cel)
	assert(hue.apply(meadow._fox_cel,.65))
	var swatch: Color = meadow._fox_cel.material.get_shader_parameter("fur_mid")
	for i in 8:
		await physics_frame
	await _open(fox)
	var copy_button := _footer("Коп")
	assert(is_instance_valid(copy_button) and not copy_button.disabled, "Live fauna must expose the copy button")
	var before: Array[String] = meadow.entities.list_ids()
	_click(copy_button.get_global_rect().get_center())
	assert(not meadow.editor.visible and meadow.pause_world.mode.is_empty())
	var added: Array[String] = meadow.entities.list_ids().filter(func(id): return id not in before)
	assert(added.size() == 1 and meadow.entities.get_entity(fox.entity_id) == fox)
	var copy = meadow.entities.get_entity(added[0])
	assert(copy.get_script() == fox.get_script() and copy != fox)
	assert(copy.get_parameter("size") == fox.get_parameter("size") and copy.get_parameter("mass") == 18.0)
	assert(copy.get_parameter("alive") and not copy.stowed and copy.motion.grounded)
	assert(copy.position.distance_to(fox.position) >= copy.foot_radius() + fox.foot_radius())
	var copy_art: Sprite2D = meadow._visual_for_target(copy.entity_id)
	assert(copy_art.coat_palette == &"blend" and copy_art.material != meadow._fox_cel.material)
	assert(copy_art.material.get_shader_parameter("fur_mid") == swatch)
	assert(meadow.fire.bodies.has(copy))
	var copy_id: String = copy.entity_id
	luna.position = copy.position + Vector2(0, -76)
	luna.motion.reset_on_surface(luna.position,0)
	for i in 4:
		await physics_frame
	await _open(copy)
	var delete_button := _footer("Уда")
	assert(is_instance_valid(delete_button) and not delete_button.disabled)
	_click(delete_button.get_global_rect().get_center())
	assert(not meadow.editor.visible and meadow.pause_world.mode.is_empty())
	assert(meadow.entities.get_entity(copy_id) == null and not meadow.fire.bodies.has(copy))
	await process_frame
	assert(not is_instance_valid(copy) and meadow.entities.get_entity(fox.entity_id) == fox)
	# The authored fox, not just its copy, can be removed; world updates and
	# the minimap must not keep stale references to the original.
	var fox_id: String = fox.entity_id
	luna.position = fox.position + Vector2(0, -72)
	luna.motion.reset_on_surface(luna.position,0)
	for i in 4:
		await physics_frame
	await _open(fox)
	delete_button = _footer("Уда")
	_click(delete_button.get_global_rect().get_center())
	for i in 12:
		await physics_frame
	assert(not is_instance_valid(fox) and meadow.entities.get_entity(fox_id) == null)
	assert(not meadow.map_points().has(fox_id) and not meadow.editor.visible)
	print("MEADOWS FAUNA LIFECYCLE OK: click copy with independent mixed palette, safe placement, delete copy and original")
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
