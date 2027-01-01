extends RefCounted
## Two distinct non-entity projections. Illusion is a saved world stimulus;
## Phantom is a short, input-owning scouting transaction, never a body.
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Travel=preload("res://alpha2d/scripts/meadows/meadow_travel.gd")
const ART=preload("res://alpha2d/assets/meadows_slice/characters/luna/empty/idle/south.webp")
const ILLUSION_REACH:=150.
const PHANTOM_REACH:=200.
const PHANTOM_SPEED:=100.
const DIRECTIONS:={KEY_W:Vector2.UP,KEY_UP:Vector2.UP,KEY_S:Vector2.DOWN,KEY_DOWN:Vector2.DOWN,KEY_A:Vector2.LEFT,KEY_LEFT:Vector2.LEFT,KEY_D:Vector2.RIGHT,KEY_RIGHT:Vector2.RIGHT}
var w:Node
var illusion:Dictionary={}
var illusion_art:Sprite2D
var phantom_art:Sprite2D
var phantom_remaining:=0.
var phantom_position:=Vector3.INF
var phantom_origin:=Vector3.INF
var phantom_location:=""
var phantom_actor:Body
var _keys:Dictionary={}
var _last_real_usec:=0
var _lured:Array[Body]=[]

func setup(world:Node)->void:
	w=world
	illusion_art=_make_art(Color(.70,.80,1.,.53))
	phantom_art=_make_art(Color(.76,.96,1.,.76))

func _make_art(tint:Color)->Sprite2D:
	# Use the approved Luna art, not a second animated creature or debug dot.
	var result:=Sprite2D.new()
	result.texture=ART
	result.centered=false
	result.offset=Vector2(-ART.get_width()*.5,-ART.get_height())
	result.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	result.modulate=tint
	result.z_index=2
	result.hide()
	w.layer.add_child(result)
	return result

func _present(art:Sprite2D,point:Vector3,size:float)->void:
	art.position=Vector2(point.x,point.y-point.z)
	art.scale=Vector2.ONE*(w.moon.IDLE_HEIGHT_WORLD/ART.get_height())*size
	art.show()

static func _point(body:Body)->Vector3:
	return Vector3(body.position.x,body.position.y,body.motion.elevation)

static func _clear(body:Body,from:Vector3,to:Vector3)->bool:
	return Body.segment_clears_walls(from+Vector3(0,0,8),to+Vector3(0,0,8),body.walls)

func start_illusion(caster:Body,point:Vector3,seconds:float)->bool:
	if not point.is_finite() or seconds<=0. or seconds>8.:return false
	illusion={"owner":caster.entity_id,"location":caster.location_id,"point":[point.x,point.y,point.z],"size":caster.body_size,"remaining":seconds}
	_sync_illusion()
	return true

func _clear_lured()->void:
	for body:Body in _lured:
		if is_instance_valid(body):body.magic_illusion_target=Vector2.INF
	_lured.clear()

func _sync_illusion()->void:
	_clear_lured()
	if illusion.is_empty():
		illusion_art.hide()
		return
	var coordinates:Array=illusion.point
	var point:=Vector3(float(coordinates[0]),float(coordinates[1]),float(coordinates[2]))
	_present(illusion_art,point,float(illusion.size))
	for candidate:Node in w.entities.live_entities_in_order():
		var body:=candidate as Body
		if not is_instance_valid(body) or body.entity_id==illusion.owner or body.location_id!=illusion.location or not w._hack_body_visible(body) or body.get_parameter("control_source")!="NONE" or not body.get_parameter("ai_enabled") or not body.companion_owner.is_empty() or not body._can_act() or not body.supports_illusion_interest():continue
		if body.is_attached() or body.has_passenger() or body.ghost_phased or body.sink_remaining>0. or body.is_squeezed() or body.world_motion_scale<=0. or body.has_meta(&"temporal_discrete"):continue
		if absf(body.motion.elevation-point.z)>16. or _point(body).distance_to(point)>ILLUSION_REACH or not _clear(body,_point(body),point):continue
		body.magic_illusion_target=Vector2(point.x,point.y)
		_lured.append(body)

func tick_illusion(dt:float)->void:
	if illusion.is_empty() or dt<=0.:return
	illusion.remaining=maxf(0.,float(illusion.remaining)-dt)
	if illusion.remaining<=0. or not is_instance_valid(w.entities.get_entity(illusion.owner)):illusion.clear()
	_sync_illusion()

func snapshot()->Dictionary:return illusion.duplicate(true)

static func _number(x:Variant,min_value:float,max_value:float)->bool:
	return (x is int or x is float) and is_finite(float(x)) and float(x)>=min_value and float(x)<=max_value

static func valid_state(raw:Variant)->bool:
	if not raw is Dictionary:return false
	if raw.is_empty():return true
	if raw.size()!=5 or not raw.get("owner") is String or not raw.owner.is_valid_identifier() or not raw.get("location") is String or raw.location.is_empty() or not raw.get("point") is Array or raw.point.size()!=3:return false
	return _number(raw.point[0],-10000.,10000.) and _number(raw.point[1],-10000.,10000.) and _number(raw.point[2],0.,1000.) and _number(raw.get("size"),.25,Body.REACTION_MAX_SIZE) and _number(raw.get("remaining"),.000001,8.)

func restore(raw:Dictionary)->bool:
	if not valid_state(raw):return false
	if not raw.is_empty():
		var owner:=w.entities.get_entity(raw.owner) as Body
		var point:=Vector2(float(raw.point[0]),float(raw.point[1]))
		if not is_instance_valid(owner) or owner.record.category!="player" or not w.spatial.contains(point) or w._entity_location(point)!=raw.location:return false
		var supported:=false
		for surface:Dictionary in w._decks:
			if not surface.get("safe",true):continue
			if Body.ElevationMotion.surface_contains(surface,point) and is_equal_approx(Body.ElevationMotion.surface_height(surface,point),float(raw.point[2])):
				supported=true
				break
		if not supported:return false
	illusion=raw.duplicate(true)
	_sync_illusion()
	return true

func phantom_active()->bool:return phantom_remaining>0.

func start_phantom(caster:Body,seconds:float)->bool:
	if phantom_active() or not Travel.available(w,caster) or caster.is_squeezed() or seconds<=0. or not w.spatial.contains(caster.position):return false
	phantom_actor=caster
	phantom_origin=_point(caster)
	phantom_position=phantom_origin
	phantom_location=caster.location_id
	phantom_remaining=minf(seconds,5.)
	_last_real_usec=Time.get_ticks_usec()
	_keys.clear()
	for key:Key in DIRECTIONS:
		if Input.is_physical_key_pressed(key):_keys[key]=true
	w.click_walk.cancel()
	w.swim_control.clear()
	w._landing_jump_until=-1
	w._cancel_pointer_gesture()
	w._clear_self_hold()
	caster._stop_active_motion()
	_present(phantom_art,phantom_position,caster.body_size)
	return true

func route(event:InputEvent)->bool:
	if not phantom_active():return false
	if event is InputEventKey:
		var key:Key=w._event_key(event)
		if key==KEY_ESCAPE and event.pressed and not event.echo:
			end_phantom()
		elif DIRECTIONS.has(key):
			if event.pressed:_keys[key]=true
			else:_keys.erase(key)
	return true

func _movement()->Vector2:
	var move:=Vector2.ZERO
	for key in _keys:move+=DIRECTIONS[key]
	return move.limit_length()

func _phantom_path(from:Vector3,to:Vector3)->bool:
	var p:=Vector2(to.x,to.y)
	if w._entity_location(p)!=phantom_location or (not w.spatial.contains(p) and not w.spatial.is_abyss_at(phantom_location,p)) or not w.native_perimeter_clear(p,to.z,0.,false):return false
	var barriers:Array[Dictionary]=[]
	for wall:Dictionary in phantom_actor.walls:
		# Never mark observation/address boundaries as permeable. The
		# authoring field belongs exclusively to ordinary static geometry.
		if not wall.get("phantom_permeable",false) or wall.get("native_boundary_band",false):barriers.append(wall)
	return Body.segment_clears_walls(from+Vector3(0,0,8),to+Vector3(0,0,8),barriers)

func tick_phantom(dt:float)->void:
	if not phantom_active():return
	if not is_instance_valid(phantom_actor) or phantom_actor!=w.actor or not phantom_actor.accepts_player_input() or not phantom_actor.motion.grounded or phantom_actor.is_attached() or phantom_actor.has_passenger() or phantom_actor.location_id!=phantom_location or _point(phantom_actor).distance_to(phantom_origin)>2. or not w.pause_world.mode.is_empty() or w.get_tree().paused:
		end_phantom()
		return
	if is_instance_valid(w.meta_host) and (w.meta_host.minimized or w.meta_host.closed or w.meta_host.outside):
		end_phantom()
		return
	# The authored five-real-second cap cannot be extended by a long
	# render stall or STOP. Both motion and lifetime consume the same
	# elapsed interval, with collision substeps. No clock is saved.
	var real_now:=Time.get_ticks_usec()
	var elapsed:=maxf(dt,float(real_now-_last_real_usec)/1000000.)
	_last_real_usec=real_now
	var remaining:=minf(elapsed,phantom_remaining)
	var movement:=_movement()
	while remaining>.000001 and not movement.is_zero_approx():
		var step:=minf(remaining,.05)
		var next:=phantom_position+Vector3(movement.x,movement.y,0.)*PHANTOM_SPEED*step
		if next.distance_to(phantom_origin)>PHANTOM_REACH or not _phantom_path(phantom_position,next):break
		phantom_position=next
		remaining-=step
	phantom_remaining=maxf(0.,phantom_remaining-elapsed)
	if phantom_remaining<=0.:
		end_phantom()
		return
	_present(phantom_art,phantom_position,phantom_actor.body_size)

func camera_override()->bool:
	if not phantom_active() or w.utility_artifacts.camera_locked or w.camera_subject()!=w.actor:return false
	var half:Vector2=w.get_viewport_rect().size/w.cam.zoom*.5
	var anchor:=Vector2(phantom_position.x,phantom_position.y-phantom_position.z-88.)
	w.cam.position=Vector2(w._camera_axis(anchor.x,half.x,w.cam.limit_left,w.cam.limit_right),w._camera_axis(anchor.y,half.y,w.cam.limit_top,w.cam.limit_bottom))
	return true

func end_phantom()->void:
	phantom_remaining=0.
	_last_real_usec=0
	phantom_position=Vector3.INF
	phantom_origin=Vector3.INF
	phantom_location=""
	phantom_actor=null
	_keys.clear()
	if is_instance_valid(phantom_art):phantom_art.hide()
	if is_instance_valid(w) and is_instance_valid(w.actor):
		w.reset_player_travel_trace()
		w._update_camera()
		w.cam.reset_smoothing()
		w.cam.force_update_scroll()
