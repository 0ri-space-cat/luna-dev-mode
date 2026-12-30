extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
const Editor = preload("res://ui/meadows_slice/meadow_editor.gd")
const Parameters = preload("res://scripts/skeleton/entity_parameters_2d.gd")
const Comments = preload("res://ui/meadows_slice/meadow_hack_comments.gd")

func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	var path := OS.get_environment("HACK_COMMENT_QA_PATH")
	var viewport:=Vector2i(1024,640) if OS.get_environment("LUNA_COMMENT_VIEWPORT")=="1024" else Vector2i(1280,800)
	Engine.physics_ticks_per_second=30 if OS.get_environment("LUNA_COMMENT_FPS")=="30" else 60
	root.content_scale_size=viewport
	root.size=viewport
	var scene = Entry.instantiate()
	root.add_child(scene)
	await physics_frame
	var fox = scene.entities.get_entity("MEADOWS_FOX")
	scene.actor.position = fox.position - Vector2(54,0)
	scene.actor.motion.reset_on_surface(scene.actor.position,0.0)
	scene.moon.direction = &"east"
	scene.cam.position_smoothing_enabled = false
	await physics_frame
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = scene._hack_pick_rect(fox).get_center()
	scene._input(click)
	assert(scene._target == "MEADOWS_FOX")
	for i in 44:
		await process_frame
	var ui: Control = scene.editor
	assert(ui.modulate.a > .99 and ui.get_global_rect().size == Vector2(318,410))
	assert(ui.CHROME.resource_path.ends_with("/chrome-soft-violet.png"))
	var row: Control = ui._comment_rows[0]
	var label := row.get_child(1) as Label
	assert(label.get_theme_font_size("font_size") > 7 and row.size.y == 26)
	assert(ui.list.get_theme_constant("separation") == 3)
	for fields: Array in Parameters.EDITOR_TABS.values():
		for key: String in fields:
			assert(ui._parameter_icon(key) != null, key + " must have a distinct parameter glyph")
	for key: String in ["MANA","STAMINA","ZOOM","TIME","SLOT_CAPACITY","ACTIVE_TOOL","POWER","COLLISION","LOCATION"]:
		assert(ui._parameter_icon(key) != null, key + " must have a HUD glyph")
	assert(ui._parameter_icon("speed").region != ui._parameter_icon("follow_distance").region)

	var pos := row.get_global_rect().get_center()
	ui._step_comment_hover(pos, .20, true)
	assert(not ui._comment_panel.visible, "No popup while skimming rows.")
	assert((row.get_meta("hover_accent") as Panel).visible, "The row highlights before the thought appears.")
	assert(label.text == row.get_meta("russian_caption"))
	var captions := {}
	for candidate: Control in ui._comment_rows:
		captions[candidate.get_meta("comment_field")] = candidate.get_meta("latin_caption")
	assert(captions.has("max_health") and not captions.has("health"))
	assert(captions.get("asleep","") == "IS_ASLEEP")
	assert(captions["alive"] == "IS_ALIVE" and captions["rideable"] == "RIDE_ALLOWED" and captions["pickable"] == "PICK_ALLOWED")
	var pick_switch := ui.controls["pickable"] as CheckButton
	assert(not pick_switch.button_pressed and not pick_switch.disabled)
	pick_switch.button_pressed = true
	assert(ui.pending["pickable"] == true)
	pick_switch.button_pressed = false
	assert(ui.PARAMETER_ART.resource_path.ends_with("/parameter-icons-outline.svg"))
	var filtered := Editor.editable_tabs({
		"Смешанная": [{"id":"asleep","readonly":true}, {"id":"rideable","kind":"bool"}],
		"Пустая": [{"id":"time","readonly":true}],
	})
	assert(filtered.keys() == ["Смешанная"] and filtered["Смешанная"].size() == 1)

	ui._step_comment_hover(pos, .25, true)
	assert(ui._comment_panel.visible)
	assert(ui._comment_line.text == Comments.line_for("luna","MEADOWS_FOX",row.get_meta("comment_field")))
	assert(ui._comment_face.material == ui._tab_material)
	assert(ui._comment_panel.get_theme_stylebox("panel").shadow_color.a < .25)
	var side := Editor._comment_bounds(Rect2(410,390,260,30),Rect2(390,120,318,410),
		Vector2(1024,640),Vector2(236,89),[Rect2(700,350,300,180),Rect2(100,350,280,180)])
	assert(side.position.y >= 120 and side.end.y <= 350)
	assert(side.end.x == 385 or side.position.x == 713)
	assert(ui._comment_face.texture == ui.COMMENT_LUNA)
	assert(ui.COMMENT_LUNA.resource_path == "res://assets/meadows_slice/ui/minimap/heroes/luna-chibi-comment.png")
	assert(ui._comment_face.texture.get_size() == Vector2(48,48))
	assert(ui._comment_face.size == Vector2(48,48))
	assert(ui._comment_face.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST)
	assert(ui._comment_face.stretch_mode == TextureRect.STRETCH_KEEP_CENTERED)
	assert(not ui._comment_line.get_global_rect().intersects(ui._comment_face.get_global_rect()))
	assert(not ui._comment_panel.get_global_rect().intersects(row.get_global_rect()))
	assert(ui._comment_panel.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	assert(ui._comment_line.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	assert(root.get_visible_rect().encloses(ui._comment_panel.get_global_rect()))
	ui._step_comment_hover(pos, .5, false)
	assert(not ui._comment_panel.visible and not (row.get_meta("hover_accent") as Panel).visible)
	assert(Comments.line_for("luna","MEADOWS_FOX","speed") == Comments.line_for("luna","MEADOWS_TURTLE","speed"))
	assert(Comments.line_for("ori","MEADOWS_FOX","speed").is_empty())
	for width in [720, 960, 1280]:
		var screen := Vector2(width,720)
		var rect := Rect2(Vector2(width * .25,120),Vector2(318,410))
		var anchor := Rect2(rect.position + Vector2(25,155),Vector2(255,26))
		assert(Rect2(Vector2.ZERO,screen).encloses(Editor._comment_bounds(anchor,rect,screen,Vector2(236,89))))
	if not path.is_empty():
		Input.warp_mouse(pos)
		for i in 49:
			await process_frame
		assert(ui._comment_panel.visible and ui._comment_panel.modulate.a > .95,
			"Native hovering must open and animate the comment.")
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(path)==OK)
	ui.show_tab("Разум")
	assert(ui._comment_rows[0].get_child(1).text == "AI_ENABLED" and ui.controls.has("ai_enabled"))
	assert(not ui._comment_panel.visible, "Changing tabs dismisses a previously visible thought.")
	for tab_name: String in ui.entries:
		ui.show_tab(tab_name)
		await process_frame
		for field_row: Control in ui._comment_rows:
			var row_area := Rect2(Vector2.ZERO, field_row.size)
			var comment_key:=str(field_row.get_meta("comment_field"))
			assert(comment_key.is_empty() or not Comments.line_for("luna","MEADOWS_FOX",comment_key).is_empty(),comment_key)
			for widget in field_row.get_children():
				if widget is Range or widget is BaseButton or widget is LineEdit or widget is TextureRect:
					assert(row_area.encloses(widget.get_rect()), str(field_row.get_meta("comment_field"), widget, widget.get_rect(), row_area))
			if not field_row.has_meta("caption"):continue
			var field_label := field_row.get_child(1) as Label
			assert(field_label.position.x == ui.ROW_LABEL_BOUNDS.position.x)
			var pts := field_label.get_theme_font_size("font_size")
			assert(pts >= ui.ROW_LABEL_PT - 3 and pts <= ui.ROW_LABEL_PT)
			var line_font := field_label.get_theme_font("font") as FontVariation
			assert(line_font == ui._row_font and line_font.spacing_glyph == ui.ROW_LABEL_TRACKING)
			assert(line_font.get_string_size(field_label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,pts).x <= field_label.size.x, field_label.text + " should not be truncated")
	# Physical size and HUD/tool fields were missing from the authored bank.
	for key:String in ["size","sense_range","follow_distance","target_group","luna_relation","speed","gravity_scale","mass","bounciness"]:
		assert(not Comments.line_for("luna","MEADOWS_FOX",key).is_empty(),key)
	for target:String in ["HEALTH","MANA","STAMINA","MINIMAP","CLOCK","BACKPACK","HOURGLASS","TIME_BUTTON","GRAVITY_GUN","GRAVITY_COMPASS","CAMERA","PLAYER_CURSOR","GAME_FRAME"]:
		var schema:Dictionary=scene.target_schema(target)
		for tab_fields:Array in Editor.editable_tabs(schema.get("tabs",{})).values():
			for field:Dictionary in tab_fields:
				assert(not Comments.line_for("luna",target,field.id).is_empty(),str([target,field.id]))
	assert(Comments.line_for("luna","HOURGLASS","AFFECTS_LUNA")!=Comments.line_for("luna","GRAVITY_COMPASS","AFFECTS_LUNA"))
	assert(Comments.line_for("luna","BACKPACK_SLOT_2","MAX_HEALTH")!=Comments.line_for("luna","HEALTH","max_health"))
	assert(Comments.line_for("luna","WAND","ACCESS_LEVEL_CODE").is_empty())
	assert(Comments.line_for("luna","MEADOWS_FOX","ABILITY_GLOW").is_empty())
	ui.show_tab("Физика")
	await process_frame
	var size_row:Control=ui._comment_rows[0]
	assert(size_row.get_meta("comment_field")=="size")
	ui._step_comment_hover(size_row.get_global_rect().get_center(),.5,true)
	assert(ui._comment_panel.visible and ui._comment_line.text==Comments.line_for("luna","MEADOWS_FOX","size"))
	if not path.is_empty():
		Input.warp_mouse(size_row.get_global_rect().get_center())
		for i in 45:await process_frame
		assert(ui._comment_panel.visible and ui._comment_line.text==Comments.line_for("luna","MEADOWS_FOX","size"))
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(path.get_basename()+"-size.png")==OK)
	ui.show_tab("Поведение")
	ui.pending["behavior_mode"]="CHASE"
	ui.show_tab("Поведение")
	await process_frame
	var nested:Control
	for candidate:Control in ui._comment_rows:
		if candidate.get_meta("comment_field")=="target_group":nested=candidate
	assert(is_instance_valid(nested) and ui.controls.has("target_group"))
	ui._step_comment_hover(nested.get_global_rect().get_center(),.5,true)
	assert(ui._comment_panel.visible and ui._comment_line.text==Comments.line_for("luna","MEADOWS_FOX","target_group"))
	if not path.is_empty():
		Input.warp_mouse(nested.get_global_rect().get_center())
		for i in 45:await process_frame
		assert(ui._comment_panel.visible and ui._comment_line.text==Comments.line_for("luna","MEADOWS_FOX","target_group"))
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(path.get_basename()+"-target.png")==OK)
	if ui.entries.has("Отношения"):
		ui.show_tab("Отношения")
		await process_frame
		if not ui._comment_rows.is_empty():
			var relation:Control=ui._comment_rows[0]
			ui._step_comment_hover(relation.get_global_rect().get_center(),.5,true)
			assert(ui._comment_panel.visible and ui._comment_line.text==Comments.line_for("luna","MEADOWS_FOX","luna_relation"))
	assert(scene.commit_target("MEADOWS_FOX", {"ai_enabled":false}))
	assert(not fox.get_parameter("ai_enabled"))
	print("MEADOWS EDITOR COMMENTS OK — dense rows, new violet fill, delayed Luna bubble, edge fit, live edit")
	scene.queue_free()
	await process_frame
	quit()
