extends "res://tests/test_meadows_rift_ground.gd"
const Colors=preload("res://scripts/meadows/meadow_color_states.gd")
const Puddles=preload("res://scripts/meadows/meadow_potion_puddles.gd")
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,800)
	var host:=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://rift_lab_directed_%d.json"%hz
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	var u=w.utility_artifacts
	assert(Travel.move_to_address(w,w.actor,Region))
	w.cam.position_smoothing_enabled=false
	place(w.actor,Vector2(5180,450))
	var fox:Node=w._fox
	place(fox,Vector2(5360,490))
	fox.set_parameter("ai_enabled",false)
	fox.set_parameter("behavior_mode","IDLE")
	var turtle:Node=w._spawn_demo_fauna("QA_PUDDLE_TURTLE","turtle","Черепашка",[Vector2(5530,545),Vector2(5580,565)],1.,1.)
	assert(is_instance_valid(turtle))
	var cel=w._add_fauna_visual(turtle,"turtle")
	w.fire.track_body(turtle,cel)
	turtle.location_id=Region
	turtle.set_parameter("ai_enabled",false)
	turtle.set_parameter("behavior_mode","IDLE")
	await frames(.25)
	# An ordinary potion remains an ordinary physical vial.
	var ordinary:Node=w.create_meadow_consumable("QA_ORDINARY_VIAL","ALC-R12",Vector2(5250,540),0.)
	assert(is_instance_valid(ordinary))
	w._launch_pocket_drop(ordinary,ordinary.position,0.,screen(ordinary.position))
	await frames(.6)
	assert(is_instance_valid(w.entities.get_entity("QA_ORDINARY_VIAL")) and w.rift.puddles.rows.is_empty())
	await setup_tool("mia-lab")
	var clean:Dictionary=Profile.make(w)
	assert(clean.potion_puddles.is_empty())
	var base:int=u.brewing._serial
	print("CLIP_BEGIN lab ",Engine.get_process_frames())
	arm("mia-lab",4719)
	var saw_air:=false
	var saw_contact:=false
	var saw_rainbow:=false
	for i in hz*8:
		await physics_frame
		for id:String in w._pending_item_landings:
			if id.begins_with("BREWED_VIAL_"):
				var vial:Node=w.entities.get_entity(id)
				if is_instance_valid(vial) and not vial.motion.grounded and vial.has_meta(Puddles.SHATTER_META):
					saw_air=true
					assert(not w._profile_quiet())
		for row:Dictionary in w.rift.puddles.rows.values():
			saw_contact=saw_contact or not row.hit.is_empty()
			saw_rainbow=saw_rainbow or row.effects[0].id=="RAINBOW"
		if u.brewing._serial>=base+4 and w._pending_item_landings.is_empty():break
	assert(saw_air and saw_contact and saw_rainbow and u.brewing._serial==base+4 and w.rift.puddles.rows.size()==4,str([saw_air,saw_contact,saw_rainbow,u.brewing._serial,w.rift.puddles.rows.keys()]))
	for i in range(base+1,base+5):
		assert(w.entities.get_entity("BREWED_VIAL_%d"%i)==null)
	var hits:Dictionary={}
	for id in w.rift.puddles.rows:
		var row:Dictionary=w.rift.puddles.rows[id]
		for body_id in row.hit:hits[body_id]=true
	assert(not hits.is_empty())
	# Exercise contact with the second actual body and one application per
	# puddle. Restore neither food portions nor any duplicate vial.
	var key:String=w.rift.puddles.rows.keys()[0]
	var row:Dictionary=w.rift.puddles.rows[key]
	# Position an uncontacted real creature outside the puddle first, then
	# move via the real supported travel helper into the liquid.
	var visitor:Node=turtle if not row.hit.has(turtle.entity_id) else fox
	if not row.hit.has(visitor.entity_id):
		place(visitor,Puddles.point(row.point))
		await frames(.35)
		assert(row.hit.has(visitor.entity_id))
	var visitor_id:String=visitor.entity_id
	var first:Dictionary=Colors.state(visitor).duplicate(true)
	assert(not first.is_empty())
	await frames(.2)
	var later:Dictionary=Colors.state(visitor)
	for k in first:
		if later.has(k) and first[k].source==later[k].source:assert(float(later[k].remaining)<float(first[k].remaining))
	print("CLIP_END lab ",Engine.get_process_frames())
	# Validating forged data cannot accept missing/duplicate entities or
	# invalid coordinates or unsupported effects.
	w.rift.states[Rift.tool_key("mia-lab")].delay=5.
	assert(w.save_meadow_profile())
	var before:Dictionary=Profile.make(w)
	var ids:Dictionary={}
	for state:Dictionary in before.world.entities:ids[state.id]=state
	assert(w.rift.puddles.valid_state(before.potion_puddles,ids))
	var bad:Dictionary=before.potion_puddles.duplicate(true)
	bad[key].point=[-9999,-9999]
	assert(not w.rift.puddles.valid_state(bad,ids))
	bad=before.potion_puddles.duplicate(true)
	bad[key].hit.append("FAKE_CREATURE")
	assert(not w.rift.puddles.valid_state(bad,ids))
	bad=before.potion_puddles.duplicate(true)
	bad[key].effects=[{"id":"IMAGINARY","value":1}]
	assert(not w.rift.puddles.valid_state(bad,ids))
	assert(Profile.load_scene(host,host.profile_path))
	w=current_scene.world
	assert(w.rift.puddles.rows.size()==before.potion_puddles.size() and w.rift.puddles.rows[key].hit.has(visitor_id))
	for id:String in before.potion_puddles:
		assert(absf(float(w.rift.puddles.rows[id].remaining)-float(before.potion_puddles[id].remaining))<.12)
		assert(w.rift.puddles.rows[id].effects==before.potion_puddles[id].effects)
	# Turn the lab dormant before allowing all residual pools to expire.
	await pick("mia-lab")
	w.rift.states[Rift.tool_key("mia-lab")].delay=5.
	await frames(9.)
	assert(w.rift.puddles.rows.is_empty())
	assert(is_instance_valid(w.entities.get_entity("QA_ORDINARY_VIAL")))
	# Regression: the real impulse used by a nearby corrupted gravity gun
	# lifts the loose lab. It must still release an actual vial onto a dry
	# support during flight, not wait indefinitely for its own landing.
	await drop("mia-lab")
	u=w.utility_artifacts
	var start:int=u.brewing._serial
	assert(w.loose_tools.push(w,"mia-lab",Vector2.ZERO,180.))
	await frames(.15)
	assert(w.rift.ground_source("mia-lab").is_empty())
	assert(w.rift.ground_source("mia-lab",true).get("in_flight",false))
	arm("mia-lab",4719)
	for i in hz:
		await physics_frame
		if u.brewing._serial>start:break
	assert(u.brewing._serial==start+1 and not w._showcase_ground["mia-lab"].drop.grounded)
	var vial_id:="BREWED_VIAL_%d"%(start+1)
	assert(w._pending_item_landings.has(vial_id))
	w.rift.states[Rift.tool_key("mia-lab")].delay=5.
	await frames(1.7)
	assert(not is_instance_valid(w.entities.get_entity(vial_id)))
	var pool:Dictionary=w.rift.puddles.rows.get("PUDDLE_"+vial_id,{})
	assert(not pool.is_empty() and w.rift.puddles._supported(Puddles.point(pool.point),pool.height,pool.location))
	assert(w.save_meadow_profile())
	print("PASS F6 RIFT LAB: four actual vials land and disappear; physical liquid, color/rainbow contact, no repeated dose, validated saved state, expiry, airborne source creates real puddle")
	current_scene.queue_free()
	await process_frame
	quit()
