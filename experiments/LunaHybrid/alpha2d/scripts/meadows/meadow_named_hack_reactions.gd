extends RefCounted
## Physical, non-damaging rejection of a forbidden wand edit. Miya's authored
## palm meets Luna's actual anatomical grip, not a cursor or dummy hitbox.
const Hero=preload("res://alpha2d/scripts/meadows/meadow_named_hero_body.gd")
const Bank=preload("res://alpha2d/scripts/meadows/meadow_hero_pose_bank.gd")
const PALM:=Vector2(105.,-197.)*.50228311 # underside of palm (325,258), pivot (220,455)
const MAX_APPROACH:=112.
const CONTACT_EPS:=6.
const ARRIVAL:=2.5

static func _miya(w:Node)->Array[Hero]:
	var result:Array[Hero]=[]
	for id:String in w.named_hero_pairs._tracked:
		var b:=w.entities.get_entity(id) as Hero
		if is_instance_valid(b) and b.record.category=="hero_miya":result.append(b)
	return result

static func _ready_body(b:Hero)->bool:
	return is_instance_valid(b) and b._can_act() and b.motion.grounded and not b.is_attached() and not b.has_passenger() and b.get_parameter("ai_enabled") and b.get_parameter("control_source")=="NONE" and b._ordinary_wander_available() and not b.ghost_phased and b.root_remaining<=0. and b.sink_remaining<=0. and b.companion_owner.is_empty() and not b.has_meta(&"temporal_discrete") and not b.has_meta(&"strong_hug_calm") and not b.squeeze_jammed() and b._is_dry(b.position,b.motion.elevation) and not (b.voluntary_motion_block_provider.is_valid() and b.voluntary_motion_block_provider.call(b))

static func _ready_luna(w:Node,b:Hero)->bool:
	var a:Node=w.actor
	return is_instance_valid(a) and a.record.category=="player" and w.active_character_key()=="LUNA" and a._can_act() and a.motion.grounded and not a.stowed and not a.is_attached() and not a.has_passenger() and a.location_id==b.location_id and absf(a.motion.elevation-b.motion.elevation)<2. and a.direction.length_squared()<.02 and w.hud.active_tool()=="wand" and w.tool_is_carried("wand") and w.fire.clock<0. and not w.comic_nudge.busy() and not w._magic_mode() and not w.moon.eyes_closed

static func _grip(w:Node)->Vector2:
	if w.moon.visual_state!="idle" or w.moon.direction not in [&"east",&"south",&"west"] or not w.moon.has_hand_grip():return Vector2.INF
	return w.moon.to_global(w.moon.right_hand_grip())

static func _palm_local(b:Hero,side:int)->Vector2:
	var size:float=b.body_size
	return Vector2(PALM.x*side,PALM.y*b.visual_squeeze_ratio(size))*size*Bank.stature("miya")-Vector2(0.,b.motion.elevation)

static func palm_world(b:Hero,side:int)->Vector2:return b.position+_palm_local(b,side)

static func _goal(w:Node,b:Hero,side:int)->Vector2:
	if not _ready_body(b) or not _ready_luna(w,b) or absf(w._shown_body_size(b)-b.body_size)>.015:return Vector2.INF
	var hand:=_grip(w)
	if not hand.is_finite():return Vector2.INF
	var goal:=hand-_palm_local(b,side)
	if goal.distance_to(b.position)>MAX_APPROACH or goal.distance_to(w.actor.position)<b.foot_radius()+w.actor.foot_radius()+3. or not w.spatial.contains(goal) or w._entity_location(goal)!=b.location_id:return Vector2.INF
	if not b.can_walk_probe(goal):return Vector2.INF
	# Don't pretend the physical touch is possible through another body.
	for id:String in w.entities.list_ids():
		var other:Node=w.entities.get_entity(id)
		if other==b or not is_instance_valid(other) or other.stowed:continue
		if absf(other.motion.elevation-b.motion.elevation)<other.body_height() and other.position.distance_to(goal)<other.foot_radius()+b.foot_radius():return Vector2.INF
	return goal

static func _finish(b:Hero)->void:
	b.miya_swat.clear()
	b.miya_swat_goal=Vector2.INF

static func _fallback(w:Node,b:Hero)->void:
	_finish(b)
	if is_instance_valid(w.actor):b.begin_hack_warning(w.actor.position)

static func begin_miya(w:Node,b:Hero)->bool:
	# A second clone is not allowed to seize the same real hand.
	for other:Hero in _miya(w):
		if other!=b and not other.miya_swat.is_empty():
			_fallback(w,b)
			return false
	_finish(b)
	var hand:=_grip(w)
	if not hand.is_finite():
		_fallback(w,b)
		return false
	var side:=1 if hand.x>b.position.x else -1
	var goal:=_goal(w,b,side)
	if not goal.is_finite():
		_fallback(w,b)
		return false
	b.hack_warning_remaining=0.
	b.hack_warning_face=Vector2.ZERO
	b.clear_meeting_drive()
	b.miya_swat={"phase":"APPROACH","remaining":Hero.SWAT_LIMITS.APPROACH,"face":side,"heading":String(w.moon.direction)}
	b.miya_swat_goal=goal
	return true

static func tick(w:Node,world_dt:float)->void:
	if world_dt<=0.:return
	for b:Hero in _miya(w):
		if b.miya_swat.is_empty():continue
		var row:=b.miya_swat
		if not _ready_body(b) or not _ready_luna(w,b):
			_finish(b)
			continue
		var delta:=world_dt*minf(b.local_time_scale(),w.actor.local_time_scale())
		var phase:String=row.phase
		var side:int=row.face
		if phase=="FOLLOW":
			row.remaining=maxf(0.,float(row.remaining)-delta)
			if row.remaining<=0.:_finish(b)
			continue
		if String(w.moon.direction)!=row.heading:
			_fallback(w,b)
			continue
		var goal:=_goal(w,b,side)
		if not goal.is_finite():
			_fallback(w,b)
			continue
		var gap:=goal.distance_to(b.position)
		row.remaining=maxf(0.,float(row.remaining)-delta)
		if phase=="APPROACH":
			b.miya_swat_goal=goal
			if gap<=ARRIVAL:
				row.phase="RAISE"
				row.remaining=Hero.SWAT_LIMITS.RAISE
				b.miya_swat_goal=Vector2.INF
			elif row.remaining<=0.:_fallback(w,b)
		else:
			if gap>CONTACT_EPS:
				_fallback(w,b)
				continue
			if row.remaining<=0.:
				if phase=="RAISE":
					row.phase="TOUCH"
					row.remaining=Hero.SWAT_LIMITS.TOUCH
				else:
					row.phase="FOLLOW"
					row.remaining=Hero.SWAT_LIMITS.FOLLOW

static func present_luna(w:Node)->void:
	# A pose only, no knockback, HP, forced control or changed parameters.
	for b:Hero in _miya(w):
		if b.miya_swat.get("phase")=="FOLLOW" and float(b.miya_swat.remaining)>.12 and _ready_luna(w,b) and w.moon.visual_state=="idle" and String(w.moon.direction)==b.miya_swat.heading:
			w.moon.show_hack_recoil(StringName(b.miya_swat.heading),w.actor.motion.elevation)
			return
