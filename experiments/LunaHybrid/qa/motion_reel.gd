extends SceneTree
# Native 60 fps gameplay recording: same physical controller/rig; focus
# on walking, acceleration, running, sharp stop, turn and actual jump.
const Meadow=preload("res://meadow.tscn")
var w:Node
const HZ:=60
func _initialize():call_deferred("_test")
func frames(seconds:float):
	for i in roundi(seconds*HZ):await physics_frame
func key(k:Key,down:bool):
	var event:=InputEventKey.new()
	event.physical_keycode=k;event.keycode=k;event.pressed=down
	Input.parse_input_event(event);Input.flush_buffered_events()
func gesture(keys:Array,seconds:float):
	for k:Key in keys:key(k,true)
	await frames(seconds)
	for k:Key in keys:key(k,false)
func _test():
	Engine.physics_ticks_per_second=HZ
	root.size=Vector2i(1280,720)
	w=Meadow.instantiate()
	root.add_child(w);current_scene=w
	await frames(.5)
	key(KEY_2,true);key(KEY_2,false)
	await frames(.65)
	await gesture([KEY_D],.9)
	await frames(.40)
	await gesture([KEY_A],.85)
	await frames(.38)
	await gesture([KEY_D,KEY_SHIFT],.73)
	await frames(.65)
	await gesture([KEY_A,KEY_S],.65)
	await frames(.28)
	key(KEY_SPACE,true);key(KEY_SPACE,false)
	await frames(.85)
	key(KEY_SHIFT,true);key(KEY_A,true)
	await frames(.25)
	key(KEY_SPACE,true);key(KEY_SPACE,false)
	await frames(.44)
	key(KEY_SHIFT,false);key(KEY_A,false)
	await frames(.7)
	await gesture([KEY_W],.52)
	await frames(.48)
	key(KEY_1,true);key(KEY_1,false)
	await frames(.65)
	print("MOTION REEL COMPLETE grounded=",w.player.is_on_floor()," resets=",w.reset_count)
	quit()
