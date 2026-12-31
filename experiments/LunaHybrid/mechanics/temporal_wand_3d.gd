extends Node3D
## Single real local-time suspension, tied to the physical wand's own F6 profile.
## TIME_ECHO remains locked until the 3D world has authoritative snapshot history.
const Stage=preload("res://world/hybrid_stage.gd")
const Lake=preload("res://world/lake_stage.gd")
var world:Node3D
var gameplay:Node
var active:Node3D
var visual:Node3D
var duration:=0.
func setup(w:Node3D,g:Node):
	world=w;gameplay=g;name="TemporalWand"
func supports_stasis()->bool:return is_instance_valid(world)
func _eligible(body:Node3D)->bool:
	if not is_instance_valid(body) or not body.visible or not body.has_method("begin_magic_stasis"):return false
	if body is RigidBody3D:
		if not gameplay.foxes.has(body.entity_id) or gameplay.foxes[body.entity_id]!=body:return false
		if body.stored or body.held or body.portal_pending() or not bool(body.get_parameter("alive")):return false
		if gameplay.capsule_flight.get("body")==body:return false
	elif not is_instance_valid(world.lake) or not world.lake.clones.has(body.entity_id) or world.lake.clones[body.entity_id]!=body or body.portal_in_transit or body.action=="BIRTH":return false
	var stage:Node3D=world.lake.cave if body.global_position.x>20. else world.stage
	if is_instance_valid(stage) and stage.in_water(body.global_position):return false
	return true
func cast_stasis(screen:Vector2)->bool:
	if is_instance_valid(active) and active.in_stasis():return false
	if gameplay.active_tool!="wand" or not gameplay.tool_is_carried("wand") or not gameplay.eyes_open() or gameplay.modal() or gameplay.portals.player_transit.active():return false
	var wand:Node=gameplay.wands
	if not wand.can_cast_profile_spell(7) or wand.legacy_preview or gameplay.spell!=7:return false
	if not screen.is_finite() or not world.get_viewport().get_visible_rect().has_point(screen) or gameplay.hud.is_pointer_over_ui(screen):return false
	if gameplay.mana<16. or float(gameplay.cooldowns.get(7,0.))>0.:return false
	var hit:Dictionary=gameplay.cursor_ray(screen)
	var body:Node3D=hit.get("collider") as Node3D
	if not _eligible(body) or body.in_stasis():return false
	var from:Vector3=world.player.global_position
	if (from.x>20.)!=(body.global_position.x>20.):return false
	var source:Vector2=world.stage.source_point(Vector3(from.x,0.,from.z))
	var target:Vector2=world.stage.source_point(Vector3(body.global_position.x,0.,body.global_position.z))
	if Vector2(source.distance_to(target),absf(from.y-body.global_position.y)/Stage.UNIT).length()>150.:return false
	var req:=PhysicsRayQueryParameters3D.create(from+Vector3.UP*.43,hit.position,1|8)
	req.exclude=[world.player.get_rid(),body.get_rid()]
	if not world.get_world_3d().direct_space_state.intersect_ray(req).is_empty():return false
	duration=float(wand.magic.power(7))
	if not body.begin_magic_stasis(duration):return false
	active=body;gameplay.mana-=16.;gameplay.cooldowns[7]=6.;gameplay.releases+=1
	gameplay.last_spell_contact=body.entity_id;gameplay.click_goal=Vector3.INF;gameplay.show_tool(hit.position)
	_build_visual(body)
	return true
func tick(real_dt:float):
	if not is_instance_valid(active):
		_clear();return
	if not _eligible(active) or not active.in_stasis():
		active.end_magic_stasis();_clear();return
	var rate:float=active.time_pace if active is RigidBody3D else gameplay.world_clock.simulation_scale()
	var remaining:float=active.magic_stasis_remaining-real_dt*rate
	if remaining<=0.:
		active.end_magic_stasis();_clear();return
	active.magic_stasis_remaining=remaining
	if is_instance_valid(visual):
		visual.global_position=active.global_position+Vector3.UP*.10
		var amount:=smoothstep(0.,.20,duration-remaining)*smoothstep(0.,.22,remaining)
		visual.scale=Vector3.ONE*maxf(.001,amount)
func _clear():
	active=null
	if is_instance_valid(visual):visual.queue_free()
	visual=null
func _build_visual(body:Node3D):
	visual=Node3D.new();add_child(visual);visual.global_position=body.global_position+Vector3.UP*.10
	var radius:float=body.collider.shape.radius*1.35+.15
	# A still dial. The existing stasis clock controls opening and release.
	var dial=preload("res://mechanics/constellation_3d.gd").new()
	visual.add_child(dial)
	var lilac:=Color("#9562e1");var gold:=Color("#ffcc68")
	var face:=Basis(Vector3.RIGHT,Vector3.FORWARD,Vector3.UP)
	dial.begin()
	for i in 4:
		var a:=PI*.5*i
		dial.arc(radius,.0,a+.087,1.396,.025,lilac)
		dial.arc(radius*.88,.0,a+.19,1.14,.011,gold)
		dial.star(Vector3(cos(a),0.,sin(a))*radius,face,.093,gold,a)
	for i in 12:
		if i%3==0:continue
		var a:=i*PI/6.
		var dir:=Vector3(cos(a),0.,sin(a))
		dial.stroke(PackedVector3Array([dir*radius*.91,dir*radius,dir*radius*1.06]),.014,lilac,dial.PEARL)
	for a in [-1.57,.43]:
		var dir:=Vector3(cos(a),0.,sin(a))*radius
		dial.stroke(PackedVector3Array([Vector3.ZERO,dir*.41,dir*(.82 if a<0. else .66)]),.028,lilac,gold)
	dial.finish()
