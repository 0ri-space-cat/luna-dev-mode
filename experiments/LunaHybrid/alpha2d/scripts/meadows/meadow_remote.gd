extends Node
const Controls = preload("res://alpha2d/ui/meadows_slice/meadow_controls.gd")
## Appearance editing and encounter/recipe-gated printing in the meadows.
const RemotePanel = preload("res://alpha2d/ui/meadows_slice/meadow_remote_panel.gd")
const Paint = preload("res://alpha2d/scripts/meadows/pink_rain.gd")
const Hue = preload("res://alpha2d/scripts/meadows/remote_fox_palette.gd")
const TargetPaint=preload("res://alpha2d/scripts/meadows/meadow_remote_paint.gd")
const ColorStates=preload("res://alpha2d/scripts/meadows/meadow_color_states.gd")
const TurtleCoat=preload("res://alpha2d/scripts/meadows/turtle_coat_profile.gd")
const Visual = preload("res://alpha2d/scripts/meadows/meadow_fox_visual.gd")
const Body = preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Pause = preload("res://alpha2d/scripts/runtime2d/system_pause_2d.gd")
const DONUT = preload("res://alpha2d/assets/meadows_slice/ui/inventory/items/donut.webp")
const DONUT_ICON = DONUT
const VIAL = preload("res://alpha2d/assets/meadows_slice/ui/inventory/items/potion.webp")
const VIAL_ICON = VIAL
const CATALOG: Array[Dictionary] = [
	{"id":"DONUT","category":"Еда","label":"Пончик","art":DONUT_ICON,"description":"Съедобный пончик. Одна порция."},
	{"id":"ALC-R12","category":"Зелья","label":"Зелье лечения","art":VIAL_ICON,"description":"Лечит и постепенно восстанавливает здоровье."}
]
const MAX_CREATED := 18
const FREE_AIM_SLOP:=24.0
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
var painted_hues: Dictionary={}
var _painted_art: Dictionary={}
var _target_body: Body
var _target_art: Sprite2D

func setup(owner_view: Node, hud_layer: CanvasLayer) -> void:
	view = owner_view
	ui = RemotePanel.new()
	hud_layer.add_child(ui)
	ui.canceled.connect(cancel)
	ui.appearance_applied.connect(_apply_target)
	ui.spawn_selected.connect(begin_placement)
	ghost.texture = DONUT
	ghost.hide()
	ghost.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	hud_layer.add_child(ghost)

func discover_props() -> void:
	# The real accessible item, not the HUD icon, earns the existing recipe.
	var actor = view.actor
	if not is_instance_valid(actor) or actor.stowed or not view.observer.luna_eyes_open or view.editor.visible or _seen_props.has("DONUT") or view.hud.map_large or view.hud.catalog_open:return
	for id in view.entities.list_ids():
		var item:=view.entities.get_entity(id) as Body
		if not is_instance_valid(item) or item.record.category!="food" or item.stowed or not item.is_visible_in_tree() or item.get_world_location_id()!=actor.get_world_location_id():continue
		var art: Sprite2D=view._visual_for_target(id)
		if not is_instance_valid(art) or not art.is_visible_in_tree() or art.texture!=DONUT:continue
		var bounds:=art.get_global_transform_with_canvas()*art.get_rect()
		if not get_viewport().get_visible_rect().has_point(bounds.get_center()):continue
		var from:=Vector3(actor.position.x,actor.position.y,actor.motion.elevation+32.0)
		var to:=Vector3(item.position.x,item.position.y,item.motion.elevation+10.0)
		if Body.segment_clears_walls(from,to,view._walls):
			_seen_props["DONUT"]=true
			return

func unlocked_props() -> Array[Dictionary]:
	var entries: Array[Dictionary]=[]
	for prop: Dictionary in CATALOG:
		if _can_print(prop.id):entries.append(prop)
	return entries

func has_focus_mode() -> bool:return not mode.is_empty()

func _can_use() -> bool:
	return view._can_use_scene_controls() and not view.actor.stowed and not view.get_tree().paused and view.hud.active_tool()=="remote" and view.tool_is_carried("remote") and not view.hud.catalog_open and view._drag_id.is_empty() and view.observer.luna_eyes_open and not view._underside_figure_active and not view._selected_pocket()

func _available(body: Body,art: Sprite2D)->bool:
	if not is_instance_valid(body) or body.stowed or body.is_carried() or body._rider!=null or not body.is_visible_in_tree() or body.has_meta(&"antimemetic_fixed") or (body!=view.actor and not view._body_reachable(body)):return false
	if not is_instance_valid(art) or not art.is_visible_in_tree() or art.self_modulate.a<=.001:return false
	if body.record.category in ["player","fox","turtle","emot"] and not body.get_parameter("alive"):return false
	if body.record.category=="emot" and not view.utility_artifacts.antimemetic.can_perceive(body):return false
	return not TargetPaint.kind(body,art).is_empty()

func _target_at(screen:Vector2,slop:=0.0)->Body:
	if not screen.is_finite() or not get_viewport().get_visible_rect().has_point(screen) or not view.hud.hit(screen).is_empty():return null
	var best:Body
	var nearest:=INF
	for id in view.entities.list_ids():
		var b:=view.entities.get_entity(id) as Body
		if not is_instance_valid(b):continue
		var art:Sprite2D=view._visual_for_target(id)
		if not _available(b,art):continue
		var bounds:=art.get_global_transform_with_canvas()*art.get_rect()
		if not bounds.grow(slop).has_point(screen):continue
		var distance:=bounds.get_center().distance_squared_to(screen)
		if distance<nearest:
			nearest=distance
			best=b
	return best

func preview_target(point:Vector2)->Body:
	return _target_at(point) if _can_use() and not is_instance_valid(fx) else null

# Retained compatibility entry points; both dispatch to the real target.
func preview_fox(point:Vector2)->Body:return preview_target(point)
func open_fox(point:Vector2)->bool:return open_target(point)

func _free_aim(p:Vector2)->bool:
	if not _can_use() or view.hud.bag_open or is_instance_valid(fx) or is_instance_valid(pending_spawn) or not p.is_finite() or not get_viewport().get_visible_rect().has_point(p) or not view.hud.hit(p).is_empty() or is_instance_valid(_target_at(p,FREE_AIM_SLOP)):return false
	var at:=_location(p)
	var height:float=view.actor.motion.elevation
	return view._can_drop_at(view.actor,at,height) and not view._spawn_is_occupied(at,height)

func busy()->bool:
	return is_instance_valid(fx) or is_instance_valid(pending_spawn) or has_focus_mode()

func tick(_dt:float)->void:
	discover_props()
	for id in painted_hues.keys():
		var b:=view.entities.get_entity(id) as Body
		if not is_instance_valid(b):
			painted_hues.erase(id)
			_painted_art.erase(id)
			continue
		var art:Sprite2D=view._visual_for_target(id)
		if is_instance_valid(art) and int(_painted_art.get(id,0))!=art.get_instance_id():
			if TargetPaint.apply(b,art,float(painted_hues[id])):_painted_art[id]=art.get_instance_id()

func route(event:InputEvent)->bool:
	var key:Key=KEY_NONE
	if event is InputEventKey and not event.echo:key=view._event_key(event)
	if has_focus_mode():
		if key==KEY_ESCAPE and event.pressed:
			cancel()
			get_viewport().set_input_as_handled()
		elif mode=="place":
			var point:=view._aim_pointer as Vector2
			if event is InputEventMouseMotion:_update_ghost(event.position)
			elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:place_at(event.position)
			elif key in [KEY_ENTER,KEY_KP_ENTER] and event.pressed and point.is_finite():place_at(point)
			get_viewport().set_input_as_handled()
		return true
	if not _can_use() or not event is InputEventKey or not event.pressed or event.echo:return false
	var pointer:Vector2=view._aim_pointer
	if not pointer.is_finite():pointer=get_viewport().get_mouse_position()
	match key:
		KEY_ENTER,KEY_KP_ENTER:
			open_spawn()
		Controls.TOOL:
			var target:=preview_target(pointer)
			if is_instance_valid(target):randomize_target(target)
			elif _free_aim(pointer):randomize_target(view.actor)
		_:
			return false
	get_viewport().set_input_as_handled()
	return true

func _baseline(body:Body,art:Sprite2D)->float:
	if painted_hues.has(body.entity_id):return float(painted_hues[body.entity_id])
	if art is Visual:
		if art.coat_palette==&"original":return -1.0
		if body.record.category=="fox":
			if art.coat_palette==&"glacier":return .6
			var palette:=String(art.coat_palette)
			if palette.begins_with("remote_") and palette.trim_prefix("remote_").is_valid_int():return clampf(float(palette.trim_prefix("remote_"))/10.0,0.0,1.0)
			if body==view._fox:return fox_hue
		if body.record.category=="turtle":
			var index:=TurtleCoat.SPECTRUM.find(art.coat_palette)
			if index>=0:return float(index)/10.0
	return -1.0

func open_target(point:Vector2)->bool:
	var body:=preview_target(point)
	if not is_instance_valid(body):return false
	var art:Sprite2D=view._visual_for_target(body.entity_id)
	if not view.pause_world.begin(Pause.EDITOR,view.layer,view.actor):return false
	if not TargetPaint.prepare(body,art):
		view.pause_world.finish()
		return false
	view.fire.cancel_windup()
	view.face_tool_target(body.position)
	mode="appearance"
	_target_body=body
	_target_art=art
	view.set_hack_backdrop(true,false)
	var paint_kind:=TargetPaint.kind(body,art)
	var baseline:=_baseline(body,art)
	var preview:Texture2D=art.cels[0] if art is Visual else art.texture
	var mask:Texture2D=art.coat_masks[0] if art is Visual else null
	fx=Paint.new()
	fx.recolor=true
	fx.hold_editor(EDITOR_ROSES)
	fx.bind_sprite(art)
	art.add_child(fx)
	var preview_phase:float=art.material.get_shader_parameter(&"phase") if paint_kind=="emot" else 0.0
	ui.open_editor(body.record.display_name,preview,mask,baseline,paint_kind,preview_phase)
	ui.place_beside(point)
	return true

func _apply_target(hue:float)->void:
	if mode!="appearance" or not is_instance_valid(fx):return
	if not is_instance_valid(_target_body) or not is_instance_valid(_target_art) or is_equal_approx(hue,_baseline(_target_body,_target_art)):
		cancel()
		return
	fx.painted.connect(_commit.bind(_target_body,_target_art,hue),CONNECT_ONE_SHOT)
	mode=""
	_target_body=null
	_target_art=null
	ui.hide()
	view.set_hack_backdrop(false)
	view.pause_world.finish()
	fx.release_editor()

func _apply_fox(hue:float)->void:_apply_target(hue)

func _commit(body:Body,art:Sprite2D,hue:float,corrupted:=false)->void:
	# The actual body and its actual sprite must survive until the impact.
	if not is_instance_valid(body) or not is_instance_valid(art) or view.entities.get_entity(body.entity_id)!=body or view._visual_for_target(body.entity_id)!=art:return
	if apply_color(body,hue) and corrupted:
		ColorStates.apply_rift_rainbow(view,body,"RIFT_REMOTE")

func apply_color(body:Body,hue:float)->bool:
	if not is_instance_valid(body) or view.entities.get_entity(body.entity_id)!=body:return false
	var art:Sprite2D=view._visual_for_target(body.entity_id)
	if not TargetPaint.apply(body,art,hue):return false
	if hue<0.0:
		painted_hues.erase(body.entity_id)
		_painted_art.erase(body.entity_id)
	else:
		painted_hues[body.entity_id]=hue
		_painted_art[body.entity_id]=art.get_instance_id()
	if body==view._fox:fox_hue=hue
	return true

func randomize_target(body:Body)->bool:
	if not _can_use() or not is_instance_valid(body) or is_instance_valid(fx):return false
	var art:Sprite2D=view._visual_for_target(body.entity_id)
	if not _available(body,art) or not TargetPaint.prepare(body,art):return false
	var used:=_random_paint(body,art)
	if used:
		view.face_tool_target(body.position)
		view.show_tool_use_pose("remote")
	return used

func corrupted_ground_color(body:Body,source:Dictionary)->bool:
	if source.get("id")!="remote" or not view.rift.source_live(source) or not mode.is_empty() or is_instance_valid(fx) or not is_instance_valid(body):return false
	if body.stowed or body.is_attached() or body.has_passenger() or not view.rift.ground_line(source,body.position,body.motion.elevation):return false
	if body.record.category in ["fox","turtle","cat","emot"] and not body.get_parameter("alive"):return false
	var art:Sprite2D=view._visual_for_target(body.entity_id)
	if not is_instance_valid(art) or not art.is_visible_in_tree() or not TargetPaint.prepare(body,art):return false
	return _random_paint(body,art,true)

func _random_paint(body:Body,art:Sprite2D,corrupted:=false)->bool:
	var prior:=_baseline(body,art)
	var hue:=rng.randf()
	if prior>=0 and minf(absf(hue-prior),1.0-absf(hue-prior))<.07:hue=fposmod(hue+.17,1.0)
	fx=Paint.new()
	fx.recolor=true
	fx.bind_sprite(art)
	fx.painted.connect(_commit.bind(body,art,hue,corrupted),CONNECT_ONE_SHOT)
	art.add_child(fx)
	return true

func randomize_fox()->bool:return randomize_target(preview_target(view._aim_pointer))

func open_spawn()->bool:
	if not _can_use() or is_instance_valid(fx) or is_instance_valid(pending_spawn) or not mode.is_empty():return false
	# The menu is independent of cursor position. Only the subsequent physical
	# placement validates reach, occupancy and geometry.
	view.fire.cancel_windup()
	view.apply_player_input(Vector2.ZERO)
	discover_props()
	mode="spawner"
	ui.open_spawner(unlocked_props())
	return true

func paint_snapshot()->Dictionary:
	var saved:Dictionary={}
	for id in painted_hues:
		if is_instance_valid(view.entities.get_entity(id)):saved[id]=painted_hues[id]
	return saved

func restore_paint(values:Dictionary)->bool:
	# The original hero survives an in-place historical restore. Clear a
	# newer dye before restoring an older snapshot without its color.
	for id in view.entities.list_ids():
		var body:=view.entities.get_entity(id) as Body
		if is_instance_valid(body) and body.record.category=="player" and not values.has(id):
			TargetPaint.apply(body,view._visual_for_target(id),-1.0)
	painted_hues.clear()
	_painted_art.clear()
	for id in values:
		var body:=view.entities.get_entity(id) as Body
		if not is_instance_valid(body):return false
		var art:Sprite2D=view._visual_for_target(id)
		if not is_instance_valid(art) or not TargetPaint.apply(body,art,float(values[id])):return false
		painted_hues[id]=float(values[id])
		_painted_art[id]=art.get_instance_id()
	return true

func copy_paint(source:Body,copy:Body)->void:
	if not painted_hues.has(source.entity_id):return
	var art:Sprite2D=view._visual_for_target(copy.entity_id)
	var hue:=float(painted_hues[source.entity_id])
	if is_instance_valid(art) and TargetPaint.apply(copy,art,hue):
		painted_hues[copy.entity_id]=hue
		_painted_art[copy.entity_id]=art.get_instance_id()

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
	var printed:=_start_print(item,point,height)
	if printed:view.show_tool_use_pose("remote")
	return printed

func corrupted_ground_print(item:String,point:Vector2,source:Dictionary,scale_factor:=1.0)->bool:
	if source.get("id")!="remote" or not view.rift.source_live(source) or not _can_print(item) or created>=MAX_CREATED or not mode.is_empty() or is_instance_valid(fx) or is_instance_valid(pending_spawn):return false
	if not view.rift.ground_drop_safe(source,point,source.height):return false
	return _start_print(item,point,source.height,source.duplicate(true),clampf(scale_factor,.7,1.8))

func _start_print(item:String,point:Vector2,height:float,source:Dictionary={},scale_factor:=1.0)->bool:
	var proxy := Sprite2D.new()
	proxy.texture = _print_art(item)
	proxy.self_modulate.a = 0.0
	proxy.scale = Vector2.ONE * _prop_art_scale(proxy.texture)*scale_factor
	view.layer.add_child(proxy)
	proxy.position = point-Vector2(0,height) + PROP_ART_OFFSET
	var rain := Paint.new()
	rain.bind_sprite(proxy)
	rain.painted.connect(_spawn_print.bind(item,point,height,source,scale_factor),CONNECT_ONE_SHOT)
	rain.tree_exited.connect(proxy.queue_free,CONNECT_DEFERRED | CONNECT_ONE_SHOT)
	proxy.add_child(rain)
	pending_spawn = proxy
	return true

# Same print transaction without opening or impersonating the modal UI.
# The Rift chooses an already learned item and a physically legal screen point.
func corrupted_print(item:String,screen:Vector2)->bool:
	if not _can_use() or not mode.is_empty() or is_instance_valid(fx) or not _can_print(item) or not screen.is_finite() or not get_viewport().get_visible_rect().has_point(screen):return false
	if not _placement_ok(screen,_location(screen),float(view.actor.motion.elevation)):return false
	draft_item=item
	mode="place"
	if place_at(screen):return true
	mode=""
	draft_item=""
	return false


func _spawn_print(item: String,point: Vector2,height: float,source:Dictionary={},scale_factor:=1.0) -> void:
	if not source.is_empty() and (not view.rift.source_live(source) or not view.rift.ground_drop_safe(source,point,height)):return
	if not _can_print(item) or created >= MAX_CREATED or view._spawn_is_occupied(point,height) 			or not view.actor.motion._has_support(point,height,view._decks,true):
		return
	var item_key := "DONUT" if item == "DONUT" else "VIAL"
	var id := "REMOTE_%s_%d" % [item_key,created+1]
	var body:Body=view.create_meadow_consumable(id,item,point,height)
	if is_instance_valid(body):
		created += 1
		if not source.is_empty():
			var size:float=float(body.get_parameter("size"))*clampf(scale_factor,.7,1.8)
			if body.can_set_size(size):body.set_parameter("size",size)
			view.rift.affected_body(id)


func cancel() -> void:
	_target_body=null
	_target_art=null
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
