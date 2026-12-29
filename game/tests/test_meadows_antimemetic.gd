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
	assert(not world.hud.activate_tool("lantern"))
	assert(world.actor.get_parameter("see_invisible")==false)
	await frames(5)
	assert(not e.visible and not s.visible)
	# An ordinary physical lamp can illuminate without granting perception.
	var lamp: PointLight2D = u.reality_stamp._lamp_light
	var source: Dictionary = {"enabled":lamp.enabled,"position":lamp.position}
	lamp.enabled=true
	lamp.global_position=e.global_position
	u.antimemetic.present(0.0)
	assert(not e.visible and not s.visible)
	lamp.enabled=source.enabled
	lamp.position=source.position
	await capture("01-hidden")
	assert(u.antimemetic.awaken_sight_from_toffi())
	assert(not u.antimemetic.awaken_sight_from_toffi())
	await frames(5)
	assert(e.visible and s.visible and world.actor.get_parameter("see_invisible"))
	assert(world.hud.activate_tool("prism"))
	await frames(5)
	assert(e.visible and s.visible)
	assert(u._encountered.has("emot"))
	await capture("02-revealed")
	_eye_key(true)
	await frames(5)
	assert(not world.observer.luna_eyes_open and not e.visible and not s.visible)
	await capture("03-eyes")
	_eye_key(false)
	await frames(5)
	assert(e.visible and s.visible)
	# Range and geometry are independent of the ability.
	var near: Vector2=world.actor.position
	move(world.actor,Vector2(590,402))
	await frames(5)
	assert(not e.visible and not s.visible)
	move(world.actor,near)
	await frames(5)
	assert(e.visible and s.visible)
	assert(world.entities.get_entity(Ecology.EMOT)==e and world.entities.get_entity(Ecology.MONOLITH)==s)
	# Geometry blocks the channel. The entity and its position are stable.
	world._walls.append({"bounds":Rect2(970,355,16,75),"height":250.0,"layer":1})
	await frames(4)
	assert(not e.visible)
	world._walls.pop_back()
	await frames(4)
	assert(e.visible)
	assert(world.actor.set_parameter("see_invisible",false))
	assert(not u.antimemetic.awaken_sight_from_toffi())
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
	# The real Prism is not a substitute for innate sight.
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
	legacy.erase("see_invisible")
	legacy.erase("sight_awakened")
	legacy["lantern"]=true
	legacy.tool="lantern"
	legacy.favorites[7]="lantern"
	legacy.ground["lantern"]={"point":[400,400],"height":0}
	var older=Entry.instantiate()
	root.add_child(older)
	assert(older.restore_meadow_profile(legacy))
	assert(is_instance_valid(older.entities.get_entity(Ecology.EMOT)))
	assert(is_instance_valid(older.entities.get_entity(Ecology.MONOLITH)))
	assert(older.actor.get_parameter("see_invisible") and older.utility_artifacts.antimemetic.sight_awakened)
	assert(older.hud.active_tool()=="wand" and not older.hud.favorites.has("lantern") and not older._showcase_ground.has("lantern"))
	older.queue_free()
	# A player who previously met an emot with the retired lamp turned off
	# must not lose their newly innate sight or be forced to know self-hack.
	legacy.lantern=false
	legacy.encounters["emot"]="Эмот"
	var known=Entry.instantiate()
	root.add_child(known)
	assert(known.restore_meadow_profile(legacy))
	assert(known.actor.get_parameter("see_invisible") and known.utility_artifacts.antimemetic.sight_awakened)
	known.queue_free()
	var restored=Entry.instantiate()
	root.add_child(restored)
	assert(restored.restore_meadow_profile(data))
	assert(restored.utility_artifacts._encountered.has("emot"))
	assert(restored.utility_artifacts.antimemetic.sight_awakened and not restored.actor.get_parameter("see_invisible"))
	assert(is_instance_valid(restored.entities.get_entity(Ecology.EMOT)))
	assert(is_instance_valid(restored.entities.get_entity(Ecology.MONOLITH)))
	restored.queue_free()
	world.queue_free()
	await process_frame
	print("MEADOWS ANTIMEMETIC OK")
	quit(0)

func _eye_key(down:bool)->void:
	var event:=InputEventKey.new()
	event.keycode=KEY_V
	event.physical_keycode=KEY_V
	event.pressed=down
	world._input(event)
