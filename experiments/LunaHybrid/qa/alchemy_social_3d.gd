extends "res://qa/alchemy_thermal_tempo_3d.gd"
## Real finite R14/R15 bottle contact, independent disposition and true
## multi-target living-body behavior, no persistent relation mutation.
func run():
	hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30
	Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
	w=Scene.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
	g=w.gameplay;a=g.alchemy;p=g.pockets
	assert(Recipes.effects("ALC-R14")==[{"id":"CHARM","value":22}] and Recipes.effects("ALC-R15")==[{"id":"RAGE","value":18}])
	assert(not a.supports_dose([{"id":"CHARM","value":22},{"id":"RAGE","value":18}]))
	w.player.position=Stage.ground_point(Vector2(650,420))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
	var fox:RigidBody3D=g.foxes["MEADOWS_FOX"];var other:RigidBody3D
	for b in g.foxes.values():
		b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
		if b!=fox:
			b.capture()
			if b.species=="turtle":other=b
	await frames(hz/2)
	fox.position=w.player.global_position+Vector3.RIGHT*1.35;fox.linear_velocity=Vector3.ZERO;await frames(hz/2)
	fox.record.set_parameter("luna_relation","HOSTILE");var hp:int=fox.hp;var rid:RID=fox.get_rid()
	var id:String=await brew(["Amora"]);await throw_to(id,fox)
	assert(fox.get_meta("alchemy_social")=="CHARM" and fox.record.get_parameter("luna_relation")=="HOSTILE")
	fox.record.set_parameter("ai_enabled",true)
	var start:float=fox.global_position.distance_to(w.player.global_position)
	await frames(hz)
	assert(fox.pursuit.social_target_id=="LUNA" and fox.global_position.distance_to(w.player.global_position)<start-.15 and fox.hp==hp and not fox.pursuit.angry)
	# Existing relation is still hostile; Clear ends only the temporary lease.
	fox.record.set_parameter("ai_enabled",false)
	id=await brew(["Limbo"]);await throw_to(id,fox)
	assert(not fox.has_meta("alchemy_social") and fox.record.get_parameter("luna_relation")=="HOSTILE")
	# Place a real second Fauna on level dry ground, closer to fox than Luna.
	fox.position=w.player.global_position+Vector3.RIGHT*1.05;fox.linear_velocity=Vector3.ZERO
	assert(other.release_at(fox.global_position+Vector3.RIGHT*.66))
	await frames(hz/2)
	# Same owned body is friendly to Luna; Rage must choose another creature,
	# not perform a generic attack on the player.
	fox.record.set_parameter("luna_relation","FRIEND")
	fox.set_meta("handheld_cared_pet",true)
	var other_hp:int=other.hp;var luna_hp:float=g.health
	id=await brew(["Odio"]);await throw_to(id,fox)
	assert(fox.get_meta("alchemy_social")=="RAGE" and fox.record.get_parameter("luna_relation")=="FRIEND")
	fox.record.set_parameter("ai_enabled",true)
	var shoved:=false;var was_angry:=false

	for i in hz*4:
		await physics_frame
		was_angry=was_angry or fox.pursuit.angry
		if fox.pursuit.social_shove_cooldown>0.:
			shoved=true;break
	assert(shoved and was_angry and fox.pursuit.social_target_id==other.entity_id,str([fox.pursuit.social_target_id,fox.global_position,other.global_position,fox.pursuit.social_shove_cooldown]))
	assert(g.health==luna_hp and other.hp==other_hp and other.linear_velocity.length()>.05 and fox.get_rid()==rid)
	# Real wall occludes the other animal; no target or bypass to cared owner.
	var wall:=StaticBody3D.new();wall.collision_layer=8;w.add_child(wall)
	var c:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(.09,1.5,1.1);c.shape=box;wall.add_child(c)
	wall.global_position=(fox.global_position+other.global_position)*.5+Vector3.UP*.45
	await frames(3);assert(fox.pursuit.social_target_id=="" and not fox.pursuit.angry)
	wall.free()
	# Expiry follows true simulated time. Neither persistent relation nor
	# identity/HP were edited by the social lease.
	assert(g.world_clock.set_pace_scale(4.))
	for i in 900:
		await physics_frame
		if not fox.has_meta("alchemy_social"):break
	assert(not fox.has_meta("alchemy_social") and fox.record.get_parameter("luna_relation")=="FRIEND" and fox.get_rid()==rid and fox.hp==hp and g.health==luna_hp)
	assert(g.world_clock.set_pace_scale(1.));await frames(3)
	# In absence of protected-owner relation the ordinary player is a real
	# target too, not the only hardcoded target. This fixture now selects
	# a neutral fox and removes the second body.
	fox.record.set_parameter("ai_enabled",false);fox.record.set_parameter("luna_relation","NEUTRAL");fox.remove_meta("handheld_cared_pet");other.capture()
	fox.global_position=w.player.global_position+Vector3.RIGHT*1.05;fox.linear_velocity=Vector3.ZERO;await frames(hz/2)
	id=await brew(["Odio"]);await throw_to(id,fox);fox.record.set_parameter("ai_enabled",true)
	shoved=false
	for i in hz*4:
		await physics_frame
		if fox.pursuit.social_shove_cooldown>0.:shoved=true;break
	assert(shoved and fox.pursuit.social_target_id=="LUNA" and w.player.velocity.length()>.05 and g.health==luna_hp)
	print("PASS real Amora/Odio brew and throw, source follow, nearest other fauna shove, owner protection, wall, clear, expiry and unchanged persistent relation ",hz);quit()
