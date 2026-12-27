extends "res://tests/test_meadows_rift_ground.gd"

func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,800)
	var host:=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://rift_capsule_directed_%d.json"%hz
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	assert(Travel.move_to_address(w,w.actor,Region))
	w.cam.position_smoothing_enabled=false
	place(w.actor,Vector2(5180,450))
	var fox:Node=w._fox
	place(fox,Vector2(5360,490))
	fox.set_parameter("ai_enabled",false)
	fox.set_parameter("behavior_mode","IDLE")
	var turtle:Node=w._spawn_demo_fauna("QA_CAPSULE_TURTLE","turtle","Черепашка",[Vector2(5530,545),Vector2(5580,565)],1.,1.)
	assert(is_instance_valid(turtle))
	var cel=w._add_fauna_visual(turtle,"turtle")
	w.fire.track_body(turtle,cel)
	turtle.location_id=Region
	turtle.set_parameter("ai_enabled",false)
	turtle.set_parameter("behavior_mode","IDLE")
	await frames(.25)
	await setup_tool("tamagotchi")
	var capsule=w.utility_artifacts.capsule
	var ids:Array=w.entities.list_ids()
	ids.sort()
	var key:=Rift.tool_key("tamagotchi")
	var actions_base:int=w.rift.actions.get(key,0)
	var at:Vector2=w._showcase_ground["tamagotchi"].point
	var distance:=0.
	var peak:=0.
	var occupied:=false
	var captures:=0
	var releases:=0
	var caught:Node
	var release_spots:Array[Vector2]=[]
	var saved_air:=false
	print("CLIP_BEGIN capsule ",Engine.get_process_frames())
	arm("tamagotchi",6673)
	for i in hz*23:
		await physics_frame
		var item:Dictionary=w._showcase_ground["tamagotchi"]
		distance+=at.distance_to(item.point)
		at=item.point
		peak=maxf(peak,float(item.drop.elevation)-float(item.height))
		if capsule.occupied()!=occupied:
			occupied=capsule.occupied()
			if occupied:
				captures+=1
				caught=capsule.body
				assert(caught in [fox,turtle] and w.entities.get_entity(caught.entity_id)==caught and caught.stowed)
				print("CAPTURE ",caught.entity_id," FRAME ",Engine.get_process_frames())
			else:
				releases+=1
				assert(is_instance_valid(caught) and not caught.stowed and w.entities.get_entity(caught.entity_id)==caught)
				release_spots.append(caught.position)
				print("RELEASE ",caught.entity_id," FRAME ",Engine.get_process_frames())
		if not item.drop.grounded and not capsule.busy() and not saved_air:
			var snapshot:Dictionary=Profile.make(w)
			assert(snapshot.rift_states.has(key))
			assert(w.rift.states[key].has("sequence"))
			assert(w.save_meadow_profile())
			saved_air=true
		if w.rift.actions.get(key,0)>=actions_base+8 and not capsule.busy() and item.drop.grounded:break
	assert(captures>=2 and releases>=2 and distance>120. and peak>10. and saved_air,str([captures,releases,distance,peak,saved_air,w.rift.actions.get(key,0),w.rift.states[key]]))
	assert(release_spots[0].distance_to(release_spots[1])>25.,str(release_spots))
	var after:Array=w.entities.list_ids()
	after.sort()
	assert(ids==after and not capsule.occupied())
	print("CLIP_END capsule ",Engine.get_process_frames())
	# Continue from the actual mid-hop saved state: preserve the single ball,
	# the stored creature's ID, and the remaining phase.
	w.rift.states[key].delay=5.
	assert(Profile.load_scene(host,host.profile_path))
	w=current_scene.world
	capsule=w.utility_artifacts.capsule
	assert(w._showcase_ground.has("tamagotchi") and not w.tool_is_carried("tamagotchi") and capsule.occupied())
	assert(w.rift.states[key].has("sequence") and w.rift.states[key].sequence.step>=2)
	var pet_id:String=capsule.body.entity_id
	assert(w.entities.get_entity(pet_id)==capsule.body)
	await frames(2.)
	assert(w._showcase_ground["tamagotchi"].drop.grounded)
	print("PASS F6 RIFT CAPSULE: ",captures," captures, ",releases," releases; actual ball travelled ",distance," with peak ",peak,"; one identity and mid-hop save restored")
	current_scene.queue_free()
	await process_frame
	quit()
