extends PanelContainer
## Three views over the same validated scheduler; never executes arbitrary code.
var world
var _targets: OptionButton
var _code: LineEdit
var _programs: VBoxContainer
var _message: Label
var _switch: Button
var _tabs: TabContainer
var _wallpaper_tab: VBoxContainer
var _wallpaper_preview: TextureRect
var _wallpaper_button: CheckButton
var _wallpaper_thumbnail: TextureRect
const DEFAULT_ART = preload("res://alpha2d/assets/meadows_slice/ui/notebook/restored/wall-2.webp")


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	offset_left = -290
	offset_right = 290
	offset_top = -220
	offset_bottom = 220
	var root := VBoxContainer.new()
	add_child(root)
	var title := Label.new()
	title.text = "Ноутбук Юки  /  Библиотека"
	root.add_child(title)
	_targets = OptionButton.new()
	root.add_child(_targets)
	var tabs := TabContainer.new()
	_tabs = tabs
	root.add_child(tabs)
	var cards := VBoxContainer.new()
	cards.name = "Карточки"
	tabs.add_child(cards)
	for pair in [["CAT_DENSITY", "EVERY 1 SPAWN CAT"], ["Скорость", "EVERY 5 SET SELF SPEED 0.6"], ["Остановить автономию", "EVERY 5 SET SELF AUTONOMY OFF"], ["Оживить предмет", "EVERY 5 SET SELF IS_ALIVE ON"]]:
		var button := Button.new()
		button.text = pair[0]
		button.pressed.connect(_install.bind(pair[1]))
		cards.add_child(button)
	var map := VBoxContainer.new()
	map.name = "Мир"
	tabs.add_child(map)
	var hint := Label.new()
	hint.text = "Выбери физического носителя рядом с Луной.\nГлобальное правило не привязано к телу."
	map.add_child(hint)
	var refresh := Button.new()
	refresh.text = "Обновить ближайшие тела"
	refresh.pressed.connect(_refresh_targets)
	map.add_child(refresh)
	var code := VBoxContainer.new()
	code.name = "Код"
	tabs.add_child(code)
	_code = LineEdit.new()
	_code.placeholder_text = "EVERY 1 SPAWN CAT"
	code.add_child(_code)
	var add := Button.new()
	add.text = "Установить независимую копию"
	add.pressed.connect(func(): _install(_code.text))
	code.add_child(add)
	_wallpaper_tab = VBoxContainer.new()
	_wallpaper_tab.name = "Обои"
	tabs.add_child(_wallpaper_tab)
	_wallpaper_preview = TextureRect.new()
	_wallpaper_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_wallpaper_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_wallpaper_preview.custom_minimum_size = Vector2(0,190)
	_wallpaper_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_wallpaper_tab.add_child(_wallpaper_preview)
	var choice := HBoxContainer.new()
	choice.alignment = BoxContainer.ALIGNMENT_CENTER
	_wallpaper_tab.add_child(choice)
	_wallpaper_thumbnail = TextureRect.new()
	_wallpaper_thumbnail.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_wallpaper_thumbnail.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_wallpaper_thumbnail.custom_minimum_size = Vector2(102,58)
	choice.add_child(_wallpaper_thumbnail)
	_wallpaper_button = CheckButton.new()
	_wallpaper_button.text = "Лиловый рассвет"
	_wallpaper_button.toggled.connect(_choose_wallpaper)
	choice.add_child(_wallpaper_button)
	tabs.set_tab_hidden(_wallpaper_tab.get_index(),true)
	_switch = Button.new()
	_switch.pressed.connect(_toggle_running)
	root.add_child(_switch)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 110
	root.add_child(scroll)
	_programs = VBoxContainer.new()
	_programs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_programs)
	_message = Label.new()
	root.add_child(_message)
	var give_back := Button.new()
	give_back.text = "Вернуть Юки (рядом с ней)"
	give_back.pressed.connect(_return_loan)
	root.add_child(give_back)
	var close := Button.new()
	close.text = "Закрыть"
	close.pressed.connect(hide)
	root.add_child(close)
	hide()


func open_for(owner_world: Node) -> void:
	world = owner_world
	_refresh_targets()
	_refresh_rules()
	_refresh_wallpaper()
	_message.text = ""
	show()


func _refresh_targets() -> void:
	_targets.clear()
	_targets.add_item("Весь мир")
	_targets.set_item_metadata(0, "")
	for target in world.yuki_nearby_hosts():
		_targets.add_item(target["label"])
		_targets.set_item_metadata(_targets.item_count - 1, target["id"])


func _install(source: String) -> void:
	var host := str(_targets.get_item_metadata(_targets.selected))
	_message.text = "Программа установлена" if world.install_yuki_rule(host, source) else "Операция отклонена"
	_refresh_rules()


func _toggle_running() -> void:
	world.set_yuki_running(not world.yuki.running)
	_refresh_rules()


func _return_loan() -> void:
	if world.return_yuki_loan():
		hide()
	else:
		_message.text = "Подойди к Юки с одолженным ноутбуком"


func _refresh_rules() -> void:
	_switch.text = "Остановить все программы" if world.yuki.running else "Возобновить программы"
	for child in _programs.get_children():
		_programs.remove_child(child)
		child.queue_free()
	for rule in world.yuki.rules:
		var row := HBoxContainer.new()
		_programs.add_child(row)
		var label := Label.new()
		label.text = ("%s  ·  %s" % [rule["host"] if not rule["host"].is_empty() else "Мир", world.yuki.describe(rule)])
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		var toggle := Button.new()
		toggle.text = "Стоп" if rule["enabled"] else "Пуск"
		toggle.pressed.connect(_toggle_rule.bind(int(rule["id"]), not rule["enabled"]))
		row.add_child(toggle)
		var remove := Button.new()
		remove.text = "×"
		remove.pressed.connect(_remove_rule.bind(int(rule["id"])))
		row.add_child(remove)


func _toggle_rule(id: int, enabled: bool) -> void:
	world.yuki.set_enabled(id, enabled)
	_refresh_rules()


func _remove_rule(id: int) -> void:
	world.yuki.remove(id)
	_refresh_rules()

# Adventure still uses the original notebook panel; the fully styled Meadows
# desktop uses the same durable memory via configure_wallpaper_reward().
func _refresh_wallpaper() -> void:
	var memory: RefCounted = world.yuki_wallpaper_memory
	var available: bool = memory != null and world.yuki_wallpaper_select.is_valid() and memory.wallpaper_available()
	var index := _wallpaper_tab.get_index()
	if not available and _tabs.current_tab == index: _tabs.current_tab = 0
	_tabs.set_tab_hidden(index,not available)
	_wallpaper_button.set_pressed_no_signal(available and memory.wallpaper_selected)
	_wallpaper_thumbnail.texture = memory.unlocked_wallpaper() if available else null
	_wallpaper_preview.texture = (memory.selected_wallpaper() if memory.wallpaper_selected else DEFAULT_ART) if available else null

func _choose_wallpaper(enabled: bool) -> void:
	if not world.yuki_wallpaper_select.is_valid() or not world.yuki_wallpaper_select.call(enabled):
		_wallpaper_button.set_pressed_no_signal(not enabled)
		_message.text = "Не удалось изменить обои"
		return
	_message.text = ""
	_refresh_wallpaper()
