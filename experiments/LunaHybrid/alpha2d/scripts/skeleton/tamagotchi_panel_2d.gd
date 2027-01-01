extends PanelContainer
## Temporary skeleton editor: one companion; no separate bank or editable loyalty.
const Parameters = preload("res://alpha2d/scripts/skeleton/entity_parameters_2d.gd")
const CARE_ACTIONS := {
	"treat": {"hint": "Дать вкусняшку", "reply": "Питомец поел ♡", "color": "ffc0d0", "shape": [
		"............", ".##......##.", ".###....###.", "..########..",
		"..##.##.##..", "..########..", "..########..", ".###....###.",
		".##......##.", "............", "............", "............"]},
	"sleep": {"hint": "Уложить спать", "reply": "Питомец вздремнул", "color": "e3cf9b", "shape": [
		"............", ".....#...#..", "...##...###.", "..###....#..",
		".####.......", ".####.......", ".#####......", ".######...#.",
		"..########..", "...######...", "....####....", "............"]},
	"play": {"hint": "Играть", "reply": "Питомец поиграл", "color": "a9d57f", "shape": [
		"............", "....####....", "...######...", "..##....##..",
		".##..##..##.", ".##..##..##.", ".##..##..##.", ".##..##..##.",
		"..##....##..", "...######...", "....####....", "............"]},
	"wash": {"hint": "Помыть", "reply": "Питомец чистый", "color": "a9dce8", "shape": [
		"............", ".........##.", "........#..#", ".....#...##.",
		"....###.....", "...#####....", "..#######...", "..###.###...",
		"..##.####...", "...#####....", "....###.....", "............"]},
}
var world
var _form: OptionButton
var _color: OptionButton
var _size: HSlider
var _module: OptionButton
var _message: Label
var _bank: Label
var _title: Label
var _apply_button: Button
var _pick_button: Button
var _release_button: Button
var _care_row: HBoxContainer
var _care_stats: VBoxContainer
var _health: ProgressBar
var _fullness: ProgressBar
var _fullness_title: Label
var _mood: ProgressBar
var _care_buttons := {}
var _toggle_button: Button
var _install_button: Button
var _refresh_remaining := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	offset_left = -190
	offset_right = 190
	offset_top = -155
	offset_bottom = 155
	var layout := VBoxContainer.new()
	add_child(layout)
	_title = Label.new()
	layout.add_child(_title)
	_form = OptionButton.new()
	_form.add_item("Котик")
	_form.add_item("Лисичка")
	layout.add_child(_form)
	_color = OptionButton.new()
	for choice in Parameters.PALETTE:
		_color.add_item(choice["name"])
	layout.add_child(_color)
	_size = HSlider.new()
	_size.min_value = 0.5
	_size.max_value = 2.0
	_size.step = 0.1
	_size.value = 0.8
	layout.add_child(_size)
	_apply_button = Button.new()
	_apply_button.pressed.connect(_apply)
	layout.add_child(_apply_button)
	_pick_button = Button.new()
	_pick_button.text = "Добавить существо из мира"
	_pick_button.pressed.connect(_pick)
	layout.add_child(_pick_button)
	_toggle_button = Button.new()
	_toggle_button.pressed.connect(_toggle)
	layout.add_child(_toggle_button)
	_release_button = Button.new()
	_release_button.text = "Отпустить"
	_release_button.pressed.connect(_release)
	layout.add_child(_release_button)
	_care_stats = VBoxContainer.new()
	layout.add_child(_care_stats)
	var health_title := Label.new()
	health_title.text = "Здоровье"
	_health = _add_care_meter(health_title)
	_fullness_title = Label.new()
	_fullness = _add_care_meter(_fullness_title)
	var mood_title := Label.new()
	mood_title.text = "Настроение"
	_mood = _add_care_meter(mood_title)
	_care_row = HBoxContainer.new()
	_care_row.alignment = BoxContainer.ALIGNMENT_CENTER
	layout.add_child(_care_row)
	for action: String in CARE_ACTIONS:
		var definition: Dictionary = CARE_ACTIONS[action]
		var button := Button.new()
		button.custom_minimum_size = Vector2(42, 38)
		button.tooltip_text = definition["hint"]
		button.icon = _care_icon(definition)
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.pressed.connect(_care.bind(action))
		_care_row.add_child(button)
		_care_buttons[action] = button
	_module = OptionButton.new()
	_module.add_item("GLOW")
	_module.add_item("FLY")
	layout.add_child(_module)
	_bank = Label.new()
	layout.add_child(_bank)
	_install_button = Button.new()
	_install_button.text = "Установить экземпляр из банка"
	_install_button.pressed.connect(_install)
	layout.add_child(_install_button)
	_message = Label.new()
	layout.add_child(_message)
	var close := Button.new()
	close.text = "Закрыть"
	close.pressed.connect(hide)
	layout.add_child(close)
	hide()


func _add_care_meter(title: Label) -> ProgressBar:
	var row := HBoxContainer.new()
	_care_stats.add_child(row)
	title.custom_minimum_size.x = 100
	row.add_child(title)
	var meter := ProgressBar.new()
	meter.max_value = 1.0
	meter.step = 0.001
	meter.show_percentage = false
	meter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(meter)
	return meter


func _care_icon(definition: Dictionary) -> Texture2D:
	var mask: Array = definition["shape"]
	var color := Color.html(definition["color"])
	var art := Image.create_empty(12, 12, false, Image.FORMAT_RGBA8)
	for y in range(mask.size()):
		var line: String = mask[y]
		for x in range(line.length()):
			if line[x] == "#":
				art.set_pixel(x, y, color)
	art.resize(24, 24, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(art)


func open_for(owner_world: Node) -> void:
	world = owner_world
	var setup: Dictionary = world.pet_configuration()
	_form.select(1 if setup["form"] == "fox" else 0)
	for index in Parameters.PALETTE.size():
		if Parameters.PALETTE[index]["value"] == setup["color"]:
			_color.select(index)
	_size.value = float(setup["size"])
	_message.text = ""
	_refresh()
	show()


func _process(delta: float) -> void:
	if not is_visible_in_tree() or not is_instance_valid(world) or not world.has_tamagotchi_pet():
		return
	_refresh_remaining -= delta
	if _refresh_remaining <= 0.0:
		_refresh_remaining = 0.25
		_refresh()


func _refresh() -> void:
	var live_pet: Dictionary = world.pet_configuration()
	var occupied: bool = world.has_tamagotchi_pet()
	var stowed: bool = live_pet.get("stowed", false)
	var alive: bool = live_pet.get("alive", true)
	_title.text = "Тамагочи · " + str(live_pet.get("name", "спутник Луны"))
	if not alive:
		_title.text += " · " + ("Временная остановка жизни" if live_pet.get("suspended", false) else "Спутник недоступен")
	_form.visible = not occupied
	_color.visible = not occupied
	_size.visible = not occupied
	_apply_button.visible = not occupied
	_apply_button.text = "Создать"
	_pick_button.visible = not occupied
	_release_button.visible = occupied
	_release_button.disabled = not alive
	var care: Dictionary = world.tamagotchi_care_status()
	_care_stats.visible = occupied
	_care_row.visible = occupied
	_fullness_title.text = "Голоден" if care.get("hungry", false) else "Сытость"
	_health.value = float(care.get("health", 0.0))
	_fullness.value = float(care.get("fullness", 0.0))
	_mood.value = float(care.get("mood", 0.0))
	for button: Button in _care_buttons.values():
		button.disabled = not occupied or not alive
	_toggle_button.visible = occupied
	_toggle_button.disabled = not alive
	_toggle_button.text = "Позвать" if stowed else "Отозвать"
	_module.visible = occupied
	_bank.visible = occupied
	_install_button.visible = occupied
	_install_button.disabled = stowed or not alive
	var duplicate: int = world.ability_bank.amount(world.ENTITY_ID, "DUPLICATE")
	if duplicate > 0 and _module.item_count == 2:
		_module.add_item("DUPLICATE")
	elif duplicate == 0 and _module.item_count == 3:
		if _module.selected == 2:
			_module.select(0)
		_module.remove_item(2)
	_bank.text = "Общий банк: GLOW %d / FLY %d" % [world.ability_bank.amount(world.ENTITY_ID, "GLOW"), world.ability_bank.amount(world.ENTITY_ID, "FLY")]


func _apply() -> void:
	if world.has_tamagotchi_pet():
		return
	var form := "fox" if _form.selected == 1 else "cat"
	_message.text = "Спутник готов" if world.tamagotchi_configure(form, Parameters.PALETTE[_color.selected]["value"], _size.value) else "Подойди к спутнику или найди свободную опору"
	_refresh()


func _pick() -> void:
	world.begin_world_pet_selection()


func _release() -> void:
	if world.tamagotchi_release():
		open_for(world)
		_message.text = "Спутник отпущен"
	else:
		_message.text = "Найди свободную опору рядом с Луной"


func _care(action: String) -> void:
	if world.tamagotchi_care_action(action):
		_message.text = CARE_ACTIONS[action]["reply"]
	_refresh()


func _toggle() -> void:
	if world.toggle_tamagotchi():
		_message.text = "Спутник в Тамагочи" if world.pet_configuration().get("stowed", false) else "Спутник рядом"
	else:
		_message.text = "Сейчас нельзя безопасно позвать или отозвать спутника"
	_refresh()


func _install() -> void:
	_message.text = "Модуль установлен" if world.tamagotchi_install(_module.get_item_text(_module.selected)) else "Нет доступного экземпляра или спутника рядом"
	_refresh()
