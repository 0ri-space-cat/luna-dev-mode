extends Node
## First physical test fragment of the Black Void, not the final biome art.
## The same Luna drifts to an existing-law recovery arch; the special
## pocket never becomes an ordinary address or a public map pin.
const ID:="DEV_OUTER_BLACK_VOID"
const ART:=Rect2(-9000,5000,2500,1800)
const SPACE:=Rect2(-8730,5270,1960,1160)
const LAND:=Vector2(-8230,5800)
const EXIT:=Vector2(-7810,5800)
# The largest legally resized Luna (7.5×) still has a genuine safe
# contact at both ends. The arch never requires shrinking the traveler.
const START_PAD:=Rect2(LAND-Vector2(140,130),Vector2(280,260))
const EXIT_PAD:=Rect2(EXIT-Vector2(150,130),Vector2(300,260))
const WALL_LAYER:=1<<21
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Water=preload("res://scripts/skeleton/water_volume_2d.gd")
const Drift=preload("res://scripts/runtime2d/vortex_drift.gd")
const Banner=preload("res://ui/meadows_slice/meadow_location_banner.gd")
var view:Node
var active:=false
var _home:Dictionary={}
var _frozen:Dictionary={}
var _wall_records:Array[Dictionary]=[]
var _supports:Array[Dictionary]=[{"bounds":START_PAD,"height":0.0},{"bounds":EXIT_PAD,"height":0.0}]
var _drift:=Vector2.ZERO
var _last:=Vector2.ZERO
var _keys:Dictionary={}
var _art:=Node2D.new()
var _banner:=Banner.new()

func setup(world:Node)->void:
	view=world
	view.layer.add_child(_art)
	_art.hide()
	# Only a graybox spatial plate and recovery light, not replacement art.
	var background:=ColorRect.new()
	background.mouse_filter=Control.MOUSE_FILTER_IGNORE
	background.position=ART.position
	background.size=ART.size
	background.color=Color("#070711")
	background.z_index=-25
	_art.add_child(background)
	for pad in [START_PAD,EXIT_PAD]:
		var floor_art:=ColorRect.new()
		floor_art.position=pad.position
		floor_art.size=pad.size
		floor_art.mouse_filter=Control.MOUSE_FILTER_IGNORE
		floor_art.color=Color("#26263d")
		floor_art.z_index=-20
		_art.add_child(floor_art)
	var gradient:=Gradient.new()
	gradient.colors=PackedColorArray([Color(.82,.87,1,.35),Color(.55,.63,1,0)])
	var glow:=GradientTexture2D.new()
	glow.gradient=gradient
	glow.width=256
	glow.height=256
	glow.fill=GradientTexture2D.FILL_RADIAL
	glow.fill_from=Vector2(.5,.5)
	glow.fill_to=Vector2(1,.5)
	var light:=Sprite2D.new()
	light.texture=glow
	light.position=EXIT-Vector2(0,40)
	light.z_index=-10
	_art.add_child(light)
	var ring:=Line2D.new()
	ring.position=EXIT-Vector2(0,36)
	ring.width=6.0
	ring.default_color=Color("#dde2f2")
	ring.antialiased=true
	ring.closed=false
	for i in 25:
		var angle:=PI+float(i)*PI/24.0
		ring.add_point(Vector2(cos(angle)*34.0,sin(angle)*47.0))
	ring.add_point(Vector2(34,36))
	ring.add_point(Vector2(-34,36))
	ring.add_point(Vector2(-34,0))
	_art.add_child(ring)
	# Physically bound the test space on a dedicated, otherwise unused bit.
	for bounds in [Rect2(SPACE.position-Vector2(20,0),Vector2(20,SPACE.size.y)),
		Rect2(Vector2(SPACE.end.x,SPACE.position.y),Vector2(20,SPACE.size.y)),
		Rect2(SPACE.position-Vector2(20,20),Vector2(SPACE.size.x+40,20)),
		Rect2(Vector2(SPACE.position.x-20,SPACE.end.y),Vector2(SPACE.size.x+40,20))]:
		var wall:Dictionary={"bounds":bounds,"height":250.0,"layer":WALL_LAYER}
		_wall_records.append(wall)
		# Keep special collision surfaces out of the ordinary spatial registry.
		var solid:=StaticBody2D.new()
		solid.position=bounds.get_center()
		solid.collision_layer=WALL_LAYER
		solid.collision_mask=0
		solid.disable_mode=CollisionObject2D.DISABLE_MODE_KEEP_ACTIVE
		var collision:=CollisionShape2D.new()
		var shape:=RectangleShape2D.new()
		shape.size=bounds.size
		collision.shape=shape
		solid.add_child(collision)
		add_child(solid)
	var ui:=CanvasLayer.new()
	ui.layer=6
	add_child(ui)
	ui.add_child(_banner)
	_banner.setup()

func owns(point:Vector2)->bool:
	return active and ART.has_point(point)

func title()->Dictionary:
	return {"mode":"UNKNOWN","palette":"WHITE","art":"","caption":"???","id":""}

func enter()->bool:
	var a:Body=view.actor
	if active or not is_instance_valid(a) or a.stowed or a.is_attached() or a.has_passenger():return false
	if not a.motion.grounded or not view.spatial.contains(a.position):return false
	_home={"position":a.position,"height":a.motion.elevation,"location":a.location_id,
		"surfaces":a.surfaces,"walls":a.walls,"water":a.water_volumes,"emergency":a.emergency_anchor,
		"layer_mode":view.layer.process_mode,"actor_mode":a.process_mode,
		"gravity":a.world_gravity_multiplier,"pace":a.world_motion_scale,
		"left":view.cam.limit_left,"right":view.cam.limit_right,"top":view.cam.limit_top,"bottom":view.cam.limit_bottom,
		"camera":view.cam.position,"locked":view.utility_artifacts.camera_locked,
		"bag_open":view.hud.bag_open,"filters":{}}
	for overlay in [view._eye_filter,view._world_to_eye_buffer,view._eye_to_hack_buffer,view._fx,view._prism_glass]:
		_home.filters[overlay]=overlay.visible
		overlay.hide()
	if view._underside_figure_active:
		view._underside_view.suspend()
		view._underside_figure_active=false
		view._underside_view.apply_hud(view._underside_hud.material)
	view.hud.bag_open=false
	_frozen.clear()
	for id in view.entities.list_ids():
		var b:Body=view.entities.get_entity(id)
		if is_instance_valid(b) and b!=a:
			_frozen[id]=b.is_physics_processing()
			b.set_physics_process(false)
	active=true
	_keys.clear()
	_drift=Vector2.ZERO
	view.layer.process_mode=Node.PROCESS_MODE_DISABLED
	a.process_mode=Node.PROCESS_MODE_PAUSABLE
	a.location_id=ID
	a.surfaces=_supports
	a.walls=_wall_records
	var water:Array[Water]=[]
	a.water_volumes=water
	a.emergency_anchor=Vector3(LAND.x,LAND.y,0.0)
	a.world_gravity_multiplier=0.0
	a.world_motion_scale=1.0
	_place(LAND,0.0)
	_last=a.position
	view.utility_artifacts.camera_locked=false
	view.utility_artifacts.rewind_motion.discard_interval()
	view.utility_artifacts.portals.reset_traveler_trace()
	view.cam.limit_left=int(ART.position.x)
	view.cam.limit_right=int(ART.end.x)
	view.cam.limit_top=int(ART.position.y)
	view.cam.limit_bottom=int(ART.end.y)
	_art.show()
	view.daylight.ambient.color=Color.WHITE
	view.daylight.night_mix=0.0
	view.daylight._shade_hero(view.moon,a,Color.WHITE)
	update_camera()
	view.cam.reset_smoothing()
	view.cam.force_update_scroll()
	view.hud.hide()
	_banner.address=""
	_banner.tick(view,0.0)
	return true

func _place(point:Vector2,height:float)->void:
	var a:Body=view.actor
	a.position=point
	a.motion.reset_on_surface(point,height)
	a.velocity=Vector2.ZERO
	a._impulse_velocity=Vector2.ZERO
	a.direction=Vector2.ZERO
	a.thrust_requested=false
	a.swim_intent=0.0
	a._sync_projection()
	view.reset_player_travel_trace()

func update_camera()->void:
	if active:view.cam.position=view.actor.position-Vector2(0,88)

func _movement()->Vector2:
	var d:=Vector2.ZERO
	for key in _keys:
		match key:
			KEY_W,KEY_UP:d.y-=1.0
			KEY_S,KEY_DOWN:d.y+=1.0
			KEY_A,KEY_LEFT:d.x-=1.0
			KEY_D,KEY_RIGHT:d.x+=1.0
	return d.limit_length()

func tick(dt:float)->void:
	if view.get_tree().paused:return
	var a:Body=view.actor
	# The drift is physical velocity, independent of the player's chosen
	# movement speed and gravity settings. Space brakes, not jumps.
	_drift=Drift.advance(_drift,_movement(),_keys.has(KEY_SPACE),dt)
	var desired:=_drift*155.0
	a.direction=Vector2.ZERO
	a.thrust_requested=false
	a.swim_intent=0.0
	a.apply_impulse((desired-a._impulse_velocity)*a._total_mass(),0.0)
	if not a.motion.grounded and a.motion._has_support(a.position,0.0,_supports,true):
		a.motion.start_on_safe_support(a.position,0.0,_supports)
	var travel:=a.position.distance_to(_last)
	_last=a.position
	view.moon.show_pose(_drift,travel,false,a.motion.elevation)
	view.moon.advance_idle(dt,travel<.035,1.0)
	update_camera()
	_banner.tick(view,dt)

func can_return()->bool:
	return active and view.actor.motion.grounded and EXIT_PAD.grow(-view.actor.foot_radius()).has_point(view.actor.position)

func leave()->bool:
	if not can_return():return false
	var a:Body=view.actor
	a.location_id=_home.location
	a.surfaces=_home.surfaces
	a.walls=_home.walls
	a.water_volumes=_home.water
	a.emergency_anchor=_home.emergency
	a.world_gravity_multiplier=_home.gravity
	a.world_motion_scale=_home.pace
	_place(_home.position,_home.height)
	active=false
	_keys.clear()
	_art.hide()
	_banner.hide()
	_banner._release_glitch()
	a.process_mode=_home.actor_mode
	view.layer.process_mode=_home.layer_mode
	for id in _frozen:
		var b:Body=view.entities.get_entity(id)
		if is_instance_valid(b):b.set_physics_process(_frozen[id])
	_frozen.clear()
	view.cam.limit_left=_home.left
	view.cam.limit_right=_home.right
	view.cam.limit_top=_home.top
	view.cam.limit_bottom=_home.bottom
	view.utility_artifacts.camera_locked=_home.locked
	if _home.locked:view.cam.position=_home.camera
	else:view._update_camera()
	view.cam.reset_smoothing()
	view.cam.force_update_scroll()
	view.utility_artifacts.rewind_motion.discard_interval()
	view.utility_artifacts.portals.reset_traveler_trace()
	view.hud.bag_open=_home.bag_open
	view.hud.show()
	if is_instance_valid(view.hud.location_banner):view.hud.location_banner.address=""
	for overlay in _home.filters:
		if is_instance_valid(overlay):overlay.visible=_home.filters[overlay]
	view.daylight.present()
	return true

func route(event:InputEvent)->bool:
	if not active:return false
	if event is InputEventKey and not event.echo:
		var key:Key=view._event_key(event)
		if key in [KEY_W,KEY_A,KEY_S,KEY_D,KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT,KEY_SPACE]:
			if event.pressed:_keys[key]=true
			else:_keys.erase(key)
		elif event.pressed and key==KEY_E:
			leave()
		elif event.pressed and key==KEY_ESCAPE:
			_keys.clear()
			view._pause_meadows()
	return true

func clear_input()->void:_keys.clear()
