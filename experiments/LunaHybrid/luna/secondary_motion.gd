extends RefCounted
## Damped secondary bones on the real 3D rig, driven by measured motion.
## Every curl has its own mass/lag and follows its parent, not a texture
## wobble or a single rigid sheet. Bounds prevent violent flips.
var model:Node3D
var states:Dictionary={}
var prev_velocity:=Vector3.ZERO
var prev_yaw:=0.
var initialized:=false
var last_accel:=Vector3.ZERO
var last_turn:=0.
func _init(actor:Node3D):
	model=actor
func reset():
	states.clear()
	prev_velocity=Vector3.ZERO
	prev_yaw=model.rotation.y
	initialized=false
	last_accel=Vector3.ZERO
	last_turn=0.
	if is_instance_valid(model.rig):
		for name:String in model.joints.keys():
			if name.begins_with("Hair") or name.begins_with("Hat"):
				model.rig.set_bone_pose_rotation(model.joints[name],Quaternion.IDENTITY)
func _spring(name:String,target:Vector3,dt:float,hertz:float,damping:float,limit:Vector3)->Vector3:
	var record:Dictionary=states.get(name,{"angle":Vector3.ZERO,"speed":Vector3.ZERO})
	var angle:Vector3=record.angle
	var speed:Vector3=record.speed
	target=target.clamp(-limit,limit)
	# Small fixed internal steps keep 30/60 Hz stable even after a hard
	# landing, without unbounded integration or a cyclic pose timer.
	var count:=maxi(1,ceili(dt*180.))
	var h:=dt/float(count)
	var omega:=TAU*hertz
	for i in count:
		speed+=(omega*omega*(target-angle)-2.*damping*omega*speed)*h
		angle+=speed*h
		for axis in 3:
			if absf(angle[axis])>limit[axis]:
				angle[axis]=clampf(angle[axis],-limit[axis],limit[axis])
				if signf(speed[axis])==signf(angle[axis]):speed[axis]=0.
	record.angle=angle;record.speed=speed
	states[name]=record
	model.rig.set_bone_pose_rotation(model.joints[name],Quaternion.from_euler(angle))
	return angle

func update(dt:float,velocity:Vector3,amount:float,run:float,phase:float,time:float,air:float):
	if not initialized:
		prev_velocity=velocity
		prev_yaw=model.rotation.y
		initialized=true
	var body_basis:=model.global_transform.basis.orthonormalized()
	var local_velocity:=body_basis.inverse()*velocity
	var world_accel:Vector3=(velocity-prev_velocity)/maxf(.001,dt)
	var accel:=body_basis.inverse()*world_accel.limit_length(28.)
	var turn:=clampf(wrapf(model.rotation.y-prev_yaw,-PI,PI)/maxf(dt,.001),-5.0,5.0)
	prev_velocity=velocity
	prev_yaw=model.rotation.y
	last_accel=last_accel.lerp(accel,1.-exp(-dt*14.))
	last_turn=lerpf(last_turn,turn,1.-exp(-dt*10.))
	var a:=phase*TAU
	var side:=sin(a)*amount
	var stride:=sin(a*2.)*amount
	# The meadow's steady light breeze is spatial. It is not tied to
	# the character's local facing and is visible even while standing.
	var wind_world:=Vector3(.46*sin(time*.78)+.18*sin(time*1.7),0.,.32*cos(time*.64)+.16*cos(time*1.15))
	var wind_local:=body_basis.inverse()*wind_world
	var idle_wind:=Vector3(.22*wind_local.z,.046*sin(time*1.65),-.22*wind_local.x)*(1.-.35*amount)
	var breeze:=sin(time*1.65)*.025+sin(time*2.7+.3)*.012
	# Root hat follows the skull with just a small elastic shift. Curl
	# and hanging pom have visibly more delay and amplitude.
	var hat_root:=Vector3(
		clampf(.013*local_velocity.z+.0025*last_accel.z,-.055,.055)+.018*stride,
		-.018*last_turn,
		-.004*last_accel.x+.018*side)
	_spring("HatRoot",hat_root,dt,4.2,.82,Vector3(.075,.10,.08))
	var upper:=Vector3(
		.036*local_velocity.z+.009*last_accel.z-.011*last_accel.y+.047*stride+breeze,
		-.038*last_turn,
		-.035*local_velocity.x-.008*last_accel.x+.046*side)
	_spring("HatCurl",upper,dt,2.50,.54,Vector3(.26,.22,.21))
	var tip:=upper*Vector3(1.38,1.30,1.40)+Vector3(.04*sin(a-.8)*amount,0.,.04*sin(a-1.0)*amount)+idle_wind*.8
	_spring("HatTip",tip,dt,1.9,.50,Vector3(.36,.29,.30))
	# Long pink locks trail the true movement. Adjacent curls have small
	# different phases/frequencies so the ends fan instead of moving as
	# one rigid plate. Front bangs and facial details remain anchored.
	var local:=Vector3(
		.115*local_velocity.z+.013*last_accel.z-.013*last_accel.y,
		-.047*last_turn,
		-.082*local_velocity.x-.012*last_accel.x)
	for i in 12:
		var lag:=float(i)*.54
		var flutter:=Vector3(
			(.068+.040*run)*sin(a*2.-lag)*amount+breeze*sin(time*.8+lag),
			.068*sin(a-lag)*amount,
			(.070+.053*run)*sin(a-lag*.8)*amount)
		var offset:=float(i%3-1)*.042
		var mid:=local+flutter+idle_wind*.68+Vector3(.04*air,offset*amount,.023*sin(time*2.+lag))
		var limit:=Vector3(.61,.40,.48)
		# Short side curls sit near the lenses; keep them from crossing
		# the cheeks. Outer/back ends get the full dynamic range.
		if i>=10:limit*=.62
		_spring("HairMid%d"%i,mid,dt,3.0+float(i%4)*.20,.69,limit)
		var end:=local*1.42+flutter*2.15+idle_wind*1.75+Vector3(.035*sin(a-lag)*amount+.030*sin(time*1.55+lag),.025*sin(time*2.+lag),.035*sin(a*2.-lag)*amount)
		_spring("HairTip%d"%i,end,dt,2.0+float(i%3)*.18,.53,limit*1.25)
