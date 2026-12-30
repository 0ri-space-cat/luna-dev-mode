extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
const Music = preload("res://scripts/runtime2d/flute_2d.gd")
const KEYS := {"U":KEY_UP,"D":KEY_DOWN,"L":KEY_LEFT,"R":KEY_RIGHT}
var world
var f
func _initialize(): call_deferred("_test")
func _frames(n: int):
	for i in n: await physics_frame
	await process_frame
func _key(k: Key, press: bool, repeat := false):
	var e := InputEventKey.new()
	e.physical_keycode=k
	e.keycode=k
	e.pressed=press
	e.echo=repeat
	root.push_input(e,true)
func _phrase(id: String):
	for letter in Music.PHRASES[id]:
		_key(KEYS[letter],true)
		_key(KEYS[letter],false)
func _test():
	world=Entry.instantiate()
	root.add_child(world)
	await _frames(8)
	f=world.flute
	assert(world.hud.activate_tool("flute"))
	var fox=world._fox
	world.actor.position=Vector2(590,444)
	world.actor.motion.reset_on_surface(world.actor.position,0.0)
	fox.position=Vector2(705,444)
	fox.motion.reset_on_surface(fox.position,0.0)
	assert(fox.set_parameter("behavior_mode","WANDER"))
	assert(fox.set_parameter("luna_relation","NEUTRAL"))
	await _frames(2)
	# The visible input hint must agree with the actual contextual key.
	assert(f._hint.text=="Удерживай E   •   ↑ ↓ ← →")
	_key(KEY_Q,true)
	_key(KEY_Q,false)
	assert(not f.playing)
	# Outside E, arrows do not enter a flute phrase.
	_key(KEY_UP,true)
	_key(KEY_UP,false)
	assert(f.music.phrase.is_empty() and not f.playing)
	var origin: Vector2=world.actor.position
	_key(KEY_E,true)
	assert(f.playing and f.music.phrase.is_empty())
	_key(KEY_UP,true)
	_key(KEY_UP,true,true)
	_key(KEY_UP,false)
	assert(f.music.phrase=="U")
	await _frames(6)
	assert(world.moon.visual_state=="flute")
	assert(world.actor.position.distance_to(origin)<2.0)
	_key(KEY_E,false)
	assert(not f.playing and f.attraction.remaining==0.0 and f.last_melody=="")
	# M02 resolves immediately, while E is still held; release cannot repeat it.
	_key(KEY_E,true)
	_phrase("M02")
	assert(f.playing and f.music.phrase.is_empty() and f.last_melody=="M02" and f.attraction.remaining>0.0)
	var remaining:float=f.attraction.remaining
	_key(KEY_E,false)
	assert(f.last_melody=="M02" and f.attraction.remaining==remaining)
	var initial: float=fox.position.distance_to(world.actor.position)
	await _frames(40)
	assert(fox.music_interest.is_finite() and fox.position.distance_to(world.actor.position)<initial)
	assert(world.moon.visual_state!="flute")
	# Sleep melody works on a real creature, without inventing a new effect.
	_key(KEY_E,true)
	_phrase("M11")
	_key(KEY_E,false)
	await _frames(3)
	assert(fox.get_parameter("asleep"))
	# Map/escape cancel an incomplete phrase without firing it.
	_key(KEY_E,true)
	_key(KEY_UP,true)
	_key(KEY_UP,false)
	_key(KEY_M,true)
	_key(KEY_M,false)
	assert(not f.playing and world.hud.map_large)
	_key(KEY_E,false)
	assert(f.last_melody=="")
	_key(KEY_M,true)
	_key(KEY_M,false)
	assert(not world.hud.map_large)
	_key(KEY_E,true)
	_key(KEY_UP,true)
	_key(KEY_UP,false)
	assert(world.hud.activate_tool("wand"))
	await _frames(3)
	assert(not f.playing)
	_key(KEY_E,false)
	assert(f.last_melody=="")
	print("MEADOWS FLUTE OK: real E hold, 4 arrows, repeat suppression, no movement, M02 approach, M11 sleep, map/tool cancellation")
	world.queue_free()
	await process_frame
	quit()
