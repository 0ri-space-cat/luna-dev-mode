extends "res://tests/test_meadows_rift_ground.gd"
## Isolate a corrupted consumable: only the captured art jitters, never the
## body, physics anchor or ordinary sprite. The gray static belongs to tear.
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,800)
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
	print("PASS F6 STATIONARY RIFT: real dip, original position/material, local cel displacement, no noise overlay, restored silhouette")
	await frames(.7)
	host.queue_free()
	await process_frame
	quit()
