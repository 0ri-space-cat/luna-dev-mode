extends RefCounted
## Size is the only life-stage signal. Use the existing saved local clock,
## so rewind, stasis, pause and acceleration need no wall-clock timer.
const Cat=preload("res://cat/sdf_cat.gd")
const Handheld=preload("res://mechanics/tamagotchi_runtime_3d.gd")
const Clock=preload("res://mechanics/world_clock_3d.gd")
const GROWTH_SECONDS:=3.*1440./Clock.MINUTES_PER_SIM_SECOND
const STEP:=.02
const PERIOD:=GROWTH_SECONDS/22.

static func grow(body:RigidBody3D,dt:float):
	if body.size_goal>=1. or body.held or body.hand_carried or body.stored or body.portal_pending() or body.in_stasis() or body.has_meta("alchemy_size_active") or body.has_meta("lake_birth_active"):return
	if not body.record.get_parameter("alive") or absf(body.size_goal-body.size_current)>.001:return
	var now:float=body.phase_time
	if floori((now+.000001)/PERIOD)==floori((now-dt+.000001)/PERIOD):return
	var next:=minf(1.,body.size_goal+STEP)
	if body.can_place(body.global_position,next):
		# Use the actual size spring and existing collider-fit safeguards.
		body.record.parameters["size"]=next
		body.size_goal=next

static func _danger(body:RigidBody3D,game:Node,range_limit:float)->Vector3:
	var away:=Vector3.ZERO
	var nearest:=range_limit
	for other:RigidBody3D in game.foxes.values():
		if other==body or other.stored or other.portal_pending() or other.hp<=0:continue
		if other.burned<=0. and other.get_parameter("behavior_mode")!="ATTACK" and other.get_parameter("luna_relation")!="HOSTILE" and other.get_meta("alchemy_social","")!="RAGE":continue
		var offset:Vector3=body.global_position-other.global_position
		if absf(offset.y)>.9:continue
		offset.y=0.
		if offset.length()<nearest:
			nearest=offset.length()
			away=offset.normalized()
	return away

static func attached_to_luna(body:RigidBody3D)->bool:
	var relation:String=body.get_parameter("luna_relation")
	return relation in ["FRIEND","LOVE"] or (relation=="NEUTRAL" and body.get_meta(Handheld.CARED_META,false))

static func steer(body:RigidBody3D,dt:float,speed:float)->Vector3:
	var game:=body.get_parent()
	var young:=Cat.youth(body.size_current)
	var relation:String=body.get_parameter("luna_relation")
	var to_luna:Vector3=body.brain.global_position-body.global_position
	to_luna.y=0.
	var away:=_danger(body,game,1.+young)
	if relation=="AFRAID" and to_luna.length()<2.4:away=-to_luna.normalized()
	if body.burned>0. and away.is_zero_approx():away=-to_luna.normalized()
	if not away.is_zero_approx():
		body.wander_timer=0.
		return body.pursuit.steer(away,true)*speed*(1.1+young*1.22)
	# A friendly kitten keeps up from farther away. The others dash in
	# to investigate, pause at Luna's boots and then dart off again.
	var attached:=attached_to_luna(body)
	var curious:=attached or relation=="NEUTRAL"
	var offset:=float(absi(body.entity_id.hash())%97)/97.
	var beat:=fposmod(body.phase_time+offset*2.7,2.7)
	if curious and young>.16 and (attached or beat<1.6) and absf(body.brain.global_position.y-body.global_position.y)<.8 and to_luna.length()<(5. if attached else 1.15+young*1.85) and game.health>0. and not game.world.player_outside:
		if to_luna.length()<.53 or beat<.26:return Vector3.ZERO
		return body.pursuit.steer(to_luna)*speed*(.85+.96*young)
	body.wander_timer-=dt
	if body.wander_timer<=0.:
		body.wander_timer=body.rng.randf_range(.8,2.4)*(1.-.68*young)
		var a:float=body.rng.randf()*TAU
		body.wander_dir=Vector3(cos(a),0.,sin(a)) if body.rng.randf()>.3 else Vector3.ZERO
	return body.pursuit.steer(body.wander_dir)*speed*(.78+.85*young)
