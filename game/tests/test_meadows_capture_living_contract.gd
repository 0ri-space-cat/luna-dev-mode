extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
const Store = preload("res://scripts/runtime2d/save_store_2d.gd")
const Ecology = preload("res://scripts/meadows/meadow_antimemetic.gd")
var w: Node
var path := "user://capture_living_contract_%d.json" % OS.get_process_id()
func _initialize() -> void: call_deferred("_test")
func frames(n: int) -> void:
	for i in n: await physics_frame
	await process_frame
func move(body: Node,p: Vector2) -> void:
	body.position=p
	body.motion.reset_on_surface(p,0)
	body._sync_projection()
func camera() -> void:
	w.cam.position_smoothing_enabled=false
	w._update_camera()
	w.cam.force_update_scroll()
func roundtrip(pet: Node) -> bool:
	var u=w.utility_artifacts
	var id: String=pet.entity_id
	var texture: Texture2D=w._visual_for_target(id).texture
	var modules: Dictionary=pet.record.get_component("ABILITY_SET")
	var hp: int=pet.get_parameter("health")
	var size: float=pet.body_size
	assert(w.hud.activate_tool("tamagotchi"))
	var aim: Vector2=w._hack_pick_rect(pet).get_center()
	assert(u.capsule.aim(aim)==pet)
	assert(u.capsule.use(aim))
	await frames(100)
	assert(u.capsule.occupied() and u.capsule.body==pet and pet.stowed)
	assert(w.save_meadow_profile(),"All capturable living kinds must write valid profiles")
	var trial=Entry.instantiate()
	trial.profile_path=path
	root.add_child(trial)
	assert(trial.restore_meadow_profile(Store.new().read_snapshot(path)))
	w.queue_free()
	await process_frame
	w=trial
	u=w.utility_artifacts
	pet=w.entities.get_entity(id)
	assert(u.capsule.occupied() and u.capsule.body==pet and pet.stowed)
	assert(pet.get_parameter("health")==hp and pet.body_size==size and pet.record.get_component("ABILITY_SET")==modules)
	assert(w._visual_for_target(id).texture==texture)
	assert(w.hud.activate_tool("tamagotchi-care"))
	assert(u.open_tamagotchi())
	var portrait: Texture2D=u.tama_shell._portrait.texture
	assert(u.tama_shell.visible and (portrait==texture or (portrait is AtlasTexture and portrait.atlas==texture)))
	u._tama_action("play")
	u._dismiss_tama()
	assert(w.hud.activate_tool("tamagotchi"))
	camera()
	await frames(3)
	var landing=Vector2.INF
	for v: Vector2 in [Vector2(75,0),Vector2(-75,0),Vector2(0,55),Vector2(0,-55),Vector2(-45,40)]:
		var candidate: Vector2=w.actor.position+v
		if u.capsule._safe(pet,candidate,0):
			landing=candidate
			break
	assert(landing.is_finite())
	var screen: Vector2=root.get_canvas_transform()*landing
	assert(u.capsule.use(screen))
	await frames(100)
	assert(not u.capsule.occupied() and not pet.stowed and w.entities.get_entity(id)==pet)
	assert(pet.get_parameter("health")==hp and pet.record.get_component("ABILITY_SET")==modules)
	assert(pet.position.distance_to(landing)<3.0 and pet.motion.grounded)
	return true
func _test() -> void:
	root.size=Vector2i(1024,640) if "--qa-compact" in OS.get_cmdline_user_args() else Vector2i(1280,800)
	w=Entry.instantiate()
	w.profile_path=path
	root.add_child(w)
	await frames(5)
	var u=w.utility_artifacts
	var e=w.entities.get_entity(Ecology.EMOT)
	move(w.actor,Vector2(945,402))
	move(e,Vector2(1005,382))
	e.set_parameter("behavior_mode","IDLE")
	assert(u.antimemetic.awaken_sight_from_toffi())
	camera()
	await frames(5)
	assert(await roundtrip(e))
	# Awaken a non-animal physical donor using the same actual wand editor;
	# it becomes a living object, not a fictional second capsule identity.
	u=w.utility_artifacts
	var lamp=u.reality_stamp.lamp
	move(w.actor,lamp.position+Vector2(65,0))
	camera()
	await frames(4)
	assert(w.hud.activate_tool("wand"))
	assert(w._open_ordinary_item(w._hack_pick_rect(lamp).get_center()))
	assert(w._target==lamp.entity_id)
	assert(w.commit_target(lamp.entity_id,{"alive":true,"behavior_mode":"IDLE"}))
	assert(lamp.record.has_role("CREATURE"))
	assert(await roundtrip(lamp))
	print("MEADOWS CAPTURE LIVING CONTRACT OK: emot and awakened lamp keep identity/art/modules across real capture, save, care, release")
	quit(0)
