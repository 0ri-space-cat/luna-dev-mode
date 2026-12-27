extends SceneTree
# Standard F6 location catalog, no --qa-rift switch. Real E gate and
# deliberate directional input, with foot and actual head-socket assertions.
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
	# Abort a deliberate preparation from the opposite side when player moves away.
	place(Vector2(5325,420))
	await frames(.1)
	w.set_test_input(Vector2.LEFT)
	for i in hz*2:
		await physics_frame
		if w.rift.dip_busy():break
	assert(w.rift.dip_busy() and not w.rift.contaminated(id))
	w.set_test_input(Vector2.RIGHT)
	await frames(.12)
	assert(not w.rift.dip_busy() and not w.rift.contaminated(id))
	# Approach again: lean head into genuine polygon while foot stays out.
	place(Vector2(5175,420))
	await frames(.1)
	w.set_test_input(Vector2.RIGHT)
	var planted:=Vector2.INF
	var leaned:=false
	for i in hz*3:
		await physics_frame
		if w.rift.dip_busy() and not planted.is_finite():planted=hero.position
		if w.rift._dip_phase=="HOLD":
			leaned=true
			assert(w.rift._head_rift(hero)=="SANDBOX_RIFT")
			assert(absf(hero.position.x-5250.)>35.0,str(hero.position))
			assert(planted.distance_to(hero.position)<12.)
			assert(w.rift.contaminated(id))
			break
	assert(leaned,"No actual planted head dip")
	w.set_test_input(Vector2.ZERO)
	await frames(.65)
	assert(not w.rift.dip_busy() and is_zero_approx(w.moon.rotation))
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
