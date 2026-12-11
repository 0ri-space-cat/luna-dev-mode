extends PanelContainer
signal submitted(target: String, values: Dictionary)
signal dismissed
const PIXEL = preload("res://assets/meadows_slice/ui/font/Pixel.ttf")
var id := ""
var entries: Dictionary = {}
var controls: Dictionary = {}
var pending: Dictionary = {}
var result: Label
var tabs: HBoxContainer
var list: VBoxContainer

func _ready() -> void:
	custom_minimum_size = Vector2(315, 330)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shell := StyleBoxFlat.new()
	shell.bg_color = Color("#3d2460")
	shell.border_color = Color("#e1a3ff")
	shell.set_border_width_all(3)
	shell.set_corner_radius_all(7)
	shell.shadow_color = Color(0.76,0.44,1,.46)
	shell.shadow_size = 8
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:shell.set_content_margin(side,13)
	add_theme_stylebox_override("panel",shell)
	hide()

func open_target(target: String, spec: Dictionary, near: Vector2, screen_size: Vector2) -> void:
	id=target
	pending.clear()
	controls.clear()
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation",10)
	add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	var label := Label.new()
	label.text=spec.get("title",target)
	label.add_theme_font_override("font",PIXEL)
	label.add_theme_font_size_override("font_size",12)
	label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	head.add_child(label)
	var x := Button.new()
	x.text="×"
	x.tooltip_text="Закрыть"
	x.pressed.connect(func():dismissed.emit())
	head.add_child(x)
	var ident := Label.new()
	ident.text=target
	ident.modulate=Color("#d5aee9")
	ident.add_theme_font_size_override("font_size",12)
	col.add_child(ident)
	tabs=HBoxContainer.new()
	col.add_child(tabs)
	var scroll:=ScrollContainer.new()
	scroll.custom_minimum_size.y=176
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	list=VBoxContainer.new()
	list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	result=Label.new()
	result.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	result.custom_minimum_size.x=274
	result.add_theme_font_size_override("font_size",13)
	col.add_child(result)
	result.text=spec.get("hint","")
	var actions:=HBoxContainer.new()
	actions.alignment=BoxContainer.ALIGNMENT_END
	col.add_child(actions)
	var save:=Button.new()
	save.text="✓  Сохранить"
	save.add_theme_color_override("font_color",Color("#b7f9b9"))
	save.pressed.connect(func():submitted.emit(id,pending.duplicate()))
	actions.add_child(save)
	var data: Dictionary=spec.get("tabs",{})
	entries=data
	for t in data:
		var b:=Button.new()
		b.text=str(t)
		b.pressed.connect(func():show_tab(str(t)))
		tabs.add_child(b)
	if not data.is_empty():
		show_tab(str(data.keys()[0]))
	show()
	reset_size()
	place_near(near, screen_size)


func place_near(near: Vector2, screen_size: Vector2) -> void:
	var pw := maxf(size.x,315)
	var ph := maxf(size.y,330)
	var left:=near.x-pw-50
	var right:=near.x+50
	position=Vector2(right if right+pw+15<screen_size.x else clampf(left,15,maxf(15,screen_size.x-pw-15)),clampf(near.y-ph*.42,15,maxf(15,screen_size.y-ph-15)))

func show_tab(tab: String) -> void:
	for c in list.get_children():
		list.remove_child(c)
		c.queue_free()
	for field in entries.get(tab,[]):
		var key: String=field["id"]
		var value: Variant=pending.get(key,field.get("value",false))
		var row := HBoxContainer.new()
		list.add_child(row)
		var label:=Label.new()
		label.text=field.get("label",key)
		label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		label.add_theme_font_size_override("font_size",13)
		row.add_child(label)
		if field.get("readonly",false):
			var val:=Label.new()
			val.text=str(value)
			val.modulate=Color("#cfb3e8")
			row.add_child(val)
		elif field["kind"]=="bool":
			var sw:=CheckButton.new()
			sw.button_pressed=value
			sw.toggled.connect(func(on:bool):pending[key]=on)
			row.add_child(sw)
		elif field["kind"] in ["enum","color"]:
			var drop:=OptionButton.new()
			for i in field["choices"].size():
				var opt:Dictionary=field["choices"][i]
				drop.add_item(opt.get("name",str(opt["value"])))
				drop.set_item_metadata(i,opt["value"])
				if opt["value"]==value:drop.select(i)
			drop.item_selected.connect(func(i:int):pending[key]=drop.get_item_metadata(i))
			row.add_child(drop)
		else:
			var spin:=SpinBox.new()
			spin.min_value=field.get("min",0)
			spin.max_value=field.get("max",100)
			spin.step=maxf(0.05,field.get("step",1.0))
			spin.value=float(value)
			spin.value_changed.connect(func(v:float):pending[key]=roundi(v) if field["kind"]=="int" else v)
			row.add_child(spin)
