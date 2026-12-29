extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
var meadow
var fire
var wood
var stone

func _initialize() -> void:
	call_deferred("_test")

func _frames(count: int) -> void:
	for i in count:
		await physics_frame

func _to_screen(p: Vector2) -> Vector2:
	return meadow.get_viewport().get_canvas_transform() * p

func _test() -> void:
	meadow = Entry.instantiate()
	meadow.qa_maple_enabled = true
	meadow.qa_wood_enabled = true
	meadow.qa_stone_enabled = true
	root.add_child(meadow)
	await _frames(3)
	fire = meadow.fire
	wood = meadow.entities.get_entity(String(fire.WOOD))
	stone = meadow.entities.get_entity(String(fire.STONE))
	assert(wood != null and stone != null)
	assert(not wood.get_parameter("alive") and not stone.get_parameter("alive"))
	assert(wood.body_height() >= 53.0)
	var stack := _to_screen(Vector2(545,413))
	# Drive the actual button handler: HUD claims clicks before the world.
	var input := InputEventMouseButton.new()
	input.button_index = MOUSE_BUTTON_WHEEL_UP
	input.pressed = true
	input.position = stack
	meadow._input(input)
	assert(meadow.magic.selected == 3)
	input.button_index = MOUSE_BUTTON_WHEEL_DOWN
	meadow._input(input)
	assert(meadow.magic.selected == 0)
	input.button_index = MOUSE_BUTTON_LEFT
	input.position = meadow.hud.spell_center(1)
	meadow._input(input)
	assert(meadow.magic.selected == 1 and fire.clock < 0.0)
	input.position = meadow.hud.spell_center(0)
	meadow._input(input)
	assert(meadow.magic.selected == 0 and fire.clock < 0.0)
	input.position = meadow.hud.screen(meadow.hud.bag_rect().get_center())
	meadow._input(input)
	input.position = meadow.hud.screen(meadow.hud.slot_rect(0).get_center())
	meadow._input(input)
	assert(meadow.hud.slot_selected == 0 and fire.clock < 0.0)
	input.position = meadow.hud.screen(meadow.hud.bag_rect().get_center())
	meadow._input(input)
	input.position = stack
	input.pressed = false
	meadow._input(input)
	assert(fire.clock < 0.0, "release is not a spell input")
	input.pressed = true
	meadow._input(input)
	assert(fire.clock < 0.0, "LMB must not start a spell")
	var cast := InputEventKey.new()
	cast.keycode = KEY_Q
	cast.pressed = true
	var modifier:=InputEventKey.new()
	modifier.keycode=KEY_SHIFT
	modifier.physical_keycode=KEY_SHIFT
	modifier.pressed=true
	meadow._input(modifier)
	meadow._input(cast)
	cast.pressed=false
	meadow._input(cast)
	modifier.pressed=false
	meadow._input(modifier)
	assert(fire.clock >= 0.0, "Q starts the physical cast toward the pointer")
	assert(not meadow.request_cast_at(stack),"duplicate windup")
	assert(fire.releases == 0 and meadow.mana == 100.0)
	for i in 20:
		await physics_frame
		if fire.releases == 1:break
	assert(fire.releases == 1 and is_equal_approx(meadow.mana,90.0),"mana consumed once on release")
	assert(meadow.moon.visual_state == "cast" and not meadow.moon.flip_empty_motion_x)
	assert(not meadow.request_cast_at(stack),"cooldown")
	assert(is_instance_valid(fire.shot))
	assert(fire.fx.start.distance_to(fire.shot.projected_position()) <= 24.0,"VFX starts at real projectile")
	assert(is_equal_approx(fire.shot.effects[0]["value"],meadow.magic.power(0)))
	meadow.hud.surveying = true
	assert(meadow.open_target("MINIMAP"))
	var before: Vector2 = fire.shot.position
	var height: float = fire.shot.motion.elevation
	var water: float = meadow._water_seconds
	await _frames(23)
	assert(is_instance_valid(fire.shot) and fire.shot.position == before and fire.shot.motion.elevation == height)
	assert(meadow._water_seconds == water and fire.terminal.is_empty())
	meadow.close_target()
	await _frames(38)
	assert(fire.terminal == &"body" and fire.last_receiver == fire.WOOD,"physical wood contact")
	assert(wood.thermal_state.get("mode") == "burn")
	assert(not wood.get_parameter("alive") and stone.thermal_state.is_empty())
	var ash_time: float = wood.thermal_state["remaining"]
	assert(ash_time < 8.0 and ash_time > 7.0)
	await _frames(40)
	assert(meadow._water_seconds > water)
	assert(meadow.request_cast_at(_to_screen(Vector2(559,492))))
	await _frames(54)
	assert(fire.terminal == &"body" and fire.last_receiver == fire.STONE,"physical stone contact")
	assert(stone.thermal_state.is_empty(),"stone cannot burn")
	await _frames(25)
	assert(meadow.request_cast_at(_to_screen(Vector2(600,377))))
	await _frames(57)
	assert(fire.terminal == &"ground" and fire.last_receiver.is_empty(),"miss does not hit a body")
	await _frames(38)

	meadow.mana = 1.0
	assert(not meadow.request_cast_at(stack))
	meadow.mana = 100.0
	meadow.projection.carried = false
	assert(not meadow.request_cast_at(stack))
	meadow.projection.carried = true
	assert(meadow.request_cast_at(_to_screen(meadow.actor.position + Vector2(18,0))),"close nonzero input starts a directional cast")
	meadow.hud.surveying = true
	assert(meadow.open_target("MINIMAP"))
	await _frames(20)
	meadow.close_target()
	await _frames(25)
	assert(fire.releases == 3 and meadow.mana == 100.0,"opening cancels pre-release; no queued cast")
	assert(meadow.request_cast_at(stack))
	meadow.projection.carried = false
	await _frames(25)
	meadow.projection.carried = true
	assert(fire.releases == 3 and meadow.mana == 100.0)

	meadow.actor.position = Vector2(885,440)
	await _frames(50)
	assert(meadow.request_cast_at(_to_screen(Vector2(1190,435))))
	await _frames(53)
	assert(fire.terminal == &"wall" and fire.last_receiver.is_empty(),"in-flight collision with the east boundary")
	assert(fire.impact_pos.x <= 1140.0)
	await _frames(30)
	meadow.actor.position = Vector2(1084,443)
	await _frames(33)
	assert(meadow.request_cast_at(_to_screen(Vector2(1220,443))))
	await _frames(39)
	assert(fire.terminal == &"wall" and not is_instance_valid(fire.shot),"wand cannot launch beyond a nearby wall")
	assert(fire.impact_pos.x <= 1140.0)
	await _frames(160)
	assert(wood.thermal_state.is_empty(),"thermal reaction expires normally")
	print("MEADOWS FIRE OK: release, single debit, actual wood/stone/ground/wall contact, expiry, no tool/mana, close-click casting, pause/cancel and resume")
	meadow.queue_free()
	await process_frame
	quit(0)
