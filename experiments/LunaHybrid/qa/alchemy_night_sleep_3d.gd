extends "res://qa/alchemy_thermal_tempo_3d.gd"
## Real panel rune clicks, finite pockets, sleep lease and actual calendar.
func run():
	hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30
	Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
	w=Scene.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
	g=w.gameplay;a=g.alchemy;p=g.pockets
	assert(Recipes.resolve(["Lumo","Limbo"])=="ALC-R30" and Recipes.effects("ALC-R30")==[{"id":"NIGHT"}])
	assert(Recipes.resolve(["Limbo","Tempo"])=="ALC-R45" and Recipes.effects("ALC-R45")==[{"id":"SLEEP","value":20}])
	# Real night potion: actual calendar not a separate visual trick.
	assert(g.world_clock.set_time_of_day(720.))
	var id:String=await brew(["Lumo","Limbo"])
	var before:float=g.world_clock.world_seconds
	await drink(id)
	assert(g.world_clock.minute_of_day()>=1320 and g.world_clock.minute_of_day()<1322)
	assert(g.world_clock.world_seconds-before<2. and g.world_clock.scale()==1.)
	assert(g.hud.hud.clock_string().begins_with("22:") and w.daylight.night_mix>=.81)
	# Throw night at real terrain also changes time, not an imaginary actor.
	assert(g.world_clock.set_time_of_day(720.))
	id=await brew(["Lumo","Limbo"])
	w.player.position=Stage.ground_point(Vector2(650,420))+Vector3.UP*.1
	w.player.velocity=Vector3.ZERO;await frames(ceili(hz*.4))
	click(w.camera.unproject_position(w.player.global_position+Vector3.RIGHT*1.6))
	await frames(ceili(hz*1.5))
	assert(not p.owns(id) and a.flights.is_empty() and g.world_clock.minute_of_day()>=1320,str(a.last_launch_hit))
	# Sleep cannot be consumed on the unsupported Luna body; the same
	# physical portion subsequently reaches a real compatible creature.
	var b:RigidBody3D=await target_fox()
	id=await brew(["Limbo","Tempo"]);tap(KEY_E);await frames(ceili(hz*.7))
	assert(p.owns(id) and p.active_id()==id and not p.busy())
	var hp:int=b.hp;var rid:RID=b.get_rid()
	await throw_to(id,b)
	assert(bool(b.get_parameter("asleep")) and not bool(b.record.get_parameter("asleep")) and b.hp==hp and b.get_rid()==rid)
	assert(a.state[b.get_instance_id()].sleep_remaining>18.)
	# Clearing potion sleep leaves persistent record and flute lease alone.
	b.music_sleep_remaining=30.
	id=await brew(["Limbo"]);await throw_to(id,b)
	assert(not b.has_meta("alchemy_sleep_active") and bool(b.get_parameter("asleep")) and b.music_sleep_remaining>0.)
	b.music_sleep_remaining=0.
	id=await brew(["Limbo","Tempo"]);await throw_to(id,b)
	assert(b.has_meta("alchemy_sleep_active"))
	# Speed up the genuine simulation, not the lease manually. Wait
	# through the actual expiry and ensure identity/HP and clock remain.
	assert(g.world_clock.set_pace_scale(4.));await frames(hz*4)
	for i in 900:
		if not b.has_meta("alchemy_sleep_active"):break
		await physics_frame
	assert(not b.has_meta("alchemy_sleep_active") and not bool(b.get_parameter("asleep")) and b.hp==hp and b.get_rid()==rid)
	assert(not a.state.has(b.get_instance_id()))
	assert(g.world_clock.set_pace_scale(1.));await frames(3)
	# Manual ASLEEP is not erased by a temporary effect or Clear.
	b.apply_changes({"asleep":true})
	id=await brew(["Limbo","Tempo"]);await throw_to(id,b)
	id=await brew(["Limbo"]);await throw_to(id,b)
	assert(not b.has_meta("alchemy_sleep_active") and bool(b.record.get_parameter("asleep")))
	print("PASS real laboratory Night: actual drink, terrain impact, clock and daylight; Sleep: real throw, no damage, self refusal, independent flute/manual leases, true expiry ",hz)
	quit()
