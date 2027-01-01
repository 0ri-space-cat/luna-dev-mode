extends Control
signal dismissed
signal install_requested(source:String)
signal stop_requested
signal resume_requested
signal new_requested
signal program_selected(id:int)
const Prism=preload("res://ui/meadows_slice/meadow_yuki_prism.gd")
const Windows=preload("res://ui/meadows_slice/yuki_windows.gd")
const ICON_DIR="res://assets/meadows_slice/ui/notebook/desktop-2026-12-24/"
const WALL_DIR="res://assets/meadows_slice/ui/notebook/wallpapers-2026-12-24/"
const APPS=[["scripts","Скрипты"],["console","Консоль"],["gallery","Галерея"],["notes","Заметки"],["messages","Сообщения"],["wallpapers","Обои"],["trash","Корзина"]]
var wm:Control
var wall:TextureRect
var workspace:Control
var chooser:OptionButton
var code:CodeEdit
var status:Label
var create_button:Button
var stop_button:Button
var target_data:Label
var block_button:Button
var block_event:OptionButton
var block_source:OptionButton
var block_target:OptionButton
var block_field:OptionButton
var block_op:OptionButton
var block_value:LineEdit
var block_timer:LineEdit
var block_add:Button
var block_error:Label
var block_condition:OptionButton
var block_threshold:LineEdit
var program_list:OptionButton
var new_button:Button
var active_id:=0
var list_records:Dictionary={}
var known:Array[Dictionary]=[]
var installed_rule:Dictionary={}
var count:=0
var outcome:=""
var wallpaper_index:=1
func _ready():
	process_mode=Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT);mouse_filter=MOUSE_FILTER_STOP
	hide()
func _label(text:String,pts:=16)->Label:
	var l:=Label.new();l.text=text;Prism.heading(l,pts);return l
func _button(parent:Control,title:String,action:Callable)->Button:
	var b:=Button.new();b.text=title;Prism.button(b);_disabled_skin(b);parent.add_child(b);b.pressed.connect(action);return b
func present(rows:Array[Dictionary],rule:Dictionary,executions:int,last:String,minute:int):
	known=rows;installed_rule=rule.duplicate();count=executions;outcome=last
	for child in get_children():remove_child(child);child.queue_free()
	var shade:=ColorRect.new();shade.color=Color("#53344b76");add_child(shade);shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	workspace=Control.new();add_child(workspace);workspace.set_anchors_and_offsets_preset(PRESET_FULL_RECT);workspace.offset_left=34;workspace.offset_right=-34;workspace.offset_top=28;workspace.offset_bottom=-28;workspace.clip_contents=true
	wall=TextureRect.new();wall.texture=load(WALL_DIR+"wall-%d.webp"%wallpaper_index);wall.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;wall.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED;workspace.add_child(wall);wall.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var clock:=PanelContainer.new();clock.add_theme_stylebox_override("panel",Prism.plate(Color("#fff9fbe0"),Color("#aa78915e"),10,7));workspace.add_child(clock);clock.position=Vector2(18,12);clock.add_child(_label("%02d:%02d"%[minute/60,minute%60],20))
	wm=Windows.new();workspace.add_child(wm);wm.set_anchors_and_offsets_preset(PRESET_FULL_RECT);wm.reserve_dock(97.)
	var dock:=PanelContainer.new();dock.add_theme_stylebox_override("panel",Prism.glass(22,9));workspace.add_child(dock);dock.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM);dock.offset_bottom=-10
	var rail:=HBoxContainer.new();rail.add_theme_constant_override("separation",10);dock.add_child(rail)
	for app in APPS:
		var b:=Button.new();rail.add_child(b);b.custom_minimum_size=Vector2(76,72);Prism.button(b,Color.TRANSPARENT,Color.TRANSPARENT,10,3);b.icon=load(ICON_DIR+app[0]+".png");b.expand_icon=true;b.add_theme_constant_override("icon_max_width",42);b.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER;b.vertical_icon_alignment=VERTICAL_ALIGNMENT_TOP;b.text=app[1];b.add_theme_font_size_override("font_size",12)
		b.disabled=app[0] not in ["scripts","wallpapers"]
		if b.disabled:
			b.tooltip_text="Недоступно";b.modulate.a=.58
			b.add_theme_color_override("font_disabled_color",Prism.INK)
			b.add_theme_stylebox_override("disabled",Prism.plate(Color("#fff4fb44"),Color.TRANSPARENT,10,3))
		else:b.pressed.connect(_app.bind(app[0]))
	dock.resized.connect(func():dock.position.x=(workspace.size.x-dock.size.x)*.5;dock.position.y=workspace.size.y-dock.size.y-10.)
	var close:=_button(self,"×",func():dismissed.emit());close.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT);close.offset_left=-31;close.offset_right=-2;close.offset_top=2;close.offset_bottom=30
	show();_app("scripts")
func route_pointer(event:InputEventMouse)->bool:
	return is_instance_valid(wm) and wm.pointer(event)
func _app(id:String):
	if is_instance_valid(wm.window_for(id)):
		wm.focus_app(id);return
	var screen:Vector2=workspace.size
	var win:Control=wm.spawn(id,"Скрипты" if id=="scripts" else "Обои",load(ICON_DIR+id+".png"),Color("#e2c6f6"),Vector2(minf(790.,screen.x-90.),minf(460.,screen.y-150.)),Vector2(440.,260.))
	if id=="wallpapers":
		for i in range(1,6):
			var b:=_button(win.body,["Утро в лаборатории","Световая призма","Лаборатория над облаками","Снежная капсула","Ночная звёздная карта"][i-1],_wallpaper.bind(i))
			b.icon=load(WALL_DIR+"wall-%d.webp"%i);b.expand_icon=true;b.add_theme_constant_override("icon_max_width",84);b.custom_minimum_size.y=58
		return
	win.body.add_child(_label("Мои скрипты",22))
	var library:=HBoxContainer.new();win.body.add_child(library)
	program_list=OptionButton.new();Prism.button(program_list);library.add_child(program_list);program_list.size_flags_horizontal=SIZE_EXPAND_FILL
	program_list.item_selected.connect(func(i:int):
		if program_list.get_item_id(i)==0:new_requested.emit()
		else:program_selected.emit(program_list.get_item_id(i)))
	new_button=_button(library,"+",func():new_requested.emit())
	var split:=HBoxContainer.new();split.add_theme_constant_override("separation",16);win.body.add_child(split);split.size_flags_vertical=SIZE_EXPAND_FILL
	var left:=VBoxContainer.new();left.custom_minimum_size.x=204;split.add_child(left)
	left.add_child(_label("Участники",16));left.add_child(Prism.divider());left.add_child(_label("Кто",14))
	chooser=OptionButton.new();Prism.button(chooser);left.add_child(chooser)
	for row in known:chooser.add_item("%s · %s"%[row.name,str(row.id).trim_prefix("MEADOWS_")])
	target_data=_label("",14);left.add_child(target_data);target_data.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	block_button=_button(left,"+ Правило",_open_blocks)
	code=CodeEdit.new();split.add_child(code);code.custom_minimum_size.y=180;code.size_flags_horizontal=SIZE_EXPAND_FILL
	code.add_theme_font_override("font",preload("res://assets/meadows_slice/ui/font/CodeMono.ttf"));code.add_theme_font_size_override("font_size",15)
	code.add_theme_stylebox_override("normal",Prism.plate(Color("#f4edf9"),Prism.EDGE,14,9));code.add_theme_color_override("font_color",Prism.INK);code.add_theme_color_override("caret_color",Prism.INK)
	var syntax:=CodeHighlighter.new();syntax.number_color=Color("#ac438b");syntax.symbol_color=Color("#7762a5")
	for token in ["NAME","BIND","ON","NOTEBOOK","WHEN","EVERY","IF","END","LUNA","FOX","HEAL","SLEEP","WAKE"]:syntax.add_keyword_color(token,Color("#8234ab"))
	code.syntax_highlighter=syntax
	chooser.item_selected.connect(_choose)
	if not known.is_empty():_choose(0);_seed(0)
	if not installed_rule.is_empty():code.text=installed_rule.source
	var actions:=HBoxContainer.new();win.body.add_child(actions);create_button=_button(actions,"Создать",func():install_requested.emit(code.text));stop_button=_button(actions,"Остановить",func():
		if installed_rule.get("enabled",false):stop_requested.emit()
		else:resume_requested.emit())
	Prism.button(create_button,Prism.SELECTED);create_button.disabled=known.is_empty();stop_button.disabled=installed_rule.is_empty();stop_button.text="Остановить" if installed_rule.get("enabled",false) else "Запустить"
	refresh_programs(list_records,active_id)
	status=_label("",14);win.body.add_child(status);result(_report())
func _wallpaper(i:int):
	wallpaper_index=i;wall.texture=load(WALL_DIR+"wall-%d.webp"%i)
func _choose(index:int):
	if index<0 or index>=known.size():return
	var row:=known[index]
	target_data.text="Здоровье  %s\nSIZE  %s\nSPEED  %s\nGRAVITY_SCALE  %s"%[row.health,row.size,row.speed,row.gravity]
func _seed(index:int):
	if index<0 or index>=known.size():return
	var row:=known[index]
	code.text='NAME "Прыжок"\nBIND FOX = "%s"\nON NOTEBOOK\n\nWHEN LUNA.JUMP\n    FOX.SIZE = %s\nEND'%[row.id,row.size]
func _report()->String:return (outcome if not outcome.is_empty() else "Нет активной программы")+(" · запусков: %d"%count if not installed_rule.is_empty() else "")
func result(message:String):
	if is_instance_valid(status):status.text=message
func installed(rule:Dictionary,executions:int,last:String):
	installed_rule=rule.duplicate();count=executions;outcome=last
	if is_instance_valid(stop_button):stop_button.disabled=installed_rule.is_empty();stop_button.text="Остановить" if installed_rule.get("enabled",false) else "Запустить"
	if is_instance_valid(create_button):create_button.text="Создать" if installed_rule.is_empty() else "Сохранить"
	result(_report())

func refresh_programs(records:Dictionary,selected:int):
	list_records=records;active_id=selected
	if not is_instance_valid(program_list):return
	program_list.clear();program_list.add_item("Новый скрипт",0)
	for id in records:
		var p:Dictionary=records[id];program_list.add_item(("●  " if p.enabled else "○  ")+str(p.name),id)
		if id==selected:program_list.select(program_list.item_count-1)
func load_draft():
	if not known.is_empty() and is_instance_valid(chooser):_seed(chooser.selected if chooser.selected>=0 else 0)

func _options(parent:Control,values:Array)->OptionButton:
	var choice:=OptionButton.new();Prism.button(choice);_disabled_skin(choice);parent.add_child(choice);choice.size_flags_horizontal=SIZE_EXPAND_FILL
	for value in values:choice.add_item(str(value))
	return choice
func _open_blocks():
	if known.is_empty():return
	if is_instance_valid(wm.window_for("rule")):wm.focus_app("rule");return
	var win:Control=wm.spawn("rule","Новое правило",load(ICON_DIR+"scripts.png"),Color("#e2c6f6"),Vector2(510,450),Vector2(450,380))
	var sources:Array=["Луна"]
	for row in known:sources.append("%s · %s"%[row.name,str(row.id).trim_prefix("MEADOWS_")])
	win.body.add_child(_label("Когда",16));var trigger:=HBoxContainer.new();win.body.add_child(trigger)
	block_source=_options(trigger,sources);block_event=_options(trigger,["Прыгает","Приземляется","Получает урон","Лечится","Засыпает","Просыпается","Таймер (сек.)"]);block_timer=_number(trigger,"3",48);block_timer.hide()
	block_event.item_selected.connect(func(i:int):block_timer.visible=i==6;block_source.disabled=i==6)
	win.body.add_child(_label("Кто",16));block_target=_options(win.body,sources.slice(1));block_target.select(maxi(0,chooser.selected))
	win.body.add_child(_label("Что делает",16));var action:=HBoxContainer.new();win.body.add_child(action)
	block_field=_options(action,["Размер","Скорость","Гравитация","Масса","Лечение","Сон","Пробуждение"]);block_op=_options(action,["=","+","-","*","/"]);block_value=_number(action,"1",58)
	var cond:=HBoxContainer.new();win.body.add_child(cond);block_condition=_options(cond,["Без условия","Здоровье <","Здоровье >"]);block_threshold=_number(cond,"95",60);block_threshold.hide();block_condition.item_selected.connect(func(i:int):block_threshold.visible=i>0)
	block_add=_button(win.body,"Добавить",_append_block);Prism.button(block_add,Prism.SELECTED);block_error=_label("",14);win.body.add_child(block_error)
func _alias_for_id(id:String,source:String)->String:
	var rx:=RegEx.create_from_string('(?m)^BIND ([A-Z][A-Z0-9_]*) = "'+id+'"$');var match_id:=rx.search(source)
	if match_id!=null:return match_id.get_string(1)
	return "BODY_"+id.trim_prefix("MEADOWS_")
func _append_block():
	if not is_instance_valid(code) or block_target.selected<0:return
	var target_id:=str(known[block_target.selected].id);var source:=code.text.strip_edges()
	var target:=_alias_for_id(target_id,source)
	if not source.contains('BIND '+target+' = "'+target_id+'"'):source=source.replace("ON NOTEBOOK",'BIND %s = "%s"\nON NOTEBOOK'%[target,target_id])
	var actor:="LUNA"
	if block_source.selected>0 and block_event.selected!=6:
		var id:=str(known[block_source.selected-1].id);actor=_alias_for_id(id,source)
		if not source.contains('BIND '+actor+' = "'+id+'"'):source=source.replace("ON NOTEBOOK",'BIND %s = "%s"\nON NOTEBOOK'%[actor,id])
	var event:String=["JUMP","LAND","HURT","HEAL","SLEEP","WAKE","TIMER"][block_event.selected]
	var raw:=block_value.text.strip_edges();var line:="WHEN %s.%s"%[actor,event]
	if event=="TIMER":line="EVERY %s SECONDS"%block_timer.text.strip_edges()
	var field:String=["SIZE","SPEED","GRAVITY_SCALE","MASS","HEAL","SLEEP","WAKE"][block_field.selected]
	var act:="%s.%s %s %s"%[target,field,block_op.get_item_text(block_op.selected),raw]
	if field=="HEAL":act="%s.HEAL(%s)"%[target,raw]
	if field in ["SLEEP","WAKE"]:act="%s.%s()"%[target,field]
	if block_condition.selected>0:
		line+="\n    IF %s.HEALTH %s %s\n        %s\n    END"%[target,"<" if block_condition.selected==1 else ">",block_threshold.text,act]
	else:line+="\n    "+act
	var composed:=source+"\n\n"+line+"\nEND"
	var available:Dictionary={}
	for row in known:available[row.id]=true
	var check:=preload("res://mechanics/notebook_language_3d.gd").parse(composed,available)
	if not check.ok:block_error.text=check.reason;return
	code.text=composed;wm.close_app("rule");wm.focus_app("scripts")

func _disabled_skin(control:Button):
	control.add_theme_stylebox_override("disabled",Prism.plate(Color("#f4eaf5"),Prism.EDGE,13,8))
	control.add_theme_color_override("font_disabled_color",Prism.MUTED.lightened(.25))
func _number(parent:Control,value:String,width:float)->LineEdit:
	var input:=LineEdit.new();input.text=value;input.custom_minimum_size.x=width;input.alignment=HORIZONTAL_ALIGNMENT_CENTER;parent.add_child(input)
	input.add_theme_stylebox_override("normal",Prism.plate(Color("#f4edf9"),Prism.EDGE,10,7))
	input.add_theme_stylebox_override("focus",Prism.plate(Color.TRANSPARENT,Prism.VIOLET,10,0))
	input.add_theme_color_override("font_color",Prism.INK);input.add_theme_color_override("caret_color",Prism.INK);input.add_theme_color_override("selection_color",Prism.SELECTED)
	input.add_theme_color_override("font_selected_color",Prism.INK)
	return input
