extends HBoxContainer

signal spell_selected(slot: int)

const TOOL_ICONS := {"wand": "✦", "": "●", "yuki": "⌘", "ori": "▤", "tamagotchi": "♡"}
const TOOL_NAMES := {"wand": "Палочка", "": "Склянка", "yuki": "Ноутбук Юки",
	"ori": "Каталог Ори", "tamagotchi": "Тамагочи"}

var _tool: Label
var _slots: Array[Button] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	offset_left = -490
	offset_top = -76
	offset_right = -20
	offset_bottom = -18
	alignment = BoxContainer.ALIGNMENT_END
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for index in 4:
		var button := Button.new()
		button.custom_minimum_size = Vector2(94, 44)
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		button.add_theme_font_size_override("font_size", 12)
		button.toggle_mode = true
		button.pressed.connect(spell_selected.emit.bind(index))
		add_child(button)
		_slots.append(button)
	_tool = Label.new()
	_tool.custom_minimum_size = Vector2(48, 48)
	_tool.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_tool.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tool.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tool.mouse_filter = Control.MOUSE_FILTER_PASS
	_tool.add_theme_font_size_override("font_size", 24)
	var disk := StyleBoxFlat.new()
	disk.bg_color = Color("28223f")
	disk.border_color = Color("8c7caa")
	disk.set_border_width_all(1)
	disk.set_corner_radius_all(24)
	_tool.add_theme_stylebox_override("normal", disk)
	add_child(_tool)
	hide()


func refresh(tool: String, available: Array[String], magic) -> void:
	visible = not available.is_empty()
	if not visible:
		return
	var current: bool = tool in available
	_tool.text = TOOL_ICONS[tool] if current else "·"
	_tool.tooltip_text = ("%s · " % TOOL_NAMES[tool] if current else "") + "Колесо меняет инструмент"
	for slot in _slots.size():
		var button := _slots[slot]
		var index: int = magic.slots[slot]
		button.visible = current and tool == "wand" and index >= 0
		if not button.visible:
			continue
		var spell_name: String = magic.SPELLS[index]["name"]
		var remaining: float = magic.cooldowns[index]
		button.text = "%d  %s" % [slot + 1, spell_name]
		if remaining > 0.0:
			button.text += "\n%.1f с" % remaining
		button.set_pressed_no_signal(index == magic.selected)


func tool_at(point: Vector2) -> bool:
	return is_visible_in_tree() and point.distance_to(_tool.get_global_rect().get_center()) <= _tool.size.x * 0.5


func contains_controls(point: Vector2) -> bool:
	if not is_visible_in_tree():
		return false
	if _tool.get_global_rect().has_point(point):
		return true
	for button: Button in _slots:
		if button.visible and button.get_global_rect().has_point(point):
			return true
	return false
