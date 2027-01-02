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
const Menu = preload("res://ui/meadows_slice/meadow_menu.gd")
const Bestiary=preload("res://ui/meadows_slice/meadow_bestiary_panel.gd")
const LakeGeometry=preload("res://scripts/meadows/meadow_lake_geometry.gd")
const Remote = preload("res://ui/meadows_slice/meadow_remote_panel.gd")
const Magic = preload("res://scripts/skeleton/wand_magic_2d.gd")
const LevelID = "MEADOWS"
const SUPPORTED_SPELLS = [0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15]
const TOOLS: Array[String] = ["wand","remote","gravity-gun","compass","tamagotchi","prism","portal-gun","camera","laptop","hourglass","time-button","mia-lab","catalog","luna-door","tamagotchi-care","bestiary","stamp","flute","scanner"]
const TOOL_DRAG_HOLD = 0.4

class MapActor extends Node2D:
	var location_id = "MEADOWS"
class ProjectionReadModel extends RefCounted:
	var carried = true
class Spatial extends RefCounted:
	var regions: Dictionary = {}
class BlindPassages extends RefCounted:
	var active = false
	func dark() -> bool: return active
class Recovery extends RefCounted:
	func warning() -> bool: return false
class RiftReadModel extends RefCounted:
	func hud_key(id: String) -> String: return "T:" + id
class UnavailablePortals extends RefCounted:
	func _aim_active() -> bool: return false
	func pair_mask() -> int: return 0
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
	var compass_start = 0
	var hourglass_dragging = false
	var capsule = CapsuleReadModel.new()
	var tool_colors = preload("res://scripts/meadows/meadow_tool_colors.gd").new()

var tool_showcase_enabled = true
var actor := MapActor.new()
var projection := ProjectionReadModel.new()
var spatial := Spatial.new()
var map_drag := preload("res://mechanics/map_drag_3d.gd").new()
var blind_passages := BlindPassages.new()
var eyes_closed:=false
var script_recovery: Variant = Recovery.new()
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
var physical_drag=preload("res://tools3d/physical_drag_preview.gd").new()
var editor: Control
var remote: Control
var pause_menu:Control
var bestiary:Control
var scanner_panel:Control
var stamp_panel:Control
var notebook_panel:Control
var ori_catalog:Control
var tamagotchi_panel:Control
var _records:Array[Dictionary]=[]
var _preview_nodes:Dictionary={}
var _location_id:="MEADOWS"
var world_clock=null
var _portrait_cache:Dictionary={}
var _owns_click = false
var _hourglass_edge:=0
var _hourglass_start:=1.0
var _hourglass_start_superposition:=false
var _clock_pause:=false
var _clock_previous_process:=Node.PROCESS_MODE_INHERIT

func _ready() -> void:
	layer = 5
	map_drag.setup(self)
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
	add_child(physical_drag);physical_drag.hud=hud
	editor = Editor.new()
	add_child(editor)
	editor.submitted.connect(func(id: String, changes: Dictionary): hack_commit.emit(id,changes))
	editor.dismissed.connect(close_hack)
	editor.copy_requested.connect(func(id: String): hack_copy.emit(id))
	editor.delete_requested.connect(func(id: String): hack_delete.emit(id))
	editor.hide()
	bestiary=Bestiary.new()
	add_child(bestiary)
	bestiary.dismissed.connect(func():bestiary.hide())
	pause_menu=Menu.new()
	pause_menu.session_only=true
	add_child(pause_menu)
	pause_menu.resume_requested.connect(resume_game)
	pause_menu.exit_requested.connect(func():get_tree().quit())
	pause_menu.hide()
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
	if get_parent().player_outside:return
	if _clock_pause:
		if not clock_hack_open() or not get_parent().gameplay.clock_hack_valid():close_hack()
		return
	if utility_artifacts.compass_dragging and not _compass_allowed():_cancel_compass_drag()
	if utility_artifacts.hourglass_dragging and not _hourglass_allowed():_cancel_hourglass_drag(true)
	hud.update_pointer_feedback(get_viewport().get_mouse_position(),not is_modal_open(),dt)
	map_drag.tick()
	hud.refresh_map_player()
	var g:Node=get_parent().get("gameplay")
	if is_instance_valid(g) and is_instance_valid(g.pockets):g.pockets.update_offer()
	hud.queue_redraw()
	_sync_selection()

func _sync_selection() -> void:
	var tool: String = hud.active_tool()
	if tool != _last_tool:
		_cancel_compass_drag()
		_cancel_hourglass_drag(true)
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
	var bounds:Rect2=LakeGeometry.ART if _location_id in [LakeGeometry.ID,"DUPLICATION_LAKE"] else Hud.MAP_FIELD
	actor.position=bounds.position+uv.clamp(Vector2.ZERO,Vector2.ONE)*bounds.size
	_map_marks.clear()
	for id in markers:
		var mark=markers[id]
		if mark is Vector2:
			_map_marks[id]=bounds.position+mark.clamp(Vector2.ZERO,Vector2.ONE)*bounds.size
		elif mark is Dictionary:
			_map_marks[id]={"kind":mark.get("kind",id),"position":bounds.position+(mark.get("position",Vector2.ZERO) as Vector2).clamp(Vector2.ZERO,Vector2.ONE)*bounds.size}
func set_creature_health(marks: Array) -> void: _creature_marks=marks
func set_time(minutes: int) -> void: _minute=posmod(minutes,1440)
func set_wand_profile(config:Dictionary)->void:
	magic.loadouts[magic.retained]=config.duplicate(true)
	_last_spell=magic.selected
	hud.queue_redraw()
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
	if tool_id!="compass":_cancel_compass_drag()
	if is_instance_valid(hud) and hud.activate_tool(tool_id):
		_last_tool=tool_id
func set_location(id:String)->void:
	_location_id=id
	actor.location_id=id
func set_bestiary_records(records:Array[Dictionary])->void:_records=records.duplicate(true)
func open_bestiary()->void:
	if not tool_is_carried("bestiary"):return
	var rows:Array[Dictionary]=_records.duplicate(true)
	var world=get_parent()
	var mechanics=world.get("gameplay")
	if is_instance_valid(mechanics):
		var seen:Dictionary={}
		for row in rows:seen[row.get("id","")]=true
		for body in mechanics.foxes.values():
			if not is_instance_valid(body):continue
			var id:String=str(body.get("species")) if body.get("species")!=null else "fox"
			if seen.has(id):continue
			seen[id]=true
			var spec:Dictionary=body.target_schema()
			var portrait_path:="res://fauna/"+id+"-portrait.png"
			if ResourceLoader.exists(portrait_path):spec["portrait"]=_hybrid_portrait(body.portrait_key()).get("art")
			rows.append({"id":id,"label":spec.get("title","Существо"),"encountered":true,"portrait":spec.get("portrait"),"description":spec.get("subtitle",""),"traits":[]})
	if is_instance_valid(mechanics):mechanics.show_tool(world.player.global_position+world.girl.global_basis.z)
	close_hack();close_remote();bestiary.present(rows,false)
func open_pause()->void:
	if not is_instance_valid(pause_menu):return
	var mechanics:Node=get_parent().gameplay
	if is_instance_valid(mechanics) and is_instance_valid(mechanics.door_runtime) and mechanics.door_runtime.busy():get_viewport().set_input_as_handled();return
	if is_instance_valid(mechanics):
		mechanics.release_pull()
		if is_instance_valid(mechanics.eyes):mechanics.eyes.release(true)
	pause_menu.open_pause()
	get_tree().paused=true
func resume_game()->void:
	pause_menu.hide()
	get_tree().paused=false
func set_gravity_index(index: int) -> void: utility_artifacts.gravity_index=clampi(index,0,5)
func set_ball_occupied(occupied: bool) -> void: utility_artifacts.capsule.captured=occupied
func set_eyes_closed(closed: bool) -> void:
	# Ordinary negative keeps original HUD/map geometry. Full darkness
	# and map exclusion are reserved for the authored blind trial only.
	eyes_closed=closed
func set_blind_trial_dark(dark:bool)->void:
	blind_passages.active=dark
	hud.set_blind_map_hidden(dark)
func _hud_editor_avoid()->Array[Rect2]:
	var view:Vector2=get_viewport().get_visible_rect().size
	var k:float=hud.vitals_scale(view)
	# F6 placement obstacles, using the actual live projected controls.
	var vitals:Rect2=hud.hack_contact_rect("PORTRAIT")
	for id:String in ["HEALTH","MANA","STAMINA"]:vitals=vitals.merge(hud.hack_contact_rect(id))
	var avoid:Array[Rect2]=[
		vitals.grow(4.),
		hud.hack_contact_rect("BACKPACK").grow(4.),
		Rect2(view-Vector2(278,155)*k,Vector2(278,155)*k),
		hud.map_rect().merge(hud.clock_rect()),hud.diary_rect().grow(4.*k)
	]
	var g:Node=get_parent().get("gameplay")
	if is_instance_valid(g) and is_instance_valid(g.self_hack):
		var player_rect:Rect2=g.self_hack.bounds()
		if player_rect.has_area():avoid.append(player_rect)
	if hud.bag_open:
		for i:int in hud.items.size():avoid.append(hud.slot_visual_rect(i))
	return avoid
func show_hack(entity_id: String, spec: Dictionary, near: Vector2) -> void:
	close_remote()
	editor.open_target(entity_id,spec,near,get_viewport().get_visible_rect().size)
	if editor.visible:
		var contact:Rect2=hud.hack_contact_rect(entity_id)
		var game:Node=get_parent().gameplay
		var art:Rect2=Rect2()
		if is_instance_valid(game) and "direct_hack" in game and is_instance_valid(game.direct_hack):
			var body:Node3D=game.direct_hack.feedback._resolve(entity_id)
			art=game.direct_hack.feedback.projected_body_bounds(body)
		if contact.has_area() and entity_id!="GAME_FRAME":editor.place_around(contact,get_viewport().get_visible_rect().size,_hud_editor_avoid())
		elif art.has_area():editor.place_around(art.grow(13.),get_viewport().get_visible_rect().size,_hud_editor_avoid())
		else:editor.place_near(near,get_viewport().get_visible_rect().size)
		if is_instance_valid(game) and "direct_hack" in game and is_instance_valid(game.direct_hack):game.direct_hack.begin_editor_feedback(entity_id)
		if (entity_id in ["LUNA","CLOCK","PLAYER_CURSOR","VITALS","HEALTH","MANA","STAMINA","MINIMAP","BACKPACK","PORTRAIT","GAME_FRAME"] or entity_id.begins_with("ITEM_")) and is_instance_valid(script_recovery):script_recovery.show_editor_access(entity_id)
# The clock owns only its own pause; normal editors and menu are unchanged.
func clock_hack_open()->bool:return _clock_pause and is_instance_valid(editor) and editor.visible and editor.id=="CLOCK"
func show_clock_hack(spec:Dictionary):
	if get_tree().paused:return
	show_hack("CLOCK",spec,hud.clock_rect().get_center())
	if not editor.visible:return
	_clock_previous_process=process_mode
	_clock_pause=true;process_mode=Node.PROCESS_MODE_ALWAYS;get_tree().paused=true
func close_hack() -> void:
	var game:Node=get_parent().get("gameplay")
	if is_instance_valid(game) and "direct_hack" in game and is_instance_valid(game.direct_hack):game.direct_hack.end_editor_feedback()
	if is_instance_valid(editor) and editor.visible and (editor.id in ["LUNA","CLOCK","PLAYER_CURSOR","VITALS","HEALTH","MANA","STAMINA","MINIMAP","BACKPACK","PORTRAIT","GAME_FRAME"] or String(editor.id).begins_with("ITEM_") or (is_instance_valid(game) and game.direct_hack.lease.get("visual","")=="WAND_SLOT")) and is_instance_valid(script_recovery):script_recovery.close_editor_access()
	if is_instance_valid(editor): editor.hide()
	if _clock_pause:
		_clock_pause=false;_owns_click=false;process_mode=_clock_previous_process;get_tree().paused=false
func _exit_tree():
	if _clock_pause and get_tree()!=null:get_tree().paused=false
func show_remote(entity_id: String, title: String, art: Texture2D=null, mask: Texture2D=null, baseline_hue: float=-1.0,paint_kind: String="fox") -> void:
	close_hack()
	_remote_entity=entity_id
	# Native 3D portraits and masks are exact model renders, not substitutes
	# using the wrong species. Legacy fox art remains only as fallback.
	if paint_kind in ["fox","turtle","axolotl","cat"]:
		var key:=paint_kind
		var game:Node=get_parent().get("gameplay")
		if paint_kind=="cat" and is_instance_valid(game) and game.foxes.has(entity_id):
			key=game.foxes[entity_id].portrait_key()
		var native:=_hybrid_portrait(key)
		if native.has("art"):
			art=native.art;mask=native.mask
			paint_kind="hybrid_"+paint_kind
	if art==null: art=preload("res://assets/meadows_slice/characters/fox/fox-0.webp")
	if mask==null: mask=preload("res://assets/meadows_slice/characters/fox/coat-mask-0.png")
	remote.open_editor(title,art,mask,baseline_hue,paint_kind)
	remote.place_beside(_screen_point)
func show_remote_spawner(entries: Array[Dictionary]) -> void:
	close_hack()
	_remote_entity=""
	remote.open_spawner(entries)

func close_remote() -> void:
	if is_instance_valid(remote): remote.hide()
func is_modal_open(ignore_wheel:=false) -> bool:
	var mechanics:Node=get_parent().gameplay
	if is_instance_valid(mechanics) and is_instance_valid(mechanics.alchemy) and mechanics.alchemy.active():return true
	if is_instance_valid(tamagotchi_panel) and tamagotchi_panel.visible:return true
	return is_instance_valid(hud) and (editor.visible or remote.visible or pause_menu.visible or bestiary.visible or (is_instance_valid(scanner_panel) and scanner_panel.visible) or (is_instance_valid(stamp_panel) and stamp_panel.visible) or (is_instance_valid(ori_catalog) and ori_catalog.visible) or (is_instance_valid(notebook_panel) and notebook_panel.visible) or hud.map_large or (hud.wheel_open and not ignore_wheel) or hud.catalog_open)
func is_pointer_over_ui(point: Vector2) -> bool:
	if not is_instance_valid(hud): return false
	var mechanics:Node=get_parent().gameplay
	if is_instance_valid(mechanics) and is_instance_valid(mechanics.alchemy) and mechanics.alchemy.active():return true
	if not hud.dragged_item.is_empty():return true
	if remote.visible or pause_menu.visible or bestiary.visible or (is_instance_valid(scanner_panel) and scanner_panel.visible) or (is_instance_valid(stamp_panel) and stamp_panel.visible) or (is_instance_valid(ori_catalog) and ori_catalog.visible) or (is_instance_valid(notebook_panel) and notebook_panel.visible) or hud.map_large or hud.wheel_open or hud.catalog_open: return true
	if editor.visible and editor.get_global_rect().has_point(point): return true
	if utility_artifacts.compass_dragging or (_compass_allowed() and _compass_rect().has_point(point)): return true
	if _hourglass_allowed() and hud.hourglass_arc_hit(point):return true
	return not hud.hit(point).is_empty()
func _compass_rect() -> Rect2:
	var k:float=hud.compass_scale()
	return Rect2(hud.tool_center()+(Hud.COMPASS_CENTER-Vector2(18,66))*k,Vector2(36,132)*k)

func _compass_allowed()->bool:
	return is_instance_valid(hud) and hud.active_tool()=="compass" and tool_is_carried("compass") and not _selected_pocket() and not is_modal_open() and not get_tree().paused and not hud.surveying

func _compass_pick(point: Vector2) -> void:
	var y:float=(point-hud.tool_center()).y/hud.compass_scale()-Hud.COMPASS_CENTER.y
	# Copy exact F6 thresholds: extremes only after crossing the end
	# marks, not when merely halfway to them from ordinary strength.
	var idx:=4 if y<-56. else 5 if y>56. else 2 if y<-30. else 1 if y<-10. else 3 if y>20. else 0
	if idx!=utility_artifacts.gravity_index:
		set_gravity_index(idx)
		compass_changed.emit(idx)

func _cancel_compass_drag()->void:
	if not utility_artifacts.compass_dragging:return
	utility_artifacts.compass_dragging=false
	_owns_click=false
	var old:int=utility_artifacts.compass_start
	if old!=utility_artifacts.gravity_index:
		set_gravity_index(old)
		compass_changed.emit(old)

func _route_compass(event:InputEvent)->bool:
	if not _compass_allowed():
		_cancel_compass_drag()
		return false
	if utility_artifacts.compass_dragging:
		if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
			_cancel_compass_drag()
			return true
		if event is InputEventMouseMotion and not (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
			_cancel_compass_drag()
			return false
		if event is InputEventMouseButton:
			if event.button_index!=MOUSE_BUTTON_LEFT:return true
			if event.canceled:
				_cancel_compass_drag()
				return true
			if not event.pressed:
				_compass_pick(event.position)
				utility_artifacts.compass_dragging=false
				_owns_click=false
				return true
		if event is InputEventMouseMotion:
			_compass_pick(event.position)
			return true
		return event is InputEventMouseButton
	if not (event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and _compass_rect().has_point(event.position)):return false
	utility_artifacts.compass_start=utility_artifacts.gravity_index
	utility_artifacts.compass_dragging=true
	_owns_click=true
	var mechanics:Node=get_parent().gameplay
	if is_instance_valid(mechanics):
		mechanics.click_goal=Vector3.INF
		mechanics.click_run=false
		mechanics.cancel_pointer()
	_compass_pick(event.position)
	return true

func _hourglass_allowed()->bool:
	return world_clock!=null and is_instance_valid(hud) and hud.hourglass_arc_visible() and tool_is_carried("hourglass") and not _selected_pocket() and not is_modal_open() and not get_tree().paused and not hud.surveying

func _hourglass_pick(point:Vector2,allow_secret:=true):
	var fraction:float=hud.hourglass_arc_fraction(point)
	var overshoot:int=hud.hourglass_overpull(point)
	# Exact F6 capture -> ordinary endpoint -> deliberate elastic overpull.
	if overshoot!=0 and _hourglass_edge==overshoot and allow_secret:
		if overshoot<0:world_clock.set_pace_scale(0.)
		else:world_clock.enter_superposition()
	elif overshoot==0 or hud.hourglass_secret_side()!=overshoot:
		var value:=Hud.RadialValue.speed_from_fraction(fraction,world_clock.MAX_PACE_SCALE)
		world_clock.set_pace_scale(roundf(value*100.)/100.)
		if overshoot==0:_hourglass_edge=-1 if fraction<=.025 else (1 if fraction>=.975 else 0)
	hud.queue_redraw()

func _cancel_hourglass_drag(rollback:bool):
	if not utility_artifacts.hourglass_dragging:return
	if rollback:
		if _hourglass_start_superposition:world_clock.enter_superposition()
		else:world_clock.set_pace_scale(_hourglass_start)
	utility_artifacts.hourglass_dragging=false
	_hourglass_edge=0
	if is_instance_valid(hud):hud.queue_redraw()

func _route_hourglass(event:InputEvent)->bool:
	if utility_artifacts.hourglass_dragging:
		if not _hourglass_allowed():
			_cancel_hourglass_drag(true)
			# Consume the original release even if a modal/tool interrupted it.
			if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:return true
			return false
		if event is InputEventMouseMotion:
			if not event.button_mask&MOUSE_BUTTON_MASK_LEFT:_cancel_hourglass_drag(true)
			else:_hourglass_pick(event.position)
			return true
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			if not event.pressed:
				if not event.canceled:_hourglass_pick(event.position)
				_cancel_hourglass_drag(event.canceled)
			return true
		if event is InputEventKey and event.pressed and not event.echo:
			if event.keycode==KEY_ESCAPE:
				_cancel_hourglass_drag(true);return true
			if event.keycode in [KEY_TAB,KEY_M]:_cancel_hourglass_drag(true)
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and _hourglass_allowed() and hud.hourglass_arc_hit(event.position):
		_hourglass_start=world_clock.scale();_hourglass_start_superposition=world_clock.superposition_active()
		utility_artifacts.hourglass_dragging=true
		_hourglass_edge=hud.hourglass_secret_side()
		var mechanics:Node=get_parent().gameplay
		if is_instance_valid(mechanics):
			mechanics.click_goal=Vector3.INF;mechanics.click_run=false
			mechanics.cancel_pointer()
		_hourglass_pick(event.position,false)
		return true
	return false

func _notification(what:int):
	if what==NOTIFICATION_WM_WINDOW_FOCUS_OUT and is_instance_valid(hud):
		_cancel_compass_drag()
		_cancel_hourglass_drag(true)

func _input(event: InputEvent) -> void:
	var service:Node=get_parent().temporal_realm
	if is_instance_valid(service) and service.busy() and service.route_input(event):get_viewport().set_input_as_handled();return
	var forward_game:Node=get_parent().gameplay
	if is_instance_valid(forward_game) and is_instance_valid(forward_game.luna_nap) and forward_game.luna_nap.route(event):get_viewport().set_input_as_handled();return
	if is_instance_valid(forward_game) and is_instance_valid(forward_game.time_forward) and forward_game.time_forward.active():get_viewport().set_input_as_handled();return
	if not is_instance_valid(hud): return
	if is_instance_valid(forward_game) and is_instance_valid(forward_game.remote_printer) and forward_game.remote_printer.route(event):get_viewport().set_input_as_handled();return
	if _clock_pause:
		if event is InputEventMouseButton and not event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
			get_parent().gameplay.direct_hack.route_hud(event)
		if event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
			close_hack();get_viewport().set_input_as_handled()
		elif event is InputEventMouse and not editor.get_global_rect().has_point(event.position):
			get_viewport().set_input_as_handled()
		return
	if (is_instance_valid(scanner_panel) and scanner_panel.visible) or (is_instance_valid(stamp_panel) and stamp_panel.visible) or (is_instance_valid(ori_catalog) and ori_catalog.visible) or (is_instance_valid(notebook_panel) and notebook_panel.visible):return
	if is_instance_valid(tamagotchi_panel) and tamagotchi_panel.visible:return
	var mechanics:Node=get_parent().gameplay
	if is_instance_valid(mechanics) and is_instance_valid(mechanics.alchemy) and mechanics.alchemy.active():return
	if map_drag.busy() and map_drag.route(event):get_viewport().set_input_as_handled();return
	if is_instance_valid(mechanics) and is_instance_valid(mechanics.direct_hack):
		if mechanics.direct_hack.mouse_down and mechanics.direct_hack.route_world(event):get_viewport().set_input_as_handled();return
		if mechanics.direct_hack.route_hud(event):get_viewport().set_input_as_handled();return
	if map_drag.route(event):get_viewport().set_input_as_handled();return
	if hud.map_large and (event is InputEventMouse or event is InputEventGesture):
		hud._world_map.route(event);get_viewport().set_input_as_handled();return
	# Both hands are physically occupied. Escape retains the normal pause;
	# other gameplay gestures bypass tool/food HUD and are routed by carry.
	if is_instance_valid(mechanics) and ((is_instance_valid(mechanics.hand_carry) and mechanics.hand_carry.busy()) or (is_instance_valid(mechanics.ride) and mechanics.ride.busy())):
		if event is InputEventMouseButton and is_pointer_over_ui(event.position):get_viewport().set_input_as_handled();return
		if not (event is InputEventKey and event.keycode==KEY_ESCAPE):return
	if is_instance_valid(mechanics) and is_instance_valid(mechanics.flute) and mechanics.flute.route(event):get_viewport().set_input_as_handled();return
	if is_instance_valid(mechanics) and is_instance_valid(mechanics.phantom_wand) and mechanics.phantom_wand.route(event):get_viewport().set_input_as_handled();return
	if is_instance_valid(mechanics) and is_instance_valid(mechanics.camera_runtime) and mechanics.camera_runtime.route_released_input(event):get_viewport().set_input_as_handled();return
	if is_instance_valid(mechanics) and is_instance_valid(mechanics.pockets) and mechanics.pockets.route(event):get_viewport().set_input_as_handled();return
	if is_instance_valid(mechanics) and is_instance_valid(mechanics.inventory) and mechanics.inventory.route(event):get_viewport().set_input_as_handled();return
	if _route_compass(event) or _route_hourglass(event):get_viewport().set_input_as_handled();return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_ESCAPE:
			if pause_menu.visible:return # Menu owns escape while tree is paused.
			if bestiary.visible:bestiary.hide()
			elif not is_modal_open() and hud.bag_open:hud.toggle_bag()
			elif not is_modal_open():open_pause()
			else:
				if editor.visible: close_hack()
				elif remote.visible: close_remote()
				elif hud.catalog_open: hud.catalog_open=false
				elif hud.wheel_open: hud.wheel_open=false;hud.cancel_wheel_press()
				elif hud.map_large: hud.toggle_world_map()
			get_viewport().set_input_as_handled()
		elif event.keycode in [KEY_E,KEY_ENTER] and not _selected_pocket() and hud.active_tool()=="bestiary" and tool_is_carried("bestiary") and not is_modal_open():
			var physical_pick:bool=event.keycode==KEY_E and is_instance_valid(mechanics.inventory) and not mechanics.inventory.pointed_tool(mechanics.mouse_pos).is_empty()
			if not physical_pick:open_bestiary();get_viewport().set_input_as_handled()
		elif event.keycode==KEY_I and not is_modal_open():
			hud.toggle_bag();get_viewport().set_input_as_handled()
		elif event.keycode==KEY_TAB and not editor.visible and not remote.visible and not hud.map_large and not bestiary.visible:
			hud.wheel_open=not hud.wheel_open;hud.cancel_wheel_press();hud.slot_selected=-1
			get_viewport().set_input_as_handled()
		elif event.keycode==KEY_M and not editor.visible and not remote.visible and not bestiary.visible:
			hud.toggle_world_map();get_viewport().set_input_as_handled()
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
		if editor.visible or remote.visible or bestiary.visible or pause_menu.visible: return
		if event.pressed:
			if hud.map_large:return
			if hud.catalog_open:
				_owns_click=true
				hud.catalog_button(event.position,true)
			elif is_pointer_over_ui(event.position):
				var id: String=hud.hit(event.position)
				_owns_click=hud.mouse_down(event.position)
				if id in ["PORTAL_SIZE_DEC","PORTAL_SIZE_INC","PORTAL_SIZE_DISPLAY"]:
					_owns_click=true
					if id!="PORTAL_SIZE_DISPLAY":hud_action.emit(id)
				elif id in ["PORTRAIT","HEALTH","MANA","STAMINA","LUNA_DIARY","CLOCK"]: hud_action.emit(id)
			if _owns_click:
				_sync_selection()
				get_viewport().set_input_as_handled()
		elif _owns_click:
			if hud.catalog_open:hud.catalog_button(event.position,false)
			else:hud.mouse_up(event.position)
			_owns_click=false
			_sync_selection()
			get_viewport().set_input_as_handled()

# Original F6 owner read interface.
func tool_is_carried(id: String) -> bool:
	var mechanics:Node=get_parent().get("gameplay")
	return mechanics.tool_is_carried(id) if is_instance_valid(mechanics) else TOOLS.has(id)
func active_character_key() -> String: return "LUNA"
func _selected_pocket() -> bool:
	var g:Node=get_parent().get("gameplay")
	return is_instance_valid(g) and is_instance_valid(g.pockets) and g.pockets.selected()
func clear_tool_use_pose() -> void:
	var g:Node=get_parent().get("gameplay")
	if is_instance_valid(g):g.cancel_pointer();g.tool_show=0.;g.tool_blend=0.
func luna_screen() -> Vector2: return _screen_point
func map_points() -> Dictionary: return _map_marks
func _entity_location(_position: Vector2) -> String: return _location_id
func vitals() -> Array: return _values
func max_vitals() -> Array: return _maximum
func minute_of_day() -> int: return _minute
func creature_health_marks() -> Array:
	if is_modal_open() or blind_passages.active:return []
	var world=get_parent()
	var mechanics=world.get("gameplay")
	if not is_instance_valid(mechanics):return _creature_marks
	var marks:Array[Dictionary]=[]
	var camera:Camera3D=world.camera
	for body in mechanics.foxes.values():
		if not is_instance_valid(body) or body.stored or not body.visible or not body.get_parameter("alive"):continue
		if not world.stage.is_walkable(body.global_position):continue
		var hp:int=body.get_parameter("health")
		var maximum:int=body.get_parameter("max_health")
		if hp>=maximum or hp<=0:continue
		var point:Vector3=body.collider.global_position+Vector3.UP*(body.collider.shape.height*.5+.10)
		if camera.is_position_behind(point):continue
		var pin:=camera.unproject_position(point)
		if get_viewport().get_visible_rect().grow(-10.).has_point(pin):
			marks.append({"pin":pin,"hp":hp,"max":maximum})
	return marks
func pocket_fauna_texture(_id: String) -> Texture2D: return null
func pocket_portions(id: String) -> int:
	var g:Node=get_parent().get("gameplay")
	return g.pockets.portions(id) if is_instance_valid(g) and is_instance_valid(g.pockets) else 0
func _pointer_for_action() -> Vector2:
	var g:Node=get_parent().get("gameplay")
	return g.pockets.pointer if is_instance_valid(g) and is_instance_valid(g.pockets) and g.pockets.pointer.is_finite() else get_viewport().get_mouse_position()

# The approved F6 drawings are the UI artwork; 3D meshes are reserved
# for held and physical world artefacts. Preserve alpha, center by the
# actual painted silhouette, and keep the original palette untouched.
var _tool_icon_bank:Dictionary={}
func tool_preview_texture(id:String)->Texture2D:
	var source:Texture2D
	if id=="tamagotchi" and is_instance_valid(utility_artifacts):
		source=utility_artifacts.tool_colors.ball_texture(utility_artifacts.capsule.occupied())
	elif id=="tamagotchi-care" and is_instance_valid(utility_artifacts):
		source=utility_artifacts.tool_colors.handheld_texture(utility_artifacts.capsule.occupied())
	elif id=="wand" or id=="wand-copy":
		source=preload("res://assets/meadows_slice/ui/tools/art/wand.webp")
	else:
		source=preload("res://scripts/meadows/meadow_tool_showcase.gd").visual(id)
	if source==null:return null
	var key:=source.get_instance_id()
	if _tool_icon_bank.has(key):return _tool_icon_bank[key]
	var img:Image=source.get_image()
	if img==null or img.is_empty():return source
	if img.is_compressed():img.decompress()
	img.convert(Image.FORMAT_RGBA8)
	var painted:=img.get_used_rect()
	if not painted.has_area():return source
	var cropped:=img.get_region(painted)
	var edge:=maxi(painted.size.x,painted.size.y)
	var pad:=maxi(8,roundi(edge*.035))
	var side:=edge+pad*2
	var square:=Image.create(side,side,false,Image.FORMAT_RGBA8)
	square.fill(Color.TRANSPARENT)
	square.blit_rect(cropped,Rect2i(Vector2i.ZERO,cropped.get_size()),Vector2i((side-cropped.get_width())/2,(side-cropped.get_height())/2))
	var tex:=ImageTexture.create_from_image(square)
	_tool_icon_bank[key]=tex
	return tex

func _build_preview(id:String,source:Script)->void:
	var preview=source.new()
	preview.name="ToolPreview_"+id
	preview.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(preview)
	preview.position=Vector2(-2048,-2048)
	preview.size=Vector2(256,256)
	preview.set_tool(id)
	_preview_nodes[id]=preview
	var mechanics:Node=get_parent().gameplay
	if is_instance_valid(mechanics) and is_instance_valid(mechanics.tama_runtime):
		mechanics.tama_runtime.apply_model(id,preview.model)
		preview.viewport.render_target_update_mode=SubViewport.UPDATE_ONCE

# Original camera render is generously padded; trim both channels by
# precisely the same alpha bounds to keep the actual pigment registration.
func _hybrid_portrait(id:String)->Dictionary:
	if _portrait_cache.has(id):return _portrait_cache[id]
	var base:="res://fauna/"+id
	if not ResourceLoader.exists(base+"-portrait.png") or not ResourceLoader.exists(base+"-mask.png"):return {}
	var source:Texture2D=load(base+"-portrait.png")
	var pigment:Texture2D=load(base+"-mask.png")
	var paint:Image=source.get_image()
	var weights:Image=pigment.get_image()
	if paint.is_compressed():paint.decompress()
	if weights.is_compressed():weights.decompress()
	if paint.get_size()!=weights.get_size():return {}
	var rect:=paint.get_used_rect()
	if not rect.has_area():return {}
	rect=rect.grow(10).intersection(Rect2i(Vector2i.ZERO,paint.get_size()))
	var cache={"art":ImageTexture.create_from_image(paint.get_region(rect)),"mask":ImageTexture.create_from_image(weights.get_region(rect))}
	_portrait_cache[id]=cache
	return cache
