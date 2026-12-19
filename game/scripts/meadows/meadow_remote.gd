extends Node
const Controls = preload("res://ui/meadows_slice/meadow_controls.gd")
## Appearance editing and encounter/recipe-gated printing in the meadows.
const RemotePanel = preload("res://ui/meadows_slice/meadow_remote_panel.gd")
const Paint = preload("res://scripts/meadows/pink_rain.gd")
const Hue = preload("res://scripts/meadows/remote_fox_palette.gd")
const Visual = preload("res://scripts/meadows/meadow_fox_visual.gd")
const Body = preload("res://scripts/skeleton/entity_body_2d.gd")
const Pause = preload("res://scripts/runtime2d/system_pause_2d.gd")
const DONUT = preload("res://assets/meadows_slice/ui/inventory/items/donut.webp")
const DONUT_ICON = DONUT
const VIAL = preload("res://assets/meadows_slice/ui/inventory/items/potion.webp")
const VIAL_ICON = VIAL
const CATALOG: Array[Dictionary] = [
	{"id":"DONUT","category":"Еда","label":"Пончик","art":DONUT_ICON,"description":"Съедобный пончик. Одна порция."},
	{"id":"ALC-R12","category":"Зелья","label":"Зелье лечения","art":VIAL_ICON,"description":"Лечит и постепенно восстанавливает здоровье."}
]
const MAX_CREATED := 18
const PROP_ART_OFFSET := Vector2(0,-14)
const PROP_ART_EDGE := 37.0
const EDITOR_ROSES: Array[Color] = [Color("#f3a5c5"), Color("#ffd4e6"), Color("#efa4bf"), Color("#ffbed9")]

var view: Node
var ui: RemotePanel
var fx: Paint
var ghost := Sprite2D.new()
var mode := ""
var draft_item := ""
var fox_hue := -1.0
var created := 0
var pending_spawn: Node2D
var rng := RandomNumberGenerator.new()
var _seen_props := {}

func setup(owner_view: Node, hud_layer: CanvasLayer) -> void:
	view = owner_view
	ui = RemotePanel.new()
	hud_layer.add_child(ui)
	ui.canceled.connect(cancel)
	ui.appearance_applied.connect(_apply_fox)
	ui.spawn_selected.connect(begin_placement)
	ghost.texture = DONUT
	ghost.hide()
	ghost.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	hud_layer.add_child(ghost)

func discover_props() -> void:
	# A catalog is earned by encounter. A stock icon or an unseen copy in
	# the backpack is not enough; recipes have a separate unlock path.
	var actor = view.actor
	if not is_instance_valid(actor) or _seen_props.has("DONUT") or view.hud.map_large or view.hud.catalog_open:
		return
	var item := view.entities.get_entity("DONUT") as Body
	if not is_instance_valid(item) or item.stowed or not item.is_visible_in_tree() \
			or item.get_world_location_id() != actor.get_world_location_id():
		return
	var art: Sprite2D = view._visual_for_target(item.entity_id)
	if not is_instance_valid(art) or not art.is_visible_in_tree():
		return
	var bounds := art.get_global_transform_with_canvas() * art.get_rect()
	var visible_rect := get_viewport().get_visible_rect()
	if not visible_rect.has_point(bounds.get_center()):
		return
	var from := Vector3(actor.position.x,actor.position.y,actor.motion.elevation + 32.0)
	var to := Vector3(item.position.x,item.position.y,item.motion.elevation + 10.0)
	if Body.segment_clears_walls(from,to,view._walls):
		_seen_props["DONUT"] = true


func unlocked_props() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for prop: Dictionary in CATALOG:
		if _can_print(prop["id"]):
			entries.append(prop)
	return entries


func has_focus_mode() -> bool:
	return not mode.is_empty()

func _can_use() -> bool:
	return view._can_use_scene_controls() and view.hud.active_tool() == "remote" 		and view.tool_is_carried("remote") and not view.hud.catalog_open 		and view._drag_id.is_empty()

func _valid_fox(screen: Vector2) -> bool:
	var fox := view._fox as Body
	return is_instance_valid(fox) and not fox.is_carried() and fox._rider == null 		and screen.is_finite() and view.hud.hit(screen).is_empty() 		and view.world_hit(screen) == fox.entity_id and view._body_reachable(fox)

func preview_fox(point: Vector2) -> Body:
	return view._fox as Body if _can_use() and not is_instance_valid(fx) and _valid_fox(point) else null


func route(event: InputEvent) -> bool:
	var key: Key = KEY_NONE
	if event is InputEventKey and event.pressed and not event.echo:
		key = view._event_key(event)
	if has_focus_mode():
		if key == KEY_ESCAPE:
			cancel()
			get_viewport().set_input_as_handled()
		elif mode == "place":
			var point := view._aim_pointer as Vector2
			if event is InputEventMouseMotion:
				_update_ghost(event.position)
			elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				place_at(event.position)
			elif key in [KEY_ENTER,KEY_KP_ENTER] and point.is_finite():
				place_at(point)
			get_viewport().set_input_as_handled()
		# Don't mark GUI events handled: ScrollContainer, sliders and buttons need them.
		return true
	if not _can_use():
		return false
	var pointer: Vector2 = view._aim_pointer
	if not pointer.is_finite():
		pointer = get_viewport().get_mouse_position()
	match key:
		KEY_TAB:
			open_fox(pointer)
		KEY_ENTER, KEY_KP_ENTER:
			if view.hud.hit(pointer).is_empty() and view.world_hit(pointer).is_empty():
				open_spawn()
		Controls.TOOL:
			if _valid_fox(pointer):
				randomize_fox()
		_:
			return false
	get_viewport().set_input_as_handled()
	return true

func open_fox(point: Vector2) -> bool:
	var body := preview_fox(point)
	if not is_instance_valid(body):
		return false
	var art := view._fox_cel as Visual
	if not view.pause_world.begin(Pause.EDITOR,view.layer,view.actor):
		return false
	view.fire.cancel_windup()
	mode = "appearance"
	view.set_hack_backdrop(true)
	Hue.install(art)
	if art.coat_palette == &"glacier" and fox_hue < 0:
		fox_hue = .6
	elif art.coat_palette == &"original":
		fox_hue = -1.0
	fx = Paint.new()
	fx.hold_editor(EDITOR_ROSES)
	fx.bind_sprite(art)
	art.add_child(fx)
	ui.open_editor(body.record.display_name,art.cels[0],Visual.COAT_MASKS[0],
		fox_hue)
	ui.place_beside(point)
	return true

func _apply_fox(hue: float) -> void:
	if mode != "appearance" or not is_instance_valid(fx):
		return
	var art := view._fox_cel as Visual
	fx.painted.connect(_commit.bind(art,hue),CONNECT_ONE_SHOT)
	mode = ""
	ui.hide()
	view.set_hack_backdrop(false)
	view.pause_world.finish()
	fx.release_editor()

func _commit(art: Visual, hue: float) -> void:
	if is_instance_valid(art) and is_instance_valid(view._fox) and Hue.apply(art,hue):
		fox_hue = hue

func randomize_fox() -> bool:
	if not _can_use() or not is_instance_valid(view._fox_cel) or is_instance_valid(fx):
		return false
	var art := view._fox_cel as Visual
	var hue := rng.randf()
	if fox_hue >= 0 and minf(absf(hue-fox_hue),1.0-absf(hue-fox_hue)) < .07:
		hue = fposmod(hue+.17,1.0)
	Hue.install(art)
	fx = Paint.new()
	fx.bind_sprite(art)
	fx.painted.connect(_commit.bind(art,hue),CONNECT_ONE_SHOT)
	art.add_child(fx)
	return true

func open_spawn() -> bool:
	if not _can_use() or not mode.is_empty():
		return false
	view.fire.cancel_windup()
	view.apply_player_input(Vector2.ZERO)
	discover_props()
	mode = "spawner"
	ui.open_spawner(unlocked_props())
	return true

func _can_print(id: String) -> bool:
	match id:
		"DONUT": return _seen_props.has(id)
		"ALC-R12":
			return is_instance_valid(view.utility_artifacts) and view.utility_artifacts.recipe_brewed(id)
	return false


func _print_art(id: String) -> Texture2D:
	return VIAL if id == "ALC-R12" else DONUT


func begin_placement(id: String) -> void:
	if mode != "spawner" or not _can_print(id):
		return
	draft_item = id
	ghost.texture = _print_art(id)
	mode = "place"
	ui.hide()
	ghost.show()
	_update_ghost(get_viewport().get_mouse_position())

func _location(screen: Vector2) -> Vector2:
	var point := get_viewport().get_canvas_transform().affine_inverse() * screen
	point.y += float(view.actor.motion.elevation)
	return point

func _placement_ok(screen: Vector2, point: Vector2, height: float) -> bool:
	return screen.is_finite() and view.hud.hit(screen).is_empty() 		and view._can_drop_at(view.actor,point,height) 		and not view._spawn_is_occupied(point,height) 		and created < MAX_CREATED and not is_instance_valid(pending_spawn)

func _update_ghost(screen: Vector2) -> void:
	if not screen.is_finite():
		return
	# Preview lives in HUD pixels, the print and final prop in world units.
	var canvas := get_viewport().get_canvas_transform()
	ghost.position = screen + canvas.basis_xform(PROP_ART_OFFSET)
	ghost.scale = canvas.get_scale() * _prop_art_scale(ghost.texture)
	ghost.modulate = Color(1,1,1,.60) if _placement_ok(screen,_location(screen),float(view.actor.motion.elevation)) \
		else Color(1,.50,.61,.32)


func _prop_art_scale(art: Texture2D) -> float:
	return PROP_ART_EDGE / maxf(art.get_width(),art.get_height())

func place_at(screen: Vector2) -> bool:
	if mode != "place" or not _can_print(draft_item) or not screen.is_finite():
		return false
	var height := float(view.actor.motion.elevation)
	var point := _location(screen)
	if not _placement_ok(screen,point,height):
		return false
	var item := draft_item
	mode = ""
	draft_item = ""
	ghost.hide()
	var proxy := Sprite2D.new()
	proxy.texture = _print_art(item)
	proxy.self_modulate.a = 0.0
	proxy.scale = Vector2.ONE * _prop_art_scale(proxy.texture)
	view.layer.add_child(proxy)
	proxy.position = point-Vector2(0,height) + PROP_ART_OFFSET
	var rain := Paint.new()
	rain.bind_sprite(proxy)
	rain.painted.connect(_spawn_print.bind(item,point,height),CONNECT_ONE_SHOT)
	rain.tree_exited.connect(proxy.queue_free,CONNECT_DEFERRED | CONNECT_ONE_SHOT)
	proxy.add_child(rain)
	pending_spawn = proxy
	return true

func _spawn_print(item: String,point: Vector2,height: float) -> void:
	if not _can_print(item) or created >= MAX_CREATED or view._spawn_is_occupied(point,height) 			or not view.actor.motion._has_support(point,height,view._decks,true):
		return
	var item_key := "DONUT" if item == "DONUT" else "VIAL"
	var id := "REMOTE_%s_%d" % [item_key,created+1]
	if is_instance_valid(view.create_meadow_consumable(id,item,point,height)):
		created += 1


func cancel() -> void:
	var editing := mode == "appearance"
	mode = ""
	draft_item = ""
	ui.hide()
	ghost.hide()
	if editing:
		if is_instance_valid(fx):
			fx.hide()
			fx.queue_free()
		view.set_hack_backdrop(false)
		view.pause_world.finish()
