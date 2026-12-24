extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Prefs=preload("res://scripts/meadows/meadow_display_preferences.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
var cfg: String="user://console_d24_%d.cfg"%OS.get_process_id()
var path: String="user://console_d24_%d.json"%OS.get_process_id()
func _initialize(): call_deferred("_test")
func frames(n:int):
	for i in n: await process_frame
func key(k:Key):
	for pressed:bool in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=k
		e.physical_keycode=k
		e.pressed=pressed
		root.push_input(e,true)
func click(p:Vector2):
	var move:=InputEventMouseMotion.new()
	move.position=p
	root.push_input(move,true)
	for pressed in [true,false]:
		var e:=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT
		e.position=p
		e.pressed=pressed
		root.push_input(e,true)
func submit(s, console, command:String):
	click(s.game_rect().position+console.field.get_global_rect().get_center())
	await frames(3)
	console.field.text=command
	key(KEY_ENTER)
	await frames(4)
func _test():
	root.size=Vector2i(1280,800)
	Prefs.write_mode("FULLSCREEN",cfg)
	var s=Session.instantiate()
	s.display_path=cfg
	s.profile_path=path
	root.add_child(s)
	current_scene=s
	await frames(8)
	var w=s.world
	var access=w.access
	var avatar:int=access.avatar_access_level
	assert(access.wand_mode=="DEVELOPER")
	assert(w.hud.activate_tool("laptop"))
	key(KEY_ENTER)
	await frames(190)
	var book=w.notebook
	assert(book.has_focus_mode() and book._opening_t<0.0)
	click(s.game_rect().position+book._controls["desktop_console"].get_global_rect().get_center())
	await frames(20)
	assert(book._wm.active=="console" and is_instance_valid(book._console))
	var console=book._console
	await submit(s,console,"SET WAND_LEVEL PLAYFUL")
	assert(access.wand_mode=="PLAYFUL" and access.avatar_access_level==avatar)
	assert(console.feedback.text=="OK    WAND_LEVEL = PLAYFUL")
	assert(console.last_command.text=="SET WAND_LEVEL PLAYFUL" and console.field.text.is_empty())
	assert(console.status_icon.text=="✓" and console.status_icon.visible)
	await submit(s,console,"SET WAND_LEVEL UNKNOWN")
	assert(access.wand_mode=="PLAYFUL" and console.feedback.text=="Команда отклонена.")
	assert(console.last_command.text=="SET WAND_LEVEL UNKNOWN" and console.field.text.is_empty())
	assert(console.status_icon.text=="×" and console.find_children("CurrentCommand", "Label", true, false).size()==1)
	await submit(s,console,"SET WAND_LEVEL DEVELOPER;")
	assert(access.wand_mode=="PLAYFUL")
	await submit(s,console,"set  wand_mode  ordinary")
	assert(access.wand_mode=="ORDINARY")
	# The script editor cannot use the terminal-only command.
	assert(not book._language.parse("WHEN SELF.DROPPED THEN SET WAND_LEVEL DEVELOPER").ok)
	await submit(s,console,"SET WAND_LEVEL DEVELOPER")
	assert(access.wand_mode=="DEVELOPER")
	await submit(s,console,"SET ACCESS_LEVEL WAND DEVELOPER")
	assert(access.wand_mode=="DEVELOPER" and access.avatar_access_level==avatar)
	await submit(s,console,"SET WAND_LEVEL PLAYFUL")
	assert(access.wand_mode=="PLAYFUL")
	await submit(s,console,"SET TIME NIGHT")
	assert(w.world_clock.minute_of_day()==0 and w.daylight.night_mix>.8)
	assert(console.feedback.text=="OK    WORLD_TIME = 00:00")
	await submit(s,console,"TIME MORNING")
	assert(w.world_clock.minute_of_day()==360)
	await submit(s,console,"SET WORLD_TIME 19:00")
	assert(w.world_clock.minute_of_day()==1140)
	await submit(s,console,"SET TIME 25:99")
	assert(w.world_clock.minute_of_day()==1140 and console.feedback.text=="Команда отклонена.")
	await submit(s,console,"WORLD_TIME 00:30")
	assert(w.world_clock.minute_of_day()==30 and w.daylight.night_mix>.8)
	key(KEY_ESCAPE)
	await frames(4)
	assert(not book.has_focus_mode())
	console._submit("SET WAND_LEVEL DEVELOPER")
	assert(access.wand_mode=="PLAYFUL")
	assert(w.save_meadow_profile())
	var state:Dictionary=Profile.make(w)
	assert(state.wand_mode=="PLAYFUL" and absf(float(state.clock.day_minute)-30.0)<1.0)
	assert(Profile.load_scene(s,path))
	await frames(12)
	var restored=current_scene
	assert(restored.world.access.wand_mode=="PLAYFUL" and restored.world.access.avatar_access_level==avatar)
	assert(not restored.desktop_unlocked())
	assert(restored.world.world_clock.minute_of_day()==30 and restored.world.daylight.night_mix>.8)
	for f in [path,path+".bak",cfg]:
		if FileAccess.file_exists(f): DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	print("PASS Yuki console real notebook/UI, aliases, reject unknown and script, closed-console refusal, wand mode persists")
	quit()
