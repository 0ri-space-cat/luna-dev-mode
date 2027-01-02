extends "res://cast/city.gd"

func sculpt(parent:Node3D,id:String):
	role=id
	build_rig(parent)
	skin=skeleton.create_skin_from_rest_transforms()
	citizen()
	finish("Character",skin)
	make_wand()
	mark(0,.82,.65)
	finish("Wand",null)
