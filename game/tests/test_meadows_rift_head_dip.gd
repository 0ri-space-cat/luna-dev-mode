extends SceneTree
# Standard F6 location catalog, no --qa-rift switch. Real E gate and
# deliberate E interaction, with foot and actual head-socket assertions.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Controls=preload("res://ui/meadows_slice/meadow_controls.gd")
const Rift=preload("res://scripts/meadows/meadow_rift.gd")
var w:Node
var hz:=30
func _initialize():call_deferred("_test")
func frames(seconds:float):
	for i in ceili(seconds*hz):await physics_frame
	await process_frame
func place(point:Vector2):
	assert(Travel._place(w,w.actor,point,0.,w.actor.location_id))
	w.actor.velocity=Vector2.ZERO
	w.actor._impulse_velocity=Vector2.ZERO
func interact():
	var e:=InputEventKey.new()
	e.keycode=Controls.ITEM
	e.physical_keycode=Controls.ITEM
	e.pressed=true
	w._input(e)
	e.pressed=false
	w._input(e)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT").begins_with("1024") else Vector2i(1280,800)
	var host:=Session.instantiate()
	host.profile_path="user://rift_head_default_%d.json"%hz
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	assert(w.spatial.rifts.has("SANDBOX_RIFT"))
	assert(w.actor.location_id=="ET_MEADOWS_ART_TEST")
	# Walking into range of the ordinary spatial gate, then the same E
	# interaction as every other authored passage.
	w.set_test_input(Vector2.RIGHT)
	for i in hz*4:
		if w.actor.position.x>=391.:break
		await physics_frame
	w.set_test_input(Vector2.ZERO)
	await frames(.15)
	assert(w.actor.position.distance_to(Vector2(420,440))<85.)
	var slot:int=w.backpack.items.find("")
	assert(slot>=0 and is_instance_valid(w.create_meadow_consumable("GATE_DONUT","DONUT",w.actor.position,0.,slot)))
	w.hud.slot_selected=slot
	interact()
	assert(w.actor.location_id=="ET_MEADOWS_ART_TEST" and w.entities.get_entity("GATE_DONUT")==null)
	interact()
	await frames(.6)
	assert(w.actor.location_id=="ET_RIFT_SANDBOX",w.actor.location_id)
	w.cam.position_smoothing_enabled=false
	var hero=w.actor
	var id:String=hero.entity_id
	var key:=Rift.body_key(id)
	# Body outside depth: walking past a projected tear is not a dip.
	place(Vector2(5168,462))
	await frames(.1)
	w.set_test_input(Vector2.RIGHT)
	await frames(.5)
	w.set_test_input(Vector2.ZERO)
	assert(not w.rift.contaminated(id) and not w.rift.dip_busy())
	# Walking near the aperture never starts the authored interaction.
	place(Vector2(5325,420))
	await frames(.1)
	w.set_test_input(Vector2.LEFT)
	await frames(.10)
	w.set_test_input(Vector2.ZERO)
	assert(not w.rift.dip_busy() and not w.rift.contaminated(id))
	place(Vector2(5325,420))
	await frames(.1)
	interact()
	assert(w.rift.dip_busy() and not w.rift.contaminated(id))
	w.set_test_input(Vector2.RIGHT)
	await frames(.12)
	assert(not w.rift.dip_busy() and not w.rift.contaminated(id))
	# Press the real interaction key; no movement while approaching.
	w.set_test_input(Vector2.ZERO)
	var sign_side:float=-1. if OS.get_environment("LUNA_PEEK_SIDE")=="west" else 1.
	place(Vector2(5250.-75.*sign_side,420))
	await frames(.1)
	var planted:=Vector2.INF
	if OS.get_environment("LUNA_MOVIE_MARKERS")=="1":print("VIDEO_BEGIN rift-peek ",Engine.get_process_frames())
	interact()
	assert(w.rift.dip_busy(),"E at genuine reach")
	var leaned:=false
	var proof:=OS.get_environment("LUNA_RIFT_PEEK_PROOF")
	var shown:Dictionary={}
	if not proof.is_empty():DirAccess.make_dir_recursive_absolute(proof)
	for i in hz*3:
		await physics_frame
		assert(is_zero_approx(w.moon.rotation))
		if w.rift._dip_phase=="LEAN" and not planted.is_finite():planted=hero.position
		if w.rift.dip_busy():assert(w.moon.direction==(&"east" if sign_side>0. else &"west"))
		if not proof.is_empty() and w.moon.peek_frame>=0 and not shown.has(w.moon.peek_frame):
			var f:int=w.moon.peek_frame
			await process_frame
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_png(proof.path_join("peek-%d.png"%f))==OK)
			shown[f]=true
		if w.rift._dip_phase=="HOLD":
			leaned=true
			assert(w.moon.peek_frame==3 and w.moon.visual_state=="braced_peek")
			assert(w.rift._head_rift(hero)=="SANDBOX_RIFT")
			assert(absf(hero.position.x-5250.)>35.0,str(hero.position))
			assert(planted.distance_to(hero.position)<3.)
			var grip:Vector2=w.layer.to_local(w.moon.peek_grip(sign_side,hero.motion.elevation))
			assert(absf(grip.x-w.rift._near_edge(w.rift.geometry["SANDBOX_RIFT"],grip.y,sign_side))<8.)
			assert(w.rift._dip_noise>.9)
			assert(w.rift.contaminated(id))
			break
	assert(leaned,"No actual planted head dip")
	await frames(.85)
	assert(not w.rift.dip_busy() and w.moon.peek_frame<0 and is_zero_approx(w.moon.rotation))
	if OS.get_environment("LUNA_MOVIE_MARKERS")=="1":print("VIDEO_END rift-peek ",Engine.get_process_frames())
	assert(w.rift.contaminated(id))
	# Avoid a random teleport while verifying genuine return gate.
	w.rift.states[key].delay=5.
	place(Vector2(5160,480))
	await frames(.12)
	interact()
	await frames(.6)
	assert(hero.location_id=="ET_MEADOWS_ART_TEST" and w.rift.contaminated(id))
	assert(w.save_meadow_profile())
	print("PASS F6 DEFAULT RIFT: real gate, no wrong-depth exposure, abortable planted head dip, return and profile, ",hz," ",root.size)
	host.queue_free()
	await process_frame
	quit()
