extends RefCounted
## The existing movement keys + Space/Shift (the Adventure water controls),
## applied only to actual controlled swimmers in authored deep basins.
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
var view:Node
var up:=false
var down:=false
var driven:Dictionary={}
var has_basins:=false

func setup(owner:Node)->void:
	view=owner
	has_basins=view.spatial.regions.values().any(func(r):return not r.get("basins",[]).is_empty())

static func basin_for(body:Body)->Variant:
	if not is_instance_valid(body):return null
	var volume=body._current_water()
	return volume if volume!=null and volume.deep_basin else null

static func can_drive(body:Body)->bool:
	return is_instance_valid(body) and body.accepts_player_input() and not body.is_attached() and basin_for(body)!=null and body.can_swim()

func allowed()->bool:
	if not is_instance_valid(view) or not is_instance_valid(view.actor) or view.get_tree().paused or view.history_jump_pending or view.player_life.active() or view.actor.stowed:return false
	if not view.pause_world.mode.is_empty() or not view._target.is_empty() or view.hud.surveying or view.hud.map_large or view.hud.wheel_open or view.hud.catalog_open or view.tool_window.visible or view.editor.visible or view.bag_traveler.active() or view._tab_clock>=0. or not view._drag_id.is_empty():return false
	if is_instance_valid(view.black_void) and view.black_void.active:return false
	if is_instance_valid(view.white_void) and view.white_void.active:return false
	if is_instance_valid(view.superposition) and view.superposition.escaping():return false
	if is_instance_valid(view.luna_door) and view.luna_door.running():return false
	if is_instance_valid(view.ancient_console) and view.ancient_console.visible:return false
	if is_instance_valid(view.flute) and view.flute.playing:return false
	if is_instance_valid(view.notebook) and view.notebook.has_focus_mode():return false
	if is_instance_valid(view.remote) and view.remote.has_focus_mode():return false
	return is_instance_valid(view.utility_artifacts) and not view.utility_artifacts.has_window() and not view.utility_artifacts.time_forward.active() and not view.utility_artifacts.portals.takes_input()

func release_key(event:InputEvent)->void:
	if view==null or not event is InputEventKey or event.pressed:return
	var key:Key=view._event_key(event)
	if key==KEY_SPACE:up=false
	if key==KEY_SHIFT:down=false

func press(event:InputEventKey)->bool:
	if not has_basins or not event.pressed or event.echo or not allowed():return false
	var key:Key=view._event_key(event)
	if key==KEY_SHIFT:down=true
	elif key==KEY_SPACE:up=true
	else:return false
	if key==KEY_SPACE:
		for id:String in view.entities.list_ids():
			if can_drive(view.entities.get_entity(id)):return true
	return false

func clear()->void:
	up=false
	down=false
	for id:String in driven:
		var body:Body=view.entities.get_entity(id)
		if is_instance_valid(body):body.swim_intent=0.
	driven.clear()

func tick()->void:
	if not has_basins:return
	if not up and not down:
		if not driven.is_empty():clear()
		return
	if not allowed():
		if up or down or not driven.is_empty():clear()
		return
	# Only scan the registry while a transition or active held key needs
	# input; ordinary dry motion retains the old path and cost.
	if not up and not down and driven.is_empty():return
	var next:Dictionary={}
	for id:String in view.entities.list_ids():
		var body:Body=view.entities.get_entity(id)
		if not can_drive(body):continue
		body.swim_intent=float(up)-float(down)
		next[id]=true
	for id:String in driven:
		if next.has(id):continue
		var body:Body=view.entities.get_entity(id)
		if is_instance_valid(body):body.swim_intent=0.
	driven=next
