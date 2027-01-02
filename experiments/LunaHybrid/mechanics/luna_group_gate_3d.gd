extends RefCounted
## F6 authored Lake threshold transaction for the private active-body
## registry. Plans actual body/attachment clearance before moving any
## native identity. No new geometry, routes, or cargo replicas.
const Stage=preload("res://world/hybrid_stage.gd")
const Lake=preload("res://world/lake_stage.gd")
const REACH:=100.*Stage.UNIT
var lake:Node3D
var world:Node3D
var last_rejection:=""
var _fit_rejection:=""
func setup(owner:Node3D):
	lake=owner;world=owner.world
func attached()->bool:return world.gameplay.ride.busy() or world.gameplay.hand_carry.busy()
func root_for(hero:CharacterBody3D)->Node3D:
	if hero==world.player and world.gameplay.ride.busy():return world.gameplay.ride.mount
	return hero
func near_entry()->bool:
	if world.player_outside:return false
	var root:=root_for(world.player)
	if not is_instance_valid(root):return false
	var grounded:bool=root.is_on_floor() if root is CharacterBody3D else root.grounded
	return grounded and root.global_position.distance_to(lake.gate_point())<1.15
func _pieces(hero:CharacterBody3D)->Array:
	var g:Node=world.gameplay
	if hero!=world.player:return [hero]
	if g.ride.busy():return [g.ride.mount,hero]
	if g.hand_carry.busy():return [hero,g.hand_carry.body]
	return [hero]
func _collider(body:Node3D)->CollisionShape3D:
	if body is CharacterBody3D:
		var state:RefCounted=world.body_state_for(body)
		return state.collider_for(body) if state!=null else null
	return body.collider if body is RigidBody3D else null
func _controlled(hero:CharacterBody3D)->bool:
	if hero==world.canonical_luna:return not lake.control_foundation.original_ai and lake.control_foundation.original_source=="PLAYER"
	return hero.accepts_player_input()
func _available(hero:CharacterBody3D,autonomous:=false)->bool:
	if not is_instance_valid(hero) or not hero.visible or world.gameplay.direct_hack.dragging_subject(hero):return false
	if autonomous:
		if hero==world.player or hero==world.canonical_luna or not hero.ai_enabled or hero.accepts_player_input() or not hero.is_on_floor():return false
	elif not _controlled(hero):return false
	var state:RefCounted=world.body_state_for(hero)
	if state==null or state.health<=0. or state.window_slide.knockdown.active() or hero.has_meta("alchemy_ghost_active") or hero.has_meta("alchemy_rooted") or hero.has_meta("alchemy_sink_active") or hero.has_meta("alchemy_ice_active") or hero.has_meta("temporal_discrete"):return false
	if hero==world.canonical_luna:return not state.passive_portal_in_transit
	return not hero.portal_in_transit and not hero.in_stasis() and hero.action!="BIRTH"
func _dry_root(stage:Node3D,at:Vector3)->Vector3:
	if not at.is_finite() or not stage.is_walkable(at) or stage.in_water(at):return Vector3.INF
	var ray:=PhysicsRayQueryParameters3D.create(at+Vector3.UP*.35,at-Vector3.UP*.5,1)
	var hit:=world.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or hit.collider.has_meta("temporary_alchemy_support") or hit.normal.y<.65:return Vector3.INF
	return (hit.position as Vector3)+Vector3.UP*.06
func _overlaps(a:Dictionary,b:Dictionary)->bool:
	var p:Vector3=a.center;var q:Vector3=b.center
	return Vector2(p.x-q.x,p.z-q.z).length()<float(a.radius)+float(b.radius)+.025 and absf(p.y-q.y)<(float(a.height)+float(b.height))*.5
func _source_attachment_path(hero:CharacterBody3D)->bool:
	if not attached():return true
	var root:=root_for(hero);var pieces:=_pieces(hero);var exclude:Array[RID]=[]
	for body in pieces:exclude.append(body.get_rid())
	var delta:Vector3=lake.gate_point()-root.global_position;delta.y=0.
	for body:Node3D in pieces:
		var collider:=_collider(body)
		if collider==null:return false
		var q:=PhysicsShapeQueryParameters3D.new();q.shape=collider.shape;q.transform=Transform3D(collider.global_basis,collider.global_position+Vector3.UP*.025);q.collision_mask=1|2|4|8;q.exclude=exclude;q.margin=.004;q.motion=delta
		var span:=world.get_world_3d().direct_space_state.cast_motion(q)
		if span.size()!=2 or span[0]<.98:return false
	return true
func _fit(hero:CharacterBody3D,stage:Node3D,at:Vector3,reserved:Array,autonomous:=false)->Dictionary:
	_fit_rejection=""
	if not _available(hero,autonomous):_fit_rejection="hero_unavailable";return {}
	var source_root:=root_for(hero)
	var target:=_dry_root(stage,at)
	if not target.is_finite() or not is_instance_valid(source_root):_fit_rejection="dry_root";return {}
	var pieces:=_pieces(hero);var exclude:Array[RID]=[]
	for body in pieces:
		if not is_instance_valid(body) or _collider(body)==null:_fit_rejection="piece_identity";return {}
		if body is RigidBody3D and (body.stored or body.portal_pending() or body.in_stasis() or body.earth_encased or not (body.hand_carried or body.mounted)):_fit_rejection="attachment_state";return {}
		exclude.append(body.get_rid())
	var delta:Vector3=target-source_root.global_position
	var rows:Array=[];var footprints:Array=[]
	for body:Node3D in pieces:
		var collider:=_collider(body)
		if not collider.shape is CapsuleShape3D:return {}
		var shape:=collider.shape as CapsuleShape3D
		var point:Vector3=body.global_position+delta
		var center:Vector3=collider.global_position+delta
		if not stage.is_walkable(point):_fit_rejection="piece_outside";return {}
		var q:=PhysicsShapeQueryParameters3D.new();q.shape=shape;q.transform=Transform3D(collider.global_basis,center+Vector3.UP*.02);q.collision_mask=1|2|4|8;q.exclude=exclude;q.margin=.004
		if not world.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty():_fit_rejection="piece_collision:"+str(body.name);return {}
		var footprint:Dictionary={"center":center,"radius":shape.radius,"height":shape.height}
		for previous:Dictionary in reserved:
			if _overlaps(footprint,previous):_fit_rejection="reserved_overlap";return {}
		rows.append({"body":body,"point":point});footprints.append(footprint)
	return {"hero":hero,"root":source_root,"delta":delta,"rows":rows,"footprints":footprints}
func plan()->Dictionary:
	last_rejection=""
	var g:Node=world.gameplay
	if not near_entry() or world.profile_staging or g.modal() or g.portals.player_transit.active() or g.door_runtime.busy() or g.camera_runtime.released_luna or g.phantom_wand.active() or g.time_forward.active() or g.direct_hack.busy() or g.pockets.busy() or g.pockets.selected() or g.remote_printer.busy() or g.luna_nap.active() or g.world_clock.simulation_scale()<=0.:last_rejection="scene_context";return {}
	if world.player.has_meta("alchemy_ice_active") or world.player.has_meta("alchemy_sink_active") or g.hand_carry.busy() and g.hand_carry.release_goal.is_finite():last_rejection="actor_status";return {}
	if not _source_attachment_path(world.player):last_rejection="source_attachment_path";return {}
	var stage:Node3D=lake.meadow if lake.inside else lake.cave
	var destination:=Stage.ground_point(lake.MEADOW_RETURN) if stage==lake.meadow else Lake.ground_point(Lake.ENTRY)
	var main:=_fit(world.player,stage,destination,[])
	if main.is_empty():last_rejection=_fit_rejection;return {}
	var groups:Array=[main];var reserved:Array=main.footprints.duplicate()
	# F6 enumerates every hero_art row but physical_root rejects bodies
	# which do not accept player input or lack grounded physical support.
	# Each companion's own whole physical group may remain at the source
	# if none of its legal arrival placements has clearance.
	var old:Vector3=world.player.global_position
	var heroes:Array=[world.canonical_luna]+lake.clones.values()
	for hero:CharacterBody3D in heroes:
		if hero==world.player or not _available(hero) or not hero.is_on_floor() or (hero.position.x>20.)!=(old.x>20.) or Vector2(hero.position.x-old.x,hero.position.z-old.z).length()>=REACH:continue
		var root:=root_for(hero);var collider:=_collider(root)
		if collider==null or not collider.shape is CapsuleShape3D:continue
		var distance:float=maxf(68.*Stage.UNIT,collider.shape.radius*2.+12.*Stage.UNIT)
		var start:=destination+Vector3.RIGHT*(70.*Stage.UNIT)
		for offset:Vector3 in [Vector3.ZERO,Vector3.RIGHT*distance,Vector3.LEFT*distance,Vector3.BACK*distance,Vector3(distance,0,distance),Vector3(-distance,0,distance),Vector3.BACK*distance*2.]:
			var group:=_fit(hero,stage,start+offset,reserved)
			if not group.is_empty():groups.append(group);reserved.append_array(group.footprints);break
	return {"stage":stage,"groups":groups,"source":world.stage}
func _move_hero(hero:CharacterBody3D,point:Vector3,stage:Node3D):
	var state:RefCounted=world.body_state_for(hero)
	state.window_slide.clear(hero,true);state.magnetic_slide.clear(hero,true)
	hero.global_position=point;hero.velocity=Vector3.ZERO;hero.reset_physics_interpolation()
	state.body_history_epoch+=1;state.portal_flight=0.;state.phase=0.;state.amount=0.;state.sprint=0.;state.air=0.;state.last_input=Vector2.ZERO;state.jump_queued=false;state.magic_jump_kind=-1;state.history_contact_pending=-1
	var model:Node3D=state.model_for(hero);model.reset_motion()
	if hero!=world.canonical_luna:
		hero.region="DUPLICATION_LAKE" if stage==lake.cave else "MEADOWS"
		hero.roaming_goal=Vector3.INF;hero.action="ROAM"
func travel()->bool:
	var result:=plan()
	if result.is_empty():return false
	var g:Node=world.gameplay
	g.cancel_pointer();g.magic_held=false;g.click_goal=Vector3.INF;g.click_run=false
	g.portals.player_transit.reset_flip();g.portals.player_transit.return_mouth.clear();g.portals.player_transit.reentry_armed=false
	for group:Dictionary in result.groups:
		for row:Dictionary in group.rows:
			if row.body is CharacterBody3D:_move_hero(row.body,row.point,result.stage)
			else:
				var accepted:bool=row.body.relocate_attached_gate(row.point)
				assert(accepted)
	var delta:Vector3=result.groups[0].delta
	if g.ride.busy():
		g.ride.entry+=delta
		if g.ride.last_seat.is_finite():g.ride.last_seat+=delta
		g.ride.last_velocity=Vector3.ZERO
	if g.hand_carry.busy():
		if g.hand_carry.last_target.is_finite():g.hand_carry.last_target+=delta
		if g.hand_carry.last_safe.is_finite():g.hand_carry.last_safe+=delta
	world.reset_count+=1
	lake.arrive_via_portal(result.stage)
	world._forward_before=world.player.global_position;world._forward_region=world.stage
	g.camera_runtime.region_reset()
	return true

# Exact F6 autonomous exit law: a real unobserved arrival retires only
# that copy, after actual destination support and capsule clearance.
# A blocked exit leaves the live source identity and all its leases intact.
func autonomous_exit(hero:CharacterBody3D,at:Vector3)->bool:
	if world.player_outside or world.profile_staging or not _available(hero,true) or hero.position.x<=20. or hero.position.distance_to(Lake.ground_point(Lake.GATE))>.38:return false
	var placement:=_fit(hero,lake.meadow,at,[],true)
	if placement.is_empty():
		for radius:float in [.22,.42,.65]:
			for i in 8:
				var p:=at+Vector3(cos(TAU*float(i)/8.),0.,sin(TAU*float(i)/8.))*radius
				placement=_fit(hero,lake.meadow,p,[],true)
				if not placement.is_empty():break
			if not placement.is_empty():break
	if placement.is_empty():return false
	_move_hero(hero,placement.rows[0].point,lake.meadow)
	hero.age=0.;hero.roaming_goal=hero.global_position
	if lake.inside:lake.queue_unobserved_departure(hero)
	return true
