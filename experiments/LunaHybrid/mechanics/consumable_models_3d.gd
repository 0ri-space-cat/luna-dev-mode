extends RefCounted
## The physical pocket/throw factories share the original collectible art bank.
const Bank=preload("res://items3d/item_bank_3d.gd")
static func food(id:String)->Node3D:return Bank.food(Bank.food_variant(id))
static func donut()->Node3D:return Bank.food("donut")
static func vial(tint:=Color("#e9add1"),effects:Array=[])->Node3D:return Bank.potion(Bank.family(effects) if not effects.is_empty() else "vital",tint)
