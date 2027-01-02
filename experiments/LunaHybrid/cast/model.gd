extends "res://cast/keepers.gd"

# Keep the rest skeleton and the mesh in the same space before skinning.
func bone(label:String,parent:String,origin:Vector3):
	if role=="oni":
		if label.begins_with("Shin"):origin.y=ONI_KNEE
		if label.begins_with("Foot"):origin.y=ONI_ANKLE
	super.bone(label,parent,origin)

func sculpt(parent:Node3D,id:String):
	role=id
	build_rig(parent)
	bone("Eyes","Head",Vector3(0,1.70,.26))
	if id=="miya":
		for side in [-1,1]:
			bone("Braid"+("L" if side<0 else "R"),"Spine",Vector3(.19*side,1.49,.12))
	if role in ["leya","miya","yuki","toffi"]:
		for edge in ["Front","Back"]:
			bone("Hem"+edge,"Pelvis",Vector3.UP*PELVIS)
	skin=skeleton.create_skin_from_rest_transforms()
	joint="Spine"
	var neck:=[[133,8],[146,8.5],[158,8]]
	if id in FRIENDS:
		neck=[[134,9],[140,7.3],[145,6.2],[151,6.6],[160,8]]
	stack(0,0,neck,{"oni":"ffcebf","miya":"ffdac2","yuki":"ffdab9","oracle":"aa5d3b","administrator":"ffe3dc","ori":"fffdfa","toffi":"fff9ea"}.get(id,CITY[id][0] if id in CITY else tone),.51,.49)
	if id in FRIENDS:friend_model()
	elif id=="administrator":administrator()
	elif id=="oracle":oracle()
	else:citizen()
	finish("Character",skin)
	make_wand()
	mark(0,.82,.65)
	finish("Wand",null)
