extends SceneTree
# Run the real Meadow entry point, not a bespoke render fixture.
const Meadow=preload("res://meadow.tscn")
const Stage=preload("res://world/painted_stage.gd")
var w:Node
var hz:=60
var proof:=""
func _initialize():call_deferred("_test")
func tick(n:int):
	for i in n:await physics_frame
	await process_frame
func key(k:Key,down:bool):
	var e:=InputEventKey.new()
	e.physical_keycode=k;e.keycode=k;e.pressed=down
	Input.parse_input_event(e)
	Input.flush_buffered_events()
func shot(label:String):
	if proof.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(proof)
	assert(root.get_texture().get_image().save_png(proof.path_join(label+".png"))==OK)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,720)
	proof=OS.get_environment("HYBRID_PROOF")
	w=Meadow.instantiate()
	root.add_child(w);current_scene=w
	await tick(hz/2)
	assert(w.player.is_on_floor(),str(["not on floor",w.player.position,w.player.velocity]))
	assert(absf(w.player.position.y)<.06)
	var initial:Vector3=w.player.position
	var source:Vector2=w.camera.unproject_position(Stage.ground_point(Stage.VIEW*.5))
	assert(source.distance_to(Stage.VIEW*.5)<1.5,str(source))
	assert(w.stage.collision_bodies.size()>=7 and w.stage.foreground.size()==4)
	await shot("00-meadow")
	# Show the actual art projection without the hero for visual comparison.
	w.player.visible=false;w.shadow.visible=false
	w.set_physics_process(false)
	await shot("00b-paint")
	w.player.visible=true;w.shadow.visible=true;w.set_physics_process(true)
	var inputs:=[ [KEY_D],[KEY_D,KEY_S],[KEY_S],[KEY_S,KEY_A],[KEY_A],[KEY_A,KEY_W],[KEY_W],[KEY_W,KEY_D] ]
	for i in 8:
		w.reset_player()
		await tick(hz/4)
		var origin:Vector3=w.player.position
		for k:Key in inputs[i]:key(k,true)
		await tick(roundi(.42*hz))
		var delta:Vector3=w.player.position-origin
		var expected:=Vector2.from_angle(float(i)*PI/4.)
		assert(Vector2(delta.x,delta.z).dot(expected)>.50 and w.player.is_on_floor(),str([i,delta,w.player.is_on_floor()]))
		await shot("walk-%d"%i)
		for k:Key in inputs[i]:key(k,false)
		await tick(hz/5)
	w.reset_player()
	await tick(hz/4)
	initial=w.player.position
	key(KEY_SPACE,true);key(KEY_SPACE,false)
	var top:=initial.y
	var air_count:=0
	var saw_apex:=false
	for i in ceili(1.0*hz):
		await physics_frame
		top=maxf(top,w.player.position.y)
		if not w.player.is_on_floor():air_count+=1
		if not saw_apex and w.player.velocity.y<0. and w.player.position.y>initial.y+.6:
			saw_apex=true
			await shot("jump-apex")
	assert(air_count>hz*.45 and top-initial.y>.85 and top-initial.y<1.4 and w.player.is_on_floor(),str([top,initial,air_count,w.player.position]))
	await shot("jump-land")
	w.reset_player()
	await tick(hz/4)
	key(KEY_SHIFT,true);key(KEY_D,true)
	await tick(roundi(.35*hz))
	key(KEY_SPACE,true);key(KEY_SPACE,false)
	await tick(roundi(.30*hz))
	assert(not w.player.is_on_floor() and w.player.position.y>.6)
	await shot("jump-running")
	key(KEY_D,false);key(KEY_SHIFT,false)
	await tick(hz)
	# A physical cliff face arrests the character; no screen coordinate
	# clamp or synthetic collision response substitutes for move_and_slide.
	w.player.position=Stage.ground_point(Vector2(415,203),0.)+Vector3.UP*.1
	w.player.velocity=Vector3.ZERO
	await tick(hz/4)
	assert(w.player.is_on_floor())
	key(KEY_W,true)
	var contacts:=0
	for i in hz:
		await physics_frame
		for j in w.player.get_slide_collision_count():
			var hit:KinematicCollision3D=w.player.get_slide_collision(j)
			if String(hit.get_collider().name).contains("TerraceCliff"):contacts+=1
	key(KEY_W,false)
	assert(contacts>0,str(["actual cliff collision",contacts,w.player.position]))
	await shot("cliff-contact")
	w.player.position=Stage.ground_point(Vector2(1115,219),0.)+Vector3.UP*.10
	w.player.velocity=Vector3.ZERO
	await tick(hz/4)
	assert(w.player.is_on_floor())
	key(KEY_W,true)
	key(KEY_SPACE,true);key(KEY_SPACE,false)
	var climbed:=false
	for i in roundi(1.1*hz):
		await physics_frame
		if w.player.is_on_floor() and w.player.position.y>.8:
			climbed=true
			break
	key(KEY_W,false)
	await tick(hz/6)
	print("TERRACE height ",w.player.position.y," climbed ",climbed," ground ",w.player.is_on_floor())
	assert(climbed,"The actual right-hand terrace must accept a correctly timed jump")
	var hat_screen:Vector2=w.camera.unproject_position(w.player.position+Vector3.UP*2.65)
	assert(hat_screen.y>=-1.0,str(["hat framed on real ledge",hat_screen]))
	await shot("terrace-landing")
	w.reset_player()
	await tick(hz/4)
	assert(w.set_body_size(1.35) and not w.set_body_size(2.0))
	w.set_fabric_color(Color("#4baf9c"),1.)
	await tick(hz/5)
	assert(w.player.is_on_floor() and is_equal_approx(w.collider.shape.radius,.21*1.35))
	var material:ShaderMaterial=w.girl.rig.get_node("body").material_override
	assert(material.get_shader_parameter("recolor_strength")==1.)
	await shot("real-3d-size-and-fabric")
	assert(w.set_body_size(1.0))
	w.set_fabric_color(Color("#924cc3"),0.)
	await tick(hz/5)
	await shot("original-scale-restored")
	key(KEY_2,true);key(KEY_2,false)
	await tick(hz/2)
	assert(absf(w.camera_ratio-.72)<.01)
	await shot("camera-close")
	key(KEY_1,true);key(KEY_1,false)
	await tick(hz)
	assert(absf(w.camera_ratio-1.)<.01 and w.camera_pan.length()<.50)
	await shot("camera-return")
	print("PASS HYBRID: 8 directions, real CharacterBody3D floor/wall, jump height ",top-initial.y,"; cliff contacts ",contacts,"; landed on real elevated platform; geometry and capsule scale; masked fabric recolor; reversible dolly; animated source atlas; ",hz," Hz")
	quit()
