extends "res://qa/water_round_art_3d.gd"
## Capture a single real Meadow spell via --write-movie and --fixed-fps 30.
## The old loadout fixture supplies the three non-starter regression slots.
func _test():
	hz = 30
	Engine.physics_ticks_per_second = hz
	root.size = Vector2i(1280,720)
	var id := int(OS.get_environment("LUNA_PROBE_SPELL"))
	assert(id in [0,1,2,11,12,14])
	w = Meadow.instantiate()
	root.add_child(w)
	current_scene = w
	await frames(12)
	g = w.gameplay
	for body in g.foxes.values(): body.capture()
	if id in [0,1,2]: preload("res://qa/legacy_wand_profile_fixture.gd").install(g)
	g.select_tool("wand")
	if id == 11:
		# Use the same wand authorization fixture as the hidden spell test.
		var profile := preload("res://qa/hidden_hack_3d.gd").ProfileFixture.new()
		g.hidden_hack.add_child(profile)
		g.hidden_hack.profile_fixture = profile
		profile.enabled = true
		g.spell = 11
		var fox:Node = g.foxes["MEADOWS_FOX"]
		assert(fox.release_at(w.player.global_position + Vector3(-3.7,0.,-.20)))
		fox.record.set_parameter("behavior_mode","IDLE")
		fox.record.set_parameter("ai_enabled",false)
		await frames(10)
		var target:Vector2 = w.camera.unproject_position(fox.global_position+Vector3.UP*.4)
		motion(target)
		key(KEY_SHIFT,true)
		await frames(6)
		button(target,true)
		button(target,false)
		key(KEY_SHIFT,false)
		for i in hz:
			await physics_frame
			if is_instance_valid(g.hidden_hack.shot): break
		assert(is_instance_valid(g.hidden_hack.shot))
		for i in hz*2:
			await physics_frame
			if not is_instance_valid(g.hidden_hack.shot): break
		await frames(6)
		assert(g.hud.editor.visible and g.hud.editor.id == fox.entity_id, str([g.hidden_hack.last_receiver,fox.global_position, target]))
		print("PASS Meadow motion ", id, " display ",DisplayServer.get_name())
		quit()
		return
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
	if id == 12:
		var fox:Node = g.foxes["MEADOWS_FOX"]
		assert(fox.release_at(w.player.global_position+Vector3(-3.16,0.,-.28)))
		fox.record.set_parameter("behavior_mode","IDLE")
		fox.record.set_parameter("ai_enabled",false)
		await frames(hz)
		p = w.camera.unproject_position(fox.global_position+Vector3.UP*.38)
		var hp:int = fox.hp
		motion(p)
		key(KEY_SHIFT,true)
		await frames(6)
		button(p,true)
		await frames(12)
		assert(g.cast_channel and not is_instance_valid(fox.joy_fx))
		for i in hz*2:
			await physics_frame
			if is_instance_valid(fox.joy_fx):break
		assert(is_instance_valid(fox.joy_fx) and g.last_spell_contact == fox.entity_id)
		button(p,false)
		key(KEY_SHIFT,false)
		await frames(12)
		assert(fox.model.joy_face.visible and not fox.model.face_bank.visible and fox.joy_fx.hearts.size()>2)
		# This new transient is not silently left active across a partial rewind.
		assert(not g.world_history.restore_core._quiet())
		await frames(50)
		assert(fox.hp==hp and not is_instance_valid(fox.joy_fx))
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
