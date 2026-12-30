extends CanvasLayer
## Boundary between the original Meadows F6 CanvasItem UI and the 3D world.
## No 2D entity runtime is created: only the projected read model is supplied.
signal tool_selected(tool_id: String)
signal spell_selected(spell_id: int)
signal hack_commit(entity_id: String, changes: Dictionary)
signal hack_copy(entity_id: String)
signal hack_delete(entity_id: String)
signal remote_action(action: String, payload: Dictionary)
signal compass_changed(index: int)
signal hud_action(action: String)
const Hud = preload("res://ui/meadows_slice/meadow_hud.gd")
const Editor = preload("res://ui/meadows_slice/meadow_editor.gd")
const Remote = preload("res://ui/meadows_slice/meadow_remote_panel.gd")
const Magic = preload("res://scripts/skeleton/wand_magic_2d.gd")
const LevelID = "MEADOWS"
const SUPPORTED_SPELLS = [0,1,2,3,11,12]
const TOOLS: Array[String] = ["wand","remote","gravity-gun","compass","tamagotchi"]
const TOOL_DRAG_HOLD = 0.4

class MapActor extends Node2D:
	var location_id = "MEADOWS"
class ProjectionReadModel extends RefCounted:
	var carried = true
class Spatial extends RefCounted:
	var regions: Dictionary = {}
class PassiveMapDrag extends RefCounted:
	var dragging = false
	var big = false
	var pointer_foot = Vector2.ZERO
	func cancel() -> void: dragging = false
class BlindPassages extends RefCounted:
	var active = false
	func dark() -> bool: return active
class Recovery extends RefCounted:
	func warning() -> bool: return false
class RiftReadModel extends RefCounted:
	func hud_key(id: String) -> String: return "T:" + id
class UnavailablePortals extends RefCounted:
	func _aim_active() -> bool: return false
class StampReadModel extends RefCounted:
	func draw_self_status(_hud: CanvasItem) -> void: pass
class CapsuleReadModel extends RefCounted:
	var captured = false
	func occupied() -> bool: return captured
class UtilityReadModel extends Node:
	var camera_locked = false
	var camera_change = 0.0
	var portals = UnavailablePortals.new()
	var reality_stamp = StampReadModel.new()
	var gravity_index = 0
	var compass_dragging = false
	var capsule = CapsuleReadModel.new()
	var tool_colors = preload("res://scripts/meadows/meadow_tool_colors.gd").new()

var tool_showcase_enabled = true
var actor := MapActor.new()
var projection := ProjectionReadModel.new()
var spatial := Spatial.new()
var map_drag := PassiveMapDrag.new()
var blind_passages := BlindPassages.new()
var script_recovery := Recovery.new()
var utility_artifacts := UtilityReadModel.new()
var rift := RiftReadModel.new()
var magic := Magic.new(true)
var diary: Node = null # Diary content not installed in the 3D experiment.
var bag_traveler: Node = null
var _tool_press_age = -1.0
var _consume_offer: Dictionary = {}
var _hud_contact_previews: Array[String] = []
var _hud_contact_phase = 0.0
var _values: Array = [100.0,100.0,100.0]
var _maximum: Array = [100.0,100.0,100.0]
var _minute = 720
var _screen_point = Vector2.ZERO
var _map_marks: Dictionary = {}
var _creature_marks: Array = []
var _last_tool = "wand"
var _last_spell = 0
var _remote_entity = ""
var hud: Control
var editor: Control
var remote: Control
var _owns_click = false

func _ready() -> void:
	layer = 5
	add_child(actor)
	add_child(utility_artifacts)
	actor.position = Hud.MAP_FIELD.get_center()
	_screen_point = get_viewport().get_visible_rect().size * .5
	hud = Hud.new()
	add_child(hud)
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.available_tools.assign(TOOLS)
	hud.favorites.assign(["wand","remote","gravity-gun","compass","tamagotchi","","",""])
	hud.items.assign(["","","","","",""])
	hud.setup(self)
	editor = Editor.new()
	add_child(editor)
	editor.submitted.connect(func(id: String, changes: Dictionary): hack_commit.emit(id,changes))
	editor.dismissed.connect(close_hack)
	editor.copy_requested.connect(func(id: String): hack_copy.emit(id))
	editor.delete_requested.connect(func(id: String): hack_delete.emit(id))
	editor.hide()
	remote = Remote.new()
	add_child(remote)
	remote.canceled.connect(close_remote)
	remote.appearance_applied.connect(func(hue: float):
		remote_action.emit("appearance_applied",{"entity_id":_remote_entity,"hue":hue})
		close_remote())
	remote.spawn_selected.connect(func(id: String):
		if not id.is_empty(): remote_action.emit("spawn_selected",{"id":id})
		close_remote())

func _process(dt: float) -> void:
	if not is_instance_valid(hud): return
	hud.update_pointer_feedback(get_viewport().get_mouse_position(),not is_modal_open(),dt)
	hud.refresh_map_player()
	hud.queue_redraw()
	_sync_selection()

func _sync_selection() -> void:
	var tool: String = hud.active_tool()
	if tool != _last_tool:
		_last_tool = tool
		tool_selected.emit(tool)
	if magic.selected != _last_spell:
		_last_spell = magic.selected
		spell_selected.emit(magic.selected)

func set_status(values: Array, maxima: Array) -> void:
	if values.size()==3 and maxima.size()==3:
		_values=values.duplicate()
		_maximum=maxima.duplicate()
func set_position_marker(screen_point: Vector2, uv: Vector2, markers: Dictionary = {}) -> void:
	_screen_point=screen_point
	actor.position=Hud.MAP_FIELD.position+uv.clamp(Vector2.ZERO,Vector2.ONE)*Hud.MAP_FIELD.size
	_map_marks.clear()
	for id in markers:
		var mark=markers[id]
		if mark is Vector2:
			_map_marks[id]=Hud.MAP_FIELD.position+mark.clamp(Vector2.ZERO,Vector2.ONE)*Hud.MAP_FIELD.size
		elif mark is Dictionary:
			_map_marks[id]={"kind":mark.get("kind",id),"position":Hud.MAP_FIELD.position+(mark.get("position",Vector2.ZERO) as Vector2).clamp(Vector2.ZERO,Vector2.ONE)*Hud.MAP_FIELD.size}
func set_creature_health(marks: Array) -> void: _creature_marks=marks
func set_time(minutes: int) -> void: _minute=posmod(minutes,1440)
func set_spell_slots(slots: Array) -> void:
	if slots.size()==4 and slots.all(func(id): return id in SUPPORTED_SPELLS or id==-1):
		magic.loadouts[magic.retained]["slots"]=slots.duplicate()
		if not slots.has(magic.selected): magic.select(0)
		_last_spell=magic.selected
func set_spell(spell_id: int) -> void:
	if not spell_id in SUPPORTED_SPELLS: return
	if not magic.slots.has(spell_id):
		# A world shortcut may equip a supported extra spell in the last slot.
		var slot:=magic.slots.find(-1)
		magic.slots[3 if slot<0 else slot]=spell_id
	magic.select_spell(spell_id)
	_last_spell=magic.selected
func set_spell_cooldown(spell_id: int, cooldown: float) -> void:
	if spell_id>=0 and spell_id<magic.cooldowns.size(): magic.cooldowns[spell_id]=cooldown
func select_tool(tool_id: String) -> void:
	if is_instance_valid(hud) and hud.activate_tool(tool_id):
		_last_tool=tool_id
func set_gravity_index(index: int) -> void: utility_artifacts.gravity_index=clampi(index,0,5)
func set_ball_occupied(occupied: bool) -> void: utility_artifacts.capsule.captured=occupied
func set_eyes_closed(closed: bool) -> void:
	blind_passages.active=closed
	hud.set_blind_map_hidden(closed)
func show_hack(entity_id: String, spec: Dictionary, near: Vector2) -> void:
	close_remote()
	editor.open_target(entity_id,spec,near,get_viewport().get_visible_rect().size)
	if editor.visible: editor.place_near(near,get_viewport().get_visible_rect().size)
func close_hack() -> void:
	if is_instance_valid(editor): editor.hide()
func show_remote(entity_id: String, title: String, art: Texture2D=null, mask: Texture2D=null, baseline_hue: float=-1.0) -> void:
	close_hack()
	_remote_entity=entity_id
	if art==null: art=preload("res://assets/meadows_slice/characters/fox/fox-0.webp")
	if mask==null: mask=preload("res://assets/meadows_slice/characters/fox/coat-mask-0.png")
	remote.open_editor(title,art,mask,baseline_hue)
	remote.place_beside(_screen_point)
func show_remote_spawner(entries: Array[Dictionary]) -> void:
	close_hack()
	_remote_entity=""
	remote.open_spawner(entries,false)

func close_remote() -> void:
	if is_instance_valid(remote): remote.hide()
func is_modal_open() -> bool:
	return is_instance_valid(hud) and (editor.visible or remote.visible or hud.map_large or hud.wheel_open or hud.catalog_open)
func is_pointer_over_ui(point: Vector2) -> bool:
	if not is_instance_valid(hud): return false
	if remote.visible or hud.map_large or hud.wheel_open or hud.catalog_open: return true
	if editor.visible and editor.get_global_rect().has_point(point): return true
	if hud.active_tool()=="compass" and _compass_rect().has_point(point): return true
	return not hud.hit(point).is_empty()
func _compass_rect() -> Rect2:
	var k:float=hud.vitals_scale(get_viewport().get_visible_rect().size)
	return Rect2(hud.tool_center()+(Hud.COMPASS_CENTER-Vector2(18,67))*k,Vector2(36,134)*k)
func _compass_pick(point: Vector2) -> void:
	var k:float=hud.vitals_scale(get_viewport().get_visible_rect().size)
	var y=(point-hud.tool_center()).y/k-Hud.COMPASS_CENTER.y
	var idx:=0
	var dist:=INF
	for i in Hud.COMPASS_MARKS.size():
		if absf(y-Hud.COMPASS_MARKS[i])<dist:
			dist=absf(y-Hud.COMPASS_MARKS[i]);idx=i
	if idx!=utility_artifacts.gravity_index:
		set_gravity_index(idx)
		compass_changed.emit(idx)
func _input(event: InputEvent) -> void:
	if not is_instance_valid(hud): return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_ESCAPE and is_modal_open():
			if editor.visible: close_hack()
			elif remote.visible: close_remote()
			elif hud.catalog_open: hud.catalog_open=false
			elif hud.wheel_open: hud.wheel_open=false;hud.cancel_wheel_press()
			elif hud.map_large: hud.toggle_world_map()
			get_viewport().set_input_as_handled()
		elif event.keycode==KEY_TAB and not editor.visible and not remote.visible and not hud.map_large:
			hud.wheel_open=not hud.wheel_open;hud.cancel_wheel_press()
			get_viewport().set_input_as_handled()
		elif event.keycode==KEY_M and not editor.visible and not remote.visible:
			hud.toggle_world_map();get_viewport().set_input_as_handled()
	if event is InputEventMouseMotion and utility_artifacts.compass_dragging:
		_compass_pick(event.position);get_viewport().set_input_as_handled()
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if editor.visible or remote.visible: return
		if event.pressed:
			if hud.map_large:return
			if hud.catalog_open:
				_owns_click=true
				hud.catalog_button(event.position,true)
			elif hud.active_tool()=="compass" and not hud.wheel_open and _compass_rect().has_point(event.position):
				utility_artifacts.compass_dragging=true
				_owns_click=true
				_compass_pick(event.position)
			elif is_pointer_over_ui(event.position):
				var id: String=hud.hit(event.position)
				_owns_click=hud.mouse_down(event.position)
				if id in ["PORTRAIT","HEALTH","MANA","STAMINA","LUNA_DIARY","CLOCK"]: hud_action.emit(id)
			if _owns_click:
				_sync_selection()
				get_viewport().set_input_as_handled()
		elif _owns_click:
			utility_artifacts.compass_dragging=false
			if hud.catalog_open:hud.catalog_button(event.position,false)
			else:hud.mouse_up(event.position)
			_owns_click=false
			_sync_selection()
			get_viewport().set_input_as_handled()

# Original F6 owner read interface.
func tool_is_carried(id: String) -> bool: return TOOLS.has(id)
func active_character_key() -> String: return "LUNA"
func _selected_pocket() -> bool: return false
func clear_tool_use_pose() -> void: pass
func luna_screen() -> Vector2: return _screen_point
func map_points() -> Dictionary: return _map_marks
func _entity_location(_position: Vector2) -> String: return LevelID
func vitals() -> Array: return _values
func max_vitals() -> Array: return _maximum
func minute_of_day() -> int: return _minute
func creature_health_marks() -> Array: return _creature_marks
func pocket_fauna_texture(_id: String) -> Texture2D: return null
func pocket_portions(_id: String) -> int: return 0
func _pointer_for_action() -> Vector2: return get_viewport().get_mouse_position()
