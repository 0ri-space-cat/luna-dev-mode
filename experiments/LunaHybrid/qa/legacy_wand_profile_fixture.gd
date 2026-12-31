extends RefCounted
## Only historical regression scenarios written for the former four slots.
## Fresh games and the seven-element catalogue test never call this fixture.
const Pair=preload("res://scripts/skeleton/wand_pair_2d.gd")
static func install(g:Node):
	var config:Dictionary=g.wands.magic.loadouts[Pair.ORIGINAL]
	config.slots=[0,1,2,3]
	config.selected=0
	g.wands.present_profile()
