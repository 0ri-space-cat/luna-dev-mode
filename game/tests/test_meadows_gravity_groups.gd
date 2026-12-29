extends SceneTree
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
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
func click(at:Vector2)->void:
	for down:bool in [true,false]:
		var e:=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT
		e.position=at
		e.pressed=down
		world._input(e)
func reset_body(body:Node,point:Vector2,height:=0.0)->void:
	body.position=point
	body.motion.reset_on_surface(point,height)
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body._sync_projection()
func hack(luna:bool,creatures:bool,objects:bool)->void:
	assert(world.hud.activate_tool("wand"))
	assert(world._place_showcase_tool("compass",world.actor.position+Vector2(65,0),0.))
	await frames(1.)
	var icon:Sprite2D=world._showcase_ground["compass"].icon
	var at:=icon.get_global_transform_with_canvas()*icon.get_rect().get_center()
	assert(world._showcase_tool_at(at)=="compass")
	for rights in ["ORDINARY","PLAYFUL"]:
		assert(world.access.set_wand_mode(rights))
		_aim_action(at,KEY_Z)
		assert(world._target.is_empty() and not world.editor.visible)
	assert(world.access.set_wand_mode("DEVELOPER"))
	_aim_action(at,KEY_Z)
	assert(world._target=="GRAVITY_COMPASS" and world.editor.visible and world.pause_world.mode=="editor")
	assert(world.editor.controls.keys()==["AFFECTS_LUNA","AFFECTS_CREATURES","AFFECTS_OBJECTS"])
	var before:Dictionary=world.utility_artifacts.gravity_groups.duplicate()
	assert(not world.commit_target("GRAVITY_COMPASS",{"AFFECTS_LUNA":not before.AFFECTS_LUNA,"AFFECTS_CREATURES":"false"}))
	assert(world.utility_artifacts.gravity_groups==before and world.editor.visible)
	for field in {"AFFECTS_LUNA":luna,"AFFECTS_CREATURES":creatures,"AFFECTS_OBJECTS":objects}:
		var sw:CheckButton=world.editor.controls[field]
		sw.button_pressed={"AFFECTS_LUNA":luna,"AFFECTS_CREATURES":creatures,"AFFECTS_OBJECTS":objects}[field]
	world.editor.submitted.emit("GRAVITY_COMPASS",world.editor.pending.duplicate())
	assert(world._target.is_empty() and world._pick_showcase_tool("compass"))
func _test()->void:
	fps=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=fps
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	world=Entry.instantiate()
	world.profile_path="user://gravity_groups_%d_%d.json"%[fps,root.size.x]
	root.add_child(world)
	current_scene=world
	await frames(.2)
	world.world_clock.set_mode("NORMAL")
	var u=world.utility_artifacts
	var actor=world.actor
	var fox=world._fox
	assert(fox.set_parameter("ai_enabled",false) and fox.set_parameter("control_source","NONE"))
	reset_body(actor,Vector2(590,444))
	reset_body(fox,Vector2(390,350))
	world.cam.position_smoothing_enabled=false
	world._update_camera()
	world.cam.force_update_scroll()
	await hack(false,false,true)
	assert(world.hud.activate_tool("compass"))
	key(KEY_E)
	key(KEY_E)
	await frames(.1)
	assert(u.gravity_index==2 and actor.world_gravity_multiplier==1. and fox.world_gravity_multiplier==1.)
	var donut=world.create_meadow_consumable("GRAVITY_TEST_DONUT","DONUT",Vector2(700,444),0.)
	assert(is_instance_valid(donut))
	await frames(.1)
	assert(donut.world_gravity_multiplier==.25)
	# Actual airborne fall: same starting height and zero vertical velocity.
	reset_body(fox,Vector2(680,400),0.)
	reset_body(donut,Vector2(740,444),0.)
	for body in [fox,donut]:
		body.motion.elevation=60.
		body.motion.vertical_speed=0.
		body.motion.grounded=false
	await frames(.2)
	assert(fox.motion.vertical_speed < donut.motion.vertical_speed-50.)
	assert(donut.motion.elevation > fox.motion.elevation+5.)
	await frames(1.5)
	# Loose tools use the same downward acceleration, including spring-drop
	# animation. It must be visibly different in the physical arc, not just a flag.
	assert(world._place_showcase_tool("gravity-gun",actor.position+Vector2(65,0),0.))
	var drop=world._showcase_ground["gravity-gun"].drop
	drop.reset_on_surface(actor.position+Vector2(65,0),0.)
	drop.elevation=60.
	drop.vertical_speed=0.
	drop.grounded=false
	await frames(.2)
	assert(drop.vertical_speed < -15. and drop.vertical_speed > -50.)
	await frames(1.5)
	assert(drop.grounded)
	assert(world._pick_showcase_tool("gravity-gun"))
	# Dropping the original removes its global influence. Same tool retains settings.
	assert(world._place_showcase_tool("compass",actor.position+Vector2(65,0),0.))
	await frames(1.)
	assert(donut.world_gravity_multiplier==1. and fox.world_gravity_multiplier==1.)
	assert(world._pick_showcase_tool("compass"))
	await frames(.1)
	assert(donut.world_gravity_multiplier==.25)
	reset_body(fox,Vector2(390,350))
	await hack(true,true,false)
	await frames(.1)
	assert(actor.world_gravity_multiplier==.25 and fox.world_gravity_multiplier==.25 and donut.world_gravity_multiplier==1.)
	# Multiple selected categories and all disabled are legal, not a world reset.
	await hack(false,false,false)
	await frames(.1)
	assert(actor.world_gravity_multiplier==1. and fox.world_gravity_multiplier==1. and donut.world_gravity_multiplier==1.)
	await hack(false,true,true)
	await frames(.1)
	assert(actor.world_gravity_multiplier==1. and fox.world_gravity_multiplier==.25 and donut.world_gravity_multiplier==.25)
	assert(world.save_meadow_profile())
	var saved:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(world),"",true,true))
	assert(saved.gravity==2 and saved.gravity_groups==u.gravity_groups)
	var restored=Entry.instantiate()
	root.add_child(restored)
	assert(restored.restore_meadow_profile(saved))
	assert(restored.utility_artifacts.gravity_groups==u.gravity_groups)
	var old:Dictionary=saved.duplicate(true)
	old.erase("gravity_groups")
	assert(restored.restore_meadow_profile(old) and restored.utility_artifacts.gravity_groups==u.GRAVITY_GROUPS)
	for invalid in [null,[],{"AFFECTS_LUNA":false},{"AFFECTS_LUNA":false,"AFFECTS_CREATURES":1,"AFFECTS_OBJECTS":true}]:
		var malformed=saved.duplicate(true)
		malformed.gravity_groups=invalid
		assert(not Profile.valid_envelope(malformed))
	restored.queue_free()
	world.queue_free()
	await process_frame
	print("MEADOWS GRAVITY GROUPS OK: real editor, atomic multi-selection, independent falling, removal, profile")
	quit()

func _aim_action(point:Vector2,code:Key)->void:
	var move:=InputEventMouseMotion.new()
	move.position=point
	root.push_input(move,true)
	for down in [true,false]:
		var key:=InputEventKey.new()
		key.keycode=code
		key.physical_keycode=code
		key.pressed=down
		root.push_input(key,true)
