extends SceneTree
# Real F5 gameplay scene: compare the sculpt variants on the identical
# entity, not two scene-specific props. Check live movement and tint.
const Meadow=preload("res://meadow.tscn")
var w:Node
var fox:RigidBody3D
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
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,720)
	out=OS.get_environment("LUNA_FOX_BODY_COMPARISON")
	w=Meadow.instantiate();root.add_child(w);current_scene=w
	await frames(hz/2)
	fox=w.gameplay.foxes.values()[0]
	fox.record.set_parameter("behavior_mode","IDLE")
	fox.record.set_parameter("ai_enabled",false)
	fox.linear_velocity=Vector3.ZERO
	fox.model.rotation.y=.35
	var rid:RID=fox.get_rid()
	var shape:RID=fox.collider.shape.get_rid()
	var id:String=fox.entity_id
	var before:Vector3=fox.global_position
	assert(fox.model.body_variant==2 and fox.model.face_variant==2)
	await shot("00-new-fox-luna")
	tap(KEY_F12);await frames(3)
	assert(fox.model.body_variant==0 and fox.model.face_variant==2)
	assert(fox.get_rid()==rid and fox.collider.shape.get_rid()==shape and fox.entity_id==id)
	assert(Vector2(fox.global_position.x-before.x,fox.global_position.z-before.z).length()<.02)
	await shot("01-old-fox-luna")
	tap(KEY_F12);await frames(3)
	assert(fox.model.body_variant==1 and fox.get_rid()==rid)
	await shot("01b-peach-fox-luna")
	tap(KEY_F12);await frames(3)
	assert(fox.model.body_variant==2 and fox.get_rid()==rid)
	# Exercise the actual live recolor path, then switch without losing it.
	fox.begin_recolor(Color("#85b7ef"),.66)
	await frames(ceili(.65*hz))
	var wave:float=fox.color_progress
	assert(wave>0. and wave<1.)
	tap(KEY_F12);await frames(3)
	assert(fox.model.body_variant==0 and fox.color_progress>wave and is_equal_approx(fox.remote_hue,.66))
	tap(KEY_F12);await frames(3)
	tap(KEY_F12);await frames(ceili(.9*hz))
	assert(fox.model.body_variant==2 and fox.color_progress>=1. and fox.paint_color==Color("#85b7ef"))
	await shot("02-new-fox-recolored")
	# The physical actor remains movable, and the same motion pose is used.
	fox.spell_contact(3,Vector3(1.,0.,-.25).normalized())
	await frames(ceili(.30*hz))
	assert(fox.global_position.distance_to(before)>.025)
	await shot("03-moving-new-fox")
	print("PASS live sculpt comparison, unchanged body/RID and shape, real recolor maintained and movement")
	quit()
