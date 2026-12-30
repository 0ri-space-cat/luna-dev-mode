extends Node3D
const Model = preload("res://luna/build.gd")
const Gait=preload("res://luna/gait.gd")
const Secondary=preload("res://luna/secondary_motion.gd")
const STEP = Gait.WALK_STEP
const SWING = Gait.WALK_SWING
const CYCLE_DISTANCE = STEP/(1.-SWING)
const L1 = Model.PELVIS-Model.KNEE
const L2 = Model.KNEE-Model.ANKLE

var rig: Skeleton3D
var joints: Dictionary
var wand: MeshInstance3D
var lids := []
var gait:RefCounted
var secondary:RefCounted
var last_foot_targets:Dictionary={}

func _ready():
	if has_node("LunaRig"):
		rig=$LunaRig
	elif ResourceLoader.exists("res://LunaRig.scn"):
		rig=load("res://LunaRig.scn").instantiate()
		add_child(rig)
	else:
		var model = Model.new()
		model.build(self)
		rig = model.skeleton
	joints={}
	for i in rig.get_bone_count():
		joints[String(rig.get_bone_name(i))]=i
	wand = rig.get_node("Wand")
	wand.hide() # Empty-handed until an actual tool action is implemented.
	for i in 6:
		lids.append(rig.get_node("Blink"+str(i)))
	gait=Gait.new(self)
	secondary=Secondary.new(self)
	pose(0.,0.,0.)

func rot(label:String,angle:float,roll:float=0.,yaw:=0.):
	rig.set_bone_pose_rotation(joints[label],Quaternion.from_euler(Vector3(angle,yaw,roll)))

func reset_motion():
	if is_instance_valid(gait):gait.reset()
	if is_instance_valid(secondary):secondary.reset()
	last_foot_targets.clear()

func motion_pose(phase:float,amount:float,time:float,run:float,air:float,rising:float,dt:float,velocity:Vector3,grounded:bool):
	last_foot_targets=gait.update(dt,phase,run,velocity,grounded)
	pose(phase,amount,time,run,air,rising,last_foot_targets)
	secondary.update(dt,velocity,amount,run,phase,time,air)

func pose(phase:float,amount:float,time:float,run:=0.,air:=0.,rising:=0.,feet:Dictionary={}):
	var a = phase*TAU
	var swing = sin(a)
	# The older half-size stride made six tiny identical footfalls per
	# second. A lower, breathing pelvis gives room for real long steps.
	var bob = lerpf(-.068-.026*cos(2.*a+.32),-.092+.042*cos(2.*a-.69),run)
	var pelvis = Vector3(.026*swing*amount*(1.-air),Model.PELVIS+amount*bob*(1.-air)-.025*air,.018*amount*sin(a*2.+.35)*(1.-air))
	rig.set_bone_pose_position(joints.Pelvis,pelvis)
	var breath = .005*sin(3.*time)*(1.-amount)
	rig.set_bone_pose_position(joints.Spine,Vector3.UP*(1.04-Model.PELVIS+breath))
	rot("Spine",-.035+amount*(.065+.150*run)*(1.-air)-.09*air*rising,.043*amount*swing*(1.-air),.09*amount*cos(a)*(1.-air))
	var heading:=wrapf(rotation.y,-PI,PI)
	var look:float=-signf(heading)*.47*smoothstep(.35,1.15,absf(heading))*(1.-smoothstep(1.45,2.15,absf(heading)))
	rot("Head",-.169-.042*amount-.08*amount*run+.019*amount*sin(a*2.-.42)*(1.-air),-.025*amount*swing*(1.-air),look-.06*amount*cos(a))
	rot("Locks",0.) # Individual weighted locks are driven by secondary motion.
	for s in [-1,1]:
		var suffix = "L" if s<0 else "R"
		var p = fposmod(phase+(.5 if s>0 else 0.),1.)
		var target = stride(p,run)*amount
		# Physical ascent drives a real tucked-knee pose through existing IK.
		# Blend into the actual stride on landing, no frame switching.
		var tuck:=Vector3(.06*s,.17+.08*rising+(.065 if s>0 else 0.),.13 if s>0 else -.10)
		target=target.lerp(tuck,air)
		var standing:float=(1.-amount)*(1.-air)
		var goal = Vector3(Model.HALF_WIDTH*s+.047*s*standing,Model.ANKLE+target.y,target.z+.028*s*standing)
		var toe:float=target.x
		if feet.has(suffix) and air<.99:
			var data:Dictionary=feet[suffix]
			goal=goal.lerp(data.goal,1.-air)
			toe=lerpf(toe,float(data.toe),1.-air)
		var hip = pelvis+Vector3.RIGHT*Model.HALF_WIDTH*s
		solve(suffix,hip,goal,toe)
		# Opposite arm swing with a real bend at elbow and wrist; the
		# shoulder no longer rotates an entire rigid sleeve.
		var arm = (-.44-.32*run)*cos(TAU*p+.12)*amount*(1.-air)
		rot("Shoulder"+suffix,arm-.24*air*rising,s*(.075+.28*air),s*.035*amount)
		var elbow:=-(.15+.46*run)*amount*(.75+.25*sin(TAU*p+.32))-.22*air
		rot("Elbow"+suffix,elbow,s*.032*amount)
		rot("Wrist"+suffix,-.08*amount*cos(TAU*p+.55),s*.045*amount)
	var t = fposmod(time,6.8)
	var lid = roundi(5.*(1.-smoothstep(.043,.142,minf(absf(t-3.39),absf(t-5.97)))))
	for i in 6: lids[i].visible=i==lid
	var hand = rig.get_bone_global_pose(joints.ShoulderR)
	wand.position = hand*(Model.SOCKET-Vector3(.18,1.39,0))
	wand.rotation = Vector3(-.32+.045*amount*cos(a),-.24*sin(rotation.y),-.04*amount*swing)

# During support the shoe travels at exactly the opposite ground speed.
# Hermite swing matches both contact velocities, including at the loop seam.
func stride(p:float,run:=0.)->Vector3:
	var swing_time:=lerpf(SWING,Gait.RUN_SWING,run)
	var step:=lerpf(STEP,Gait.RUN_STEP,run)
	var cycle:=step/(1.-swing_time)
	if p>=swing_time:
		return Vector3(0,0,step*.5-(p-swing_time)*cycle)
	var u = p/swing_time
	var envelope = pow(sin(PI*u),2.)
	var z = step*(smoothstep(0.,1.,u)-.5)-cycle*swing_time*u*(1.-u)*(1.-2.*u)
	return Vector3(envelope*(.115+.365*cos(PI*u)),envelope*(.139+.095*run),z)

func solve(side:String,hip:Vector3,goal:Vector3,toe:float):
	var axis = goal-hip
	var d = clampf(axis.length(),absf(L1-L2)+.0001,L1+L2-.00001)
	var dir = axis.normalized()
	var forward = (Vector3.BACK-dir*dir.z).normalized()
	var along = (L1*L1-L2*L2+d*d)/(2.*d)
	var hinge = dir*along+forward*sqrt(maxf(0.,L1*L1-along*along))
	var thigh = Quaternion(Vector3.DOWN,hinge.normalized())
	var shin = Quaternion(Vector3.DOWN,(dir*d-hinge).normalized())
	rig.set_bone_pose_rotation(joints["Thigh"+side],thigh)
	rig.set_bone_pose_rotation(joints["Shin"+side],thigh.inverse()*shin)
	rig.set_bone_pose_rotation(joints["Foot"+side],shin.inverse()*Quaternion(Vector3.RIGHT,toe))
