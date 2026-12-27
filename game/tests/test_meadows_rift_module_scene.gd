extends "res://tests/test_meadows_rift_ground.gd"
# Real grants without a single bank token or stamp template. Actual module
# permissions, unique identities, timed badges, save and expiry.
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,800)
	var host:=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://rift_directed_modules_%d.json"%hz
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	var u=w.utility_artifacts
	assert(Travel.move_to_address(w,w.actor,Region))
	w.cam.position_smoothing_enabled=false
	place(w.actor,Vector2(5180,450))
	var fox:Node=w._fox
	fox.set_parameter("behavior_mode","IDLE")
	fox.set_parameter("ai_enabled",false)
	place(fox,Vector2(5480,495))
	var turtle:Node=w._spawn_demo_fauna("QA_MODULE_TURTLE","turtle","Черепашка",[Vector2(5520,550),Vector2(5540,565)],1.,1.)
	assert(is_instance_valid(turtle))
	var cel=w._add_fauna_visual(turtle,"turtle")
	w.fire.track_body(turtle,cel)
	turtle.location_id=Region
	turtle.set_parameter("behavior_mode","IDLE")
	turtle.set_parameter("ai_enabled",false)
	var owner:Node=w.ability_owner()
	owner.record.remove_component("ABILITY_BANK")
	owner.record.remove_component("STAMP_SLOT")
	assert(owner.record.get_component("ABILITY_BANK").is_empty() and u.reality_stamp.current().is_empty())
	var ids:Array=[fox.entity_id,turtle.entity_id]
	await frames(.2)
	await dip("scanner")
	print("CLIP_BEGIN scanner ",Engine.get_process_frames())
	arm("scanner",927)
	await frames(.65)
	var granted:Dictionary={}
	for id in ids:
		var body:Node=w.entities.get_entity(id)
		for token:String in body.record.get_component("ABILITY_SET").get("instances",{}):
			if token.begins_with("RIFT_MODULE_"):
				assert(not granted.has(token))
				granted[token]=body.record.get_component("ABILITY_SET").instances[token]
	assert(granted.size()==2 and owner.record.get_component("ABILITY_BANK").is_empty(),str(granted))
	print("CLIP_END scanner ",Engine.get_process_frames())
	print("GRANTED ",granted)
	await dip("stamp")
	print("CLIP_BEGIN stamp ",Engine.get_process_frames())
	arm("stamp",964)
	await frames(.7)
	assert(u.reality_stamp.current().is_empty() and u.reality_stamp.marks.size()==2)
	var mark_snapshot:Dictionary=Profile.make(w).marks
	for id in ids:
		var mark:Dictionary=mark_snapshot[id]
		assert(mark.rift and mark.token.begins_with("RIFT_STAMP_") and w.entities.get_entity(id).temporary_ability==mark.ability)
	print("CLIP_END stamp ",Engine.get_process_frames())
	print("STAMP MARKS ",mark_snapshot)
	assert(w.save_meadow_profile())
	assert(Profile.load_scene(host,host.profile_path))
	host=current_scene
	w=host.world
	u=w.utility_artifacts
	assert(u.reality_stamp.current().is_empty() and u.reality_stamp.marks.size()==2)
	for id:String in ids:
		var body:Node=w.entities.get_entity(id)
		assert(body.temporary_ability==mark_snapshot[id].ability)
		assert(body.record.get_component("ABILITY_SET").get("instances",{}).keys().any(func(token):return granted.has(token)))
	# Lease expires with the ordinary common stamp clock; its permanent
	# Scanner grant remains in the same body, no module appears in stock.
	for id in ids:u.reality_stamp.marks[id].remaining=.05
	await frames(.2)
	assert(u.reality_stamp.marks.is_empty())
	for id in ids:
		assert(w.entities.get_entity(id).temporary_ability.is_empty())
		assert(w.entities.get_entity(id).record.get_component("ABILITY_SET").get("instances",{}).keys().any(func(token):return granted.has(token)))
	print("PASS F6 RIFT MODULE SCENES: independent full-catalog grants to two bodies, real temporary effects without template, exact profile and expiry")
	host.queue_free()
	await process_frame
	quit()
