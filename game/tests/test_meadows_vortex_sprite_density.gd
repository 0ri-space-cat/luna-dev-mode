extends SceneTree
# Current Meadows scene, actual Tab -> capacity -> bag vortex and real GL
# optional captures. The 2x source changes resolution, never geometry.
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
var out := OS.get_environment("LUNA_VORTEX_PROOF")

func _initialize() -> void:
	call_deferred("_test")

func _test() -> void:
	var meadow = Entry.instantiate()
	root.add_child(meadow)
	await physics_frame
	var previous_position: Vector2 = meadow.actor.position
	# The projected weightless pose is also used by a notebook script.
	meadow.moon.show_weightless(.5,0.)
	var hover: Sprite2D = meadow.moon._sprite
	var hover_slice: AtlasTexture = hover.texture
	assert(hover_slice.region.size == Vector2(418,628))
	assert(is_equal_approx(hover.scale.x * 2.0,228.0/288.0))
	assert(hover.position.is_equal_approx(-Vector2(186,580)*hover.scale-Vector2(0,sin(.5*3.0)*2.5)))
	meadow.moon.show_pose(Vector2.ZERO,0.,false,0.)
	# Open and apply the actual inventory-capacity editor.
	var mouse := root.get_visible_rect().size * Vector2(.61,.72)
	assert(meadow.press_tab(mouse))
	meadow.hold_step(3.1)
	assert(meadow.open_target("BACKPACK"))
	assert(meadow.commit_target("BACKPACK",{"SLOT_CAPACITY":"-1"}))
	var visit = meadow.vortex
	assert(visit != null and not meadow.moon.visible)
	var cutout: Sprite2D = visit.cutout
	assert(cutout.texture.get_size() == Vector2(1254,1256))
	assert(cutout.hframes == 3 and cutout.vframes == 2)
	# Exercise the exact animation phases deterministically. Each doubled pivot
	# is paired with half the old draw scale, in both hovering and landing.
	visit.set_process(false)
	var viewport := root.get_visible_rect().size
	var age: Array[float] = [2.6,11.15+1.97]
	var frame: Array[int] = [2,3]
	var anchors: Array[Vector2] = [Vector2(93,143),Vector2(98,290)]
	for i in 2:
		visit.elapsed = age[i]
		visit._render(viewport)
		assert(cutout.frame == frame[i])
		assert(cutout.offset == -anchors[i] * 2.0)
		var h: float = viewport.y * visit.start_size.y
		var display_height := h if i == 1 else h * .57
		assert(is_equal_approx(cutout.scale.x * 564.0,display_height))
		if not out.is_empty() and DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_png(out.path_join("vortex-live-%d.png" % i)) == OK)
	visit.elapsed = visit.ENTRY + visit.duration + visit.RETURN
	visit._process(0.)
	assert(meadow.vortex == null and meadow.moon.visible)
	assert(meadow.actor.position == previous_position)
	print("MEADOWS VORTEX SPRITES OK — original frames, size, pivots, hover and live cycle")
	quit()
