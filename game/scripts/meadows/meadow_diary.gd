extends Node
const Body = preload("res://scripts/skeleton/entity_body_2d.gd")
const Model = preload("res://scripts/meadows/meadow_diary_model.gd")
const DiaryPanel = preload("res://ui/meadows_slice/meadow_diary_panel.gd")
var model := Model.new()
var panel := DiaryPanel.new()
var view: Node
var character := "LUNA" # The author is the playable identity, never the temporary controlled body.
var opened := false
var _hud_visible := true

func setup(owner: Node, overlay: CanvasLayer) -> void:
	view = owner
	overlay.add_child(panel)
	panel.dismissed.connect(close)
	# This is a genuine scene arrival, not a catalogue/species unlock.
	model.record(character,"MEADOWS_FIRST_VISIT",view.world_clock.minute_of_day())

func observe() -> void:
	if opened or model.has(character,"MEADOWS_FIRST_FOX") or not view.observer.luna_eyes_open or not view.actor.accepts_player_input(): return
	for id: String in view.entities.list_ids():
		var body := view.entities.get_entity(id) as Body
		if not is_instance_valid(body) or body.record.category != "fox" or not body.get_parameter("alive") or body.stowed: continue
		if view.actor.position.distance_to(body.position) > 176.0 or not view._hack_body_reachable(body): continue
		var art: Sprite2D = view._visual_for_target(id)
		if not is_instance_valid(art) or not art.is_visible_in_tree() or not view.get_viewport_rect().has_point(art.get_global_transform_with_canvas().origin): continue
		model.record(character,"MEADOWS_FIRST_FOX",view.world_clock.minute_of_day())
		return

func open() -> bool:
	if opened or not view._can_use_scene_controls() or not view._drag_id.is_empty() or view.hud.catalog_open: return false
	if is_instance_valid(view.remote) and view.remote.has_focus_mode(): return false
	if is_instance_valid(view.notebook) and view.notebook.has_focus_mode(): return false
	view.fire.cancel_windup()
	view._clear_target_preview()
	view.apply_player_input(Vector2.ZERO)
	if not view.pause_world.begin(view.Pause.EDITOR,view.layer,view.actor): return false
	opened = true
	_hud_visible = view.hud.visible
	view.hud.hide()
	panel.present(model.entries(character))
	return true

func close() -> void:
	if not opened: return
	opened = false
	panel.hide()
	view.hud.visible = _hud_visible
	view.pause_world.finish()

func route(event: InputEvent) -> bool:
	if not opened: return false
	if event is InputEventKey and event.pressed and not event.echo:
		match view._event_key(event):
			KEY_ESCAPE: close()
			KEY_LEFT: panel.turn(-1)
			KEY_RIGHT: panel.turn(1)
		view.get_viewport().set_input_as_handled()
	return true # The GUI still handles buttons; world input cannot leak.
