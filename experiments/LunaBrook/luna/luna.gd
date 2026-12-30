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
	for i in 6:
		lids.append(rig.get_node("Blink"+str(i)))
	pose(0.,0.,0.)

func rot(label:String,angle:float,roll:float=0.):
	rig.set_bone_pose_rotation(joints[label],Quaternion.from_euler(Vector3(angle,0,roll)))

func pose(phase:float,amount:float,time:float):
	var a = phase*TAU
	var swing = sin(a)
	var bob = -.019-.017*cos(2.*a+.32)
	var pelvis = Vector3(.016*swing,Model.PELVIS+amount*bob,0.)
	rig.set_bone_pose_position(joints.Pelvis,pelvis)
	var breath = .005*sin(3.*time)*(1.-amount)
	rig.set_bone_pose_position(joints.Spine,Vector3.UP*(1.04-Model.PELVIS+breath))
	rot("Spine",-.035+amount*.025,.026*amount*swing)
	rot("Head",-.169-.018*amount+.011*amount*sin(a*2.-.42),-.016*amount*swing)
	rot("Locks",.057*amount*sin(a*2.-.9)+.012*sin(2.4*time))
	for s in [-1,1]:
		var suffix = "L" if s<0 else "R"
		var p = fposmod(phase+(.5 if s>0 else 0.),1.)
		var target = stride(p)*amount
		var goal = Vector3(Model.HALF_WIDTH*s,Model.ANKLE+target.y,target.z)
		var hip = pelvis+Vector3.RIGHT*Model.HALF_WIDTH*s
		solve(suffix,hip,goal,target.x)
		var arm = -.37*cos(TAU*p+.13)*amount
		rot("Shoulder"+suffix,arm if s<0 else -.76+.20*arm,s*.088)
	var t = fposmod(time,6.8)
	var lid = roundi(5.*(1.-smoothstep(.043,.142,minf(absf(t-3.39),absf(t-5.97)))))
	for i in 6: lids[i].visible=i==lid
	var hand = rig.get_bone_global_pose(joints.ShoulderR)
	wand.position = hand*(Model.SOCKET-Vector3(.18,1.39,0))
	wand.rotation = Vector3(-.32+.045*amount*cos(a),-.24*sin(rotation.y),-.04*amount*swing)

# During support the shoe travels at exactly the opposite ground speed.
# Hermite swing matches both contact velocities, including at the loop seam.
func stride(p:float)->Vector3:
	if p>=SWING:
		return Vector3(0,0,STEP*.5-(p-SWING)*CYCLE_DISTANCE)
	var u = p/SWING
	var envelope = pow(sin(PI*u),2.)
	var z = STEP*(smoothstep(0.,1.,u)-.5)-CYCLE_DISTANCE*SWING*u*(1.-u)*(1.-2.*u)
	return Vector3(envelope*(.115+.365*cos(PI*u)),envelope*.139,z)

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
