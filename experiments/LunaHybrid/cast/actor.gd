extends "res://luna/luna.gd"
## Visual actor only. The caller owns movement, collision and time.
const Builder=preload("res://cast/model.gd")
@export var character:String="chibi"
var mini:=false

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
	if character in Builder.FRIENDS:
		var heights:={"miya":1.02,"yuki":1.01,"leya":.985,"oni":.945,"toffi":.965,"ori":.89}
		rig.scale=Vector3.ONE*heights[character]
		pose(0.,0.,0.)
		return
	rig.scale=Vector3(.86,.685,.86)
	rig.set_bone_pose_scale(joints.Head,Vector3(1.32,1.56,1.32))
	pose(0.,0.,0.)

func motion_pose(phase:float,amount:float,time:float,run:float,air:float,rising:float,dt:float,velocity:Vector3,grounded:bool):
	last_foot_targets=gait.update(dt,phase,run,velocity/rig.scale,grounded)
	pose(phase,amount,time,run,air,rising,last_foot_targets)
	if secondary:secondary.update(dt,velocity,amount,run,phase,time,air)
