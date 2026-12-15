extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")

func _initialize() -> void:
	call_deferred("_test")

func _test() -> void:
	var world := Entry.instantiate()
	root.add_child(world)
	await physics_frame
	var editor = world.editor
	for speaker: String in ["luna","yuki"]:
		editor.open_target("TEST",{"comment_speaker":speaker,"title":"Лисичка","tabs":{"Физика":[
			{"id":"gravity_scale","label":"GRAVITY_SCALE","kind":"float","value":1.0,"min":0.0,"max":3.0,"step":0.1},
			{"id":"mass","label":"MASS","kind":"float","value":1.0,"min":0.05,"max":1000.0,"step":0.0},
		]}},Vector2(360,280),Vector2(1280,720))
		editor.modulate.a = 1.0
		await process_frame
		var row: Control = editor._comment_rows[0]
		var label: Label = row.get_meta("caption")
		var width := label.size.x
		assert(label.text == "GRAVITY_SCALE")
		editor._step_comment_hover(row.get_global_rect().get_center(),.02,true)
		assert(label.text == "ГРАВИТАЦИЯ" and label.size.x == width and not editor._comment_panel.visible)
		editor._step_comment_hover(row.get_global_rect().get_center(),.5,true)
		assert(editor._comment_panel.visible == (speaker == "luna"))
		editor._step_comment_hover(Vector2(-1,-1),.01,true)
		assert(label.text == "GRAVITY_SCALE" and not editor._comment_panel.visible)
		editor.hide()
	world.queue_free()
	await process_frame
	print("WAND CAPTIONS OK")
	quit(0)
