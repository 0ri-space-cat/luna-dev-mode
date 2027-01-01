extends VBoxContainer
## Adaptation of F6 meadow_notebook.gd Crystal workbench presentation. The
## same finite document AST powers real 3D actors; UI does not execute code.
signal back_requested
signal install_requested(source:String)
signal world_pick_requested(species:String,slot:String)
const Prism=preload("res://ui/meadows_slice/meadow_yuki_prism.gd")
const Language=preload("res://mechanics/notebook_language_3d.gd")
const SmallArt=preload("res://scripts/meadows/meadow_small_art.gd")
const CODE_MONO=preload("res://assets/meadows_slice/ui/font/CodeMono.ttf")
const Params=preload("res://scripts/skeleton/entity_parameters_2d.gd")
const KNOB=preload("res://assets/meadows_slice/ui/hack/slider-knob.png")
const CLOSE_ART=preload("res://assets/meadows_slice/ui/notebook/button_close.svg")
const CODE_ART=preload("res://assets/meadows_slice/ui/notebook/button_code.svg")
const SHEET=preload("res://assets/meadows_slice/ui/notebook/glyphs.svg")
const INK=Color("#48283c")
const ROSE=Color("#f3a5c5")
const WHITE=Color("#fffafd")
const EDGE=Color("#d28ba9")
const KEYS=["asleep","size","color","gravity_scale","alive","health","mass","bounciness","speed","jump","time","cats","ai_enabled","control_source","sense_range","behavior_mode","target_group","follow_distance","run_up_distance","pounce_power","luna_relation","rideable","pickable","edible","portions","mana","stamina","zoom","slot_capacity","collision"]
const ART={"events":preload("res://assets/meadows_slice/ui/notebook/approved/icons/events.png"),"creatures":preload("res://assets/meadows_slice/ui/notebook/approved/icons/creatures.png"),"objects":preload("res://assets/meadows_slice/ui/notebook/approved/icons/items.png"),"commands":preload("res://assets/meadows_slice/ui/notebook/approved/icons/actions.png"),"parameters":preload("res://assets/meadows_slice/ui/notebook/approved/icons/parameters.png"),"throw":preload("res://assets/meadows_slice/ui/notebook/approved/icons/throw.png"),"jump":preload("res://assets/meadows_slice/ui/notebook/approved/icons/jump.png"),"time":preload("res://assets/meadows_slice/ui/notebook/approved/icons/timer.png"),"interact":preload("res://assets/meadows_slice/ui/notebook/approved/icons/interact.png"),"attack":preload("res://assets/meadows_slice/ui/notebook/approved/icons/attack.png")}
const BLOCKS={"events":[Color("#ffd58b"),Color("#be833d")],"commands":[Color("#edafe0"),Color("#a55796")],"parameters":[Color("#cfb8f4"),Color("#896bb7")],"creatures":[Color("#a9e3cf"),Color("#589b86")],"objects":[Color("#bde0fb"),Color("#588cba")]}
const EVENTS={"JUMP":"Прыжок","LAND":"Приземление","HURT":"Потеря здоровья","HEAL":"Восстановление здоровья","SLEEP":"Засыпание","WAKE":"Пробуждение","TIMER":"Таймер","DROP":"После броска","PICKUP":"Подбор предмета","ITEM_LAND":"Касание земли предметом","THROW":"Начало броска"}
const FIELD_NAMES={"size":"Размер","speed":"Скорость","gravity_scale":"Гравитация","mass":"Вес","asleep":"Сон","ai_enabled":"Своя воля","pickable":"Можно поднять","rideable":"Верхом","alive":"Жизнь","health":"Здоровье","wait":"Подождать","airborne":"В воздухе"}
const SPECIES_NAMES={"FOX":["Лисичка","Все лисички в Этернии","Все лисички на экране","Одна лисичка"],"TURTLE":["Черепашка","Все черепашки в Этернии","Все черепашки на экране","Одна черепашка"],"AXOLOTL":["Аксолотль","Все аксолотли в Этернии","Все аксолотли на экране","Один аксолотль"],"CAT":["Кошка","Все кошки в Этернии","Все кошки на экране","Одна кошка"]}
var doc:Dictionary={}
var known:Array[Dictionary]=[]
var available:Dictionary={}
var window:Control
var footer:Control
var editor:CodeEdit
var preview:CodeEdit
var code_mode:=false
var editing:=false
var baseline_source:=""
var rule_index:=0
var else_view:=false
var toolbox_tab:="events"
var selected_card:=""
var error:Label
var install_button:Button
var name_entry:LineEdit
var controls:Dictionary={}
var icons:Dictionary={}
var parameters:=Params.new()
var picker:PanelContainer
var _pending_group:=false
var _pending_host:=false
var _pending_host_event:=""
func setup(win:Control,rows:Array[Dictionary],source:String,existing:bool):
	window=win;footer=win.footer;known=rows;editing=existing;add_theme_constant_override("separation",9);tree_exiting.connect(func():if is_instance_valid(picker):picker.queue_free())
	for row in rows:available[row.id]="carrier" if row.get("carrier",false) else true
	if source.is_empty():doc={"name":"","bindings":{},"rules":[_empty_rule()]}
	else:
		var parsed:=Language.parse(source,available)
		if parsed.ok:
			doc=parsed
			if existing:baseline_source=Language.encode(parsed)
		else:doc={"name":"","bindings":{},"rules":[_empty_rule()]};code_mode=true
	for r in doc.rules:
		r.target=r.actions[0].target if not r.actions.is_empty() else ""
		r.conditions=Language.guards(r).duplicate(true);r.guard=r.conditions[0].duplicate() if not r.conditions.is_empty() else {};r.otherwise=r.get("otherwise",[])
	_rebuild()
	if code_mode and not source.is_empty():editor.text=source
func sleep_reference():
	doc={"name":"Сонная лисичка","carrier":"NOTEBOOK","bindings":{},"rules":[{"source":"","event":"DROP","period":5.,"unit":"MINUTES","target":"","guard":{},"conditions":[],"otherwise":[],"actions":[{"target":"","field":"asleep","op":"=","value":true,"condition":{}}]}]};code_mode=false;_rebuild()
func _empty_rule()->Dictionary:return {"source":"","event":"","period":5.,"unit":"MINUTES","target":"","guard":{},"conditions":[],"actions":[],"otherwise":[]}
func _r()->Dictionary:return doc.rules[rule_index]
func _branch()->Array:return _r().otherwise if else_view else _r().actions
func _repeat_key()->String:return "otherwise_repeat" if else_view else "repeat"
func _skin(fill:Color,edge:Color,radius:=8)->StyleBoxFlat:
	var s:=StyleBoxFlat.new();s.bg_color=fill;s.border_color=edge;s.set_border_width_all(1);s.set_corner_radius_all(radius);s.content_margin_top=6;s.content_margin_bottom=6;s.content_margin_left=10;s.content_margin_right=10;return s
func _clear(node:Node):
	for child in node.get_children():node.remove_child(child);child.queue_free()
func _label(text:String,pts:=14)->Label:
	var l:=Label.new();l.text=text;l.add_theme_font_size_override("font_size",pts);l.add_theme_color_override("font_color",Prism.INK);l.mouse_filter=MOUSE_FILTER_IGNORE;return l
func _button(id:String,caption:String,parent:Control,action:Callable,strong:=false,art:Texture2D=null)->Button:
	var b:=Button.new();b.text=caption;b.icon=art;b.add_theme_constant_override("icon_max_width",32);b.custom_minimum_size.y=36;b.add_theme_font_size_override("font_size",16)
	for state in ["font_color","font_pressed_color","font_hover_color","font_focus_color","font_disabled_color"]:b.add_theme_color_override(state,INK)
	b.add_theme_stylebox_override("normal",_skin(ROSE if strong else Color("#fff1f8"),EDGE));b.add_theme_stylebox_override("disabled",_skin(ROSE if strong else Color("#fff1f8"),EDGE));b.add_theme_stylebox_override("hover",_skin(Color("#f8c5dd"),EDGE));b.add_theme_stylebox_override("pressed",_skin(Color("#ec9cbe"),EDGE));b.add_theme_stylebox_override("focus",_skin(Color.TRANSPARENT,Color("#ac537c")))
	if action.is_valid():b.pressed.connect(action,CONNECT_DEFERRED)
	parent.add_child(b);controls[id]=b;return b
func _desktop_button(id:String,caption:String,parent:Control,action:Callable,active:=false,art:Texture2D=null)->Button:
	var b:=_button(id,caption,parent,action,false,art);Prism.button(b,Prism.SELECTED if active else Prism.PAPER);b.add_theme_constant_override("icon_max_width",21);b.add_theme_font_size_override("font_size",14);b.custom_minimum_size.y=34;return b
func _picture(parent:Control,art:Texture2D,edge:int)->TextureRect:
	var pic:=TextureRect.new();pic.texture=art;pic.custom_minimum_size=Vector2(edge,edge);pic.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;pic.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;pic.size_flags_vertical=SIZE_SHRINK_CENTER;pic.mouse_filter=MOUSE_FILTER_IGNORE;parent.add_child(pic);return pic
func _icon(key:String)->Texture2D:
	if ART.has(key):return ART[key]
	if icons.has(key):return icons[key]
	var i:=KEYS.find(key);if i<0:i=KEYS.find("alive")
	var art:=AtlasTexture.new();art.atlas=SHEET;art.region=Rect2((i%6)*192,floori(i/6.)*192,192,192);art.filter_clip=true;icons[key]=SmallArt.sampling_texture(art);return icons[key]
func _species_icon(species:String)->Texture2D:
	match species:
		"FOX":return preload("res://assets/meadows_slice/ui/minimap/stickers_02/fox.svg")
		"TURTLE":return preload("res://assets/meadows_slice/ui/minimap/stickers_02/turtle-gold.png")
		"CAT":return preload("res://assets/meadows_slice/ui/minimap/clean/cat.svg")
	return ART.creatures
func _complete()->bool:
	for r in doc.rules:
		if str(r.event).is_empty() or (r.event!="TIMER" and str(r.source).is_empty()) or str(r.target).is_empty() or r.actions.is_empty():return false
	return Language.parse(Language.encode(doc),available).ok
func _source()->String:
	if _complete():return _annotate_bindings(Language.encode(doc))
	var lines:PackedStringArray=['NAME '+JSON.stringify(str(doc.name))]
	for alias in doc.bindings:lines.append('BIND %s = %s'%[alias,JSON.stringify(doc.bindings[alias])])
	lines.append("ON "+str(doc.get("carrier","NOTEBOOK")))
	for r in doc.rules:
		var owner:String=str(r.source)
		if owner.is_empty() and r.event in ["DROP","THROW","PICKUP"]:owner="SELF"
		lines.append("");lines.append("EVERY %d %s"%[int(r.period),r.get("unit","MINUTES")] if r.event=="TIMER" else ("WHEN" if str(r.event).is_empty() else "WHEN "+(owner+"." if not owner.is_empty() else "")+str(r.event)))
		if r.actions.is_empty():
			if not str(r.target).is_empty():lines.append("   TARGET "+r.target)
		else:
			var tmp:Dictionary={"name":doc.name,"bindings":doc.bindings,"carrier":doc.get("carrier","NOTEBOOK"),"rules":[r]};var text:=Language.encode(tmp);var start:=text.find("\n",text.find("\n\n")+2);lines.append(text.substr(start+1).trim_suffix("\nEND").replace("   .","   ") if str(r.target).is_empty() else text.substr(start+1).trim_suffix("\nEND"))
		lines.append("END")
	return _annotate_bindings("\n".join(lines))
func _annotate_bindings(raw:String)->String:
	var lines:=raw.split("\n")
	for i in lines.size():
		if not lines[i].begins_with("BIND "):continue
		var alias:=lines[i].get_slice(" ",1)
		var label:=_binding_caption(alias)
		if not label.is_empty():lines[i]+="  # "+label.replace("\n"," ").replace("\r"," ")
	return "\n".join(lines)
func _sync_rule(r:Dictionary):
	if not r.has("conditions"):r.conditions=[] if r.guard.is_empty() else [r.guard.duplicate()]
	for c in r.conditions:c.target=r.target
	r.guard=r.conditions[0].duplicate() if not r.conditions.is_empty() else {}
	for a in r.actions+r.get("otherwise",[]):
		a.target=r.target;a.condition=r.guard.duplicate()
func _rebuild():
	if is_instance_valid(picker):picker.queue_free()
	_clear(self);_clear(footer);controls.clear();picker=null;preview=null;editor=null
	var title:=HBoxContainer.new();title.add_theme_constant_override("separation",9);add_child(title);var back:=_button("back","‹  Все скрипты",title,func():back_requested.emit());back.custom_minimum_size.x=130
	if code_mode:
		var heading:=_label(str(doc.name) if not str(doc.name).is_empty() else "Новый скрипт",19);Prism.heading(heading,19);heading.size_flags_horizontal=SIZE_EXPAND_FILL;title.add_child(heading)
	else:
		name_entry=LineEdit.new();name_entry.text=str(doc.name);name_entry.placeholder_text="Новый скрипт";name_entry.max_length=48;name_entry.size_flags_horizontal=SIZE_EXPAND_FILL;name_entry.add_theme_font_size_override("font_size",19);name_entry.add_theme_color_override("font_color",Color("#48283c"));name_entry.add_theme_color_override("font_placeholder_color",Color("#48283c"));name_entry.add_theme_stylebox_override("normal",_skin(Color.TRANSPARENT,Color.TRANSPARENT,5));name_entry.add_theme_stylebox_override("focus",_skin(Color("#fff0f7"),EDGE,5));title.add_child(name_entry);name_entry.text_changed.connect(func(v:String):doc.name=v;_refresh_preview());name_entry.text_submitted.connect(func(_v:String):name_entry.release_focus())
	if doc.get("carrier","NOTEBOOK")!="NOTEBOOK":
		for rr in known:
			if rr.id==doc.bindings[doc.carrier] and rr.get("icon")!=null:_picture(title,rr.icon,36);break
	if not code_mode:
		var switcher:=PanelContainer.new();switcher.add_theme_stylebox_override("panel",Prism.plate(Color("#eaddf0"),Color.TRANSPARENT,11,3));title.add_child(switcher);var tabs:=HBoxContainer.new();tabs.add_theme_constant_override("separation",2);switcher.add_child(tabs)
		var blocks:=_desktop_button("blocks","Блоки",tabs,Callable(),true);blocks.focus_mode=FOCUS_NONE;blocks.custom_minimum_size.y=30;Prism.button(blocks,Color.WHITE,Color("#f5edf8"),8,4)
		var code:=_desktop_button("code","Код",tabs,_switch_mode.bind(true));code.custom_minimum_size.y=30;Prism.button(code,Color("#eaddf0"),Color.TRANSPARENT,8,4)
	if code_mode:
		editor=CodeEdit.new();editor.text=_source();editor.size_flags_vertical=SIZE_EXPAND_FILL;editor.custom_minimum_size.y=clampf(window.size.y-172.,170.,440.);_style_code(editor,false);add_child(editor)
		var field:=editor
		var fit:=func():field.custom_minimum_size.y=clampf(window.size.y-172.,170.,440.)
		window.resized.connect(fit);field.tree_exiting.connect(func():
			if is_instance_valid(window) and window.resized.is_connected(fit):window.resized.disconnect(fit))
	else:
		var workspace:=HBoxContainer.new();workspace.add_theme_constant_override("separation",10);workspace.size_flags_vertical=SIZE_EXPAND_FILL;workspace.custom_minimum_size.y=251;add_child(workspace);_toolbox(workspace);var cards:=_workbench_surface(workspace);_show_cards(cards);_preview(workspace)
	var foot:=HBoxContainer.new();foot.add_theme_constant_override("separation",7);footer.add_child(foot);footer.show()
	if not code_mode:
		if doc.rules.size()>1:
			for i in doc.rules.size():_desktop_button("rule_"+str(i),str(i+1),foot,_select_rule.bind(i),i==rule_index)
			_desktop_button("remove_rule","−",foot,_remove_rule)
		if doc.rules.size()<5:_desktop_button("add_rule","+ Правило" if doc.rules.size()==1 else "+",foot,_add_rule)
	var gap:=Control.new();gap.size_flags_horizontal=SIZE_EXPAND_FILL;foot.add_child(gap);error=_label("",12);foot.add_child(error)
	if code_mode:
		var done:=_button("blocks","К блокам",foot,_switch_mode.bind(false));Prism.button(done)
	install_button=_button("install","Сохранить" if editing else "Создать",foot,_install,true);install_button.custom_minimum_size=Vector2(126,39)
	var styles={"normal":Color("#a383d5"),"hover":Color("#b699e2"),"pressed":Color("#9371c6"),"disabled":Color("#e5d8f1")}
	for state in styles:
		var s:=_skin(styles[state],Color("#9774c8") if state!="disabled" else Color("#dccbeb"),12);s.border_width_bottom=3;install_button.add_theme_stylebox_override(state,s)
	for state in ["font_color","font_pressed_color","font_hover_color","font_focus_color"]:install_button.add_theme_color_override(state,Color.WHITE)
	install_button.add_theme_color_override("font_disabled_color",Color("#987eaa"));install_button.add_theme_font_size_override("font_size",15);install_button.add_theme_stylebox_override("focus",_skin(Color.TRANSPARENT,Color("#7954b1"),12));_refresh_preview()
	if code_mode:
		install_button.custom_minimum_size=Vector2(0,36);Prism.button(install_button,Prism.SELECTED,Prism.VIOLET);editor.text_changed.connect(_refresh_preview)
func _style_code(c:CodeEdit,readonly:bool):
	c.editable=not readonly;c.gutters_draw_line_numbers=true;c.wrap_mode=TextEdit.LINE_WRAPPING_BOUNDARY;c.add_theme_font_override("font",CODE_MONO);c.add_theme_font_size_override("font_size",13 if readonly else 15);c.add_theme_color_override("font_color",Color("#483451"));c.add_theme_color_override("font_readonly_color",Color("#483451"));c.add_theme_color_override("background_color",Color.TRANSPARENT);c.add_theme_color_override("line_number_color",Color("#956f9e"));c.add_theme_color_override("caret_color",Prism.INK);c.add_theme_color_override("current_line_color",Color("#f3e7f6"));c.highlight_current_line=not readonly;c.add_theme_constant_override("line_spacing",3)
	var page:=Prism.plate(Color("#fffaffd9"),Color.TRANSPARENT,12,8);page.corner_radius_top_left=0;page.corner_radius_top_right=0;c.add_theme_stylebox_override("normal",page);c.add_theme_stylebox_override("read_only",page)
	if not readonly:
		c.add_theme_font_size_override("font_size",15 if get_viewport_rect().size.y>=740 else 13);c.add_theme_color_override("font_color",INK);c.add_theme_color_override("line_number_color",Color("#956987"));c.add_theme_constant_override("line_spacing",2);c.add_theme_stylebox_override("normal",_skin(Color("#fdf9fdf3"),Color("#dfcbe8"),14));c.indent_automatic=true;c.indent_use_spaces=true;c.indent_size=3
	var high:=CodeHighlighter.new()
	for word in ["NAME","BIND","ON","WHEN","IF","ELSE","WAIT","REPEAT","AND","END","EVERY","MINUTES","SECONDS","TARGET"]:high.add_keyword_color(word,Color("#a23176"))
	for word in ["NOTEBOOK","SCREEN","WORLD","GROUP","CAT","LUNA","FOX","TURTLE","DONUT"]:high.add_keyword_color(word,Color("#226385"))
	high.number_color=Color("#187657");high.symbol_color=Color("#48283c")
	for word in ["DROP","THROW","LAND","PICKUP","HURT","JUMPED"]:high.add_keyword_color(word,Color("#925a21"))
	for word in ["SPAWN","HEAL","JUMP","SLEEP","WAKE","SET"]:high.add_keyword_color(word,Color("#157568"))
	for word in ["GRAVITY_SCALE","HEALTH","ASLEEP","BASE_COLOR","SIZE","IS_AIRBORNE","IS_ASLEEP","IS_ALIVE","SPEED","MOVE_SPEED","MASS","AI_ENABLED","PICKABLE","RIDEABLE"]:high.add_keyword_color(word,Color("#6545a0"))
	for word in ["ON","OFF","TRUE","FALSE"]:high.add_keyword_color(word,Color("#187657"))
	high.add_color_region("#","",Color("#7f6a82"),true);high.add_color_region('"','"',Color("#236d70"));c.syntax_highlighter=high
func _preview(workspace:HBoxContainer):
	var panel:=PanelContainer.new();panel.name="CrystalCodePanel";panel.custom_minimum_size.x=248;panel.size_flags_horizontal=SIZE_EXPAND_FILL;panel.size_flags_vertical=SIZE_EXPAND_FILL;panel.add_theme_stylebox_override("panel",Prism.plate(Color("#fbf5fdf0"),Color("#ddcbe6"),15,1));workspace.add_child(panel)
	var stack:=VBoxContainer.new();stack.add_theme_constant_override("separation",0);panel.add_child(stack);var ribbon:=PanelContainer.new();var skin:=Prism.plate(Color("#f1e7f7"),Color("#e7d6ef"),13,9);skin.corner_radius_bottom_left=0;skin.corner_radius_bottom_right=0;ribbon.add_theme_stylebox_override("panel",skin);stack.add_child(ribbon);var head:=HBoxContainer.new();head.add_theme_constant_override("separation",8);ribbon.add_child(head);_picture(head,CODE_ART,21);var h:=_label("Код сценария",14);Prism.heading(h,14);h.add_theme_color_override("font_color",Color("#7b5f96"));h.size_flags_horizontal=SIZE_EXPAND_FILL;head.add_child(h)
	preview=CodeEdit.new();preview.name="CrystalCodePreview";preview.size_flags_vertical=SIZE_EXPAND_FILL;preview.custom_minimum_size.y=180;_style_code(preview,true);stack.add_child(preview)
	var adapt:=func():panel.visible=window.size.x>=750.
	window.resized.connect(adapt);panel.tree_exiting.connect(func():
		if is_instance_valid(window) and window.resized.is_connected(adapt):window.resized.disconnect(adapt))
	adapt.call()
func _refresh_preview():
	if is_instance_valid(preview):preview.text=_source()
	if is_instance_valid(install_button):
		var raw:String=editor.text if code_mode and is_instance_valid(editor) else _source();var parsed:=Language.parse(raw,available)
		install_button.disabled=not parsed.ok or (editing and not baseline_source.is_empty() and Language.encode(parsed)==baseline_source)
func _switch_mode(to_code:bool):
	if to_code==code_mode:return
	if code_mode:
		var parsed:=Language.parse(editor.text,available)
		if not parsed.ok:error.text=parsed.reason;return
		doc=parsed
		for r in doc.rules:r.target=r.actions[0].target;r.conditions=Language.guards(r).duplicate(true);r.guard=r.conditions[0].duplicate() if not r.conditions.is_empty() else {};r.otherwise=r.get("otherwise",[])
		rule_index=mini(rule_index,doc.rules.size()-1);else_view=false
	code_mode=to_code;_rebuild()
func accept_saved(source:String):
	var parsed:=Language.parse(source,available)
	if not parsed.ok:return
	baseline_source=Language.encode(parsed);editing=true;install_button.text="Сохранить";_refresh_preview()
func _install():
	var source:=editor.text if code_mode else _source();var parsed:=Language.parse(source,available)
	if not parsed.ok:error.text=parsed.reason;return
	install_requested.emit(source)
func _select_rule(i:int):rule_index=i;else_view=false;_rebuild()
func _add_rule():
	if doc.rules.size()>=5:return
	doc.rules.append(_empty_rule());rule_index=doc.rules.size()-1;else_view=false;toolbox_tab="events";_rebuild()
func _remove_rule():
	if doc.rules.size()<=1:return
	doc.rules.remove_at(rule_index);rule_index=mini(rule_index,doc.rules.size()-1);else_view=false;_rebuild()
func _workbench_surface(parent:Control)->VBoxContainer:
	var body:=HBoxContainer.new();body.size_flags_horizontal=SIZE_EXPAND_FILL;body.add_theme_constant_override("separation",8);parent.add_child(body)
	var track:=Control.new();track.mouse_filter=MOUSE_FILTER_IGNORE;track.custom_minimum_size.x=18;body.add_child(track)
	var cards:=VBoxContainer.new();cards.mouse_filter=MOUSE_FILTER_IGNORE;cards.size_flags_horizontal=SIZE_EXPAND_FILL;cards.size_flags_vertical=SIZE_SHRINK_CENTER;cards.add_theme_constant_override("separation",12);body.add_child(cards)
	track.draw.connect(func():
		if cards.get_child_count()<3:return
		var ys:Array[float]=[]
		for child in cards.get_children():
			var lane:Control=child.get_child(0);ys.append(cards.position.y+child.position.y+lane.position.y+lane.size.y*.5)
		track.draw_line(Vector2(9,ys[0]),Vector2(9,ys[2]),Color("#d9b8d5"),3,true)
		var tones=[Color("#c18b62"),Color("#bf78a0"),Color("#9580bb")]
		for i in range(3):track.draw_circle(Vector2(9,ys[i]),7,tones[i],true,-1,true);track.draw_circle(Vector2(9,ys[i]),3,Color("#fff6fb"),true,-1,true))
	cards.sort_children.connect(track.queue_redraw);cards.resized.connect(track.queue_redraw);body.resized.connect(track.queue_redraw);return cards
func _display_number(v:Variant)->String:return String.num(float(v),4).replace(".",",")
func _describe(a:Dictionary)->String:
	if a.op=="WAIT":return "Подождать %d с"%int(a.value)
	if a.op=="HEAL":return "Лечится на %d"%int(a.value)
	if a.field=="asleep":return "Засыпает" if a.value else "Просыпается"
	if a.field=="gravity_scale" and a.op=="=":return "Невесомость" if is_zero_approx(float(a.value)) else "Гравитация меняется на "+_display_number(a.value)
	var name:String=FIELD_NAMES.get(a.field,a.field)
	if a.value is bool:return name+(" · Да" if a.value else " · Нет")
	if a.op!="=":return name+" "+str({"+":"+","-":"−","*":"×","/":"÷"}.get(a.op,a.op))+" "+_display_number(a.value)
	return name+ (" = " if a.field=="size" else "  ")+_display_number(a.value)
func _guard_name(c:Dictionary)->String:
	if c.field=="asleep":return "спит" if bool(c.value)!=(c.op=="!=") else "бодрствует"
	if c.field=="alive":return "жив" if bool(c.value)!=(c.op=="!=") else "мёртв"
	if c.field=="airborne":return "в воздухе" if bool(c.value)!=(c.op=="!=") else "на земле"
	var name:String={"health":"здоровье","speed":"скорость","size":"размер"}.get(c.field,FIELD_NAMES.get(c.field,c.field))
	return "%s %s %s"%[name,c.op,("да" if c.value else "нет") if c.value is bool else _display_number(c.value)]
func _show_cards(parent:VBoxContainer):
	var r:=_r();var when_text:="Выбрать событие";var who:="—";var what:="—";var first:Texture2D;var second:Texture2D;var third:Texture2D
	if not str(r.event).is_empty():
		when_text=("Каждую минуту" if int(r.period)==1 and r.unit=="MINUTES" else "Интервал: %d %s"%[int(r.period),"сек" if r.unit=="SECONDS" else "мин"]) if r.event=="TIMER" else EVENTS.get(r.event,r.event)
		if not str(r.source).is_empty() and r.event!="TIMER":when_text+=": "+("Луна" if r.source=="LUNA" else _name(r.source))
		first=_event_icon(r.event)
		if doc.get("carrier","NOTEBOOK")==r.source and r.event=="LAND":when_text="Касание земли предметом: "+_name(r.source);first=ART.throw
	if not str(r.target).is_empty():
		who=_target_label(r.target);var targets:=Language.selector(r.target,doc.bindings);var species:=""
		if not targets.get("aliases",[]).is_empty():species=_species_for(targets.aliases[0])
		elif not targets.get("scopes",[]).is_empty():species=str(targets.scopes[0]).get_slice("(",1).trim_suffix(")")
		second=_species_icon(species)
	var conditions:=Language.guards(r)
	if not conditions.is_empty():when_text+=" · "+(_guard_name(r.guard) if conditions.size()==1 else "%d условия"%conditions.size())
	if not _branch().is_empty():
		var a:Dictionary=_branch()[0];what=_describe(a)
		if _branch().size()>1:what+=" · +%d"%(_branch().size()-1)
		third=_icon("time") if a.op=="WAIT" else _icon(a.field)
	_crystal_card("when","Когда",when_text,parent,_edit_trigger,Color("#fae3bf"),Color("#c18b62"),first,_condition)
	_crystal_card("target","Цель",who,parent,func():_pick_target(false),Color("#f7dce9"),Color("#bf78a0"),second,func():_pick_target(true))
	_crystal_card("then",("Иначе" if else_view else "Если да") if not conditions.is_empty() and not r.actions.is_empty() else "Результат",what,parent,_edit_actions,Color("#e8dff8"),Color("#9580bb"),third,_pick_action)
func _crystal_card(id:String,caption:String,value:String,parent:VBoxContainer,action:Callable,fill:Color,edge:Color,art:Texture2D,add:Callable):
	var column:=VBoxContainer.new();column.mouse_filter=MOUSE_FILTER_IGNORE;parent.add_child(column);var lane:=HBoxContainer.new();column.add_child(lane)
	var button:=_button(id,"",lane,action);button.size_flags_horizontal=SIZE_EXPAND_FILL;button.custom_minimum_size.y=56 if get_viewport_rect().size.y<740 else 62;button.mouse_default_cursor_shape=CURSOR_POINTING_HAND
	var face:=_skin(fill if art else Color("#fff9fc"),edge if art else Color("#ead1e1"),13);face.content_margin_left=12;face.border_width_bottom=3 if art else 1;button.add_theme_stylebox_override("normal",face);var over:=face.duplicate() as StyleBoxFlat;over.bg_color=face.bg_color.lightened(.12);button.add_theme_stylebox_override("hover",over);button.add_theme_stylebox_override("pressed",over);button.add_theme_stylebox_override("focus",_skin(Color.TRANSPARENT,edge,13))
	button.set_drag_forwarding(func(_at:Vector2):return null,_accept_tool_drop.bind(id),_drop_tool.bind(id))
	var inner:=HBoxContainer.new();inner.mouse_filter=MOUSE_FILTER_IGNORE;inner.add_theme_constant_override("separation",9);button.add_child(inner);inner.set_anchors_and_offsets_preset(PRESET_FULL_RECT);inner.offset_left=11;inner.offset_right=-9;inner.offset_top=5;inner.offset_bottom=-7
	if art:_picture(inner,art,31).name="ValueIcon"
	var text:=VBoxContainer.new();text.mouse_filter=MOUSE_FILTER_IGNORE;text.size_flags_horizontal=SIZE_EXPAND_FILL;text.size_flags_vertical=SIZE_SHRINK_CENTER;text.add_theme_constant_override("separation",1);inner.add_child(text);var title:=_label(caption,11);Prism.heading(title,11);title.add_theme_color_override("font_color",Color("#786582"));text.add_child(title)
	var label:=_label(value,15);Prism.heading(label,15);label.add_theme_color_override("font_color",Color("#483451") if art else Color("#8d7089"));label.size_flags_horizontal=SIZE_EXPAND_FILL;label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;text.add_child(label);if art:button.tooltip_text=label.text
	var plus:=_button("plus_"+id,"+",inner,add);plus.tooltip_text={"when":"Условие","target":"Добавить цель","then":"Добавить действие"}[id];plus.custom_minimum_size=Vector2(25,25);plus.size_flags_vertical=SIZE_SHRINK_CENTER;plus.focus_mode=FOCUS_NONE;plus.add_theme_font_size_override("font_size",16)
	for state in ["normal","hover","pressed"]:
		var cap:=_skin(Color("#ffffffbb") if state=="normal" else Color("#fff7ff"),edge.lightened(.23),9);cap.set_content_margin_all(0);plus.add_theme_stylebox_override(state,cap)
	if id=="then":_branch_switch(lane)
func _branch_switch(parent:Control):
	if not _branch().is_empty():
		var count:int=_r().get(_repeat_key(),1);var repeat_button:=_button("repeat_count","×%d"%count,parent,_repeat_picker,count>1);repeat_button.custom_minimum_size=Vector2(34,28);repeat_button.size_flags_vertical=SIZE_SHRINK_CENTER;repeat_button.add_theme_font_size_override("font_size",12);repeat_button.tooltip_text="Повторить последовательность"
	if _r().actions.is_empty() or Language.guards(_r()).is_empty():return
	var toggle:=_button("toggle_branch","Если да" if else_view else "Иначе",parent,func():else_view=not else_view;_rebuild(),not _r().otherwise.is_empty());toggle.custom_minimum_size=Vector2(62,28);toggle.size_flags_vertical=SIZE_SHRINK_CENTER;toggle.add_theme_font_size_override("font_size",12);toggle.tooltip_text="Действия при истинном условии" if else_view else "Действия при ложном условии"
func _repeat_picker():
	var v:=_popup("Повторить последовательность","then",340.);var count:int=_r().get(_repeat_key(),1)
	_button("repeat_1","Без повтора",v,_set_repeat.bind(1),count==1)
	var grid:=GridContainer.new();grid.columns=3;v.add_child(grid)
	for n in range(2,11):
		var item:=_button("repeat_"+str(n),"×%d"%n,grid,_set_repeat.bind(n),count==n);item.size_flags_horizontal=SIZE_EXPAND_FILL
func _set_repeat(n:int):
	_r()[_repeat_key()]=n;_rebuild()
func _toolbox(parent:Control):
	var panel:=PanelContainer.new();panel.custom_minimum_size.x=156;var surface:=_skin(Color("#f0e2f5"),Color("#dec9ea"),14);surface.set_content_margin_all(6);panel.add_theme_stylebox_override("panel",surface);parent.add_child(panel);var tabs:=VBoxContainer.new();tabs.add_theme_constant_override("separation",2);panel.add_child(tabs)
	for pair in [["events","События"],["guards","Условия"],["creatures","Существа"],["objects","Предметы"],["commands","Действия"],["parameters","Параметры"]]:
		var active:bool=pair[0]==toolbox_tab;var tab:=_button("tools_"+pair[0],pair[1]+("   −" if active else "   ›"),tabs,_select_toolbox.bind(pair[0]),false,ART.get(pair[0],_icon("alive")));tab.alignment=HORIZONTAL_ALIGNMENT_LEFT;tab.custom_minimum_size.y=25;tab.add_theme_constant_override("icon_max_width",21);tab.add_theme_font_size_override("font_size",14);tab.add_theme_constant_override("h_separation",8);var base:=_skin(Color("#fae3bf") if active else Color.TRANSPARENT,Color("#e1c18b") if active else Color.TRANSPARENT,8);base.content_margin_top=2;base.content_margin_bottom=2;tab.add_theme_stylebox_override("normal",base)
		if not active:continue
		var scroll:=ScrollContainer.new();scroll.name="ToolboxItems";scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;tabs.add_child(scroll);var items:=VBoxContainer.new();items.size_flags_horizontal=SIZE_EXPAND_FILL;items.add_theme_constant_override("separation",3);scroll.add_child(items);_show_tools(items);scroll.custom_minimum_size.y=minf(72. if get_viewport_rect().size.y<740 else 104.,items.get_combined_minimum_size().y)
func _select_toolbox(tab:String):toolbox_tab="" if toolbox_tab==tab else tab;_rebuild()
func _tool(parent:Control,id:String,caption:String,icon:Texture2D,slot:String,action:Callable,enabled:=true):
	var button:=_button("tool_"+id,caption,parent,action,false,icon);button.custom_minimum_size=Vector2(134,29);button.add_theme_constant_override("icon_max_width",21);button.add_theme_font_size_override("font_size",14);button.alignment=HORIZONTAL_ALIGNMENT_LEFT;button.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;button.add_theme_constant_override("h_separation",3);var colors:Array=BLOCKS.get(toolbox_tab,BLOCKS.events);button.add_theme_stylebox_override("normal",_skin(colors[0].lerp(WHITE,.72),colors[1].lerp(WHITE,.65),8));button.disabled=not enabled
	if enabled:button.set_drag_forwarding(_drag_tool.bind(button,slot,action),func(_at:Vector2,_data:Variant):return false,func(_at:Vector2,_data:Variant):pass)
	else:
		button.tooltip_text="Недоступно";button.add_theme_stylebox_override("disabled",_skin(colors[0].lerp(WHITE,.72),colors[1].lerp(WHITE,.65),8));button.add_theme_color_override("font_disabled_color",Color("#a38b9e"))
func _drag_tool(_at:Vector2,button:Button,slot:String,action:Callable)->Variant:
	var ghost:=Button.new();ghost.text=button.text;ghost.icon=button.icon;ghost.add_theme_constant_override("icon_max_width",22);ghost.custom_minimum_size=Vector2(146,34);ghost.add_theme_stylebox_override("normal",button.get_theme_stylebox("normal"));ghost.add_theme_color_override("font_color",Prism.INK);button.set_drag_preview(ghost);return {"yuki_tool":true,"slot":slot,"action":action}
func _accept_tool_drop(_at:Vector2,data:Variant,id:String)->bool:return data is Dictionary and data.get("yuki_tool",false) and data.slot==id
func _drop_tool(at:Vector2,data:Variant,id:String):
	if _accept_tool_drop(at,data,id):data.action.call_deferred()
func _show_tools(parent:Control):
	match toolbox_tab:
		"events":
			_tool(parent,"dropped","После броска",ART.throw,"when",_choose_host_event.bind("DROP"))
			for event in ["JUMP","TIMER"]:_tool(parent,event,EVENTS[event],_event_icon(event),"when",_choose_event.bind(event))
			_tool(parent,"thrown","Начало броска",ART.throw,"when",_choose_host_event.bind("THROW"))
			_tool(parent,"picked_up","Подбор предмета",ART.interact,"when",_choose_host_event.bind("PICKUP"))
			_tool(parent,"item_lands","Касание земли предметом",ART.throw,"when",_choose_host_event.bind("LAND"))
			for event in ["LAND","HURT","HEAL","SLEEP","WAKE"]:_tool(parent,event,EVENTS[event],_event_icon(event),"when",_choose_event.bind(event))
		"guards":
			for key in ["alive","asleep","health","speed","size","mass","gravity_scale","ai_enabled","pickable","rideable"]:_tool(parent,"guard_"+key,FIELD_NAMES[key]+("…" if key in ["health","speed","size","mass","gravity_scale"] else ""),_icon(key),"when",_condition_field.bind(key))
		"creatures":
			for species in SPECIES_NAMES:
				if _species_available(species):_tool(parent,species,SPECIES_NAMES[species][0],_species_icon(species),"target",_scope.bind(species))
		"commands":
			_tool(parent,"wait","Подождать",_icon("time"),"then",_wait_picker.bind(-1),not _branch().is_empty());_tool(parent,"heal","Восстановить здоровье",_icon("health"),"then",_action_field.bind("health",-1));_tool(parent,"hop","Подпрыгнуть",ART.jump,"then",Callable(),false);_tool(parent,"sleep","Усыпить",_icon("asleep"),"then",_add_simple.bind("asleep",true));_tool(parent,"wake","Разбудить",ART.time,"then",_add_simple.bind("asleep",false))
		"parameters":
			for field in ["size","speed","gravity_scale","mass","alive","ai_enabled","pickable","rideable"]:_tool(parent,field,FIELD_NAMES[field],_icon(field),"then",_action_field.bind(field,-1))
func _event_icon(event:String)->Texture2D:
	match event:
		"DROP","THROW":return ART.throw
		"PICKUP":return ART.interact
		"JUMP","LAND":return ART.jump
		"TIMER","WAKE":return ART.time
		"HURT":return ART.attack
		"HEAL":return _icon("health")
		"SLEEP":return _icon("asleep")
	return ART.events
func _species_available(species:String)->bool:
	for row in known:
		if str(row.get("species","")).to_upper()==species or str(row.id).contains(species):return true
	return false
func _name(alias:String)->String:
	var label:=_binding_caption(alias)
	return alias if label.is_empty() else label
func _binding_caption(alias:String)->String:
	var id:String=doc.bindings.get(alias,"")
	for r in known:
		if r.id==id:
			var species:=str(r.get("species","")).to_upper()
			return SPECIES_NAMES[species][0] if SPECIES_NAMES.has(species) else str(r.name)
	return ""
func _species_for(alias:String)->String:
	var id:String=doc.bindings.get(alias,"")
	for r in known:
		if r.id==id:return str(r.get("species",id.trim_prefix("MEADOWS_").get_slice("_",0))).to_upper()
	return ""
func _target_label(target:String)->String:
	var targets:=Language.selector(target,doc.bindings);var names:PackedStringArray=[]
	for alias in targets.get("aliases",[]):names.append(_name(alias))
	for scope in targets.get("scopes",[]):
		var species:=str(scope).get_slice("(",1).trim_suffix(")");names.append(SPECIES_NAMES[species][1 if str(scope).begins_with("WORLD") else 2])
	return names[0]+(" · +%d"%(names.size()-1) if names.size()>1 else "") if not names.is_empty() else "—"
func _popup(title:String,anchor:String,width:=335.)->VBoxContainer:
	if is_instance_valid(picker):picker.queue_free()
	picker=PanelContainer.new();var paper:=Prism.window();paper.set_content_margin_all(12);paper.set_corner_radius_all(18);paper.shadow_size=13;picker.add_theme_stylebox_override("panel",paper);var desktop:Control=window.get_parent().get_parent().get_parent();desktop.get_parent().add_child(picker);picker.z_index=4;var v:=VBoxContainer.new();v.add_theme_constant_override("separation",7);picker.add_child(v);var row:=HBoxContainer.new();v.add_child(row);var head:=_label(title,17);Prism.heading(head,17);head.size_flags_horizontal=SIZE_EXPAND_FILL;row.add_child(head);var close:=_button("popup_close","",row,func():picker.queue_free();picker=null;_set_card_pluses(true),false,CLOSE_ART);close.custom_minimum_size=Vector2(27,27);close.add_theme_constant_override("icon_max_width",27);close.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER;close.tooltip_text="Назад"
	for state in ["normal","hover","pressed","focus"]:close.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	var palette:=picker;palette.custom_minimum_size.x=width
	# The original F6 palette is a desktop-level overlay, always anchored
	# below When and genuinely clamped using its final combined size.
	var fit:=func():
		if not is_instance_valid(palette) or not is_instance_valid(desktop):return
		palette.reset_size()
		var d:=desktop.get_global_rect();var at:Control=controls.get("when",controls.get(anchor,self));var r:=at.get_global_rect()
		var least:=d.position+Vector2(9,8);var most:Vector2=(d.end-palette.size-Vector2(9,8)).max(least)
		palette.global_position=Vector2(r.position.x,r.end.y+7.).clamp(least,most)
	fit.call_deferred();return v

func _set_card_pluses(value:bool):
	for key in ["plus_when","plus_target","plus_then"]:
		if controls.has(key) and is_instance_valid(controls[key]):controls[key].visible=value
func _edit_trigger():
	var v:=_popup("События","when");_set_card_pluses(false)
	var scroll:=ScrollContainer.new();scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;scroll.custom_minimum_size.y=224;v.add_child(scroll);var choices:=VBoxContainer.new();choices.size_flags_horizontal=SIZE_EXPAND_FILL;scroll.add_child(choices)
	for event in ["DROP","JUMP","TIMER","THROW","PICKUP","ITEM_LAND","LAND","HURT","HEAL","SLEEP","WAKE"]:
		var off:=false;var carrier_event:bool=event in ["DROP","THROW","PICKUP","ITEM_LAND"]
		var label:String={"DROP":"После броска","THROW":"Начало броска","PICKUP":"Подбор предмета","ITEM_LAND":"Касание земли предметом"}.get(event,EVENTS.get(event,event))
		var action:=Callable() if off else (_choose_host_event.bind("LAND" if event=="ITEM_LAND" else event) if carrier_event else _choose_event.bind(event))
		var b:=_button("event_"+event,label,choices,action,false,ART.throw if off or carrier_event else _event_icon(event));b.alignment=HORIZONTAL_ALIGNMENT_LEFT;b.add_theme_constant_override("icon_max_width",36);b.add_theme_constant_override("h_separation",12);b.custom_minimum_size.y=50;b.add_theme_stylebox_override("normal",_skin(Color("#fff2f8"),Color("#e9b5ce")));b.disabled=off;b.add_theme_stylebox_override("disabled",_skin(Color("#fff2f8"),Color("#e9b5ce")));if off:b.add_theme_color_override("font_disabled_color",Color("#a38b9e"))

func _choose_host_event(event:String):
	if is_instance_valid(picker):picker.queue_free();picker=null
	var r:=_r()
	if doc.get("carrier","NOTEBOOK")!="NOTEBOOK":r.event=event;r.source=doc.carrier;_rebuild();return
	_pending_host=true;_pending_host_event=event;world_pick_requested.emit("ITEM","host")
func _choose_event(event:String):
	var r:=_r();r.event=event
	if event=="TIMER":
		r.source="";if r.period<=0.:r.period=5.
		var v:=_popup("Таймер","when");var field:=_number(v,str(int(r.period)));var unit:=OptionButton.new();for item in ["Минуты","Секунды"]:unit.add_item(item)
		unit.select(1 if r.unit=="SECONDS" else 0);Prism.button(unit);v.add_child(unit);_button("timer_ok","Готово",v,func():
			if not field.text.is_valid_int() or int(field.text) not in range(1,1441):return
			r.period=int(field.text);r.unit="SECONDS" if unit.selected==1 else "MINUTES";_rebuild())
	elif event in ["JUMP","LAND"]:r.source="LUNA";_rebuild();_source_picker(event)
	else:_source_picker(event)
func _source_picker(event:String):
	var v:=_popup("Кто вызывает событие?","when")
	if event in ["JUMP","LAND"]:_button("source_LUNA","Луна",v,func():_r().source="LUNA";_rebuild())
	if event=="JUMP":return
	for item in known:
		if not item.get("carrier",false):_button("source_"+str(item.id),str(item.name),v,func():_r().source=_bind(item.id);_rebuild())
func _bind(id:String)->String:
	for alias in doc.bindings:
		if doc.bindings[alias]==id:return alias
	var base:=id.to_upper().trim_prefix("MEADOWS_");var rx:=RegEx.create_from_string("[^A-Z0-9_]");base=rx.sub(base,"_",true)
	if base.is_empty() or not RegEx.create_from_string("^[A-Z][A-Z0-9_]*$").search(base) or base in Language.RESERVED:base="OBJECT_"+base
	var alias:=base;var index:=2
	while doc.bindings.has(alias):alias=base+"_"+str(index);index+=1
	doc.bindings[alias]=id
	if not available.has(id):available[id]=true
	return alias
func _pick_target(add:bool):_pending_group=add;toolbox_tab="creatures";_rebuild()
func _scope(species:String):
	var v:=_popup(SPECIES_NAMES[species][0],"target")
	_button("scope_world",SPECIES_NAMES[species][1],v,func():_target("WORLD("+species+")"))
	_button("scope_screen",SPECIES_NAMES[species][2],v,func():_target("SCREEN("+species+")"))
	_button("scope_one",SPECIES_NAMES[species][3],v,func():picker.queue_free();picker=null;world_pick_requested.emit(species,"target"))
func selected_world_body(id:String):
	if _pending_host:
		_pending_host=false;doc.carrier=_bind(id);_r().event=_pending_host_event;_pending_host_event="";_r().source=doc.carrier;_rebuild();return
	_target(_bind(id))
func cancel_world_pick():_pending_host=false;_pending_host_event="";_set_card_pluses(true)
func _target(selection:String):
	var r:=_r()
	if _pending_group and not str(r.target).is_empty() and r.target!=selection:
		var raw:String="GROUP("+str(r.target)+", "+selection+")";var selected:=Language.selector(raw,doc.bindings);var names:PackedStringArray=[];names.append_array(selected.aliases);names.append_array(selected.scopes);r.target=names[0] if names.size()==1 else "GROUP("+", ".join(names)+")"
	else:r.target=selection
	_pending_group=false;_sync_rule(r);_rebuild()
func _pick_action():toolbox_tab="commands";_rebuild()
func _edit_actions():
	if _branch().is_empty():_pick_action();return
	var v:=_popup("Результат","then")
	for i in _branch().size():
		var a:Dictionary=_branch()[i];var row:=HBoxContainer.new();v.add_child(row);_button("action_"+str(i),_describe(a),row,_wait_picker.bind(i) if a.op=="WAIT" else _action_field.bind(a.field,i));_button("remove_action_"+str(i),"×",row,_remove_action.bind(i))
	_button("action_add","+ Действие",v,_pick_action)
func _remove_action(i:int):
	var branch:=_branch().duplicate();branch.remove_at(i)
	if (not branch.is_empty() and branch.back().op=="WAIT") or (not else_view and branch.is_empty() and not _r().otherwise.is_empty()):return
	_branch().remove_at(i)
	if _branch().is_empty():_r().erase(_repeat_key())
	if _r().actions.is_empty():else_view=false
	_rebuild()
func _add_simple(field:String,value:Variant):
	_write_action(field,-1,"=",value)
func _number(parent:Control,value:String,width:=84.)->LineEdit:
	var field:=LineEdit.new();field.text=value;field.name="GravityValue";field.custom_minimum_size=Vector2(width,36);field.add_theme_constant_override("minimum_character_width",1);field.add_theme_color_override("font_color",INK);field.add_theme_color_override("caret_color",INK);field.add_theme_stylebox_override("normal",_skin(WHITE,EDGE));field.add_theme_stylebox_override("focus",_skin(Color("#fff0f8"),Color("#9a5788")));field.size_flags_vertical=SIZE_SHRINK_CENTER;field.alignment=HORIZONTAL_ALIGNMENT_CENTER;field.select_all_on_focus=true;parent.add_child(field);return field
func _slider(parent:Control,spec:Dictionary,value:float)->HSlider:
	var slider:=HSlider.new();var art:=AtlasTexture.new();art.atlas=KNOB;art.region=Rect2(5,6,15,15);art.filter_clip=true
	for state in ["grabber","grabber_highlight","grabber_disabled"]:slider.add_theme_icon_override(state,art)
	for state in ["slider","grabber_area","grabber_area_highlight"]:
		var track:=_skin(Color("#fbe1ed") if state=="slider" else ROSE,EDGE,4);track.content_margin_top=4;track.content_margin_bottom=4;slider.add_theme_stylebox_override(state,track)
	slider.min_value=spec.min;slider.max_value=spec.max;slider.step=spec.get("step",.01);slider.value=value;slider.size_flags_horizontal=SIZE_EXPAND_FILL;slider.scrollable=false;parent.add_child(slider);return slider
func _spec(field:String)->Dictionary:
	if field=="health":return {"kind":"int","min":1,"max":100,"default":10,"step":1}
	if field=="wait":return {"kind":"int","min":1,"max":60,"default":2,"step":1}
	return parameters.get_spec("fox",field)
func _action_field(field:String,index:int):
	var v:=_popup(str(FIELD_NAMES.get(field,field)) if field!="health" else "Восстановить здоровье","then",412.);var prior:Dictionary=_branch()[index] if index>=0 else {};var spec:=_spec(field);var bool_field:bool=field in ["alive","asleep","ai_enabled","pickable","rideable"]
	if bool_field:
		var row:=HBoxContainer.new();v.add_child(row);_picture(row,_icon(field),44)
		for value in [true,false]:
			var b:=_button("bool_"+str(value),("Усыпить" if value else "Разбудить") if field=="asleep" else ("Да" if value else "Нет"),row,_write_action.bind(field,index,"=",value),prior.get("value",false)==value);b.size_flags_horizontal=SIZE_EXPAND_FILL
		return
	if spec.is_empty():return
	var op:OptionButton;var ops:Array=["=","+","-","*","/"] if field!="health" else ["HEAL"]
	if field!="health":
		op=OptionButton.new()
		for label in ["Установить (=)","Прибавить (+)","Вычесть (−)","Умножить (×)","Разделить (÷)"]:op.add_item(label)
		Prism.button(op);op.size_flags_horizontal=SIZE_EXPAND_FILL;v.add_child(op);op.select(maxi(0,ops.find(prior.get("op","="))));controls["popup_operator"]=op
	var row:=HBoxContainer.new();v.add_child(row);_picture(row,_icon(field),44);var initial:float=prior.get("value",spec.default)
	var value:=_number(row,str(int(initial)) if spec.kind=="int" else _display_number(initial));controls["popup_value"]=value
	var slider:=_slider(row,spec,initial);controls["slider"]=slider
	var confirm:=func():
		var raw:=value.text.replace(",",".");if not raw.is_valid_float():return
		_write_action(field,index,ops[op.selected] if field!="health" else "HEAL",int(raw) if field=="health" else float(raw))
	var done:=_button("action_ok","Готово",row,confirm,true)
	var fit:=func():
		var absolute:bool=field=="health" or op.selected==0;slider.visible=absolute;value.size_flags_horizontal=SIZE_SHRINK_BEGIN if absolute else SIZE_EXPAND_FILL
		var raw:=value.text.replace(",",".");var valid:bool=raw.is_valid_float() and is_finite(float(raw))
		if valid:valid=(float(raw)>=spec.min and float(raw)<=spec.max and (spec.kind!="int" or raw.is_valid_int())) if absolute else (absf(float(raw))<=1000000000. and (op.selected!=4 or not is_zero_approx(float(raw))))
		done.disabled=not valid
		if valid and absolute:slider.set_value_no_signal(float(raw))
	if field!="health":op.item_selected.connect(func(i:int):value.text=_display_number(spec.default if i==0 else (2. if i>=3 else .5));fit.call())
	slider.value_changed.connect(func(x:float):value.text=str(roundi(x)) if spec.kind=="int" else _display_number(x);done.disabled=false)
	value.text_changed.connect(func(_raw:String):fit.call());value.text_submitted.connect(func(_raw:String):if not done.disabled:confirm.call());fit.call()
func _write_action(field:String,index:int,op:String,value:Variant):
	var r:=_r();var a:Dictionary={"target":r.target,"field":field,"op":op,"value":value,"condition":r.guard.duplicate()}
	var branch:=_branch()
	if index<0:
		for i in branch.size():
			if branch[i].field==field:index=i;break
	if index>=0:branch[index]=a
	elif branch.size()<12:
		if field=="wait":
			if branch.is_empty():return
			branch.insert(branch.size()-1,a)
		else:branch.append(a)
	_sync_rule(r);_rebuild()
func _wait_picker(index:int):
	if _branch().is_empty():return
	var v:=_popup("Подождать","then",412.);var existing:=index
	if existing<0:
		for i in _branch().size():
			if _branch()[i].op=="WAIT":existing=i;break
	var row:=HBoxContainer.new();v.add_child(row);_picture(row,_icon("time"),44);var initial:int=int(_branch()[existing].value) if existing>=0 else 2
	var value:=_number(row,str(initial));controls["popup_value"]=value;var slider:=_slider(row,_spec("wait"),initial)
	var confirm:=func():if value.text.is_valid_int() and int(value.text) in range(1,61):_write_action("wait",existing,"WAIT",int(value.text))
	var done:=_button("wait_ok","Готово",row,confirm,true)
	value.text_changed.connect(func(raw:String):done.disabled=not raw.is_valid_int() or int(raw) not in range(1,61);if not done.disabled:slider.set_value_no_signal(int(raw)))
	slider.value_changed.connect(func(x:float):value.text=str(roundi(x));done.disabled=false);value.text_submitted.connect(func(_raw:String):if not done.disabled:confirm.call())
	if existing>=0:
		var order:=HBoxContainer.new();v.add_child(order);var earlier:=_button("wait_earlier","↑ Раньше",order,_move_wait.bind(-1));earlier.disabled=existing<=0;var later:=_button("wait_later","↓ Позже",order,_move_wait.bind(1));later.disabled=existing>=_branch().size()-2
func _move_wait(delta:int):
	var branch:=_branch();var index:=-1
	for i in branch.size():
		if branch[i].op=="WAIT":index=i;break
	if index<0 or index+delta<0 or index+delta>=branch.size()-1:return
	var a:Dictionary=branch.pop_at(index);branch.insert(index+delta,a);_rebuild()
func _guard_option(list:Control,id:String,title:String,art:Texture2D,action:Callable)->Button:
	var b:=_button(id,title,list,action,false,art);b.alignment=HORIZONTAL_ALIGNMENT_LEFT;b.add_theme_constant_override("icon_max_width",36);b.add_theme_constant_override("h_separation",12);b.custom_minimum_size.y=50;b.add_theme_stylebox_override("normal",_skin(Color("#fff2f8"),Color("#e9b5ce")));return b
func _condition():
	var v:=_popup("Какое условие?","when",340.)
	_guard_option(v,"guard_alive","Если жив",_icon("alive"),_set_guard.bind("alive","=",true));_guard_option(v,"guard_dead","Если мёртв",_icon("alive"),_set_guard.bind("alive","=",false));_guard_option(v,"guard_sleep","Если спит",_icon("asleep"),_set_guard.bind("asleep","=",true));_guard_option(v,"guard_awake","Если бодрствует",_icon("time"),_set_guard.bind("asleep","=",false))
	var more:=HBoxContainer.new();v.add_child(more);_button("guard_hp","Здоровье…",more,_condition_field.bind("health"));_button("guard_speed","Скорость…",more,_condition_field.bind("speed"));_button("guard_size","Размер…",more,_condition_field.bind("size"))
	_guard_option(v,"guard_air","Если в воздухе",ART.jump,_set_guard.bind("airborne","=",true));_guard_option(v,"guard_ground","Если на земле",ART.jump,_set_guard.bind("airborne","=",false));_guard_option(v,"guard_more","Другой параметр",ART.parameters,_guard_more)
	for c in Language.guards(_r()):_guard_option(v,"guard_existing_"+c.field,_guard_name(c),_icon("jump" if c.field=="airborne" else c.field),_condition_field.bind(c.field))
	if not Language.guards(_r()).is_empty():
		var clear:=_guard_option(v,"guard_clear","Без условия",preload("res://assets/meadows_slice/ui/notebook/bin.svg"),_clear_guards);clear.disabled=not _r().otherwise.is_empty();if clear.disabled:clear.tooltip_text="Сначала уберите действия «Иначе»"
func _guard_more():
	var v:=_popup("Проверить параметр","when",340.);var scroll:=ScrollContainer.new();scroll.custom_minimum_size.y=230;scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;v.add_child(scroll);var options:=VBoxContainer.new();options.size_flags_horizontal=SIZE_EXPAND_FILL;scroll.add_child(options)
	for field in ["mass","gravity_scale","ai_enabled","pickable","rideable"]:_guard_option(options,"guard_more_"+field,FIELD_NAMES[field],_icon(field),_condition_field.bind(field))
func _clear_guards():
	if not _r().otherwise.is_empty():return
	_r().conditions=[];else_view=false;_sync_rule(_r());_rebuild()

func _set_guard(field:String,op:String,value:Variant):
	var r:=_r();var conditions:=Language.guards(r).duplicate(true);var index:=-1
	for i in conditions.size():
		if conditions[i].field==field:index=i;break
	var guard:Dictionary={"target":r.target,"field":field,"op":op,"value":value}
	if index>=0:conditions[index]=guard
	else:conditions.append(guard)
	r.conditions=conditions;_sync_rule(r);_rebuild()
func _remove_guard(field:String):
	var r:=_r();var rest:=Language.guards(r).filter(func(c):return c.field!=field)
	if rest.is_empty() and not r.otherwise.is_empty():return
	r.conditions=rest
	if r.conditions.is_empty():else_view=false
	_sync_rule(r);_rebuild()
func _condition_field(field:String):
	var v:=_popup(str(FIELD_NAMES.get(field,field)),"when",350.);var r:=_r();var previous:Dictionary={}
	for c in Language.guards(r):
		if c.field==field:previous=c;break
	var bool_field:=field in ["alive","asleep","airborne","ai_enabled","pickable","rideable"]
	var spec:Dictionary={"kind":"bool","default":true} if bool_field else ({"kind":"int","min":0,"max":100000,"default":50,"step":1} if field=="health" else _spec(field))
	var row:=HBoxContainer.new();v.add_child(row);var relation:=OptionButton.new();Prism.button(relation);row.add_child(relation)
	var ops:Array=["=","!="] if bool_field else ["<","<=",">",">=","=","!="]
	for op in ops:relation.add_item(op)
	relation.select(maxi(0,ops.find(previous.get("op","<"))));controls["popup_operator"]=relation
	if bool_field:
		var picker:=OptionButton.new();Prism.button(picker);picker.add_item("Да");picker.add_item("Нет");picker.select(0 if previous.get("value",true) else 1);row.add_child(picker)
		_button("guard_ok","Готово",row,func():_set_guard(field,ops[relation.selected],picker.selected==0),true)
	else:
		var initial:float=previous.get("value",spec.default);var value:=_number(row,str(int(initial)) if spec.kind=="int" else _display_number(initial),77.);controls["popup_value"]=value
		var confirm:=func():
			var raw:=value.text.replace(",",".")
			if not raw.is_valid_float() or float(raw)<spec.min or float(raw)>spec.max or (spec.kind=="int" and not raw.is_valid_int()):return
			_set_guard(field,ops[relation.selected],int(raw) if spec.kind=="int" else float(raw))
		var done:=_button("guard_ok","Готово",row,confirm,true)
		value.text_changed.connect(func(raw:String):raw=raw.replace(",",".");done.disabled=not raw.is_valid_float() or float(raw)<spec.min or float(raw)>spec.max or (spec.kind=="int" and not raw.is_valid_int()))
		value.text_submitted.connect(func(_raw:String):if not done.disabled:confirm.call())
	if not previous.is_empty():
		var clear:=_button("guard_delete","Удалить условие",v,_remove_guard.bind(field));clear.disabled=Language.guards(r).size()==1 and not r.otherwise.is_empty()
