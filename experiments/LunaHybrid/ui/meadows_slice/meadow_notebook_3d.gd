extends Control
signal dismissed
signal install_requested(source:String)
signal stop_requested
signal resume_requested
signal new_requested
signal program_selected(id:int)
signal program_toggled(id:int)
signal program_deleted(id:int)
signal world_pick_requested(species:String,slot:String)
const LibrarySummary=preload("res://ui/meadows_slice/meadow_yuki_library_summary_3d.gd")
const Prism=preload("res://ui/meadows_slice/meadow_yuki_prism.gd")
const Windows=preload("res://ui/meadows_slice/yuki_windows.gd")
const Opening=preload("res://ui/meadows_slice/meadow_yuki_opening.gd")
const YUKI_CURSOR=preload("res://assets/ui/cursor/yuki-pointer.svg")
const YUKI_TEXT_CURSOR=preload("res://assets/ui/cursor/yuki-text.svg")
const WORLD_CURSOR=preload("res://assets/ui/cursor/prism.png")
var _yuki_cursor_active:=false
var notebook_cursor:CanvasLayer
const Console=preload("res://scripts/meadows/meadow_console_3d.gd")
var runtime_owner:Node
var console:Control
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
var editor_view:Control
var library_home:=true
var pending_reference:=""
var used_references:Array[String]=[]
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
	shortcut.pressed.connect(_toggle_desktop_app.bind(id))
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
	if not library_home and is_instance_valid(editor_view) and is_instance_valid(editor_view.picker) and editor_view.picker.get_global_rect().has_point(event.position):return false
	return opening_t>=0. or (is_instance_valid(wm) and wm.pointer(event))
func _app(id:String):
	if is_instance_valid(wm.window_for(id)):
		wm.focus_app(id);return
	var specs:Dictionary={"scripts":["Скрипты","#d8ceff",Vector2(940,510)],"console":["Консоль","#d8e6ff",Vector2(590,350)],"gallery":["Галерея","#ccf6e8",Vector2(740,470)],"notes":["Заметки","#ffe6bd",Vector2(615,396)],"messages":["Сообщения","#ffcee8",Vector2(535,445)],"wallpapers":["Обои","#e0caff",Vector2(740,430)],"trash":["Корзина","#ffdaef",Vector2(690,430)]}
	if not specs.has(id):return
	var spec:Array=specs[id];var win:Control=wm.spawn(id,spec[0],_filtered_dock_icon(load(ICON_DIR+id+".png")),Color(spec[1]),spec[2],Vector2(435,280) if id=="messages" else Vector2(448,290))
	if id=="scripts":_fill_scripts(win);return
	if id=="console":
		console=Console.new();console.name="EterniaConsole";console.setup(runtime_owner.game.world,runtime_owner);win.body.add_child(console);return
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
		entries=[{"id":"fox_heals","name":"Лисья аптечка","detail":"Потеря здоровья · Лечение 8","ready":true},{"id":"luna_lands","name":"Цветное приземление","detail":"Приземление · Цвет","ready":false},{"id":"fox_timer","name":"Пора гулять","detail":"Таймер · Пробуждение · Гуляет","ready":false},{"id":"donut_two_rules","name":"Пончик с двумя правилами","detail":"После броска · Сон · 2 правила","ready":known.any(func(row):return row.id=="DONUT")},{"id":"fox_mirror","name":"Прыгай за мной","detail":"Прыжок · Прыжок","ready":false},{"id":"fox_grow","name":"Растущая лисичка","detail":"Таймер · Размер + 0.2","ready":true},{"id":"fox_sleep","name":"Ночная смена","detail":"Засыпание · Скорость · 2 правила","ready":true}]
	else:
		entries=[{"id":"preset","name":"Сонная лисичка","detail":"После броска · Засыпает","ready":true},{"id":"jump","name":"Невесомость","detail":"Прыжок · Гравитация  0,0","ready":false}]
		entries=entries.filter(func(entry):return str(entry.id) not in used_references)
		for id in list_records:
			var p:Dictionary=list_records[id];var summary:=LibrarySummary.row(p,runtime_owner)
			entries.append({"id":id,"name":p.name,"detail":summary.detail,"thumbnail":summary.thumbnail,"candy":summary.candy,"ready":true,"enabled":p.enabled,"carrier_icon":p.get("carrier_icon",null)})
	var scroll:=ScrollContainer.new();scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;scroll.custom_minimum_size.y=minf(entries.size()*72.,288.);win.body.add_child(scroll)
	var bar:=scroll.get_v_scroll_bar()
	for state in [&"scroll",&"grabber",&"grabber_highlight",&"grabber_pressed"]:
		var paint:=Color("#fae6f0") if state==&"scroll" else Color("#d190b2")
		var style:=_library_skin(paint,paint,4);style.content_margin_left=4;style.content_margin_right=4;bar.add_theme_stylebox_override(state,style)
	var list:=VBoxContainer.new();list.size_flags_horizontal=SIZE_EXPAND_FILL;list.add_theme_constant_override("separation",6);scroll.add_child(list)
	for entry in entries:_library_row(list,entry)
func _library_row(parent:Control,entry:Dictionary):
	var row:=HBoxContainer.new();row.add_theme_constant_override("separation",7);parent.add_child(row)
	var id:Variant=entry.id;var tile:=_button(row,"",func():
		if typeof(id)==TYPE_INT:program_selected.emit(id)
		elif entry.ready:new_requested.emit();_example(id))
	tile.custom_minimum_size.y=63;tile.size_flags_horizontal=SIZE_EXPAND_FILL;Prism.button(tile,Color("#fffbfe"),Prism.EDGE,16,6)
	var inner:=HBoxContainer.new();tile.add_child(inner);inner.set_anchors_and_offsets_preset(PRESET_FULL_RECT);inner.offset_left=11;inner.offset_right=-11;inner.add_theme_constant_override("separation",10);inner.mouse_filter=MOUSE_FILTER_IGNORE
	var art:Texture2D=entry.get("thumbnail",null)
	if art==null:art=_reference_icon(str(id))
	Prism.badge(inner,art,entry.get("candy",Color("#bdeffc") if str(id)=="jump" else Color("#ffe0ae")),43)
	var stack:=VBoxContainer.new();stack.size_flags_horizontal=SIZE_EXPAND_FILL;stack.alignment=BoxContainer.ALIGNMENT_CENTER;stack.mouse_filter=MOUSE_FILTER_IGNORE;inner.add_child(stack)
	var title:=_label(str(entry.name),17);title.mouse_filter=MOUSE_FILTER_IGNORE;title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;stack.add_child(title)
	var detail:=Label.new();detail.text=str(entry.detail);detail.add_theme_font_size_override("font_size",14);detail.mouse_filter=MOUSE_FILTER_IGNORE;detail.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;detail.add_theme_color_override("font_color",Prism.MUTED);stack.add_child(detail)
	var chevron:=Label.new();chevron.text="›";chevron.add_theme_font_size_override("font_size",27);chevron.vertical_alignment=VERTICAL_ALIGNMENT_CENTER;chevron.add_theme_color_override("font_color",Color("#894dbd"));chevron.mouse_filter=MOUSE_FILTER_IGNORE;inner.add_child(chevron)
	tile.disabled=not entry.ready
	if tile.disabled:tile.tooltip_text="Недоступно";tile.add_theme_stylebox_override("disabled",Prism.plate(Color("#fffbfe"),Prism.EDGE,16,6))
	library_buttons[id]=tile
	if typeof(id)==TYPE_INT:
		var carrier:=TextureRect.new();carrier.texture=entry.get("carrier_icon") if entry.get("carrier_icon")!=null else preload("res://assets/meadows_slice/ui/notebook/book.svg");carrier.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;carrier.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;carrier.custom_minimum_size=Vector2(38,38);carrier.size_flags_vertical=SIZE_SHRINK_CENTER;row.add_child(carrier)
		var toggle:=_button(row,"Вкл." if entry.enabled else "Выкл.",func():program_toggled.emit(id));toggle.custom_minimum_size=Vector2(75,36);toggle.size_flags_vertical=SIZE_SHRINK_CENTER;_library_toggle_skin(toggle,entry.enabled);toggle.tooltip_text="Выключить" if entry.enabled else "Включить";library_toggles[id]=toggle
		var trash:=_button(row,"",func():program_deleted.emit(id));trash.icon=preload("res://assets/meadows_slice/ui/notebook/bin.svg");trash.custom_minimum_size=Vector2(30,30);trash.add_theme_constant_override("icon_max_width",30);trash.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER;trash.size_flags_vertical=SIZE_SHRINK_CENTER;trash.tooltip_text="Удалить";library_deletes[id]=trash
		for state in [&"normal",&"hover",&"pressed",&"focus"]:trash.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		trash.mouse_entered.connect(func():trash.modulate=Color("#f9e3ee"));trash.mouse_exited.connect(func():trash.modulate=Color.WHITE)
func _library_toggle_skin(toggle:Button,active:bool):
	# Exact F6 _button style, followed by its installed-row normal override.
	toggle.add_theme_constant_override("icon_max_width",32);toggle.add_theme_font_size_override("font_size",16)
	for state in [&"font_color",&"font_pressed_color",&"font_hover_color",&"font_focus_color",&"font_disabled_color"]:toggle.add_theme_color_override(state,Color("#48283c"))
	var edge:=Color("#d28ba9")
	toggle.add_theme_stylebox_override("normal",_library_skin(Color("#cbf3e5") if active else Color("#f3edf6"),Color("#7bbcaa") if active else Color("#ccbad6"),16))
	toggle.add_theme_stylebox_override("disabled",_library_skin(Color("#fff1f8"),edge,8))
	toggle.add_theme_stylebox_override("hover",_library_skin(Color("#f8c5dd"),edge,8))
	toggle.add_theme_stylebox_override("pressed",_library_skin(Color("#ec9cbe"),edge,8))
	toggle.add_theme_stylebox_override("focus",_library_skin(Color.TRANSPARENT,Color("#ac537c"),8))
func _library_skin(fill:Color,edge:Color,radius:int)->StyleBoxFlat:
	var s:=StyleBoxFlat.new();s.bg_color=fill;s.border_color=edge;s.set_border_width_all(1);s.set_corner_radius_all(radius);s.content_margin_top=6;s.content_margin_bottom=6;s.content_margin_left=10;s.content_margin_right=10;return s
func _reference_icon(id:String)->Texture2D:
	# Same original glyph sheet and sampling pipeline as F6 YukiIcons.parameter.
	var i:=3 if id=="jump" else 0
	if id in ["fox_heals"]:i=5
	elif id=="fox_grow":i=1
	elif id=="fox_sleep":i=0
	var atlas:=AtlasTexture.new();atlas.atlas=preload("res://assets/meadows_slice/ui/notebook/glyphs.svg");atlas.region=Rect2((i%6)*192,floori(i/6.)*192,192,192);atlas.filter_clip=true
	return preload("res://scripts/meadows/meadow_small_art.gd").sampling_texture(atlas)
func _example(id:String):
	if id=="preset":
		pending_reference=id;editor_view.sleep_reference();return
	show_examples=false
	var fox:Dictionary={}
	for r in known:
		if str(r.id)=="MEADOWS_FOX":fox=r;break
	if fox.is_empty():return
	var body_src:="";var title:=""
	match id:
		"donut_two_rules":
			open_document('NAME "Пончик с двумя правилами"\nBIND DONUT = "DONUT"\nBIND FOX = "%s"\nON DONUT\n\nWHEN DONUT.DROP\n   FOX.ASLEEP = ON\nEND\n\nWHEN DONUT.PICKUP\n   FOX.ASLEEP = OFF\nEND'%fox.id,false);return
		"fox_heals":title="Лисья аптечка";body_src="WHEN FOX.HURT\n    IF FOX.HEALTH < 35\n        FOX.HEAL(8)\n    END\nEND"
		"fox_grow":title="Растущая лисичка";body_src="EVERY 5 MINUTES\n    FOX.SIZE + 0.2\nEND"
		"fox_sleep":title="Ночная смена";body_src="WHEN FOX.SLEEP\n    FOX.SPEED = 1\nEND\n\nWHEN FOX.WAKE\n    FOX.SPEED = 2\nEND"
	if not body_src.is_empty():open_document('NAME "%s"\nBIND FOX = "%s"\nON NOTEBOOK\n\n%s'%[title,fox.id,body_src],false)
func _fill_editor(win:Control,source:String="",existing:=false):
	library_home=false;_clear_app(win.body);_clear_app(win.footer);win.footer.hide()
	editor_view=preload("res://ui/meadows_slice/meadow_yuki_editor_3d.gd").new();editor_view.size_flags_vertical=SIZE_EXPAND_FILL;win.body.add_child(editor_view);editor_view.setup(win,known,source,existing)
	editor_view.back_requested.connect(func():pending_reference="";_fill_scripts(win));editor_view.install_requested.connect(func(text:String):install_requested.emit(text));editor_view.world_pick_requested.connect(func(species:String,slot:String):world_pick_requested.emit(species,slot))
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

func result(message:String):
	if not library_home and is_instance_valid(editor_view) and is_instance_valid(editor_view.error):editor_view.error.text=message
func installed(rule:Dictionary,executions:int,last:String):
	installed_rule=rule.duplicate();count=executions;outcome=last
	if not library_home and is_instance_valid(editor_view) and not rule.is_empty():editor_view.accept_saved(rule.source)
func refresh_programs(records:Dictionary,selected:int):
	list_records=records;active_id=selected
	if library_home and is_instance_valid(wm):
		var win:Control=wm.window_for("scripts")
		if is_instance_valid(win):_fill_scripts(win)
func commit_reference():
	if not pending_reference.is_empty() and pending_reference not in used_references:used_references.append(pending_reference)
	pending_reference=""
func load_draft():
	pending_reference=""
	var win:Control=wm.window_for("scripts")
	if is_instance_valid(win):_fill_editor(win)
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


func open_document(source:String,existing:=true):
	var win:Control=wm.window_for("scripts")
	if is_instance_valid(win):_fill_editor(win,source,existing)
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

func begin_world_pick():workspace.hide();shade.hide();tool_exit.hide()
func finish_world_pick(id:String=""):
	workspace.show();shade.show();tool_exit.show()
	if is_instance_valid(editor_view):
		if not id.is_empty():editor_view.selected_world_body(id)
		else:editor_view.cancel_world_pick()
