extends Node2D
## F6 adapter for the existing shared 2D+Z FlaskPortion. The emitted receipt is
## tied to a real contact by this projectile, the caster, and the held wand.
## A thrown drink never creates a wand signal or opens a parameter editor.
const Portion=preload("res://scripts/skeleton/flask_portion_2d.gd")
const Magic=preload("res://scripts/skeleton/wand_magic_2d.gd")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Access=preload("res://scripts/runtime2d/access_state_2d.gd")
const GLYPH=preload("res://assets/meadows_slice/ui/spells/signal.svg")
const WINDUP:=.22
const DRINK_HOLD:=.35
const LEASE_REACH:=340.0
var world: Node
var shot: Portion
var _glyph: Sprite2D
var _windup:=-1.0
var _direction:=Vector2.ZERO
var _caster: Body
var _caster_id:=0
var _location:=""
var _wand:=""
var _launch_mode:=""
var _authority_lost:=false
var _kind:=""
var _dose_source:="DOSE"
var _receipt: Dictionary={}
var _lease: Dictionary={}
var _self_ticket: Dictionary={}
var _potion_hold:=-1.0
var _drink_id:=""
var _drink_slot:=-1
var _flight_age:=0.0
var last_reason: StringName=&""
var last_receiver: StringName=&""
var last_bounced:=false
var reflection_count:=0

func setup(owner: Node) -> void:
	world=owner

func busy() -> bool:
	return _windup>=0.0 or _potion_hold>=0.0 or (is_instance_valid(shot) and not shot.is_queued_for_deletion()) or not _receipt.is_empty()

func _controls() -> bool:
	return world._can_use_scene_controls() and not world.get_tree().paused and not world.actor.stowed and world.observer.luna_eyes_open and not world._underside_figure_active and not world.hud.catalog_open and world._drag_id.is_empty() and not world._pane_motion.dragging and (not is_instance_valid(world.notebook) or not world.notebook.has_focus_mode()) and (not is_instance_valid(world.remote) or not world.remote.has_focus_mode())

func _bind_caster() -> void:
	_caster=world.actor
	_caster_id=_caster.get_instance_id()
	_location=_caster.get_world_location_id()

func _same_caster() -> bool:
	return is_instance_valid(_caster) and is_instance_valid(world.actor) and _caster==world.actor and _caster.get_instance_id()==_caster_id and not _caster.stowed and _location==_caster.get_world_location_id() and _location==world._entity_location(_caster.position)

func _wand_authorized() -> bool:
	return _same_caster() and world.projection.carried and world.wand_pair.retained==_wand and world.access.wand_mode in [Access.PLAYFUL,Access.DEVELOPER] and world.hud.active_tool()=="wand" and world.magic.slots.has(Magic.HACK)

func begin_signal(screen: Vector2) -> bool:
	if busy() or not _controls() or not world._casting_allowed() or not world.projection.carried or world.access.wand_mode not in [Access.PLAYFUL,Access.DEVELOPER] or world.magic.selected!=Magic.HACK or not world.magic.slots.has(Magic.HACK) or world.magic.cooldowns[Magic.HACK]>0.0 or world.mana<float(Magic.SPELLS[Magic.HACK].mana) or not screen.is_finite() or not world.get_viewport_rect().has_point(screen) or not world.hud.hit(screen).is_empty() or world._selected_pocket():return false
	_bind_caster()
	_wand=world.wand_pair.retained
	_launch_mode=world.access.wand_mode
	_authority_lost=false
	_direction=_aim(screen)
	_windup=0.0
	_kind="signal"
	world.fire.cancel_windup()
	return true

func _aim(screen: Vector2) -> Vector2:
	var projected: Vector2=world.get_viewport().get_canvas_transform().affine_inverse()*screen
	# Point at the actual visible body rather than its projected sprite's head.
	# Walls/floor are ordinary planar aiming; no snapping a ray to the caster.
	for id in world.entities.list_ids():
		var body: Body=world.entities.get_entity(id)
		if body==world.actor or not world._hack_body_visible(body) or body.get_world_location_id()!=world.actor.location_id:continue
		if world._hack_pick_rect(body).has_point(screen):
			projected=body.position
			break
	var heading: Vector2=(projected-world.actor.position).normalized()
	if heading.is_zero_approx():heading=world.moon.locomotion_heading()
	return Vector2.RIGHT if heading.is_zero_approx() else heading

func _pose(phase: int) -> void:
	var facing: StringName=world.moon.DIRECTIONS[posmod(roundi(_direction.angle()/(PI/4.0)),8)]
	world.moon.show_cast(facing,phase,world.actor.motion.elevation)

func tick(dt: float) -> void:
	if _potion_hold>=0.0:
		if not _valid_drink_hold():cancel_hold()
		else:_potion_hold+=dt
	if _windup>=0.0:
		if not _controls() or world._selected_pocket() or not _wand_authorized() or world.magic.selected!=Magic.HACK or world.magic.cooldowns[Magic.HACK]>0.0 or world.mana<float(Magic.SPELLS[Magic.HACK].mana):
			_windup=-1.0
		else:
			_windup+=dt
			_pose(world.moon.CAST_READY if _windup<WINDUP*.45 else world.moon.CAST_MIDDLE)
			if _windup>=WINDUP:
				_windup=-1.0
				_pose(world.moon.CAST_LEVEL)
				if world.access.wand_mode!=Access.DEVELOPER:_launch_mode=Access.PLAYFUL
				_spawn("signal",[{"id":Magic.HACK_EFFECT,"value":1}],_direction)
				world.mana-=float(Magic.SPELLS[Magic.HACK].mana)
				world.magic.cooldowns[Magic.HACK]=float(Magic.SPELLS[Magic.HACK].cooldown)
	if is_instance_valid(shot) and not shot.is_queued_for_deletion():
		shot.world_motion_scale=world.world_clock.scale()
	if is_instance_valid(shot) and not shot.is_queued_for_deletion() and _kind=="signal":
		if not _wand_authorized():_authority_lost=true
		if world.access.wand_mode!=Access.DEVELOPER:_launch_mode=Access.PLAYFUL
	if is_instance_valid(shot) and not shot.is_queued_for_deletion() and is_instance_valid(_glyph):
		_flight_age+=world.world_clock.sim_delta(dt)
		_glyph.position=shot.projected_position()-shot.position
		_glyph.modulate.a=.78+.22*sin(_flight_age*36.0)

func _spawn(kind: String,effects: Array,heading: Vector2,source: String="DOSE") -> void:
	_dose_source=source
	_kind=kind
	last_reason=&""
	last_receiver=&""
	last_bounced=false
	reflection_count=0
	_flight_age=0.0
	shot=Portion.new()
	shot.surfaces=world._surfaces
	shot.walls=world._walls
	shot.effects=effects.duplicate(true)
	# Exactly one physical wall rebound. Ground is terminal and never grants
	# the thrower-contact flag used by the self-hack permission check.
	shot.reflects=true
	shot.wall_reflection_only=true
	shot.hit_body=_contact_body
	shot.landed=_landed
	shot.flight_ended.connect(_finished)
	shot.projectile_tint=Color("#d990f8") if kind=="signal" else Color("#98f3cf")
	add_child(shot)
	shot.planar_impact.connect(_observe_bounce)
	shot._marker.self_modulate.a=0.0 if kind=="signal" else 1.0
	if kind=="signal":
		_glyph=Sprite2D.new()
		_glyph.texture=GLYPH
		_glyph.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
		_glyph.scale=Vector2.ONE*(19.0/GLYPH.get_width())
		shot.add_child(_glyph)
	else:_glyph=null
	var height: float=_caster.motion.elevation+_caster.body_height()*.52
	shot.launch(_caster.position,height,heading,_caster.motion.snapshot()["anchor"])
	if is_instance_valid(_glyph):_glyph.position=shot.projected_position()-shot.position

func _observe_bounce(collider: Object,_speed: float) -> void:
	# The shared Portion decides whether this impact was admissible first.
	# Count only its first genuine reflective collider, not subsequent contacts.
	if reflection_count==0 and is_instance_valid(shot) and shot.bounced and not shot.is_queued_for_deletion() and is_instance_valid(collider) and collider.get_meta("reflects_projectiles",false):reflection_count=1

func _contact_body(from: Vector3,finish: Vector3,reflected: bool,_effects: Array) -> Body:
	var found: Body
	var earliest:=INF
	for id in world.entities.list_ids():
		var body: Body=world.entities.get_entity(id)
		if not is_instance_valid(body) or body.stowed or not body.is_visible_in_tree() or body.get_world_location_id()!=_location:continue
		if body==_caster:
			if not reflected or reflection_count!=1:continue
		elif not world._hack_body_visible(body):continue
		if _kind=="drink" and not body.get_parameter("alive"):continue
		var contact:=Portion.body_contact_distance(body,from,finish)
		if contact<earliest:
			earliest=contact
			found=body
	return found

func _finished(reason: StringName,_point: Vector3,body: Node) -> void:
	last_reason=reason
	last_receiver=StringName(body.entity_id) if is_instance_valid(body) else &""
	last_bounced=shot.bounced and reflection_count==1

func _landed(effects: Array,receiver: Body,_point: Vector2,_water: Variant,_height: float,_heading: Vector2) -> bool:
	if not is_instance_valid(receiver):return true
	if _kind=="drink":
		world._apply_meadow_dose(receiver,effects,_dose_source)
		return true
	if effects!=[{"id":Magic.HACK_EFFECT,"value":1}] or last_reason!=&"body":return true
	_receipt={"target":receiver.entity_id,"instance":receiver.get_instance_id(),"caster":_caster_id,"location":_location,"wand":_wand,"mode":_launch_mode,"reflected":last_bounced}
	_dispatch.call_deferred()
	return true

func _dispatch() -> void:
	var ticket:=_receipt.duplicate()
	_receipt.clear()
	if ticket.is_empty() or _authority_lost or world._selected_pocket() or not _controls() or not _wand_authorized() or ticket.caster!=_caster_id or ticket.wand!=_wand or ticket.location!=_location:return
	var receiver: Body=world.entities.get_entity(ticket.target)
	if not is_instance_valid(receiver) or receiver.get_instance_id()!=ticket.instance or receiver.get_world_location_id()!=_location or receiver.stowed or not receiver.is_visible_in_tree():return
	if receiver==_caster:
		if ticket.reflected and ticket.mode==Access.DEVELOPER and world.access.wand_mode==Access.DEVELOPER:
			_self_ticket=ticket
			world._open_reflected_self_hack()
			_self_ticket.clear()
		return
	if not world._hack_body_visible(receiver):return
	_lease=ticket
	if not lease_valid(receiver) or not world._open_ordinary_body(receiver):_lease.clear()

func lease_valid(receiver: Body) -> bool:
	return not _lease.is_empty() and is_instance_valid(receiver) and receiver!=_caster and receiver.get_instance_id()==_lease.instance and receiver.entity_id==_lease.target and _lease.wand==_wand and _lease.caster==_caster_id and _lease.location==_location and _wand_authorized() and receiver.get_world_location_id()==_location and world._hack_body_visible(receiver) and Vector3(receiver.position.x-_caster.position.x,receiver.position.y-_caster.position.y,receiver.motion.elevation-_caster.motion.elevation).length_squared()<=LEASE_REACH*LEASE_REACH and (world._target.is_empty() or world._target==receiver.entity_id)

func consume_self_impact() -> bool:
	# This one-shot authorization exists only during dispatch of a genuine
	# physical body contact. A direct helper call or a stale receipt fails.
	var ticket:=_self_ticket.duplicate()
	_self_ticket.clear()
	return not ticket.is_empty() and ticket.reflected and ticket.mode==Access.DEVELOPER and ticket.instance==_caster_id and ticket.target==world.actor.entity_id and ticket.wand==_wand and ticket.location==_location and _wand_authorized() and world.access.wand_mode==Access.DEVELOPER

func clear_lease() -> void:
	_lease.clear()

func cancel_hold() -> void:
	_potion_hold=-1.0
	_drink_id=""
	_drink_slot=-1
	_windup=-1.0

func _selected_drink() -> Body:
	if not world._selected_pocket():return null
	var id: String=world.backpack.items[world.hud.slot_selected]
	var item: Body=world._inventory_bodies.get(id)
	return item if is_instance_valid(item) and item.record.category=="drink" and item.stowed and item.get_parameter("edible") and int(item.get_parameter("portions"))>0 and not item.food_effects.is_empty() and item.food_effects.all(func(e):return e.get("id") in ["HEAL","REGEN","COLOR","RAINBOW"]) else null

func begin_potion_hold() -> bool:
	if busy() or not _controls() or is_instance_valid(world.fire.shot) or world.fire.clock>=0.0:return false
	var item:=_selected_drink()
	if not is_instance_valid(item):return false
	_bind_caster()
	_potion_hold=0.0
	_drink_id=item.entity_id
	_drink_slot=world.hud.slot_selected
	return true

func _valid_drink_hold() -> bool:
	var item:=_selected_drink()
	return _same_caster() and _controls() and is_instance_valid(item) and item.entity_id==_drink_id and world.hud.slot_selected==_drink_slot

func end_potion_hold(screen: Vector2) -> bool:
	if _potion_hold<0.0:return false
	var held:=_potion_hold
	var valid:=_valid_drink_hold()
	var slot:=_drink_slot
	var item:=_selected_drink()
	cancel_hold()
	if not valid:return true
	if held<DRINK_HOLD:
		world._apply_active(screen,true)
		return true
	if not screen.is_finite() or not world.get_viewport_rect().has_point(screen) or not world.hud.hit(screen).is_empty():return true
	var effects: Array=item.food_effects.duplicate(true)
	var source:=item.entity_id
	if world._consume_meadow_portion(item,slot):
		_spawn("drink",effects,_aim(screen),source)
	return true
