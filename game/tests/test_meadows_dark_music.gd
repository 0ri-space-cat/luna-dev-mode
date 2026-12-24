extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
const Music = preload("res://scripts/runtime2d/flute_2d.gd")
const Light = preload("res://scripts/runtime2d/surface_illumination_2d.gd")
const KEYS := {"U":KEY_UP,"D":KEY_DOWN,"L":KEY_LEFT,"R":KEY_RIGHT}
var world: Node
var sign: Node2D

func _initialize() -> void: call_deferred("_test")

func frames(count:int) -> void:
	for i in count: await physics_frame
	await process_frame

func move(body: Node, point: Vector2) -> void:
	body.position = point
	body.motion.reset_on_surface(point, 0.0)

func key(code: Key, pressed: bool) -> void:
	var e := InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=pressed
	world._input(e)

func capture(label: String) -> void:
	var directory := OS.get_environment("MEADOWS_DARK_MUSIC_PROOF")
	if directory.is_empty(): return
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(directory.path_join(label+".png"))==OK)

func cover() -> float:
	var sum := 0.0
	for a: float in sign.ink_alpha: sum+=a
	return sum / maxf(1.0, sign.ink_alpha.size())

func _test() -> void:
	root.size=Vector2i(1024,640) if "--qa-compact" in OS.get_cmdline_user_args() else Vector2i(1280,800)
	world=Entry.instantiate()
	root.add_child(world)
	await frames(5)
	sign=world.get_node("DarkMusicInscriptions/RockFaceMelody")
	assert(sign.phrase==Music.PHRASES["M11"] and Music.resolve(sign.phrase)=="M11")
	var tools=world.utility_artifacts
	var bank=tools.module_bank
	var lamp=tools.reality_stamp.lamp
	var fox=world._fox
	var owner: String=world.actor.entity_id
	var token := "MEADOWS_LAMP_GLOW"
	world.cam.position_smoothing_enabled=false
	move(world.actor,Vector2(280,238))
	world.moon.direction=&"east"
	fox.set_parameter("ai_enabled",false)
	assert(bank.move_instance(owner,lamp.entity_id,token,true))
	assert(world.world_clock.set_time_of_day(800.0))
	await frames(22)
	assert(not sign.visible and cover()<.001)
	await capture("01-day")
	assert(world.hud.activate_tool("prism"))
	await frames(22)
	assert(not sign.visible, "Prism is not a second key to a musical sign.")
	assert(world.hud.activate_tool("wand"))
	assert(world.world_clock.set_time_of_day(30.0))
	await frames(22)
	print("night ink ",cover(), " actor ",world.actor.position, " sign ",sign.global_position)
	assert(cover()>.97)
	await capture("02-night")
	# A fixed lamp illuminates the same paint. Keep both proof frames at
	# exactly the same camera and player position.
	move(lamp,Vector2(350,250))
	assert(bank.move_instance(owner,lamp.entity_id,token,false))
	await frames(22)
	assert(tools.reality_stamp._lamp_light.enabled and cover()<.80)
	await capture("03a-lamp-lit")
	assert(bank.move_instance(owner,lamp.entity_id,token,true))
	await frames(22)
	assert(cover()>.97)
	await capture("03b-lamp-dark")
	# A real opaque obstruction prevents reading even if the place is dark.
	world._walls.append({"bounds":Rect2(305,210,15,65),"height":250.0,"layer":1})
	await frames(3)
	assert(not sign.visible)
	world._walls.pop_back()
	await frames(22)
	assert(cover()>.97)

	key(KEY_V,true)
	key(KEY_V,false)
	await frames(10)
	assert(not world.observer.luna_eyes_open and not sign.visible and cover()<.001)
	key(KEY_V,true)
	key(KEY_V,false)
	await frames(22)
	assert(cover()>.97)
	# A real movable tool obscures the sign locally, even though the night is unchanged.
	move(world.actor,Vector2(372,205))
	assert(world.hud.activate_tool("lantern"))
	world.moon.direction=&"east"
	key(KEY_Q,true)
	key(KEY_Q,false)
	await frames(22)
	print("lit ink ",cover(), " light ",tools.lantern_light.global_position, " alpha ",sign.ink_alpha)
	assert(tools.lantern_light.enabled and cover()<.80 and sign.ink_alpha[2]<.15)
	await capture("04-lantern")
	key(KEY_Q,true)
	key(KEY_Q,false)
	await frames(22)
	assert(not tools.lantern_light.enabled and cover()>.97)
	await capture("04b-rediscovered")
	# A second source (not the lantern tool flag) controls the same surface.
	move(world.actor,Vector2(515,280))
	move(lamp,Vector2(850,350))
	move(fox,Vector2(382,330))
	assert(fox.set_parameter("size",3.0))
	assert(bank.move_instance(owner,fox.entity_id,token,false))
	await frames(42)
	print("glow ",cover(), " fox ",fox.position," light ",fox.get_meta(&"meadow_world_glow").global_position)
	assert(cover()<.80)
	await capture("05-creature-glow")
	assert(bank.move_instance(owner,fox.entity_id,token,true))
	await frames(22)
	assert(cover()>.97)
	# Prove the shared sampler works independently of the clock, for a dark cave
	# at midday and the same exact radial light at a distant or disabled position.
	var local := PointLight2D.new()
	local.texture=tools.lantern_light.texture
	local.energy=.85
	world.add_child(local)
	local.position=sign.global_position
	var sources: Array[Node]=[local]
	assert(Light.sample(.12,sign.global_position,sources)>.7)
	assert(is_equal_approx(Light.sample(.12,sign.global_position+Vector2(500,0),sources),.12))
	local.enabled=false
	assert(is_equal_approx(Light.sample(.12,sign.global_position,sources),.12))
	local.queue_free()
	# The known phrase works through the unchanged Q + arrows input, in daylight,
	# with no knowledge flag and no requirement to hold the sign in view.
	assert(world.world_clock.set_time_of_day(800.0))
	assert(fox.set_parameter("size",1.0))
	move(world.actor,Vector2(590,444))
	move(fox,Vector2(690,444))
	await frames(30)
	assert(not sign.visible and world.hud.activate_tool("flute"))
	key(KEY_Q,true)
	for letter: String in sign.phrase:
		key(KEYS[letter],true)
		key(KEYS[letter],false)
	key(KEY_Q,false)
	await frames(3)
	assert(world.flute.last_melody=="M11" and fox.get_parameter("asleep"))
	world.queue_free()
	await process_frame
	var host=preload("res://scenes/meadows/meadow_session.tscn").instantiate()
	host.profile_path="user://dark-music-host-%s.json"%OS.get_process_id()
	root.add_child(host)
	await frames(12)
	var actual_world: Node=host.world
	var actual_sign: Node=actual_world.get_node("DarkMusicInscriptions/RockFaceMelody")
	move(actual_world.actor,Vector2(280,238))
	assert(actual_world.world_clock.set_time_of_day(30.0))
	await frames(22)
	assert(actual_sign.visible and actual_sign.phrase==Music.PHRASES["M11"])
	host.queue_free()
	await process_frame
	print("MEADOWS DARK MUSIC OK: real clock, existing M11, prism independent, eyes, lantern, transferable GLOW, local exposure")
	quit(0)
