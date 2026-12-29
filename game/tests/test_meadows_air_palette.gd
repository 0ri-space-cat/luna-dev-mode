extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
var w:Node
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func key(code:Key,down:bool):
	var e:=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=down
	w.get_viewport().push_input(e,true)
func _test():
	var h=Session.instantiate()
	h.profile_path="user://air_palette_%d.json"%OS.get_process_id()
	h.display_path=h.profile_path+".cfg"
	root.add_child(h)
	current_scene=h
	await frames(9)
	w=h.world
	var luna:Node=w.moon
	w.world_clock.set_time_of_day(70.)
	await frames(10)
	var canonical:ShaderMaterial=luna._sprite.material
	assert(canonical==luna.palette.pose_material)
	var previous:Vector3=canonical.get_shader_parameter("meadow_ambient")
	# Both Remote and temporary color use the same material uniforms and
	# survive pose changes; never overwrite source art with a baked tint.
	luna.set_remote_pigment(true,.37)
	luna.set_temporary_pigment(true,.62,true)
	key(KEY_SPACE,true)
	key(KEY_SPACE,false)
	await frames(7)
	assert(luna.visual_state=="jump" and luna._sprite.material==canonical)
	assert(canonical.get_shader_parameter("meadow_ambient").distance_to(previous)<.1)
	assert(canonical.get_shader_parameter("remote_pigment_enabled") and canonical.get_shader_parameter("temporary_pigment_enabled"))
	assert(is_equal_approx(canonical.get_shader_parameter("remote_pigment_hue"),.37) and is_equal_approx(canonical.get_shader_parameter("temporary_pigment_hue"),.62))
	var tip:Vector2=luna.show_cast(&"south",luna.CAST_LEVEL,w.actor.motion.elevation,true)
	assert(tip.is_finite() and luna._sprite.material==canonical and luna.source_key=="interactions/air_cast/south")
	assert(canonical.get_shader_parameter("remote_pigment_enabled") and canonical.get_shader_parameter("temporary_pigment_enabled"))
	await frames(55)
	assert(w.actor.motion.grounded and luna._sprite.material==canonical)
	print("PASS same approved palette shader, night ambient and pigments through jump, air cast and landing")
	quit()
