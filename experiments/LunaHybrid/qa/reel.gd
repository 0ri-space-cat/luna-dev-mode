extends SceneTree
# A native movie from the actual gameplay entry, no animation mockup.
const Meadow=preload("res://meadow.tscn")
var w:Node
func _initialize():call_deferred("_test")
func frames(seconds:float):
	for i in roundi(seconds*30.):await physics_frame
func key(k:Key,down:bool):
	var event:=InputEventKey.new()
	event.physical_keycode=k;event.keycode=k;event.pressed=down
	Input.parse_input_event(event);Input.flush_buffered_events()
func gesture(keys:Array,seconds:float):
	for k:Key in keys:key(k,true)
	await frames(seconds)
	for k:Key in keys:key(k,false)
func _test():
	Engine.physics_ticks_per_second=30
	root.size=Vector2i(1280,720)
	w=Meadow.instantiate()
	root.add_child(w);current_scene=w
	await frames(.5)
	# Continuous octagonal walk, not eight teleports. The physical feet
	# finish near their starting point and the camera remains on the art.
	for direction:Array in [[KEY_D],[KEY_D,KEY_S],[KEY_S],[KEY_S,KEY_A],[KEY_A],[KEY_A,KEY_W],[KEY_W],[KEY_W,KEY_D]]:
		await gesture(direction,.55)
	await frames(.35)
	key(KEY_2,true);key(KEY_2,false)
	await frames(.6)
	key(KEY_SPACE,true);key(KEY_SPACE,false)
	await frames(.85)
	key(KEY_SHIFT,true);key(KEY_D,true)
	await frames(.35)
	key(KEY_SPACE,true);key(KEY_SPACE,false)
	await frames(.42)
	key(KEY_D,false);key(KEY_SHIFT,false)
	await frames(.6)
	await gesture([KEY_A],.65)
	await frames(.35)
	key(KEY_1,true);key(KEY_1,false)
	await frames(.8)
	print("REEL COMPLETE, physical body grounded ",w.player.is_on_floor())
	quit()
