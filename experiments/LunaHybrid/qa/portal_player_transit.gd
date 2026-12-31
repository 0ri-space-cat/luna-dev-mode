extends SceneTree
const Meadow=preload("res://meadow.tscn")
const Stage=preload("res://world/hybrid_stage.gd")
var w:Node
var p:Node
var hz:=30
var proof:=""
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func snap(name:String):
	if proof.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame;await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(proof)
	root.get_texture().get_image().save_png(proof.path_join(name+".png"))
func place(at:Vector3,slot:int):
	var s:Vector2=w.camera.unproject_position(at)
	assert(p.fire(s,slot),"valid real aperture")
func test_pair(a:Vector3,b:Vector3,close:bool):
	p.clear_pair()
	w.player.position=a+Vector3(0.,.04,1.05);w.player.velocity=Vector3.ZERO
	await frames(5)
	place(a,0);place(b,1)
	await frames(hz);assert(p.pair_ready())
	var before:int=p.traversal_count
	var id:int=w.player.get_instance_id()
	Input.action_press("walk_forward")
	for i in hz*2:
		await physics_frame
		if p.player_transit.active():break
	Input.action_release("walk_forward")
	print("route begin ",w.player.position," prior ",before," current ",p.traversal_count," rejection ",p.last_rejection," pair ",p.mouths[0].center," ",p.mouths[1].center)
	assert(p.player_transit.active(),"route starts")
	var duration:float=p.player_transit.route.duration
	assert(is_equal_approx(duration,.56) if close else duration>.56 and duration<.67)
	var age:=0
	var saw_both:=false
	var saw_dwell:=false
	while p.player_transit.active() and age<hz*6:
		await physics_frame
		age+=1
		var ghosts:Array=p.player_transit.ghosts
		assert(w.player.get_instance_id()==id)
		if p.player_transit.active():
			assert(not w.girl.visible and w.player.collision_layer==0)
			assert(p.traversal_count==before)
			if ghosts[0].visible and ghosts[1].visible:saw_both=true
			if not ghosts[0].visible and not ghosts[1].visible:saw_dwell=true
			if close and age==roundi(duration*hz*.45):await snap("01-near-split")
			if not close and age==roundi(duration*hz*.55):await snap("04-medium-overlap")
	print("physical route ",duration," measured ticks ",age," both ",saw_both," dwell ",saw_dwell)
	assert(saw_both and not saw_dwell)
	assert(p.traversal_count==before+1 and w.player.get_instance_id()==id and w.girl.visible and w.player.collision_layer==2)
	assert(w.player.velocity.y>2.9)
	assert(w.player.global_position.distance_to(b)<.75)
	if close:await snap("02-inverted-emergence")
	await frames(roundi(hz*.12))
	assert(w.player.position.y>.1)
	if close:await snap("03-air-flip")
	# This test measures one transit; explicit clear prevents a legitimate return.
	p.clear_pair()
	await frames(roundi(hz*1.5))
	assert(w.player.is_on_floor() and w.girl.position.length()<.001)
	assert(p.traversal_count==before+1)
func test_cancel(a:Vector3,b:Vector3):
	p.clear_pair()
	w.player.position=a+Vector3(0.,.04,1.05);w.player.velocity=Vector3.ZERO
	await frames(5)
	place(a,0);place(b,1);await frames(hz);assert(p.pair_ready())
	var before:int=p.traversal_count
	var id:int=w.player.get_instance_id()
	Input.action_press("walk_forward")
	for i in hz*2:
		await physics_frame
		if p.player_transit.active():break
	Input.action_release("walk_forward")
	assert(p.player_transit.active())
	var safe:Vector3=p.player_transit.route.position
	await frames(roundi(hz*.2))
	# Ordinary X input must preserve the one original and restore its
	# collision; in the valid close window a distinct physical double appears.
	for down in [true,false]:
		var e:=InputEventKey.new();e.physical_keycode=KEY_X;e.keycode=KEY_X;e.pressed=down
		Input.parse_input_event(e)
	await frames(2)
	assert(not p.player_transit.active() and p.pair_mask()==0)
	assert(w.player.get_instance_id()==id and p.traversal_count==before and w.player.collision_layer==2 and w.girl.visible)
	assert(w.player.position.distance_to(safe)<.12)
	for ghost in p.player_transit.ghosts:assert(not ghost.visible)
	var id_clone:String=p.player_transit.last_interruption.clone
	var copy:Node3D=w.lake.clones.get(id_clone)
	assert(is_instance_valid(copy) and copy.get_instance_id()!=id and copy.collision_layer==4)
	# Independent later fall tests start without the previous traveller.
	w.lake.clones.erase(id_clone);copy.queue_free();await frames(2)
	print("PASS X cancel restores same Luna and distinct physical double")

func test_falling(a:Vector3,b:Vector3):
	p.clear_pair()
	w.player.position=a+Vector3(0.,.04,1.05);w.player.velocity=Vector3.ZERO
	await frames(5);place(a,0);place(b,1);await frames(hz);assert(p.pair_ready())
	var before:int=p.traversal_count
	# Release Luna above the actual floor. Gravity and move_and_slide,
	# not an assigned arrival velocity, supply the entrance momentum.
	w.player.position=a+Vector3.UP*.95;w.player.velocity=Vector3.ZERO
	for i in hz*4:
		await physics_frame
		if p.traversal_count>before:break
	assert(p.traversal_count==before+1)
	var hit:Dictionary=p.last_travel
	print("falling speed ",hit.incoming.y," exit ",hit.outgoing.y)
	assert(hit.incoming.y < -4. and absf(float(hit.incoming.y)+float(hit.outgoing.y))<.04)
	assert(w.player.velocity.y>4.)
	var apex:=0.
	var rising_seen:=false
	var falling_seen:=false
	var first:int=p.traversal_count
	var identity:int=w.player.get_instance_id()
	for i in 3*hz:
		await physics_frame
		if p.player_transit.active():
			assert(rising_seen and falling_seen and p.player_transit.route.result.from==1)
			break
		apex=maxf(apex,w.player.position.y)
		if w.player.velocity.y>1.:rising_seen=true
		if w.player.velocity.y< -1.:falling_seen=true
	assert(p.player_transit.active() and apex>.60,"real descent into same exit must begin a new route")
	assert(p.traversal_count==first and w.player.get_instance_id()==identity)
	await frames(ceili(.58*hz))
	assert(p.traversal_count==first+1 and p.last_travel.from==1 and p.last_travel.id==identity)
	p.clear_pair();await frames(hz)
	assert(w.player.is_on_floor() and p.pair_mask()==0)
	print("PASS falling velocity conserved; actual descent re-enters exit, apex ",apex)

func test_wall_vault():
	p.clear_pair();w.reset_player();assert(w.set_body_size(.55));await frames(hz)
	w.player.position=Stage.ground_point(Vector2(438,248))+Vector3.UP*.1
	w.view_ratio=.72;await frames(2*hz)
	p.aim_scale=.55
	var floor:=Stage.ground_point(Vector2(650,300))
	var wall:=Stage.ground_point(Vector2(436.5,188.5))+Vector3.UP*.65
	place(floor,0);place(wall,1);await frames(hz)
	assert(p.pair_ready() and p.mouths[1].normal.y<.2)
	var before:int=p.traversal_count
	var n:Vector3=p.mouths[1].normal
	w.player.position=floor+Vector3.UP*.90;w.player.velocity=Vector3.ZERO
	for i in 4*hz:
		await physics_frame
		if p.traversal_count>before:break
	assert(p.traversal_count==before+1)
	var hit:Dictionary=p.last_travel
	var emit:Vector3=w.player.position
	var thrust:float=hit.outgoing.dot(n)
	print("wall catapult normal speed ",thrust," incoming ",hit.incoming.y)
	assert(thrust>4.5 and absf(thrust+float(hit.incoming.y))<.09)
	await snap("05-wall-eject")
	await frames(roundi(.16*hz))
	var projected:float=(w.player.position-emit).dot(n)
	assert(projected>.45,"actual wall-exit momentum must persist in air")
	await snap("06-wall-flight")
	await frames(hz)
	assert(w.player.is_on_floor())
	assert((w.player.position-emit).dot(n)>.55)
	print("PASS waterfall wall ejects real player, normal travel ",projected)
	p.clear_pair()

func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,720)
	proof=OS.get_environment("LUNA_PORTAL_PROOF")
	w=Meadow.instantiate();root.add_child(w);current_scene=w
	await frames(hz/2)
	w.gameplay.select_tool("portal-gun");p=w.gameplay.portals
	for creature in w.gameplay.foxes.values():
		creature.record.set_parameter("ai_enabled",false);creature.record.set_parameter("behavior_mode","IDLE")
		creature.capture()
	var a:=Stage.ground_point(Vector2(640,455))
	var m0:Dictionary={"stage":w.stage,"center":a}
	var m1:Dictionary={"stage":w.stage,"center":Stage.ground_point(Vector2(1060,455))}
	var mid:float=p.player_transit.delay_for(m0,m1)
	m1.center=Stage.ground_point(Vector2(1920,455))
	assert(mid>.56 and mid<.75 and p.player_transit.delay_for(m0,m1)>1.4)
	await test_pair(a,Stage.ground_point(Vector2(766,455)),true)
	if p.traversal_count!=1:quit(1);return
	await test_pair(a,Stage.ground_point(Vector2(860,410)),false)
	await test_cancel(a,Stage.ground_point(Vector2(766,455)))
	await test_falling(a,Stage.ground_point(Vector2(766,455)))
	await test_wall_vault()
	print("PASS one real body, near and medium split, gravity and flip ",hz)
	quit()
