extends "res://cast/keepers.gd"

func sculpt(parent:Node3D,id:String):
	role=id
	build_rig(parent)
	bone("Eyes","Head",Vector3(0,1.70,.26))
	if role in ["leya","miya","yuki"]:
		for edge in ["Front","Back"]:
			bone("Hem"+edge,"Pelvis",Vector3.UP*PELVIS)
	skin=skeleton.create_skin_from_rest_transforms()
	joint="Spine"
	stack(0,0,[[133,8],[146,8.5],[158,8]],{"oracle":"aa5d3b","administrator":"ffe3dc","ori":"fcf7ff","toffi":"fff1df"}.get(id,CITY[id][0] if id in CITY else tone),.51,.49)
	if id in FRIENDS:friend_model()
	elif id=="administrator":administrator()
	elif id=="oracle":oracle()
	else:citizen()
	finish("Character",skin)
	make_wand()
	mark(0,.82,.65)
	finish("Wand",null)
