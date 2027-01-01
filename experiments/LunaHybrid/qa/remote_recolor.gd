extends SceneTree
# Real F5 Remote interaction, original color controls and world-model pigment.
const Meadow=preload("res://meadow.tscn")
var w:Node
var g:Node
var ui:Node
var hz:=30
var proof:=""
var baseline:=false
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func click(p:Vector2):
	var m:=InputEventMouseMotion.new();m.position=p;root.push_input(m,true)
	for down in [true,false]:
		var e:=InputEventMouseButton.new();e.position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;root.push_input(e,true)
func shot(name:String):
	if proof.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame;await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(proof)
	assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func point(body:RigidBody3D)->Vector2:
	for f:float in [.60,.48,.35,.72,.24]:
		var p:Vector2=w.camera.unproject_position(body.global_position+Vector3.UP*body.collider.shape.height*f)
		if g.target_fox(p)==body and not ui.is_pointer_over_ui(p):return p
	return Vector2.INF
func check_mask(body:RigidBody3D,painted:Array[String],preserved:Array[String]):
	var seen:Dictionary={}
	for node:MeshInstance3D in body.model.find_children("*","MeshInstance3D",true,false):
		var expected:float=-1.
		for label in painted:
			if str(node.name).begins_with(label):expected=1.;seen[label]=true
		for label in preserved:
			if str(node.name).begins_with(label):expected=0.;seen[label]=true
		if expected<0.:continue
		var uv:PackedVector2Array=node.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
		assert(not uv.is_empty())
		for sample in uv:assert(is_equal_approx(sample.y,expected),str([node.name,sample.y,expected]))
	assert(seen.size()==painted.size()+preserved.size(),str(seen))
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,720)
	proof=OS.get_environment("LUNA_REMOTE_PROOF")
	baseline=OS.get_environment("LUNA_REMOTE_BASELINE")=="1"
	w=Meadow.instantiate();root.add_child(w);current_scene=w
	await frames(hz/2);g=w.gameplay;ui=g.hud
	var by_species:Dictionary={}
	for b in g.foxes.values():
		by_species[b.species]=b
		b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
	var axo:RigidBody3D=by_species["axolotl"]
	if not baseline:
		check_mask(axo,["Body","Belly","Head","Cheek","Stem","Petal","Frill","SoftPaw","Toe","Fin","TailMuscle"],["Button","Highlight","Smile"])
		assert(not is_instance_valid(axo.model.head.get_node_or_null("Chin")),"Axolotl must use one continuous oval")
		var mouth:MeshInstance3D=axo.model.head.get_node("Smile")
		for v:Vector3 in mouth.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			var radius:=Vector3(v.x/.295,v.y/.213,v.z/.231).length()
			assert(radius>1.0 and radius<1.025,"Smile must conform to one actual ellipsoid")
		check_mask(by_species["turtle"],["Head","SoftPaw","Tail"],["Shell","Rim","Belly","Cheek","Button","Highlight","Smile","Toe"])
	w.player.position=w.start_pos;w.player.velocity=Vector3.ZERO
	for b in by_species.values():
		if b!=axo:b.capture()
	axo.global_position=w.start_pos+Vector3(1.05,.08,-.9);axo.linear_velocity=Vector3.ZERO
	await frames(hz/3)
	axo.model.rotation.y=.62
	await shot("01-world-original")
	g.select_tool("remote");await frames(3)
	var p:=point(axo);assert(p.is_finite())
	click(p);await frames(3)
	assert(ui.remote.visible and ui.remote._paint_kind=="hybrid_axolotl")
	await shot("02-original-remote")
	var center:Vector2=ui.remote.hue_wheel.get_global_rect().get_center()
	var radius:float=minf(ui.remote.hue_wheel.size.x,ui.remote.hue_wheel.size.y)*.425
	click(center+Vector2.from_angle(-PI*.5+TAU*.66)*radius);await frames(3)
	assert(ui.remote._draft_hue>=0. and not ui.remote.submit.disabled)
	await shot("03-blue-preview")
	click(ui.remote.submit.get_global_rect().get_center());await frames(ceili(.52*hz))
	assert(not ui.remote.visible and axo.color_progress>0. and axo.color_progress<1.)
	await shot("04-color-wave")
	await frames(ceili(hz*1.25))
	assert(axo.color_progress>=1. and axo.paint_color!=axo.original_color)
	await shot("05-blue-world")
	p=point(axo);assert(p.is_finite());click(p);await frames(3)
	assert(ui.remote.visible and ui.remote.submit.disabled and ui.remote._draft_hue>=0.)
	var reset:Button=ui.remote.find_child("RestoreOriginalColor",true,false)
	assert(is_instance_valid(reset))
	click(reset.get_global_rect().get_center());await frames(3)
	assert(ui.remote._draft_hue<0. and not ui.remote.submit.disabled and ui.remote._sample.get_shader_parameter("enabled")==false)
	await shot("06-reset-preview")
	click(ui.remote.submit.get_global_rect().get_center());await frames(hz*2)
	assert(axo.color_progress>=1. and axo.paint_color.is_equal_approx(axo.original_color))
	assert(is_zero_approx(axo.model.last_strength) and axo.remote_hue<0.)
	await shot("07-reset-world")
	print("PASS real Remote pigment preview, apply, animated recolor and restore ",hz)
	quit()
