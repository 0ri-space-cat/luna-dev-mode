extends SceneTree
# Same scene, same physics, alternate painting. Native screenshots verify
# registration and camera cropping before considering replacing the original.
const Meadow=preload("res://meadow.tscn")
var w:Node
var out:=""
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
	root.size=Vector2i(1280,720)
	out=OS.get_environment("LUNA_MEADOW_ART_REVIEW")
	Engine.physics_ticks_per_second=30
	w=Meadow.instantiate();root.add_child(w);current_scene=w
	await frames(24)
	var shapes:Array[RID]=[]
	for body:StaticBody3D in w.stage.collision_bodies:shapes.append(body.get_rid())
	assert(w.stage.art_variant==3 and w.stage.alternative_plate.visible and w.contact_shadow_renderer.physical_renderer.metrics.has("luna"))
	await shot("00-new-default")
	tap(KEY_F9);await frames(3)
	assert(w.stage.art_variant==0)
	await shot("00-original")
	tap(KEY_F9);await frames(15)
	assert(w.stage.adapted_art and w.stage.alternative_plate.visible and not w.stage.get_node("OriginalMeadow").visible)
	await shot("01-adapted")
	tap(KEY_F9);await frames(3)
	assert(w.stage.art_variant==2 and w.stage.alternative_plate.visible)
	await shot("01b-adapted-2")
	tap(KEY_F9);await frames(3)
	assert(w.stage.art_variant==3 and w.stage.alternative_plate.visible and w.contact_shadow_renderer.physical_renderer.metrics.has("luna"))
	await shot("01c-adapted-3")
	var base_face:int=w.gameplay.fox_face_variant
	var fox:RigidBody3D=w.gameplay.foxes.values()[0]
	var face_order:=[0,1,2,4,5]
	for i in face_order.size():
		tap(KEY_F11);await frames(2)
		assert(fox.model.face_variant==face_order[posmod(face_order.find(base_face)+i+1,face_order.size())])
		if fox.model.face_variant>0:await shot("01c-face-%d"%fox.model.face_variant)
	assert(fox.model.face_variant==base_face)
	# Automatic blink of the real physics-driven animal, no QA forcing.
	fox.record.set_parameter("behavior_mode","IDLE")
	fox.record.set_parameter("ai_enabled",false)
	var closed:=false
	var reopened:=false
	for i in 185:
		await physics_frame
		assert(fox.model.face_variant==2)
		if fox.model.blink_stage==5 and not closed:
			closed=true
			await shot("01e-blink-closed")
		if closed and fox.model.blink_stage==0:
			reopened=true
			await shot("01f-blink-open");break
	assert(closed and reopened)
	tap(KEY_F10);await frames(3)
	assert(not w.contact_shadows_enabled and not w.shadow.visible and not w.contact_shadow_renderer.physical_renderer.receiver_root.visible)
	await shot("01d-debug-no-contact-shadows")
	tap(KEY_F10);await frames(3)
	assert(w.contact_shadows_enabled and w.contact_shadow_renderer.physical_renderer.receiver_root.visible and w.contact_shadow_renderer.physical_renderer.metrics.keys().any(func(k):return k.begins_with("fauna:")))
	# Point selected independently for each accessible side of the art.
	for px:Vector2 in [Vector2(268,302),Vector2(1072,303),Vector2(546,175),Vector2(385,630)]:
		var p:Vector3=w.stage.ground_point(px)
		assert(w.stage.is_walkable(p))
		w.player.position=p+Vector3.UP*.08;w.player.velocity=Vector3.ZERO
		await frames(30)
		assert(w.player.is_on_floor())
		var half:Vector2=w.stage.VIEW*.5*w.camera_ratio
		assert(absf(w.camera_pan.x)<=w.stage.VIEW.x*.5-half.x+.1 and absf(w.camera_pan.y)<=w.stage.VIEW.y*.5-half.y+.1)
		await shot("02-edge-%d"%int(px.x))
	tap(KEY_F8);await frames(2)
	assert(w.stage.underlayer_visible and not w.stage.alternative_plate.visible)
	await shot("03-underlayer")
	tap(KEY_F8);await frames(2);assert(w.stage.alternative_plate.visible)
	tap(KEY_F9);await frames(2);assert(not w.stage.adapted_art and w.stage.get_node("OriginalMeadow").visible)
	for i in shapes.size():assert(shapes[i]==w.stage.collision_bodies[i].get_rid())
	print("PASS original and alternative art, real unchanged collision bodies, 4 camera edges, underside toggle")
	quit()
