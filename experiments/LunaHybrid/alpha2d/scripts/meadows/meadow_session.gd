extends "res://alpha2d/scripts/meadows/meadow_display_shell.gd"
## Public prototype entry. The direct world scene remains the independent
## simulation fixture for existing mechanics QA; normal play uses this host.
const Prefs = preload("res://alpha2d/scripts/meadows/meadow_display_preferences.gd")
const Desktop = preload("res://alpha2d/scripts/meadows/meadow_desktop.gd")
const CursorDrag=preload("res://alpha2d/scripts/meadows/meadow_cursor_drag.gd")
var cursor_drag:=CursorDrag.new()
const Pixel = preload("res://alpha2d/assets/meadows_slice/ui/font/Pixel.ttf")
const Menu = preload("res://alpha2d/ui/meadows_slice/meadow_menu.gd")
const HistoryProfile=preload("res://alpha2d/scripts/meadows/meadow_profile.gd")
var history_blueprint_source:Node
@export var profile_hacking_enabled:=true
const WORLD := "res://alpha2d/scenes/meadows/interface_demo.tscn"
@export var profile_path := "user://luna_meadows_prototype.json"
@export_file("*.json") var location_catalog_path:="res://alpha2d/data/meadows/stroll_catalog.json"
@export var display_path := Prefs.PATH
var desktop: Desktop
var minimized := false
var closed := false
var _title_menu: Control
var _window_offset := Vector2.ZERO
var _window_extent := Vector2.ZERO
var _resizing_window := false
var _resize_start := Vector2.ZERO
var _resize_extent := Vector2.ZERO
var _resize_handle:=Control.new()
var _dragging_window := false
var _drag_grab := Vector2.ZERO
var _last_frame_position := Vector2.ZERO
var _window_velocity := Vector2.ZERO
var _cursor_overlay := Control.new()
var _hires_cursor:CanvasLayer
var _cursor_clipped := false
var _cursor_hidden_by_shell := false
var _clipped_pointer := Vector2.ZERO
var _minimize_previous_pause := false
var outside := false
var _outside_layer := Node2D.new()
var _outside_pos := Vector2.ZERO
var _outside_visual_scale := Vector2.ONE
var _inside_visual_scale := Vector2.ONE
var _outside_anchor := Vector2.INF
var _outside_height := 0.0
var _outside_location := ""
var _outside_return_pause := false
var _previous_world_pos := Vector2.INF
var _previous_inside := false
var _last_layout_size := Vector2.ZERO
var _tear_fall := -1.0
var _tear_from := Vector2.ZERO
var _tear_destination := Vector2.ZERO
var _tear_returning := false
var _tear_cooldown := 0.0
var _noise_screen:=ColorRect.new()
var _reverse_tear:=TextureRect.new()
var _reverse_material:=ShaderMaterial.new()
var _void_layer := Control.new()
var in_meta_test_space := false
var window_buttons: Array[Button] = []

func _ready() -> void:
	var profile_preview:=OS.get_cmdline_user_args().has("--qa-profile-switch") and profile_path=="user://luna_meadows_prototype.json" and not is_instance_valid(history_blueprint_source)
	if profile_preview:
		profile_path="user://luna_profile_preview.json"
		display_path=profile_path+".cfg"
	# A private F6 QA launch, never added to the ordinary map or profile.
	var named_preview:=OS.get_cmdline_user_args().has("--qa-named-heroes") and location_catalog_path=="res://alpha2d/data/meadows/stroll_catalog.json" and profile_path=="user://luna_meadows_prototype.json" and not is_instance_valid(history_blueprint_source)
	if named_preview:
		profile_path="user://luna_named_heroes_preview.json"
		display_path=profile_path+".cfg"
	var rift_preview:=OS.get_cmdline_user_args().has("--qa-rift") and location_catalog_path=="res://alpha2d/data/meadows/stroll_catalog.json" and profile_path=="user://luna_meadows_prototype.json" and not is_instance_valid(history_blueprint_source)
	if rift_preview:
		location_catalog_path="res://alpha2d/tests/fixtures/meadow_rift_catalog.json"
		profile_path="user://luna_rift_preview.json"
	super._ready()
	desktop=Desktop.new()
	add_child(desktop)
	move_child(desktop,0)
	desktop.setup(self,display_path)
	_setup_window_buttons()
	_cursor_overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(_outside_layer)
	_outside_layer.hide()
	_outside_layer.z_index=2
	add_child(_void_layer)
	_void_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_void_layer.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_void_layer.add_child(_noise_screen)
	_noise_screen.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_noise_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var noise:=ShaderMaterial.new()
	noise.shader=preload("res://alpha2d/assets/meadows_slice/ui/desktop/tear/void-noise.gdshader")
	_noise_screen.material=noise
	_void_layer.add_child(_reverse_tear)
	_reverse_tear.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_reverse_tear.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	_reverse_tear.stretch_mode=TextureRect.STRETCH_SCALE
	_reverse_tear.texture=Desktop.TEAR_FRAMES[0]
	_reverse_material.shader=preload("res://alpha2d/assets/meadows_slice/ui/desktop/tear/tear-noise.gdshader")
	_reverse_material.set_shader_parameter("reverse",true)
	_reverse_material.set_shader_parameter("wallpaper",Desktop.WALL)
	_reverse_tear.material=_reverse_material
	_void_layer.hide()
	_cursor_overlay.z_index=3
	add_child(_cursor_overlay)
	_cursor_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cursor_overlay.draw.connect(_paint_clipped_cursor)
	_resize_handle.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(_resize_handle)
	_resize_handle.z_index=1
	_resize_handle.draw.connect(_paint_resize_handle)
	mouse_exited.connect(_release_virtual_pointer)
	if get_window().has_signal("mouse_exited"):
		get_window().connect("mouse_exited",_release_virtual_pointer)
		get_window().connect("mouse_exited",cursor_drag.cancel)
	var scene: Node=load(WORLD).instantiate()
	scene.profile_path=profile_path
	scene.location_catalog_path=location_catalog_path
	scene.profile_hacking_enabled=profile_hacking_enabled
	if profile_preview:scene.qa_profile_enabled=true
	if is_instance_valid(history_blueprint_source):HistoryProfile.copy_world_blueprint(history_blueprint_source,scene)
	history_blueprint_source=null
	mount_game(scene)
	world.meta_host=self
	if named_preview:
		if world.spawn_named_hero_trial()!=7:
			push_warning("Some named playtest actors could not fit on this support")
		world.seed_named_audit_donor()
	if rift_preview:
		preload("res://alpha2d/scripts/meadows/meadow_travel.gd").move_to_address(world,world.actor,"QA_SPATIAL_TEMPLATE")
	cursor_drag.setup(self)
	if DisplayServer.get_name()!="headless":
		_hires_cursor=preload("res://alpha2d/scripts/meadows/meadow_hires_cursor.gd").new()
		add_child(_hires_cursor)
		_hires_cursor.setup(world,self)
	refresh_cursor_limit()
	set_display_mode(Prefs.read_mode(display_path))
	display_mode_changed.connect(func(mode: String): Prefs.write_mode(mode,display_path))
	_layout()

func history_jump_allowed()->bool:
	return not outside and not minimized and not closed and not in_meta_test_space and _tear_fall<0.0 and not _dragging_window and not _resizing_window and not cursor_drag_busy() and not cursor_drag.pending and not desktop.is_app_open() and not desktop.is_menu_open() and not is_instance_valid(_title_menu)

# Virtual display is a shell setting, not a physical object whose history
# should teleport the outer window. Preserve its actual position and size
# without writing preferences or triggering a display-mode action.
func adopt_history_shell(source:Node)->void:
	display_mode=source.display_mode
	_window_offset=source._window_offset
	_window_extent=source._window_extent
	_layout()
	refresh_cursor_limit()

func _layout() -> void:
	super._layout()
	if not is_instance_valid(desktop): return
	if display_mode==WINDOWED:
		if _window_extent!=Vector2.ZERO: frame.size=_clamp_extent(_window_extent)
		# Reserve space for the four meaningful icons. The actual world viewport
		# stays at the same size, with a small rightward offset.
		frame.position.x=roundf(size.x-frame.size.x-size.x*.06)
		frame.position=_clamp_window(frame.position+_window_offset)
		title_bar.position=frame.position-Vector2(0,30)
		title_bar.size.x=frame.size.x
		title_bar.queue_redraw()
	if minimized or closed:
		frame.hide()
		title_bar.hide()
	else:
		frame.show()
	for i in window_buttons.size():
		window_buttons[i].position=Vector2(7+i*27,0)
		window_buttons[i].size=Vector2(27,30)
	desktop.present(game_rect(),display_mode==WINDOWED,minimized,closed)
	_place_resize_handle()
	if is_instance_valid(_title_menu):
		_title_menu.position=frame.position
		_title_menu.size=frame.size
	_last_frame_position=frame.position
	_window_velocity=Vector2.ZERO
	_previous_inside=false
	_reverse_tear.position=_reverse_tear_rect().position
	_reverse_tear.size=_reverse_tear_rect().size
	if size!=_last_layout_size and _last_layout_size!=Vector2.ZERO and (cursor_drag.active or cursor_drag.pending):cursor_drag.cancel()
	if outside and size!=_last_layout_size:
		if _tear_fall<0:
			# An actual viewport resize must not strand Luna beyond the desktop.
			_outside_pos=_clamp_outside(_outside_pos)
			world.moon.position=_outside_pos
		else:
			# Re-anchor the visual transition to the resized tear itself.
			if _last_layout_size.x>0 and _last_layout_size.y>0: _tear_from*=size/_last_layout_size
			_tear_destination=_reverse_tear_rect().get_center() if _tear_returning else desktop.tear_rect().get_center()
	_last_layout_size=size

func _paint_title_bar() -> void:
	if not is_instance_valid(title_bar): return
	var r := Rect2(Vector2.ZERO,title_bar.size)
	var fill := Desktop.rounded_style(Color("#fff0f8"),Color("#fff0f8"),11,0)
	fill.corner_radius_bottom_left=0
	fill.corner_radius_bottom_right=0
	title_bar.draw_style_box(fill,r)
	title_bar.draw_line(Vector2(0,r.size.y-1),Vector2(r.size.x,r.size.y-1),Color("#d9b5ed"),1.2,true)
	# One readable title, no shrunken duplicate moon/star/app icon.
	title_bar.draw_string(Pixel,Vector2(100,Desktop.centered_baseline(r.size.y*.5,16)),"LUNA: DEV MODE",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("#71469e"))

func desktop_unlocked() -> bool:
	return is_instance_valid(world) and not world.window_limit and world.developer_demo \
		and world.access.wand_mode==world.AccessState.DEVELOPER and world.projection.carried

func refresh_cursor_limit() -> void:
	if not is_instance_valid(desktop): return
	var allowed:=desktop_unlocked() or closed or minimized
	desktop.set_interaction_enabled(allowed)
	for button in window_buttons: button.disabled=not allowed
	if is_instance_valid(_resize_handle): _resize_handle.queue_redraw()
	if not allowed:
		_stop_window_drag()
		if cursor_drag.active or cursor_drag.pending:cursor_drag.cancel()
	elif _cursor_hidden_by_shell: _release_virtual_pointer()

func _clamp_window(at: Vector2) -> Vector2:
	# Leave the top bar and at least the left rail accessible.
	return Vector2(clampf(at.x, 16.0, maxf(16.0,size.x-frame.size.x-12.0)),clampf(at.y,82.0,maxf(82.0,size.y-frame.size.y-12.0)))

func _clamp_extent(extent: Vector2) -> Vector2:
	# Leave enough room for the original HUD and the returnable header.
	var lower:=Vector2(size.x*.46,size.y*.43)
	var upper:=size-Vector2(28,94)
	return extent.clamp(lower,upper).round()

func _resize_rect() -> Rect2:
	return Rect2(game_rect().end-Vector2(4,4),Vector2(14,14))

func _place_resize_handle() -> void:
	if not is_instance_valid(_resize_handle): return
	_resize_handle.position=_resize_rect().position
	_resize_handle.size=_resize_rect().size
	_resize_handle.visible=display_mode==WINDOWED and not minimized and not closed
	_resize_handle.queue_redraw()

func _paint_resize_handle() -> void:
	if not desktop_unlocked(): return
	# Two small diagonal marks, never on the game's content.
	for i in [3.0,7.0]:
		_resize_handle.draw_line(Vector2(i,12),Vector2(12,i),Color("#ae87ca"),1.2,true)

func _resize_window(extent: Vector2) -> void:
	var old:=frame.position
	_window_extent=_clamp_extent(extent)
	frame.size=_window_extent
	title_bar.size.x=frame.size.x
	frame.position=_clamp_window(old).round()
	_window_offset=frame.position-Vector2(roundf(size.x-frame.size.x-size.x*.06),roundf((size.y-frame.size.y)*.5+15.0))
	title_bar.position=frame.position-Vector2(0,30)
	title_bar.queue_redraw()
	desktop.present(game_rect(),true,false,false)
	_place_resize_handle()
	_previous_inside=false
	_last_frame_position=frame.position
	_window_velocity=Vector2.ZERO

func _move_window(at: Vector2) -> void:
	var old:=frame.position
	frame.position=_clamp_window(at).round()
	title_bar.position=frame.position-Vector2(0,30)
	_window_offset+=frame.position-old
	desktop.present(game_rect(),true,false,false)
	_place_resize_handle()

func _stop_window_drag() -> void:
	_dragging_window=false
	_resizing_window=false

func _physics_process(dt: float) -> void:
	if not is_instance_valid(world): return
	refresh_cursor_limit()
	if desktop.is_app_open() or desktop.is_menu_open() or is_instance_valid(_title_menu) or (get_tree().paused and not outside):
		_stop_window_drag()
	cursor_drag.tick(dt)
	if cursor_drag.active:
		_last_frame_position=frame.position
		_window_velocity=Vector2.ZERO
		return
	if outside:
		_step_outside(dt)
	else:
		_check_frame_crossing()
	var active:=display_mode==WINDOWED and desktop_unlocked() and not closed and not minimized \
		and not get_tree().paused and not is_instance_valid(_title_menu) and not _resizing_window
	var speed: Vector2=(frame.position-_last_frame_position)/maxf(dt,.001)
	_last_frame_position=frame.position
	if not active:
		_window_velocity=Vector2.ZERO
		return
	# Sample at the simulation tick, not once per mouse event. A sudden
	# stop or reversal is a real acceleration just like the initial pull.
	# Convert viewport pixels into world units before calculating inertia.
	var next:=_window_velocity.lerp(speed.limit_length(3200.0),1.0-exp(-dt*24.0))
	var jolt:=(_window_velocity-next)*.78
	_window_velocity=next
	if jolt.length()>2.0:
		var world_jolt: Vector2=game_viewport.get_canvas_transform().affine_inverse().basis_xform(jolt)
		world.apply_window_jolt(world_jolt.limit_length(240.0))

func invalidate_frame_crossing()->void:
	_previous_inside=false
	_previous_world_pos=Vector2.INF


# Detect a real foot crossing the viewport boundary, not the position
# of the mouse or a UI resize. Keep the same registered Luna and visual.
func _check_frame_crossing() -> void:
	if world.bag_traveler.active():
		invalidate_frame_crossing()
		return
	if not is_instance_valid(world.actor) or get_tree().paused or display_mode!="WINDOWED" \
			or _resizing_window or (world.game_frame_solid and not world.utility_artifacts.camera_locked) \
			or (not world._can_use_scene_controls(true) and float(world.actor.get_meta("window_stagger",0.0))<=0.0) \
			or world.luna_door.running():
		_previous_inside=false
		return
	var position: Vector2=world.actor.position
	var foot: Vector2=world.luna_screen()
	var boundary:=Rect2(Vector2.ZERO,game_viewport.size)
	if world.game_frame_solid: boundary=boundary.grow(-42.0)
	var inside:=boundary.has_point(foot)
	# A moving FOLLOW camera or a resize alone cannot eject Luna.
	var previous_projected:Vector2=game_viewport.get_canvas_transform()*_previous_world_pos if _previous_world_pos.is_finite() else Vector2.INF
	if _previous_inside and not inside and _previous_world_pos.is_finite() and boundary.has_point(previous_projected) and position.distance_to(_previous_world_pos)>0.01:
		var allowed: bool=not world.game_frame_solid and world.developer_demo \
			and world.access.wand_mode==world.AccessState.DEVELOPER and world.projection.carried \
			and not world.actor.is_attached() and not world.actor.has_passenger() and world._profile_quiet()
		if allowed and _begin_outside(frame.position+foot,_previous_world_pos):
			return
		# Barrier restores at most the last physics step, not a distant teleport.
		if world.actor.is_attached() and is_instance_valid(world.actor._carrier):
			var carrier=world.actor._carrier
			carrier.position+=_previous_world_pos-position
			carrier.velocity=Vector2.ZERO
			carrier._impulse_velocity=Vector2.ZERO
			carrier._update_rider_position()
		else:
			world.actor.position=_previous_world_pos
			world.actor._update_rider_position()
		world.actor.velocity=Vector2.ZERO
		world.actor._impulse_velocity=Vector2.ZERO
		inside=true
		position=_previous_world_pos
	_previous_inside=inside
	_previous_world_pos=position

func cursor_drag_busy()->bool:return cursor_drag.active

func _cursor_departure_anchor()->Vector3:
	var a=world.actor
	if _return_position_is_safe(a.position,a.motion.elevation,false):
		return Vector3(a.position.x,a.position.y,a.motion.elevation)
	var saved:Vector2=a.motion._safe_position
	var elevation:float=a.motion._safe_elevation
	if _return_position_is_safe(saved,elevation,false):return Vector3(saved.x,saved.y,elevation)
	return Vector3.INF

func _begin_outside(point: Vector2,anchor: Vector2,anchor_height:=INF) -> bool:
	var height:float=anchor_height if is_finite(anchor_height) else world.actor.motion.elevation
	if not _return_position_is_safe(anchor,height,false) or (not world.actor.motion.grounded and not is_finite(anchor_height)):
		anchor=world.actor.motion._safe_position
		height=world.actor.motion._safe_elevation
		if not _return_position_is_safe(anchor,height,false):return false
	# Capture the actual canvas projection before moving the same visual to
	# the desktop. Preserve hacked BODY_SIZE as well as camera zoom.
	_inside_visual_scale=world.moon.scale
	_outside_visual_scale=world.moon.get_global_transform_with_canvas().get_scale()
	_outside_anchor=anchor
	_outside_height=height
	_outside_location=world.actor.location_id
	_outside_return_pause=get_tree().paused
	world.actor.position=_outside_anchor
	world.actor.motion.reset_on_surface(_outside_anchor,_outside_height)
	world.actor.velocity=Vector2.ZERO
	world.actor._impulse_velocity=Vector2.ZERO
	world.apply_player_input(Vector2.ZERO)
	world._cancel_pointer_gesture()
	world._clear_target_preview()
	world._clear_self_hold()
	world.fire.cancel_windup()
	if is_instance_valid(world.flute): world.flute.cancel()
	world.utility_artifacts.rewind_motion.discard_interval()
	world.utility_artifacts.portals.forget_traveler(world.actor)
	# A fall inside the simulation is not inherited by the separate desktop walk.
	for key in ["window_stagger","window_balance","window_lean","window_lean_target","knockdown_age","knockdown_side"]:
		if world.actor.has_meta(key): world.actor.remove_meta(key)
	world.moon.rotation=0.0
	world.moon.queue_redraw()
	world.moon.reparent(_outside_layer,false)
	world.moon.scale=_desktop_luna_scale()
	world.moon.position=_clamp_outside(point)
	_outside_pos=world.moon.position
	_outside_layer.show()
	world.hud.hide()
	# A parked actor has no world footprint, collision, AI visibility or
	# physics; its identity/inventory stay intact. The rest of the world runs.
	world.actor.sprinting=false
	world.actor.set_stowed(true)
	outside=true
	_last_frame_position=frame.position
	_window_velocity=Vector2.ZERO
	_stop_window_drag()
	return true

func _desktop_luna_scale() -> Vector2:
	# Same projected size on both physical sides of the window and tear.
	return _outside_visual_scale

func _clamp_outside(point: Vector2) -> Vector2:
	# Keep the sprite's current silhouette on the desktop wherever possible,
	# without rescaling it. If the available rim is too narrow, keep the feet
	# actually outside rather than snapping them back into the game.
	var art:Sprite2D=world.moon._sprite
	var visible:=art.get_rect() if world.active_character_key()=="LUNA" else preload("res://alpha2d/scripts/meadows/meadow_ability_sockets.gd").visible_bounds(art)
	var bounds: Rect2=art.transform*visible
	var low:=Vector2(maxf(10.0,4.0-bounds.position.x*_outside_visual_scale.x),maxf(82.0,4.0-bounds.position.y*_outside_visual_scale.y))
	var high:=Vector2(minf(size.x-10.0,size.x-4.0-bounds.end.x*_outside_visual_scale.x),minf(size.y-14.0,size.y-4.0-bounds.end.y*_outside_visual_scale.y))
	if low.x>high.x:
		low.x=10.0
		high.x=size.x-10.0
	if low.y>high.y:
		low.y=82.0
		high.y=size.y-14.0
	var safe:=point.clamp(low,high)
	if not in_meta_test_space and not closed and not minimized and not game_rect().has_point(point) and game_rect().has_point(safe):
		return point.clamp(Vector2(10,82),size-Vector2(10,14))
	return safe

func _outside_hit_distance(point: Vector2) -> float:
	var art:Sprite2D=world.moon._sprite
	var visible:=art.get_rect() if world.active_character_key()=="LUNA" else preload("res://alpha2d/scripts/meadows/meadow_ability_sockets.gd").visible_bounds(art)
	var rect: Rect2=art.get_global_transform_with_canvas()*visible
	return point.distance_to(point.clamp(rect.position,rect.end))

func _outside_movement() -> Vector2:
	if world._driven: return world._route_input.limit_length()
	var axis:=Input.get_vector("ui_left","ui_right","ui_up","ui_down")
	axis.x+=float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A))
	axis.y+=float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W))
	return axis.limit_length()

func _reverse_tear_rect() -> Rect2:
	var extent:=Vector2(size.x*.18,size.x*.18*286.0/460.0)
	return Rect2(size*Vector2(.23,.66)-extent*.5,extent)

func _reverse_contains(point: Vector2) -> bool:
	var r:=_reverse_tear_rect()
	return ((point-r.get_center())/(r.size*Vector2(.34,.27))).length_squared()<1.0

func _begin_tear_fall(returning: bool) -> void:
	_tear_fall=0.0
	_tear_from=_outside_pos
	_tear_returning=returning
	_tear_destination=_reverse_tear_rect().get_center() if returning else desktop.tear_rect().get_center()
	_void_layer.modulate.a=1.0 if returning else 0.0
	_void_layer.show()
	_reverse_tear.visible=returning
	_stop_window_drag()

func _step_tear_fall(dt: float) -> void:
	_tear_fall+=dt
	var t:=clampf(_tear_fall/1.05,0.0,1.0)
	var pull:=smoothstep(.10,.82,t)
	world.moon.show_weightless(dt,0)
	world.moon.position=_tear_from.lerp(_tear_destination,pull)+Vector2(0,-32.0*sin(PI*pull))
	world.moon.rotation=sin(PI*t)*.38
	world.moon.scale=_desktop_luna_scale()*maxf(.015,1.0-pull*pull)
	_void_layer.modulate.a=1.0-smoothstep(.65,1.0,t) if _tear_returning else smoothstep(.60,1.0,t)
	if t<1.0: return
	in_meta_test_space=not _tear_returning
	_void_layer.visible=in_meta_test_space
	_void_layer.modulate.a=1.0
	_reverse_tear.show()
	# Land outside the corresponding opening, not inside its trigger.
	_outside_pos=(_reverse_tear_rect().get_center()+Vector2(160,20)) if in_meta_test_space \
		else (desktop.tear_rect().get_center()+Vector2(-150,0))
	world.moon.rotation=0.0
	world.moon.scale=_desktop_luna_scale()
	world.moon.show_pose(Vector2.ZERO,0.0,false,0.0)
	_outside_pos=_clamp_outside(_outside_pos)
	world.moon.position=_outside_pos
	_tear_fall=-1.0
	_tear_cooldown=.45

func _step_outside(dt: float) -> void:
	_reverse_tear.texture=Desktop.TEAR_FRAMES[desktop._tear_frame]
	for button in window_buttons: button.queue_redraw()
	if _tear_fall>=0.0:
		_step_tear_fall(dt)
		return
	_tear_cooldown=maxf(0.0,_tear_cooldown-dt)
	if desktop.is_app_open() or desktop.is_menu_open() or is_instance_valid(_title_menu) or world._pause_menu.visible: return
	var direction:=_outside_movement()
	if direction.is_zero_approx():
		world.moon.show_pose(Vector2.ZERO,0.0,false,0.0)
		world.moon.advance_idle(dt,true)
		return
	var old:=_outside_pos
	_outside_pos=_clamp_outside(_outside_pos+direction*184.0*dt)
	world.moon.position=_outside_pos
	world.moon.show_pose(direction,old.distance_to(_outside_pos),false,0.0)
	if in_meta_test_space:
		if _tear_cooldown<=0.0 and _reverse_contains(_outside_pos): _begin_tear_fall(true)
		return
	# A physically walked return; closing/reopening does not move Luna.
	if not minimized and not closed and old.distance_to(_outside_pos)>0.01 and game_rect().has_point(_outside_pos):
		_return_from_outside()
	elif _tear_cooldown<=0.0 and (closed or minimized or not game_rect().has_point(_outside_pos)) and desktop.tear_contains(_outside_pos):
		_begin_tear_fall(false)

func _outside_interact() -> void:
	if not outside or in_meta_test_space or _tear_fall>=0.0: return
	if closed or minimized:
		if _outside_hit_distance(desktop.buttons[0].get_global_rect().get_center())<=32.0:
			if closed: reopen_window()
			else: restore_window()
		return
	match _outside_window_button():
		0: close_virtual_game(true)
		1: minimize_window(true)

func _outside_window_button() -> int:
	if not outside or closed or minimized or in_meta_test_space or _tear_fall>=0.0: return -1
	var red_point:=window_buttons[0].get_global_rect().get_center()
	var yellow_point:=window_buttons[1].get_global_rect().get_center()
	var red:=_outside_hit_distance(red_point)
	var yellow:=_outside_hit_distance(yellow_point)
	if minf(red,yellow)>32.0: return -1
	# A giant silhouette can overlap both circles. Tie-break by the actual
	# character position so a deliberate approach to yellow cannot close.
	if is_equal_approx(red,yellow):
		return 0 if _outside_pos.distance_to(red_point)<=_outside_pos.distance_to(yellow_point) else 1
	return 0 if red<yellow else 1

func _return_position_is_safe(point:Vector2,height:float,require_visible:bool=true) -> bool:
	var a=world.actor
	if not point.is_finite() or world._entity_location(point)!=(_outside_location if outside else a.location_id):return false
	var projected: Vector2=game_viewport.get_canvas_transform()*(point-Vector2(0,height))
	if require_visible and not Rect2(Vector2.ZERO,game_viewport.size).grow(-5.0).has_point(projected): return false
	if not a.motion._has_support(point,height,a.surfaces,true) or not a.fits_walls_at(point,height,a.foot_radius()) or not a._is_dry(point,height): return false
	for id in world.entities.list_ids():
		var other=world.entities.get_entity(id)
		if other==a or other.stowed or world._entity_location(other.position)!=world._entity_location(point): continue
		if height < other.motion.elevation+other.body_height() and other.motion.elevation < height+a.body_height() and other.position.distance_to(point) < a.foot_radius()+other.foot_radius()+1.0: return false
	return true

func safe_return_anchor(require_visible:bool=true) -> Vector2:
	# Other creatures may now move into the old return spot. Prefer it, then
	# choose the nearest valid dry support rather than overlapping a body.
	if _return_position_is_safe(_outside_anchor,_outside_height,require_visible): return _outside_anchor
	for radius:float in [18.0,36.0,54.0,80.0,120.0,180.0,260.0,360.0,500.0,700.0]:
		for i in 24:
			var point:=_outside_anchor+Vector2.from_angle(i*TAU/24.0)*radius
			if _return_position_is_safe(point,_outside_height,require_visible): return point
	return Vector2.INF

func _return_from_outside(allow_reframe:bool=false) -> void:
	if not outside: return
	var at:=safe_return_anchor()
	if not at.is_finite() and allow_reframe:
		# HOME remains an emergency route even if a narrow resized viewport has
		# no walkable ground. Restore an actual valid support, not a clone.
		at=safe_return_anchor(false)
		if at.is_finite():
			world.cam.position=at-Vector2(0,world.actor.body_height()*.28)
			world.cam.reset_smoothing()
	if not at.is_finite(): return
	world.moon.reparent(world.actor,false)
	world.moon.position=Vector2.ZERO
	world.moon.scale=_inside_visual_scale
	world.moon.rotation=0.0
	world.moon.show()
	world.actor.position=at
	world.actor.location_id=world._entity_location(at)
	world.actor.motion.reset_on_surface(at,_outside_height)
	world.actor.set_stowed(false)
	world.actor.velocity=Vector2.ZERO
	world.actor._impulse_velocity=Vector2.ZERO
	world.reset_player_travel_trace()
	world.utility_artifacts.portals.forget_traveler(world.actor)
	world.moon.show_pose(Vector2.ZERO,0.0,false,_outside_height)
	world.hud.show()
	_outside_layer.hide()
	_void_layer.hide()
	outside=false
	in_meta_test_space=false
	_tear_fall=-1.0
	_previous_inside=false
	if closed:
		closed=false
		_layout()
	if minimized: restore_window()
	get_tree().paused=_outside_return_pause
	frame.grab_focus()

func _paint_clipped_cursor() -> void:
	if not _cursor_clipped or is_instance_valid(_hires_cursor): return
	var p:=_clipped_pointer
	var pts:=PackedVector2Array([p,p+Vector2(0,19),p+Vector2(5,14),p+Vector2(10,22),p+Vector2(13,20),p+Vector2(8,12),p+Vector2(17,12)])
	_cursor_overlay.draw_colored_polygon(pts,Color("#fff6ff"))
	pts.append(p)
	_cursor_overlay.draw_polyline(pts,Color("#67428b"),1.8,true)

func _update_clipped_pointer(event: InputEventMouse) -> bool:
	var constrained:=display_mode==WINDOWED and not desktop_unlocked() and not minimized and not closed
	_cursor_clipped=constrained and not game_rect().has_point(event.position)
	if _cursor_clipped:
		var r:=game_rect().grow(-5)
		_clipped_pointer=event.position.clamp(r.position,r.end)
	_cursor_overlay.queue_redraw()
	if _cursor_clipped and Rect2(Vector2.ZERO,size).has_point(event.position):
		if not _cursor_hidden_by_shell and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE:
			Input.mouse_mode=Input.MOUSE_MODE_HIDDEN
			_cursor_hidden_by_shell=true
	else: _release_virtual_pointer()
	return _cursor_clipped

func _release_virtual_pointer() -> void:
	if _cursor_hidden_by_shell:
		Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		_cursor_hidden_by_shell=false
	_cursor_clipped=false
	if is_instance_valid(_cursor_overlay): _cursor_overlay.queue_redraw()

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT:
		if is_instance_valid(world) and world.wand_projection.phantom_active():world.wand_projection.end_phantom()
		if is_instance_valid(world):world._release_eye_hold()
		if cursor_drag.active or cursor_drag.pending:cursor_drag.cancel()
		_stop_window_drag()
		if is_instance_valid(frame): _last_frame_position=frame.position
		_window_velocity=Vector2.ZERO
		_release_virtual_pointer()

func _exit_tree() -> void:
	_release_virtual_pointer()

func _input(event: InputEvent) -> void:
	if is_instance_valid(world) and world.wand_projection.phantom_active():
		world.wand_projection.route(event)
		get_viewport().set_input_as_handled()
		return
	# A physical eye release cannot be swallowed by a virtual desktop,
	# dialog, minimized game or a focused shell control.
	if is_instance_valid(world) and event is InputEventKey and not event.pressed and world._event_key(event)==world.Controls.EYES and world._eyes_held:
		world._release_eye_hold()
		get_viewport().set_input_as_handled()
		return
	# No shell drag, resize or application switch while its game is executing
	# an absence transaction. ESC retains the usual cancellation path.
	if is_instance_valid(world) and is_instance_valid(world.utility_artifacts) and world.utility_artifacts.time_forward.active():
		if event is InputEventKey:super._input(event)
		get_viewport().set_input_as_handled()
		return
	if cursor_drag.route(event):
		get_viewport().set_input_as_handled()
		return
	if outside and event is InputEventKey and (desktop.is_app_open() or desktop.is_menu_open()):
		if event.pressed and not event.echo and (event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode)==KEY_ESCAPE:
			if desktop.is_app_open(): desktop.close_app()
			else: desktop.close_menu()
			get_viewport().set_input_as_handled()
		return # Luna does not walk or interact through game dialogs.
	if outside and event is InputEventKey and world._pause_menu.visible:
		super._input(event)
		return
	if outside and event is InputEventKey:
		if event.pressed and not event.echo:
			var key: Key=event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode
			if key==KEY_HOME: _return_from_outside(true)
			elif key==KEY_E: _outside_interact()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouse and is_instance_valid(world):
		if in_meta_test_space or _tear_fall>=0.0:
			get_viewport().set_input_as_handled()
			return
		if _update_clipped_pointer(event):
			# The virtual window clamps the visible pointer and consumes the
			# native mouse event. A release must nevertheless unwind any
			# world gesture owned by that physical button, not keep a beam
			# pulling a body (or spending mana) until the pointer returns.
			if (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed) or (event is InputEventMouseMotion and not (event.button_mask&MOUSE_BUTTON_MASK_LEFT)):
				_leave_game_pointer()
			get_viewport().set_input_as_handled()
			return
		if _resizing_window:
			if event is InputEventMouseMotion: _resize_window(_resize_extent+event.position-_resize_start)
			elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
				_resizing_window=false
			get_viewport().set_input_as_handled()
			return
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed \
				and desktop_unlocked() and display_mode==WINDOWED and not closed and not minimized \
				and _resize_rect().has_point(event.position) and not desktop.is_app_open() and not desktop.is_menu_open():
			_leave_game_pointer()
			_resizing_window=true
			_resize_start=event.position
			_resize_extent=frame.size
			get_viewport().set_input_as_handled()
			return
		if _dragging_window:
			if event is InputEventMouseMotion:
				_move_window(event.position-_drag_grab)
			elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
				_stop_window_drag()
			get_viewport().set_input_as_handled()
			return
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed \
				and desktop_unlocked() and display_mode==WINDOWED and not closed and not minimized \
				and title_bar.get_global_rect().has_point(event.position) and event.position.x>title_bar.position.x+94 \
				and not desktop.is_app_open() and not desktop.is_menu_open():
			_leave_game_pointer()
			_dragging_window=true
			_drag_grab=event.position-frame.position
			get_viewport().set_input_as_handled()
			return
	if closed:
		if event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE: reopen_window()
		return
	if is_instance_valid(_title_menu):
		return
	if is_instance_valid(desktop) and desktop.is_menu_open():
		if event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode)==KEY_ESCAPE:
			desktop.close_menu()
			get_viewport().set_input_as_handled()
		return # The menu's GUI has focus; never forward its keys into the game.
	if is_instance_valid(desktop) and desktop.is_app_open():
		if event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode)==KEY_ESCAPE:
			desktop.close_app()
			get_viewport().set_input_as_handled()
		return # The close confirmation receives normal input; the game does not.
	if minimized:
		if event is InputEventKey and event.pressed and not event.echo and (event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode)==KEY_ESCAPE:
			restore_window()
			get_viewport().set_input_as_handled()
		return
	super._input(event)


func _setup_window_buttons() -> void:
	# Three familiar colored circles, entirely fictional actions inside Eternia.
	var actions: Array[Callable]=[_confirm_close,minimize_window,func():set_display_mode("FULLSCREEN")]
	var labels := ["Закрыть игру","Свернуть","Развернуть"]
	for i in 3:
		var button:=Button.new()
		button.tooltip_text=labels[i]
		button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		button.focus_mode=Control.FOCUS_NONE
		for state in ["normal","hover","pressed","focus","disabled"]:
			button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		title_bar.add_child(button)
		button.draw.connect(_paint_window_button.bind(button,i))
		button.mouse_entered.connect(button.queue_redraw)
		button.mouse_exited.connect(button.queue_redraw)
		button.pressed.connect(actions[i])
		window_buttons.append(button)

func _paint_window_button(button: Button,index: int) -> void:
	var c:=button.size*.5
	var colors := [Color("#f08ca7"),Color("#ffd574"),Color("#88dfbd")]
	var rims := [Color("#c46c8e"),Color("#c9a653"),Color("#56b394")]
	var ink:=Color("#6f487d")
	button.draw_circle(c,9.5,rims[index],true,-1,true)
	button.draw_circle(c,8.5,colors[index],true,-1,true)
	var luna_close:=index==_outside_window_button()
	if luna_close: button.draw_arc(c,11.0,0.0,TAU,32,Color("#fff6c2"),2.0,true)
	if not button.is_hovered() and not button.is_pressed() and not luna_close: return
	match index:
		0:
			button.draw_line(c-Vector2(3.0,3.0),c+Vector2(3.0,3.0),ink,1.8,true)
			button.draw_line(c+Vector2(-3.0,3.0),c+Vector2(3.0,-3.0),ink,1.8,true)
		1: button.draw_line(c-Vector2(4,0),c+Vector2(4,0),ink,1.8,true)
		2: button.draw_rect(Rect2(c-Vector2(3.5,3.5),Vector2(7,7)),ink,false,1.5)

func minimize_window(by_luna: bool=false) -> void:
	if is_instance_valid(world) and world.wand_projection.phantom_active():world.wand_projection.end_phantom()
	if cursor_drag.pending or cursor_drag.active:cursor_drag.cancel()
	if minimized or closed or display_mode!=WINDOWED or not is_instance_valid(world) or not (desktop_unlocked() or (outside and by_luna)): return
	if desktop.is_menu_open(): desktop.close_menu()
	if desktop.is_app_open(): desktop.close_app()
	_leave_game_pointer()
	if not outside:world.cancel_shell_capture()
	_minimize_previous_pause=get_tree().paused
	get_tree().paused=true
	minimized=true
	_layout()

func restore_window() -> void:
	if not minimized: return
	minimized=false
	get_tree().paused=_minimize_previous_pause
	_layout()
	frame.grab_focus()

func set_display_mode(mode: String) -> bool:
	if mode not in [FULLSCREEN,WINDOWED]: return false
	if cursor_drag.pending or cursor_drag.active:cursor_drag.cancel()
	if outside: return false
	if minimized: restore_window()
	if closed: return false
	if mode!=display_mode and is_instance_valid(world):world.cancel_shell_capture()
	_stop_window_drag()
	_window_offset=Vector2.ZERO
	_release_virtual_pointer()
	return super.set_display_mode(mode)

func _confirm_close() -> void:
	if desktop_unlocked(): desktop.confirm_close()

func close_virtual_game(by_luna: bool=false) -> bool:
	if is_instance_valid(world) and world.wand_projection.phantom_active():world.wand_projection.end_phantom()
	if cursor_drag.pending or cursor_drag.active:cursor_drag.cancel()
	if not (desktop_unlocked() or (outside and by_luna)) or closed or not world.save_meadow_profile(): return false
	_stop_window_drag()
	_leave_game_pointer()
	closed=true
	get_tree().paused=true
	_layout()
	return true

func reopen_window() -> void:
	if not closed: return
	closed=false
	_layout()
	if outside:
		get_tree().paused=false
		return
	# The original running world remains paused while the ordinary title is shown.
	# Continue reuses the saved instance; a new game is a separate explicit choice.
	_title_menu=Menu.new()
	_title_menu.title_mode=true
	_title_menu.has_profile=true
	_title_menu.virtual_title=true
	add_child(_title_menu)
	_title_menu.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_title_menu.configure_virtual_display(func()->String:return display_mode,set_display_mode)
	_title_menu.position=frame.position
	_title_menu.size=frame.size
	_title_menu.load_requested.connect(_continue_virtual_game)
	_title_menu.start_requested.connect(func():
		get_tree().paused=false
		get_tree().change_scene_to_file.call_deferred(scene_file_path))
	_title_menu.exit_requested.connect(func():
		_title_menu.queue_free()
		_title_menu=null
		closed=true
		_layout())

func _continue_virtual_game() -> void:
	if not is_instance_valid(_title_menu): return
	_title_menu.queue_free()
	_title_menu=null
	get_tree().paused=false
	if world._pause_menu.visible: world._resume_meadows()
	frame.grab_focus()
