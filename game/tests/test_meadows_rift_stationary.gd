extends "res://tests/test_meadows_rift_ground.gd"
## Isolate a corrupted consumable: only the captured art jitters, never the
## body, physics anchor or ordinary sprite. The gray static belongs to tear.
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT").begins_with("1024") else Vector2i(1280,800)
	var host:=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://rift_stationary_%d.json"%hz
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	assert(Travel.move_to_address(w,w.actor,Region))
	w.cam.position_smoothing_enabled=false
	place(w.actor,Vector2(5180,420))
	await frames(.2)
	var slot:int=w.backpack.items.find("")
	assert(slot>=0)
	var item:Node=w.create_meadow_consumable("QA_STILL_DONUT","DONUT",w.actor.position,0.,slot)
	assert(is_instance_valid(item) and item.stowed)
	w.hud.bag_open=true
	await frames(.12)
	await drag(w.hud.slot_visual_rect(slot).get_center(),screen(Vector2(5250,420)))
	assert(w.rift.contaminated(item.entity_id))
	var key:=Rift.body_key(item.entity_id)
	w.rift.states[key].delay=5.
	await drag(w.hud.slot_visual_rect(slot).get_center(),screen(Vector2(5330,492)))
	w.hud.bag_open=false
	await frames(1.0)
	assert(not item.stowed and item.motion.grounded)
	var p:Vector2=item.position
	var art:Sprite2D=w._visual_for_target(item.entity_id)
	assert(is_instance_valid(art))
	var tr:=art.global_transform
	var base_mat:=art.material
	w.rift.states[key].delay=.05
	var offsets:Array[Vector2]=[]
	var seen:=false
	for i in hz:
		await physics_frame
		await process_frame
		assert(item.position.distance_to(p)<.01)
		assert(art.global_transform.is_equal_approx(tr) and art.material==base_mat)
		assert(art.find_child("RiftInfection",true,false)==null and w.hud.find_child("RiftInfection",true,false)==null)
		if w.rift._bursts.has(key):
			var burst=w.rift._bursts[key]
			if is_instance_valid(burst.overlay) and burst.overlay.visible:
				seen=true
				offsets.append(burst.overlay.position)
	assert(seen and offsets.size()>4)
	assert(offsets.any(func(v):return v.distance_to(offsets[0])>1.))
	assert(art.self_modulate.a>.99 and art.global_transform.is_equal_approx(tr))
	# The same real contaminated item can be taken with the ordinary F
	# interaction. Its glitch remains a child capture of its living grip,
	# not an independent sprite that stays at the floor or changes physics.
	place(w.actor,item.position-Vector2(23,0))
	w.moon.direction=&"east"
	await frames(.12)
	var input:=InputEventKey.new()
	input.keycode=KEY_F
	input.physical_keycode=KEY_F
	input.pressed=true
	w._input(input)
	input.pressed=false
	w._input(input)
	await frames(.35)
	assert(item.is_carried_by(w.actor) and w.rift.contaminated(item.entity_id))
	var carried_seen:=false
	w.rift.states[key].delay=.05
	w.set_test_input(Vector2(-.3,0))
	for i in hz:
		await physics_frame
		await process_frame
		assert(item.position.is_equal_approx(w.actor.position) and item.is_carried_by(w.actor) and art.material==base_mat)
		if w.rift._bursts.has(key):
			var burst=w.rift._bursts[key]
			if is_instance_valid(burst.overlay) and burst.overlay.visible:
				assert(burst.overlay.get_parent()==art)
				carried_seen=true
	w.set_test_input(Vector2.ZERO)
	assert(carried_seen and w.backpack.items.count(item.entity_id)==0)
	assert(w.save_meadow_profile())
	assert(Profile.load_scene(host,host.profile_path))
	host=current_scene
	w=host.world
	item=w.entities.get_entity("QA_STILL_DONUT")
	await frames(.35)
	assert(item.is_carried_by(w.actor) and w.rift.contaminated(item.entity_id) and w.backpack.items.count(item.entity_id)==0)
	input.pressed=true
	w._input(input)
	input.pressed=false
	w._input(input)
	for i in hz*3:
		if item.motion.grounded:break
		await physics_frame
	assert(not item.is_attached() and item.motion.grounded and w.rift.contaminated(item.entity_id))
	print("PASS F6 STATIONARY RIFT: real dip, original position/material, local cel displacement, no noise overlay, real carry/save/release")
	await frames(.7)
	host.queue_free()
	await process_frame
	quit()
