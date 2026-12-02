extends PanelContainer
## Temporary skeleton editor: one companion; no separate bank or editable loyalty.
const Parameters = preload("res://scripts/skeleton/entity_parameters_2d.gd")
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
var _feed_button: Button
var _toggle_button: Button
var _install_button: Button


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
	_feed_button = Button.new()
	_feed_button.text = "Покормить ближайшей едой"
	_feed_button.pressed.connect(_feed)
	layout.add_child(_feed_button)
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


func _refresh() -> void:
	var live_pet: Dictionary = world.pet_configuration()
	var from_world := live_pet.has("name")
	var occupied: bool = world.has_tamagotchi_pet()
	var stowed: bool = live_pet.get("stowed", false)
	_title.text = "Тамагочи · " + str(live_pet.get("name", "спутник Луны"))
	_form.visible = not from_world
	_color.visible = not from_world
	_apply_button.text = "Изменить размер" if from_world else ("Изменить спутника" if occupied else "Создать")
	_pick_button.visible = not occupied
	_release_button.visible = occupied
	_feed_button.visible = occupied
	_feed_button.disabled = stowed
	_toggle_button.visible = occupied
	_toggle_button.text = "Позвать" if stowed else "Отозвать"
	_module.visible = occupied
	_bank.visible = occupied
	_install_button.visible = occupied
	_install_button.disabled = stowed
	var duplicate: int = world.ability_bank.amount(world.ENTITY_ID, "DUPLICATE")
	if duplicate > 0 and _module.item_count == 2:
		_module.add_item("DUPLICATE")
	elif duplicate == 0 and _module.item_count == 3:
		if _module.selected == 2:
			_module.select(0)
		_module.remove_item(2)
	_bank.text = "Общий банк: GLOW %d / FLY %d" % [world.ability_bank.amount(world.ENTITY_ID, "GLOW"), world.ability_bank.amount(world.ENTITY_ID, "FLY")]


func _apply() -> void:
	if world.pet_configuration().has("name"):
		_message.text = "Размер изменён" if world.tamagotchi_resize(_size.value) else "Подойди к спутнику или освободи место"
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


func _feed() -> void:
	_message.text = "Спутник получил порцию" if world.tamagotchi_feed() else "Нужны спутник рядом и доступная ему порция еды"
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
