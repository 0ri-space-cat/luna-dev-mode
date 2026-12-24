extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
const Daylight = preload("res://scripts/meadows/meadow_daylight.gd")
var world: Node
var proof: String
func _initialize() -> void: call_deferred("_test")
func frames(n:int) -> void:
	for i in n: await physics_frame
	await process_frame
func move(body: Node, point: Vector2) -> void:
	body.position = point
	body.motion.reset_on_surface(point,0.0)
func phase(minute: float, title: String) -> void:
	assert(world.world_clock.set_time_of_day(minute))
	await frames(3)
	var shade: Color = world.daylight.ambient.color
	var sample := Daylight.at_minute(world.world_clock.precise_minute_of_day())
	assert(shade.is_equal_approx(sample.ambient))
	assert(is_equal_approx(world.daylight.paint.get_shader_parameter("night_mix"),sample.night))
	assert(is_equal_approx(world.daylight.falls.get_shader_parameter("night_mix"),sample.night))
	var palette: ShaderMaterial = world.moon._sprite.material as ShaderMaterial
	if palette != null and palette.shader in [Daylight.LUNA_PALETTE,Daylight.LUNA_FALL]:
		var applied: Vector3 = palette.get_shader_parameter("meadow_ambient")
		assert(applied.is_equal_approx(Vector3(shade.r,shade.g,shade.b)))
	if not proof.is_empty():
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(proof.path_join(title+".png"))==OK)
func _test() -> void:
	root.size=Vector2i(1024,640) if "--qa-compact" in OS.get_cmdline_user_args() else Vector2i(1280,800)
	proof=OS.get_environment("LUNA_DAYLIGHT_PROOF")
	world=Entry.instantiate()
	root.add_child(world)
	await frames(5)
	var utility=world.utility_artifacts
	var fox=world._fox
	var lamp=utility.reality_stamp.lamp
	var holder: String = world.actor.entity_id
	var token := "MEADOWS_LAMP_GLOW"
	var bank=utility.module_bank
	assert(world.daylight.ambient.color==Color.WHITE)
	assert(Daylight.at_minute(800.0).ambient==Color.WHITE)
	assert(Daylight.at_minute(0.0)==Daylight.at_minute(1440.0))
	for boundary: Array in Daylight.KEYS:
		var t: float=boundary[0]
		var before: Color=Daylight.at_minute(t-.01).ambient
		var after: Color=Daylight.at_minute(t+.01).ambient
		assert(Vector3(before.r,before.g,before.b).distance_to(Vector3(after.r,after.g,after.b)) < .004)
	move(world.actor,Vector2(610,444))
	move(fox,Vector2(686,463))
	fox.set_parameter("behavior_mode","IDLE")
	world.cam.position_smoothing_enabled=false
	await frames(5)
	# Real source from the existing lamp, not a visual-only badge.
	assert(bank.move_instance(holder,lamp.entity_id,token,true))
	assert(bank.move_instance(holder,fox.entity_id,token,false))
	await frames(5)
	assert(fox.emits_local_light() and not utility.reality_stamp._lamp_light.enabled)
	var rim: Node2D=fox.get_meta(&"meadow_ability_rim")
	assert(rim.visible and rim.material.get_shader_parameter("glow_mode"))
	var light: PointLight2D=fox.get_meta(&"meadow_world_glow")
	assert(light.enabled and light.range_item_cull_mask==utility.reality_stamp.WORLD_GLOW_MASK)
	assert(light.texture is GradientTexture2D and light.get_parent()==fox)
	var day_energy:=light.energy
	assert(day_energy<.08)
	var original_color: Color=fox.get_parameter("color")
	await phase(800.0,"01-Day")
	await phase(360.0,"02-Sunrise")
	await phase(1140.0,"03-Sunset")
	await phase(1200.0,"04-Twilight")
	await phase(30.0,"05-Night")
	assert(world.daylight.night_mix>.8 and rim.visible and fox.get_parameter("color")==original_color)
	assert(fox._ability_glow.range_item_cull_mask==utility.reality_stamp.NIGHT_BEARER_MASK)
	assert(fox._ability_glow.energy > 0.0 and fox._ability_glow.energy < .5)
	assert(light.energy>day_energy*8.0 and light.energy<1.2)
	assert(light.enabled and light.range_item_cull_mask==utility.reality_stamp.WORLD_GLOW_MASK)
	var foxart: Sprite2D=world._visual_for_target(fox.entity_id)
	assert((foxart.light_mask & utility.reality_stamp.WORLD_GLOW_MASK)==0)
	assert((world._daylight_backgrounds[0].light_mask & light.range_item_cull_mask)!=0)
	assert(foxart.get_rect().has_point(foxart.to_local(light.global_position)))
	# Lamp can still be lit at night when its real module is returned.
	assert(bank.move_instance(holder,fox.entity_id,token,true))
	assert(bank.move_instance(holder,lamp.entity_id,token,false))
	await frames(5)
	assert(not rim.visible and not light.enabled and utility.reality_stamp._lamp_light.enabled)
	await phase(30.0,"06-Night-Lamp")
	# Test actual passage of time without changing the prior clock rules.
	assert(world.world_clock.set_time_of_day(1439.8))
	await frames(30)
	assert(world.world_clock.precise_minute_of_day()<2.0)
	assert(world.daylight.night_mix>.8)
	assert(world.world_clock.set_time_of_day(539.5))
	await frames(60)
	assert(world.daylight.warmth<.001 and world.daylight.ambient.color.is_equal_approx(Color.WHITE))
	world.queue_free()
	await process_frame
	print("MEADOWS DAYLIGHT OK: day, sunrise, sunset, twilight, night, rollover, real GLOW transfer, lamp, HUD-independent world")
	quit(0)
