extends SceneTree
# Real outer session input. Keyboard releases must not be lost when a virtual
# desktop modal takes ownership of input while a tool is held.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
var host:Node
var w:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func key(code:Key,down:bool):
	var e:=InputEventKey.new()
	e.keycode=code;e.physical_keycode=code;e.pressed=down
	root.push_input(e,true)
func tap(code:Key):
	key(code,true);key(code,false)
func aim(p:Vector2,held:=false):
	var e:=InputEventMouseMotion.new()
	e.position=p
	e.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0
	root.push_input(e,true)
func mouse(p:Vector2,down:bool):
	var e:=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT;e.position=p;e.pressed=down
	root.push_input(e,true)
func click(p:Vector2):
	aim(p)
	mouse(p,true);mouse(p,false)
func spell_point()->Vector2:
	return host.game_rect().position+w.luna_screen()+Vector2(80,0)
func ready_cast():
	await frames(ceili(.85*hz))
	w.mana=100.
	w.magic.cooldowns[0]=0.
	aim(spell_point())
func start_channel(by_pointer:bool):
	await ready_cast()
	key(KEY_SHIFT,true)
	if by_pointer:mouse(spell_point(),true)
	else:key(KEY_Q,true)
	await frames(ceili(.39*hz))
	assert(w.fire.channel_active() and w._magic_source==(1 if by_pointer else 2),str([w.fire.channel_active(),w._magic_source]))
func stopped(label:String):
	assert(not w.fire.channel_active() and w._magic_source==0 and not w._magic_shift and not w.fire.channel_fx.drawable,label)
	print("CAPTURE_STOPPED ",label)
func proof(label:String):
	var dest:=OS.get_environment("LUNA_SHELL_CAPTURE_PROOF")
	if dest.is_empty() or DisplayServer.get_name()=="headless":return
	DirAccess.make_dir_recursive_absolute(dest)
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(dest.path_join(label+".png"))==OK)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,800) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1280" else Vector2i(1024,640)
	host=Session.instantiate()
	host.profile_path="user://shell_capture_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	await frames(12);w=host.world
	assert(host.set_display_mode("WINDOWED"))
	await frames(4)
	aim(host.game_rect().position+w.luna_screen())
	tap(KEY_H)
	await frames(3)
	assert(w._target=="PLAYER_CURSOR" and w.commit_target("PLAYER_CURSOR",{"WINDOW_LIMIT":false}))
	await frames(3)
	assert(host.desktop_unlocked())
	assert(w.magic.select(0))
	# An actual mouse exit does not cancel a keyboard-held channel.
	await start_channel(false)
	aim(Vector2(5,5))
	await frames(2)
	assert(w.fire.channel_active() and w._magic_source==2)
	await proof("01-live-channel")
	# A desktop menu must end the capture as it acquires focus, before
	# release is swallowed in the paused UI.
	click(host.desktop.tabs[2].get_global_rect().get_center())
	await frames(2)
	assert(host.desktop.is_menu_open() and paused)
	stopped("menu")
	await proof("02-menu-paused")
	key(KEY_Q,false);key(KEY_SHIFT,false)
	tap(KEY_ESCAPE)
	await frames(4)
	assert(not paused and not host.desktop.is_menu_open())
	stopped("menu release")
	var mana:float=w.mana
	await frames(ceili(.6*hz))
	assert(w.mana>=mana-.01,"A released channel still drained mana")
	await proof("03-menu-closed")
	# Every subsequent physical gesture works; a fresh channel is not
	# suppressed by the earlier cancellation.
	await start_channel(false)
	key(KEY_V,true)
	await frames(2)
	assert(w._eyes_held and not w.observer.luna_eyes_open)
	click(host.window_buttons[1].get_global_rect().get_center())
	await frames(3)
	assert(host.minimized and paused)
	stopped("minimized")
	assert(not w._eyes_held and w.observer.luna_eyes_open)
	key(KEY_Q,false);key(KEY_SHIFT,false);key(KEY_V,false)
	click(host.desktop.buttons[0].get_global_rect().get_center())
	await frames(3)
	assert(not host.minimized and not paused)
	stopped("restored")
	await start_channel(false)
	click(host.window_buttons[0].get_global_rect().get_center())
	await frames(3)
	assert(host.desktop.is_app_open() and paused)
	stopped("close confirmation")
	key(KEY_Q,false);key(KEY_SHIFT,false)
	tap(KEY_ESCAPE)
	await frames(3)
	assert(not host.desktop.is_app_open() and not paused)
	# A physically held mouse can leave a virtual window without a release
	# going to its game viewport. The pointer-owned channel must cease there
	# (but the still physically held Shift remains an available modifier).
	await start_channel(true)
	aim(Vector2(5,5),true)
	await frames(2)
	mouse(Vector2(5,5),false)
	await frames(3)
	assert(not w.fire.channel_active() and w._magic_source==0,"Mouse release outside frame leaked")
	key(KEY_SHIFT,false)
	stopped("pointer outside")
	# A native motion with no left button is proof that its release was
	# lost. This must also work inside the game, without leaving the frame.
	await start_channel(true)
	var p:=spell_point()
	aim(p+Vector2(12,0),true)
	await frames(2)
	assert(w.fire.channel_active(),"Valid held tracking must continue")
	await proof("04-pointer-held")
	var count:int=w.fire.releases
	var before:float=w.mana
	aim(p+Vector2(12,0),false)
	await frames(3)
	print("MISSING RELEASE channel=",w.fire.channel_active()," source=",w._magic_source," mana=",w.mana," before=",before)
	assert(not w.fire.channel_active() and w._magic_source==0 and w._magic_shift,"Lost pointer release inside game must cease channel but not Shift")
	assert(w.mana>=before-.01 and w.fire.releases==count)
	await proof("05-pointer-recovered")
	key(KEY_SHIFT,false)
	await ready_cast()
	count=w.fire.releases
	key(KEY_SHIFT,true)
	mouse(spell_point(),true)
	assert(w._magic_source==1 and w.fire.clock>=0.)
	aim(spell_point()+Vector2(10,0),false)
	await frames(ceili(.65*hz))
	assert(w._magic_source==0 and w.fire.releases==count and w.fire.clock<0. and w.mana>=99.99,"Lost release during windup must cancel without firing")
	key(KEY_SHIFT,false)
	await start_channel(false)
	aim(spell_point()+Vector2(18,0),false)
	await frames(3)
	assert(w.fire.channel_active() and w._magic_source==2,"Mouse motion cannot cancel keyboard cast")
	key(KEY_Q,false);key(KEY_SHIFT,false)
	stopped("keyboard remains independent")
	# Normal short/held action remains possible and canceling never consumes
	# more mana than the already-completed portion of the channel.
	await start_channel(true)
	mouse(spell_point(),false)
	key(KEY_SHIFT,false)
	await frames(3)
	stopped("ordinary release")
	print("PASS actual shell input capture ",hz," ",root.size)
	quit()
