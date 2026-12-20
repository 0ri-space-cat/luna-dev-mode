extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
const Properties = preload("res://ui/meadows_slice/meadow_scanner_properties.gd")


func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	root.size = Vector2i(1280,800)
	var world = Entry.instantiate()
	root.add_child(world)
	await physics_frame
	var tools = world.utility_artifacts
	var catalog = tools.catalog_panel
	assert(tools.preview("catalog"))
	var forms: Array = tools.summons.forms({
		"fox":{"id":"fox","label":"Лисичка"},
		"turtle":{"id":"turtle","label":"Черепашка"}
	})
	# Sample inventory is injected only in this test, never into Luna's record.
	forms[0].slots = 4
	var inventory: Array[Dictionary] = []
	for id in ["FLY","GLOW","SHADOW","STOMP"]:
		inventory.append({"id":"REVIEW_"+id,"label":Properties.ROWS[id][0],
			"icon":Properties.icon(id),"available":true,"forms":["fox"]})
	catalog.present(forms,inventory,false)
	assert(catalog._deck.visible and not catalog._settings.visible)
	assert(catalog._tokens.is_empty())
	await _capture("Каталог — колода")
	catalog._right.pressed.emit()
	assert(catalog._selected.id == "turtle" and not catalog._settings.visible)
	catalog._left.pressed.emit()
	catalog._open_card.pressed.emit()
	assert(catalog._settings.visible and catalog._bank_row.visible)
	assert(catalog._tokens.is_empty() and catalog._abilities.get_child_count() == 4)
	await _capture("Каталог — настройки формы")
	var button: Button = catalog._abilities.get_child(0)
	button.button_pressed = true
	assert(catalog._tokens == ["REVIEW_FLY"])
	assert(catalog.return_to_deck() and not catalog._bank_row.is_visible_in_tree())
	assert(world.actor.record.get_component("ABILITY_BANK").is_empty() and not is_instance_valid(tools.summons.pending))
	print("MEADOWS CATALOG DECK OK: browse, configure, choose a sample token, return; no modules granted")
	quit()


func _capture(name: String) -> void:
	var path := OS.get_environment("MEADOWS_DECK_PROOF")
	if path.is_empty():
		return
	for i in 16: await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(path.path_join(name+".png")) == OK)
