extends RefCounted
## The existing map pin is a manipulable projection of the same body.
## Holding it never moves the simulation; only a legal release commits.
const Travel=preload("res://alpha2d/scripts/meadows/meadow_travel.gd")
const Threshold:=6.0
var pending:=false
var dragging:=false
var big:=false
var pointer_foot:=Vector2.INF
var _body:Node
var _location: String
var _size:Vector2
var _window_size:Vector2i
var _frame:Rect2
var _start:Vector2
var _offset:Vector2

func busy()->bool:
	return pending or dragging

func cancel()->void:
	pending=false
	dragging=false
	pointer_foot=Vector2.INF
	_body=null

func _eligible(w:Node)->bool:
	if not w.can_pick_advanced() or w.window_limit or w.get_tree().paused or not w._profile_quiet(true):return false
	if not Travel.available(w,w.actor) or not w.actor._can_act() or not w.observer.luna_eyes_open or w._underside_figure_active:return false
	if w.hud.surveying or w.hud.wheel_open or w.hud.catalog_open or w.tool_window.visible or not w._target.is_empty() or w._selected_pocket():return false
	if w.meta_host!=null and (w.meta_host.outside or w.meta_host.closed or w.meta_host.minimized):return false
	if (is_instance_valid(w.notebook) and w.notebook.has_focus_mode()) or (is_instance_valid(w.remote) and w.remote.has_focus_mode()) or (is_instance_valid(w.diary) and w.diary.opened):return false
	# The atlas is still the existing painted geography; other ordinary
	# regions use their own minimap projection until the atlas is authored.
	return w.spatial.regions.has(w.actor.location_id) and (not w.hud.map_large or w.actor.location_id==w.LevelID)

func still_valid(w:Node)->bool:
	return busy() and _eligible(w) and w.actor==_body and w.actor.location_id==_location and w.hud.map_large==big and w.get_viewport_rect().size==_size and w.get_window().size==_window_size and (not is_instance_valid(w.meta_host) or w.meta_host.game_rect()==_frame) and (big or w.hud.map_visible)

func tick(w:Node)->void:
	if busy() and not still_valid(w):cancel()

func route(w:Node,event:InputEvent)->bool:
	var hud:Control=w.hud
	var atlas:Control=hud._world_map
	if busy():
		if not still_valid(w):
			cancel()
			return event is InputEventMouse
		if event is InputEventKey:
			if event.pressed and not event.echo:
				cancel()
				# M/Esc keeps its normal map dismissal behaviour.
				return false
			return true
		if event is InputEventMouseMotion:
			if (event.button_mask & MOUSE_BUTTON_MASK_LEFT)==0:
				cancel()
				return true
			if event.position.distance_to(_start)>=Threshold:
				pending=false
				dragging=true
			pointer_foot=event.position+_offset
			return true
		if event is InputEventMouseButton:
			if event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
				var foot:Vector2=event.position+_offset
				var deliberate:bool=dragging
				var was_big:=big
				var same_region:=_location
				cancel()
				if deliberate:
					var point:Vector2=hud.atlas_world_at(foot) if was_big else hud.minimap_world_at(foot)
					if point.is_finite() and w._entity_location(point)==same_region:
						Travel.move_to_map_point(w,w.actor,point)
				elif not was_big:
					hud.toggle_world_map()
				hud.refresh_map_player()
				return true
			# Scrolling/panning cannot change the mapping beneath a held pin.
			return true
		return event is InputEventGesture
	if not event is InputEventMouseButton or not event.pressed or event.button_index!=MOUSE_BUTTON_LEFT or event.shift_pressed or event.ctrl_pressed or event.alt_pressed or event.meta_pressed:return false
	if not _eligible(w):return false
	big=hud.map_large
	var rect:Rect2=atlas.player_badge_screen() if big else Rect2(hud._map_player_icon.position,hud._map_player_icon.size)
	if (not big and (not hud.map_visible or not hud._map_player_icon.visible)) or not rect.has_area() or not rect.has_point(event.position):return false
	_body=w.actor
	_location=w.actor.location_id
	_size=w.get_viewport_rect().size
	_window_size=w.get_window().size
	_frame=w.meta_host.game_rect() if is_instance_valid(w.meta_host) else Rect2()
	_start=event.position
	var foot:Vector2=atlas.player_foot_screen() if big else hud.map_screen_point(w.actor.position)
	_offset=foot-_start
	pointer_foot=foot
	pending=true
	if big:atlas._panning=false
	return true
