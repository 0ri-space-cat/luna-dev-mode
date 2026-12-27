extends Control
## One global input at a physically authored location. No command completion,
## per-entity editing or laptop ownership requirement. Art belongs to the level.
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Mono=preload("res://assets/meadows_slice/ui/font/CodeMono.ttf")
const REACH:=54.0
var world:Node
var points:Dictionary[String,Vector2]={}
var heights:Dictionary[String,float]={}
var field:LineEdit
var feedback:Label
var address:=""
var last_ok:=false

func setup(view:Node,anchors:Dictionary[String,Vector2])->void:
	world=view
	for id:String in anchors:
		if world.route.locations.has(id) and anchors[id].is_finite() and world._entity_location(anchors[id])==id:
			points[id]=anchors[id]
			heights[id]=0.0
	for id:String in world.spatial.regions:
		var spec:Dictionary=world.spatial.regions[id].get("console",{})
		if not spec.is_empty():
			points[id]=spec.point
			heights[id]=spec.height
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter=MOUSE_FILTER_IGNORE
	var box:=VBoxContainer.new()
	box.set_anchors_and_offsets_preset(PRESET_CENTER)
	box.offset_left=-222
	box.offset_right=222
	box.offset_top=-23
	box.offset_bottom=23
	box.add_theme_constant_override("separation",8)
	box.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(box)
	field=LineEdit.new()
	field.name="AncientCommand"
	field.max_length=128
	field.custom_minimum_size.y=44
	field.add_theme_font_override("font",Mono)
	field.add_theme_font_size_override("font_size",18)
	field.text_submitted.connect(_submit)
	box.add_child(field)
	feedback=Label.new()
	feedback.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	feedback.add_theme_font_override("font",Mono)
	feedback.mouse_filter=MOUSE_FILTER_IGNORE
	box.add_child(feedback)
	hide()

func reachable()->bool:
	if not is_instance_valid(world.actor) or not points.has(world.actor.location_id):return false
	var actor=world.actor
	var point:Vector2=points[actor.location_id]
	var height:float=heights[actor.location_id]
	return actor.accepts_player_input() and Travel.available(world,actor) \
		and is_equal_approx(actor.motion.elevation,height) \
		and actor.position.distance_squared_to(point)<=REACH*REACH \
		and actor.motion._support_exit(actor.position,point,world._decks)>=1.0 \
		and actor._clear_step(point,height) and actor._is_dry(point,height)

func eligible()->bool:
	return visible and reachable() and world.actor.location_id==address and world._profile_quiet() \
		and (not is_instance_valid(world.notebook) or not world.notebook.has_focus_mode()) \
		and not world.hud.catalog_open and not world.hud.map_large and not world.hud.wheel_open \
		and not world.tool_window.visible and not world.editor.visible and world.observer.luna_eyes_open

func try_open()->bool:
	if visible or not reachable() or not world._can_use_scene_controls() or not world._profile_quiet() \
		or not world.observer.luna_eyes_open or world.hud.catalog_open \
		or (is_instance_valid(world.notebook) and world.notebook.has_focus_mode()):return false
	world.click_walk.cancel()
	world.fire.cancel_windup()
	address=world.actor.location_id
	field.clear()
	feedback.text=""
	last_ok=false
	show()
	field.grab_focus()
	return true

func close()->void:
	field.release_focus()
	field.clear()
	feedback.text=""
	address=""
	hide()

func tick()->void:
	if visible and not eligible():close()

func route(event:InputEvent)->bool:
	if not visible:return false
	if not eligible():
		close()
		return false
	if event is InputEventKey:
		if event.pressed and not event.echo and world._event_key(event)==KEY_ESCAPE:
			close()
			world.get_viewport().set_input_as_handled()
		# Other keys belong only to the LineEdit; never leak to the world.
		return true
	if event is InputEventMouse and not field.get_global_rect().has_point(event.position):
		world.get_viewport().set_input_as_handled()
	return true

func _submit(line:String)->void:
	if not eligible() or line.strip_edges().is_empty():return
	var result:String=world.terminal_bank.terminal.execute_ancient(line,self)
	last_ok=not result.is_empty()
	if last_ok and (not reachable() or world.actor.location_id!=address):
		close()
		return
	feedback.text="" if last_ok else "Команда не принята"
	field.clear()
	field.grab_focus()
