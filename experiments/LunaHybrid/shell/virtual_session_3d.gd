extends Control
## Real virtual desktop host: the *same* 3D world, physics, HUD and all
## identities live in one SubViewport. No second world or fake UI.
## Adaptation of the approved F6 meadow_display_shell + desktop chrome.
const FULLSCREEN:="FULLSCREEN"
const WINDOWED:="WINDOWED"
const WorldScene=preload("res://meadow.tscn")
const Desktop=preload("res://shell/virtual_desktop_3d.gd")
const Prefs=preload("res://shell/display_preferences_3d.gd")
const Pixel=preload("res://assets/meadows_slice/ui/font/Pixel.ttf")
const Cursor=preload("res://assets/ui/cursor/prism.png")
class PointerFrame extends SubViewportContainer:
	func _propagate_input_event(event:InputEvent)->bool:return not event is InputEventKey
@export var preferences_path:=Prefs.PATH
@export var developer_demo:=true
@export var meadow_cat_enabled:=false
@export var kitten_family:=false
signal display_mode_changed(mode:String)
var profile_staging:=false
var world:Node3D
var display_mode:=FULLSCREEN
var frame:SubViewportContainer
var game_viewport:SubViewport
var title_bar:Control
var desktop:Control
var window_buttons:Array[Button]=[]
var minimized:=false
var previous_pause:=false
var window_extent:=Vector2.ZERO
var window_offset:=Vector2.ZERO
var dragging:=false
var resizing:=false
var grab:=Vector2.ZERO
var resize_origin:=Vector2.ZERO
var resize_extent:=Vector2.ZERO
var resize_handle:Control
var cursor_overlay:Control
var cursor_clipped:=false
var cursor_hidden:=false
var clipped_pointer:=Vector2.ZERO
var alpha:=preload("res://shell/alpha_desktop_3d.gd").new()
var frame_runtime:=preload("res://shell/frame_runtime_3d.gd").new()
var creature_drag_overlay:=preload("res://shell/creature_drag_overlay_3d.gd").new()
var flat_drag_overlay:=preload("res://shell/flat_item_drag_overlay_3d.gd").new()
var window_inertia:=preload("res://mechanics/window_inertia_3d.gd").new()

func _ready():
	process_mode=Node.PROCESS_MODE_ALWAYS
	process_physics_priority=-10
	window_inertia.setup(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);mouse_filter=Control.MOUSE_FILTER_STOP
	frame=PointerFrame.new();frame.name="GameFrame";frame.stretch=true;frame.mouse_filter=Control.MOUSE_FILTER_STOP;frame.focus_mode=Control.FOCUS_ALL
	frame.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR;add_child(frame)
	game_viewport=SubViewport.new();game_viewport.name="GameViewport"
	game_viewport.world_3d=World3D.new();game_viewport.world_2d=World2D.new()
	game_viewport.msaa_3d=get_viewport().msaa_3d
	game_viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	game_viewport.process_mode=Node.PROCESS_MODE_ALWAYS
	frame.add_child(game_viewport)
	desktop=Desktop.new();add_child(desktop);move_child(desktop,0);desktop.setup(self,preferences_path)
	title_bar=Control.new();title_bar.mouse_filter=Control.MOUSE_FILTER_STOP;add_child(title_bar);title_bar.draw.connect(_paint_title)
	_setup_window_buttons()
	resize_handle=Control.new();resize_handle.mouse_filter=Control.MOUSE_FILTER_IGNORE;add_child(resize_handle);resize_handle.draw.connect(_paint_resize)
	cursor_overlay=Control.new();cursor_overlay.mouse_filter=Control.MOUSE_FILTER_IGNORE;cursor_overlay.z_index=20;add_child(cursor_overlay);cursor_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);cursor_overlay.draw.connect(_paint_cursor)
	frame.mouse_exited.connect(_frame_mouse_exit)
	mouse_exited.connect(_release_clip)
	resized.connect(_layout)
	display_mode=FULLSCREEN if profile_staging else Prefs.read_mode(preferences_path)
	_layout()
	# Explicit developer launch switch. A staged profile always follows its own
	# saved variant and ignores this live launch switch.
	if not profile_staging and OS.get_cmdline_user_args().has("--kittens"):kitten_family=true
	if not profile_staging and OS.get_cmdline_user_args().has("--meadow-cat"):meadow_cat_enabled=true
	world=WorldScene.instantiate();world.shell_host=self;world.profile_staging=profile_staging;world.developer_demo=developer_demo;world.meadow_cat_enabled=meadow_cat_enabled;world.kitten_family=kitten_family;world.process_mode=Node.PROCESS_MODE_PAUSABLE
	game_viewport.add_child(world)
	frame_runtime.setup(self)
	alpha.setup(self)
	creature_drag_overlay.setup(self)
	flat_drag_overlay.setup(self)
	world.gameplay.hud.pause_menu.configure_virtual_display(func()->String:return display_mode,set_display_mode)
	frame.grab_focus();_refresh_rights()

func game_rect()->Rect2:return Rect2(frame.position,frame.size) if is_instance_valid(frame) else Rect2()
func desktop_unlocked()->bool:
	return is_instance_valid(world) and is_instance_valid(world.gameplay) and not bool(world.gameplay.direct_hack.flags.get("WINDOW_LIMIT",true)) and world.gameplay.wands.hack_wand_developer()
func _refresh_rights():
	var allowed:=desktop_unlocked() or minimized
	if desktop.interaction_enabled!=allowed:desktop.set_interaction_enabled(allowed)
	for i in window_buttons.size():window_buttons[i].disabled=i==0 or not allowed
	if not allowed:dragging=false;resizing=false;window_inertia.reset()
	if allowed and cursor_hidden:_release_clip()
	if is_instance_valid(resize_handle):resize_handle.queue_redraw()
func _process(_dt:float):
	if is_instance_valid(world):_refresh_rights();alpha.refresh();flat_drag_overlay.sync()
func _physics_process(dt:float):
	window_inertia.step(dt)
	alpha.window_shake.step(dt)
	if alpha.owns_outside():alpha.step(dt)
	else:frame_runtime.step(dt)
func _clamp_extent(extent:Vector2)->Vector2:
	var maximum:Vector2=(size-Vector2(28,94)).max(Vector2(1,1))
	var minimum:Vector2=(size*Vector2(.46,.43)).min(maximum)
	return extent.clamp(minimum,maximum).round()
func _clamp_window(at:Vector2)->Vector2:
	return Vector2(clampf(at.x,16.,maxf(16.,size.x-frame.size.x-12.)),clampf(at.y,82.,maxf(82.,size.y-frame.size.y-12.))).round()
func _home_position()->Vector2:
	return Vector2(roundf(size.x-frame.size.x-size.x*.06),roundf((size.y-frame.size.y)*.5+15.))
func _layout():
	window_inertia.reset()
	if not is_instance_valid(frame) or not is_instance_valid(title_bar):return
	if is_instance_valid(world):cancel_world_capture()
	var extent:=size.floor()
	if display_mode==WINDOWED:
		var available:Vector2=(extent*Vector2(.76,.77)).floor()-Vector2(0,30)
		frame.size=_clamp_extent(window_extent if window_extent!=Vector2.ZERO else available)
		frame.position=_clamp_window(_home_position()+window_offset)
		title_bar.position=frame.position-Vector2(0,30);title_bar.size=Vector2(frame.size.x,30)
	else:
		frame.position=Vector2.ZERO;frame.size=extent
	frame.visible=not minimized
	game_viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS if not minimized else SubViewport.UPDATE_DISABLED
	title_bar.visible=display_mode==WINDOWED and not minimized
	title_bar.queue_redraw()
	desktop.present(game_rect(),display_mode==WINDOWED,minimized)
	_place_resize()
	frame_runtime.layout()
	alpha.layout()
	queue_redraw()
func _place_resize():
	if not is_instance_valid(resize_handle):return
	resize_handle.position=game_rect().end-Vector2(4,4);resize_handle.size=Vector2(14,14)
	resize_handle.visible=display_mode==WINDOWED and not minimized;resize_handle.queue_redraw()
func _move_window(at:Vector2):
	var old:Vector2=frame.position
	frame.position=_clamp_window(at);window_offset+=frame.position-old
	if dragging and window_inertia.permitted():window_inertia.add_title_motion(frame.position-old)
	else:window_inertia.reset()
	title_bar.position=frame.position-Vector2(0,30)
	desktop.present(game_rect(),true,false);_place_resize()
func _resize_window(extent:Vector2):
	window_inertia.reset()
	var old:Vector2=frame.position
	window_extent=_clamp_extent(extent);frame.size=window_extent
	frame.position=_clamp_window(old);window_offset=frame.position-_home_position()
	title_bar.position=frame.position-Vector2(0,30);title_bar.size=Vector2(frame.size.x,30);title_bar.queue_redraw()
	desktop.present(game_rect(),true,false);_place_resize()
func set_display_mode(mode:String)->bool:
	if profile_staging:return false
	if mode not in [FULLSCREEN,WINDOWED]:return false
	if frame_runtime.outside:return false
	if minimized:restore_window()
	if mode==display_mode:return true
	cancel_world_capture();_release_clip();dragging=false;resizing=false
	display_mode=mode;window_offset=Vector2.ZERO
	_layout();Prefs.write_mode(mode,preferences_path);frame.grab_focus()
	display_mode_changed.emit(mode);return true
func minimize_window(by_luna:=false):
	if profile_staging:return
	if minimized or display_mode!=WINDOWED or not (desktop_unlocked() or by_luna and frame_runtime.outside):return
	if desktop.is_menu_open():desktop.close_menu()
	cancel_world_capture();_release_clip();dragging=false;resizing=false
	previous_pause=get_tree().paused;get_tree().paused=true;minimized=true
	_layout();_refresh_rights()
func restore_window():
	if not minimized:return
	minimized=false;get_tree().paused=previous_pause
	_layout();_refresh_rights();frame.grab_focus()
# Alpha is a real foreground window, not a second destination for fauna.
# The same game screen/world coordinates are used even outside the frame.
func creature_drag_alpha_rect()->Rect2:
	if not is_instance_valid(alpha.window) or not alpha.window.visible or alpha.owns_outside():return Rect2()
	return alpha.window.get_global_rect()
func creature_drag_alpha_blocks(screen:Vector2)->bool:
	var r:=creature_drag_alpha_rect()
	if not r.has_area() or not screen.is_finite():return false
	var outer:=game_rect().position+screen*game_rect().size/Vector2(game_viewport.size)
	return alpha.contains(outer) or r.has_point(outer)
func _creature_pointer_local(event:InputEventMouse)->InputEventMouse:
	var e:=event.duplicate() as InputEventMouse
	var scale_factor:=Vector2(game_viewport.size)/game_rect().size
	e.position=(event.position-game_rect().position)*scale_factor;e.global_position=e.position
	if e is InputEventMouseMotion:e.relative*=scale_factor
	return e
func _route_creature_capture(event:InputEventMouse)->bool:
	var d:Node=world.gameplay.direct_hack
	if d.creature_returning():return d.route_world(_creature_pointer_local(event))
	if not creature_drag_alpha_rect().has_area() or not d.creature_pointer_owned():return false
	# Forward a held gesture before the Alpha UI can consume its release.
	var e:=_creature_pointer_local(event)
	if e is InputEventMouseButton and not e.pressed and not d.dragging_creature() and creature_drag_alpha_blocks(e.position):e.canceled=true
	return d.route_world(e)
func _frame_mouse_exit():
	if not is_instance_valid(world) or frame_runtime.outside:return
	var d:Node=world.gameplay.direct_hack
	if d.creature_returning() or creature_drag_alpha_rect().has_area() and d.creature_pointer_owned():return
	if not frame_runtime.solid and desktop_unlocked() and bool(d.flags.DRAG_PLAYER) and (d.dragging_player() or d.mouse_candidate.get("body")==world.player):return
	if _ui_item_captured():return
	cancel_world_capture()
func cancel_world_capture():
	if not is_instance_valid(world) or not is_instance_valid(world.gameplay):return
	var g:Node=world.gameplay
	g.cancel_pointer();g.click_goal=Vector3.INF;g.click_run=false;g.magic_held=false;g.mouse_pos=Vector2.INF
	g.direct_hack.e_down=false
	g.inventory.cancel_drag();g.pockets._cancel_gestures()
	g.hud._cancel_compass_drag();g.hud._cancel_hourglass_drag(true)
	g.hud.hud.cancel_wheel_press();g.hud._owns_click=false
	if is_instance_valid(g.eyes):g.eyes.release()
	if is_instance_valid(g.phantom_wand) and g.phantom_wand.active():g.phantom_wand.held.clear()
func _release_clip():
	if cursor_hidden:
		if Input.mouse_mode==Input.MOUSE_MODE_HIDDEN:Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
		cursor_hidden=false
	cursor_clipped=false
	if is_instance_valid(cursor_overlay):cursor_overlay.queue_redraw()
func _clip_pointer(event:InputEventMouse)->bool:
	var constrained:=display_mode==WINDOWED and not desktop_unlocked() and not minimized
	cursor_clipped=constrained and not game_rect().has_point(event.position)
	if cursor_clipped and Rect2(Vector2.ZERO,size).has_point(event.position):
		var r:=game_rect().grow(-5.);clipped_pointer=event.position.clamp(r.position,r.end)
		if not cursor_hidden and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE:
			Input.mouse_mode=Input.MOUSE_MODE_HIDDEN;cursor_hidden=true
		cursor_overlay.queue_redraw();cancel_world_capture();return true
	_release_clip();return false
# Captured 2D inventory icons cannot drop into a different app or desktop.
# The same original inventory transaction stays owned through release.
func _ui_item_captured()->bool:
	if not is_instance_valid(world) or frame_runtime.outside:return false
	var g:Node=world.gameplay
	return not g.inventory.dragging_id.is_empty() or not g.pockets.drag.is_empty() and int(g.pockets.drag.get("slot",-1))>=0
func _route_ui_item_capture(event:InputEventMouse)->bool:
	if not _ui_item_captured():return false
	var foreign:=not game_rect().has_point(event.position) or alpha.window.visible and alpha.window.get_global_rect().has_point(event.position)
	if not foreign:return false
	var g:Node=world.gameplay
	if not desktop_unlocked() and not game_rect().has_point(event.position):
		if not g.inventory.dragging_id.is_empty():g.inventory._return_to_origin()
		elif not g.pockets.drag.is_empty():g.pockets._finish_drag(Vector2(-1,-1))
		g.inventory.cancel_drag();g.pockets._cancel_gestures()
		return false # the ordinary cursor-limit path still owns the screen edge
	if event is InputEventMouseMotion:
		if not event.button_mask&MOUSE_BUTTON_MASK_LEFT:
			g.inventory.cancel_drag();g.pockets._cancel_gestures()
		else:
			var local:=_creature_pointer_local(event).position
			if not g.inventory.dragging_id.is_empty():
				g.hud.physical_drag.retarget("tool",local)
			else:g.hud.physical_drag.retarget("pocket",local)
		return true
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
		if not event.canceled:
			if not g.inventory.dragging_id.is_empty():g.inventory._return_to_origin()
			elif not g.pockets.drag.is_empty():g.pockets._finish_drag(Vector2(-1,-1))
		g.inventory.cancel_drag();g.pockets._cancel_gestures()
		return true
	return true
func _input(event:InputEvent):
	if profile_staging:return
	if not is_instance_valid(world):return
	# White Void owns native game input, not hacked cursor/world transfers.
	if is_instance_valid(world.temporal_realm) and world.temporal_realm.busy() and event is InputEventMouse and game_rect().has_point(event.position) and not dragging and not resizing:return
	# In-world authored dialogue captures input only outside the temporal realm.
	if is_instance_valid(world.gameplay) and is_instance_valid(world.gameplay.dialogue) and world.gameplay.dialogue.active() and not (is_instance_valid(world.temporal_realm) and world.temporal_realm.busy()):
		if event is InputEventMouse:
			if game_rect().has_point(event.position):game_viewport.push_input(_creature_pointer_local(event),true)
		else:game_viewport.push_input(event,true)
		get_viewport().set_input_as_handled();return
	if is_instance_valid(world.gameplay) and is_instance_valid(world.gameplay.time_forward) and world.gameplay.time_forward.active():get_viewport().set_input_as_handled();return
	if event is InputEventMouse and _route_creature_capture(event):get_viewport().set_input_as_handled();return
	if alpha.owns_outside() and alpha.route(event):get_viewport().set_input_as_handled();return
	if event is InputEventMouse:
		if frame_runtime.route_pointer(event):get_viewport().set_input_as_handled();return
		if _route_ui_item_capture(event):get_viewport().set_input_as_handled();return
		if _clip_pointer(event):get_viewport().set_input_as_handled();return
		if alpha.route(event):get_viewport().set_input_as_handled();return
		if dragging or resizing:
			if event is InputEventMouseMotion:
				if not event.button_mask&MOUSE_BUTTON_MASK_LEFT:dragging=false;resizing=false
				elif resizing:_resize_window(resize_extent+event.position-resize_origin)
				else:_move_window(event.position-grab)
			elif event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
				dragging=false;resizing=false
			get_viewport().set_input_as_handled();return
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed and display_mode==WINDOWED and not minimized and desktop_unlocked() and not desktop.is_menu_open():
			if resize_handle.get_global_rect().has_point(event.position):
				cancel_world_capture();window_inertia.reset();resizing=true;resize_origin=event.position;resize_extent=frame.size
				get_viewport().set_input_as_handled();return
			if title_bar.get_global_rect().has_point(event.position) and event.position.x>title_bar.position.x+94.:
				cancel_world_capture();dragging=true;grab=event.position-frame.position
				get_viewport().set_input_as_handled();return
		if frame_runtime.outside and game_rect().has_point(event.position):get_viewport().set_input_as_handled()
		return # Ordinary game mouse remains the native container route.
	if not event is InputEventKey:return
	if desktop.is_menu_open():
		if event.pressed and not event.echo and event.keycode==KEY_ESCAPE:desktop.close_menu();get_viewport().set_input_as_handled()
		return
	if frame_runtime.outside:
		if event.pressed and not event.echo:
			if event.keycode==KEY_HOME:frame_runtime.return_to_game(true,"HOME")
			elif event.keycode==KEY_E:frame_runtime.interact()
		get_viewport().set_input_as_handled();return
	if minimized:
		if event.pressed and not event.echo and event.keycode==KEY_ESCAPE:restore_window();get_viewport().set_input_as_handled()
		return
	game_viewport.push_input(event,true);get_viewport().set_input_as_handled()
func _notification(what:int):
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		alpha.cancel();frame_runtime.cancel_desktop_drag();cancel_world_capture();dragging=false;resizing=false;window_inertia.reset();_release_clip()
func _exit_tree():creature_drag_overlay.stop();_release_clip()
func _paint_cursor():
	if cursor_clipped:cursor_overlay.draw_texture(Cursor,clipped_pointer-Vector2(4,4))
func _paint_title():
	var rect:=Rect2(Vector2.ZERO,title_bar.size)
	var fill:=Desktop.rounded_style(Color("#fff0f8"),Color("#fff0f8"),11,0)
	fill.corner_radius_bottom_left=0;fill.corner_radius_bottom_right=0
	title_bar.draw_style_box(fill,rect);title_bar.draw_line(Vector2(0,rect.size.y-1),Vector2(rect.size.x,rect.size.y-1),Color("#d9b5ed"),1.2,true)
	title_bar.draw_string(Pixel,Vector2(100,Desktop.centered_baseline(rect.size.y*.5,16)),"LUNA: DEV MODE",HORIZONTAL_ALIGNMENT_LEFT,-1,16,Color("#71469e"))
func _setup_window_buttons():
	for i in 3:
		var button:=Button.new();button.position=Vector2(7+i*27,0);button.size=Vector2(27,30);button.focus_mode=Control.FOCUS_NONE
		button.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		for state in ["normal","hover","pressed","focus","disabled"]:button.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		title_bar.add_child(button);window_buttons.append(button)
		button.draw.connect(_paint_window_button.bind(button,i));button.mouse_entered.connect(button.queue_redraw);button.mouse_exited.connect(button.queue_redraw)
		# Virtual close requires real persisted profile/return. Do not fake it.
		if i==0:button.disabled=true
		elif i==1:button.tooltip_text="Свернуть";button.pressed.connect(minimize_window)
		else:button.tooltip_text="Развернуть";button.pressed.connect(func():set_display_mode(FULLSCREEN))
func _paint_window_button(button:Button,index:int):
	var c:=button.size*.5
	var colors:=[Color("#f08ca7"),Color("#ffd574"),Color("#88dfbd")]
	var rims:=[Color("#c46c8e"),Color("#c9a653"),Color("#56b394")]
	var ink:=Color("#6f487d")
	button.draw_circle(c,9.5,rims[index],true,-1,true);button.draw_circle(c,8.5,colors[index],true,-1,true)
	if button.disabled or (not button.is_hovered() and not button.is_pressed()):return
	if index==1:button.draw_line(c-Vector2(4,0),c+Vector2(4,0),ink,1.8,true)
	elif index==2:button.draw_rect(Rect2(c-Vector2(3.5,3.5),Vector2(7,7)),ink,false,1.5)
func _paint_resize():
	if not desktop_unlocked():return
	for i:float in [3.,7.]:resize_handle.draw_line(Vector2(i,12),Vector2(12,i),Color("#ae87ca"),1.2,true)
