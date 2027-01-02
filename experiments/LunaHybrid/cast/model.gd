extends "res://cast/keepers.gd"

func sculpt(parent:Node3D,id:String):
	role=id
	build_rig(parent)
	skin=skeleton.create_skin_from_rest_transforms()
	if id in FRIENDS:friend_model()
	elif id=="administrator":administrator()
	elif id=="oracle":oracle()
	else:citizen()
	finish("Character",skin)
	make_wand()
	mark(0,.82,.65)
	finish("Wand",null)
