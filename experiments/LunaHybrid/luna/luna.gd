extends Node3D
const Model = preload("res://luna/build.gd")
const STEP = .374
const SWING = .43
const CYCLE_DISTANCE = STEP/(1.-SWING)
const L1 = Model.PELVIS-Model.KNEE
const L2 = Model.KNEE-Model.ANKLE

var rig: Skeleton3D
var joints: Dictionary
var wand: MeshInstance3D
var lids := []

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
	pose(0.,0.,0.)

func rot(label:String,angle:float,roll:float=0.,yaw:=0.):
	rig.set_bone_pose_rotation(joints[label],Quaternion.from_euler(Vector3(angle,yaw,roll)))

func pose(phase:float,amount:float,time:float,run:=0.,air:=0.,rising:=0.):
	var a = phase*TAU
	var swing = sin(a)
	var bob = lerpf(-.019-.017*cos(2.*a+.32),-.060+.027*cos(2.*a-.69),run)
	var pelvis = Vector3(.016*swing*amount*(1.-air),Model.PELVIS+amount*bob*(1.-air)-.025*air,0.)
	rig.set_bone_pose_position(joints.Pelvis,pelvis)
	var breath = .005*sin(3.*time)*(1.-amount)
	rig.set_bone_pose_position(joints.Spine,Vector3.UP*(1.04-Model.PELVIS+breath))
	rot("Spine",-.035+amount*(.025+.132*run)*(1.-air)-.09*air*rising,.026*amount*swing*(1.-air))
	var heading:=wrapf(rotation.y,-PI,PI)
	var look:float=-signf(heading)*.10*smoothstep(.35,1.05,absf(heading))*(1.-smoothstep(1.2,2.1,absf(heading)))
	rot("Head",-.169-.018*amount-.045*amount*run+.011*amount*sin(a*2.-.42)*(1.-air),-.016*amount*swing*(1.-air),look)
	rot("Locks",.057*amount*sin(a*2.-.9)+.012*sin(2.4*time))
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
		var hip = pelvis+Vector3.RIGHT*Model.HALF_WIDTH*s
		solve(suffix,hip,goal,target.x)
		var arm = (-.37-.27*run)*cos(TAU*p+.13)*amount*(1.-air)
		rot("Shoulder"+suffix,arm-.20*air*rising,s*(.088+.38*air))
	var t = fposmod(time,6.8)
	var lid = roundi(5.*(1.-smoothstep(.043,.142,minf(absf(t-3.39),absf(t-5.97)))))
	for i in 6: lids[i].visible=i==lid
	var hand = rig.get_bone_global_pose(joints.ShoulderR)
	wand.position = hand*(Model.SOCKET-Vector3(.18,1.39,0))
	wand.rotation = Vector3(-.32+.045*amount*cos(a),-.24*sin(rotation.y),-.04*amount*swing)

# During support the shoe travels at exactly the opposite ground speed.
# Hermite swing matches both contact velocities, including at the loop seam.
func stride(p:float,run:=0.)->Vector3:
	var swing_time:=lerpf(SWING,.615,run)
	var step:=lerpf(STEP,.462,run)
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
