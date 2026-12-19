extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")

var meadow
var fox
const ORIGIN := Vector2(525,470)

func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	meadow = Entry.instantiate()
	root.add_child(meadow)
	await physics_frame
	fox = meadow._fox
	meadow.actor.position = Vector2(652,470)
	meadow.actor.motion.reset_on_surface(meadow.actor.position,0.0)
	_reset_subject()
	assert(_edit({"ai_enabled":false,"size":1.0, "gravity_scale":1.0,"bounciness":0.0,"mass":1.0}))
	var radius: float = fox.foot_radius()
	assert(_edit({"size":1.02}))
	assert(absf(fox.foot_radius() / radius - 1.02) < .02)
	assert(_edit({"size":2.0}))
	assert(fox.foot_radius() >= 1.9 * radius)
	assert(_edit({"size":1.0,"mass":1.02}))
	var ordinary_push := _push_sample()
	assert(_edit({"mass":4.0}))
	var heavy_push := _push_sample()
	assert(ordinary_push > heavy_push * 3.0 and heavy_push > 0.0, "The same shove moves a lighter body farther")
	assert(_edit({"mass":1.0,"gravity_scale":1.0}))
	var normal_height := await _jump_sample()
	assert(_edit({"gravity_scale":1.02}))
	var fine_height := await _jump_sample()
	assert(absf(fine_height - normal_height) < 3.0, "One gravity step must feel small")
	var frame_dir := OS.get_environment("MEADOWS_PHYSICS_CAPTURES")
	if not frame_dir.is_empty():
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(frame_dir + "/01-gravity-one-step.png") == OK)
	assert(_edit({"gravity_scale":0.0}))
	var float_height := await _jump_sample()
	assert(float_height > normal_height * 1.35, "Zero gravity changes real upward motion, not only the number")
	var capture := OS.get_environment("MEADOWS_PHYSICS_CAPTURES")
	if not capture.is_empty():
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(capture + "/02-zero-gravity.png") == OK)
	assert(_edit({"gravity_scale":1.0,"bounciness":0.0}))
	var flat := await _bounce_sample()
	assert(_edit({"bounciness":0.8}))
	var spring := await _bounce_sample()
	assert(flat < 3.0 and spring > 60.0, "The changed coefficient produces a real rebound")
	assert(_edit({"bounciness":0.0,"gravity_scale":1.0,"mass":1.0,"size":1.0}))
	print("MEADOWS LIVE PHYSICS OK: resize radius, matched mass shove, fine/zero gravity trajectories, impact rebound, restore")
	meadow.queue_free()
	await process_frame
	quit(0)


func _edit(values: Dictionary) -> bool:
	_reset_subject()
	if not meadow._open_ordinary_item(meadow._hack_pick_rect(fox).get_center()):
		return false
	var ok: bool = meadow.commit_target(fox.entity_id,values)
	return ok


func _reset_subject() -> void:
	fox.position = ORIGIN
	fox.direction = Vector2.ZERO
	fox._impulse_velocity = Vector2.ZERO
	fox.motion.reset_on_surface(ORIGIN,0.0)


func _push_sample() -> float:
	_reset_subject()
	assert(fox.apply_impulse(Vector2(100,0)))
	return fox._impulse_velocity.length()


func _jump_sample() -> float:
	_reset_subject()
	fox.jump()
	var apex: float = 0.0
	for i in 30:
		await physics_frame
		apex = maxf(apex,fox.motion.elevation)
	return apex


func _bounce_sample() -> float:
	_reset_subject()
	fox.motion.elevation = 42.0
	fox.motion.grounded = false
	fox.motion.vertical_speed = -70.0
	var strongest: float = 0.0
	for i in 40:
		await physics_frame
		strongest = maxf(strongest,fox.motion.vertical_speed)
	return strongest
