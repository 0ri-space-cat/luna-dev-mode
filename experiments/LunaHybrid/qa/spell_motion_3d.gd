extends "res://qa/water_round_art_3d.gd"
## Capture a single real Meadow spell via --write-movie and --fixed-fps 30.
## The old loadout fixture supplies the three non-starter regression slots.
func _test():
	hz = 30
	Engine.physics_ticks_per_second = hz
	root.size = Vector2i(1280,720)
	var id := int(OS.get_environment("LUNA_PROBE_SPELL"))
	assert(id in [0,1,2,12,14])
	w = Meadow.instantiate()
	root.add_child(w)
	current_scene = w
	await frames(12)
	g = w.gameplay
	for body in g.foxes.values(): body.capture()
	if id in [0,1,2]: preload("res://qa/legacy_wand_profile_fixture.gd").install(g)
	g.select_tool("wand")
	if id == 12:
		key(KEY_Q,true)
		key(KEY_Q,false)
	else:
		g.select_spell(id)
	await frames(5)
	assert(g.spell == id)
	var p:Vector2 = w.camera.unproject_position(w.player.global_position+Vector3(-2.2,.76,-.22))
	for i in (3 if id == 12 else 1):
		motion(p)
		key(KEY_SHIFT,true)
		await frames(6)
		button(p,true)
		button(p,false)
		key(KEY_SHIFT,false)
		await frames(5)
		assert(g.releases == i+1)
		if id == 12: assert(g.projectiles[-1].node.critter_variant == i)
		await frames(67 if id == 12 else ceili(hz * g.SPELL_COOLDOWN[id]) + 2)
	motion(p)
	key(KEY_SHIFT,true)
	await frames(6)
	button(p,true)
	await frames(17)
	assert(g.cast_channel)
	await frames(43 if id == 12 else 19)
	button(p,false)
	key(KEY_SHIFT,false)
	await frames(30 if id == 12 else 9)
	assert(not g.cast_channel)
	if id == 0:
		# Compare the clean free jet with real target-bound smoke.
		var fox:Node = g.foxes["MEADOWS_FOX"]
		assert(fox.release_at(w.player.global_position+Vector3(-1.72,0.,-.20)))
		fox.record.set_parameter("behavior_mode","IDLE")
		fox.record.set_parameter("ai_enabled",false)
		await frames(hz)
		p = w.camera.unproject_position(fox.global_position+Vector3.UP*.38)
		motion(p)
		key(KEY_SHIFT,true)
		await frames(6)
		button(p,true)
		button(p,false)
		key(KEY_SHIFT,false)
		await frames(18)
		assert(fox.burned>0. and fox.burn_smoke.puffs.size()>0)
		await frames(22)
	print("PASS Meadow motion ", id, " display ",DisplayServer.get_name())
	quit()
