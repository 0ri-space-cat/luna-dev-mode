extends "res://qa/food_size_3d.gd"
## Same original pointer/E/physical resize/rewind/profile test, but capture
## a lossless native PNG of the actual enlarged object (no JPEG reel).
func test():
 proof=OS.get_environment("LUNA_ITEM_INK_PROOF")
 await super.test()
