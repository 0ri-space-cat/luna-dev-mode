extends SceneTree
# Test the real module and exact artwork registration independently of the
# catalog animation, including turtle, scale, mirror and hiding.
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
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
	world.utility_artifacts.reality_stamp.present_glow()
	var art: Sprite2D=world._visual_for_target(body.entity_id)
	var rim: Node2D=body.get_meta(&"meadow_ability_rim")
	assert(is_instance_valid(rim) and rim.visible and rim.get_parent()==art)
	assert(body._ability_glow.range_item_cull_mask==(world.utility_artifacts.reality_stamp.NIGHT_BEARER_MASK if world.daylight.night_mix>.03 else 0))
	assert(rim.material.get_shader_parameter("pose")==art.texture)
	var rect: Rect2=art.get_rect()
	var actual:Vector4=rim.material.get_shader_parameter("local_rect")
	assert(actual.is_equal_approx(Vector4(rect.position.x,rect.position.y,rect.size.x,rect.size.y)))
	assert(rim.material.get_shader_parameter("mirror_axes")==Vector2(float(art.flip_h),float(art.flip_v)))
	var world_light: PointLight2D=body.get_meta(&"meadow_world_glow")
	assert(is_instance_valid(world_light) and world_light.enabled and world_light.get_parent()==body)
	assert(world_light.range_item_cull_mask==world.utility_artifacts.reality_stamp.WORLD_GLOW_MASK)
	assert((art.light_mask & world_light.range_item_cull_mask)==0)
	if world.daylight.night_mix>.8:
		var self_light: PointLight2D=body._ability_glow
		var bounds: Rect2=world.utility_artifacts.reality_stamp._visible_light_bounds(art)
		var extent:Vector2=bounds.size*art.scale.abs()
		var diameter:float=maxf(extent.x,extent.y)
		assert(self_light.texture_scale*self_light.texture.get_width()>=diameter*2.75)
		assert(self_light.energy>.43 and self_light.energy<.5)
		assert(self_light.color.b<self_light.color.r)
		assert(is_equal_approx(world_light.energy,1.05))
	assert(art.get_rect().has_point(art.to_local(world_light.global_position)))
	var visible_bounds: Rect2=world.utility_artifacts.reality_stamp._visible_light_bounds(art)
	var center: Vector2=art.to_local(world_light.global_position)
	assert(((center-visible_bounds.position)/visible_bounds.size).distance_to(Vector2(.5,.58))<.001)
	if world.daylight.night_mix>.8:
		assert(body._ability_glow.global_position.is_equal_approx(world_light.global_position))
	assert(not body.has_meta(&"meadow_ability_bloom"))
	return rim
func _test() -> void:
	root.size=Vector2i(1024,640) if "--qa-compact" in OS.get_cmdline_user_args() else Vector2i(1280,800)
	world=Entry.instantiate()
	world.qa_turtle_enabled=true # authored turtle fixture; normal Meadows roster unchanged
	world.developer_demo=false # ordinary gameplay visuals; only the test turtle is added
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
	var base_light: float=fox.get_meta(&"meadow_world_glow").texture_scale
	assert(world.world_clock.set_time_of_day(30.0))
	await frames(3)
	fox.position=Vector2(550,390)
	fox.motion.reset_on_surface(fox.position,0.0)
	fox.set_parameter("behavior_mode","IDLE")
	await frames(3)
	await capture("01-regular-fox-night")
	fox.set_parameter("size",3.0)
	await frames(20)
	assert(check(fox).material.get_shader_parameter("stroke_width_px")>regular)
	assert(fox.get_meta(&"meadow_world_glow").texture_scale>base_light*1.5)
	foxart.flip_h=not foxart.flip_h
	utility.reality_stamp.present_glow()
	check(fox)
	assert(world.world_clock.set_time_of_day(30.0))
	await frames(3)
	check(fox)
	await capture("03-large-fox-night")
	var medium_light: float=fox.get_meta(&"meadow_world_glow").texture_scale
	assert(fox.set_parameter("size",4.5))
	await frames(20)
	check(fox)
	await capture("03b-extra-large-fox-night")
	var giant:float=preload("res://scripts/meadows/meadow_parameters.gd").GIANT_SIZE
	assert(fox.can_set_size(giant))
	assert(fox.set_parameter("size",giant))
	await frames(20)
	check(fox)
	var light: PointLight2D=fox.get_meta(&"meadow_world_glow")
	var bounds: Rect2=utility.reality_stamp._visible_light_bounds(foxart)
	var extent: Vector2=bounds.size*foxart.scale.abs()
	var diameter:float=maxf(extent.x,extent.y)
	assert(light.texture_scale>medium_light*1.7,"Giant lights must not plateau at the old cap")
	assert(light.texture_scale*light.texture.get_width()>=diameter*2.55)
	assert(light.energy<1.2)
	print("GLOW RANGE: regular=",base_light," medium=",medium_light," giant=",light.texture_scale," art diameter=",diameter)
	await capture("04-giant-fox-night")
	assert(fox.set_parameter("size",1.0))
	await frames(20)
	check(fox)
	assert(fox.get_meta(&"meadow_world_glow").texture_scale<medium_light)
	fox.set_stowed(true)
	utility.reality_stamp.present_glow()
	assert(not rim.visible and not fox.get_meta(&"meadow_world_glow").enabled)
	fox.set_stowed(false)
	await frames(3)
	check(fox)
	assert(bank.move_instance(holder,fox.entity_id,token,true))
	await frames(3)
	assert(not rim.visible and not fox.get_meta(&"meadow_world_glow").enabled and not fox.emits_local_light())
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
	await capture("05-turtle-night")
	assert(turtle_rim!=rim and not rim.visible)
	assert(bank.move_instance(holder,turtle.entity_id,token,true))
	await frames(3)
	assert(not turtle_rim.visible and not turtle.get_meta(&"meadow_world_glow").enabled and bank.amount(holder,"GLOW")==1)
	world.queue_free()
	await process_frame
	print("GLOW LIGHT OK: real scene source, separate bearer mask, day/night, pose/flip/scale, unchanged pigments, stow/remove, fox and turtle")
	quit(0)
