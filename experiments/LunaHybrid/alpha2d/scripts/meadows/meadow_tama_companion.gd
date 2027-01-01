extends Node
## A single companion in the Meadows sandbox, in its own save namespace.
const Save = preload("res://alpha2d/scripts/runtime2d/save_store_2d.gd")
const Care = preload("res://alpha2d/scripts/skeleton/tamagotchi_care_2d.gd")
const Kit = preload("res://alpha2d/scripts/meadows/meadow_tama_kit.gd")
const Body = preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Visual = preload("res://alpha2d/scripts/meadows/meadow_tama_pet_visual.gd")
const ID := "MEADOWS_TAMAGOTCHI_PET"
const PATH := "user://luna_meadows_tamagotchi.json"
const BODY_SIZE := .8
var view: Node
var support: Node
var appearance := {}
var care := Care.new()
var body: Body
var portrait: Texture2D
var save := Save.new()
var _time := 0.0
var _last_life := {}
var _resume_outside := false
var _problem := ""


func restore() -> void:
	var record := save.read_snapshot(PATH)
	var choice := Kit.clean(record.get("appearance", {}))
	var next_care := Care.new()
	var outside: Variant = record.get("outside", false)
	if choice.is_empty() or not outside is bool or not next_care.restore(record.get("care"), ID):
		return
	var pet := _make_body(choice, record.get("life", {}))
	if pet == null:
		return
	appearance = choice
	care = next_care
	_attach(pet)
	_resume_outside = outside


func create(choice: Dictionary) -> bool:
	choice = Kit.clean(choice)
	if body != null or not appearance.is_empty() or choice.is_empty():
		return false
	var pet := _make_body(choice, {"alive":true,"asleep":false})
	if pet == null:
		_problem = "Сейчас для питомца нет места"
		return false
	var state := pet.life_snapshot()
	if not _write(choice,state,false):
		pet.free()
		_problem = "Не удалось сохранить питомца"
		return false
	appearance = choice
	_attach(pet)
	return true


func _make_body(choice: Dictionary, life: Variant) -> Body:
	if view.entities.count_live() >= view._entity_limit():
		return null
	var pet: Body = view._build_entity({"id":ID,"category":"arcane_creature","label":choice.name,"material":"FABRIC"})
	if pet == null:
		return null
	if life is Dictionary and life.get("alive") is bool:
		pet.record.set_parameter("alive",life.alive)
	if not pet.restore_life(life) or not pet.restore_movement({"size":BODY_SIZE,"speed":1.4}):
		pet.free()
		return null
	pet.set_parameter("luna_relation", "FRIEND")
	pet.set_parameter("ai_enabled", true)
	pet.companion_owner = view.actor.entity_id
	pet.companion_follow_offset = Vector2(63,17)
	return pet


func _attach(pet: Body) -> void:
	body = pet
	portrait = Kit.composite(appearance)
	body.position = view.actor.position
	body.location_id = view.actor.location_id
	body.companion_mood = care.mood
	body.set_stowed(true)
	view.entities.register_entity(ID,body,view._target_group(body))
	view.layer.add_child(body)
	body._marker.hide()
	body.self_modulate.a = 0.0
	body.set_stowed(true)
	var shadow: Sprite2D = view._soft_contact(body,Vector2(45,12))
	shadow.show_behind_parent = true
	body.set_meta(&"meadow_ground_contact",shadow)
	var art := Visual.new()
	art.texture = portrait
	art.shadow = shadow
	body.add_child(art)
	_last_life = body.life_snapshot()


func toggle() -> bool:
	if not is_instance_valid(body) or not body.get_parameter("alive") or body.is_attached() or body.has_passenger():
		return false
	if body.stowed:
		var point: Vector2 = support.find_support(BODY_SIZE)
		if not point.is_finite() or not body.motion.start_on_safe_support(point,0,body.surfaces):
			_problem = "Здесь некуда выпустить питомца"
			return false
		body.position = point
		body.location_id = view._entity_location(point)
		body.set_stowed(false)
	else:
		body.set_stowed(true)
	_resume_outside = false
	_write_current()
	return true


func interact(action: String) -> bool:
	if not is_instance_valid(body) or not body.get_parameter("alive"):
		return false
	if action == "sleep" and not body.stowed and not body.try_fall_asleep(6.0):
		return false
	if not care.interact(action):
		return false
	if action == "treat":
		body.heal_body(Care.FEED_HEAL)
	body.companion_mood = care.mood
	_write_current()
	return true


func tick(delta: float) -> void:
	if not is_instance_valid(body):
		return
	if _resume_outside and view.actor.motion.grounded:
		_resume_outside = false
		toggle()
	if body.stowed and body.get_parameter("alive"):
		care.advance(delta)
		body.companion_mood = care.mood
		_time += delta
	if _time >= 25.0 or body.life_snapshot() != _last_life:
		_write_current()


func _write_current() -> void:
	_time = 0.0
	_last_life = body.life_snapshot()
	if not _write(appearance,_last_life,not body.stowed):
		_problem = "Не удалось сохранить питомца"


func _write(choice: Dictionary, life: Dictionary, outside: bool) -> bool:
	if OS.get_cmdline_user_args().has("--qa-tamagotchi-create") or OS.get_cmdline_user_args().has("--qa-tamagotchi-ui"):
		return false
	return save.write_snapshot({"format":Save.FORMAT,"appearance":choice,
		"life":life,"outside":outside,"care":care.snapshot(ID)},PATH)


func occupancy() -> bool:
	return not appearance.is_empty()


func consume_message() -> String:
	var message := _problem
	_problem = ""
	return message
