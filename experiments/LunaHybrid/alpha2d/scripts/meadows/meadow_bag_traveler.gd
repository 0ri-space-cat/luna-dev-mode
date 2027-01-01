extends RefCounted
## The backpack is still HUD, not an Entity. A deliberate unlocked-cursor
## drag of the real Luna into an empty solid cell magnifies that exact
## cell, temporarily gives it solid walls, and parks the ordinary world.
## No second player, inventory, scene address or permanent world geometry.
const Motion=preload("res://alpha2d/scripts/skeleton/elevation_motion_2d.gd")
const Sockets=preload("res://alpha2d/scripts/meadows/meadow_ability_sockets.gd")
const Travel=preload("res://alpha2d/scripts/meadows/meadow_travel.gd")
const WandPolicy=preload("res://alpha2d/scripts/runtime2d/wand_edit_policy_2d.gd")
const CELL_SIZE:=460.0
const DEFAULT_HP:=24
const MAX_HP:=100
const ZOOM_TIME:=.55
const FALL_TIME:=.72
const Portion=preload("res://alpha2d/scripts/skeleton/flask_portion_2d.gd")
const Magic=preload("res://alpha2d/scripts/skeleton/wand_magic_2d.gd")
const Controls=preload("res://alpha2d/ui/meadows_slice/meadow_controls.gd")
const WALL_LAYER:=1<<19
const WALL_HEIGHT:=100000.0
const THRESHOLD:=12.0
var w:Node
var hud_layer:CanvasLayer
var active_slot:=-1
var pending:=false
var dragging:=false
var _replaying:=false
var _press:Vector2
var _extent:Vector2
var _window_size:Vector2i
var _body:Node
var _ghost:Sprite2D
var _source_alpha:=1.0
var _cell:=Rect2(Vector2(22000,22000),Vector2.ONE*CELL_SIZE)
var _walls:Array[Dictionary]=[]
var _wall_nodes:Array[StaticBody2D]=[]
var _canvas:CanvasLayer
var _editor_canvas:CanvasLayer
var _toughness:Dictionary={}
var _pointer:=Vector2.ZERO
var _sample_pointer:=Vector2.ZERO
var _pointer_speed:=Vector2.ZERO
var _swing:=0.0
var _swing_speed:=0.0
var _ghost_pivot:=Vector2.ZERO
var _ghost_foot_offset:=Vector2.ZERO
var _settle_slot:=-1
var _settle_age:=0.0
var _settle_from_scale:=Vector2.ONE
var _settle_from_angle:=0.0
var _settle_from_position:=Vector2.ZERO
var _ghost_base:=Vector2.ONE
var _ghost_small:=Vector2.ONE
var _inner:=Rect2()
var _fall_age:=0.0
var _fall_start:=Vector2.ZERO
var _fall_scale:=1.0
var _aim:=Vector2.ZERO
var magic_held:=false
var _drink_slot:=-1
var _drink_hold:=-1.0
var _potion:Portion
var _last_damage_age:=0.0
var _inventory_projection:Node2D
var _origin:Dictionary={}
var _previous:=Vector2.ZERO
var _gait:=0.0
var _zoom_age:=0.0
var _jump_down:=false
var _leaving:=false
var _last_layout:=Vector2.ZERO

func setup(world:Node,layer:CanvasLayer)->void:
	w=world
	hud_layer=layer

func active()->bool:return active_slot>=0
func busy()->bool:return active() or pending or dragging

func _eligible()->bool:
	if active() or not is_instance_valid(w.actor) or not w.hud.bag_open or w.window_limit or not w.can_pick_advanced() or not w._profile_quiet(false,true):return false
	if not Travel.available(w,w.actor) or not w._can_use_scene_controls() or not w.observer.luna_eyes_open or w._underside_figure_active or w.hud.catalog_open or w.hud.surveying or w._pane_motion.dragging:return false
	if w.actor.root_remaining>0 or w.actor.sink_remaining>0 or w.actor.foot_radius()>CELL_SIZE*.18 or float(w.actor.get_parameter("speed"))<=0.01:return false
	if not w.actor._is_dry(w.actor.position,w.actor.motion.elevation):return false
	if not w.actor.motion._has_support(w.actor.position,w.actor.motion.elevation,w.actor.surfaces,true):return false
	if is_instance_valid(w.meta_host) and (w.meta_host.outside or w.meta_host.closed or w.meta_host.minimized or w.meta_host._dragging_window or w.meta_host._resizing_window):return false
	if (is_instance_valid(w.notebook) and w.notebook.has_focus_mode()) or (is_instance_valid(w.remote) and w.remote.has_focus_mode()) or (is_instance_valid(w.diary) and w.diary.opened):return false
	return w.actor.location_id in [w.LevelID,w.Hud.LAKE_GEOMETRY.ID]

func _hit(point:Vector2)->bool:
	if not w.hud.hit(point).is_empty():return false
	var art:Sprite2D=w.moon._sprite
	if not is_instance_valid(art) or not art.is_visible_in_tree() or art.texture==null:return false
	var local:=art.get_global_transform_with_canvas().affine_inverse()*point
	if not Sockets.visible_bounds(art).grow(2.0).has_point(local):return false
	var other:Node=w._body_at_screen(point)
	return not is_instance_valid(other) or other==w.actor

func _gesture_valid()->bool:
	return _eligible() and w.actor==_body and w.get_viewport_rect().size==_extent and w.get_window().size==_window_size

func _drop_slot(point:Vector2)->int:
	var i:int=w._bag_slot_at(point)
	return i if i>=0 and w.backpack.slot_solid(i) and w.backpack.items[i].is_empty() else -1

func route(event:InputEvent)->bool:
	if _replaying:return false
	if active():return _room_input(event)
	if pending or dragging:
		if _settle_slot>=0:
			if event is InputEventKey and event.pressed:cancel_drag()
			return true
		if not _gesture_valid():
			cancel_drag()
			return event is InputEventMouse
		if event is InputEventKey and event.pressed and not event.echo:
			cancel_drag()
			return false
		if event is InputEventMouseMotion:
			if (event.button_mask&MOUSE_BUTTON_MASK_LEFT)==0:
				cancel_drag()
				return true
			if not dragging and event.position.distance_to(_press)>=THRESHOLD:
				if not _hit(_press):
					cancel_drag()
					return true
				_begin_ghost()
			if dragging:_move_ghost(event.position)
			return true
		if event is InputEventMouseButton:
			if event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
				var was_drag:=dragging
				var slot:=_drop_slot(event.position)
				var press:=_press
				if was_drag and slot>=0 and is_instance_valid(_ghost):
					# A fast release still completes the shrink, without a pop.
					_settle_slot=slot
					_settle_age=0.0
					_settle_from_scale=_ghost.scale
					_settle_from_angle=_ghost.rotation
					_settle_from_position=_ghost.position
					return true
				cancel_drag()
				if not was_drag:
					_replaying=true
					for down in [true,false]:
						var click:=InputEventMouseButton.new()
						click.button_index=MOUSE_BUTTON_LEFT
						click.position=press
						click.pressed=down
						w._input(click)
					_replaying=false
				return true
			if event.pressed:cancel_drag()
			return true
		return event is InputEventGesture
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and not event.double_click and not event.ctrl_pressed and not event.alt_pressed and not event.meta_pressed and not event.shift_pressed and _eligible() and _hit(event.position):
		_press=event.position
		_extent=w.get_viewport_rect().size
		_window_size=w.get_window().size
		_body=w.actor
		pending=true
		w.click_walk.cancel()
		return true
	return false

func _begin_ghost()->void:
	pending=false
	dragging=true
	var source:Sprite2D=w.moon._sprite
	_ghost=Sprite2D.new()
	_ghost.texture=source.texture
	_ghost.hframes=source.hframes
	_ghost.vframes=source.vframes
	_ghost.frame=source.frame
	_ghost.region_enabled=source.region_enabled
	_ghost.region_rect=source.region_rect
	_ghost.flip_h=source.flip_h
	_ghost.flip_v=source.flip_v
	_ghost.modulate=source.modulate
	_ghost.material=source.material
	_ghost.centered=source.centered
	var painted:Rect2=Sockets.visible_bounds(source)
	# Pivot is the crown of the existing painted head; the rest of the same
	# cel hangs below it. No character variant or duplicate physics actor.
	_ghost_pivot=painted.position+painted.size*Vector2(.50,.16)
	_ghost_foot_offset=source.to_local(w.actor.global_position)-_ghost_pivot
	_ghost.offset=source.offset-_ghost_pivot
	_ghost_base=source.get_global_transform_with_canvas().get_scale().abs()
	_ghost_small=source.global_scale.abs()
	_swing=0.0
	_swing_speed=0.0
	_pointer=_press
	_sample_pointer=_press
	_pointer_speed=Vector2.ZERO
	_ghost.scale=_ghost_base
	_ghost.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_ghost.z_index=85
	hud_layer.add_child(_ghost)
	_source_alpha=w.moon.modulate.a
	w.moon.modulate.a=0.0
	_ghost.position=_press

func _move_ghost(point:Vector2)->void:
	_pointer=point
	if is_instance_valid(_ghost):_ghost.position=point

func _present_ghost(dt:float)->void:
	if not is_instance_valid(_ghost):return
	if _settle_slot>=0:
		var index:=_settle_slot
		if not w.backpack.slot_solid(index) or not w.backpack.items[index].is_empty():
			cancel_drag()
			return
		var r:Rect2=w.hud.slot_visual_rect(index)
		_settle_age+=dt
		var t:=smoothstep(0.0,.12,_settle_age)
		_ghost.scale=_settle_from_scale.lerp(_ghost_small*(r.size.x*.81/CELL_SIZE),t)
		_ghost.rotation=lerpf(_settle_from_angle,0.0,t)
		_ghost.position=_settle_from_position.lerp(r.get_center(),t)
		if _settle_age>=.12:
			var foot:=_ghost.position+(_ghost_foot_offset*_ghost.scale)
			cancel_drag()
			enter(index,foot)
		return
	# Inertial pendulum: acceleration of the hand drives a damped angular
	# spring, independent of pointer event rate and monitor refresh rate.
	var velocity:=(_pointer-_sample_pointer)/maxf(.001,dt)
	_sample_pointer=_pointer
	var next:=_pointer_speed.lerp(velocity.limit_length(2400.0),1.0-exp(-dt*18.0))
	var acceleration:Vector2=(next-_pointer_speed)/maxf(.001,dt)
	_pointer_speed=next
	var steps:=maxi(1,ceili(dt*120.0))
	var h:=dt/steps
	for i in steps:
		var gravity:=clampf(31.0+acceleration.y*.007,12.0,55.0)
		_swing_speed+=(-gravity*sin(_swing)-7.0*_swing_speed+clampf(acceleration.x*.006,-90,90))*h
		_swing=clampf(_swing+_swing_speed*h,-.72,.72)
		# Vertical movement changes the apparent weight; it never stretches the cel.
	_ghost.rotation=_swing
	var nearest:=INF
	var target:=_ghost_base
	for i in w.hud.items.size():
		if not w.backpack.slot_solid(i) or not w.backpack.items[i].is_empty():continue
		var r:Rect2=w.hud.slot_visual_rect(i)
		var gap:=_pointer.distance_to(_pointer.clamp(r.position,r.end))
		if gap<nearest:
			nearest=gap
			target=_ghost_small*(r.size.x*.81/CELL_SIZE)
	var approach:=1.0-smoothstep(0.0,146.0,nearest)
	_ghost.scale=_ghost.scale.lerp(_ghost_base.lerp(target,approach),1.0-exp(-dt*21.0))

func cancel_drag()->void:
	if dragging and is_instance_valid(w.moon):w.moon.modulate.a=_source_alpha
	if is_instance_valid(_ghost):
		_ghost.hide()
		_ghost.queue_free()
	_ghost=null
	_settle_slot=-1
	_settle_age=0.0
	pending=false
	dragging=false
	_body=null

func enter(index:int,foot_screen:=Vector2.INF)->bool:
	magic_held=false
	if not _eligible() or index<0 or index>=w.hud.items.size() or not w.backpack.slot_solid(index) or not w.backpack.items[index].is_empty():return false
	var actor:Node=w.actor
	var anchor:Vector2=actor.position
	var height:float=actor.motion.elevation
	if is_instance_valid(w.meta_host) and not w.meta_host._return_position_is_safe(anchor,height,false):return false
	_origin={"parent":actor.get_parent(),"position":anchor,"location":actor.location_id,"motion":actor.motion,
		"surfaces":actor.surfaces.duplicate(),"walls":actor.walls.duplicate(),"water":actor.water_volumes.duplicate(),
		"step":actor.step_obstacle,"step2":actor.secondary_step_obstacle,"scope_mode":w.layer.process_mode,
		"actor_mode":actor.process_mode,"scale":actor.world_motion_scale,"wind":actor.environmental_wind,
		"gravity":actor.world_gravity_multiplier,"hud_pos":w.hud.position,"hud_scale":w.hud.scale,"hud_visible":w.hud.visible,"editor_parent":w.editor.get_parent(),
		"collision_mask":actor.collision_mask,"collision_layer":actor.collision_layer,
		"camera_transform":w.get_viewport().get_canvas_transform(),"camera_enabled":w.cam.enabled,"camera_view":w.get_viewport_rect().size,
		"fire_parent":w.fire.get_parent(),"fire_mode":w.fire.process_mode,"fire_bodies":w.fire.bodies.duplicate()}
	# The underlying live level is frozen, not replaced by an opaque matte.
	w.cam.enabled=false
	w.get_viewport().canvas_transform=_origin.camera_transform
	_drink_slot=w.hud.slot_selected
	_drink_hold=-1.0
	_aim=w.hud.slot_visual_rect(index).get_center()
	_last_damage_age=0.0
	active_slot=index
	_leaving=false
	_zoom_age=0.0
	_jump_down=false
	_last_layout=Vector2.ZERO
	_gait=0.0
	var painted:Rect2=w.moon._sprite.get_global_transform()*Sockets.visible_bounds(w.moon._sprite)
	var head:=clampf(anchor.y-painted.position.y,64.0,CELL_SIZE*.51)
	var sides:=clampf(maxf(anchor.x-painted.position.x,painted.end.x-anchor.x),actor.foot_radius(),CELL_SIZE*.24)
	var reserve:=maxf(0.0,head-actor.foot_radius()+18.0)
	# Foot contact sits inside the painted edge, with head and shoulders
	# reserved on top/sides. Jump is limited by the ceiling below.
	_inner=Rect2(_cell.position+Vector2(sides-actor.foot_radius()+6.0,reserve),
		Vector2(CELL_SIZE-2.0*(sides-actor.foot_radius()+6.0),CELL_SIZE-reserve-12.0))
	var r:Rect2=w.hud.slot_visual_rect(index).grow(-w.hud.slot_visual_rect(index).size.x*.095)
	var default_foot:=_cell.get_center()+Vector2(0,head*.50)
	_previous=_cell.position+(foot_screen-r.position)*CELL_SIZE/r.size.x if foot_screen.is_finite() else default_foot
	var inset:Rect2=_inner.grow(-actor.foot_radius()-8.0)
	_previous=_previous.clamp(inset.position,inset.end)
	w.click_walk.cancel()
	w.fire.cancel_windup()
	w._cancel_pointer_gesture()
	w._clear_target_preview()
	w.hud.slot_selected=_drink_slot if _drink_at(_drink_slot)!=null else -1
	w.hud.location_banner.hide()
	w.layer.process_mode=Node.PROCESS_MODE_DISABLED
	_canvas=CanvasLayer.new()
	_canvas.layer=7
	_canvas.name="InventoryProjection"
	w.add_child(_canvas)
	_editor_canvas=CanvasLayer.new()
	_editor_canvas.layer=8
	_editor_canvas.name="InventoryWandEditor"
	w.add_child(_editor_canvas)
	w.editor.reparent(_editor_canvas,false)
	# Repaint the same inventory cards in screen coordinates. Scaling the
	# full HUD CanvasGroup / draw-style-box commands culled their rims on
	# native GL; this is the exact shared plate painter, not new artwork.
	_inventory_projection=Node2D.new()
	_inventory_projection.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	hud_layer.add_child(_inventory_projection)
	hud_layer.move_child(_inventory_projection,0)
	_inventory_projection.draw.connect(_draw_inventory)
	w.hud.hide()
	actor.reparent(_canvas,false)
	w.fire.reparent(_canvas,false)
	w.fire.process_mode=Node.PROCESS_MODE_PAUSABLE
	w.fire.bodies.clear()
	w.fire.impact_clock=-1.0
	w.fire.fx.clear()
	w.fire._chamber_contact=Callable()
	actor.process_mode=Node.PROCESS_MODE_PAUSABLE
	actor.position=_previous
	actor.surfaces.assign([{"bounds":_cell,"height":0.0}])
	actor.walls.clear()
	w.invalidate_native_mask_rules()
	actor.water_volumes.clear()
	actor.step_obstacle=null
	actor.secondary_step_obstacle=null
	actor.motion=Motion.new()
	actor.motion.safe_margin=_origin.motion.safe_margin
	actor.motion.reset_on_surface(actor.position,0.0)
	actor.direction=Vector2.ZERO
	actor.velocity=Vector2.ZERO
	actor._impulse_velocity=Vector2.ZERO
	actor.sprinting=false
	actor.world_motion_scale=1.0
	actor.environmental_wind=Vector3.ZERO
	actor.world_gravity_multiplier=1.0
	actor.collision_layer=0 # transient footprint isolated from the parked world
	_make_walls()
	_sync_walls()
	actor._sync_projection()
	w.moon.show_pose(Vector2.ZERO,0.0,false,0.0)
	w.moon.body_visual_size=actor.body_size
	w.reset_player_travel_trace()
	_present_layout(0.0)
	return true

func _make_walls()->void:
	var t:=4.0
	var a:=_inner.position
	var b:=_inner.end
	var span:=_inner.size
	for r:Rect2 in [Rect2(a,Vector2(span.x,t)),Rect2(Vector2(a.x,b.y-t),Vector2(span.x,t)),Rect2(a,Vector2(t,span.y)),Rect2(Vector2(b.x-t,a.y),Vector2(t,span.y))]:
		_walls.append({"bounds":r,"height":WALL_HEIGHT,"layer":WALL_LAYER})
		var wall:=StaticBody2D.new()
		wall.position=r.get_center()
		wall.collision_mask=0
		wall.collision_layer=WALL_LAYER
		var collider:=CollisionShape2D.new()
		var shape:=RectangleShape2D.new()
		shape.size=r.size
		collider.shape=shape
		wall.add_child(collider)
		_canvas.add_child(wall)
		_wall_nodes.append(wall)

func _sync_walls()->void:
	if not active():return
	var solid:bool=w.backpack.slot_solid(active_slot)
	w.actor.walls.assign(_walls if solid else [])
	w.invalidate_native_mask_rules()
	for wall:StaticBody2D in _wall_nodes:wall.collision_layer=WALL_LAYER if solid else 0
	w.actor._update_wall_mask(w.actor.motion.elevation)

func screen_cell()->Rect2:
	if not active():return Rect2()
	var r:Rect2=w.hud.slot_visual_rect(active_slot)
	return Rect2(w.hud.position+r.position*w.hud.scale,r.size*w.hud.scale)

func _draw_inventory()->void:
	if active() and is_instance_valid(_inventory_projection):w.hud.draw_inventory_projection(_inventory_projection,w.hud.position,w.hud.scale.x)

func _present_layout(dt:float)->void:
	if not active():return
	var view:Vector2=w.get_viewport_rect().size
	_zoom_age=clampf(_zoom_age+(-dt if _leaving else dt),0.0,ZOOM_TIME)
	var t:=smoothstep(0.0,ZOOM_TIME,_zoom_age)
	var r:Rect2=w.hud.slot_visual_rect(active_slot)
	var max_size:=minf(view.x*.62,view.y*.70)
	var zoom:=lerpf(1.0,max_size/maxf(1.0,r.size.x),t)
	w.hud.scale=Vector2.ONE*zoom
	w.hud.position=r.get_center().lerp(view*.5,t)-r.get_center()*zoom
	var cell_on_screen:=screen_cell().grow(-screen_cell().size.x*.095)
	var k:=cell_on_screen.size.x/CELL_SIZE
	_canvas.transform=Transform2D(0.0,Vector2.ONE*k,0.0,cell_on_screen.position-_cell.position*k)
	# Same affine zoom about the same screen point for the level and UI;
	# the ordinary Camera2D remains parked until the return is complete.
	var zoom_transform:=Transform2D(0.0,Vector2.ONE*zoom,0.0,w.hud.position)
	var base:Transform2D=_origin.camera_transform
	base.origin+=(view-Vector2(_origin.camera_view))*.5
	w.get_viewport().canvas_transform=zoom_transform*base
	if _leaving:
		var f:=clampf(_fall_age/FALL_TIME,0.0,1.0)
		var target:Vector2=base*(_origin.position-Vector2(0,_origin.motion.elevation))
		var foot:=_fall_start.lerp(target,smoothstep(0.0,1.0,f))+Vector2(0,96.0*sin(PI*f))
		var scale_now:=lerpf(_fall_scale,_origin.camera_transform.get_scale().x,smoothstep(0.0,1.0,f))
		_canvas.transform=Transform2D(0.0,Vector2.ONE*scale_now,0.0,foot-w.actor.position*scale_now)
	var resized:=view!=_last_layout
	_last_layout=view
	if resized and w.editor.visible:w._reposition_panels()
	if is_instance_valid(_inventory_projection):_inventory_projection.queue_redraw()
	w.hud.queue_redraw()

func present(dt:float)->void:
	if pending or dragging:
		if not _gesture_valid():cancel_drag()
		elif dragging:_present_ghost(dt)
	if not active():return
	if _leaving:_fall_age+=dt
	_present_layout(dt)
	if _leaving and _fall_age>=FALL_TIME:
		leave()
		return
	if w.editor.visible:
		w._editor_age+=dt
		w.editor.modulate.a=smoothstep(.08,.38,w._editor_age)
	if w._fx.visible:
		w._fx_time+=dt
		w._fx.material.set_shader_parameter("elapsed",w._fx_time)

func tick(dt:float)->void:
	if not active():return
	var actor:Node=w.actor
	if not is_instance_valid(actor):return
	if not actor.get_parameter("alive"):
		leave()
		return
	if _leaving or (is_instance_valid(w.meta_host) and (w.meta_host.minimized or w.meta_host.closed)):
		actor.direction=Vector2.ZERO
		return
	if w.editor.visible:
		actor.direction=Vector2.ZERO
		return
	if not w.backpack.slot_solid(active_slot):
		_begin_fall()
		return
	w.magic.tick(dt)
	# The world clock is parked, but the traveler still owns their wand.
	w.mana=maxf(0.0,w.mana-w.fire.advance(dt,w,_can_cast(),dt))
	if _drink_hold>=0.0:_drink_hold+=dt
	_last_damage_age=maxf(0.0,_last_damage_age-dt)
	_sync_walls()
	var move:Vector2=w._route_input if w._driven else w._keyboard_movement()
	if _zoom_age<ZOOM_TIME or w.fire.clock>=0.0:move=Vector2.ZERO
	move=move.limit_length()
	_gait=move_toward(_gait,.65 if not move.is_zero_approx() else 0.0,dt*5.0)
	var distance:float=actor.position.distance_to(_previous)
	_previous=actor.position
	actor.direction=Vector2(move.x,move.y*.72)*_gait
	actor.sprinting=false
	var jump:=Input.is_physical_key_pressed(KEY_SPACE)
	if jump and not _jump_down and _zoom_age>=ZOOM_TIME:actor.jump()
	_jump_down=jump
	# A jump's projected head cannot pass through the top of the card.
	var ceiling:=maxf(0.0,actor.position.y-_inner.position.y-actor.foot_radius()-4.0)
	if actor.motion.elevation>ceiling:
		actor.motion.elevation=ceiling
		actor.motion.vertical_speed=minf(actor.motion.vertical_speed,0.0)
		actor._sync_projection()
	if w.fire.clock<0.0:
		w.moon.show_pose(move,distance,false,actor.motion.elevation)
		w.moon.advance_idle(dt,move.is_zero_approx() and distance<.035 and actor.motion.grounded)

func _room_input(event:InputEvent)->bool:
	if _leaving:return true
	if event is InputEventMouse:_aim=event.position
	if w.editor.visible:
		if event is InputEventKey and event.pressed and not event.echo and w._event_key(event)==KEY_ESCAPE:
			w.close_target()
			return true
		return false # the real editor owns its controls
	if event is InputEventKey and not event.echo:
		var key:Key=w._event_key(event)
		if key==Controls.MAGIC:
			magic_held=event.pressed and _can_cast()
			return true
		if key==Controls.ITEM:
			if event.pressed:_begin_drink()
			else:_throw_drink()
			return true
		if not event.pressed:return true
		if key in [KEY_1,KEY_2,KEY_3,KEY_4]:
			var i:int=int(key)-int(KEY_1)
			if w.magic.select(i):
				_drink_slot=-1
				w.hud.slot_selected=-1
			return true
		if key==Controls.TOOL:
			if magic_held:_cast(_aim)
			return true
		if key==Controls.HACK:
			var rim:=screen_cell()
			if _aim.is_finite() and rim.grow(12).has_point(_aim) and not rim.grow(-rim.size.x*.12).has_point(_aim):_open_cell(_aim)
			else:_open_cell()
			return true
		if key==KEY_SPACE and _zoom_age>=ZOOM_TIME:
			w.actor.jump()
			_jump_down=true
			return true
		return true
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var r:=screen_cell()
		if magic_held and r.grow(30.).has_point(event.position):
			_cast(event.position)
			return true
		if r.grow(12.).has_point(event.position) and not r.grow(-r.size.x*.12).has_point(event.position):
			_open_cell(event.position)
			return true
		for i in w.hud.items.size():
			if i==active_slot:continue
			var slot:Rect2=w.hud.slot_visual_rect(i)
			var projected:=Rect2(w.hud.position+slot.position*w.hud.scale,slot.size*w.hud.scale)
			if projected.has_point(event.position) and _drink_at(i)!=null:
				_drink_slot=i
				w.hud.slot_selected=i
				return true
		return true
	return event is InputEventMouse or event is InputEventGesture

func _open_cell(point:=Vector2.INF)->bool:
	if not active() or w.editor.visible or _zoom_age<ZOOM_TIME or not w.backpack.slot_solid(active_slot) or _cast_busy():return false
	# Reach remains one physical law. Click on the actual rim uses the
	# selected point; the deliberate keyboard alternative finds the closest wall.
	var at:Vector2=w.actor.position
	var reach:float=WandPolicy.REACH_PX+w.actor.foot_radius()
	if point.is_finite():
		var selected:Vector2=_canvas.transform.affine_inverse()*point
		selected=selected.clamp(_inner.position,_inner.end)
		if at.distance_to(selected)>reach:return false
	else:
		var gap:=minf(minf(at.x-_inner.position.x,_inner.end.x-at.x),minf(at.y-_inner.position.y,_inner.end.y-at.y))
		if gap>reach:return false
	w.hud.surveying=true
	var ok:bool=w.open_target("BACKPACK_SLOT_%d"%active_slot)
	w.hud.surveying=false
	if ok:w.actor.process_mode=Node.PROCESS_MODE_DISABLED
	return ok

# Only the HUD slot owns durability; it never becomes an ordinary Entity.
# Sparse entries preserve existing profiles and hidden capacity slots.
func slot_health(index:int)->int:
	if not w.backpack.slot_solid(index):return 0
	return int(_toughness.get(str(index),{}).get("hp",DEFAULT_HP))

func slot_max_health(index:int)->int:
	if not w.backpack.slot_solid(index):
		return int(_toughness.get(str(index),{}).get("max",0))
	return int(_toughness.get(str(index),{}).get("max",DEFAULT_HP))

func snapshot_durability()->Dictionary:return _toughness.duplicate(true)

static func valid_durability(raw:Variant,items:Array,broken:Dictionary)->bool:
	if not raw is Dictionary or raw.size()>items.size():return false
	for key in raw:
		if not key is String or not key.is_valid_int() or str(int(key))!=key or int(key)<0 or int(key)>=items.size():return false
		var row:Variant=raw[key]
		if not row is Dictionary or row.size()!=2:return false
		for field in ["hp","max"]:
			var value:Variant=row.get(field)
			if typeof(value) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(value)) or float(value)!=floorf(float(value)) or value<0 or value>MAX_HP:return false
		if row.hp>row.max or (row.hp==0)!=broken.has(int(key)):return false
		if broken.has(int(key)) and not items[int(key)].is_empty():return false
	return true

func restore_durability(raw:Dictionary)->void:
	_toughness=raw.duplicate(true)

func _sync_slot()->void:
	w.hud.locked_slots.assign(w.backpack.broken)
	w.hud.queue_redraw()
	_sync_walls()

func set_max_health(index:int,value:Variant)->bool:
	if index<0 or index>=w.backpack.items.size() or not w.backpack.items[index].is_empty():return false
	if typeof(value) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(value)) or float(value)!=floorf(float(value)) or value<0 or value>MAX_HP:return false
	if active() and (active_slot!=index or not w.backpack.slot_solid(index)):return false
	var max_hp:=int(value)
	var hp:=mini(slot_health(index),max_hp)
	var was_solid:bool=w.backpack.slot_solid(index)
	if not was_solid and max_hp>0:hp=max_hp # explicit repair, outside only
	if hp<=0:
		if not w.backpack.set_solid(index,false):return false
	elif not was_solid:
		if not w.backpack.set_solid(index,true):return false
	_toughness[str(index)]={"hp":hp,"max":max_hp}
	_sync_slot()
	return true

# Compatibility with old saved script actions, without exposing COLLISION
# as the Hacking UI. They translate to destruction/repair, never ghost walls.
func apply_collision(index:int,solid:bool)->bool:
	return set_max_health(index,DEFAULT_HP if solid else 0)

func damage_slot(amount:int)->bool:
	if not active() or _leaving or amount<=0 or not w.backpack.slot_solid(active_slot):return false
	var hp:=maxi(0,slot_health(active_slot)-amount)
	_toughness[str(active_slot)]={"hp":hp,"max":slot_max_health(active_slot)}
	_last_damage_age=.20
	if hp==0:w.backpack.set_solid(active_slot,false)
	_sync_slot()
	return true

func _cast_busy()->bool:
	return w.fire.clock>=0.0 or is_instance_valid(w.fire.shot) or is_instance_valid(_potion) or _drink_hold>=0.0

func _can_cast()->bool:
	return active() and not _leaving and _zoom_age>=ZOOM_TIME and not w.editor.visible and w.backpack.slot_solid(active_slot) and w.actor.motion.grounded and w.actor._can_act() and w.projection.carried and w.hud.active_tool()=="wand"

func _nearest_wall(point:Vector2)->Vector2:
	# Convert the real magnified plate's visible contour to its inset
	# physical boundary; aim at that point, not at the neighboring cards.
	var p:=_canvas.transform.affine_inverse()*point
	p=p.clamp(_inner.position,_inner.end)
	var gaps:=[p.x-_inner.position.x,_inner.end.x-p.x,p.y-_inner.position.y,_inner.end.y-p.y]
	match gaps.find(gaps.min()):
		0:p.x=_inner.position.x
		1:p.x=_inner.end.x
		2:p.y=_inner.position.y
		3:p.y=_inner.end.y
	return p

func _cast(point:Vector2)->bool:
	if not _can_cast() or _cast_busy() or not w.fire.can_start(w.magic,w.mana) or not point.is_finite() or not screen_cell().grow(30.0).has_point(point):return false
	var target:=_nearest_wall(point) if not screen_cell().grow(-screen_cell().size.x*.13).has_point(point) else _canvas.transform.affine_inverse()*point
	var height:float=maxf(24.0,w.actor.motion.elevation+w.actor.body_height()*.45)
	return w.fire.begin(Vector3(target.x,target.y,height),w.actor.position,w.magic.selected,w.moon.locomotion_heading())

func spell_impact(spell:int)->void:
	if not active() or spell not in [0,1,2,3]:return
	# Standard wand power and ordinary mana/cooldown; no separate spell bank.
	damage_slot(w.magic.power(spell))

func _drink_at(i:int)->Node:
	if i<0 or i>=w.backpack.items.size():return null
	var body:Node=w._inventory_bodies.get(w.backpack.items[i])
	if not is_instance_valid(body) or not body.stowed or body.record.category!="drink" or not body.get_parameter("edible") or int(body.get_parameter("portions"))<1:return null
	return body

func _begin_drink()->void:
	if active() and not _leaving and _zoom_age>=ZOOM_TIME and not _cast_busy() and _drink_at(_drink_slot)!=null:_drink_hold=0.0

func _throw_drink()->void:
	if _drink_hold<0.0:return
	var held:=_drink_hold
	_drink_hold=-1.0
	var body:=_drink_at(_drink_slot)
	if not is_instance_valid(body) or not _aim.is_finite() or _leaving:return
	if held<.35:
		var effects:Array=w.rift.dose(body)
		var source:String=body.entity_id
		if w._consume_meadow_portion(body,_drink_slot):w._apply_meadow_dose(w.actor,effects,source)
		return
	if not screen_cell().grow(30.0).has_point(_aim):return
	var target:=_nearest_wall(_aim)
	var delta:Vector2=target-w.actor.position
	if delta.length()<1.0:return
	var effects:Array=w.rift.dose(body)
	if not w._consume_meadow_portion(body,_drink_slot):return
	_potion=Portion.new()
	_potion.surfaces.assign(w.actor.surfaces)
	_potion.walls.assign(w.actor.walls)
	_potion.effects=effects
	_potion.reflects=false
	_potion.hit_body=func(_from:Vector3,_to:Vector3,_bounce:bool,_effects:Array):return null
	_potion.landed=func(_effects:Array,_body:Node,_point:Vector2,_water:Node,_height:float,_heading:Vector2):return false
	_potion.flight_ended.connect(_potion_hit.bind(effects))
	_canvas.add_child(_potion)
	_potion.launch(w.actor.position,w.actor.motion.elevation+w.actor.body_height()*.52,delta.normalized(),w.actor.motion.snapshot()["anchor"])

func _potion_hit(reason:StringName,_point:Vector3,_receiver:Node,effects:Array)->void:
	if reason not in [&"wall",&"ground"]:return
	# Breakable HUD material takes impact from a thrown real dose; healing
	# effects remain healing when used on creatures, not hidden damage spells.
	var impact:=4
	for effect in effects:
		if effect.get("id") in ["PYRO","ICE","CHILL","ELECTRO","WIND"]:impact+=int(effect.get("value",0))
	damage_slot(impact)

func _clear_cast()->void:
	w.fire.clock=-1.0
	w.fire.impact_clock=-1.0
	w.fire.fx.clear()
	w.fire._chamber_contact=Callable()
	if is_instance_valid(w.fire.shot):w.fire.shot.queue_free()
	w.fire.shot=null
	if is_instance_valid(_potion):_potion.queue_free()
	_potion=null
	_drink_hold=-1.0

func _begin_fall()->void:
	if _leaving:return
	_leaving=true
	_fall_age=0.0
	_fall_start=_canvas.transform*(w.actor.position-Vector2(0,w.actor.motion.elevation))
	_fall_scale=_canvas.transform.get_scale().x
	w.actor.direction=Vector2.ZERO
	w.actor.velocity=Vector2.ZERO
	w.actor._impulse_velocity=Vector2.ZERO
	w.actor.process_mode=Node.PROCESS_MODE_DISABLED
	w.actor.surfaces.clear()
	w.actor.motion.elevation=0.0
	w.actor._sync_projection()
	_clear_cast()
	w.moon.show_pose(Vector2.ZERO,0.0,false,0.0)

func leave()->void:
	if not active():return
	var actor:Node=w.actor
	if w.editor.visible:w.close_target()
	active_slot=-1
	_leaving=false
	for wall:StaticBody2D in _wall_nodes:
		wall.collision_layer=0
	_wall_nodes.clear()
	_walls.clear()
	_clear_cast()
	w.fire.reparent(_origin.fire_parent,false)
	w.fire.process_mode=_origin.fire_mode
	w.fire.bodies.assign(_origin.fire_bodies)
	actor.reparent(_origin.parent,false)
	actor.position=_origin.position
	actor.location_id=_origin.location
	actor.motion=_origin.motion
	actor.surfaces.assign(_origin.surfaces)
	actor.walls.assign(_origin.walls)
	w.invalidate_native_mask_rules()
	actor.water_volumes.assign(_origin.water)
	actor.step_obstacle=_origin.step
	actor.secondary_step_obstacle=_origin.step2
	actor.process_mode=_origin.actor_mode
	actor.world_motion_scale=_origin.scale
	actor.environmental_wind=_origin.wind
	actor.world_gravity_multiplier=_origin.gravity
	actor.collision_layer=_origin.collision_layer
	actor.collision_mask=_origin.collision_mask
	actor.velocity=Vector2.ZERO
	actor._impulse_velocity=Vector2.ZERO
	actor.direction=Vector2.ZERO
	actor._sync_projection()
	w.layer.process_mode=_origin.scope_mode
	w.cam.enabled=_origin.camera_enabled
	if w.cam.enabled:w.cam.make_current()
	w.get_viewport().canvas_transform=_origin.camera_transform
	w.editor.reparent(_origin.editor_parent,false)
	w.hud.visible=_origin.hud_visible
	w.hud.scale=_origin.hud_scale
	w.hud.position=_origin.hud_pos
	_canvas.queue_free()
	_editor_canvas.queue_free()
	_inventory_projection.hide()
	_inventory_projection.queue_free()
	_inventory_projection=null
	_canvas=null
	_editor_canvas=null
	_origin.clear()
	w.hud.bag_open=true
	w.hud.slot_selected=-1
	w.hud.queue_redraw()
	w.reset_player_travel_trace()
	w._update_camera()
	w.cam.force_update_scroll()
	w.moon.show_pose(Vector2.ZERO,0.0,false,actor.motion.elevation)
