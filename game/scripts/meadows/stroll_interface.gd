extends "res://scripts/meadows/stroll_entry.gd"
## In-game HUD/pause layer. QA grants only a carried DEVELOPER wand in this scene,
## not avatar access, campaign flags, or fields the data model cannot apply.
const Hud = preload("res://ui/meadows_slice/meadow_hud.gd")
const Editor = preload("res://ui/meadows_slice/meadow_editor.gd")
const Pause = preload("res://scripts/runtime2d/system_pause_2d.gd")
const Clock = preload("res://scripts/runtime2d/world_clock_2d.gd")
const Magic = preload("res://scripts/skeleton/wand_magic_2d.gd")
const Backpack = preload("res://scripts/skeleton/backpack_2d.gd")
const Fire = preload("res://scripts/meadows/meadow_fire_cast.gd")
const HudFX = preload("res://assets/meadows_slice/fx/crt_pause.gdshader")
const WAND_HOLD := 3.0
const RESOURCE_MAX := 100.0
const SELF_FIELDS := ["gravity_scale","speed","color","ai_enabled","control_source"]
const SPELL_NAMES := ["Огонь","Лёд","Молния","Ветер"]
const ITEM_NAMES := {"HEALTH_POTION":"Зелье здоровья","MAP":"Карта","DONUT":"Пончик"}
@export var qa_stone_enabled := false
@export var qa_wood_enabled := false
@export var developer_demo := false
var hud:=Hud.new()
var editor:=Editor.new()
var pause_world:=Pause.new()
var magic:=Magic.new()
var backpack:=Backpack.new()
var _health_capacity:=100.0
var mana:=RESOURCE_MAX
var stamina:=RESOURCE_MAX
var _effort_exhausted:=false
var world_clock:=Clock.new()
var _known_map_points: Dictionary = {}
var _tab_clock:=-1.0
var _target:=""
var _fx:=ColorRect.new()
var _fx_time:=0.0
var _consumables:={}
var _luna_tint:=Color.WHITE
var _maple_record
var fire := Fire.new()

func _ready() -> void:
	super._ready()
	if not is_instance_valid(actor):return
	_health_capacity=float(parameters.get_spec("player","health")["default"])
	world_clock.set_time_of_day(800.0)
	var screen_layer:=CanvasLayer.new()
	screen_layer.layer=5
	add_child(screen_layer)
	_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fx.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var mat:=ShaderMaterial.new()
	mat.shader=HudFX
	_fx.material=mat
	screen_layer.add_child(_fx)
	_fx.hide()
	var hud_layer:=CanvasLayer.new()
	hud_layer.layer=6
	add_child(hud_layer)
	hud_layer.add_child(hud)
	hud.setup(self)
	hud.picked.connect(_picked_target)
	hud_layer.add_child(editor)
	editor.submitted.connect(commit_target)
	editor.dismissed.connect(close_target)
	pause_world.keyboard=false # Breakout is a later design in this route.
	add_child(pause_world)
	access.set_wand_mode(AccessState.DEVELOPER if developer_demo else AccessState.PLAYFUL)
	backpack.items.assign(hud.items)
	add_child(backpack)
	backpack.hide()
	if is_instance_valid(tree_visual):
		_maple_record=EntityRecord.new("MEADOW_MAPLE","plant","Клён",parameters,{})
	for id in ["HEALTH_POTION","DONUT"]:
		var category: String = "drink" if id=="HEALTH_POTION" else "food"
		_consumables[id]=EntityRecord.new(id,category,ITEM_NAMES[id],parameters,{})

	layer.add_child(fire)
	if developer_demo and qa_wood_enabled:
		_add_cast_target(Fire.WOOD, "Тестовые дрова", "WOOD", Vector2(545,440), "firewood_test.svg", 2.0)
	if developer_demo and qa_stone_enabled:
		_add_cast_target(Fire.STONE, "Тестовый камень", "STONE", Vector2(559,516), "firestone_test.svg", 1.9)


func _add_cast_target(id: StringName, label: String, material: String, at: Vector2, file: String, size: float) -> void:
	var target := spawn_entity({"id": String(id), "category": "prop", "label": label, "material": material}, at, 0.0)
	if is_instance_valid(target):
		target.reparent(layer, true)
		target.set_parameter("size", size)
		fire.add_target(target, load(WORLD + file))

func _casting_allowed() -> bool:
	if not is_instance_valid(actor) or not actor.accepts_player_input() or not actor.motion.grounded:
		return false
	return developer_demo and projection.carried and hud.active_tool() == "wand" and _target.is_empty() 		and pause_world.mode.is_empty() and not hud.surveying and not hud.map_large and not hud.wheel_open 		and _tab_clock < 0.0 and (_route_input if _driven else _keyboard_movement()).is_zero_approx()

func request_cast_at(screen: Vector2) -> bool:
	if not _casting_allowed() or not fire.can_start(magic, mana) or not screen.is_finite() or not hud.hit(screen).is_empty():
		return false
	var projected := get_viewport().get_canvas_transform().affine_inverse() * screen
	return fire.begin(fire.point_for_click(projected), actor.position, magic.selected)

func _physics_process(dt: float) -> void:
	if not pause_world.mode.is_empty():
		return
	super._physics_process(dt)
	world_clock.advance(dt)
	if is_instance_valid(tree_visual) and actor.position.distance_to(TREE_FOOT)<245.0:
		_known_map_points["tree"]=TREE_FOOT
	magic.tick(dt)
	mana=minf(RESOURCE_MAX,mana+4.0*dt)
	mana -= fire.advance(dt, self, _casting_allowed())
	if not Input.is_physical_key_pressed(KEY_SHIFT):
		_effort_exhausted=false
	# QA keeps traversal from the previous milestone intact. Ordinary entry
	# applies Adventure's stamina rates, without altering the actor's MOVE_SPEED.
	if not developer_demo and not _driven:
		if actor.sprinting and (stamina<18.0*dt or _effort_exhausted):
			actor.sprinting=false
			_effort_exhausted=true
	stamina=clampf(stamina+(-18.0 if actor.sprinting else 14.0)*dt,0.0,RESOURCE_MAX)

func _process(dt: float) -> void:
	if _tab_clock>=0.0:
		hold_step(dt)
	if _fx.visible:
		_fx_time+=dt
		_fx.material.set_shader_parameter("elapsed",_fx_time)
		_fx.material.set_shader_parameter("strength",0.58)
	hud.queue_redraw()

func can_pick_advanced() -> bool:
	return is_instance_valid(actor) and actor.accepts_player_input() and developer_demo 		and access.wand_mode==AccessState.DEVELOPER and projection.carried and hud.active_tool()=="wand"

func press_tab(point: Vector2) -> bool:
	if not _target.is_empty() or hud.surveying:
		close_target()
		return true
	if not can_pick_advanced() or not hud.hit(point).is_empty() or not world_hit(point).is_empty():
		return false
	_tab_clock=0.0
	return true

func hold_step(dt: float) -> void:
	if _tab_clock<0.0:return
	if not can_pick_advanced():
		_tab_clock=-1.0
		return
	_tab_clock+=dt
	if _tab_clock>=WAND_HOLD:
		_tab_clock=-1.0
		hud.surveying=true

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_instance_valid(fire):
		fire.cancel_windup()

func _input(event: InputEvent) -> void:
	if not is_instance_valid(actor):return
	if hud.map_large:
		if event is InputEventKey and event.pressed and not event.echo:
			var map_key: Key = event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode
			if map_key in [KEY_ESCAPE,KEY_M]:hud.toggle_world_map()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and not event.echo:
		var key:Key=event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode
		if key==KEY_TAB:
			if event.pressed:
				fire.cancel_windup()
				press_tab(get_viewport().get_mouse_position())
			else:_tab_clock=-1.0
			get_viewport().set_input_as_handled()
		elif key==KEY_HOME and event.pressed and _target.is_empty():
			return_to_luna()
		elif key==KEY_ESCAPE and event.pressed and (not _target.is_empty() or hud.surveying):
			close_target()
			get_viewport().set_input_as_handled()
		elif event.pressed and _target.is_empty() and not hud.surveying:
			if key==KEY_M:
				fire.cancel_windup()
				hud.toggle_world_map()
				hud.map_visible=true
			elif key in [KEY_1,KEY_2,KEY_3,KEY_4]:
				_select_spell_slot(int(key)-int(KEY_1))
	elif event is InputEventMouseButton and _target.is_empty():
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			if event.pressed and _select_spell_slot(magic.cycle_slot(
				1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1
			)):
				get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			var previous_spell := magic.selected
			if (hud.mouse_down(event.position) if event.pressed else hud.mouse_up(event.position)):
				if event.pressed and (hud.map_large or hud.wheel_open or magic.selected != previous_spell):
					fire.cancel_windup()
				get_viewport().set_input_as_handled()
			elif event.pressed and request_cast_at(event.position):
				get_viewport().set_input_as_handled()


func _select_spell_slot(slot: int) -> bool:
	if not actor.accepts_player_input() or not projection.carried or hud.active_tool() != "wand" \
		or hud.surveying or hud.map_large or hud.wheel_open or not pause_world.mode.is_empty():
		return false
	var previous := magic.selected
	if not magic.select(slot):
		return false
	if magic.selected != previous:
		fire.cancel_windup()
	return true


func luna_screen() -> Vector2:
	return get_viewport().get_canvas_transform() * actor.position

func maple_screen() -> Vector2:
	return get_viewport().get_canvas_transform() * TREE_FOOT

func world_hit(point: Vector2) -> String:
	if not is_instance_valid(actor):return ""
	var foot:=luna_screen()
	var projected:=Rect2(foot+Vector2(-63,-254),Vector2(126,256))
	if projected.has_point(point):return "LUNA"
	var rel:=point-maple_screen()
	if is_instance_valid(tree_visual) and Rect2(-125,-302,250,310).has_point(rel):return "MEADOW_MAPLE"
	return ""

func vitals() -> Array:
	return [actor.get_parameter("health"),mana,stamina]
func max_vitals() -> Array:
	return [_health_capacity,RESOURCE_MAX,RESOURCE_MAX]
func minute_of_day() -> int:
	return world_clock.minute_of_day()
func map_points() -> Dictionary:
	return _known_map_points.duplicate()

func _picked_target(id: String) -> void:
	if id.is_empty():id=world_hit(get_viewport().get_mouse_position())
	open_target(id)

func open_target(id: String) -> bool:
	if not hud.surveying or not can_pick_advanced() or not _target.is_empty():return false
	var spec:=target_schema(id)
	if spec.is_empty():return false
	if not pause_world.begin(Pause.EDITOR,layer,actor):return false
	fire.cancel_windup()
	hud.surveying=false
	hud.target=id
	_target=id
	_fx_time=0.0
	_fx.material.set_shader_parameter("elapsed",0.0)
	_fx.show()
	editor.open_target(id,spec,hud.screen(hud.anchor_for(id)),get_viewport_rect().size)
	return true

func close_target() -> void:
	_tab_clock=-1.0
	_target=""
	hud.surveying=false
	hud.target=""
	editor.hide()
	_fx.hide()
	pause_world.finish()

func target_schema(id: String) -> Dictionary:
	if not can_pick_advanced():return {}
	match id:
		"LUNA","PORTRAIT":
			var tabs: Dictionary={}
			for field in SELF_FIELDS:
				if not actor.can_edit_parameter(field):continue
				var spec:=parameters.get_spec("player",field).duplicate()
				if spec.is_empty():continue
				spec["value"]=actor.get_parameter(field)
				var tab: String="Физика" if field in ["gravity_scale","speed"] else ("Облик" if field=="color" else "Разум")
				if not tabs.has(tab):tabs[tab]=[]
				tabs[tab].append(spec)
			return {"title":"Луна","tabs":tabs}
		"MEADOW_MAPLE":
			if _maple_record == null:return {}
			var spec:=parameters.get_spec("plant","color").duplicate()
			spec["value"]=_maple_record.get_parameter("color")
			return _single("Клён","Облик",spec)
		"HEALTH":
			var spec:=parameters.get_spec("player","health").duplicate()
			spec["value"]=actor.get_parameter("health")
			return _single("Здоровье","Общее",spec)
		"MANA":return _single("Мана","Общее",_number("MANA",mana,0.0,RESOURCE_MAX))
		"STAMINA":return _single("Выносливость","Общее",_number("STAMINA",stamina,0.0,RESOURCE_MAX))
		"MINIMAP":return _single("Мини-карта","Карта",{"id":"ZOOM","kind":"int","min":0,"max":3,"step":1,"value":hud.zoom_steps})
		"CLOCK":return _single("Время суток","Время",_readonly("TIME",hud.clock_string()))
		"BACKPACK":return _single("Рюкзак","Ячейки",_number("SLOT_CAPACITY",hud.items.size(),0,24))
		"WAND_SLOT":
			return _single("Инструмент","Палочка",_readonly("ACTIVE_TOOL",hud.active_tool()),"Для редакции самой палочки нужна вторая физическая палочка.")
	if id.begins_with("SPELL_") and id.trim_prefix("SPELL_").is_valid_int():
		var i:=int(id.trim_prefix("SPELL_"))
		if i<0 or i>=4:return {}
		return _single(SPELL_NAMES[i],"Заклинание",_readonly("POWER",magic.power(i)),"Настройки палочки доступны со второй палочкой.")
	if id.begins_with("BACKPACK_SLOT_") and id.trim_prefix("BACKPACK_SLOT_").is_valid_int():
		var slot:=int(id.trim_prefix("BACKPACK_SLOT_"))
		if slot<0 or slot>=hud.items.size() or not hud.items[slot].is_empty():return {}
		return _single("Пустая ячейка","Ячейка",{"id":"COLLISION","kind":"bool","value":backpack.slot_solid(slot)})
	if id.begins_with("ITEM_") and id.trim_prefix("ITEM_") in hud.items:
		var item:=id.trim_prefix("ITEM_")
		var rec: Variant=_consumables.get(item)
		if rec==null:return _single("Карта","Карта",_readonly("LOCATION",LevelID))
		var field:=parameters.get_spec(rec.category,"portions").duplicate()
		field["value"]=rec.get_parameter("portions")
		return _single(ITEM_NAMES[item],"Расходник",field)
	return {}

func _single(title:String,tab:String,field:Dictionary,hint:String="")->Dictionary:
	return {"title":title,"tabs":{tab:[field]},"hint":hint}
func _number(id:String,value:Variant,lo:float,hi:float)->Dictionary:
	return {"id":id,"value":value,"kind":"int","min":lo,"max":hi,"step":1}
func _readonly(id:String,value:Variant)->Dictionary:
	return {"id":id,"value":value,"readonly":true}

func commit_target(id: String, values: Dictionary) -> bool:
	if id!=_target or not can_pick_advanced() or pause_world.mode!=Pause.EDITOR:return false
	var schema:=target_schema(id)
	var edits: Dictionary={}
	for tab in schema.get("tabs",{}):
		for spec in schema["tabs"][tab]:
			if not spec.get("readonly",false):edits[spec["id"]]=spec
	for field in values:
		if not edits.has(field):
			editor.result.text="Нет доступа к этому полю."
			return false
		var spec: Dictionary=edits[field]
		var value:Variant=values[field]
		if spec["kind"] in ["int","float","number"] and (typeof(value) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(value)) or float(value)<float(spec["min"]) or float(value)>float(spec["max"])):
			editor.result.text="Значение вне допустимого диапазона."
			return false
		if id in ["LUNA","PORTRAIT","HEALTH"] and not parameters.normalize("player",field,value).get("ok",false):
			editor.result.text="Объект не принимает это значение."
			return false
	for field in values:
		if not _apply_field(id,field,values[field]):
			editor.result.text="Не удалось изменить. Объект не принимает это значение."
			return false
	close_target()
	return true

func _apply_field(id:String,field:String,value:Variant)->bool:
	match id:
		"LUNA","PORTRAIT","HEALTH":
			if not actor.set_parameter(field,value):return false
			if field=="health":_health_capacity=maxf(_health_capacity,float(value))
			if field=="color":
				_luna_tint=value
				moon._sprite.modulate=_luna_tint
			return true
		"MEADOW_MAPLE":
			if not is_instance_valid(tree_visual) or _maple_record == null or field!="color" or not _maple_record.set_parameter(field,value):return false
			tree_visual.modulate=value
			return true
		"MANA":mana=float(value);return true
		"STAMINA":stamina=float(value);return true
		"MINIMAP":hud.zoom_steps=int(value);return true
		"BACKPACK":
			var n:=int(value)
			if n%6!=0 or n>24:return false
			for i in range(n,backpack.items.size()):
				if not backpack.items[i].is_empty() or i in backpack.broken:return false
			var before:=backpack.items.size()
			backpack.items.resize(n)
			for i in range(before,n):backpack.items[i]=""
			hud.items.assign(backpack.items)
			return true
	if id.begins_with("BACKPACK_SLOT_"):
		if not value is bool:return false
		if not backpack.set_solid(int(id.trim_prefix("BACKPACK_SLOT_")),value):return false
		hud.locked_slots.assign(backpack.broken)
		return true
	if id.begins_with("ITEM_"):
		var rec:Variant=_consumables.get(id.trim_prefix("ITEM_"))
		return rec!=null and rec.set_parameter(field,value)
	return false
