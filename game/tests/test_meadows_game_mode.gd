extends "res://tests/test_meadows_yuki_console.gd"
const Lake=preload("res://scripts/meadows/meadow_lake_geometry.gd")

func hold(k:Key,pressed:bool):
	var e:=InputEventKey.new()
	e.keycode=k
	e.physical_keycode=k
	e.pressed=pressed
	root.push_input(e,true)

func _test():
	var hz:=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	Prefs.write_mode("FULLSCREEN",cfg)
	var s=Session.instantiate()
	s.display_path=cfg
	s.profile_path=path
	root.add_child(s)
	current_scene=s
	await frames(12)
	var w=s.world
	var a=w.actor
	var c=w.ancient_console
	assert(c.points.has(w.LevelID) and w.game_mode.mode=="ADVENTURE" and not a.can_fly())
	var avatar:int=w.access.avatar_access_level
	var gravity:float=a.get_parameter("gravity_scale")
	var modules:Dictionary=a.record.get_components().duplicate(true)
	assert(w._place_showcase_tool("catalog",Vector2(300,415),0.0))
	assert(w._place_showcase_tool("laptop",Vector2(300,475),0.0))
	assert(not w.tool_is_carried("catalog") and not w.tool_is_carried("laptop"))
	var ids=w.entities.list_ids()
	w.hud.slot_selected=-1
	key(KEY_E)
	await frames(4)
	assert(c.eligible())
	for command in ["GAMEMODE UNKNOWN","GAME_MODE WINDOWED","SET GAMEMODE CREATIVE"]:
		await submit(s,c,command)
		assert(not c.last_ok and w.game_mode.mode=="ADVENTURE" and s.display_mode=="FULLSCREEN")
	await submit(s,c,"GAMEMODE CREATIVE")
	assert(c.last_ok and w.game_mode.mode=="CREATIVE" and a.can_fly())
	assert(w.tool_is_carried("catalog") and w.tool_is_carried("laptop"))
	assert(w.entities.list_ids()==ids and a.record.get_components()==modules and w.access.avatar_access_level==avatar)
	await submit(s,c,"GAMEMODE CREATIVE")
	assert(c.last_ok and w.entities.list_ids()==ids and w._showcase_ground.is_empty())
	key(KEY_ESCAPE)
	await frames(3)
	hold(KEY_SPACE,true)
	await frames(roundi(hz*1.4))
	assert(a.motion.elevation>90.0 and not a.motion.grounded and w.game_mode._pressed,str(a.motion.elevation))
	assert(a.get_parameter("gravity_scale")==gravity and not a.ghost_phased)
	hold(KEY_SPACE,false)
	await frames(roundi(hz*2.0))
	assert(a.motion.grounded and not a.thrust_requested)
	# The mode changes through the actual notebook, with the same grammar.
	assert(w.hud.activate_tool("laptop"))
	key(KEY_ENTER)
	await frames(hz*4)
	var book=w.notebook
	click(s.game_rect().position+book._controls["desktop_console"].get_global_rect().get_center())
	await frames(18)
	var console=book._console
	assert(console._eligible())
	await submit(s,console,"GAMEMODE SPECTATOR")
	assert(console.status_icon.text=="✓" and w.game_mode.mode=="SPECTATOR")
	assert(w.moon.modulate.a<.6 and not a.ghost_phased and a.get_parameter("gravity_scale")==gravity)
	assert(is_equal_approx(w.moon.palette.pose_material.get_shader_parameter("game_mode_opacity"),.48))
	assert(not book._language.parse("EVERY 1 MIN THEN GAMEMODE CREATIVE").ok)
	await submit(s,console,"GAMEMODE HARDCORE")
	assert(console.status_icon.text=="✓" and w.game_mode.mode=="HARDCORE" and not a.can_fly())
	await submit(s,console,"GAMEMODE SPECTATOR")
	assert(console.status_icon.text=="✓" and w.game_mode.mode=="SPECTATOR" and a.can_fly())
	await submit(s,console,"TELEPORT "+Lake.ID)
	assert(console.status_icon.text=="✓" and a.location_id==Lake.ID and w.game_mode.mode=="SPECTATOR" and a.can_fly())
	await submit(s,console,"TELEPORT "+w.LevelID)
	assert(console.status_icon.text=="✓" and a.location_id==w.LevelID and w.game_mode.mode=="SPECTATOR" and a.can_fly())
	key(KEY_ESCAPE)
	await frames(4)
	hold(KEY_SPACE,true)
	var peak:=0.0
	for j in range(hz):
		await frames(1)
		peak=maxf(peak,a.motion.elevation)
	assert(peak>2.0 and peak<45.0,str(peak))
	hold(KEY_SPACE,false)
	await frames(hz)
	assert(a.motion.grounded)
	# Disconnection does not grant mode flight to an autonomous body.
	assert(a.set_parameter("control_source","NONE"))
	await frames(3)
	assert(w.game_mode.mode=="SPECTATOR" and not a.can_fly())
	assert(w.return_to_luna())
	await frames(3)
	assert(a.can_fly() and w.game_mode.mode=="SPECTATOR")
	assert(w.save_meadow_profile())
	var saved:Dictionary=Profile.make(w)
	assert(saved.game_mode=="SPECTATOR")
	var invalid:=saved.duplicate(true)
	invalid.game_mode="INVALID"
	assert(not Profile.valid_envelope(invalid))
	assert(Profile.load_scene(s,path))
	await frames(12)
	var restored=current_scene
	var r=restored.world
	assert(r.game_mode.mode=="SPECTATOR" and r.actor.can_fly() and r.moon.modulate.a<.6 and not r.actor.ghost_phased)
	assert(r.actor.record.get_components()==modules)
	# Return to ordinary rules by the original physical access, without
	# removing the two retrieved tools, and migrate a pre-mode profile.
	r.hud.slot_selected=-1
	key(KEY_E)
	await frames(4)
	assert(r.ancient_console.eligible())
	await submit(restored,r.ancient_console,"GAMEMODE SURVIVAL")
	assert(r.ancient_console.last_ok and r.game_mode.mode=="ADVENTURE" and not r.actor.can_fly())
	assert(is_equal_approx(r.moon.modulate.a,1.0) and r.actor.record.get_components()==modules)
	assert(is_equal_approx(r.moon.palette.pose_material.get_shader_parameter("game_mode_opacity"),1.0))
	assert(r.tool_is_carried("catalog") and r.tool_is_carried("laptop"))
	key(KEY_ESCAPE)
	await frames(3)
	var legacy:Dictionary=Profile.make(r)
	legacy.erase("game_mode")
	assert(Profile.valid_envelope(legacy) and r.restore_meadow_profile(legacy))
	assert(r.game_mode.mode=="ADVENTURE" and not r.actor.can_fly())
	for f in [path,path+".bak",cfg]:
		if FileAccess.file_exists(f):DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	print("PASS F6 GAMEMODE: ancient and notebook, actual flight and hover, distinct display, tool identity, save/legacy, normal return ",root.size," @",hz)
	quit()
