extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")

func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	var picture := OS.get_environment("MEADOWS_MAP_STICKER_QA_PNG")
	if not picture.is_empty():
		root.content_scale_size = Vector2i(1280,720)
		root.size = Vector2i(1280,720)
	var meadow = Entry.instantiate()
	root.add_child(meadow)
	await physics_frame
	var hud: Control = meadow.hud
	assert(meadow.active_character_key() == "LUNA")
	assert(hud._map_player_icon.visible and hud._map_player_icon.texture == hud.map_player_texture("LUNA"))
	assert(hud._map_player_icon.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST)
	assert(hud._map_player_icon.texture.resource_path == "res://assets/meadows_slice/ui/minimap/heroes/luna-chibi.png")
	assert(hud.map_player_texture("LUNA_CHIBI") == hud.map_player_texture("LUNA"))
	var turtle_texture := hud.map_marker("turtle", Vector2(350,410)).texture as Texture2D
	assert(turtle_texture.resource_path.ends_with("/stickers_02/turtle-gold.png"))
	assert(turtle_texture.get_size() == Vector2(23,23))
	assert(not is_instance_valid(meadow.entities.get_entity("MEADOWS_TURTLE")))
	assert(not meadow.map_points().has("turtle"))
	var fox = meadow.entities.get_entity("MEADOWS_FOX")
	var initial_fox: Vector2 = fox.position
	var initial_fox_mark: Dictionary = hud.map_marker("MEADOWS_FOX",meadow.map_points()["MEADOWS_FOX"])
	assert(initial_fox_mark["position"] == initial_fox)
	assert(initial_fox_mark["texture"].resource_path.ends_with("/stickers_02/fox.svg"))
	for i in 114:
		await physics_frame
	var moving_fox_mark: Dictionary = hud.map_marker("MEADOWS_FOX",meadow.map_points()["MEADOWS_FOX"])
	var current_fox: Vector2 = moving_fox_mark["position"]
	assert(current_fox == fox.position and current_fox.distance_to(initial_fox) > 2.0)
	assert(hud.map_screen_point(current_fox).distance_to(hud.map_screen_point(initial_fox)) > .1)
	assert(hud.map_player_texture("UNREGISTERED") == hud.MAP_PLAYER_FALLBACK)
	for key: String in ["LUNA","LUNA_CHIBI","ONI","YUKI","TOFFI","MIA","ORI","LEIA"]:
		assert(hud.map_player_texture(key).get_size() == Vector2(36,36))
	var at: Vector2 = hud._map_player_icon.position
	var saved := Vector2(meadow.actor.position)
	meadow.actor.position = saved + Vector2(96,0)
	hud.refresh_map_player()
	assert(hud._map_player_icon.position.x > at.x)
	meadow.actor.position = saved
	hud.map_visible = false
	hud.refresh_map_player()
	assert(not hud._map_player_icon.visible)
	hud.map_visible = true
	hud.refresh_map_player()
	assert(hud._map_player_icon.visible)
	if not picture.is_empty():
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(picture) == OK)
	print("MEADOWS PLAYER MAP STICKER OK — approved Chibi map icon, live fox and Luna markers, turtle absent from game scene, reserved turtle glyph intact")
	meadow.queue_free()
	await process_frame
	quit(0)
