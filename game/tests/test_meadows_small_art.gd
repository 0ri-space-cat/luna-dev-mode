extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
const Sampling = preload("res://scripts/meadows/meadow_small_art.gd")
const PATH := "res://assets/meadows_slice/ui/inventory/items/"
var scene: Node
var reference_size := Vector2i(1280,800)


func _initialize() -> void:
	call_deferred("_test")


func _take(directory: String, name: String) -> void:
	if directory.is_empty():
		return
	await RenderingServer.frame_post_draw
	var im := root.get_texture().get_image()
	assert(im.save_png(directory.path_join(name+".png"))==OK)


func _test() -> void:
	if OS.get_environment("MEADOW_SMALL_COMPACT") == "1":
		reference_size = Vector2i(1024,640)
	root.size = reference_size
	scene = Entry.instantiate()
	root.add_child(scene)
	scene.cam.position_smoothing_enabled = false
	scene._fox.position = Vector2(1020,520)
	scene._fox.motion.reset_on_surface(scene._fox.position,0.0)
	assert(scene._fox.set_parameter("behavior_mode","IDLE"))
	for i in 4: await physics_frame
	var bodies: Array[Node] = [scene._inventory_bodies["DONUT"],scene._inventory_bodies["HEALTH_POTION"]]
	var ground_wand: Sprite2D = scene._ground_wand
	var hud_wand: Texture2D=scene.hud.wand_presentation()["art"]
	var old: Array[Texture2D] = [load(PATH+"donut.webp"),load(PATH+"potion.webp"),scene.WAND_GROUND_ART]
	var sprites: Array[Sprite2D] = [bodies[0].get_meta(&"loose_art"),bodies[1].get_meta(&"loose_art"),ground_wand]
	var now: Array[Texture2D] = []
	var materials: Array[Material] = []
	for i in sprites.size():
		var spr := sprites[i]
		var tex := spr.texture
		now.append(tex)
		materials.append(spr.material)
		assert(spr.texture_filter==CanvasItem.TEXTURE_FILTER_LINEAR)
		assert(spr.material is ShaderMaterial and spr.material.shader==preload("res://assets/meadows_slice/fx/remote_pigment_sprite.gdshader"))
		assert(tex.get_size()==old[i].get_size() and tex==old[i])
		var src := old[i].get_image()
		var result := tex.get_image()
		assert(not src.has_mipmaps())
		if DisplayServer.get_name() != "headless":
			assert(not result.has_mipmaps())
			result.clear_mipmaps()
			src.convert(Image.FORMAT_RGBA8)
			result.convert(Image.FORMAT_RGBA8)
			assert(result.get_data()==src.get_data(),"Top-level painted pixels must not change; asset %d [%d vs %d]" % [i,result.get_data().size(),src.get_data().size()])
	var points: Array[Vector2] = [Vector2(571,431),Vector2(630,431),Vector2(688,431)]
	for i in 2:
		bodies[i].set_stowed(false)
		bodies[i].position = points[i]
		bodies[i].motion.reset_on_surface(points[i],0.0)
		bodies[i].apply_precise_size(.20 if i==0 else .30)
	scene.projection.drop_at(points[2],scene._entity_location(points[2]))
	scene._wand_drop_motion.reset_on_surface(points[2],0.0)
	scene._ground_wand.show()
	for i in 4: await physics_frame
	scene._sync_loose_item_art()
	assert(scene._wand_contact.visible and scene._wand_contact.texture == scene._fox_contact.texture)
	for body in bodies:
		var contact := body.get_meta(&"loose_contact") as Sprite2D
		assert(body.self_modulate.a == 0.0 and contact.texture == scene._fox_contact.texture)
		assert(contact.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR)
		assert(contact.get_index() < body.get_meta(&"loose_art").get_index())
		assert(scene._visual_for_target(body.entity_id) == body.get_meta(&"loose_art"))
		var foot := contact.global_position
		var height: float = body.motion.elevation
		body.motion.elevation += 10
		scene._sync_loose_item_art()
		assert(contact.global_position == foot)
		body.motion.elevation = height
	scene._sync_loose_item_art()
	var dest := OS.get_environment("MEADOW_SMALL_PROOF")
	var projected: PackedVector2Array = []
	for s: Sprite2D in sprites:
		projected.append(s.get_global_transform_with_canvas().origin)
	print("ITEM centers: ",projected)
	if not dest.is_empty():
		for state in 3:
			for i in sprites.size():
				if state==0:
					sprites[i].texture = Sampling.sampling_texture(old[i])
				elif state==1:
					var previous := old[i].get_image().duplicate() as Image
					previous.generate_mipmaps()
					sprites[i].texture = ImageTexture.create_from_image(previous)
				else:
					sprites[i].texture = now[i]
				sprites[i].material = materials[i] if state==2 else null
				sprites[i].texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if state==2 else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			for step in 7:
				var drift := Vector2(step*.23,step*.077)
				for i in 2:
					bodies[i].position = points[i]+drift
				ground_wand.position = points[2]+Vector2(0,-5)+drift
				scene.projection.ground_position = points[2]+drift
				await process_frame
				await _take(dest,"%d-%02d"%[state,step])
	assert(scene.hud.art("inventory/items/donut")==now[0] and scene.hud.art("inventory/items/potion")==now[1])
	assert(scene.hud.wand_sampling_art()==hud_wand and hud_wand.get_size()==Vector2(192,192) and now[2]==scene.WAND_GROUND_ART,"HUD retains its packed icon, physical wand retains unchanged Moonstone master")
	print("SMALL ART OK — same full-size pixels, shared originals without mipmaps, real tiny items")
	scene.queue_free()
	await process_frame
	quit(0)
