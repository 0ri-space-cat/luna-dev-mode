extends PanelContainer
## Internal six-tab editor. Each input delegates to the world request.

func populate(tabs: Dictionary, submit: Callable) -> void:
	var layout := VBoxContainer.new()
	add_child(layout)
	var stack := TabContainer.new()
	layout.add_child(stack)
	var footer := HBoxContainer.new()
	for title in tabs:
		var page := VBoxContainer.new()
		page.name = title
		stack.add_child(page)
		var rows := page
		if tabs[title].size() > 10:
			var scroll := ScrollContainer.new()
			scroll.custom_minimum_size = Vector2(340, 360)
			scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
			page.add_child(scroll)
			rows = VBoxContainer.new()
			scroll.add_child(rows)
		for spec in tabs[title]:
			if spec.get("footer", false):
				_add_input(footer, spec, submit)
				continue
			var row := HBoxContainer.new()
			rows.add_child(row)
			var label := Label.new()
			label.text = spec["label"]
			if spec.get("warning", false):
				label.add_theme_color_override("font_color", Color("f47d82"))
			label.custom_minimum_size.x = 160
			row.add_child(label)
			_add_input(row, spec, submit)
	layout.add_child(footer)


func _add_input(row: HBoxContainer, spec: Dictionary, submit: Callable) -> void:
	var key: String = spec["id"]
	var initial: Variant = spec["value"]
	match spec["kind"]:
		"read_only":
			var value := Label.new()
			value.text = str(initial)
			row.add_child(value)
		"action":
			var button := Button.new()
			button.text = initial
			button.pressed.connect(func():
				if spec["action"].call() and not spec.get("repeatable", false):
					button.disabled = true)
			row.add_child(button)
		"bool":
			var toggle := CheckBox.new()
			toggle.button_pressed = initial
			row.add_child(toggle)
			toggle.toggled.connect(func(value: bool):
				if not submit.call(key, value):
					toggle.set_pressed_no_signal(not value))
		"float", "int":
			var number := SpinBox.new()
			number.min_value = spec["min"]
			number.max_value = spec["max"]
			number.step = maxf(float(spec["step"]), 0.01)
			number.value = initial
			row.add_child(number)
			number.value_changed.connect(func(value: float):
				if not submit.call(key, int(value) if spec["kind"] == "int" else value):
					number.set_value_no_signal(float(number.get_meta("accepted")))
				else:
					number.set_meta("accepted", value))
			number.set_meta("accepted", initial)
		"enum", "color":
			var options := OptionButton.new()
			var choices: Array = spec["choices"]
			for choice in choices:
				options.add_item(choice["name"])
			for index in range(choices.size()):
				if choices[index]["value"] == initial:
					options.select(index)
			options.set_meta("accepted", options.selected)
			row.add_child(options)
			options.item_selected.connect(func(index: int):
				if submit.call(key, choices[index]["value"]):
					options.set_meta("accepted", index)
				else:
					options.select(int(options.get_meta("accepted"))))
