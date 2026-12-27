extends "res://tests/test_meadows_yuki_console.gd"
const Lake=preload("res://scripts/meadows/meadow_lake_geometry.gd")
const Dial=preload("res://scripts/meadows/meadow_arcade_dial.gd")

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
	var book=w.notebook
	var bank=book._language
	var fox=w._fox
	assert(w.hud.activate_tool("laptop"))
	key(KEY_ENTER)
	await frames(hz*4)
	click(s.game_rect().position+book._controls["desktop_console"].get_global_rect().get_center())
	await frames(18)
	var console=book._console
	assert(console._eligible())
	assert(w.access.set_wand_mode("ORDINARY"))
	var original_mass:float=fox.get_parameter("mass")
	var player_gravity:float=w.actor.gravity_scale
	console._submit("SPAWN FOX")
	assert(console.status_icon.text=="✓")
	var ids=bank.terminal.Scope.candidates(w,"fox")
	assert(ids.size()==2)
	var other=w.entities.get_entity(ids[0] if ids[0]!=fox.entity_id else ids[1])
	var other_id:String=other.entity_id
	console._submit("TP "+other.entity_id+" "+Lake.ID)
	assert(console.status_icon.text=="✓" and other.location_id==Lake.ID)
	# The operation covers both actually loaded regions, not a screen filter.
	for pair in [["MASS","3.5"],["GRAVITY_SCALE","0.24"],["BOUNCINESS","0.6"],["LUNA_RELATION","LOVE"]]:
		console._submit("SET "+pair[0]+" ENTITY.FOX "+pair[1])
		assert(console.status_icon.text=="✓",pair)
	for b in [fox,other]:
		assert(is_equal_approx(b.get_parameter("gravity_scale"),.24))
		assert(is_equal_approx(b.gravity_scale,.24))
		assert(is_equal_approx(b.get_parameter("mass"),Dial.response(3.5,Dial.rule(w.parameters.get_spec("fox","mass")))))
		assert(b.get_parameter("mass")>original_mass and is_equal_approx(b.get_parameter("mass"),b._mass))
		assert(is_equal_approx(b._bounciness,.6))
		assert(b.get_parameter("luna_relation")=="LOVE")
	assert(w.actor.gravity_scale==player_gravity)
	console._submit("GET MASS ENTITY.FOX")
	assert(console.feedback.text=="OK    MASS = 3.5",console.feedback.text)
	console._submit("GET LUNA_RELATION ENTITY.FOX")
	assert(console.feedback.text=="OK    LUNA_RELATION = LOVE")
	# Group rejects an occupied or temporal-discrete body before any mutation.
	var before:Dictionary=bank.terminal.defaults.duplicate(true)
	other.set_meta(&"temporal_discrete",true)
	console._submit("SET GRAVITY_SCALE ENTITY.FOX 2")
	assert(console.status_icon.text=="×" and fox.get_parameter("gravity_scale")==.24 and bank.terminal.defaults==before)
	other.remove_meta(&"temporal_discrete")
	for line in ["SET GRAVITY_SCALE ENTITY.FOX -1","SET MASS ENTITY.FOX 0","SET BOUNCINESS ENTITY.FOX NAN","SET LUNA_RELATION ENTITY.FOX TRUE","SET LUNA_RELATION ENTITY.FOX UNKNOWN","SET MASS "+fox.entity_id+" 2","SET SEE_INVISIBLE ENTITY.FOX ON"]:
		console._submit(line)
		assert(console.status_icon.text=="×",line)
	assert(bank.terminal.defaults==before)
	console._submit("SPAWN TURTLE")
	assert(console.status_icon.text=="✓")
	console._submit("SET MASS ENTITY.TURTLE 2")
	assert(console.status_icon.text=="✓")
	console._submit("SET GRAVITY_SCALE ENTITY.TURTLE 1.2")
	assert(console.status_icon.text=="✓")
	for id in bank.terminal.Scope.candidates(w,"turtle"):
		var turtle=w.entities.get_entity(id)
		assert(is_equal_approx(turtle._mass,Dial.response(2.0,Dial.rule(w.parameters.get_spec("turtle","mass")))) and is_equal_approx(turtle.gravity_scale,1.2))
	before=bank.terminal.defaults.duplicate(true)
	console._submit("SPAWN FOX")
	assert(console.status_icon.text=="✓")
	var all=bank.terminal.Scope.candidates(w,"fox")
	assert(all.size()==3)
	var newest=w.entities.get_entity(all.back())
	for id in all:
		var b=w.entities.get_entity(id)
		assert(is_equal_approx(b.gravity_scale,.24) and is_equal_approx(b._bounciness,.6) and b.get_parameter("luna_relation")=="LOVE")
		assert(is_equal_approx(b._mass,fox._mass))
		if id not in ids:newest=b
	console._submit("GET MASS ENTITY.FOX")
	assert(console.feedback.text=="OK    MASS = 3.5")
	# Individual modification affects readings, not species defaults.
	assert(newest.set_parameter("mass",1.0))
	console._submit("GET MASS ENTITY.FOX")
	assert(console.feedback.text=="OK    MASS = 1.0 … 3.5",console.feedback.text)
	book._close()
	await frames(6)
	assert(w.save_meadow_profile())
	assert(Profile.load_scene(s,path))
	await frames(12)
	var restored=current_scene.world
	var loaded_bank=restored.notebook._language
	assert(loaded_bank.terminal.defaults==before)
	assert(restored.entities.get_entity(other_id).location_id==Lake.ID)
	for invalid in ["bad",true,99]:
		var broken=before.duplicate(true)
		broken.fox.luna_relation=invalid
		assert(not loaded_bank.terminal.valid_defaults(restored,broken))
	assert(restored.hud.activate_tool("laptop"))
	key(KEY_ENTER)
	await frames(hz*4)
	click(current_scene.game_rect().position+restored.notebook._controls["desktop_console"].get_global_rect().get_center())
	await frames(18)
	var loaded=restored.notebook._console
	assert(loaded._eligible())
	loaded._submit("SPAWN FOX")
	assert(loaded.status_icon.text=="✓")
	var loaded_ids=loaded_bank.terminal.Scope.candidates(restored,"fox")
	assert(loaded_ids.size()==4)
	for id in loaded_ids:
		var b=restored.entities.get_entity(id)
		assert(is_equal_approx(b.gravity_scale,.24) and is_equal_approx(b._bounciness,.6) and b.get_parameter("luna_relation")=="LOVE")
		if id not in all:assert(is_equal_approx(b._mass,restored._fox._mass))
	# Zero gravity is a real supported physical value, not a no-op.
	loaded._submit("SET GRAVITY_SCALE ENTITY.FOX 0")
	assert(loaded.status_icon.text=="✓")
	for id in loaded_ids:assert(is_zero_approx(restored.entities.get_entity(id).gravity_scale))
	restored.notebook._close()
	await frames(6)
	var subject=restored._fox
	assert(subject.set_parameter("ai_enabled",false) and subject.set_parameter("control_source","NONE"))
	var p:Vector2=subject.position
	subject.motion.reset_on_surface(p,0.)
	subject.motion.elevation=60.
	subject.motion.grounded=false
	subject.motion.vertical_speed=0.
	await frames(int(hz*.3))
	assert(is_equal_approx(subject.motion.elevation,60.) and is_zero_approx(subject.motion.vertical_speed))
	for f in [path,path+".bak",cfg]:
		if FileAccess.file_exists(f):DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	print("PASS F6 terminal physics: actual groups, cross-location, owned defaults, real zero gravity, save and spawn",root.size," @",hz)
	quit()
