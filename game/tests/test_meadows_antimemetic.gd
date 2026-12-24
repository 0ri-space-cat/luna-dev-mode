extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
const Ecology = preload("res://scripts/meadows/meadow_antimemetic.gd")
const Perception = preload("res://scripts/runtime2d/antimemetic_perception_2d.gd")
const Profile = preload("res://scripts/meadows/meadow_profile.gd")
var world: Node

func _initialize() -> void: call_deferred("_test")
func frames(count: int) -> void:
	for i in count: await physics_frame
	await process_frame
func move(body: Node, point: Vector2) -> void:
	body.position=point
	body.motion.reset_on_surface(point,0.0)
func key(code: Key) -> void:
	for down: bool in [true,false]:
		var event := InputEventKey.new()
		event.keycode=code
		event.physical_keycode=code
		event.pressed=down
		world._input(event)
func capture(label: String) -> void:
	var dir := OS.get_environment("MEADOWS_AM_PROOF")
	if dir.is_empty(): return
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(dir.path_join(label+".png"))==OK)

func _test() -> void:
	root.size=Vector2i(1024,640) if "--qa-compact" in OS.get_cmdline_user_args() else Vector2i(1280,800)
	world=Entry.instantiate()
	root.add_child(world)
	await frames(5)
	var u=world.utility_artifacts
	var e=world.entities.get_entity(Ecology.EMOT)
	var s=world.entities.get_entity(Ecology.MONOLITH)
	assert(is_instance_valid(e) and is_instance_valid(s))
	assert(e.get_parameter("alive") and not e.visible and not s.visible)
	assert(world._body_contacts._eligible(e) and world._body_contacts._eligible(s))
	# Existing bodies, even when no observer sees them.
	var before: Vector2=e.position
	await frames(70)
	print("emot moved invisible: ", before.distance_to(e.position))
	assert(before.distance_to(e.position)>1.0)
	move(world.actor,Vector2(945,402))
	move(e,Vector2(1005,382))
	e.set_parameter("behavior_mode","IDLE")
	world.cam.position_smoothing_enabled=false
	world.moon.direction=&"east"
	assert(world.hud.activate_tool("lantern"))
	await frames(5)
	assert(not e.visible and not s.visible)
	await capture("01-hidden")
	key(KEY_Q)
	await frames(5)
	assert(e.visible and s.visible and u.lantern_on)
	assert(u._encountered.has("emot"))
	await capture("02-revealed")
	key(KEY_V)
	await frames(5)
	assert(not world.observer.luna_eyes_open and not e.visible and not s.visible)
	await capture("03-eyes")
	key(KEY_V)
	await frames(5)
	assert(e.visible and s.visible)
	# Geometry blocks the channel. The entity and its position are stable.
	world._walls.append({"bounds":Rect2(970,355,16,75),"height":250.0,"layer":1})
	await frames(4)
	assert(not e.visible)
	world._walls.pop_back()
	await frames(4)
	assert(e.visible)
	key(KEY_Q)
	await frames(5)
	assert(not e.visible and not s.visible and u._encountered.has("emot"))
	assert(not world._hack_body_visible(e))
	# Actual collision against an invisible, fixed monolith.
	move(world.actor,s.position+Vector2(-55,0))
	world.set_test_input(Vector2.RIGHT)
	await frames(40)
	world.set_test_input(Vector2.ZERO)
	print("collision gap ",world.actor.position.distance_to(s.position)," stone ",s.position)
	assert(world.actor.position.x<s.position.x and world.actor.position.distance_to(s.position)>=world.actor.foot_radius()+s.foot_radius()-1.0)
	# The real Prism is not a substitute for the Lantern.
	assert(world.hud.activate_tool("prism"))
	await frames(5)
	assert(not e.visible and not s.visible)
	# Beyond the real wand field only raw physical footprints are represented.
	assert(world.projection.drop_at(Vector2(240,440),world.LevelID))
	await frames(24)
	assert(world._underside_view.phase>.9)
	assert(world._underside_view._hidden_footprints.has(Ecology.EMOT))
	assert(world._underside_view._hidden_footprints.has(Ecology.MONOLITH))
	assert(not world._underside_view._figures.has(Ecology.EMOT))
	assert(not world._underside_view._figures.has(Ecology.MONOLITH))
	assert(world.projection.pick_up_from(Vector2(240,440),36.0,world.LevelID))
	await frames(5)
	# Shared pursuit state does not confuse the eye toggle with perception.
	var mind := Perception.DinosaurAttention.new()
	mind.sample(Perception.perceived(true,false,true,100,true),world.actor.position)
	assert(not mind.pursuing)
	mind.sample(Perception.perceived(true,true,true,100,true),world.actor.position)
	assert(mind.pursuing)
	mind.sample(Perception.perceived(false,true,true,100,true),world.actor.position)
	assert(not mind.pursuing and not mind.last_known.is_finite())
	# Permanent ecology plus learned observation are restored, without duplication.
	var data: Dictionary=JSON.parse_string(JSON.stringify(Profile.make(world),"",true,true))
	# Existing saves that predate the ecology can safely add the two residents.
	var legacy: Dictionary=data.duplicate(true)
	legacy.world.entities=legacy.world.entities.filter(func(row):return row.id not in [Ecology.EMOT,Ecology.MONOLITH])
	legacy.encounters.erase("emot")
	var older=Entry.instantiate()
	root.add_child(older)
	assert(older.restore_meadow_profile(legacy))
	assert(is_instance_valid(older.entities.get_entity(Ecology.EMOT)))
	assert(is_instance_valid(older.entities.get_entity(Ecology.MONOLITH)))
	older.queue_free()
	var restored=Entry.instantiate()
	root.add_child(restored)
	assert(restored.restore_meadow_profile(data))
	assert(restored.utility_artifacts._encountered.has("emot"))
	assert(is_instance_valid(restored.entities.get_entity(Ecology.EMOT)))
	assert(is_instance_valid(restored.entities.get_entity(Ecology.MONOLITH)))
	restored.queue_free()
	world.queue_free()
	await process_frame
	print("MEADOWS ANTIMEMETIC OK")
	quit(0)
