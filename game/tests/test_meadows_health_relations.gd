extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
const Comments = preload("res://ui/meadows_slice/meadow_hack_comments.gd")
const SmallArt = preload("res://scripts/meadows/meadow_small_art.gd")
const Icons = preload("res://scripts/meadows/yuki_icons.gd")
const FOX := "MEADOWS_FOX"

func hack(meadow:Node,body:Node)->void:
	var aim:=InputEventMouseMotion.new()
	aim.position=meadow._hack_pick_rect(body).get_center()
	meadow._input(aim)
	for down:bool in [true,false]:
		var event:=InputEventKey.new()
		event.keycode=KEY_H
		event.physical_keycode=KEY_H
		event.pressed=down
		meadow._input(event)


func _initialize() -> void:
	call_deferred("_test")


func _check_picker(picker: OptionButton) -> void:
	var font := picker.get_theme_font("font") as FontVariation
	assert(font != null and font.base_font == preload("res://assets/meadows_slice/ui/font/Pixel.ttf"))
	assert(picker.get_popup().get_theme_font("font") == font.base_font)
	var points := picker.get_theme_font_size("font_size")
	for i in picker.item_count:
		var caption := picker.get_item_text(i)
		assert(font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x <= picker.size.x-32,caption)


func _test() -> void:
	var meadow = Entry.instantiate()
	meadow.qa_turtle_enabled = true
	root.add_child(meadow)
	await physics_frame
	var actor = meadow.actor
	var fox = meadow.entities.get_entity(FOX)
	var turtle = meadow.entities.get_entity("MEADOWS_TURTLE")
	actor.position = fox.position - Vector2(57,0)
	actor.motion.reset_on_surface(actor.position,0.0)
	meadow.moon.direction = &"east"
	fox.take_nonlethal_damage(30)
	hack(meadow,fox)
	assert(meadow._target == FOX and meadow.editor.visible)
	assert(not meadow.editor.entries.has("Облик") and not meadow.editor._tab_tiles.has("Облик"))
	assert(meadow.editor._slot_tabs == ["Общее","Физика","Разум","Поведение","Отношения"])
	assert(meadow.editor.get_node("WandTab_1").tooltip_text == "Физика")
	meadow.editor.get_node("WandTab_1").pressed.emit()
	assert(meadow.editor.controls.has("size") and not meadow.editor.controls.has("color"))
	var physics_proof := OS.get_environment("WAND_PHYSICS_CAPTURE")
	if not physics_proof.is_empty():
		for i: int in 35: await process_frame
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(physics_proof) == OK)
	assert(not meadow.commit_target(FOX,{"color":Color("#b790dd")}))
	meadow.editor.show_tab("Общее")
	assert(meadow.editor.controls.has("max_health") and not meadow.editor.controls.has("health"))
	assert(not meadow.commit_target(FOX,{"health":100}))
	assert(not meadow.commit_target(FOX,{"max_health":100.5}))
	meadow.editor.controls["max_health"].value = 145
	assert(meadow.commit_target(FOX,meadow.editor.pending))
	assert(fox.get_parameter("health") == 70 and fox.get_parameter("max_health") == 145)
	fox.heal_body(120)
	assert(fox.get_parameter("health") == 145)
	var life: Dictionary = fox.life_snapshot()
	assert(not fox.restore_life({"alive":true,"asleep":false,"health":130,"max_health":10}))
	assert(fox.restore_life({"alive":true,"asleep":false,"health":123}))
	assert(fox.get_parameter("max_health") == 123)
	assert(fox.restore_life(life))
	assert(fox.set_max_health(40) and fox.get_parameter("health") == 40)
	assert(Comments.line_for("luna","HEALTH","max_health") != Comments.line_for("luna",FOX,"max_health"))
	assert(Comments.line_for("yuki","HEALTH","max_health").is_empty())
	var empty_point := Vector2(1040,360)
	assert(meadow.press_tab(empty_point))
	meadow.hold_step(3.1)
	assert(meadow.open_target("LUNA"))
	meadow.editor.show_tab("Разум")
	assert(meadow.editor.entries["Разум"][0]["label"] == "AUTONOMY" and not meadow.editor.controls.has("control_source"))
	assert(not meadow.editor.entries.has("Облик") and not meadow.editor._tab_tiles.has("Облик"))
	assert(meadow.editor.entries["Физика"].any(func(field): return field["id"] == "size"))
	assert(not meadow.commit_target("LUNA",{"color":Color("#b790dd")}))
	assert(meadow.target_schema("MEADOW_MAPLE").is_empty())
	assert(not meadow.commit_target("LUNA",{"max_health":150}))
	meadow.close_target()
	assert(meadow.press_tab(empty_point))
	meadow.hold_step(3.1)
	assert(meadow.open_target("HEALTH"))
	assert(not meadow.commit_target("HEALTH",{"health":150}))
	actor.take_nonlethal_damage(25)
	meadow.editor.controls["max_health"].value = 150
	assert(meadow.commit_target("HEALTH",meadow.editor.pending))
	assert(meadow.vitals()[0] == 75 and meadow.max_vitals()[0] == 150)
	hack(meadow,fox)
	assert(meadow._target == FOX)
	var editor = meadow.editor
	editor.show_tab("Поведение")
	assert(not editor.controls.has("target_group") and not editor.controls.has("follow_distance"))
	assert(not meadow.commit_target(FOX,{"target_group":"FRIDGE"}))
	var mode := editor.controls["behavior_mode"] as OptionButton
	mode.select(2)
	mode.item_selected.emit(2)
	await process_frame
	var focus := editor.controls["target_group"] as OptionButton
	assert(focus.get_item_text(0) == "Луна")
	_check_picker(focus)
	focus.select(3)
	focus.item_selected.emit(3)
	assert(meadow.commit_target(FOX,editor.pending))
	assert(fox.get_parameter("behavior_mode") == "FOLLOW" and fox.get_parameter("target_group") == "FRIDGE")
	assert(fox.set_parameter("behavior_mode","WANDER") and fox.set_parameter("target_group","LUNA"))
	hack(meadow,fox)
	editor.show_tab("Отношения")
	assert(editor.list.has_node("Relation_LUNA") and editor.list.has_node("Relation_fox"))
	for key: String in ["LUNA","fox"]:
		var thumb := editor.list.get_node("Relation_"+key+"/RelationIcon") as TextureRect
		assert(thumb.texture == SmallArt.sampling_texture(Icons.species(key)) and thumb.texture.get_size() == Icons.species(key).get_size())
	var add := editor.list.get_node("RelationAdd") as MenuButton
	assert(add.get_popup().get_item_icon(0) == Icons.species("turtle"))
	_check_picker(editor.list.get_node("Relation_LUNA/RelationValue"))
	add.get_popup().index_pressed.emit(0)
	await process_frame
	var turtle_row := editor.list.get_node("Relation_turtle") as Panel
	var label := turtle_row.get_child(1) as Label
	assert(label.text == "Черепахи")
	assert(label.get_theme_font("font").get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,label.get_theme_font_size("font_size")).x <= label.size.x)
	turtle_row.get_node("RelationRemove").pressed.emit()
	assert(not editor._comment_panel.visible)
	assert(editor._comment_rows.size()==2 and editor._comment_rows.all(func(row):return row.get_meta("comment_field")=="luna_relation"))
	var capture := OS.get_environment("RELATIONS_CAPTURE")
	if not capture.is_empty():
		for i: int in 35: await process_frame
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(capture) == OK)
	editor.list.get_node("Relation_LUNA/RelationRemove").pressed.emit()
	editor.list.get_node("Relation_fox/RelationRemove").pressed.emit()
	assert(editor.pending["relationship_cards"].is_empty())
	editor.list.get_node("RelationAdd").get_popup().index_pressed.emit(0)
	await process_frame
	var field := editor.list.get_node("Relation_LUNA/RelationValue") as OptionButton
	field.select(4)
	field.item_selected.emit(4)
	assert((editor.list.get_node("Relation_LUNA/RelationIcon") as TextureRect).texture == SmallArt.sampling_texture(Icons.species("LUNA")))
	assert(not meadow.commit_target(FOX,{"relationship_cards":{"unknown":"LOYAL"}}))
	assert(meadow.commit_target(FOX,editor.pending))
	assert(fox.relation_to(actor) == "LOYAL" and fox.relation_to(turtle) == "NEUTRAL")
	assert(meadow.shows_creature_health(fox) and not meadow.shows_creature_health(turtle))
	turtle.companion_owner = actor.entity_id
	assert(meadow.shows_creature_health(turtle))
	turtle.companion_owner = ""
	assert(not fox.can_directly_harm(actor.entity_id))
	var social: Dictionary = fox._social_directive()
	assert(social.get("target") == actor.entity_id and social.get("mode") == "FOLLOW")
	var snapshot: Dictionary = fox.editor_snapshot()
	assert(turtle.set_parameter("behavior_mode","CHASE"))
	turtle.position = fox.position + Vector2(55,0)
	turtle.brain.direction_for(turtle,meadow.entities,0.0)
	assert(fox._social_directive().get("mode") == "GUARD")
	hack(meadow,fox)
	assert(meadow._target == FOX)
	editor.show_tab("Отношения")
	editor.list.get_node("Relation_LUNA/RelationRemove").pressed.emit()
	assert(meadow.commit_target(FOX,editor.pending))
	assert(fox.relation_cards().is_empty() and fox.relation_to(actor) == "NEUTRAL")
	assert(not meadow.shows_creature_health(fox))
	assert(fox.restore_editor(snapshot) and fox.relation_to(actor) == "LOYAL")
	print("MEADOWS HEALTH AND RELATION CARDS OK")
	meadow.queue_free()
	await process_frame
	quit(0)
