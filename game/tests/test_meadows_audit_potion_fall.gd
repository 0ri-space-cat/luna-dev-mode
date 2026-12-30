extends SceneTree
# Finite actual potion, ordinary click not E/drag, swept collision and
# persisted pool ledger. Use the real F6 scene and physical pointer events.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
var w:Node
var host:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func key(k:Key):
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.physical_keycode=k;e.keycode=k;e.pressed=down
		w.get_viewport().push_input(e,true)
func button(p:Vector2,down:bool):
	var e:=InputEventMouseButton.new()
	e.position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down
	w.get_viewport().push_input(e,true)
func click(p:Vector2):button(p,true);button(p,false)
func aim(p:Vector2):
	var e:=InputEventMouseMotion.new();e.position=p
	w.get_viewport().push_input(e,true)
func place(body:Node,p:Vector2):
	body.position=p
	body.motion.reset_on_surface(p,0.)
	body.direction=Vector2.ZERO
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body._sync_projection()
func capture(label:String):
	var d:=OS.get_environment("LUNA_FALL_PROOF")
	if d.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(d)
	root.get_texture().get_image().save_png(d.path_join(label+".png"))
func wait_shot():
	for i in range(3*hz):
		if not w.reflected_cast.busy():return
		await frames(1)
	assert(false,"projectile did not terminate")
func world_screen(point:Vector2)->Vector2:
	return w.get_viewport().get_canvas_transform()*point
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	var elevated:=OS.get_environment("LUNA_FALL_ELEVATED")=="1"
	if elevated:host.location_catalog_path="res://tests/fixtures/meadow_multilevel_catalog.json"
	host.profile_path="user://fall_audit_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	await frames(9);w=host.world
	var a:Node=w.actor
	var fox:Node=w._fox
	var puddles=w.rift.puddles
	var start:=Vector2(590,444)
	place(a,start);place(fox,start+Vector2(112,0))
	fox.set_parameter("behavior_mode","IDLE")
	fox.set_parameter("gravity_scale",0.)
	fox.motion.elevation=25.
	fox.motion.grounded=false
	fox._sync_projection()
	fox.record.set_parameter("health",20)
	w.cam.position_smoothing_enabled=false
	await frames(4)
	var vial:Node=w._inventory_bodies["HEALTH_POTION"]
	assert(vial.set_parameter("portions",2))
	key(KEY_I);click(w.hud.slot_visual_rect(0).get_center());await frames(2)
	var target:Vector2=w._hack_pick_rect(fox).get_center()
	aim(target);click(target)
	assert(w.reflected_cast.potion_in_flight())
	await wait_shot()
	print("air contact: ",w.reflected_cast.last_reason," ",w.reflected_cast.last_receiver," Fox z=",fox.motion.elevation," rows=",puddles.rows)
	assert(w.reflected_cast.last_reason==&"body" and w.reflected_cast.last_receiver==StringName(fox.entity_id))
	assert(not fox.motion.grounded and puddles.rows.size()==1)
	var id:String=puddles.rows.keys()[0]
	var row:Dictionary=puddles.rows[id]
	assert(row.has("fall_speed") and row.height>0. and fox.entity_id in row.hit)
	var healed:int=fox.get_parameter("health")
	assert(healed>20 and vial.get_parameter("portions")==1)
	var at:=Vector2(row.point[0],row.point[1])
	assert(at.distance_to(fox.position)<fox.foot_radius()+8.)
	await capture("00-airborne-impact")
	await frames(roundi(.18*hz));await capture("00b-airborne-falling")
	# STOP freezes the actual transient liquid with its contact ledger.
	assert(w.world_clock.set_pace_scale(0.))
	var frozen:Dictionary=puddles.snapshot()
	await frames(roundi(.3*hz))
	assert(puddles.snapshot()==frozen)
	assert(w.world_clock.set_pace_scale(1.))
	# Full profile includes the in-flight liquid rather than hiding or
	# duplicating it. Validate the snapshot and test the actual restore.
	var snapshot:Dictionary=w._history_checkpoint()
	assert(snapshot.potion_puddles[id].has("fall_speed"))
	var data:Dictionary=JSON.parse_string(JSON.stringify(snapshot))
	assert(data.potion_puddles[id].has("fall_speed"))
	var ids:Dictionary={}
	for state:Dictionary in data.world.entities:ids[state.id]=state
	assert(puddles.valid_state(data.potion_puddles,ids))
	var rejected:Dictionary=data.potion_puddles.duplicate(true)
	rejected[id].fall_speed=-1.
	assert(not puddles.valid_state(rejected,ids))
	rejected=data.potion_puddles.duplicate(true)
	rejected[id].hit.append("FAKE_BODY")
	assert(not puddles.valid_state(rejected,ids))
	var fresh:Node=load("res://scenes/meadows/interface_demo.tscn").instantiate()
	if elevated:fresh.location_catalog_path=host.location_catalog_path
	root.add_child(fresh)
	assert(fresh.restore_meadow_profile(data))
	assert(fresh.rift.puddles.snapshot()==data.potion_puddles)
	assert(fresh.rift.puddles.rows[id].hit.has(fox.entity_id))
	fresh.process_mode=Node.PROCESS_MODE_DISABLED
	fresh.hide()
	# Run the restored real rift clock to impact: this is the same snapshot
	# consumed by the ordinary profile and the time-button history.
	for i in hz:
		if not fresh.rift.puddles.rows[id].has("fall_speed"):break
		fresh.rift.tick(1./hz)
	assert(not fresh.rift.puddles.rows[id].has("fall_speed"))
	assert(Vector2(fresh.rift.puddles.rows[id].point[0],fresh.rift.puddles.rows[id].point[1]).distance_to(at)<.001)
	assert(fresh.entities.get_entity(fox.entity_id).get_parameter("health")==healed)
	fresh.queue_free()
	await frames(2)
	for i in range(hz):
		if not puddles.rows[id].has("fall_speed"):break
		await frames(1)
	assert(puddles.rows.has(id) and not puddles.rows[id].has("fall_speed"))
	row=puddles.rows[id]
	assert(Vector2(row.point[0],row.point[1])==at and is_zero_approx(row.height))
	# The directly struck fox lands in the pool and must not heal twice.
	place(fox,at);fox.set_parameter("gravity_scale",1.)
	await frames(roundi(.4*hz))
	assert(fox.get_parameter("health")==healed)
	await capture("01-settled-after-air")
	# Real natural painted cliff collision: no test-only geometry.
	place(a,Vector2(475.,260.));place(fox,Vector2(540.,430.))
	await frames(4)
	var before:Array=puddles.rows.keys()
	aim(world_screen(Vector2(475.,140.)));click(world_screen(Vector2(475.,140.)))
	assert(w.reflected_cast.potion_in_flight())
	place(a,Vector2(500.,295.)) # clear the actual cliff impact from foreground silhouette
	await wait_shot()
	print("wall contact: ",w.reflected_cast.last_reason," rows=",puddles.rows)
	assert(w.reflected_cast.last_reason==&"wall")
	var new_ids:Array=puddles.rows.keys().filter(func(k):return not k in before)
	assert(new_ids.size()==1)
	var wall_id:String=new_ids[0]
	assert(puddles.rows[wall_id].has("fall_speed"))
	var wall_at:=Vector2(puddles.rows[wall_id].point[0],puddles.rows[wall_id].point[1])
	assert(wall_at.y>183. and wall_at.y<215.)
	await capture("02-wall-impact")
	for i in hz:
		if not puddles.rows.has(wall_id) or not puddles.rows[wall_id].has("fall_speed"):break
		await frames(1)
	print("wall land: ",puddles.rows.get(wall_id,{})," point=",wall_at)
	assert(puddles.rows.has(wall_id) and not puddles.rows[wall_id].has("fall_speed"))
	assert(Vector2(puddles.rows[wall_id].point[0],puddles.rows[wall_id].point[1])==wall_at)
	await frames(roundi(.3*hz));await capture("03-wall-pool-near-side")
	# Restore/probe malformed falling state and exact crossing: use real
	# route geometry and water volumes, not a nearest-safe-point fallback.
	print("water volumes: ",w.actor.water_volumes.size())
	var wet:Vector2=Vector2.INF
	var wet_height:=0.
	for vol in w.actor.water_volumes:
		var p:Vector2=vol.bounds.get_center()
		if w.spatial.contains(p) and w.route.locations.has(w._entity_location(p)):
			wet=p;wet_height=vol.surface+35.;break
	assert(wet.is_finite())
	before=puddles.rows.keys()
	assert(puddles.spill_throw("QA_WATER",row.effects,wet,wet_height,w._entity_location(wet)))
	var wet_id:String=puddles.rows.keys().filter(func(k):return not k in before)[0]
	for i in hz:
		if not puddles.rows.has(wet_id):break
		await frames(1)
	assert(not puddles.rows.has(wet_id),"water contact must not spawn a dry pool")
	# A column outside the authored floor but inside its address is still
	# able to lose the liquid. It is never moved to an unrelated safe anchor.
	var gap:=Vector2(50.,150.)
	assert(not w.spatial.contains(gap) and w.route.locations.has(w._entity_location(gap)))
	before=puddles.rows.keys()
	assert(puddles.spill_throw("QA_GAP",row.effects,gap,35.,w._entity_location(gap)))
	var gap_id:String=puddles.rows.keys().filter(func(k):return not k in before)[0]
	for i in hz:
		if not puddles.rows.has(gap_id):break
		assert(puddles.rows[gap_id].has("fall_speed") and puddles.rows[gap_id].point==[gap.x,gap.y])
		await frames(1)
	assert(not puddles.rows.has(gap_id))
	if elevated:
		# Existing elevated authored geometry: find a real dry upper support
		# with another floor below and verify that the highest intercept wins.
		var upper:=Vector3.INF
		for deck:Dictionary in w._decks:
			var p:Vector2=deck.bounds.get_center()
			var z:float=w.actor.motion.surface_height(deck,p)
			if z<=0. or z>180. or not puddles._supported(p,z,w._entity_location(p)):continue
			if w._decks.any(func(other):return w.actor.motion.surface_contains(other,p) and w.actor.motion.surface_height(other,p)<z):
				upper=Vector3(p.x,p.y,z);break
		assert(upper.is_finite())
		before=puddles.rows.keys()
		var top:=Vector2(upper.x,upper.y)
		assert(puddles.spill_throw("QA_UPPER",row.effects,top,upper.z+40.,w._entity_location(top)))
		var upper_id:String=puddles.rows.keys().filter(func(k):return not k in before)[0]
		for i in hz:
			if not puddles.rows.has(upper_id) or not puddles.rows[upper_id].has("fall_speed"):break
			await frames(1)
		assert(puddles.rows.has(upper_id) and not puddles.rows[upper_id].has("fall_speed") and is_equal_approx(puddles.rows[upper_id].height,upper.z))
	if OS.get_environment("LUNA_FALL_FORWARD")=="1":
		# A complete normal time-button transaction from a real in-flight
		# liquid checkpoint, not a second hand-written rewind list.
		var u:Node=w.utility_artifacts
		var forward=u.time_forward
		forward.qa_disable_episodes=true
		if w.hud.bag_open:key(KEY_I)
		await frames(3)
		assert(w.hud.activate_tool("time-button"))
		u.time_direction="FORWARD"
		assert(w.world_clock.set_pace_scale(4.))
		place(a,Vector2(1128.,335.))
		aim(w.hud.tool_center())
		w.world_history.reset()
		before=puddles.rows.keys()
		assert(puddles.spill_throw("QA_TIME",row.effects,Vector2(670.,460.),350.,w._entity_location(Vector2(670.,460.))))
		var time_id:String=puddles.rows.keys().filter(func(k):return not k in before)[0]
		await frames(2)
		var historical:Dictionary=w.world_history.selection(.001)
		assert(not historical.is_empty() and historical.state.potion_puddles[time_id].has("fall_speed"))
		var initial:Dictionary=historical.state.potion_puddles[time_id]
		print("forward context=",w._interaction_context(w.hud.tool_center())," bag=",w.hud.bag_open," eligible=",w._profile_quiet()," actor=",a.position," grounded=",a.motion.grounded," tool=",w.hud.active_tool())
		key(KEY_E)
		assert(forward.active(),forward.last_result)
		while forward.active():await physics_frame
		assert(forward.last_result=="COMPLETED" and not puddles.rows.has(time_id))
		print("forward result=",forward.last_result," seconds=",forward.elapsed_world," history=",w.world_history.now)
		u.time_direction="REWIND"
		aim(w.hud.tool_center());key(KEY_E)
		await frames(roundi(.3*hz))
		assert(not is_instance_valid(w))
		w=current_scene.world
		var restored:Dictionary=w.rift.puddles.rows.get(time_id,{})
		# A real rewind can be followed by several native physics ticks.
		assert(not restored.is_empty() and restored.location==initial.location and Vector2(restored.point[0],restored.point[1]).distance_to(Vector2(initial.point[0],initial.point[1]))<.001)
		print("PASS complete time-button FORWARD and REWIND of real falling liquid")

	print("PASS falling potion from actual airborne creature and natural wall, grounded near-side contact, one dose, STOP, history checkpoint replay, water, gap, optional upper support=",elevated," ",hz," ",root.size)
	quit()
