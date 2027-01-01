extends Control
signal dismissed
signal install_requested(source:String)
signal stop_requested
signal resume_requested
signal new_requested
signal program_selected(id:int)
signal program_toggled(id:int)
signal program_deleted(id:int)
const Prism=preload("res://ui/meadows_slice/meadow_yuki_prism.gd")
const Windows=preload("res://ui/meadows_slice/yuki_windows.gd")
const Opening=preload("res://ui/meadows_slice/meadow_yuki_opening.gd")
const YUKI_CURSOR=preload("res://assets/ui/cursor/yuki-pointer.svg")
const YUKI_TEXT_CURSOR=preload("res://assets/ui/cursor/yuki-text.svg")
const WORLD_CURSOR=preload("res://assets/ui/cursor/prism.png")
var _yuki_cursor_active:=false
var notebook_cursor:CanvasLayer
const JournalApps=preload("res://ui/meadows_slice/meadow_yuki_journal_apps.gd")
const WallpaperCollection=preload("res://ui/meadows_slice/meadow_yuki_wallpapers.gd")
const ICON_DIR="res://assets/meadows_slice/ui/notebook/desktop-2026-12-24/"
const WALL_DIR="res://assets/meadows_slice/ui/notebook/wallpapers-2026-12-24/"
const APPS=[["scripts","Скрипты"],["console","Консоль"],["gallery","Галерея"],["notes","Заметки"],["messages","Сообщения"],["wallpapers","Обои"],["trash","Корзина"]]
var wm:Control
var desktop_ui:Control
var shade:ColorRect
var desktop_clock:Label
var dock:PanelContainer
var rail:HBoxContainer
var rim:Panel
var time_chip:PanelContainer
var tool_exit:Button
var opening:Control
var opening_t:=-1.
var dock_buttons:Array[Button]=[]
var dock_by_id:Dictionary={}
var dock_texture_cache:Dictionary={}
var wall:TextureRect
var workspace:Control
var chooser:OptionButton
var code:CodeEdit
var library_home:=true
var show_examples:=false
var library_buttons:Dictionary={}
var library_toggles:Dictionary={}
var library_deletes:Dictionary={}
var back_button:Button
var status:Label
var create_button:Button
var stop_button:Button
var target_data:Label
var participant_summary:Label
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
const WALLPAPERS=[preload("res://assets/meadows_slice/ui/notebook/wallpapers-2026-12-24/wall-1.webp"),preload("res://assets/meadows_slice/ui/notebook/wallpapers-2026-12-24/wall-2.webp"),preload("res://assets/meadows_slice/ui/notebook/wallpapers-2026-12-24/wall-3.webp"),preload("res://assets/meadows_slice/ui/notebook/wallpapers-2026-12-24/wall-4.webp"),preload("res://assets/meadows_slice/ui/notebook/wallpapers-2026-12-24/wall-5.webp")]
const WALL_NAMES=["Утро в лаборатории","Световая призма","Лаборатория над облаками","Снежная капсула","Ночная звёздная карта"]
const DESKTOP_PREFS="user://yuki_desktop_3d.cfg"
const WALL_COLLECTION_VERSION=2
var _wallpaper_index:=0
var wallpaper_index:int:
	get:return _wallpaper_index+1
	set(value):_wallpaper_index=value-1
var _meta_wallpaper_memory:RefCounted
func _ready():
	process_mode=Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT);mouse_filter=MOUSE_FILTER_STOP
	var prefs:=ConfigFile.new();prefs.load(DESKTOP_PREFS)
	if prefs.get_value("desktop","wallpaper_collection",0)==WALL_COLLECTION_VERSION:_wallpaper_index=clampi(int(prefs.get_value("desktop","wallpaper",0)),0,4)
	hide()
func _label(text:String,pts:=16)->Label:
	var l:=Label.new();l.text=text;Prism.heading(l,pts);return l
func _button(parent:Control,title:String,action:Callable)->Button:
	var b:=Button.new();b.text=title;Prism.button(b);_disabled_skin(b);parent.add_child(b);b.pressed.connect(action);return b
func present(rows:Array[Dictionary],rule:Dictionary,executions:int,last:String,_minute:int):
	_set_yuki_cursor(true)
	known=rows;installed_rule=rule.duplicate();count=executions;outcome=last;opening_t=-1.
	if is_instance_valid(workspace):
		var win:Control=wm.window_for("scripts")
		if is_instance_valid(win):_fill_scripts(win);wm.focus_app("scripts")
		else:_app("scripts")
		show();_start_opening();return
	for child in get_children():remove_child(child);child.queue_free()
	dock_buttons.clear();dock_by_id.clear()
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	shade=ColorRect.new();shade.color=_desktop_surround();shade.mouse_filter=MOUSE_FILTER_IGNORE;add_child(shade);shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	workspace=Control.new();workspace.mouse_filter=MOUSE_FILTER_IGNORE;workspace.clip_contents=true;add_child(workspace)
	wall=TextureRect.new();wall.texture=load(WALL_DIR+"wall-%d.webp"%wallpaper_index);wall.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;wall.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_COVERED;wall.mouse_filter=MOUSE_FILTER_IGNORE;workspace.add_child(wall);wall.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	desktop_ui=Control.new();desktop_ui.mouse_filter=MOUSE_FILTER_IGNORE;workspace.add_child(desktop_ui);desktop_ui.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	rim=Panel.new();rim.name="DesktopRim";rim.mouse_filter=MOUSE_FILTER_IGNORE;desktop_ui.add_child(rim);rim.set_anchors_and_offsets_preset(PRESET_FULL_RECT);rim.offset_left=6;rim.offset_right=-6;rim.offset_top=6;rim.offset_bottom=-6
	time_chip=PanelContainer.new();time_chip.mouse_filter=MOUSE_FILTER_IGNORE;time_chip.name="DesktopTime";desktop_ui.add_child(time_chip);time_chip.anchor_left=.078;time_chip.anchor_top=.042;time_chip.offset_right=85
	desktop_clock=Label.new();desktop_clock.add_theme_font_size_override("font_size",21);desktop_clock.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;time_chip.add_child(desktop_clock)
	tool_exit=_button(self,"×",func():dismissed.emit());tool_exit.name="NotebookExit";tool_exit.z_index=4;tool_exit.custom_minimum_size=Vector2(32,32);Prism.button(tool_exit,Color("#fff5fbe4"),Color("#fffbff"),11,2);tool_exit.add_theme_font_size_override("font_size",23);tool_exit.tooltip_text="Закрыть ноутбук"
	wm=Windows.new();desktop_ui.add_child(wm);wm.set_anchors_and_offsets_preset(PRESET_FULL_RECT);wm.app_focused.connect(_focus_dock);wm.app_closed.connect(func(_id:String):_focus_dock(wm.active))
	dock=PanelContainer.new();dock.name="DesktopDock";desktop_ui.add_child(dock);dock.set_anchors_and_offsets_preset(PRESET_TOP_LEFT)
	rail=HBoxContainer.new();rail.name="DockIcons";rail.alignment=BoxContainer.ALIGNMENT_CENTER;dock.add_child(rail)
	for app in APPS:
		if app[0]=="trash":
			var divider:=ColorRect.new();divider.name="TrashDivider";divider.color=Color("#d2b3d6a0");divider.custom_minimum_size.x=1;divider.mouse_filter=MOUSE_FILTER_IGNORE;rail.add_child(divider)
		_desktop_shortcut(app[0],app[1],load(ICON_DIR+app[0]+".png"))
	workspace.resized.connect(_layout_dock)
	if not resized.is_connected(_layout_desktop):resized.connect(_layout_desktop)
	opening=Opening.new();opening.mouse_filter=MOUSE_FILTER_STOP;opening.z_index=5;add_child(opening);opening.set_anchors_and_offsets_preset(PRESET_FULL_RECT);opening.hide()
	_refresh_desktop_backdrop();_layout_desktop();show();_app("scripts");_start_opening()
func _light_wallpaper()->bool:return wallpaper_index in [1,2,3,4]
func _desktop_surround()->Color:return [Color("#f6e5e8"),Color("#e9d8f8"),Color("#dce7f1"),Color("#dfeaf7"),Color("#241132")][wallpaper_index-1]
# F6 exact desktop aperture and dock geometry, independent of the 3D world camera.
func _desktop_target_rect()->Rect2:
	var ratio:=minf(size.x/1280.,maxf(1.,size.y-48.)/720.)
	var extent:=(Vector2(1280,720)*ratio).round()
	return Rect2(Vector2(roundf((size.x-extent.x)*.5),maxf(44.,roundf((size.y-extent.y)*.5))),extent)
func _layout_desktop():
	if not is_instance_valid(workspace):return
	if opening_t>=Opening.START_ZOOM and opening_t<Opening.END_CROSSFADE:return
	var target:=_desktop_target_rect();workspace.size=target.size;workspace.position=target.position;tool_exit.size=Vector2(32,32);tool_exit.position=Vector2(target.end.x-40.,maxf(2.,floorf((target.position.y-tool_exit.size.y)*.5))).round();_layout_dock()
func _dock_style(light:bool)->StyleBoxFlat:
	var glass:=Prism.glass(26,9);glass.bg_color=Color("#fff6fbdc") if light else Color("#f6e5f7df");glass.border_color=Color("#fffaff");glass.shadow_color=Color("#4c28492e");return glass
func _filtered_dock_icon(art:Texture2D)->Texture2D:
	var id:=art.get_instance_id()
	if dock_texture_cache.has(id):return dock_texture_cache[id]
	var pixels:=art.get_image()
	if pixels.is_compressed() and pixels.decompress()!=OK:return art
	if not pixels.has_mipmaps():pixels.generate_mipmaps()
	var filtered:=ImageTexture.create_from_image(pixels);dock_texture_cache[id]=filtered;return filtered
func _desktop_shortcut(id:String,caption:String,art:Texture2D):
	var shortcut:=Button.new();shortcut.name="desktop_"+id;rail.add_child(shortcut);shortcut.tooltip_text=caption;shortcut.focus_mode=Control.FOCUS_ALL;shortcut.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	Prism.button(shortcut,Color.TRANSPARENT,Color.TRANSPARENT,12,0)
	shortcut.add_theme_stylebox_override("hover",Prism.plate(Color("#f4dff36c"),Color("#e9cdeb"),12,0));shortcut.add_theme_stylebox_override("pressed",Prism.plate(Color("#eacceb"),Color("#cba0db"),12,0));shortcut.add_theme_stylebox_override("disabled",Prism.plate(Color.TRANSPARENT,Color.TRANSPARENT,12,0))
	var stack:=VBoxContainer.new();stack.name="AppStack";stack.mouse_filter=MOUSE_FILTER_IGNORE;stack.add_theme_constant_override("separation",2);stack.alignment=BoxContainer.ALIGNMENT_CENTER;shortcut.add_child(stack);stack.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var picture:=TextureRect.new();picture.name="AppIcon";picture.mouse_filter=MOUSE_FILTER_IGNORE;picture.texture=_filtered_dock_icon(art);picture.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS;picture.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;picture.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;picture.size_flags_horizontal=SIZE_SHRINK_CENTER;stack.add_child(picture)
	var label:=Label.new();label.name="AppLabel";label.text=caption;label.mouse_filter=MOUSE_FILTER_IGNORE;label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER;Prism.heading(label,13);label.add_theme_color_override("font_color",Color("#58355e"));stack.add_child(label)
	var indicator:=ColorRect.new();indicator.name="Indicator";indicator.color=Color("#b16ac6");indicator.modulate.a=0.;indicator.custom_minimum_size=Vector2(12,3);indicator.size_flags_horizontal=SIZE_SHRINK_CENTER;indicator.mouse_filter=MOUSE_FILTER_IGNORE;stack.add_child(indicator)
	dock_buttons.append(shortcut);dock_by_id[id]=shortcut
	# Unported apps keep the approved art and plate; only availability differs.
	shortcut.disabled=id=="console"
	if shortcut.disabled:shortcut.tooltip_text=caption+" · Недоступно"
	else:shortcut.pressed.connect(_toggle_desktop_app.bind(id))
func _layout_dock():
	if not is_instance_valid(workspace) or workspace.size.x<1. or dock_buttons.is_empty():return
	var gap:=clampi(roundi(workspace.size.x*.009),3,11);var margin:=clampi(roundi(workspace.size.x*.012),7,13);var tile_width:=clampf((workspace.size.x-42.-2*margin-7*gap-1)/7.,33.,94.);var icon_edge:=minf(75.,minf(tile_width-7.,workspace.size.x*.085));var label_size:=clampi(floori(tile_width*.15),9,14);var cell_height:=icon_edge+float(label_size)*1.6+10.
	rail.add_theme_constant_override("separation",gap);var plate:=dock.get_theme_stylebox("panel") as StyleBoxFlat;plate.content_margin_left=margin;plate.content_margin_right=margin;plate.content_margin_top=7;plate.content_margin_bottom=7
	for button in dock_buttons:
		button.custom_minimum_size=Vector2(tile_width,cell_height);var picture:=button.get_node("AppStack/AppIcon") as TextureRect;picture.custom_minimum_size=Vector2.ONE*icon_edge;var label:=button.get_node("AppStack/AppLabel") as Label;label.add_theme_font_size_override("font_size",label_size)
	dock.reset_size();var bottom:=clampf(workspace.size.y*.04,12,25);var dock_height:=dock.get_combined_minimum_size().y;dock.position=Vector2(roundf((workspace.size.x-dock.size.x)*.5),roundf(workspace.size.y-dock_height-bottom));wm.reserve_dock(dock_height+bottom+5.)
func _focus_dock(active:String):
	for id in dock_by_id:
		var button:Button=dock_by_id[id];var sty:=button.get_theme_stylebox("normal") as StyleBoxFlat;sty.bg_color=Color("#eed6f364") if id==active else Color.TRANSPARENT;sty.border_color=Color("#e0c3e6");sty.set_border_width_all(1 if id==active else 0);var dot:=button.get_node("AppStack/Indicator") as ColorRect;dot.modulate.a=1. if wm.is_open(id) else 0.
func _toggle_desktop_app(app:String):
	if wm.is_open(app) and wm.active==app:wm.minimize(app);_focus_dock(wm.active)
	elif wm.windows.has(app):wm.focus_app(app)
	else:_app(app)
func _refresh_desktop_backdrop():
	var light:=_light_wallpaper();desktop_clock.add_theme_color_override("font_color",Prism.INK if light else Color("#fff6ff"));time_chip.add_theme_stylebox_override("panel",Prism.plate(Color("#fff9fbe0"),Color("#aa78915e"),10,7) if light else Prism.plate(Color("#3a1c43ac"),Color("#ffe3fb72"),10,7));rim.add_theme_stylebox_override("panel",Prism.plate(Color.TRANSPARENT,Color("#91648649") if light else Color("#ffe7f756"),24,0));dock.add_theme_stylebox_override("panel",_dock_style(light));shade.color=_desktop_surround();_layout_dock()
func _start_opening():
	if DisplayServer.get_name()=="headless":return
	opening_t=0.;tool_exit.hide();opening.show();_present_opening()
func _process(delta:float):
	if visible and is_instance_valid(desktop_clock):
		var time:=Time.get_time_dict_from_system();desktop_clock.text="%02d:%02d"%[time.hour,time.minute]
	if not visible or opening_t<0.:return
	opening_t+=delta;_present_opening()
	if opening_t>=Opening.FINISH:_finish_opening()
func _present_opening():
	opening.target_rect=_desktop_target_rect();opening.present(opening_t);opening.visible=opening_t<Opening.END_CROSSFADE;workspace.modulate.a=1. if opening_t>=Opening.START_ZOOM else 0.;shade.color=Color("#2411325c").lerp(_desktop_surround(),smoothstep(.42,.98,opening.zoom()));shade.modulate.a=opening.darkness()
	if opening_t>=Opening.START_ZOOM and opening_t<Opening.END_CROSSFADE:
		var frame:Rect2=opening.screen_rect();workspace.position=frame.position;workspace.scale=frame.size/workspace.size
	else:workspace.scale=Vector2.ONE;_layout_desktop()
	desktop_ui.modulate.a=smoothstep(Opening.REVEAL_SCRIPTS,Opening.FINISH,opening_t)
func _finish_opening():
	opening_t=-1.;opening.hide();workspace.modulate.a=1.;workspace.scale=Vector2.ONE;shade.modulate.a=1.;shade.color=_desktop_surround();desktop_ui.modulate.a=1.;tool_exit.show();_layout_desktop()
func route_pointer(event:InputEventMouse)->bool:
	return opening_t>=0. or (is_instance_valid(wm) and wm.pointer(event))
func _app(id:String):
	if is_instance_valid(wm.window_for(id)):
		wm.focus_app(id);return
	var specs:Dictionary={"scripts":["Скрипты","#d8ceff",Vector2(940,510)],"console":["Консоль","#d8e6ff",Vector2(590,350)],"gallery":["Галерея","#ccf6e8",Vector2(740,470)],"notes":["Заметки","#ffe6bd",Vector2(615,396)],"messages":["Сообщения","#ffcee8",Vector2(535,445)],"wallpapers":["Обои","#e0caff",Vector2(740,430)],"trash":["Корзина","#ffdaef",Vector2(690,430)]}
	if not specs.has(id) or id=="console":return
	var spec:Array=specs[id];var win:Control=wm.spawn(id,spec[0],_filtered_dock_icon(load(ICON_DIR+id+".png")),Color(spec[1]),spec[2],Vector2(435,280) if id=="messages" else Vector2(448,290))
	if id=="scripts":_fill_scripts(win);return
	if id=="wallpapers":WallpaperCollection.present(self,win.body);return
	var app:=JournalApps.new();app.name="YukiJournalApp";app.embedded=true;win.body.add_child(app)
	match id:
		"notes":app.show_notes()
		"trash":app.show_trash()
		"gallery":app.show_gallery()
		"messages":app.show_messages()
func _clear_app(body:Control):
	for child in body.get_children():body.remove_child(child);child.queue_free()
func _fill_scripts(win:Control):
	library_home=true;library_buttons.clear();library_toggles.clear();library_deletes.clear();_clear_app(win.body);_clear_app(win.footer);win.footer.hide()
	var actions:=HBoxContainer.new();actions.alignment=BoxContainer.ALIGNMENT_END;win.body.add_child(actions)
	_desktop_button("script_examples","К скриптам" if show_examples else "Примеры",actions,func():show_examples=not show_examples;_fill_scripts(win))
	new_button=_desktop_button("new","+  Новый скрипт",actions,func():new_requested.emit(),null,true)
	var entries:Array=[]
	if show_examples:
		entries=[{"id":"fox_heals","name":"Лисья аптечка","detail":"Потеря здоровья · Лечение 8","ready":true},{"id":"luna_lands","name":"Цветное приземление","detail":"Приземление · Цвет","ready":false},{"id":"fox_timer","name":"Пора гулять","detail":"Таймер · Пробуждение · Гуляет","ready":false},{"id":"donut_two_rules","name":"Пончик с двумя правилами","detail":"После броска · Сон · 2 правила","ready":false},{"id":"fox_mirror","name":"Прыгай за мной","detail":"Прыжок · Прыжок","ready":false},{"id":"fox_grow","name":"Растущая лисичка","detail":"Таймер · Размер + 0.2","ready":true},{"id":"fox_sleep","name":"Ночная смена","detail":"Засыпание · Скорость · 2 правила","ready":true}]
	else:
		entries=[{"id":"preset","name":"Сонная лисичка","detail":"После броска · Засыпает","ready":false},{"id":"jump","name":"Невесомость","detail":"Прыжок · Гравитация  0,0","ready":false}]
		for id in list_records:
			var p:Dictionary=list_records[id];var r:Dictionary=p.rules[0];var summary:String=("Таймер" if r.event=="TIMER" else str(r.event))+" · "+str(r.actions[0].field)
			entries.append({"id":id,"name":p.name,"detail":summary,"ready":true,"enabled":p.enabled})
	var scroll:=ScrollContainer.new();scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;scroll.custom_minimum_size.y=minf(entries.size()*72.,288.);win.body.add_child(scroll)
	var list:=VBoxContainer.new();list.size_flags_horizontal=SIZE_EXPAND_FILL;list.add_theme_constant_override("separation",6);scroll.add_child(list)
	for entry in entries:_library_row(list,entry)
func _library_row(parent:Control,entry:Dictionary):
	var row:=HBoxContainer.new();row.add_theme_constant_override("separation",7);parent.add_child(row)
	var id:Variant=entry.id;var tile:=_button(row,"",func():
		if typeof(id)==TYPE_INT:program_selected.emit(id)
		elif entry.ready:new_requested.emit();_example(id))
	tile.custom_minimum_size.y=63;tile.size_flags_horizontal=SIZE_EXPAND_FILL;Prism.button(tile,Color("#fffbfe"),Prism.EDGE,16,6)
	var inner:=HBoxContainer.new();tile.add_child(inner);inner.set_anchors_and_offsets_preset(PRESET_FULL_RECT);inner.offset_left=11;inner.offset_right=-11;inner.add_theme_constant_override("separation",10);inner.mouse_filter=MOUSE_FILTER_IGNORE
	var art:=_reference_icon(str(id))
	Prism.badge(inner,art,Color("#bdeffc") if str(id)=="jump" else Color("#ffe0ae"),43)
	var stack:=VBoxContainer.new();stack.size_flags_horizontal=SIZE_EXPAND_FILL;stack.alignment=BoxContainer.ALIGNMENT_CENTER;stack.mouse_filter=MOUSE_FILTER_IGNORE;inner.add_child(stack)
	var title:=_label(str(entry.name),17);title.mouse_filter=MOUSE_FILTER_IGNORE;stack.add_child(title)
	var detail:=Label.new();detail.text=str(entry.detail);detail.add_theme_font_size_override("font_size",14);detail.mouse_filter=MOUSE_FILTER_IGNORE;detail.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;detail.add_theme_color_override("font_color",Prism.MUTED);stack.add_child(detail)
	var chevron:=Label.new();chevron.text="›";chevron.add_theme_font_size_override("font_size",27);chevron.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;chevron.add_theme_color_override("font_color",Color("#894dbd"));chevron.mouse_filter=MOUSE_FILTER_IGNORE;inner.add_child(chevron)
	tile.disabled=not entry.ready
	if tile.disabled:tile.tooltip_text="Недоступно";tile.add_theme_stylebox_override("disabled",Prism.plate(Color("#fffbfe"),Prism.EDGE,16,6))
	library_buttons[id]=tile
	if typeof(id)==TYPE_INT:
		var carrier:=TextureRect.new();carrier.texture=preload("res://assets/meadows_slice/ui/notebook/book.svg");carrier.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;carrier.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;carrier.custom_minimum_size=Vector2(38,38);carrier.size_flags_vertical=SIZE_SHRINK_CENTER;row.add_child(carrier)
		var toggle:=_button(row,"Вкл." if entry.enabled else "Выкл.",func():program_toggled.emit(id));toggle.custom_minimum_size.x=75;toggle.size_flags_vertical=SIZE_SHRINK_CENTER;toggle.add_theme_stylebox_override("normal",Prism.plate(Color("#cbf3e5") if entry.enabled else Color("#f3edf6"),Color("#7bbcaa") if entry.enabled else Color("#ccbad6"),16,8));toggle.tooltip_text="Выключить" if entry.enabled else "Включить";library_toggles[id]=toggle
		var trash:=_button(row,"",func():program_deleted.emit(id));trash.icon=preload("res://assets/meadows_slice/ui/notebook/bin.svg");trash.expand_icon=true;trash.custom_minimum_size=Vector2(36,36);trash.size_flags_vertical=SIZE_SHRINK_CENTER;trash.tooltip_text="Удалить";library_deletes[id]=trash
func _reference_icon(id:String)->Texture2D:
	# Same original glyph sheet and sampling pipeline as F6 YukiIcons.parameter.
	var i:=3 if id=="jump" else 0
	if id in ["fox_heals"]:i=5
	elif id=="fox_grow":i=1
	elif id=="fox_sleep":i=0
	var atlas:=AtlasTexture.new();atlas.atlas=preload("res://assets/meadows_slice/ui/notebook/glyphs.svg");atlas.region=Rect2((i%6)*192,floori(i/6.)*192,192,192);atlas.filter_clip=true
	return preload("res://scripts/meadows/meadow_small_art.gd").sampling_texture(atlas)
func _example(id:String):
	var fox:Dictionary={}
	for r in known:
		if str(r.id)=="MEADOWS_FOX":fox=r;break
	if fox.is_empty():return
	var body_src:="";var title:=""
	match id:
		"fox_heals":title="Лисья аптечка";body_src="WHEN FOX.HURT\n    IF FOX.HEALTH < 35\n        FOX.HEAL(8)\n    END\nEND"
		"fox_grow":title="Растущая лисичка";body_src="EVERY 5 MINUTES\n    FOX.SIZE + 0.2\nEND"
		"fox_sleep":title="Ночная смена";body_src="WHEN FOX.SLEEP\n    FOX.SPEED = 1\nEND\n\nWHEN FOX.WAKE\n    FOX.SPEED = 2\nEND"
	if not body_src.is_empty():code.text='NAME "%s"\nBIND FOX = "%s"\nON NOTEBOOK\n\n%s'%[title,fox.id,body_src]
func _fill_editor(win:Control):
	library_home=false;_clear_app(win.body);_clear_app(win.footer);win.footer.hide()
	var back:=HBoxContainer.new();win.body.add_child(back);back_button=_desktop_button("back","‹  Все скрипты",back,func():_fill_scripts(win))
	win.body.add_child(_label("Мои скрипты",18))
	var library:=HBoxContainer.new();win.body.add_child(library)
	program_list=OptionButton.new();Prism.button(program_list);library.add_child(program_list);program_list.size_flags_horizontal=SIZE_EXPAND_FILL
	program_list.item_selected.connect(func(i:int):
		if program_list.get_item_id(i)==0:new_requested.emit()
		else:program_selected.emit(program_list.get_item_id(i)))
	new_button=_button(library,"+",func():new_requested.emit())
	var split:=HBoxContainer.new();split.add_theme_constant_override("separation",16);win.body.add_child(split);split.size_flags_vertical=SIZE_EXPAND_FILL
	var left:=VBoxContainer.new();left.custom_minimum_size.x=204;split.add_child(left)
	participant_summary=_label("Участники",14);participant_summary.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;left.add_child(participant_summary);left.add_child(Prism.divider());left.add_child(_label("Доступные цели",14))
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
	_sync_participants()
	var actions:=HBoxContainer.new();win.body.add_child(actions);create_button=_button(actions,"Создать",func():install_requested.emit(code.text));stop_button=_button(actions,"Остановить",func():
		if installed_rule.get("enabled",false):stop_requested.emit()
		else:resume_requested.emit())
	Prism.button(create_button,Prism.SELECTED);create_button.disabled=known.is_empty();stop_button.disabled=installed_rule.is_empty();stop_button.text="Остановить" if installed_rule.get("enabled",false) else "Запустить"
	refresh_programs(list_records,active_id)
	status=_label("",14);win.body.add_child(status);result(_report())
func _bonus_available()->bool:return false
func _bonus_selected()->bool:return false
func _current_wallpaper()->Texture2D:return WALLPAPERS[_wallpaper_index]
func _current_wallpaper_name()->String:return WALL_NAMES[_wallpaper_index]
func _desktop_button(_id:String,caption:String,parent:Control,action:Callable,art:Texture2D=null,active:=false)->Button:
	var button:=_button(parent,caption,action);Prism.button(button,Prism.SELECTED if active else Prism.PAPER);button.add_theme_constant_override("icon_max_width",21);button.add_theme_font_size_override("font_size",14);button.custom_minimum_size.y=34
	if art!=null:button.icon=art
	return button
func _choose_wallpaper(index:int):
	if index<0 or index>=WALLPAPERS.size():return
	_wallpaper_index=index;var prefs:=ConfigFile.new();prefs.load(DESKTOP_PREFS);prefs.set_value("desktop","wallpaper_collection",WALL_COLLECTION_VERSION);prefs.set_value("desktop","wallpaper",index);prefs.save(DESKTOP_PREFS)
	wall.texture=_current_wallpaper();_refresh_desktop_backdrop()
	var win:Control=wm.window_for("wallpapers")
	if is_instance_valid(win):_clear_app(win.body);WallpaperCollection.present(self,win.body)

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
	_sync_participants()
	if is_instance_valid(stop_button):stop_button.disabled=installed_rule.is_empty();stop_button.text="Остановить" if installed_rule.get("enabled",false) else "Запустить"
	if is_instance_valid(create_button):create_button.text="Создать" if installed_rule.is_empty() else "Сохранить"
	result(_report())

func refresh_programs(records:Dictionary,selected:int):
	list_records=records;active_id=selected
	if library_home and is_instance_valid(wm):
		var win:Control=wm.window_for("scripts")
		if is_instance_valid(win):_fill_scripts(win)
		return
	if not is_instance_valid(program_list):return
	program_list.clear();program_list.add_item("Новый скрипт",0)
	for id in records:
		var p:Dictionary=records[id];program_list.add_item(("●  " if p.enabled else "○  ")+str(p.name),id)
		if id==selected:program_list.select(program_list.item_count-1)
func load_draft():
	var win:Control=wm.window_for("scripts")
	if is_instance_valid(win):_fill_editor(win)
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


func open_document(source:String):
	var win:Control=wm.window_for("scripts")
	if is_instance_valid(win):_fill_editor(win);code.text=source
func _sync_participants():
	if library_home or not is_instance_valid(participant_summary) or not is_instance_valid(chooser):return
	if installed_rule.is_empty():participant_summary.text="Участники нового скрипта";return
	var bindings:Dictionary=installed_rule.get("bindings",{});var names:PackedStringArray=[];var first:=-1
	for alias in bindings:
		var found:=false
		for i in known.size():
			if known[i].id==bindings[alias]:
				names.append(str(known[i].name));found=true
				if first<0:first=i
				break
		if not found:names.append(alias)
	participant_summary.text="Участники: "+", ".join(names)
	if first>=0:chooser.select(first);_choose(first)
	else:chooser.select(-1);target_data.text="Цель недоступна"

func _set_yuki_cursor(active:bool):
	if active==_yuki_cursor_active:return
	_yuki_cursor_active=active
	if DisplayServer.get_name()=="headless":return
	if active:
		Input.set_custom_mouse_cursor(YUKI_CURSOR,Input.CURSOR_ARROW,Vector2(3,3));Input.set_custom_mouse_cursor(YUKI_CURSOR,Input.CURSOR_POINTING_HAND,Vector2(3,3));Input.set_custom_mouse_cursor(YUKI_TEXT_CURSOR,Input.CURSOR_IBEAM,Vector2(12,12))
		if not is_instance_valid(notebook_cursor):notebook_cursor=preload("res://ui/meadows_slice/notebook_hires_cursor_3d.gd").new();get_tree().root.add_child(notebook_cursor);notebook_cursor.setup(self)
	else:
		if is_instance_valid(notebook_cursor):notebook_cursor.release()
		Input.set_custom_mouse_cursor(WORLD_CURSOR,Input.CURSOR_ARROW,Vector2(4,4));Input.set_custom_mouse_cursor(null,Input.CURSOR_POINTING_HAND);Input.set_custom_mouse_cursor(null,Input.CURSOR_IBEAM)
func close_session():
	if is_instance_valid(opening):_finish_opening()
	if is_instance_valid(wm):wm.release_pointer()
	_set_yuki_cursor(false);hide()
func _exit_tree():_set_yuki_cursor(false)
