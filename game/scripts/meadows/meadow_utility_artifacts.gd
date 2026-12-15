extends Node
## Thin alpha adapters. Progress, secret reveals and time rewind remain separate.
const PullFX = preload("res://scripts/meadows/meadow_pull_fx.gd")
const Body = preload("res://scripts/skeleton/entity_body_2d.gd")
const MotionRewind = preload("res://scripts/meadows/meadow_motion_rewind.gd")
const Glass = preload("res://ui/meadows_slice/meadow_hourglass_panel.gd")
const Scanner = preload("res://ui/meadows_slice/meadow_scanner_panel.gd")
const Tama = preload("res://ui/meadows_slice/meadow_tamagotchi_shell.gd")
const Catalog = preload("res://ui/meadows_slice/meadow_ori_catalog_panel.gd")
const Studio = preload("res://ui/meadows_slice/meadow_tamagotchi_workshop.gd")
const Lab = preload("res://ui/meadows_slice/meadow_mia_lab_panel.gd")
const Recipes = preload("res://scripts/runtime2d/alchemy_recipes_2d.gd")
const Vial = preload("res://assets/meadows_slice/ui/inventory/items/potion.webp")
const Tools = preload("res://scripts/meadows/meadow_tool_showcase.gd")
const Icons = preload("res://scripts/meadows/yuki_icons.gd")
const DIRECTION_GRIPS := {
	&"east": Vector2(17,-100), &"south_east": Vector2(29,-95), &"south": Vector2(-20,-86),
	&"south_west": Vector2(-30,-97), &"west": Vector2(-17,-100),
	&"north_west": Vector2(-27,-103), &"north": Vector2(30,-100), &"north_east": Vector2(24,-103),
}

var view: Node
var clock_panel := Glass.new()
var scanner_panel := Scanner.new()
var tama_shell := Tama.new()
var catalog_panel := Catalog.new()
var lab_panel := Lab.new()
var tama_studio := Studio.new()
var lantern_on := false
var rewind_motion := MotionRewind.new()
var camera_locked := false
var camera_change := 0.0
var _pull_cooldown := 0.0
var lantern_sprite := Sprite2D.new()
var lantern_light := PointLight2D.new()
var _qa_preview := ""


func setup(owner: Node, overlay: CanvasLayer) -> void:
	view = owner
	overlay.add_child(clock_panel)
	overlay.add_child(scanner_panel)
	overlay.add_child(tama_shell)
	overlay.add_child(catalog_panel)
	overlay.add_child(lab_panel)
	overlay.add_child(tama_studio)
	tama_shell.edit_requested.connect(_open_tama_workshop)
	tama_studio.dismissed.connect(_leave_tama_workshop)
	catalog_panel.dismissed.connect(_close_preview)
	lab_panel.dismissed.connect(_close_preview)
	lab_panel.recipe_changed.connect(_preview_lab_recipe)
	clock_panel.pace_requested.connect(_pick_pace)
	view.world_clock.mode_changed.connect(clock_panel.set_pace)
	scanner_panel.canceled.connect(_close_preview)
	tama_shell.dismissed.connect(_close_preview)
	lantern_sprite.texture = Tools.visual("lantern")
	lantern_sprite.hide()
	lantern_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	view.moon.add_child(lantern_sprite)
	lantern_light.texture = _halo()
	lantern_light.color = Color("#d6f19b")
	lantern_light.energy = .55
	lantern_light.texture_scale = .83
	lantern_light.enabled = false
	lantern_sprite.add_child(lantern_light)
	var switches := OS.get_cmdline_user_args()
	if "--qa-scanner-ui" in switches:
		preview.call_deferred("scanner")
	elif "--qa-tamagotchi-ui" in switches:
		preview.call_deferred("tamagotchi")
	elif "--qa-catalog-ui" in switches:
		preview.call_deferred("catalog")
	elif "--qa-lab-ui" in switches:
		preview.call_deferred("lab")


func has_window() -> bool:
	return clock_panel.visible or not _qa_preview.is_empty()


func route(event: InputEvent) -> bool:
	if not has_window():
		return false
	if event is InputEventKey and event.pressed and not event.echo \
			and view._event_key(event) in [KEY_ESCAPE,KEY_ENTER,KEY_KP_ENTER]:
		if tama_studio.visible: _leave_tama_workshop()
		elif not _qa_preview.is_empty(): _close_preview()
		else: clock_panel.hide()
		view.get_viewport().set_input_as_handled()
	return true # UI still receives mouse input. No fall-through to spells, drag or TAB.


func open_hourglass() -> bool:
	if view.hud.active_tool() != "hourglass" or not view.tool_is_carried("hourglass") \
			or not view._can_use_scene_controls() or has_window():
		return false
	view.fire.cancel_windup()
	view.apply_player_input(Vector2.ZERO)
	clock_panel.present(view.world_clock.mode,view.hud.tool_center(),view.get_viewport_rect().size)
	return true


func _pick_pace(mode: String) -> void:
	if clock_panel.visible and view.hud.active_tool() == "hourglass" and view.tool_is_carried("hourglass"):
		view.world_clock.set_mode(mode)
	clock_panel.set_pace(view.world_clock.mode)


func resize() -> void:
	if clock_panel.visible:
		clock_panel.place_near(view.hud.tool_center(),view.get_viewport_rect().size)


func physics_tick(dt: float) -> void:
	_pull_cooldown = maxf(0.0,_pull_cooldown-dt)
	camera_change = maxf(0.0,camera_change-dt)
	if view.tool_is_carried("time-button"):
		rewind_motion.tick(view,dt)
	var pace: float = view.world_clock.scale()
	for id: String in view.entities.list_ids():
		var body := view.entities.get_entity(id) as SkeletonElevationBody2D
		if body != null:
			# Keep the player moving at normal speed while the environment changes pace.
			body.world_motion_scale = 1.0 if body == view.actor else pace


func toggle_camera() -> bool:
	if view.hud.active_tool() != "camera" or not view.tool_is_carried("camera") \
			or not view._can_use_scene_controls() or has_window():
		return false
	camera_locked = not camera_locked
	camera_change = .36
	if camera_locked:
		view.cam.position = view.cam.get_screen_center_position()
	else:
		view._update_camera()
	view.cam.reset_smoothing()
	return true


func return_camera() -> void:
	camera_locked = false
	camera_change = 0.0
	view._update_camera()
	view.cam.reset_smoothing()


func pull_item(screen: Vector2) -> bool:
	if view.hud.active_tool() != "gravity-gun" or not view.tool_is_carried("gravity-gun") \
			or not view._can_use_scene_controls() or has_window():
		return false
	if _pull_cooldown > 0.0 or not screen.is_finite() or not view.hud.hit(screen).is_empty():
		return true
	var body := view._body_at_screen(screen) as Body
	var actor := view.actor as Body
	if body == null or body.is_attached() or body.has_passenger() \
			or body.get_world_location_id() != actor.get_world_location_id():
		return true
	var delta := actor.position - body.position
	if delta.length() < actor.foot_radius()+body.foot_radius()+4.0 or delta.length() > 190.0 \
			or absf(body.motion.elevation - actor.motion.elevation) > 35.0:
		return true
	var start := Vector3(body.position.x,body.position.y,body.motion.elevation+10.0)
	var end := Vector3(actor.position.x,actor.position.y,actor.motion.elevation+26.0)
	if not Body.segment_clears_walls(start,end,view._walls):
		return true
	var mass := body._total_mass()
	var dir := delta.normalized()
	var pulled := actor.apply_impulse(-dir*145.0,18.0) if mass > 3.0 \
		else body.apply_impulse(dir*115.0*mass,20.0)
	if pulled:
		_pull_cooldown = .30
		var cue := PullFX.new()
		view.layer.add_child(cue)
		var item_point := body.global_position - Vector2(0,start.z)
		var hand_point := actor.global_position - Vector2(0,end.z)
		if mass > 3.0: cue.play_at(hand_point,item_point)
		else: cue.play_at(item_point,hand_point)
	return true


func press_time_button() -> bool:
	if view.hud.active_tool() != "time-button" or not view.tool_is_carried("time-button") \
			or not view._can_use_scene_controls() or has_window():
		return false
	rewind_motion.rewind(view)
	return true # Consume the press even when safe local history is not available.


func toggle_lantern() -> bool:
	if view.hud.active_tool() != "lantern" or not view.tool_is_carried("lantern") \
			or not view._can_use_scene_controls() or has_window():
		return false
	lantern_on = not lantern_on
	_sync_lantern()
	return true


func step() -> void:
	if clock_panel.visible and (view.hud.active_tool() != "hourglass" or not view.tool_is_carried("hourglass")):
		clock_panel.hide()
	_sync_lantern()


func _sync_lantern() -> void:
	var held: bool = view.hud.active_tool() == "lantern" and view.tool_is_carried("lantern") \
		and view._target.is_empty() and not view.actor.is_riding() and not view.actor.has_passenger()
	lantern_sprite.visible = held
	lantern_light.enabled = held and lantern_on
	if not held:
		return
	var ratio: float = view.actor.get_parameter("size")
	var grip: Vector2 = DIRECTION_GRIPS.get(view.moon.direction,Vector2(-30,-98))
	lantern_sprite.position = grip * ratio - Vector2(0,view.actor.motion.elevation)
	lantern_sprite.scale = Vector2.ONE * (25.0 * ratio / maxf(lantern_sprite.texture.get_width(),lantern_sprite.texture.get_height()))
	lantern_sprite.self_modulate = Color("#fff9ce") if lantern_on else Color("#bcac9a")
	# PointLight must not shrink with the art's pixel scale.
	lantern_light.scale = Vector2.ONE / lantern_sprite.scale.x


func _halo() -> GradientTexture2D:
	var falloff := Gradient.new()
	falloff.offsets = PackedFloat32Array([0.0,.42,1.0])
	falloff.colors = PackedColorArray([Color(1,1,1,.95),Color(1,1,1,.25),Color(1,1,1,0)])
	var texture := GradientTexture2D.new()
	texture.gradient = falloff
	texture.width = 176
	texture.height = 176
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(.5,.5)
	texture.fill_to = Vector2(1,.5)
	return texture


## These panels are visually reviewable without inventing abilities or a creature.
func preview(which: String) -> bool:
	if not view.developer_demo or which not in ["scanner","tamagotchi","catalog","lab"] or not view._can_use_scene_controls() or has_window():
		return false
	view.apply_player_input(Vector2.ZERO)
	if not view.pause_world.begin(view.Pause.EDITOR,view.layer,view.actor):
		return false
	_qa_preview = which
	match which:
		"scanner":
			scanner_panel.present(view.FOX_ID,"Лисичка",Icons.species("fox"),[],[])
		"tamagotchi":
			tama_shell.present("")
		"catalog":
			catalog_panel.present([
				{"id":"fox","label":"Лисичка","group":"Луговая фауна","portrait":view._fox_cel.texture if is_instance_valid(view._fox_cel) else Icons.species("fox"),"studied":true},
				{"id":"turtle","label":"Черепашка","group":"Луговая фауна","portrait":view.TURTLE_CELS[0],"studied":true},
			],[],false)
		"lab":
			var elements: Array[Dictionary] = []
			for id: String in Recipes.ELEMENTS:
				elements.append({"id":id,"label":id})
			lab_panel.present(elements,["Geo"])
	return true


func _preview_lab_recipe(elements: Array[String]) -> void:
	var id := Recipes.resolve(elements)
	# Only the common reference formula is revealed by this visual fixture.
	lab_panel.set_result(Recipes.NAMES[id] if id == "ALC-R01" else "",Vial if id == "ALC-R01" else null,false)


func _open_tama_workshop() -> void:
	if _qa_preview != "tamagotchi":
		return
	tama_shell.hide()
	# One whole authored sprite sets the scale. No compatible modular bank exists yet.
	var art: Texture2D = view._fox_cel.texture if is_instance_valid(view._fox_cel) else Icons.species("fox")
	tama_studio.present("",art)


func _leave_tama_workshop() -> void:
	if _qa_preview == "tamagotchi" and tama_studio.visible:
		tama_studio.hide()
		tama_shell.present("")


func _close_preview() -> void:
	if _qa_preview.is_empty():
		return
	_qa_preview = ""
	scanner_panel.hide()
	tama_shell.hide()
	tama_studio.hide()
	catalog_panel.hide()
	lab_panel.hide()
	view.pause_world.finish()
