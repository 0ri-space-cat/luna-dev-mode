extends RefCounted
## First local rewind in Meadows. The timeline samples existing bodies only.
## No rewind can restore an inventory item or recreate a creature in this slice.
const Contacts = preload("res://alpha2d/scripts/meadows/meadow_body_contacts.gd")
const Timeline = preload("res://alpha2d/scripts/runtime2d/world_timeline_2d.gd")
const Body = preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Motion = preload("res://alpha2d/scripts/skeleton/elevation_motion_2d.gd")
const FX = preload("res://alpha2d/scripts/meadows/meadow_rewind_fx.gd")
const WINDOW := 5.0

var history := Timeline.new()
var _address := ""
var last_fx: FX


func discard_interval() -> void:
	_address = ""
	history.reset({})


func tick(view: Node, dt: float, carried := true) -> void:
	if not carried:
		if not _address.is_empty():
			discard_interval()
		# Cooldown is actual scene time, not time spent owning the button.
		history.tick(dt)
		return
	var address: String = view.actor.get_world_location_id()
	if address != _address:
		_address = address
		history.reset(_capture(view))
	elif history.tick(dt):
		var state := _capture(view)
		if not state.is_empty():
			history.record(state)


func _capture(view: Node) -> Dictionary:
	if view.wand_custody.active() or view.actor.is_attached() or view.actor.has_passenger() or not view._pending_item_landings.is_empty() \
			or (not view.projection.carried and not view._wand_drop_motion.grounded):
		return {}
	var entries := {}
	for id: String in view.entities.list_ids():
		var body := view.entities.get_entity(id) as Body
		if body == null or body.stowed or body.get_world_location_id() != _address:
			continue
		if body.is_attached() or body.has_passenger():
			return {}
		entries[id] = {
			"instance": body.get_instance_id(), "category":body.record.category,
			"position": body.position, "motion":body.motion.snapshot(body.position,body.surfaces),
			"velocity":body.velocity, "impulse":body._impulse_velocity,
			"size":body.body_size, "alive":body.get_parameter("alive"), "control":body.control_snapshot(),
		}
	var bag: Array = view.backpack.items.duplicate()
	var portions := {}
	for id: String in bag:
		if not id.is_empty():
			portions[id] = view.pocket_portions(id)
	return {"format":2,"scope":_address,"bodies":entries,"bag":bag,"portions":portions,
		"wand":view.projection.snapshot(),"phase":float(view.world_clock._day_minute),
		"water":float(view._water_seconds)}


func _accept(view: Node, past: Dictionary, current: Dictionary) -> bool:
	if current.is_empty() or past.scope != current.scope or past.bag != current.bag or past.wand != current.wand \
			or past.portions != current.portions or past.bodies.size() != current.bodies.size():
		return false
	var placements: Array[Dictionary] = []
	for id: String in past.bodies:
		if not current.bodies.has(id):
			return false
		var old: Dictionary = past.bodies[id]
		var live: Dictionary = current.bodies[id]
		if old.instance != live.instance or old.category != live.category or old.size != live.size \
				or old.alive != live.alive or old.control != live.control:
			return false
		var body := view.entities.get_entity(id) as Body
		if body == null:
			return false
		var where: Vector2 = old.position
		var height: float = old.motion["elevation"]
		var motion := Motion.new()
		motion.safe_margin = body.motion.safe_margin
		motion.anchor_clearance = body.motion.anchor_clearance
		if not where.is_finite() or not body.fits_walls_at(where,height,body.foot_radius()) \
				or not motion.load_snapshot(old.motion,where,body.surfaces,body.RECOVERY_HEIGHT):
			return false
		var grounded: bool = old.motion["grounded"]
		for other: Dictionary in placements:
			# The contact solver intentionally leaves a fractional pixel of
			# soft contact. Accept that same resting contact, not interpenetration.
			var softness := Contacts.SLOP + .002 if grounded and other.grounded \
				and absf(height-float(other.bottom)) <= Contacts.CONTACT_HEIGHT_GAP else 0.0
			var gap := maxf(0.0,body.foot_radius()+float(other.radius)-softness)
			if where.distance_squared_to(other.point) < gap*gap \
					and height < other.top and height + body.body_height() > other.bottom:
				return false
		placements.append({"point":where,"radius":body.foot_radius(),"bottom":height,
			"top":height+body.body_height(),"grounded":grounded})
	return true


func rewind(view: Node) -> bool:
	if _address.is_empty() or view.actor.get_world_location_id() != _address \
			or is_instance_valid(view.fire.shot) or view.fire.clock >= 0.0 \
			or (is_instance_valid(view.remote) and is_instance_valid(view.remote.pending_spawn)):
		return false
	var target := history.preview(WINDOW)
	if target.is_empty():
		return false
	var old: Dictionary = target.world
	var current := _capture(view)
	if not _accept(view,old,current):
		return false
	var from: Vector2 = view.actor.global_position - Vector2(0,view.actor.motion.elevation + 17.0)
	for id: String in old.bodies:
		var body := view.entities.get_entity(id) as Body
		var row: Dictionary = old.bodies[id]
		body.position = row.position
		body.motion.load_snapshot(row.motion,row.position,body.surfaces,body.RECOVERY_HEIGHT)
		body.motion.landing_contact = Vector3.INF
		body.velocity = row.velocity
		body._impulse_velocity = row.impulse
		body._sync_projection()
	view.world_clock.set_time_of_day(old.phase)
	view._water_seconds = old.water
	view._update_camera()
	view.cam.reset_smoothing()
	history.commit_rewind(target.time)
	last_fx = FX.new()
	view.layer.add_child(last_fx)
	var to: Vector2 = view.actor.global_position - Vector2(0,view.actor.motion.elevation + 17.0)
	# Keep the press beside Luna, not on the restored creature or over her feet.
	# Clamp it into the visible picture even on a narrow camera edge.
	var canvas: Transform2D = view.get_viewport().get_canvas_transform()
	var visible_rect: Rect2 = view.get_viewport_rect().grow(-46.0)
	var side := -1.0 if from.x < to.x else 1.0
	var offset := Vector2(side*75.0,-84.0) * maxf(1.0,view.actor.body_size)
	var screen := canvas * (to+offset)
	if not visible_rect.has_point(screen):
		screen = canvas * (to+Vector2(-offset.x,offset.y))
	screen = screen.clamp(visible_rect.position,visible_rect.end)
	last_fx.play_at(canvas.affine_inverse() * screen,from,to)
	return true
