extends "res://luna/luna.gd"
## Visual actor only. The caller owns movement, collision and time.
const Builder=preload("res://cast/model.gd")
@export var character:String="chibi"
var mini:=false

# Stature, body width/depth and independent portrait dimensions.
# Keep the rest joints, clothing and prints in the same proportions.
const FIT={
	"miya":[1.02,1.,1.,Vector3(.98,.935,.98)],
	"yuki":[1.01,.805,.89,Vector3(.955,1.,.97)],
	"oni":[.945,.84,.91,Vector3(.975,.925,.96)],
	"toffi":[.965,.855,.92,Vector3(.947,.985,.99)],
	"leya":[.91,.775,.855,Vector3(.903,.97,.931)],
	"ori":[.89,1.,1.,Vector3.ONE]
}

func _ready():
	mini=character=="chibi"
	if mini or character=="luna":
		super()
		if mini:
			rig.scale=Vector3(.66,.555,.66)
			rig.set_bone_pose_scale(joints.Head,Vector3(1.15,1.28,1.15))
		return
	var model=Builder.new()
	model.sculpt(self,character)
	rig=model.skeleton
	joints=model.bones
	wand=rig.get_node("Wand")
	wand.hide()
	gait=Gait.new(self)
	if character in ["oracle","administrator"]:
		rig.scale=Vector3.ONE*(1.09 if character=="administrator" else 1.)
		pose(0.,0.,0.)
		return
	if character in Builder.FRIENDS:
		var fit:Array=FIT[character]
		var proportions:=Vector3(fit[1],1.,fit[2])
		rig.scale=proportions*float(fit[0])
		rig.set_bone_pose_scale(joints.Head,fit[3]/proportions)
		var neck:=rig.get_bone_rest(joints.Head).origin
		neck.y-=.04 if character in ["miya","yuki","ori"] else .021
		rig.set_bone_pose_position(joints.Head,neck)
		pose(0.,0.,0.)
		return
	rig.scale=Vector3(.86,.685,.86)
	rig.set_bone_pose_scale(joints.Head,Vector3(1.32,1.56,1.32))
	pose(0.,0.,0.)

func solve(side:String,hip:Vector3,goal:Vector3,toe:float):
	if character!="oni":
		super.solve(side,hip,goal,toe)
		return
	# Keep the original sole target when transferring the gait to a lower
	# ankle. The shared planted-leg solver reads actual rest bone lengths.
	var pitch:=Quaternion(Vector3.RIGHT,toe)
	var ankle:=goal+pitch*(Vector3.UP*(Builder.ONI_ANKLE-Builder.ANKLE))
	_nap_leg_ground(side,ankle,1.)
	var foot:int=joints["Foot"+side]
	rig.set_bone_pose_rotation(foot,rig.get_bone_pose_rotation(foot)*pitch)

func motion_pose(phase:float,amount:float,time:float,run:float,air:float,rising:float,dt:float,velocity:Vector3,grounded:bool):
	last_foot_targets=gait.update(dt,phase,run,velocity/rig.scale,grounded)
	pose(phase,amount,time,run,air,rising,last_foot_targets)
	if secondary:secondary.update(dt,velocity,amount,run,phase,time,air)

func pose(phase:float,amount:float,time:float,run:=0.,air:=0.,rising:=0.,feet:Dictionary={}):
	if character not in ["administrator","oracle"]:
		super(phase,amount,time,run,air,rising,feet)
		if character in Builder.FRIENDS:
			var pitch:=Quaternion(Vector3.RIGHT,.070)
			rig.set_bone_pose_rotation(joints.Head,rig.get_bone_pose_rotation(joints.Head)*pitch)
		if character=="miya":
			# A forward sleeve lifts the hanging end away from the flask and elbow.
			for side in [-1,1]:
				var suffix:="L" if side<0 else "R"
				var reach:=clampf(-rig.get_bone_pose_rotation(joints["Shoulder"+suffix]).get_euler().x,0.,1.1)
				rot("Braid"+suffix,-.24*reach,-side*.097*smoothstep(.22,.6,reach))
		if joints.has("HemFront"):
			# The shared skirt follows the foremost knee, not either leg alone.
			var left:=rig.get_bone_pose_rotation(joints.ThighL).get_euler().x
			var right:=rig.get_bone_pose_rotation(joints.ThighR).get_euler().x
			# Rotate the edge and give the cloth extra depth as the knee rises.
			var forward:=clampf(-minf(left,right),0.,1.32)
			rot("HemFront",-.62*forward)
			rig.set_bone_pose_position(joints.HemFront,Vector3(0,.036,.089)*forward*forward)
			rot("HemBack",clampf(maxf(left,right)*.80,0.,.76))
		return
	var hover:=character=="administrator"
	super(phase,0.,time)
	rot("Head",-.045,0.,.04*sin(time))
	if hover:
		rig.position.y=.069+.05*sin(time*1.9)
		rig.get_node("Halo").position.y=.016*sin(time*2.7+.3)
		rig.get_node("Character").position.y=.022*cos(time*2.4)
		for s in [-1,1]:
			var suffix:="L" if s<0 else "R"
			rot("Shoulder"+suffix,0.,s*.052*sin(time*1.9+.3))
			rot("Elbow"+suffix,0.)

func _update_lids():
	if not joints.has("Eyes"):
		super()
		return
	var close:=maxf(maxf(nap_eye_amount,held_eye_amount),natural_lid_index/5.)
	rig.set_bone_pose_scale(joints.Eyes,Vector3(1.,lerpf(1.,.11,close),1.))
