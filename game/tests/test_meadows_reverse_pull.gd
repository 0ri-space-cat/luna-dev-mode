extends SceneTree
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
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
func click(at:Vector2)->void:
	for down:bool in [true,false]:
		var e:=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT
		e.position=at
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

func hack(threshold:float)->void:
	assert(world.hud.activate_tool("wand"))
	assert(world._place_showcase_tool("gravity-gun",world.actor.position+Vector2(65,0),0.))
	await frames(1.)
	var icon:Sprite2D=world._showcase_ground["gravity-gun"].icon
	var at:=icon.get_global_transform_with_canvas()*icon.get_rect().get_center()
	assert(world._showcase_tool_at(at)=="gravity-gun")
	for rights in ["ORDINARY","PLAYFUL"]:
		assert(world.access.set_wand_mode(rights))
		_aim_action(at,KEY_Z)
		assert(world._target.is_empty() and not world.editor.visible)
	assert(world.access.set_wand_mode("DEVELOPER"))
	_aim_action(at,KEY_Z)
	assert(world._target=="GRAVITY_GUN" and world.editor.visible and world.pause_world.mode=="editor")
	assert(world.editor.controls.keys()==["REVERSE_PULL_THRESHOLD"])
	assert(not world.commit_target("GRAVITY_GUN",{"REVERSE_PULL_THRESHOLD":-1.}) and world.editor.visible)
	assert(not world.commit_target("GRAVITY_GUN",{"REVERSE_PULL_THRESHOLD":11.}))
	var slider:HSlider=world.editor.controls.REVERSE_PULL_THRESHOLD
	slider.value=threshold
	world.editor.submitted.emit("GRAVITY_GUN",world.editor.pending.duplicate())
	assert(world._target.is_empty() and is_equal_approx(world.utility_artifacts.reverse_pull_threshold,threshold))
	assert(world._pick_showcase_tool("gravity-gun"))

func aim(body:Node)->Vector2:
	var sprite:Sprite2D=world._visual_for_target(body.entity_id)
	return sprite.get_global_transform_with_canvas()*Sockets.visible_bounds(sprite).get_center()

func reset_body(body:Node,point:Vector2)->void:
	body.position=point
	body.motion.reset_on_surface(point,0.)
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body._sync_projection()

func _test()->void:
	fps=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=fps
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	world=Entry.instantiate()
	world.profile_path="user://pull_%d_%d.json"%[fps,root.size.x]
	root.add_child(world)
	current_scene=world
	await frames(.2)
	world.world_clock.set_mode("NORMAL")
	var u=world.utility_artifacts
	var actor=world.actor
	assert(u.reverse_pull_threshold==3.)
	move(Vector2(590,444))
	await hack(0.)
	var fox=world._fox
	assert(fox.set_parameter("ai_enabled",false) and fox.set_parameter("control_source","NONE"))
	var origin:=Vector2(590,444)
	var dest:=Vector2(690,444)
	move(origin)
	reset_body(fox,dest)
	assert(fox.set_parameter("mass",.5))
	world.hud.bag_open=false
	await frames(.08)
	var at:=aim(fox)
	assert(world.hud.hit(at).is_empty() and u._pull_target(at,actor)==fox)
	_pull(at)
	assert(u._pull_cooldown>0. and actor._impulse_velocity.x>0. and fox._impulse_velocity.length()<.01)
	await frames(.12)
	assert(actor.position.x>origin.x+4. and fox.position.distance_to(dest)<1.)
	await frames(.6)
	move(origin)
	reset_body(fox,Vector2(320,350))
	await hack(10.)
	move(origin)
	reset_body(fox,dest)
	assert(fox.set_parameter("mass",6.))
	await frames(.08)
	_pull(aim(fox))
	assert(u._pull_cooldown>0. and actor._impulse_velocity.length()<.01 and fox._impulse_velocity.x<0.)
	await frames(.12)
	assert(fox.position.x<dest.x-4. and actor.position.distance_to(origin)<1.)
	await frames(.6)
	# Same object, same target, but true relative mass and the ordinary threshold.
	move(origin)
	reset_body(fox,Vector2(320,350))
	await hack(3.)
	move(origin)
	reset_body(fox,dest)
	await frames(.08)
	_pull(aim(fox))
	assert(actor._impulse_velocity.x>0. and fox._impulse_velocity.length()<.01)
	await frames(.7)
	move(origin)
	reset_body(fox,dest)
	await frames(.08)
	assert(world.world_clock.set_pace_scale(0.))
	_pull(aim(fox))
	assert(u._pull_cooldown==0. and actor._impulse_velocity.length()<.01 and fox._impulse_velocity.length()<.01)
	assert(world.world_clock.set_pace_scale(1.))
	# Closed eyes, real wall and unreachable distance do not store any force.
	world._walls.append({"bounds":Rect2(635,410,10,70),"height":200.0,"layer":1})
	_pull(aim(fox))
	assert(u._pull_cooldown==0. and actor._impulse_velocity.length()<.01)
	world._walls.pop_back()
	world.observer.luna_eyes_open=false
	_pull(aim(fox))
	assert(u._pull_cooldown==0. and actor._impulse_velocity.length()<.01)
	world.observer.luna_eyes_open=true
	reset_body(fox,Vector2(820,444))
	await frames(.08)
	_pull(aim(fox))
	assert(u._pull_cooldown==0. and actor._impulse_velocity.length()<.01)
	# Save/load threshold on the unique grounded tool, never a new item.
	move(origin)
	reset_body(fox,Vector2(320,350))
	await hack(2.5)
	assert(world.save_meadow_profile())
	var saved:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(world),"",true,true))
	assert(saved.reverse_pull_threshold==2.5)
	var restored=Entry.instantiate()
	root.add_child(restored)
	assert(restored.restore_meadow_profile(saved) and restored.utility_artifacts.reverse_pull_threshold==2.5)
	var old:Dictionary=saved.duplicate(true)
	old.erase("reverse_pull_threshold")
	assert(restored.restore_meadow_profile(old) and restored.utility_artifacts.reverse_pull_threshold==3.)
	for invalid in [-.01,10.01,"3",true]:
		var malformed=saved.duplicate(true)
		malformed.reverse_pull_threshold=invalid
		assert(not Profile.valid_envelope(malformed))
	restored.queue_free()
	world.queue_free()
	await process_frame
	print("MEADOWS REVERSE PULL OK: physical wand editor, live fox, relative threshold, zero time, profile")
	quit(0)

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

func _pull(at:Vector2)->void:
	_aim_action(at,KEY_F)
	if world.utility_artifacts.pull_held():_aim_action(at,KEY_F)
