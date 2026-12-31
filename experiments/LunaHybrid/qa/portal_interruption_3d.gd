extends SceneTree
# Actual F5 control routes, physical apertures, walking across the real
# plane, X, one original and (only at the valid moment) one real double.
const Meadow=preload("res://meadow.tscn")
const Stage=preload("res://world/hybrid_stage.gd")
var w:Node
var g:Node
var p:Node
var hz:=60
var proof:=""
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func snap(name:String):
	if proof.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame;await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(proof)
	assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func key(k:Key):
	for down in [true,false]:
		var e:=InputEventKey.new();e.physical_keycode=k;e.keycode=k;e.pressed=down
		root.push_input(e,true)
func shot_at(at:Vector3,slot:int):
	var at_screen:Vector2=w.camera.unproject_position(at)
	var motion:=InputEventMouseMotion.new();motion.position=at_screen
	root.push_input(motion,true)
	for down in [true,false]:
		var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT if slot==0 else MOUSE_BUTTON_RIGHT;e.position=at_screen;e.pressed=down
		root.push_input(e,true)
	await frames(2)
func start(a:Vector3,b:Vector3):
	assert(p.clear_pair())
	w.player.position=a+Vector3(0.,.04,1.05);w.player.velocity=Vector3.ZERO
	w.portal_flight=0.;await frames(5)
	await shot_at(a,0);await shot_at(b,1)
	await frames(hz);assert(p.pair_ready(),str([p.pair_mask(),p.last_rejection]))
	Input.action_press("walk_forward")
	for i in hz*2:
		await physics_frame
		if p.player_transit.active():break
	Input.action_release("walk_forward")
	assert(p.player_transit.active(),str([w.player.position,p.last_rejection]))
func obstruction(at:Vector3,size:Vector3)->StaticBody3D:
	var b:=StaticBody3D.new();b.collision_layer=8;b.collision_mask=0
	var c:=CollisionShape3D.new();var sh:=BoxShape3D.new();sh.size=size;c.shape=sh;b.add_child(c);w.add_child(b);b.global_position=at
	return b
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
	proof=OS.get_environment("LUNA_BREAK_PROOF")
	w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
	g=w.gameplay;g.select_tool("portal-gun");p=g.portals
	# These actual ordinary creatures are not the travellers under test.
	for b:RigidBody3D in g.foxes.values():
		b.record.set_parameter("ai_enabled",false);b.capture()
	await frames(3)
	var a:=Stage.ground_point(Vector2(640,455))
	var b:=Stage.ground_point(Vector2(766,455))
	var far:=Stage.ground_point(Vector2(860,410))
	var identity:int=w.player.get_instance_id();var rid:RID=w.player.get_rid()
	var artifacts:Array=g.inventory.records.keys().duplicate()
	var count:int=p.traversal_count
	# Before either meaningful side has emerged no clone is invented.
	await start(a,b);assert(float(p.player_transit.route.age)/float(p.player_transit.route.duration)<.16);key(KEY_X);await frames(2)
	assert(not p.player_transit.active() and p.pair_mask()==0 and w.lake.clones.is_empty() and w.player.get_rid()==rid and w.girl.visible and w.player.collision_layer==2,str([p.player_transit.active(),p.pair_mask(),w.lake.clones.size(),w.girl.visible,w.player.collision_layer,p.player_transit.last_interruption]))
	# In the real close split window: original and new independent
	# CharacterBody each own actual collision and one existing model.
	await start(a,b);await frames(ceili(hz*.22))
	assert(p.player_transit.ghosts[0].visible and p.player_transit.ghosts[1].visible)
	var target:Vector3=p.player_transit.route.result.position
	var incoming:Vector3=p.player_transit.route.result.outgoing
	var entry:Vector3=p.player_transit.route.safe_entry
	await snap("01-live-split")
	key(KEY_X)
	assert(p.pair_mask()==0 and not p.player_transit.active() and w.lake.clones.size()==1)
	var id:String=p.player_transit.last_interruption.clone
	var clone:CharacterBody3D=w.lake.clones[id]
	assert(id.begins_with("LUNA_PORTAL_COPY_") and clone.portal_origin and clone.get_rid()!=rid and clone.collision_layer==4 and clone.collider.shape is CapsuleShape3D and clone.girl.visible)
	assert(w.player.get_instance_id()==identity and w.player.get_rid()==rid and w.girl.visible and w.player.collision_layer==2 and w.player.position.distance_to(entry)<.15 and p.traversal_count==count and g.inventory.records.keys()==artifacts)
	assert(clone.position.distance_to(target)<.05 and clone.velocity.is_equal_approx(incoming) and incoming.y>3.,str([clone.position,target,clone.velocity,incoming,p.player_transit.last_interruption]))
	var saw_up_at_launch:=clone.velocity.y>1.
	await frames(1)
	for ghost in p.player_transit.ghosts:assert(not ghost.visible)
	await snap("02-real-double")
	var copy_rid:RID=clone.get_rid()
	var apex:float=clone.position.y
	var saw_up:=saw_up_at_launch or clone.velocity.y>1.
	var saw_down:=false
	for i in hz:
		await physics_frame
		apex=maxf(apex,clone.position.y)
		saw_up=saw_up or clone.velocity.y>1.
		saw_down=saw_down or clone.velocity.y<-.4
		assert(w.lake.clones[id]==clone and clone.get_rid()==copy_rid)
	assert(apex>.30 and clone.is_on_floor() and saw_up and saw_down,str([apex,clone.position,clone.velocity,saw_up,saw_down]))
	await snap("03-double-landed")
	# The double is an ordinary physical hack target, not a decorative
	# silhouette. Use a real pointer on its actual capsule and the wand.
	g.select_tool("wand");clone.ai_enabled=false;await frames(3)
	# Ordinary wand now requires adjacency; approach the landed true
	# double on the physical meadow before editing its same RID.
	if not g.ordinary_hack_reachable(clone):
		for dir:Vector3 in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
			var near:Vector3=g.floor_point(clone.global_position+dir*.85)
			if not near.is_finite() or not w.stage.is_walkable(near) or w.stage.in_water(near):continue
			w.player.position=near+Vector3.UP*.08;w.player.velocity=Vector3.ZERO
			await frames(ceili(.2*hz))
			if g.ordinary_hack_reachable(clone):break
	assert(g.ordinary_hack_reachable(clone))
	var screen:=Vector2.INF
	for y:float in [.4,.25,.58,.15]:
		var q:Vector2=w.camera.unproject_position(clone.global_position+Vector3.UP*y)
		if g.cursor_ray(q,1|2|4).get("collider")==clone:screen=q;break
	assert(screen.is_finite())
	var motion:=InputEventMouseMotion.new();motion.position=screen;root.push_input(motion,true)
	w.girl.rotation.y=atan2(clone.global_position.x-w.player.global_position.x,clone.global_position.z-w.player.global_position.z)
	key(KEY_E);await frames(ceili(hz*2.7));assert(g.hud.editor.visible and g.hud.editor.id==id)
	key(KEY_ESCAPE);clone.ai_enabled=true;await frames(2);g.select_tool("portal-gun");await frames(2)
	if OS.get_environment("LUNA_BREAK_NATIVE_ONLY")=="1":
		print("PASS native real portal double/landing/hack");quit();return
	await frames(hz*4)
	assert(is_instance_valid(clone) and w.lake.clones[id]==clone and clone.get_rid()==copy_rid and clone.action!="PORTAL_SURPRISE")
	# Fixture cleanup for independent follow-up scenarios; production
	# does not despawn the real clone.
	w.lake.clones.erase(id);clone.queue_free();await frames(2)
	# Exit occupied after entry: still same original, no new body.
	await start(a,b);await frames(ceili(hz*.22))
	var blocked_at:Vector3=p.player_transit.route.result.position
	var obstacle:=obstruction(blocked_at+Vector3.UP*.35,Vector3(.70,1.2,.70))
	await frames(1);key(KEY_X);await frames(2)
	assert(w.lake.clones.is_empty() and not p.player_transit.active() and w.girl.visible and w.player.get_rid()==rid)
	obstacle.queue_free();await frames(2)
	# Even the old entrance may be occupied. Close the link, keep same
	# traveller's collision disabled, wait until actual support returns.
	await start(a,b);await frames(ceili(hz*.22))
	var wall:=obstruction(a+Vector3.UP*1.,Vector3(21.,3.,21.))
	await frames(1);key(KEY_X);await frames(2)
	assert(p.pair_mask()==0 and p.player_transit.active() and p.player_transit.route.recovering and w.player.get_rid()==rid and not w.girl.visible and w.player.collision_layer==0 and w.lake.clones.is_empty())
	wall.queue_free();await frames(ceili(hz*.25))
	assert(not p.player_transit.active() and w.girl.visible and w.player.collision_layer==2 and w.player.get_rid()==rid)
	# The distant story interruption isn't playable until a genuine Void
	# exists. X/shot does not destroy that actual route or teleport home.
	await start(a,far);await frames(ceili(hz*.16))
	var serial:int=p.shot_serial
	assert(not p.player_transit.near_pair(p.player_transit.route.a,p.player_transit.route.b))
	key(KEY_X);await frames(1)
	assert(p.last_rejection=="void_unavailable" and p.player_transit.active() and p.pair_mask()==3 and p.shot_serial==serial and not w.girl.visible and w.lake.clones.is_empty())
	await shot_at(b,0)
	assert(p.shot_serial==serial)
	for i in hz*3:
		await physics_frame
		if not p.player_transit.active():break
	assert(not p.player_transit.active() and p.traversal_count==count+1 and w.player.get_rid()==rid and w.girl.visible and w.player.position.distance_to(far)<.75 and w.lake.clones.is_empty())
	p.clear_pair();await frames(hz)
	print("PASS actual close interruption/real stable clone, early/occupied refusal, blocked return recovery, distant Void gated without fake return ",hz)
	quit()
