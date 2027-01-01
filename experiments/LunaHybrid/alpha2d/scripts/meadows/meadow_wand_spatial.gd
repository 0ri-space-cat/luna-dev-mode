extends RefCounted
## Local spatial magic. Both destinations are checked before either body
## moves; ordinary address doors, observation and frame rules stay intact.
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Travel=preload("res://alpha2d/scripts/meadows/meadow_travel.gd")
const Motion=preload("res://alpha2d/scripts/skeleton/elevation_motion_2d.gd")
const Magic=preload("res://alpha2d/scripts/skeleton/wand_magic_2d.gd")
const BLINK:=4
const SWAP:=5
const TIME_ECHO:=6
const STASIS:=7
const ILLUSION:=8
const PHANTOM:=9
const SUPERNOVA:=Magic.SUPERNOVA
const IMPLEMENTED:=[BLINK,SWAP,TIME_ECHO,STASIS,ILLUSION,PHANTOM,SUPERNOVA]
const TARGET_REACH:=150.
const ECHO_REACH:=200.
const MIN_SHIFT:=16.
const MAX_AIR_DROP:=200.

static func _point(body:Body)->Vector3:
	return Vector3(body.position.x,body.position.y,body.motion.elevation)

static func _planar(point:Vector3)->Vector2:
	return Vector2(point.x,point.y)

static func _local(w:Node,source:Body,point:Vector3,reach:float)->bool:
	return point.is_finite() and _point(source).distance_to(point)<=reach and w.spatial.contains(_planar(point)) \
		and w._entity_location(_planar(point))==source.location_id \
		and Body.segment_clears_walls(_point(source)+Vector3(0,0,8),point+Vector3(0,0,8),source.walls)

static func _space(w:Node,body:Body,point:Vector3,ignore:Body=null,grounded:=true)->bool:
	var p:=_planar(point)
	var head:=body.placement_headroom(p,point.z,body.body_size)
	if not w.spatial.contains(p) or w._entity_location(p)!=body.location_id or not is_finite(head) \
		or not w.native_perimeter_clear(p,point.z,body.foot_radius(),grounded) or not body._is_dry(p,point.z):return false
	for id:String in w.entities.list_ids():
		var other:=w.entities.get_entity(id) as Body
		if not is_instance_valid(other) or other==body or other==ignore or other.stowed or other.ghost_phased:continue
		if other.location_id!=body.location_id:continue
		if point.z<other.motion.elevation+other.body_height() and other.motion.elevation<point.z+head \
			and p.distance_to(other.position)<other.foot_radius()+body.foot_radius():return false
	return true

static func _support(w:Node,body:Body,point:Vector3)->bool:
	var p:=_planar(point)
	return body.motion._has_support(p,point.z,w._decks,true) and body.motion._has_support(p,point.z,body.surfaces,true)

static func _ground(w:Node,body:Body,point:Vector3,ignore:Body=null)->bool:
	return _space(w,body,point,ignore) and _support(w,body,point)

static func _landing(w:Node,body:Body,aim:Vector2)->Vector3:
	# Resolve the uppermost physical projected surface before validation;
	# rejecting it must never silently choose the hidden floor beneath it.
	var result:=Vector3.INF
	for deck:Dictionary in w._decks:
		var candidate:=Motion.projected_point(deck,aim)
		if not Motion.surface_contains(deck,_planar(candidate)):continue
		if not result.is_finite() or candidate.z>result.z:result=candidate
	return result

static func _compatible(w:Node,target:Body)->bool:
	return is_instance_valid(target) and w._hack_body_visible(target) and target.get_parameter("alive") \
		and not target.stowed and not target.is_attached() and not target.has_passenger() \
		and not target.ghost_phased and not target.vortex_captured and not target.is_squeezed() \
		and target.sink_remaining<=0. and target.magic_stasis_remaining<=0. and target.world_motion_scale>0. \
		and not target.has_meta(&"temporal_discrete") and not target.has_meta(&"antimemetic_fixed") \
		and target.location_id==w.actor.location_id and target.location_id==w._entity_location(target.position)

static func _pick(w:Node,screen:Vector2)->Body:
	# Same bounded target silhouettes as ordinary Z, but reach is the
	# selected spell's own power. A padded cel must not win merely by
	# being first in the registry.
	var best:=INF
	var chosen:Body
	for id:String in w.entities.list_ids():
		var body:=w.entities.get_entity(id) as Body
		if not w._hack_body_visible(body):continue
		var rect:Rect2=w._hack_pick_rect(body)
		if not rect.has_area() or not rect.has_point(screen):continue
		var distance:=screen.distance_squared_to(rect.get_center())
		if distance<best:
			best=distance
			chosen=body
	return chosen

# Exact shared body-local return law, also used by the transferable TIME_JUMP.
static func echo_landing(w:Node,body:Body,seconds:float)->Vector3:
	var past:Vector3=w.world_history.echo_position(body.entity_id,body.get_instance_id(),body.location_id,seconds,body.local_history_epoch)
	if not _local(w,body,past,ECHO_REACH) or not _ground(w,body,past) or _point(body).distance_to(past)<.1:return Vector3.INF
	return past

static func _air_supported(w:Node,caster:Body,destination:Vector3,target:Body)->bool:
	if not target.can_fly() or not _space(w,caster,destination,target,false):return false
	for deck:Dictionary in w._decks:
		var p:=_planar(destination)
		var height:=Motion.surface_height(deck,p)
		var below:=Vector3(p.x,p.y,height)
		if height<destination.z and destination.z-height<=MAX_AIR_DROP and _ground(w,caster,below,target):return true
	return false

static func _move(w:Node,body:Body,point:Vector3,grounded:bool)->void:
	# Validation is finished. No callbacks or failure branches between
	# the two assignments. Airborne swaps retain the real prior anchor.
	w.utility_artifacts.portals.forget_traveler(body)
	body.position=_planar(point)
	if grounded:body.motion.reset_on_surface(body.position,point.z)
	else:
		body.motion.elevation=point.z
		body.motion.grounded=false
		body.motion.vertical_speed=0.
	body._stop_active_motion()
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body.direction=Vector2.ZERO
	body.autonomous_destination=Vector2.INF
	body.squeeze_height=INF
	body.motion.landing_contact=Vector3.INF
	body._sync_projection()

static func cast(w:Node,screen:Vector2)->bool:
	var index:int=w.magic.selected
	var caster:Body=w.actor
	if index not in IMPLEMENTED or not w._casting_allowed() or not w.observer.luna_eyes_open or not w._profile_quiet() \
		or not Travel.available(w,caster) or caster.record.category!="player" or w.active_character_key()!="LUNA" \
		or caster.is_squeezed() or w._selected_pocket() \
		or not w.magic.slots.has(index) or w.magic.cooldowns[index]>0. or w.mana<float(Magic.SPELLS[index].mana):return false
	if index not in [PHANTOM,SUPERNOVA] and (not screen.is_finite() or not w.get_viewport_rect().has_point(screen) or not w.hud.hit(screen).is_empty()):return false
	var reach:=float(w.magic.power(index))
	var origin:=_point(caster)
	if index==SUPERNOVA:
		if not w.script_recovery.reserve_supernova():return false
		w.fire.release_supernova(w,caster,int(reach))
	elif index==PHANTOM:
		if not w.wand_projection.start_phantom(caster,reach):return false
	elif index in [BLINK,ILLUSION]:
		var aim:Vector2=w.get_viewport().get_canvas_transform().affine_inverse()*screen
		var point:=_landing(w,caster,aim)
		if not _local(w,caster,point,reach if index==BLINK else TARGET_REACH) or origin.distance_to(point)<MIN_SHIFT or not _ground(w,caster,point):return false
		if index==BLINK:
			_move(w,caster,point,true)
			w.module_runtime.release_contacts(caster,"SPATIAL_MAGIC")
		elif not w.wand_projection.start_illusion(caster,point,reach):return false
	else:
		var target:=_pick(w,screen)
		if not _compatible(w,target) or target==caster:return false
		var destination:=_point(target)
		if not _local(w,caster,destination,reach if index==SWAP else TARGET_REACH):return false
		match index:
			SWAP:
				var grounded:=target.motion.grounded
				if not _ground(w,target,origin,caster):return false
				if grounded:
					if not _ground(w,caster,destination,target):return false
				elif not _air_supported(w,caster,destination,target):return false
				_move(w,target,origin,true)
				_move(w,caster,destination,grounded)
				# Both physical assignments are committed before a contact
				# release signal can notify any listener.
				w.module_runtime.release_contacts(target,"SPATIAL_MAGIC")
				w.module_runtime.release_contacts(caster,"SPATIAL_MAGIC")
			TIME_ECHO:
				# Use the one canonical world history, but restore ONLY the
				# sampled point of the same living body, never its past stats.
				var past:=echo_landing(w,target,reach)
				if not past.is_finite():return false
				_move(w,target,past,true)
				w.module_runtime.release_contacts(target,"SPATIAL_MAGIC")
			STASIS:
				# One target at a time (the shared timer is serialized in
				# the Entity snapshot, with its native vertical/XY impulse).
				if target.entity_id==w.ENTITY_ID:return false
				for body:Node in w.entities.live_entities_in_order():
					if body.magic_stasis_remaining>0.0:return false
				w.module_runtime.release_contacts(target,"STASIS")
				target._stop_active_motion()
				target.velocity=Vector2.ZERO
				target.magic_stasis_remaining=reach
	if index in [BLINK,SWAP]:
		w.reset_player_travel_trace()
		w.utility_artifacts.rewind_motion.discard_interval()
		w.settle_travel_camera()
		w.blind_passages.observe()
	w.mana-=float(Magic.SPELLS[index].mana)
	w.magic.cooldowns[index]=float(Magic.SPELLS[index].cooldown)
	return true
