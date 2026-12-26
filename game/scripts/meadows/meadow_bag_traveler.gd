extends RefCounted
## The backpack is still HUD, not an Entity. A deliberate unlocked-cursor
## drag of the real Luna into an empty solid cell magnifies that exact
## cell, temporarily gives it solid walls, and parks the ordinary world.
## No second player, inventory, scene address or permanent world geometry.
const Motion=preload("res://scripts/skeleton/elevation_motion_2d.gd")
const Sockets=preload("res://scripts/meadows/meadow_ability_sockets.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const WandPolicy=preload("res://scripts/runtime2d/wand_edit_policy_2d.gd")
const CELL_SIZE:=320.0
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
var _matte:ColorRect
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
				cancel_drag()
				if was_drag:
					if slot>=0:enter(slot)
				else:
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
	_ghost.flip_h=source.flip_h
	_ghost.flip_v=source.flip_v
	_ghost.modulate=source.modulate
	_ghost.material=source.material
	_ghost.centered=true
	_ghost.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_ghost.z_index=85
	hud_layer.add_child(_ghost)
	_source_alpha=w.moon.modulate.a
	w.moon.modulate.a=0.0
	_move_ghost(_press)

func _move_ghost(point:Vector2)->void:
	if not is_instance_valid(_ghost):return
	var source:Sprite2D=w.moon._sprite
	var frame:Rect2=source.get_rect()
	var base:Vector2=source.get_global_transform_with_canvas().get_scale().abs()
	var slot:=_drop_slot(point)
	if slot>=0:
		var r:Rect2=w.hud.slot_visual_rect(slot)
		var factor:=minf(r.size.x*.72/maxf(1.0,frame.size.x),r.size.y*.80/maxf(1.0,frame.size.y))
		_ghost.scale=Vector2.ONE*factor
	else:
		_ghost.scale=base*.90
	_ghost.position=point

func cancel_drag()->void:
	if dragging and is_instance_valid(w.moon):w.moon.modulate.a=_source_alpha
	if is_instance_valid(_ghost):
		_ghost.hide()
		_ghost.queue_free()
	_ghost=null
	pending=false
	dragging=false
	_body=null

func enter(index:int)->bool:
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
		"collision_mask":actor.collision_mask,"collision_layer":actor.collision_layer}
	active_slot=index
	_leaving=false
	_zoom_age=0.0
	_jump_down=false
	_last_layout=Vector2.ZERO
	_gait=0.0
	_previous=_cell.get_center()+Vector2(0,43)
	w.click_walk.cancel()
	w.fire.cancel_windup()
	w._cancel_pointer_gesture()
	w._clear_target_preview()
	w.hud.slot_selected=-1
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
	_matte=ColorRect.new()
	_matte.color=Color("#21132e")
	_matte.mouse_filter=Control.MOUSE_FILTER_IGNORE
	hud_layer.add_child(_matte)
	hud_layer.move_child(_matte,0)
	_matte.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Repaint the same inventory cards in screen coordinates. Scaling the
	# full HUD CanvasGroup / draw-style-box commands culled their rims on
	# native GL; this is the exact shared plate painter, not new artwork.
	_inventory_projection=Node2D.new()
	_inventory_projection.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	hud_layer.add_child(_inventory_projection)
	hud_layer.move_child(_inventory_projection,1)
	_inventory_projection.draw.connect(_draw_inventory)
	w.hud.hide()
	actor.reparent(_canvas,false)
	actor.process_mode=Node.PROCESS_MODE_PAUSABLE
	actor.position=_previous
	actor.surfaces.assign([{"bounds":_cell.grow(110.0),"height":0.0}])
	actor.walls.clear()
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
	var a:=_cell.position
	var b:=_cell.end
	for r:Rect2 in [Rect2(a,Vector2(CELL_SIZE,t)),Rect2(Vector2(a.x,b.y-t),Vector2(CELL_SIZE,t)),Rect2(a,Vector2(t,CELL_SIZE)),Rect2(Vector2(b.x-t,a.y),Vector2(t,CELL_SIZE))]:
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
	_zoom_age=clampf(_zoom_age+(-dt if _leaving else dt),0.0,.32)
	var t:=smoothstep(0.0,.32,_zoom_age)
	var r:Rect2=w.hud.slot_visual_rect(active_slot)
	var max_size:=minf(view.x*.62,view.y*.70)
	var zoom:=lerpf(1.0,max_size/maxf(1.0,r.size.x),t)
	w.hud.scale=Vector2.ONE*zoom
	w.hud.position=r.get_center().lerp(view*.5,t)-r.get_center()*zoom
	var cell_on_screen:=screen_cell().grow(-screen_cell().size.x*.095)
	var k:=cell_on_screen.size.x/CELL_SIZE
	_canvas.transform=Transform2D(0.0,Vector2.ONE*k,0.0,cell_on_screen.position-_cell.position*k)
	_matte.modulate.a=t
	var resized:=view!=_last_layout
	_last_layout=view
	if resized and w.editor.visible:w._reposition_panels()
	if is_instance_valid(_inventory_projection):_inventory_projection.queue_redraw()
	w.hud.queue_redraw()

func present(dt:float)->void:
	if pending or dragging:
		if not _gesture_valid():cancel_drag()
	if not active():return
	_present_layout(dt)
	if _leaving and _zoom_age<=0.0:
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
	if not w.backpack.slot_solid(active_slot) and not _cell.grow(2.0).has_point(actor.position):
		_leaving=true
		actor.direction=Vector2.ZERO
		actor.velocity=Vector2.ZERO
		actor._impulse_velocity=Vector2.ZERO
		actor.process_mode=Node.PROCESS_MODE_DISABLED
		return
	_sync_walls()
	var move:Vector2=w._route_input if w._driven else w._keyboard_movement()
	if _zoom_age<.32:move=Vector2.ZERO
	move=move.limit_length()
	_gait=move_toward(_gait,.65 if not move.is_zero_approx() else 0.0,dt*5.0)
	var distance:float=actor.position.distance_to(_previous)
	_previous=actor.position
	actor.direction=Vector2(move.x,move.y*.72)*_gait
	actor.sprinting=false
	var jump:=Input.is_physical_key_pressed(KEY_SPACE)
	if jump and not _jump_down and _zoom_age>=.32:actor.jump()
	_jump_down=jump
	w.moon.show_pose(move,distance,false,actor.motion.elevation)
	w.moon.advance_idle(dt,move.is_zero_approx() and distance<.035 and actor.motion.grounded)

func _room_input(event:InputEvent)->bool:
	if _leaving:return true
	if w.editor.visible:
		if event is InputEventKey and event.pressed and not event.echo and w._event_key(event)==KEY_ESCAPE:
			w.close_target()
			return true
		return false # the real editor owns its controls
	if event is InputEventKey and event.pressed and not event.echo:
		var key:Key=w._event_key(event)
		if key==KEY_TAB:
			_open_cell()
			return true
		if key==KEY_SPACE and _zoom_age>=.32:
			w.actor.jump()
			_jump_down=true
			return true
		return true
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var r:=screen_cell()
		# Click on the actual containing wall, not on neighboring UI cards.
		if r.grow(12).has_point(event.position) and not r.grow(-r.size.x*.12).has_point(event.position):
			_open_cell(event.position)
		return true
	return event is InputEventMouse or event is InputEventGesture

func _open_cell(point:=Vector2.INF)->bool:
	if not active() or w.editor.visible or _zoom_age<.32:return false
	# Reach remains one physical law. TAB aims at the closest containing
	# wall; a click uses the actual selected rim in the magnified HUD.
	var at:Vector2=w.actor.position
	var reach:float=WandPolicy.REACH_PX+w.actor.foot_radius()
	if point.is_finite():
		var selected:Vector2=_canvas.transform.affine_inverse()*point
		selected=selected.clamp(_cell.position,_cell.end)
		if at.distance_to(selected)>reach:return false
	else:
		var gap:=minf(minf(at.x-_cell.position.x,_cell.end.x-at.x),minf(at.y-_cell.position.y,_cell.end.y-at.y))
		if gap>reach:return false
	w.hud.surveying=true
	var ok:bool=w.open_target("BACKPACK_SLOT_%d"%active_slot)
	w.hud.surveying=false
	if ok:w.actor.process_mode=Node.PROCESS_MODE_DISABLED
	return ok

func apply_collision(index:int,solid:bool)->bool:
	if active() and index!=active_slot:return false
	if active() and solid and not w.backpack.slot_solid(index):return false # no re-enclosing the departing traveler
	if not w.backpack.set_solid(index,solid):return false
	_sync_walls()
	return true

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
	actor.reparent(_origin.parent,false)
	actor.position=_origin.position
	actor.location_id=_origin.location
	actor.motion=_origin.motion
	actor.surfaces.assign(_origin.surfaces)
	actor.walls.assign(_origin.walls)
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
	w.editor.reparent(_origin.editor_parent,false)
	w.hud.visible=_origin.hud_visible
	w.hud.scale=_origin.hud_scale
	w.hud.position=_origin.hud_pos
	_canvas.queue_free()
	_editor_canvas.queue_free()
	_matte.hide()
	_matte.queue_free()
	_inventory_projection.hide()
	_inventory_projection.queue_free()
	_inventory_projection=null
	_canvas=null
	_editor_canvas=null
	_matte=null
	_origin.clear()
	w.hud.bag_open=true
	w.hud.slot_selected=-1
	w.hud.queue_redraw()
	w.reset_player_travel_trace()
	w._update_camera()
	w.moon.show_pose(Vector2.ZERO,0.0,false,actor.motion.elevation)
