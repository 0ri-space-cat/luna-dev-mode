extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
var w:Node
func _initialize()->void:call_deferred("_test")
func frames(n:int)->void:
	for i in n:await physics_frame
	await process_frame
func key(code:Key)->void:
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.physical_keycode=code
		e.keycode=code
		e.pressed=down
		w._input(e)
func aim(p:Vector2)->void:
	var e:=InputEventMouseMotion.new()
	e.position=p
	w._input(e)
func _test()->void:
	var host:=Session.instantiate()
	root.add_child(host)
	current_scene=host
	await frames(8)
	w=host.world
	var remote:Node=w.remote
	assert(w.hud.activate_tool("remote"))
	var empty:=Vector2.INF
	for distance in [55.0,75.0,95.0,110.0]:
		for i in 32:
			var p:Vector2=w.actor.position+Vector2.from_angle(i*TAU/32)*distance
			var screen:Vector2=w.get_viewport().get_canvas_transform()*p
			if remote._free_aim(screen):
				empty=screen
				break
		if empty.is_finite():break
	assert(empty.is_finite())
	var before:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w)))
	aim(empty)
	key(KEY_Q)
	assert(remote.mode.is_empty() and is_instance_valid(remote.fx))
	remote.fx.advance(remote.fx.paint_time()+.01)
	assert(remote.painted_hues.has(w.actor.entity_id))
	remote.fx.advance(2.0)
	await frames(3)
	assert(w.moon._sprite.material.get_shader_parameter("remote_pigment_enabled"))
	var after:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w)))
	assert(w.restore_meadow_profile(before))
	assert(not w.moon._sprite.material.get_shader_parameter("remote_pigment_enabled"))
	assert(w.restore_meadow_profile(after))
	assert(w.moon._sprite.material.get_shader_parameter("remote_pigment_enabled"))
	aim(empty)
	key(KEY_ENTER)
	assert(remote.mode=="spawner")
	key(KEY_ESCAPE)
	assert(remote.mode.is_empty())
	print("MEADOWS REMOTE SELF HOST OK: real F6 Q dye, older/newer snapshot, Enter printer")
	quit()
