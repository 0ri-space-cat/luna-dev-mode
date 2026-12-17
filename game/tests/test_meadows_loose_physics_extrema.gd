extends SceneTree

const Entry = preload("res://scenes/meadows/interface_demo.tscn")
const SUBJECT := Vector2(525,470)
var world


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	root.size = Vector2i(1280,800)
	world = Entry.instantiate()
	root.add_child(world)
	await physics_frame
	world.actor.position = SUBJECT + Vector2(130,0)
	world.actor.motion.reset_on_surface(world.actor.position,0.0)
	# Exercise the real world path shared by printed and workshop items.
	var donut = world.create_meadow_consumable("QA_DONUT","DONUT",SUBJECT,0.0)
	var potion = world.create_meadow_consumable("QA_POTION","ALC-R12",SUBJECT+Vector2(-70,0),0.0)
	if not _check(is_instance_valid(donut) and is_instance_valid(potion),"loose items spawned"):
		return
	for body in [donut,potion]:
		var radius: float = body.foot_radius()
		var original_mass: float = body.get_parameter("mass")
		var original_size: float = body.get_parameter("size")
		var art: Sprite2D = body.get_meta(&"loose_art")
		var original_art: float = art.scale.x
		var starting := {"size":original_size,"mass":original_mass,"gravity_scale":body.get_parameter("gravity_scale"),
			"bounciness":body.get_parameter("bounciness")}
		var edited := {"size":2.0,"mass":1000.0,"gravity_scale":3.0,"bounciness":1.0}
		if not _check(_open(body) and world.commit_target(body.entity_id,edited),"valid large/heavy edit"):
			return
		world._sync_loose_item_art()
		if not _check(is_equal_approx(body.foot_radius()/radius,2.0/original_size) and
				is_equal_approx(art.scale.x/original_art,2.0/original_size),"world art and footprint scale together"):
			return
		if not _check(body.apply_impulse(Vector2(50,0)) and is_equal_approx(body._impulse_velocity.x,.05),"heavy body resisted shove"):
			return
		body._impulse_velocity = Vector2.ZERO
		body.motion.grounded = false
		body.motion.elevation = 50.0
		body.motion.vertical_speed = 0.0
		for i in 4: await physics_frame
		if not _check(body.motion.vertical_speed < -50.0,"maximum gravity physically accelerates falling"):
			return
		_reset(body)
		var less := {"size":original_size,"mass":.05,"gravity_scale":0.0,"bounciness":0.0}
		if not _check(_open(body) and world.commit_target(body.entity_id,less),"valid light/weightless edit"):
			return
		if not _check(body.apply_impulse(Vector2(5,0),3.0) and is_equal_approx(body._impulse_velocity.x,100.0),"light body moves from small shove"):
			return
		body._impulse_velocity = Vector2.ZERO
		var initial_height: float = body.motion.elevation
		for i in 4: await physics_frame
		if not _check(body.motion.elevation > initial_height and is_equal_approx(body.motion.vertical_speed,60.0),"weightless body continues upward"):
			return
		_reset(body)
		if not _check(_open(body) and world.commit_target(body.entity_id,starting),"valid return"):
			return
		# Normal size fits; double-size overlaps Luna. A staged change before
		# SIZE must not mutate the body or history when the placement is refused.
		world.actor.position = body.position + Vector2(24,0)
		world.actor.motion.reset_on_surface(world.actor.position,0.0)
		if not _check(_open(body),"nearby item editor open"):
			return
		var audits: int = world.commands.get_audit_log().size()
		if not _check(not world.commit_target(body.entity_id,{"mass":3.0,"size":2.0}),"overlapping enlargement rejected"):
			return
		if not _check(is_equal_approx(float(body.get_parameter("mass")),original_mass) and
				is_equal_approx(body.foot_radius(),radius) and world.pause_world.mode == "editor" and
				world.commands.get_audit_log().size() == audits,"failed edit left original physics, history and window intact"):
			return
		world.close_target(false)
		world.actor.position = SUBJECT + Vector2(130,0)
		world.actor.motion.reset_on_surface(world.actor.position,0.0)
	print("MEADOWS LOOSE PHYSICS OK: donut and potion footprint/art, extreme mass/gravity, valid restore, collision rollback")
	quit(0)


func _open(body) -> bool:
	return world._open_ordinary_item(world._hack_pick_rect(body).get_center()) and world._target == body.entity_id


func _reset(body) -> void:
	body._impulse_velocity = Vector2.ZERO
	body.motion.reset_on_surface(body.position,0.0)


func _check(condition: bool,label: String) -> bool:
	if not condition:
		push_error(label)
		quit(1)
	return condition
