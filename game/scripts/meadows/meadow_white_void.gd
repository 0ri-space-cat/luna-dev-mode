extends Node
## A small real F6 landing region for future White Void biome routes.
## The registered hero, inventory and spell state travel; no campaign ending
## is fired and no second Luna or save record is created.
const ID := "META_WHITE_VOID"
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Water=preload("res://scripts/skeleton/water_volume_2d.gd")
const FLOOR:=Rect2(7000,5000,1800,1200)
const ART:=Rect2(6200,4200,3400,2800)
var view:Node
var active:=false
var landing:=Vector2.ZERO
var _rng:=RandomNumberGenerator.new()
var _art:=Sprite2D.new()
var _home:Dictionary={}
var _frozen:Dictionary={}

func setup(world:Node) -> void:
	view=world
	_rng.randomize()
	var gradient:=Gradient.new()
	gradient.colors=PackedColorArray([Color("#ffffff"),Color("#f5f1fb")])
	var texture:=GradientTexture2D.new()
	texture.gradient=gradient
	texture.width=512
	texture.height=512
	texture.fill=GradientTexture2D.FILL_RADIAL
	texture.fill_from=Vector2(.5,.4)
	texture.fill_to=Vector2(1.0,1.0)
	_art.texture=texture
	_art.centered=false
	_art.position=ART.position
	_art.scale=ART.size/Vector2(512,512)
	_art.z_index=-25
	view.layer.add_child(_art)
	_art.hide()

func owns(point:Vector2) -> bool:return active and ART.has_point(point)

func enter() -> bool:
	if active or not is_instance_valid(view.actor):return false
	var a:Body=view.actor
	_home={"position":a.position,"height":a.motion.elevation,"location":a.location_id,
		"surfaces":a.surfaces,"walls":a.walls,"water":a.water_volumes,"emergency":a.emergency_anchor,
		"left":view.cam.limit_left,"right":view.cam.limit_right,"top":view.cam.limit_top,"bottom":view.cam.limit_bottom,
		"camera":view.cam.position,"locked":view.utility_artifacts.camera_locked}
	_frozen.clear()
	for id in view.entities.list_ids():
		var body:Body=view.entities.get_entity(id)
		if is_instance_valid(body) and body!=a:
			_frozen[id]=body.is_physics_processing()
			body.set_physics_process(false)
	var safe:=FLOOR.grow(-240.0)
	landing=Vector2(_rng.randf_range(safe.position.x,safe.end.x),_rng.randf_range(safe.position.y,safe.end.y))
	active=true
	var surfaces:Array[Dictionary]=[{"bounds":FLOOR,"height":0.0}]
	var walls:Array[Dictionary]=[]
	var water:Array[Water]=[]
	a.location_id=ID
	a.surfaces=surfaces
	a.walls=walls
	a.water_volumes=water
	a.emergency_anchor=Vector3(landing.x,landing.y,0.0)
	_set_actor(landing,0.0)
	view.world_clock.set_pace_scale(1.0)
	a.world_motion_scale=1.0
	view.utility_artifacts.camera_locked=false
	view.utility_artifacts.rewind_motion.discard_interval()
	view.utility_artifacts.portals.reset_traveler_trace()
	view.cam.limit_left=int(ART.position.x)
	view.cam.limit_right=int(ART.end.x)
	view.cam.limit_top=int(ART.position.y)
	view.cam.limit_bottom=int(ART.end.y)
	_art.show()
	if is_instance_valid(view.daylight):
		view.daylight.ambient.color=Color.WHITE
		view.daylight.night_mix=0.0
		view.daylight._shade_hero(view.moon,a,Color.WHITE)
	update_camera()
	view.cam.reset_smoothing()
	a.show()
	a.set_physics_process(true)
	view.hud.hide() # Actual biome art/map/tools are separate level production.
	return true

func _set_actor(point:Vector2,height:float) -> void:
	var a:Body=view.actor
	a.position=point
	a.motion.reset_on_surface(point,height)
	a.velocity=Vector2.ZERO
	a._impulse_velocity=Vector2.ZERO
	a.direction=Vector2.ZERO
	a._sync_projection()
	view._prev=point
	view._gait=0.0
	view._tool_last_player_position=point

func update_camera() -> void:
	if active:view.cam.position=view.actor.position-Vector2(0,88)

func tick() -> void:
	if not active:return
	var a:Body=view.actor
	var safe:=FLOOR.grow(-maxf(20.0,a.foot_radius()+6.0))
	var clamped:=a.position.clamp(safe.position,safe.end)
	if clamped.distance_to(a.position)>.01:_set_actor(clamped,0.0)

func leave() -> bool:
	if not active:return false
	var a:Body=view.actor
	a.location_id=_home.location
	a.surfaces=_home.surfaces
	a.walls=_home.walls
	a.water_volumes=_home.water
	a.emergency_anchor=_home.emergency
	_set_actor(_home.position,_home.height)
	active=false
	_art.hide()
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
	view.utility_artifacts.rewind_motion.discard_interval()
	view.utility_artifacts.portals.reset_traveler_trace()
	view.hud.show()
	return true

func route(event:InputEvent) -> bool:
	if not active:return false
	if event is InputEventKey and event.pressed and not event.echo:
		match view._event_key(event):
			KEY_HOME:leave()
			KEY_ESCAPE:view._pause_meadows()
			KEY_SPACE:view.apply_player_input(view.actor.direction,true)
	return true
