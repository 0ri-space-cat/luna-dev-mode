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
const FIELD_NAMES={"size":"Размер","speed":"Скорость","gravity_scale":"Гравитация","mass":"Масса","asleep":"Сон","ai_enabled":"ИИ","pickable":"Поднять","rideable":"Оседлать","alive":"Жив","health":"Здоровье"}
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
var rule_index:=0
var toolbox_tab:="events"
var selected_card:=""
var error:Label
var install_button:Button
var name_entry:LineEdit
var controls:Dictionary={}
var icons:Dictionary={}
var picker:PanelContainer
var _pending_group:=false
var _pending_host:=false
var _pending_host_event:=""
func setup(win:Control,rows:Array[Dictionary],source:String,existing:bool):
	window=win;footer=win.footer;known=rows;editing=existing;add_theme_constant_override("separation",9)
	for row in rows:available[row.id]="carrier" if row.get("carrier",false) else true
	if source.is_empty():doc={"name":"","bindings":{},"rules":[_empty_rule()]}
	else:
		var parsed:=Language.parse(source,available)
		if parsed.ok:doc=parsed
		else:doc={"name":"","bindings":{},"rules":[_empty_rule()]};code_mode=true
	for r in doc.rules:
		r.target=r.actions[0].target if not r.actions.is_empty() else ""
		r.guard=r.actions[0].condition.duplicate() if not r.actions.is_empty() else {}
	_rebuild()
	if code_mode and not source.is_empty():editor.text=source
func sleep_reference():
	doc={"name":"Сонная лисичка","carrier":"NOTEBOOK","bindings":{},"rules":[{"source":"","event":"DROP","period":5.,"unit":"MINUTES","target":"","guard":{},"actions":[{"target":"","field":"asleep","op":"=","value":true,"condition":{}}]}]};code_mode=false;_rebuild()
func _empty_rule()->Dictionary:return {"source":"","event":"","period":5.,"unit":"MINUTES","target":"","guard":{},"actions":[]}
func _r()->Dictionary:return doc.rules[rule_index]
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
	if _complete():return Language.encode(doc)
	var lines:PackedStringArray=['NAME "'+str(doc.name)+'"']
	for alias in doc.bindings:lines.append('BIND %s = "%s"'%[alias,doc.bindings[alias]])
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
	return "\n".join(lines)
func _sync_rule(r:Dictionary):
	for a in r.actions:
		a.target=r.target;a.condition=r.guard.duplicate()
		if not a.condition.is_empty():a.condition.target=r.target
func _rebuild():
	if is_instance_valid(picker):picker.queue_free()
	_clear(self);_clear(footer);controls.clear();picker=null;preview=null;editor=null
	var title:=HBoxContainer.new();title.add_theme_constant_override("separation",9);add_child(title);var back:=_button("back","‹  Все скрипты",title,func():back_requested.emit());back.custom_minimum_size.x=130
	if code_mode:
		var heading:=_label(str(doc.name),19);Prism.heading(heading,19);heading.size_flags_horizontal=SIZE_EXPAND_FILL;title.add_child(heading)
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
	if code_mode:editor.text_changed.connect(_refresh_preview)
func _style_code(c:CodeEdit,readonly:bool):
	c.editable=not readonly;c.gutters_draw_line_numbers=true;c.wrap_mode=TextEdit.LINE_WRAPPING_BOUNDARY;c.add_theme_font_override("font",CODE_MONO);c.add_theme_font_size_override("font_size",13 if readonly else 15);c.add_theme_color_override("font_color",Color("#483451"));c.add_theme_color_override("font_readonly_color",Color("#483451"));c.add_theme_color_override("background_color",Color.TRANSPARENT);c.add_theme_color_override("line_number_color",Color("#956f9e"));c.add_theme_color_override("caret_color",Prism.INK);c.add_theme_color_override("current_line_color",Color("#f3e7f6"));c.highlight_current_line=not readonly;c.add_theme_constant_override("line_spacing",3)
	var page:=Prism.plate(Color("#fffaffd9"),Color.TRANSPARENT,12,8);page.corner_radius_top_left=0;page.corner_radius_top_right=0;c.add_theme_stylebox_override("normal",page);c.add_theme_stylebox_override("read_only",page)
	var high:=CodeHighlighter.new()
	for word in ["NAME","BIND","ON","WHEN","IF","ELSE","WAIT","REPEAT","AND","END","EVERY","MINUTES","SECONDS","TARGET"]:high.add_keyword_color(word,Color("#a23176"))
	for word in ["NOTEBOOK","SCREEN","WORLD","GROUP","CAT","LUNA","FOX","TURTLE","DONUT"]:high.add_keyword_color(word,Color("#226385"))
	high.number_color=Color("#187657");high.symbol_color=Color("#48283c")
	for word in ["DROP","THROW","LAND","PICKUP","HURT","JUMPED"]:high.add_keyword_color(word,Color("#925a21"))
	for word in ["SPAWN","HEAL","JUMP","SLEEP","WAKE","SET"]:high.add_keyword_color(word,Color("#157568"))
	for word in ["GRAVITY_SCALE","HEALTH","ASLEEP","BASE_COLOR","SIZE","IS_AIRBORNE","IS_ASLEEP","IS_ALIVE","SPEED","MASS","AI_ENABLED","PICKABLE","RIDEABLE"]:high.add_keyword_color(word,Color("#6545a0"))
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
	if is_instance_valid(install_button):install_button.disabled=not Language.parse(editor.text,available).ok if code_mode and is_instance_valid(editor) else not _complete()
func _switch_mode(to_code:bool):
	if to_code==code_mode:return
	if code_mode:
		var parsed:=Language.parse(editor.text,available)
		if not parsed.ok:error.text=parsed.reason;return
		doc=parsed
		for r in doc.rules:r.target=r.actions[0].target;r.guard=r.actions[0].condition.duplicate()
		rule_index=mini(rule_index,doc.rules.size()-1)
	code_mode=to_code;_rebuild()
func _install():
	var source:=editor.text if code_mode else _source();var parsed:=Language.parse(source,available)
	if not parsed.ok:error.text=parsed.reason;return
	install_requested.emit(source)
func _select_rule(i:int):rule_index=i;_rebuild()
func _add_rule():
	if doc.rules.size()>=5:return
	doc.rules.append(_empty_rule());rule_index=doc.rules.size()-1;toolbox_tab="events";_rebuild()
func _remove_rule():
	if doc.rules.size()<=1:return
	doc.rules.remove_at(rule_index);rule_index=mini(rule_index,doc.rules.size()-1);_rebuild()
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
func _show_cards(parent:VBoxContainer):
	var r:=_r();var when_text:="Выбрать событие";var who:="—";var what:="—";var first:Texture2D;var second:Texture2D;var third:Texture2D
	if not str(r.event).is_empty():
		when_text="Интервал: %d %s"%[int(r.period),"сек" if r.unit=="SECONDS" else "мин"] if r.event=="TIMER" else EVENTS.get(r.event,r.event)
		if not str(r.source).is_empty() and r.event!="TIMER":when_text+=": "+("Луна" if r.source=="LUNA" else _name(r.source))
		first=_event_icon(r.event)
		if doc.get("carrier","NOTEBOOK")==r.source and r.event=="LAND":when_text="Касание земли предметом: "+_name(r.source);first=ART.throw
	if not str(r.target).is_empty():
		who=_target_label(r.target);var targets:=Language.selector(r.target,doc.bindings);var species:=""
		if not targets.get("aliases",[]).is_empty():species=_species_for(targets.aliases[0])
		elif not targets.get("scopes",[]).is_empty():species=str(targets.scopes[0]).get_slice("(",1).trim_suffix(")")
		second=_species_icon(species)
	if not r.guard.is_empty():when_text+=" · "+str(FIELD_NAMES.get(r.guard.field,r.guard.field))+" "+r.guard.op+" "+str(r.guard.value)
	if not r.actions.is_empty():
		var a:Dictionary=r.actions[0];what="Восстановить здоровье %d"%int(a.value) if a.op=="HEAL" else str(FIELD_NAMES.get(a.field,a.field))+" "+(str(a.value) if a.op=="=" else a.op+" "+str(a.value))
		if r.actions.size()>1:what+=" · +%d"%(r.actions.size()-1)
		third=_icon(a.field)
	_crystal_card("when","Когда",when_text,parent,_edit_trigger,Color("#fae3bf"),Color("#c18b62"),first,_condition)
	_crystal_card("target","Цель",who,parent,func():_pick_target(false),Color("#f7dce9"),Color("#bf78a0"),second,func():_pick_target(true))
	_crystal_card("then","Результат",what,parent,_edit_actions,Color("#e8dff8"),Color("#9580bb"),third,_pick_action)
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
			for key in ["alive","asleep","health","speed","size"]:_tool(parent,"guard_"+key,FIELD_NAMES[key]+("…" if key in ["health","speed","size"] else ""),_icon(key),"when",_condition_field.bind(key))
		"creatures":
			for species in SPECIES_NAMES:
				if _species_available(species):_tool(parent,species,SPECIES_NAMES[species][0],_species_icon(species),"target",_scope.bind(species))
		"commands":
			_tool(parent,"wait","Подождать",ART.time,"then",Callable(),false);_tool(parent,"heal","Восстановить здоровье",_icon("health"),"then",_action_field.bind("health",-1));_tool(parent,"hop","Подпрыгнуть",ART.jump,"then",Callable(),false);_tool(parent,"sleep","Усыпить",_icon("asleep"),"then",_add_simple.bind("asleep",true));_tool(parent,"wake","Разбудить",ART.time,"then",_add_simple.bind("asleep",false))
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
	var id:String=doc.bindings.get(alias,"")
	for r in known:
		if r.id==id:return r.name
	return alias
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
func _popup(title:String,anchor:String)->VBoxContainer:
	if is_instance_valid(picker):picker.queue_free()
	picker=PanelContainer.new();var paper:=Prism.window();paper.set_content_margin_all(12);paper.set_corner_radius_all(18);paper.shadow_size=13;picker.add_theme_stylebox_override("panel",paper);window.add_child(picker);picker.z_index=6;var v:=VBoxContainer.new();v.add_theme_constant_override("separation",7);picker.add_child(v);var row:=HBoxContainer.new();v.add_child(row);var head:=_label(title,17);Prism.heading(head,17);head.size_flags_horizontal=SIZE_EXPAND_FILL;row.add_child(head);var close:=_button("popup_close","",row,func():picker.queue_free();picker=null;_set_card_pluses(true),false,CLOSE_ART);close.custom_minimum_size=Vector2(27,27);close.add_theme_constant_override("icon_max_width",27);close.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER;close.tooltip_text="Назад"
	for state in ["normal","hover","pressed","focus"]:close.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	var at:Control=controls.get(anchor,self);picker.position=Vector2(clampf(at.get_global_rect().position.x-window.get_global_rect().position.x,10.,maxf(10.,window.size.x-340.)),clampf(at.get_global_rect().end.y-window.get_global_rect().position.y+7.,10.,maxf(10.,get_viewport_rect().size.y-window.get_global_rect().position.y-285.-12.) if title=="События" else maxf(10.,window.size.y-260.)));picker.custom_minimum_size.x=335;return v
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
	if _r().actions.is_empty():_pick_action();return
	var v:=_popup("Результат","then")
	for i in _r().actions.size():
		var a:Dictionary=_r().actions[i];var row:=HBoxContainer.new();v.add_child(row);_button("action_"+str(i),str(FIELD_NAMES.get(a.field,a.field))+" "+str(a.value),row,_action_field.bind(a.field,i));_button("remove_action_"+str(i),"×",row,_remove_action.bind(i))
	_button("action_add","+ Действие",v,_pick_action)
func _remove_action(i:int):_r().actions.remove_at(i);_rebuild()
func _add_simple(field:String,value:Variant):
	_r().actions.append({"target":_r().target,"field":field,"op":"=","value":value,"condition":{}});_sync_rule(_r());_rebuild()
func _number(parent:Control,value:String)->LineEdit:
	var field:=LineEdit.new();field.text=value;field.add_theme_color_override("font_color",Prism.INK);field.add_theme_stylebox_override("normal",Prism.plate(Color("#fffaff"),Prism.EDGE,10,7));parent.add_child(field);return field
func _action_field(field:String,index:int):
	var v:=_popup(FIELD_NAMES.get(field,field),"then");var prior:Dictionary=_r().actions[index] if index>=0 else {};var bool_field:bool=field in ["alive","asleep","ai_enabled","pickable","rideable"]
	if bool_field:
		for value in [true,false]:_button("bool_"+str(value),"Вкл." if value else "Выкл.",v,_write_action.bind(field,index,"=",value))
		return
	var op:=OptionButton.new();var ops:Array=["=","+","-","*","/"] if field!="health" else ["HEAL"];for item in ops:op.add_item(item)
	Prism.button(op);v.add_child(op);op.select(maxi(0,ops.find(prior.get("op","="))));var value:=_number(v,str(prior.get("value",8 if field=="health" else 1.)));controls["popup_value"]=value;controls["popup_operator"]=op
	_button("action_ok","Готово",v,func():
		if not value.text.is_valid_float():return
		_write_action(field,index,ops[op.selected],int(value.text) if field=="health" else float(value.text)))
func _write_action(field:String,index:int,op:String,value:Variant):
	var r:=_r();var a:Dictionary={"target":r.target,"field":field,"op":op,"value":value,"condition":r.guard.duplicate()}
	if index>=0:r.actions[index]=a
	elif r.actions.size()<12:r.actions.append(a)
	_sync_rule(r);_rebuild()
func _condition():toolbox_tab="guards";_rebuild()
func _condition_field(field:String):
	var v:=_popup("Условие · "+str(FIELD_NAMES.get(field,field)),"when");var r:=_r();var bool_field:=field in ["alive","asleep","ai_enabled","pickable","rideable"]
	if bool_field:
		for value in [true,false]:_button("guard_bool_"+str(value),"Да" if value else "Нет",v,func():r.guard={"target":r.target,"field":field,"op":"=","value":value};_sync_rule(r);_rebuild())
	else:
		var ops:Array=["<","<=","=","!=",">=",">"];var op:=OptionButton.new();for item in ops:op.add_item(item)
		Prism.button(op);v.add_child(op);var value:=_number(v,str(r.guard.get("value",35.)));controls["popup_value"]=value;controls["popup_operator"]=op;_button("guard_ok","Готово",v,func():
			if not value.text.is_valid_float():return
			r.guard={"target":r.target,"field":field,"op":ops[op.selected],"value":float(value.text)};_sync_rule(r);_rebuild())
	if not r.guard.is_empty():_button("guard_delete","Удалить условие",v,func():r.guard={};_sync_rule(r);_rebuild())
