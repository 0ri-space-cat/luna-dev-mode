extends SceneTree
# Test the real module and exact artwork registration independently of the
# catalog animation, including turtle, scale, mirror and hiding.
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
const Distance = preload("res://scripts/meadows/meadow_glow_distance.gd")
const Baked = preload("res://scripts/meadows/meadow_glow_baked.gd")
var world: Node
func _initialize() -> void: call_deferred("_test")
func frames(n:int) -> void:
	for i in n: await physics_frame
	await process_frame
func capture(label: String) -> void:
	var path := OS.get_environment("GLOW_CONTOUR_PROOF")
	if path.is_empty(): return
	await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(path.path_join(label+".png"))==OK)
func check(body: Node) -> Node2D:
	var art: Sprite2D=world._visual_for_target(body.entity_id)
	var rim: Node2D=body.get_meta(&"meadow_ability_rim")
	assert(is_instance_valid(rim) and rim.visible and rim.get_parent()==art)
	assert(body._ability_glow.range_item_cull_mask==(world.utility_artifacts.reality_stamp.NIGHT_BEARER_MASK if world.daylight.night_mix>.03 else 0))
	assert(rim.material.get_shader_parameter("pose")==art.texture)
	var rect: Rect2=art.get_rect()
	var actual:Vector4=rim.material.get_shader_parameter("local_rect")
	assert(actual.is_equal_approx(Vector4(rect.position.x,rect.position.y,rect.size.x,rect.size.y)))
	assert(rim.material.get_shader_parameter("mirror_axes")==Vector2(float(art.flip_h),float(art.flip_v)))
	var bloom: Node2D=body.get_meta(&"meadow_ability_bloom")
	assert(is_instance_valid(bloom) and bloom.visible and bloom.get_parent()==art)
	assert(bloom.material.get_shader_parameter("pose")==art.texture)
	var field:Texture2D=bloom.material.get_shader_parameter("distance_field")
	assert(is_instance_valid(field))
	if Baked.MAPS.has(art.texture.resource_path):
		assert(field==Baked.MAPS[art.texture.resource_path])
	assert(bloom.material.get_shader_parameter("local_rect").is_equal_approx(actual))
	assert(bloom.material.get_shader_parameter("mirror_axes")==Vector2(float(art.flip_h),float(art.flip_v)))
	assert(bloom.material.get_shader_parameter("stroke_width_px")>rim.material.get_shader_parameter("stroke_width_px"))
	return rim
func _test() -> void:
	root.size=Vector2i(1280,800)
	var sample:=PackedFloat32Array([Distance.INF_DISTANCE,Distance.INF_DISTANCE,0.0,Distance.INF_DISTANCE,Distance.INF_DISTANCE])
	assert(Distance._edt(sample)==PackedFloat32Array([4.0,1.0,0.0,1.0,4.0]))
	world=Entry.instantiate()
	world.qa_turtle_enabled=true # authored turtle fixture; normal Meadows roster unchanged
	root.add_child(world)
	await frames(5)
	var utility=world.utility_artifacts
	var bank=utility.module_bank
	var holder: String=world.actor.entity_id
	var lamp=utility.reality_stamp.lamp
	var fox=world._fox
	var turtle=world._turtle
	assert(is_instance_valid(turtle))
	var token: String="MEADOWS_LAMP_GLOW"
	assert(bank.move_instance(holder,lamp.entity_id,token,true))
	await frames(3)
	var foxart: Sprite2D=world._visual_for_target(fox.entity_id)
	var before_material: Material=foxart.material
	var before_color: Color=foxart.modulate
	assert(bank.move_instance(holder,fox.entity_id,token,false))
	await frames(3)
	var rim:=check(fox)
	assert(foxart.material==before_material and foxart.modulate==before_color)
	var regular:float=rim.material.get_shader_parameter("stroke_width_px")
	fox.set_parameter("size",3.0)
	await frames(20)
	assert(check(fox).material.get_shader_parameter("stroke_width_px")>regular)
	foxart.flip_h=not foxart.flip_h
	utility.reality_stamp.present_glow()
	check(fox)
	assert(world.world_clock.set_time_of_day(30.0))
	await frames(3)
	check(fox)
	await capture("03-large-fox-night")
	fox.set_stowed(true)
	utility.reality_stamp.present_glow()
	assert(not rim.visible and not fox.get_meta(&"meadow_ability_bloom").visible)
	fox.set_stowed(false)
	await frames(3)
	check(fox)
	assert(bank.move_instance(holder,fox.entity_id,token,true))
	await frames(3)
	assert(not rim.visible and not fox.get_meta(&"meadow_ability_bloom").visible and not fox.emits_local_light())
	# Bring the already authored, QA-only turtle into the test camera.
	turtle.position = world.actor.position+Vector2(100,30)
	turtle.motion.reset_on_surface(turtle.position,0.0)
	turtle.set_parameter("behavior_mode","IDLE")
	assert(bank.move_instance(holder,turtle.entity_id,token,false))
	await frames(3)
	var turtle_rim:=check(turtle)
	turtle.set_parameter("asleep",true)
	await frames(20)
	check(turtle)
	await capture("04-turtle-night")
	assert(turtle_rim!=rim and not rim.visible)
	assert(bank.move_instance(holder,turtle.entity_id,token,true))
	await frames(3)
	assert(not turtle_rim.visible and not turtle.get_meta(&"meadow_ability_bloom").visible and bank.amount(holder,"GLOW")==1)
	world.queue_free()
	await process_frame
	print("GLOW CONTOUR OK: alpha bloom and core, day/night, pose/flip/scale, unchanged source material and tint, stow/remove, fox and turtle")
	quit(0)
