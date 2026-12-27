extends SceneTree
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Lake=preload("res://scripts/meadows/meadow_lake_geometry.gd")
const Sockets=preload("res://scripts/meadows/meadow_ability_sockets.gd")
var world:Node
var fps:=60
func _initialize()->void:call_deferred("_test")
func frames(seconds:float)->void:
	for i in ceili(seconds*fps):await physics_frame
	await process_frame
func key(code:Key)->void:
	for down:bool in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=code
		e.physical_keycode=code
		e.pressed=down
		world._input(e)
func move(point:Vector2)->void:
	world.actor.position=point
	world.actor.motion.reset_on_surface(point,0.)
	world.actor.velocity=Vector2.ZERO
	world.actor._impulse_velocity=Vector2.ZERO
	world.actor._sync_projection()
	world.cam.position_smoothing_enabled=false
	world._update_camera()
	world.cam.force_update_scroll()

func aim(body:Node)->Vector2:
	var sprite:Sprite2D=world._visual_for_target(body.entity_id)
	return sprite.get_global_transform_with_canvas()*Sockets.visible_bounds(sprite).get_center()

func reset_body(body:Node,point:Vector2)->void:
	body.position=point
	body.motion.reset_on_surface(point,0.)
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body._sync_projection()


func button(at:Vector2,down:bool)->void:
	var e:=InputEventMouseButton.new()
	e.position=at
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=down
	world._input(e)

func pointer(point:Vector2)->Vector2:
	return world.get_viewport().get_canvas_transform()*world.layer.to_global(point)

func drag(point:Vector2)->void:
	var e:=InputEventMouseMotion.new()
	e.position=pointer(point)
	e.button_mask=MOUSE_BUTTON_MASK_LEFT
	world._input(e)

func _test()->void:
	fps=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=fps
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	world=Entry.instantiate()
	world.profile_path="user://pull_hold_%d_%d.json"%[fps,root.size.x]
	root.add_child(world)
	current_scene=world
	await frames(.2)
	world.world_clock.set_mode("NORMAL")
	var actor=world.actor
	var u=world.utility_artifacts
	var fox=world._fox
	assert(fox.set_parameter("ai_enabled",false) and fox.set_parameter("control_source","NONE"))
	assert(fox.set_parameter("mass",.5))
	assert(world.hud.activate_tool("gravity-gun"))
	world.hud.bag_open=false
	var origin:=Vector2(590,444)
	move(origin)
	reset_body(fox,origin+Vector2(100,0))
	await frames(.12)
	button(aim(fox),true)
	assert(u.pull_held() and u._pull_body==fox)
	assert(not world._profile_quiet() and not world.save_meadow_profile())
	drag(origin+Vector2(52,0))
	await frames(1.15)
	print("held ",fox.position," z ",fox.motion.elevation," actor ",actor.position," active ",u.pull_held())
	assert(u.pull_held() and fox.motion.elevation>18 and fox.motion.elevation<45)
	assert(fox.position.distance_to(origin+Vector2(52,0))<14)
	# Drag the actual body around Luna without replacing it or warping.
	drag(origin+Vector2(0,82))
	await frames(1.25)
	assert(u.pull_held() and fox.position.distance_to(origin+Vector2(0,82))<16)
	var before:Vector2=actor.position
	world.set_test_input(Vector2.UP)
	await frames(.4)
	world.set_test_input(Vector2.ZERO)
	assert(actor.position.y<before.y-12 and u.pull_held())
	button(pointer(origin+Vector2(0,82)),false)
	assert(not u.pull_held())
	await frames(.8)
	assert(fox.motion.grounded and world.entities.get_entity(fox.entity_id)==fox)
	assert(world._profile_quiet())
	# Release on tool change, pause and closed eyes. Zero-time cannot
	# queue a later impulse, and direct restore cannot inherit a lease.
	move(origin)
	reset_body(fox,origin+Vector2(100,0))
	await frames(.25)
	button(aim(fox),true)
	assert(u.pull_held())
	assert(world.hud.activate_tool("wand"))
	await frames(.1)
	assert(not u.pull_held())
	button(aim(fox),false)
	assert(world.hud.activate_tool("gravity-gun"))
	await frames(.4)
	reset_body(fox,origin+Vector2(100,0))
	button(aim(fox),true)
	assert(u.pull_held())
	world.observer.luna_eyes_open=false
	await frames(.1)
	assert(not u.pull_held())
	world.observer.luna_eyes_open=true
	await frames(.4)
	reset_body(fox,origin+Vector2(100,0))
	button(aim(fox),true)
	assert(u.pull_held())
	# A modal map can consume normal pointer input; release still wins.
	key(KEY_M)
	await frames(.1)
	assert(world.hud.map_large and not u.pull_held())
	button(aim(fox),false)
	key(KEY_M)
	await frames(.4)
	assert(not world.hud.map_large and not u.pull_held())
	reset_body(fox,origin+Vector2(100,0))
	button(aim(fox),true)
	assert(u.pull_held())
	assert(world.world_clock.set_pace_scale(0.))
	await frames(.1)
	assert(not u.pull_held())
	assert(world.world_clock.set_pace_scale(1.))
	await frames(.4)
	# Actual wall inserted during the hold makes the lease end.
	move(origin)
	reset_body(fox,origin+Vector2(100,0))
	button(aim(fox),true)
	assert(u.pull_held())
	world._walls.append({"bounds":Rect2(635,410,10,70),"height":200.0,"layer":1})
	await frames(.1)
	assert(not u.pull_held())
	world._walls.pop_back()
	await frames(.4)
	# Heavy target remains a real anchor. Held pull continues after
	# the first impulse, moves Luna, stops near the anchor, then releases.
	move(origin)
	reset_body(fox,origin+Vector2(165,0))
	assert(fox.set_parameter("mass",6.))
	await frames(.1)
	var anchor:Vector2=fox.position
	button(aim(fox),true)
	assert(u.pull_held() and u._pull_reverse)
	await frames(.9)
	print("reverse ",actor.position," anchor ",anchor," hold ",u.pull_held())
	assert(actor.position.x>origin.x+80 and actor.position.x<anchor.x)
	assert(fox.position.distance_to(anchor)<2)
	button(aim(fox),false)
	assert(not u.pull_held())
	await frames(.8)
	assert(actor.motion.grounded)
	# Real gate leads to the other loaded screen. Carry a loose prop
	# on the cave bank and place it without losing its inventory identity.
	move(Lake.MEADOW_GATE-Vector2(45,0))
	key(KEY_E)
	await frames(.25)
	assert(actor.location_id==Lake.ID)
	var cave_origin:=Vector2(2600,630)
	move(cave_origin)
	await frames(.1)
	var donut=world.entities.get_entity("DONUT")
	world.hud.bag_open=true
	var slot:int=world.hud.items.find("DONUT")
	assert(slot>=0)
	button(world.hud.screen(world.hud.slot_rect(slot).get_center()),true)
	button(pointer(cave_origin+Vector2(85,0)),false)
	world.hud.bag_open=false
	await frames(1.)
	assert(not donut.stowed and donut.location_id==Lake.ID and donut.motion.grounded)
	button(aim(donut),true)
	assert(u.pull_held() and u._pull_body==donut and not u._pull_reverse)
	drag(cave_origin+Vector2(0,55))
	await frames(1.4)
	assert(u.pull_held() and donut.motion.elevation>18 and donut.position.distance_to(cave_origin+Vector2(0,55))<16)
	button(pointer(cave_origin+Vector2(0,55)),false)
	await frames(2.0)
	print("released donut ",donut.position," z ",donut.motion.elevation," loc ",donut.location_id," same ",world.entities.get_entity("DONUT")==donut)
	assert(donut.motion.grounded and donut.location_id==Lake.ID and world.entities.get_entity("DONUT")==donut)
	assert(world.save_meadow_profile())
	var saved:Dictionary=Profile.make(world)
	var restored=Entry.instantiate()
	root.add_child(restored)
	assert(restored.restore_meadow_profile(saved))
	assert(not restored.utility_artifacts.pull_held())
	restored.queue_free()
	world.queue_free()
	await process_frame
	print("MEADOWS PULL HOLD OK: physical spring carry, walking, release, valid anchors, cancellation, save")
	quit(0)
