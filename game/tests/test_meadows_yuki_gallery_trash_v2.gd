extends "res://tests/test_meadows_notebook.gd"
## Real notebook app routing, original assets, selection, zoom, and file previews.


func _test() -> void:
	root.content_scale_size = Vector2i(1280,800)
	root.size = Vector2i(1280,800)
	var world := Entry.instantiate()
	root.add_child(world)
	await physics_frame
	var notebook = world.notebook
	assert(world.hud.activate_tool("laptop"))
	_key(world,KEY_ENTER)
	await process_frame
	await process_frame
	if DisplayServer.get_name() != "headless":
		for frame in 100: await process_frame
	await _button(notebook,"desktop_gallery")
	var gallery := notebook._wm.window_for("gallery").find_child("YukiJournalApp",true,false) as Control
	assert(gallery.find_child("YukiGalleryMosaic",true,false) != null)
	for photo_name: String in gallery.PHOTO_NAMES:
		assert(_count_label(gallery,photo_name) == 1)
	var selected := gallery.find_child("YukiGalleryHero_0",true,false) as Button
	assert(selected != null)
	var img := selected.find_child("YukiGalleryImage",true,false) as TextureRect
	assert(img.texture == gallery.PHOTOS[0] and img.material.get_shader_parameter("cover") == false)
	assert(float(img.material.get_shader_parameter("rounded")) > 0.0)
	var tile := gallery.find_child("YukiGalleryTile_2",true,false) as Button
	assert(tile.tooltip_text == "Озеро Дубликатов")
	tile.pressed.emit()
	await process_frame
	await process_frame
	assert(gallery._photo_index == 2)
	selected = gallery.find_child("YukiGalleryHero_2",true,false) as Button
	assert(selected != null)
	await _gallery_capture("Gallery mosaic.png")
	selected.pressed.emit()
	await process_frame
	await process_frame
	var detail := gallery.find_child("YukiGalleryFocusImage",true,false) as TextureRect
	assert(detail != null and detail.texture == gallery.PHOTOS[2])
	await _gallery_capture("Gallery detail.png")
	var back := gallery.find_child("YukiGalleryBack",true,false) as Button
	back.pressed.emit()
	await process_frame
	await process_frame
	assert(gallery.find_child("YukiGalleryHero_2",true,false) != null)
	await _button(notebook,"desktop_trash")
	var trash := notebook._wm.window_for("trash").find_child("YukiJournalApp",true,false) as Control
	var rock := trash.find_child("YukiTrashRock",true,false) as TextureRect
	assert(rock != null and rock.texture == trash.ROCK_PHOTO and rock.texture.get_width() >= 1200)
	assert(rock.material.get_shader_parameter("cover") == false)
	await _gallery_capture("Trash rock.png")
	var txt := trash.find_child("YukiTrashFile_1",true,false) as Button
	assert(txt.tooltip_text == "Запретные команды")
	txt.pressed.emit()
	await process_frame
	await process_frame
	assert(_count_label(trash,"SPAWN CAT") == 1 and _count_label(trash,"TIME_OF_DAY NIGHT") == 1)
	await _gallery_capture("Trash commands.png")
	var first := trash.find_child("YukiTrashFile_0",true,false) as Button
	first.pressed.emit()
	await process_frame
	await process_frame
	assert(trash.find_child("YukiTrashRock",true,false) != null)
	# Exercise genuine window geometry, and verify both layouts survive resizing.
	root.size = Vector2i(1024,640)
	await process_frame
	await process_frame
	notebook._wm.maximize("trash")
	await process_frame
	await process_frame
	assert(notebook._wm.window_for("trash").get_global_rect().size.x > 0)
	assert(trash.find_child("YukiTrashRock",true,false) != null)
	notebook._wm.focus_app("gallery")
	await process_frame
	await _gallery_capture("Gallery compact.png")
	for button in gallery.find_children("YukiGallery*","Button",true,false):
		assert(button.size.x > 0 and button.size.y > 0)
	print("YUKI GALLERY/TRASH V2 OK — five selectable originals, full preview, cartoon rock, original secret commands, responsive windows")
	world.queue_free()
	await process_frame
	quit()


func _gallery_capture(name: String) -> void:
	if not OS.get_environment("NOTEBOOK_CAPTURE").is_empty():
		for frame in 20: await process_frame
		await _capture(name)
