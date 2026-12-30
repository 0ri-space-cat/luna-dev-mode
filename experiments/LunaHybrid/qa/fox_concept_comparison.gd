extends SceneTree
# Real F5 gameplay, both approved visual concepts beside the same Luna.
# Compare the actual 3D meshes, body ownership and recolor on each.
const Meadow=preload("res://meadow.tscn")
var w:Node
var a:RigidBody3D
var b:RigidBody3D
var out:=""
var hz:=60
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func tap(k:Key):
	var e:=InputEventKey.new();e.keycode=k;e.physical_keycode=k;e.pressed=true
	root.push_input(e,true);e=InputEventKey.new();e.keycode=k;e.physical_keycode=k;e.pressed=false;root.push_input(e,true)
func shot(name:String):
	if out.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(out)
	assert(root.get_texture().get_image().save_png(out.path_join(name+".png"))==OK)
func idle(fox:RigidBody3D):
	fox.record.set_parameter("behavior_mode","IDLE")
	fox.record.set_parameter("ai_enabled",false)
	fox.linear_velocity=Vector3.ZERO
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,720)
	out=OS.get_environment("LUNA_FOX_CONCEPT_QA")
	w=Meadow.instantiate();root.add_child(w);current_scene=w
	await frames(hz/2)
	a=w.gameplay.foxes.values()[0]
	assert(a.model.body_variant==3 and a.model.face_variant==2)
	idle(a)
	a.model.rotation.y=.72
	b=w.gameplay.spawn_fox(w.start_pos+Vector3(-1.12,0.,-1.10))
	assert(is_instance_valid(b))
	idle(b);b.set_body_style(4)
	b.model.rotation.y=.72
	await frames(5)
	assert(a.model.body_variant==3 and b.model.body_variant==4 and a.entity_id!=b.entity_id)
	var a_identity:=a.get_rid()
	var b_identity:=b.get_rid()
	var a_shape:RID=a.collider.shape.get_rid()
	var b_shape:RID=b.collider.shape.get_rid()
	await shot("00-both-in-game")
	tap(KEY_2);await frames(ceili(.65*hz))
	await shot("01-both-close")
	for i in 8:
		a.model.rotation.y=TAU*float(i)/8.
		b.model.rotation.y=TAU*float(i)/8.
		await frames(2)
		if i in [0,2,4,6]:await shot("02-both-view-%d"%i)
	a.model.rotation.y=.72;b.model.rotation.y=.72
	a.begin_recolor(Color("#85b7ef"),.66);b.begin_recolor(Color("#7bc690"),.33)
	await frames(ceili(1.35*hz))
	assert(a.color_progress>=1. and b.color_progress>=1. and a.paint_color==Color("#85b7ef") and b.paint_color==Color("#7bc690"))
	await shot("03-both-recolored")
	# The real 3D tool change remains on the original bodies.
	tap(KEY_F12);await frames(3)
	assert(a.model.body_variant==4 and b.model.body_variant==4 and a.get_rid()==a_identity and b.get_rid()==b_identity)
	assert(a.collider.shape.get_rid()==a_shape and b.collider.shape.get_rid()==b_shape)
	assert(a.paint_color==Color("#85b7ef") and b.paint_color==Color("#7bc690"))
	# Full cycle includes the previous three variants, though none is
	# selected as final concept. Same physical bodies throughout.
	for i in 4:
		tap(KEY_F12);await frames(3)
		assert(a.model.body_variant==i and b.model.body_variant==i)
	assert(a.model.body_variant==3 and a.get_rid()==a_identity and b.get_rid()==b_identity)
	# Keep one of each selected design, apply a finite real wind impulse
	# along the clear central meadow and measure displacement rather
	# than end velocity (which may already be stopped by friction).
	b.set_body_style(4)
	var before_a:Vector3=a.global_position
	var before_b:Vector3=b.global_position
	a.spell_contact(3,Vector3(0.,0.,-1.))
	b.spell_contact(3,Vector3(0.,0.,-1.))
	await frames(ceili(.30*hz))
	print("Concept movement ",a.global_position.distance_to(before_a)," ",b.global_position.distance_to(before_b))
	assert(a.global_position.distance_to(before_a)>.025 and b.global_position.distance_to(before_b)>.025)
	await shot("04-both-moving")
	print("PASS concepts 2/4: two actual entities, eight angles, live recolor, five-sculpt cycle, collision RID, physical movement")
	quit()
