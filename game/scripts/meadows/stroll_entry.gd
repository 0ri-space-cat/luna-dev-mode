extends "res://scripts/skeleton/entity_fixture.gd"
## Authoring entry in the Adventure project. Not the campaign entry point.
## Same entity, movement and parameter registry as the campaign; no stage save.
const MeadowParameters = preload("res://scripts/meadows/meadow_parameters.gd")
const Router = preload("res://scripts/runtime2d/location_router_2d.gd")
const Visual = preload("res://scripts/meadows/luna_stroll_visual.gd")
const Knockdown = preload("res://scripts/meadows/meadow_knockdown.gd")
const Catalog := "res://data/meadows/stroll_catalog.json"
const SpatialCatalog=preload("res://scripts/meadows/meadow_spatial_catalog.gd")
@export_file("*.json") var location_catalog_path:=Catalog
var spatial:=SpatialCatalog.new()
const FountainSupply=preload("res://scripts/meadows/meadow_fountain_supply.gd")
var fountain_supply:=FountainSupply.new()
const AmbientCarrier=preload("res://scripts/meadows/meadow_ambient_carrier.gd")
var ambient_carrier_views:Dictionary={}
var _generic_camera_id:=""
# Actual external collision nodes, separate from internal walls and terraces.
var recovery_region_edges:Dictionary={}
var _native_mask_rules:Array[Dictionary]=[]
# Physical topology revision for exact spatial-query caches.
var physical_wall_revision:=0
var _native_mask_revision:=-1
var _native_mask_rebuilds:=0
var _native_mask_count:=-1
var _solid_slabs:Array[Dictionary]=[]
var _stair_colliders:Array[Dictionary]=[]
const LevelID := "ET_MEADOWS_ART_TEST"
const WORLD := "res://assets/meadows_slice/world/"
const FALL_EDGES = preload("res://assets/meadows_slice/world/falls_soft_edges.gdshader")
const MEADOW_ZOOM := 1.24
const EXTENT := Vector2i(1280,720)
# Extra painted scenery for framing; gameplay coordinates stay on the original plate.
const CAMERA_ART := Rect2i(-112,-152,1504,912)
const CAMERA_HAT_MARGIN := 264.0
const CAMERA_SIDE_MARGIN := 108.0
const CAMERA_FOOT_MARGIN := 25.0
const Ground = preload("res://scripts/meadows/meadow_ground_contour.gd")
const PortalWallSurface=preload("res://scripts/meadows/meadow_portal_wall_surface.gd")
const LakeGeometry = preload("res://scripts/meadows/meadow_lake_geometry.gd")
# Preserve the original storage/spawn reference, not a traversal boundary.
const FIELD := Rect2(162, 325, 978, 238)
const TREE_FOOT := Vector2(970, 500)
# Local point inside the root fan, not the bottom of the texture rectangle.
const TREE_ART_CONTACT := Vector2(103, 250)
const TreeBase := Rect2(TREE_FOOT - Vector2(20, 10), Vector2(40, 20))
## Optional collision/shadow/hack fixture; never part of the default meadow view.
@export var qa_maple_enabled := false
var layer := Node2D.new()
var tree_visual: Sprite2D
var portal_cliff_visual:Sprite2D
var moon := Visual.new()
var cam := Camera2D.new()
var route := Router.new()
var _fall_frames: Array[Sprite2D] = []
var _daylight_backgrounds: Array[Sprite2D] = []
var _entrance := Vector2(240,440)
var _prev := Vector2.ZERO
var _water_seconds := 0.0
var _route_input := Vector2.ZERO
var _route_run := false
var _driven := false
var _gait := 0.0

func _location_id() -> String:
	return LevelID

func _ready() -> void:
	var file:=FileAccess.open(location_catalog_path,FileAccess.READ) if location_catalog_path.begins_with("res://") and location_catalog_path.ends_with(".json") else null
	var document:Variant=null
	if file!=null and file.get_length()<=Router.MAX_CATALOG_BYTES:
		document=JSON.parse_string(file.get_as_text())
	if not document is Dictionary or not route.import_catalog(document) or not spatial.import_catalog(document,route):
		push_error("Invalid F6 catalog: "+route.last_error+" "+spatial.last_error)
		set_physics_process(false)
		return
	var entry := spatial.resolve_entry(route,LevelID)
	if not entry.get("ok",false):
		set_physics_process(false)
		return
	_entrance = entry["position"]
	parameters = MeadowParameters.new()
	entities.cache_sorted_ids=true
	_prepare_map()
	commands.configure_world(entities)
	_build_art()
	actor = spawn_entity(PLAYER_DEFINITION, _entrance, entry.height)
	if not is_instance_valid(actor):
		push_error("Meadows entry unsuitable: no dry support")
		set_physics_process(false)
		return
	actor.reparent(layer, true)
	actor._marker.hide()
	actor.self_modulate.a = 0.0 # Hide fixture artwork, not the child sprite or collision body.
	actor.add_child(moon)
	_prev = actor.position
	cam.position = Vector2(640, 360)
	cam.zoom = Vector2.ONE * MEADOW_ZOOM
	cam.limit_left = CAMERA_ART.position.x
	cam.limit_top = CAMERA_ART.position.y
	cam.limit_right = CAMERA_ART.end.x
	cam.limit_bottom = CAMERA_ART.end.y
	cam.position_smoothing_enabled = true
	cam.position_smoothing_speed = 7.5
	add_child(cam)
	cam.make_current()
	_update_camera()
	cam.reset_smoothing()

func _prepare_map() -> void:
	invalidate_native_mask_rules()
	_decks.clear()
	_surfaces.clear()
	for id:String in spatial.regions:
		if spatial.regions[id].kind!="LAKE":_mount_region_geometry(id)
	if qa_maple_enabled:
		var record := {"bounds":TreeBase,"height":250.0,"layer":1}
		_walls.append(record)
		_build_wall(record)


func _mount_region_geometry(id:String)->void:
	var region:Dictionary=spatial.regions[id]
	var deck:Dictionary=region.deck.duplicate(true)
	if deck.has("outline"):
		deck.convex_outline=not deck.has("holes") and EntityBody.ElevationMotion.verified_convex_outline(deck.outline)
	if deck.has("holes"):
		deck.render_pieces=EntityBody.ElevationMotion.render_pieces(deck)
		deck.basin_depths=region.basins.map(func(b):return float(b.bottom))
	recovery_region_edges[id]=[]
	_decks.append(deck)
	_surfaces.append(deck)
	for wall:Dictionary in region.walls:
		var analytic:=wall.duplicate(true)
		var real_cliff:bool=wall.get("portal_wall_surface",false)
		if not region.segments.is_empty() and not real_cliff:analytic.native_boundary_band=true
		_walls.append(analytic)
		if region.segments.is_empty() or real_cliff:
			recovery_region_edges[id].append(_build_wall(wall,null,not real_cliff))
	if not region.segments.is_empty():
		var edge:=StaticBody2D.new()
		edge.name="PaintedMeadowEdge" if id==LevelID else "RegionEdge_"+id
		edge.disable_mode=CollisionObject2D.DISABLE_MODE_KEEP_ACTIVE
		edge.collision_layer=1
		edge.collision_mask=0
		var collider:=CollisionShape2D.new()
		var shape:=ConcavePolygonShape2D.new()
		shape.segments=region.segments
		collider.shape=shape
		edge.add_child(collider)
		add_child(edge)
		recovery_region_edges[id].append(edge)
	# The actual cut-out floor, bed, and bank share the authored water
	# footprint. No extra lip at height zero is registered for the rim.
	for basin:Dictionary in region.get("basins",[]):
		var bed:Dictionary={"bounds":basin.bounds,"height":basin.bottom,"safe":false,"basin_bed":true}
		bed.outline=EntityBody.ElevationMotion.ramp_outline(bed)
		bed.convex_outline=true
		_decks.append(bed)
		_surfaces.append(bed)
	for bank:Dictionary in region.get("basin_walls",[]):
		var wall:=bank.duplicate()
		_walls.append(wall)
		_build_wall(wall,null,false)
	# Solid side and a safe, exact top are two aspects of the same footprint.
	for terrace:Dictionary in region.get("terraces",[]):
		var wall:Dictionary=terrace.duplicate()
		_walls.append(wall)
		_build_wall(wall)
		# The ordinary wall builder also supplies an unsafe landing lip.
		# Keep its real collision response; only the exact top becomes a safe
		# placement, recovery, portal and authored-body surface.
		var top:Dictionary={"bounds":wall.bounds,"height":wall.height}
		_decks.append(top)
		_surfaces.append(top)
	# One-way decks do not create a planar collider or replace the lower
	# ground/water. Existing falling, grounding, portals, and saves all look
	# at these same top-surface records.
	for platform:Dictionary in region.get("platforms",[]):
		var top:Dictionary=platform.duplicate()
		_decks.append(top)
		_surfaces.append(top)
	for incline:Dictionary in region.get("ramps",[]):
		var top:Dictionary=incline.duplicate(true)
		_decks.append(top)
		_surfaces.append(top)
	# Finite slabs: native side collider, real solid underside and safe top.
	for slab:Dictionary in region.get("slabs",[]):
		var wall:Dictionary=slab.duplicate()
		_solid_slabs.append(wall)
		_walls.append(wall)
		_build_wall(wall)
		var top:Dictionary={"bounds":wall.bounds,"height":wall.height}
		_decks.append(top)
		_surfaces.append(top)
	# Each stair tread is a real solid side, exact top, and a short
	# permitted walking rise. No oversized unsafe landing lip.
	for tread:Dictionary in region.get("stair_steps",[]):
		var wall:=tread.duplicate()
		_walls.append(wall)
		var collider:=_build_wall(wall,null,false)
		_stair_colliders.append({"shape":wall,"node":collider})
		var top:Dictionary={"bounds":wall.bounds,"height":wall.height,"stair_step":true,"walk_up":true}
		_decks.append(top)
		_surfaces.append(top)
	for water:Dictionary in region.water:
		var volume:=WaterVolume.new(water.bounds,water.bottom,water.surface,water.flow,water.drag)
		volume.deep_basin=water.get("basin",false)
		if water.has("supply"):fountain_supply.register(volume,water.supply,id)
		else:_water_volumes.append(volume)


func _entity_location(point:Vector2)->String:
	return spatial.address_at(point)

# Reserve the original dynamic body budget independently of the catalog.
# The capacity is derived from the validated passport, never from mutable
# residents currently visible, deleted, moved or stowed in a save.
func _entity_limit()->int:
	return MAX_ENTITIES+spatial.population.size()


# The old flat spawn precheck treated every raised slab as a solid
# column down to the ground. F6 uses its actual finite lower face.
func _intersects_wall(point:Vector2,elevation:float)->bool:
	return not EntityBody.clears_walls(point,elevation,EntityBody.FOOT_RADIUS,_walls)

# Analytic queries and saved bodies use the actual smooth native perimeter.
# The eight-pixel outside bands are conservative ray/placement samples,
# not the actual collision shape. Near an oblique boundary they can
# overlap a perfectly legal resting or moving footprint.
func native_perimeter_clear(point:Vector2,height:float,radius:float,grounded:bool)->bool:
	var location:=spatial.address_at(point)
	var region:Dictionary=spatial.regions.get(location,{})
	if region.is_empty():return false
	var segments:PackedVector2Array=region.get("segments",PackedVector2Array())
	if segments.is_empty() or height>=Ground.WALL_HEIGHT:return true
	if not spatial.contains(point) and (grounded or not spatial.is_abyss_at(location,point)):return false
	for i in range(0,segments.size(),2):
		if point.distance_to(Geometry2D.get_closest_point_to_segment(point,segments[i],segments[i+1]))<radius-.01:return false
	return true

func _restore_body_state(candidate:ElevationBody,row:Dictionary)->bool:
	# Keep every real internal wall/slab and all the existing motion,
	# support and water validators. Replace only the approximation during
	# candidate restore; the original wall array remains the runtime one.
	var all_walls:Array[Dictionary]=candidate.walls
	candidate.walls=all_walls.filter(func(wall):return not wall.get("native_boundary_band",false))
	var accepted:=super._restore_body_state(candidate,row)
	candidate.walls=all_walls
	if not accepted:return false
	var anchor:Vector2=candidate.motion._safe_position
	if not native_perimeter_clear(candidate.position,candidate.motion.elevation,candidate.foot_radius(),candidate.motion.grounded) or not native_perimeter_clear(anchor,candidate.motion._safe_elevation,candidate.foot_radius(),true):return false
	if candidate.motion.elevation>=-.01:return true
	var region:Dictionary=spatial.regions.get(_entity_location(candidate.position),{})
	if region.get("basins",[]).is_empty() or not spatial.contains(candidate.position):return true
	for basin:Dictionary in region.basins:
		if basin.bounds.has_point(candidate.position) and candidate.motion.elevation>=float(basin.bottom)-.01:return true
	return false # below an intact ordinary floor is not a valid basin snapshot

func _spawn_on_support(body: EntityBody, point: Vector2, height: float) -> bool:
	return spatial.contains(point) and super._spawn_on_support(body, point, height)


func _build_entity(definition: Dictionary) -> EntityBody:
	var body := super._build_entity(definition)
	if is_instance_valid(body):
		body.size_scales_damage = true
	if is_instance_valid(body) and body.record.category in MeadowParameters.GIANT_FAUNA:
		# The reserve around the already scaled footprint must not become
		# another invisible wall when a creature fills half the clearing.
		body.support_extra_limit = 8.0
	return body



# Analytic outside bands represent the same smooth native boundary
# collider, but each used to be reconsidered for every native movement
# and look-ahead. OR-ing collision mask bits depends only on the height,
# bottom, layer and ghost-permeability tuple, never on a band footprint.
# Retain all original walls for actual casts, placement and clearance.
func invalidate_native_mask_rules()->void:
	physical_wall_revision+=1
	_native_mask_revision=-1
	_native_mask_count=-1

func native_mask_rules(body:ElevationBody)->Array[Dictionary]:
	# Bag interiors, temporary rooms and voids may swap a body's independent
	# wall array. Do not apply a global mask to another physical geometry.
	if not is_same(body.walls,_walls):return body.walls
	# The boundary bands are authored immutable geometry; the same
	# topology revision already owns airflow's spatial cache. Dynamic
	# gate/terrain/bag transactions invalidate it, including replacements
	# that leave the number of walls unchanged. Real dynamic dictionaries
	# stay live references, not copied vertical rules.
	if _native_mask_revision==physical_wall_revision and _native_mask_count==_walls.size():return _native_mask_rules
	_native_mask_revision=physical_wall_revision
	_native_mask_rebuilds+=1
	_native_mask_count=_walls.size()
	_native_mask_rules.clear()
	var seen:Dictionary={}
	for wall:Dictionary in _walls:
		if wall.get("stair_step",false):continue
		# Physical/dynamic walls are separate records; only static bands
		# describing one native boundary are safe to collapse.
		if not wall.get("native_boundary_band",false):
			_native_mask_rules.append(wall)
			continue
		var key:=[wall.height,wall.get("bottom"),wall.layer,wall.get("ghost_permeable",false)]
		if seen.has(key):continue
		seen[key]=true
		_native_mask_rules.append(wall)
	return _native_mask_rules

func _configure_body(body: ElevationBody, entity_id: String) -> void:
	super._configure_body(body, entity_id)
	body.motion.fast_stationary=true
	body.motion.footprint_radius=body.foot_radius()
	body.motion_mask_provider=native_mask_rules
	body.solid_slabs=_solid_slabs
	body.stair_colliders=_stair_colliders
	body.emergency_anchor = Vector3(_entrance.x,_entrance.y,0.0)

func _build_art() -> void:
	var plate := Sprite2D.new()
	plate.texture = load(WORLD + "meadow.webp")
	plate.centered = false
	plate.z_index = -20
	add_child(plate)
	_daylight_backgrounds.append(plate)
	var painted_margin := Sprite2D.new()
	painted_margin.texture = load(WORLD + "meadow-camera.webp")
	painted_margin.centered = false
	painted_margin.position = Vector2(CAMERA_ART.position)
	painted_margin.z_index = -20
	add_child(painted_margin)
	_daylight_backgrounds.append(painted_margin)
	portal_cliff_visual=Sprite2D.new()
	portal_cliff_visual.name="PortalCliff"
	PortalWallSurface.setup_art(portal_cliff_visual)
	add_child(portal_cliff_visual)
	_daylight_backgrounds.append(portal_cliff_visual)
	var fall_material := ShaderMaterial.new()
	fall_material.shader = FALL_EDGES
	for spec in [["far",Vector2(477,29)], ["near",Vector2(106,195)]]:
		var fall := Sprite2D.new()
		fall.texture = load(WORLD + "falls_%s.webp" % spec[0])
		fall.material = fall_material
		fall.hframes = 4
		fall.vframes = 3
		fall.centered = false
		fall.z_index = -19
		fall.position = spec[1]
		add_child(fall)
		_fall_frames.append(fall)
	move_child(portal_cliff_visual,get_child_count()-1)
	for id:String in spatial.regions:
		var region:Dictionary=spatial.regions[id]
		if region.kind!="POLYGON":continue
		var backdrop:=Sprite2D.new()
		backdrop.name="RegionArt_"+id
		backdrop.texture=region.plate
		backdrop.centered=false
		backdrop.position=region.bounds.position
		backdrop.scale=region.bounds.size/backdrop.texture.get_size()
		backdrop.z_index=-20
		add_child(backdrop)
		_daylight_backgrounds.append(backdrop)
		for view_spec:Dictionary in region.get("ambient_carriers",[]):
			var assembly:=AmbientCarrier.new()
			assembly.mount(view_spec)
			add_child(assembly)
			if not ambient_carrier_views.has(view_spec.id):ambient_carrier_views[view_spec.id]=[]
			ambient_carrier_views[view_spec.id].append(assembly)
			# Shared ambient palette; these are ordinary painted sprites.
			_daylight_backgrounds.append(assembly.island)
			_daylight_backgrounds.append(assembly.bearer)
	layer.y_sort_enabled = true
	add_child(layer)
	if not qa_maple_enabled:
		return
	tree_visual = Sprite2D.new()
	tree_visual.texture = load(WORLD + "maple.webp")
	tree_visual.position = TREE_FOOT
	layer.add_child(tree_visual)
	tree_visual.offset = tree_visual.texture.get_size() * 0.5 - TREE_ART_CONTACT
	var shade := Sprite2D.new()
	shade.texture = _tree_contact_shadow()
	shade.position = TREE_FOOT + Vector2(0, 3)
	shade.z_index = -1
	shade.scale = Vector2(1.0,1.0)
	layer.add_child(shade)
	for tuft in [Vector2(-39, 3), Vector2(29, 7)]:
		_add_root_grass(TREE_FOOT + tuft)

func _add_root_grass(point: Vector2) -> void:
	# Two short clumps pass in front of the side roots; the trunk stays visible.
	var tuft := Node2D.new()
	tuft.position = point
	layer.add_child(tuft)
	var blades := [
		PackedVector2Array([Vector2(-8,2),Vector2(-11,-6),Vector2(-3,-1),Vector2(-3,2)]),
		PackedVector2Array([Vector2(-4,2),Vector2(-4,-9),Vector2(1,-2),Vector2(2,2)]),
		PackedVector2Array([Vector2(0,2),Vector2(9,-6),Vector2(6,1),Vector2(4,3)]),
	]
	var greens := [Color("#99ba25"),Color("#c1d93c"),Color("#a8c627")]
	for i in blades.size():
		var blade := Polygon2D.new()
		blade.polygon = blades[i]
		blade.color = greens[i]
		tuft.add_child(blade)

func _tree_contact_shadow() -> Texture2D:
	var im := Image.create_empty(118, 26, false, Image.FORMAT_RGBA8)
	for y in range(im.get_height()):
		for x in range(im.get_width()):
			var r := Vector2((x-58.5)/58.5, (y-12.5)/12.5).length()
			var ambient := pow(maxf(0.0, 1.0-r), 1.6) * 0.28
			var contact := clampf(1.0-Vector2((x-58.5)/39.0, (y-12.5)/7.0).length(), 0.0, 1.0) * 0.32
			im.set_pixel(x, y, Color(0.21, 0.26, 0.08, ambient + contact))
	return ImageTexture.create_from_image(im)

func _manual_run_requested() -> bool:
	return Input.is_physical_key_pressed(KEY_SHIFT)

func _physics_process(dt: float) -> void:
	# Outside the virtual frame the same visual belongs to the desktop.
	# Do not sample player keys or update the parked actor/cel.
	if not actor.stowed:
		var actual_delta:Vector2=actor.position-_prev
		var travel := actual_delta.length()
		_prev = actor.position
		var movement := _route_input if _driven else _keyboard_movement()
		movement = movement.limit_length()
		var sprint_requested := _route_run if _driven else _manual_run_requested()
		var player_dt := _actor_delta(dt)
		var run := _can_sprint_this_tick(sprint_requested, player_dt)
		# A short first step for direct input. Keep authored routes and
		# sprint timing unchanged, including a complete stop at zero time.
		if not _driven and not run and player_dt > 0.0 and not movement.is_zero_approx():
			_gait = maxf(_gait, 0.32)
		_gait = move_toward(_gait, (1.0 if run else 0.86) if not movement.is_zero_approx() else 0.0, player_dt * 5.0)
		var drive := Vector2(movement.x,movement.y * 0.72)
		var body := actor as EntityBody
		# Pre-alpha run tuning is distinct from the universal MOVE_SPEED parameter.
		body.player_sprint_multiplier = 1.95
		body.sprinting = (run and not body.squeeze_jammed() and body.accepts_player_input() and _gait > 0.79 and not drive.is_zero_approx() and body.motion.grounded) or (bool(body.get_meta(&"lake_flee_sprint",false)) and body.get_parameter("ai_enabled") and body.motion.grounded)
		apply_player_input(drive * _gait)
		moon.body_visual_size = body.body_size
		moon.body_squeeze_ratio=body.visual_squeeze_ratio(body.body_size)
		if _custom_player_pose(dt):pass
		elif Knockdown.active(body):
			moon.show_knockdown(body,actor.motion.elevation)
		else:
			var aim:Vector2=body.get_meta(&"module_aim",Vector2.ZERO)
			if aim.y<-.25 and absf(aim.y)>=absf(aim.x)*.5:aim=Vector2.RIGHT if aim.x>=0 else Vector2.LEFT
			var pose_input:=Vector2.ZERO if body.squeeze_jammed() or body.has_meta(&"strong_hug_held") else (movement if body.accepts_player_input() else actual_delta.normalized())
			moon.show_pose(pose_input, travel, body.sprinting, actor.motion.elevation,aim,actual_delta)
			moon.advance_idle(_idle_visual_delta(dt,player_dt), pose_input.length_squared() <= 0.002 and travel < 0.035 and body.motion.grounded,_idle_blink_window())
			if body.is_squeezed():moon.visual_state="loaf"
	_water_seconds += _ambient_delta(dt)
	for fall in _fall_frames:
		fall.frame = floori(fmod(_water_seconds,1.1) / 1.1 * 12.0)
	_update_camera()

func _custom_player_pose(_dt:float)->bool:return false

func _can_sprint_this_tick(requested: bool, _dt: float) -> bool:
	return requested


func _actor_delta(dt: float) -> float:
	return dt


func _idle_visual_delta(_real_dt:float,player_dt:float) -> float:return player_dt


func _idle_blink_window() -> float:return 1.0


func _ambient_delta(dt: float) -> float:
	return dt

func camera_subject()->EntityBody:return actor


func _leave_generic_camera()->void:
	if _generic_camera_id.is_empty():return
	_generic_camera_id=""
	cam.limit_left=CAMERA_ART.position.x
	cam.limit_top=CAMERA_ART.position.y
	cam.limit_right=CAMERA_ART.end.x
	cam.limit_bottom=CAMERA_ART.end.y
	cam.zoom=Vector2.ONE*MEADOW_ZOOM


func _generic_camera(locked:=false)->bool:
	var id:=spatial.address_at(actor.position)
	var region:Dictionary=spatial.regions.get(id,{})
	if region.get("kind")!="POLYGON":
		_leave_generic_camera()
		return false
	var entering:=id!=_generic_camera_id
	_generic_camera_id=id
	var bounds:Rect2=region.bounds
	cam.limit_left=int(bounds.position.x)
	cam.limit_top=int(bounds.position.y)
	cam.limit_right=int(bounds.end.x)
	cam.limit_bottom=int(bounds.end.y)
	var fit:=get_viewport_rect().size/bounds.size
	cam.zoom=Vector2.ONE*maxf(fit.x,fit.y)*1.14
	if entering or not locked:
		var half:=get_viewport_rect().size/cam.zoom*.5
		var anchor:=camera_subject().position-Vector2(0,88+camera_subject().motion.elevation)
		cam.position=Vector2(_camera_axis(anchor.x,half.x,bounds.position.x,bounds.end.x),_camera_axis(anchor.y,half.y,bounds.position.y,bounds.end.y))
	if entering:cam.reset_smoothing()
	return true


func _update_camera() -> void:
	if _generic_camera():return
	var view := get_viewport_rect().size / cam.zoom
	var half := view * 0.5
	var body:=camera_subject()
	var anchor := body.position.lerp(Vector2(640,360),0.18)
	# Start from the old composition. Only move into the reserve when Luna
	# approaches a frame edge. This keeps the center of the meadow unchanged.
	var center := Vector2(
		_camera_axis(anchor.x, half.x, 0.0, EXTENT.x),
		_camera_axis(anchor.y - 88.0, half.y, 0.0, EXTENT.y))
	var visual_size := maxf(1.0, minf(float(body.get_parameter("size")), 1.2))
	var focal := body.position - Vector2(0, clampf(body.motion.elevation, 0.0, 40.0))
	center.x = clampf(center.x, focal.x + CAMERA_SIDE_MARGIN * visual_size - half.x,
		focal.x - CAMERA_SIDE_MARGIN * visual_size + half.x)
	center.x = _camera_axis(center.x, half.x, CAMERA_ART.position.x, CAMERA_ART.end.x)
	# Keep Luna's hat out of the corner HUD when she reaches a side bank.
	var left_gap := focal.x - (center.x - half.x)
	var right_gap := center.x + half.x - focal.x
	var hud_clearance := maxf(
		1.0 - smoothstep(122.0, 278.0, left_gap),
		1.0 - smoothstep(116.0, 202.0, right_gap))
	var head_room := CAMERA_HAT_MARGIN * visual_size + 130.0 * hud_clearance
	center.y = clampf(center.y, focal.y + CAMERA_FOOT_MARGIN - half.y,
		focal.y - head_room + half.y)
	cam.position = Vector2(center.x,
		_camera_axis(center.y, half.y, CAMERA_ART.position.y, CAMERA_ART.end.y))


func _camera_axis(value: float, half: float, low: float, high: float) -> float:
	if half * 2.0 >= high - low:
		return (low + high) * 0.5
	return clampf(value, low + half, high - half)


# Headless contract tests drive the same movement method; normal entry has no scripted input.
func set_test_input(value: Vector2, run: bool = false) -> void:
	_driven = true
	_route_input = value
	_route_run = run

func _unhandled_key_input(_event: InputEvent) -> void:
	pass
func _draw() -> void:
	pass
