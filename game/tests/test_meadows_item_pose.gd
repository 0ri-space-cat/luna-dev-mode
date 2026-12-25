extends SceneTree
## Actual F6 drag/drop/selection path with native visual checkpoints.
const Scene = preload("res://scenes/meadows/interface_demo.tscn")
const Profile = preload("res://scripts/meadows/meadow_profile.gd")
var w: Node
var proof := OS.get_environment("MEADOWS_ITEM_POSE_CAPTURE")

func _initialize() -> void: call_deferred("_test")
func frames(n: int) -> void:
	for i in n: await physics_frame
	await process_frame
func move(p: Vector2,held := true) -> void:
	var e := InputEventMouseMotion.new()
	e.position = p
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	root.push_input(e,true)
func button(p: Vector2,down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.position = p
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	root.push_input(e,true)
func screen(p: Vector2) -> Vector2: return root.get_canvas_transform()*p
func capture(name: String) -> void:
	if proof.is_empty(): return
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func drag(source: Vector2,target: Vector2,hold := false) -> void:
	move(source,false)
	button(source,true)
	move(target)
	if hold:
		for i in 45: await process_frame
	else:
		for i in 12: await process_frame
	button(target,false)

func _test() -> void:
	root.size = Vector2i(1024,640) if "--qa-compact" in OS.get_cmdline_user_args() else Vector2i(1280,800)
	w = Scene.instantiate()
	root.add_child(w)
	current_scene = w
	await frames(8)
	w.actor.position = Vector2(594,465)
	w.actor.motion.reset_on_surface(w.actor.position,0.0)
	w._fox.position = Vector2(806,391)
	w._fox.motion.reset_on_surface(w._fox.position,0.0)
	assert(w._fox.set_parameter("behavior_mode","IDLE"))
	w.cam.position_smoothing_enabled = false
	await frames(5)
	var wand := Vector2(670,410)
	await drag(w.hud.tool_center(),screen(wand),true)
	assert(not w.projection.carried and w.projection.ground_position.distance_to(wand)<.3)
	assert(not w._wand_drop_motion.grounded and w._wand_drop_motion.vertical_speed<0.0)
	var release_angle: float = w._ground_wand.rotation
	var release_shadow: float = w._wand_contact.modulate.a
	assert(absf(release_angle-w._wand_pose.rest_angle)>.3)
	await capture("01-air")
	var saw_contact := false
	var saw_tip := false
	var contact_angle := INF
	var tip_speeds: Array[float] = []
	var clip_path := OS.get_environment("MEADOWS_ITEM_POSE_CLIP")
	for i in 100:
		await physics_frame
		var named := ""
		var current_angle: float = w._wand_pose.angle
		if not saw_contact:
			assert(absf(current_angle-release_angle)<.04,"no gravitational torque before the first true contact")
		if w._wand_drop_motion.landing_contact.is_finite() and not saw_contact:
			saw_contact=true
			contact_angle=current_angle
			named="02-contact-upright"
			assert(absf(contact_angle-release_angle)<.04)
		if saw_contact and not saw_tip and absf(current_angle-contact_angle)>.25:
			saw_tip=true
			named="03-tipping"
		if saw_contact and not saw_tip and absf(w._wand_pose.angular_velocity)>.05:
			tip_speeds.append(absf(w._wand_pose.angular_velocity))
		if not clip_path.is_empty() or (not proof.is_empty() and not named.is_empty()):
			await RenderingServer.frame_post_draw
			var rendered := root.get_texture().get_image()
			if not clip_path.is_empty():
				assert(rendered.save_png(clip_path.path_join("%04d.png"%i))==OK)
			if not proof.is_empty() and not named.is_empty():
				assert(rendered.save_png(proof.path_join(named+".png"))==OK)
	assert(saw_contact and saw_tip and w._wand_drop_motion.grounded)
	print("POST CONTACT SPEED SAMPLES: ",tip_speeds)
	assert(tip_speeds.size()>2 and tip_speeds.back()>tip_speeds.front()*1.5,"heavy crown must accelerate after contact")
	assert(is_equal_approx(w._ground_wand.rotation,.72) and not w._wand_pose.active)
	assert(w._wand_contact.visible and w._wand_contact.modulate.a>release_shadow)
	assert(w._wand_contact.position.distance_to(wand)<10.0)
	assert(w._ground_wand.texture==w.WAND_GROUND_ART and w.WAND_GROUND_ART.get_size()==Vector2(424,512))
	assert(is_equal_approx(w._ground_wand.scale.y*512.0,68.0))
	await capture("04-rest")
	# Pocket food and a bottle have their own stable authored resting pose but
	# use the same angular component and genuine elevation/drop.
	w.hud.bag_open = true
	var food := Vector2(512,424)
	var potion := Vector2(666,508)
	await drag(w.hud.slot_visual_rect(1).get_center(),screen(food))
	var donut: Node = w.entities.get_entity("DONUT")
	assert(not donut.stowed and donut.position.distance_to(food)<.3)
	var round_pose = donut.get_meta(&"loose_pose")
	var max_spin := 0.0
	for i in 45:
		await physics_frame
		max_spin = maxf(max_spin,absf(round_pose.angle))
	assert(donut.motion.grounded and max_spin<.55 and absf(round_pose.angle)<.02)
	await drag(w.hud.slot_visual_rect(0).get_center(),screen(potion))
	var drink: Node = w.entities.get_entity("HEALTH_POTION")
	assert(not drink.stowed and drink.position.distance_to(potion)<.3)
	await frames(60)
	assert(drink.motion.grounded and absf(drink.get_meta(&"loose_pose").angle)<.02)
	w.hud.bag_open = false
	await capture("05-rest-items")
	# Saving/restoring preserves physical feet and recovers the same settled
	# art, not a new floating sticker. Explicitly confirm display and source.
	var data: Dictionary = JSON.parse_string(JSON.stringify(Profile.make(w)))
	var fresh: Node = Scene.instantiate()
	root.add_child(fresh)
	assert(fresh.restore_meadow_profile(data))
	assert(fresh.projection.ground_position==w.projection.ground_position)
	assert(fresh._ground_wand.texture==w._ground_wand.texture and fresh._ground_wand.rotation==w._ground_wand.rotation)
	assert(fresh._wand_contact.scale==w._wand_contact.scale)
	fresh.free()
	# Reach remains a physical rule; selecting a larger rotated sprite does
	# not move the anchor. Return to the slot using a real mouse drag.
	w.actor.position=wand+Vector2(-45,0)
	w.actor.motion.reset_on_surface(w.actor.position,0.0)
	await frames(5)
	var grab:Vector2=w._ground_wand.get_global_transform_with_canvas().origin
	await drag(grab,w.hud.tool_center())
	assert(w.projection.carried and not w._ground_wand.visible)
	print("MEADOWS ITEM POSE OK: real drag, angular fall/contact/rest, stable round food, bottle, exact master+scale, save/restore, pickup; viewport=",root.size)
	quit()
