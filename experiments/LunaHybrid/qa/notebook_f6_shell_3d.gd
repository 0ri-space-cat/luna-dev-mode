extends "res://qa/notebook_runtime_3d.gd"
const Session=preload("res://shell/session_3d.tscn")
func _at(t:float,name:String):
	if DisplayServer.get_name()=="headless":return
	while panel.opening_t>=0. and panel.opening_t+0.00001<t:await process_frame
	await shot(name)
	print("BOOT sample ",name," actual=",panel.opening_t)
func _find_button(node:Node,tooltip:String)->Button:
	for b:Button in node.find_children("*","Button",true,false):
		if b.tooltip_text==tooltip or b.text==tooltip:return b
	return null
func _has_label(node:Node,caption:String)->bool:
	for l:Label in node.find_children("*","Label",true,false):
		if l.text==caption:return true
	return false
func _dock(app:String):
	click(panel.dock_by_id[app].get_global_rect().get_center());await frames(5);assert(panel.wm.active==app,app)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_NOTEBOOK_F6_SHELL_PROOF")
	if OS.get_environment("LUNA_PROFILE_SHELL")=="1":
		var host:Node=Session.instantiate();host.preferences_path="user://luna_qa_notebook_shell_%s.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;w=host.world
	else:w=Meadow.instantiate();root.add_child(w);current_scene=w
	await frames(hz/2);g=w.gameplay;panel=g.notebook.panel
	await select_tool("laptop");tap(KEY_ENTER)
	if DisplayServer.get_name()!="headless":
		assert(panel.opening_t>=0. and not panel.tool_exit.visible and g.hud.hud.visible==g.notebook.old_hud)
		await _at(0.,"00-boot-0");await _at(.5,"01-boot-05");await _at(1.5,"02-boot-15");await _at(2.65,"03-boot-265")
	await frames(4);assert(panel.opening_t<0. and panel.visible and paused and panel.library_home and panel._yuki_cursor_active and not g.hud.hud.visible)
	var plate:StyleBoxFlat=panel.dock.get_theme_stylebox("panel");assert(plate.bg_color==Color("#fff6fbdc") and plate.border_color==Color("#fffaff"))
	assert(panel.workspace.get_rect()==panel._desktop_target_rect() and panel.dock_buttons.size()==7)
	for button in panel.dock_buttons:assert(button.modulate.a==1.)
	assert(not panel.dock_by_id.console.disabled and not panel.dock_by_id.notes.disabled and not panel.dock_by_id.gallery.disabled and not panel.dock_by_id.messages.disabled and not panel.dock_by_id.trash.disabled)
	assert(panel.wm.window_for("scripts").size.x==940. and panel.dock_by_id.scripts.get_node("AppStack/Indicator").modulate.a==1.)
	if DisplayServer.get_name()!="headless":assert(is_instance_valid(panel.notebook_cursor) and panel.notebook_cursor.art.visible and panel.notebook_cursor.art.texture==panel.notebook_cursor.Yuki)
	await shot("04-library-dock")
	await _dock("notes");var notes:Control=panel.wm.window_for("notes").find_child("YukiJournalApp",true,false);assert(_has_label(notes,"Пончик в лесу"));var detail:=_find_button(notes,"Двойной всплеск");assert(detail!=null);click(detail.get_global_rect().get_center());await frames(3);assert(_has_label(notes,"Двойной всплеск"));await shot("05-notes-real")
	await _dock("messages");var messages:Control=panel.wm.window_for("messages").find_child("YukiJournalApp",true,false);var oni:=_find_button(messages,"Они");assert(oni!=null);click(oni.get_global_rect().get_center());await frames(3);assert(_has_label(messages,"11 из 10."));await shot("06-messages-real")
	await _dock("gallery");var gallery:Control=panel.wm.window_for("gallery").find_child("YukiJournalApp",true,false);var thumb:=_find_button(gallery,"Озеро Дубликатов");assert(thumb!=null);click(thumb.get_global_rect().get_center());await frames(3);assert(_has_label(gallery,"Озеро Дубликатов"));await shot("07-gallery-real")
	await _dock("trash");var trash:Control=panel.wm.window_for("trash").find_child("YukiJournalApp",true,false);assert(trash!=null);await shot("08-trash-real")
	await _dock("wallpapers");var previous:int=panel._wallpaper_index;var wp:Control=panel.wm.window_for("wallpapers");assert(wp.find_child("WallpaperCollection",true,false)!=null);var pick:=_find_button(wp,panel.WALL_NAMES[(previous+1)%5]);assert(pick!=null);click(pick.get_global_rect().get_center());await frames(4);assert(panel._wallpaper_index==(previous+1)%5);var prefs:=ConfigFile.new();assert(prefs.load(panel.DESKTOP_PREFS)==OK and prefs.get_value("desktop","wallpaper")==panel._wallpaper_index);await shot("09-wallpaper-real")
	var original:=_find_button(wp,panel.WALL_NAMES[previous]);assert(original!=null);click(original.get_global_rect().get_center());await frames(4);assert(panel._wallpaper_index==previous)
	await _dock("scripts");click(panel.dock_by_id.scripts.get_global_rect().get_center());await frames(4);assert(not panel.wm.is_open("scripts") and panel.wm.is_open("notes"));await shot("10-minimize-original-dock")
	click(panel.dock_by_id.scripts.get_global_rect().get_center());await frames(4);assert(panel.wm.is_open("scripts"));tap(KEY_ESCAPE);await frames(2);assert(not paused and not panel._yuki_cursor_active and not panel.visible and panel.opening_t<0.);await shot("11a-close-instant");tap(KEY_ENTER);await frames(hz*3);assert(panel.library_home and panel.wm.active=="scripts" and panel.wm.is_open("notes"));await shot("11-reopen-persistent-windows")
	click(panel.new_button.get_global_rect().get_center());await frames(3);assert(not panel.library_home and panel.editor_view.visible)
	print("PASS real F6 notebook shell original boot/dock/window geometry, original notes/messages/gallery/trash/wallpapers, persisted wallpaper and windows, console available ",hz);quit()
