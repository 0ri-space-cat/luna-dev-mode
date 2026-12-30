extends RefCounted
## Physical contact law for the 3D body. The animation never advances
## independently of real displacement. World-space support feet stay
## planted; only an actual lifted swing/catch step can relocate them.
const PELVIS:=.895
const ANKLE:=.191
const HALF_WIDTH:=.121
const WALK_STEP:=.49
const RUN_STEP:=.57
const WALK_SWING:=.47
const RUN_SWING:=.61
const WALK_LIFT:=.105
const RUN_LIFT:=.19
var actor:Node3D
var feet:Dictionary={}
var initialized:=false
var last_root:=Vector3.INF
var grounded_last:=false
var forced_steps:=0

func _init(model:Node3D):
	actor=model

static func cycle(run:float)->float:
	return lerpf(WALK_STEP,RUN_STEP,run)/(1.-lerpf(WALK_SWING,RUN_SWING,run))

func reset():
	feet.clear()
	initialized=false
	grounded_last=false
	last_root=Vector3.INF

func _neutral(side:int)->Vector3:
	return actor.to_global(Vector3(side*(HALF_WIDTH+.042),ANKLE,.025*side))

func _initialize_feet():
	feet.clear()
	for side:int in [-1,1]:
		var neutral:=_neutral(side)
		feet[side]={
			"anchor":neutral,"point":neutral,"start":neutral,"end":neutral,
			"swing":false,"forced":false,"forced_age":0.0,"duration":.16,
			"support":true,"lift":0.0,"toe":0.0
		}
	initialized=true

func _step_end(side:int,velocity:Vector3,phase:float,run:float)->Vector3:
	var root:=actor.global_position
	var scale:=actor.global_transform.basis.x.length()
	var lateral:=actor.global_transform.basis.x.normalized()*float(side)*(HALF_WIDTH+.018)*scale
	var swing:=lerpf(WALK_SWING,RUN_SWING,run)
	var stride:=lerpf(WALK_STEP,RUN_STEP,run)*scale
	var v:=Vector3(velocity.x,0.,velocity.z)
	var step_axis:=v.normalized() if v.length_squared()>.01 else actor.global_transform.basis.z.normalized()
	var remaining:=swing*(1.-phase)
	var future_distance:=cycle(run)*scale*remaining
	# At the end of swing half of the next stance remains ahead of the
	# hips. Predict along the actual travel direction, not the painted yaw.
	return root+lateral+Vector3.UP*(ANKLE*scale)+step_axis*(future_distance+stride*.46)*clampf(v.length()/.7,0.,1.)

func _start_forced(state:Dictionary,end:Vector3,duration:float):
	state.forced=true
	state.forced_age=0.
	state.duration=duration
	state.start=state.point
	state.end=end
	state.support=false
	state.swing=false
	forced_steps+=1

func _advance_forced(state:Dictionary,dt:float):
	state.forced_age+=dt
	var u:=clampf(float(state.forced_age)/float(state.duration),0.,1.)
	var blend:=smoothstep(0.,1.,u)
	var scale:=actor.global_transform.basis.x.length()
	state.point=state.start.lerp(state.end,blend)+Vector3.UP*(sin(PI*u)*.065*scale)
	state.lift=sin(PI*u)*.065
	state.toe=.12*sin(TAU*u)
	if u>=1.:
		state.forced=false
		state.anchor=state.end
		state.point=state.end
		state.support=true
		state.toe=0.

func update(dt:float,phase:float,run:float,velocity:Vector3,grounded:bool)->Dictionary:
	var root:=actor.global_position
	var speed:=Vector2(velocity.x,velocity.z).length()
	if not grounded:
		grounded_last=false
		last_root=root
		return {}
	if not initialized or not grounded_last or (last_root.is_finite() and root.distance_to(last_root)>1.0):
		_initialize_feet()
	grounded_last=grounded
	last_root=root
	var scale:=actor.global_transform.basis.x.length()
	var swing_time:=lerpf(WALK_SWING,RUN_SWING,run)
	var targets:Dictionary={}
	var settling:=bool(feet[-1].forced) or bool(feet[1].forced)
	for side:int in [-1,1]:
		var state:Dictionary=feet[side]
		var p:=fposmod(phase+(.5 if side>0 else 0.),1.)
		var neutral:=_neutral(side)
		# A stop contains a real small catch step. Never leave a swing leg
		# suspended or slide both shoes into the neutral stance.
		if state.forced:
			# Predict the landing point through the remaining catch time.
			# Otherwise a running character outruns its very own short
			# corrective step and the shoe is already behind its reach.
			if speed>.10:
				var remaining:=maxf(0.,float(state.duration)-float(state.forced_age))
				var v:=Vector3(velocity.x,0.,velocity.z)
				var planned:=neutral+v*(remaining+.035)
				state.end=state.end.lerp(planned,1.-exp(-dt*20.))
			_advance_forced(state,dt)
		elif speed<.10:
			if not settling and state.point.distance_to(neutral)>.047*scale:
				_start_forced(state,neutral,.17)
				settling=true
				_advance_forced(state,dt)
			elif state.swing:
				# Finish the already moving shoe first.
				_start_forced(state,neutral,.14)
				settling=true
				_advance_forced(state,dt)
			else:
				state.point=state.anchor
				state.support=true
				state.toe=0.
		elif p<swing_time:
			var u:=p/swing_time
			if not state.swing:
				state.start=state.point
				state.end=_step_end(side,velocity,u,run)
				state.swing=true
			var desired:=_step_end(side,velocity,u,run)
			state.end=state.end.lerp(desired,1.-exp(-dt*12.))
			var blend:=smoothstep(0.,1.,u)
			var lift:=pow(sin(PI*u),1.6)*lerpf(WALK_LIFT,RUN_LIFT,run)
			state.point=state.start.lerp(state.end,blend)+Vector3.UP*(lift*scale)
			state.support=false
			state.lift=lift
			state.toe=.28*sin(TAU*u)
		else:
			if state.swing:
				state.anchor=state.end
				state.swing=false
			var local:=actor.to_local(state.anchor)
			# A rapid turn/reversal can pull the hip outside anatomical
			# reach. Relocate via a short lifted catch, never a floor skid.
			var gap:=Vector2(local.x-float(side)*HALF_WIDTH,local.z)
			if gap.length()>.32:
				var v:=Vector3(velocity.x,0.,velocity.z)
				var settle:=actor.to_global(Vector3(float(side)*(HALF_WIDTH+.02),ANKLE,0.))+v*.16
				_start_forced(state,settle,.14)
				_advance_forced(state,dt)
			else:
				# The entire prototype has planar real support surfaces;
				# position height follows the actual floor after a landing.
				state.anchor.y=root.y+ANKLE*scale
				state.point=state.anchor
				state.support=true
				state.lift=0.
				state.toe=0.
		var goal:Vector3=actor.to_local(state.point)
		targets["L" if side<0 else "R"]={"goal":goal,"toe":float(state.toe),"support":bool(state.support),"world":state.point}
	return targets
