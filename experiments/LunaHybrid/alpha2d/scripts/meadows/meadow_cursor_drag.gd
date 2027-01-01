extends RefCounted
## A cursor gesture in the virtual desktop, never an OS operation. A tap
## retains the original game click. A deliberate drag lifts the one real
## Luna out of the simulation; only a release beyond its frame commits.
const Sockets=preload("res://alpha2d/scripts/meadows/meadow_ability_sockets.gd")
const THRESHOLD:=12.0
var host:Node
var pending:=false
var active:=false
var _start:=Vector2.ZERO
var _local:=Vector2.ZERO
var _offset:=Vector2.ZERO
var _body:Node
var _native_extent:=Vector2i.ZERO

func setup(owner:Node)->void:
	host=owner

func _eligible()->bool:
	if not is_instance_valid(host.world) or host.outside or host.closed or host.minimized or host.display_mode!="WINDOWED" or not host.desktop_unlocked() or host.get_tree().paused:return false
	var w:Node=host.world
	var a:Node=w.actor
	if not is_instance_valid(a) or a.stowed or not a.motion.grounded or a.is_attached() or a.has_passenger() or not a.get_parameter("alive") or not a._can_act():return false
	if a.sink_remaining>0.0 or a.root_remaining>0.0 or a.ghost_phased or a.magic_stasis_remaining>0.0:return false
	if host._dragging_window or host._resizing_window or host.desktop.is_app_open() or host.desktop.is_menu_open() or is_instance_valid(host._title_menu):return false
	if not w._can_use_scene_controls() or not w._profile_quiet() or not w.observer.luna_eyes_open or w._underside_figure_active or w.hud.bag_open or w.hud.catalog_open or w._selected_pocket() or w._pane_motion.dragging:return false
	if (is_instance_valid(w.notebook) and w.notebook.has_focus_mode()) or (is_instance_valid(w.remote) and w.remote.has_focus_mode()) or (is_instance_valid(w.diary) and w.diary.opened):return false
	return host._cursor_departure_anchor().is_finite()

func _local_point(outer:Vector2)->Vector2:
	return (outer-host.frame.position)*Vector2(host.game_viewport.size)/host.frame.size

func _hit(point:Vector2)->bool:
	var w:Node=host.world
	if not host.game_rect().has_point(point):return false
	var local:=_local_point(point)
	if not w.hud.hit(local).is_empty():return false
	var art:Sprite2D=w.moon._sprite
	if not is_instance_valid(art) or not art.is_visible_in_tree() or art.texture==null:return false
	var p:=art.get_global_transform_with_canvas().affine_inverse()*local
	if not Sockets.visible_bounds(art).grow(2.0).has_point(p):return false
	# Do not steal a genuine click on a different visible creature or item.
	var other:Node=w._preview_body(local)
	return not is_instance_valid(other) or other==w.actor

func route(event:InputEvent)->bool:
	if not is_instance_valid(host) or not is_instance_valid(host.world):return false
	if active:
		if not _still_valid():
			cancel()
			return true
		if event is InputEventKey:
			var key:Key=event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode
			if event.pressed and not event.echo and key in [KEY_ESCAPE,KEY_HOME]:cancel()
			return true
		if event is InputEventMouseMotion:
			_move(event.position)
			return true
		if event is InputEventMouseButton:
			if event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
				_move(event.position)
				_finish()
			return true
		return false
	if pending:
		if host.get_window().size!=_native_extent:
			_clear()
			return event is InputEventMouse
		if event is InputEventMouseMotion:
			if event.position.distance_to(_start)>=THRESHOLD:
				if not _eligible() or host.world.actor!=_body or not _hit(_start):
					_clear()
					return true
				var anchor:Vector3=host._cursor_departure_anchor()
				var foot:Vector2=host.frame.position+host.world.luna_screen()*host.frame.size/Vector2(host.game_viewport.size)
				_offset=foot-_start
				pending=false
				host._begin_outside(foot,Vector2(anchor.x,anchor.y),anchor.z)
				active=host.outside
				if active:_move(event.position)
			return true
		if event is InputEventMouseButton:
			if event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
				var local:=_local
				var replay:bool=event.position.distance_to(_start)<THRESHOLD and _eligible() and host.world.actor==_body and _hit(_start)
				_clear()
				if replay:_replay_click(local)
				return true
			if event.pressed:_clear()
		elif event is InputEventKey and event.pressed and not event.echo:_clear()
		return false
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed \
			and not event.ctrl_pressed and not event.alt_pressed and not event.meta_pressed and not event.shift_pressed and not event.double_click \
			and _eligible() and _hit(event.position):
		_start=event.position
		_local=_local_point(event.position)
		_body=host.world.actor
		_native_extent=host.get_window().size
		if is_instance_valid(host.world.click_walk):host.world.click_walk.cancel()
		pending=true
		return true
	return false

func _replay_click(local:Vector2)->void:
	# Keep normal cursor/frame hacking and ordinary world clicks intact.
	for down:bool in [true,false]:
		var button:=InputEventMouseButton.new()
		button.button_index=MOUSE_BUTTON_LEFT
		button.position=local
		button.pressed=down
		host.game_viewport.push_input(button,true)

func _move(point:Vector2)->void:
	if not active or not point.is_finite():return
	host._outside_pos=host._clamp_outside(point+_offset)
	host.world.moon.position=host._outside_pos

func _still_valid()->bool:
	return host.get_window().size==_native_extent and host.outside and not host.closed and not host.minimized and host.display_mode=="WINDOWED" and host.desktop_unlocked() and not host.get_tree().paused and not host.desktop.is_menu_open() and not host.desktop.is_app_open() and host.world.actor==_body

func tick(dt:float)->void:
	if pending and (host.get_window().size!=_native_extent or not _eligible() or host.world.actor!=_body):_clear()
	if not active:return
	if not _still_valid():
		cancel()
		return
	# A held avatar cannot walk into the tear or game window. No new pose
	# art is needed, and the normal idle face remains alive.
	host.world.moon.advance_idle(dt,true)

func _finish()->void:
	var return_inside:bool=host.game_rect().has_point(host._outside_pos)
	_clear()
	if return_inside:host._return_from_outside(true)
	else:host.world.moon.show_pose(Vector2.ZERO,0.0,false,0.0)

func cancel()->void:
	var held:=active
	_clear()
	if held and host.outside:host._return_from_outside(true)

func _clear()->void:
	pending=false
	active=false
	_body=null
	_offset=Vector2.ZERO
