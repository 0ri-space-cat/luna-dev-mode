extends SceneTree
const Fauna = preload("res://scripts/meadows/meadow_fox_visual.gd")
const Rain = preload("res://scripts/meadows/pink_rain.gd")
const Session = preload("res://scenes/meadows/meadow_session.tscn")
const Profile = preload("res://scripts/meadows/meadow_profile.gd")
const Entry = preload("res://scenes/meadows/interface_demo.tscn")

func _initialize() -> void:
	call_deferred("_test")

func _enter(world: Node) -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ENTER
	event.pressed = true
	world._input(event)

func _check_fox_dye(layer: ShaderMaterial, swatches: Array) -> void:
	assert(layer.get_shader_parameter("coat_enabled"))
	assert(layer.get_shader_parameter("fox_continuous_dye"),str(layer.shader.resource_path))
	assert(not layer.get_shader_parameter("coat_mask_has_trim"))
	assert(layer.get_shader_parameter("cream_cooling")==1.0)
	for i in swatches.size():
		assert(layer.get_shader_parameter(Fauna.COAT_SLOTS[i])==Color(swatches[i]))


func _test() -> void:
	var hosted := OS.get_environment("LUNA_CATALOG_HOST")=="1"
	var compact := "--qa-compact" in OS.get_cmdline_user_args()
	var small := compact or OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024"
	root.size = Vector2i(1024,640) if small else Vector2i(1280,800)
	var world
	if hosted:
		Engine.physics_ticks_per_second = 30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
		var host = Session.instantiate()
		host.profile_path="user://catalog_%d.json"%OS.get_process_id()
		host.display_path="user://catalog_%d.cfg"%OS.get_process_id()
		root.add_child(host)
		current_scene=host
		for i in 12:await physics_frame
		world=host.world
	else:
		world = Entry.instantiate()
		root.add_child(world)
	await physics_frame
	var tools = world.utility_artifacts
	var catalog = tools.catalog_panel
	var no_tokens: Array[String] = []
	var fake_tokens: Array[String] = ["unapproved"]
	tools._encountered.clear()
	world._fox.hide()
	assert(world.hud.activate_tool("catalog"))
	_enter(world)
	assert(catalog.visible and not world.hud.visible and catalog._summon.disabled and catalog._forms.is_empty())
	assert(not world._fx.visible and world._wand_glitch.art==null)
	tools._summon_from_catalog("fox","glacier",no_tokens)
	assert(not is_instance_valid(tools.summons.pending))
	_enter(world)
	assert(world.hud.visible and not catalog.visible)
	world._fox.show()
	world.actor.position = world._fox.position+Vector2(-105,10)
	for i: int in 18: await physics_frame
	_enter(world)
	assert(catalog.visible and not catalog._summon.disabled and catalog._selected.id == "fox")
	assert(catalog._forms.all(func(form): return form.get("studied",false) and not form.get("boss",false)))
	for i in 3: await process_frame
	var cover_rect: Rect2 = catalog._cover.get_global_rect()
	assert(catalog.get_global_rect().encloses(cover_rect))
	assert(cover_rect.encloses(catalog._search.get_global_rect()))
	assert(cover_rect.encloses(catalog._summon.get_global_rect()))
	catalog._search.text = "несуществующая форма"
	catalog._search.text_changed.emit(catalog._search.text)
	assert(catalog._selected.is_empty() and catalog._summon.disabled)
	catalog._search.text = ""
	catalog._search.text_changed.emit(catalog._search.text)
	assert(not catalog._summon.disabled and catalog._selected.id == "fox")
	assert(catalog._deck.visible and not catalog._settings.visible and not catalog._summon.is_visible_in_tree())
	catalog._open_card.pressed.emit()
	assert(catalog._settings.visible and not catalog._deck.visible and catalog._summon.is_visible_in_tree())
	assert(catalog.return_to_deck() and catalog._selected.id == "fox")
	catalog._open_card.pressed.emit()
	tools._summon_from_catalog("fox","glacier",fake_tokens)
	assert(not is_instance_valid(tools.summons.pending) and catalog.visible)
	tools._summon_from_catalog("fox","unknown-color",no_tokens)
	assert(not is_instance_valid(tools.summons.pending) and catalog.visible)
	var colors: Array = catalog._selected.colors
	var glacier := colors.find_custom(func(c: Dictionary): return c.id == "glacier")
	assert(glacier > 0)
	for index in range(1,colors.size()):
		catalog._palette.value = index
		_check_fox_dye(catalog._portrait.material,colors[index].swatches)
	catalog._palette.value = glacier
	assert(catalog._color == "glacier" and catalog._portrait.material != null)
	catalog._color_reset.pressed.emit()
	assert(catalog._color == "original" and not catalog._portrait.material.get_shader_parameter("coat_enabled") and catalog._palette.value == 0)
	catalog._palette.value = glacier
	assert(is_equal_approx(catalog._size_slider.value,1.0) and is_equal_approx(catalog._speed_slider.value,.9))
	var stage: Control = catalog._stage
	var fox: TextureRect = catalog._portrait
	var crop: Rect2 = catalog._portrait_crop(fox.texture).region
	var foot_uv := (crop.position + crop.size * Vector2(.51,.97)) / fox.texture.get_size()
	var contact := fox.position + fox.size * foot_uv
	assert(stage.size == Vector2(362,232) and catalog._title.text == "Лисичка")
	var nominal_width := fox.size.x
	catalog._size_slider.value = .5
	assert(fox.size.x < nominal_width and (fox.position + fox.size * foot_uv).is_equal_approx(contact))
	catalog._size_slider.value = 2.0
	assert(fox.size.x > nominal_width and (fox.position + fox.size * foot_uv).is_equal_approx(contact))
	var medium_width := fox.size.x
	assert(catalog._size_slider.max_value == 3.0)
	catalog._size_slider.value = 3.0
	assert(fox.size.x > medium_width and (fox.position + fox.size * foot_uv).is_equal_approx(contact))
	catalog._size_slider.value = 1.3
	catalog._speed_slider.value = 2.4
	var proof := OS.get_environment("LUNA_TOOL_PROOF")
	if not proof.is_empty():
		for sample in [1,4,8,glacier]:
			catalog._palette.value=sample
			for i: int in 16: await process_frame
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_png(proof.path_join("palette-%d.png"%sample))==OK)
		assert(root.get_texture().get_image().save_png(proof.path_join("01-catalog.png")) == OK)
	if compact:
		_enter(world)
		assert(not catalog.visible and world.hud.visible and world.pause_world.mode.is_empty())
		print("MEADOWS CATALOG COMPACT OK: search, options, window bounds, close")
		quit(0)
		return
	catalog.summon_requested.connect(func(_id: String,_color: String,_tokens: Array[String],settings: Dictionary):
		assert(settings.keys() == ["size","speed"]),CONNECT_ONE_SHOT)
	catalog._summon.pressed.emit()
	assert(not catalog.visible and world.hud.visible and world.pause_world.mode.is_empty())
	assert(is_instance_valid(tools.summons.pending) and tools.summons.live_id == "")
	_check_fox_dye(tools.summons.pending.material,colors[glacier].swatches)
	if OS.has_environment("CATALOG_MOTION_PROOF") and not proof.is_empty():
		for i: int in 94:
			await process_frame
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_jpg(proof.path_join("motion-%03d.jpg" % i),.95) == OK)
	else:
		# Drive the exact transition times without frame-rate dependent screenshots.
		var printing: Sprite2D = tools.summons.pending
		var rain: Rain = printing.get_child(0)
		rain.set_process(false)
		var now := 0.0
		for point: Array in [[.78,"02-print"],[Rain.PAINT_AT,"03-inked"],
				[Rain.REVEAL_AT+.09,"04-reveal"],[Rain.LENGTH+.001,"05-born"]]:
			rain.advance(float(point[0])-now)
			now = float(point[0])
			if now < Rain.LENGTH:
				assert(tools.summons.live_id == "" and not rain._stencil.visible)
				assert(printing.visible and printing.material == rain.catalog_print)
			if not proof.is_empty():
				await RenderingServer.frame_post_draw
				assert(root.get_texture().get_image().save_png(proof.path_join(str(point[1])+".png")) == OK)
		for i: int in 2: await physics_frame
	var born = world.entities.get_entity(tools.summons.live_id)
	assert(is_instance_valid(born) and born != world._fox and born.record.category == "fox")
	assert(born.record.get_component("ABILITY_SET").is_empty(), "A printed form has no inherited modules.")
	assert(not born.get_parameter("asleep") and born.get_parameter("ai_enabled"))
	assert(born.get_parameter("luna_relation") == "NEUTRAL")
	assert(world.FIELD.has_point(born.position) and born._is_dry(born.position,0.0) and not born.stowed and born.get_parameter("alive"))
	var live: Fauna = world._visual_for_target(born.entity_id)
	assert(live.coat_palette == &"glacier")
	_check_fox_dye(live.material,colors[glacier].swatches)
	_check_fox_dye(live._rider_material,colors[glacier].swatches)
	assert(is_equal_approx(float(born.get_parameter("size")),1.3) and is_equal_approx(float(born.get_parameter("speed")),2.4))
	assert(world._fox_cel.coat_palette == &"original")
	assert(not is_instance_valid(tools.summons.pending))
	if hosted:
		assert(world.remote.apply_color(born,.315))
		var id:String=born.entity_id
		var color: Color=live.material.get_shader_parameter("fur_mid")
		var data=Profile.make(world)
		assert(world.remote.apply_color(born,-1.))
		assert(not live.material.get_shader_parameter("coat_enabled"))
		assert(world.restore_meadow_profile(data))
		for i in 4:await physics_frame
		var restored=world._visual_for_target(id)
		assert(restored.material.get_shader_parameter("fox_continuous_dye"))
		assert(restored.material.get_shader_parameter("coat_enabled"))
		assert(restored.material.get_shader_parameter("fur_mid").is_equal_approx(color))
		assert(world.remote.apply_color(world.entities.get_entity(id),-1.))
		assert(not restored.material.get_shader_parameter("coat_enabled"))
		# Use the full-size slider in the actual catalog, not an oversized QA entity.
		world.actor.position = Vector2(525,470)
		world.actor.motion.reset_on_surface(world.actor.position,0.0)
		assert(world.hud.activate_tool("catalog"))
		_enter(world)
		assert(catalog.visible and catalog._selected.id == "fox")
		catalog._open_card.pressed.emit()
		var form: Dictionary = catalog._selected
		assert(form.max_size == 3.0)
		var point: Vector2 = tools.summons.find_support(3.0)
		assert(point.is_finite(), "Full-sized fox has a real legal support.")
		assert(not tools.summons.begin(form,"glacier",point,{"size":3.1},no_tokens))
		assert(not tools.summons.begin(form,"glacier",world.actor.position,{"size":3.0},no_tokens))
		catalog._size_slider.value = 3.0
		catalog._palette.value = glacier
		if not proof.is_empty():
			for i in 20:await process_frame
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_png(proof.path_join("06-max-preview.png"))==OK)
		catalog._summon.pressed.emit()
		assert(is_instance_valid(tools.summons.pending))
		var large_rain: Rain = tools.summons.pending.get_child(0)
		large_rain.set_process(false)
		large_rain.advance(Rain.LENGTH+.01)
		for i in 3:await physics_frame
		var large = world.entities.get_entity(tools.summons.live_id)
		assert(is_instance_valid(large) and is_equal_approx(large.get_parameter("size"),3.0))
		if not proof.is_empty():
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_png(proof.path_join("07-max-born.png"))==OK)
		print("PASS F6 catalog/remote profile and 3x size ",root.size," @",Engine.physics_ticks_per_second)
		quit()
		return
	# Read the selected speed through real movement, not only the registry.
	var run_start := Vector2(525,470)
	world.actor.position = run_start + Vector2(150,0)
	world.actor.motion.reset_on_surface(world.actor.position,0.0)
	born.position = run_start
	born.motion.reset_on_surface(run_start,0.0)
	assert(born.set_parameter("behavior_mode","CHASE") and born.set_parameter("target_group","LUNA"))
	for i: int in 18:
		await physics_frame
	var fast_distance: float = born.position.distance_to(run_start)
	assert(fast_distance > 20.0)
	assert(born.set_parameter("speed",.6))
	born.position = run_start
	born.motion.reset_on_surface(run_start,0.0)
	born.velocity = Vector2.ZERO
	for i: int in 18:
		await physics_frame
	var slow_distance: float = born.position.distance_to(run_start)
	assert(slow_distance > 2.0 and fast_distance > slow_distance * 2.7)
	print("CATALOG FOX TRAVEL: selected speed %.1f px, lowered speed %.1f px" % [fast_distance,slow_distance])
	assert(born.set_parameter("behavior_mode","IDLE"))
	# A catalog creature is also a real wand target, not preview-only data.
	assert(world.hud.activate_tool("wand"))
	born.position = Vector2(525,470)
	born.motion.reset_on_surface(born.position,0.0)
	world.actor.position = born.position + Vector2(125,0)
	world.actor.motion.reset_on_surface(world.actor.position,0.0)
	var printed_radius: float = born.foot_radius()
	assert(world._open_ordinary_item(world._hack_pick_rect(born).get_center()) and world._target == born.entity_id)
	assert(world.commit_target(born.entity_id,{"size":2.0,"mass":1000.0,"gravity_scale":0.0}))
	assert(is_equal_approx(born.foot_radius()/printed_radius,2.0/1.3))
	assert(born.apply_impulse(Vector2(50,0)) and is_equal_approx(born._impulse_velocity.x,.05))
	born._impulse_velocity = Vector2.ZERO
	born.jump()
	var start_height: float = born.motion.elevation
	var start_vertical: float = born.motion.vertical_speed
	for i: int in 4: await physics_frame
	assert(born.motion.elevation > start_height and is_equal_approx(born.motion.vertical_speed,start_vertical))
	assert(is_equal_approx(float(world._fox.get_parameter("size")),1.0))
	print("MEADOWS CATALOG OK: gated discovery, exact palette, safe live summon, extreme wand physics, original unchanged")
	world.queue_free()
	await process_frame
	quit(0)
