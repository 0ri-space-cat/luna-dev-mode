extends Node2D
## A visual-only destination aperture. No scene replication, collisions or transit logic.
const APERTURE = preload("res://assets/meadows_slice/fx/meadow_portal_aperture.gdshader")
const PLATE = preload("res://assets/meadows_slice/world/meadow.webp")
const LAKE_PLATE=preload("res://assets/meadows_slice/world/duplication_lake.webp")
const LakeGeometry=preload("res://scripts/meadows/meadow_lake_geometry.gd")
const FLOOR_WIDTH := 94.0
const FLOOR_HEIGHT := 45.0
const FLOOR_INNER_RADII := Vector2(FLOOR_WIDTH,FLOOR_HEIGHT)*.5*.918
const SKY_RECT := Rect2(1038,0,180,49)
const WallSurface=preload("res://scripts/meadows/meadow_portal_wall_surface.gd")
const WALL_WIDTH := WallSurface.APERTURE_WIDTH
const WALL_HEIGHT := WallSurface.APERTURE_HEIGHT
const VIEW_SIZE := Vector2i(190, 248)
const VIEW_ZOOM := 1.13
const COLORS := [Color("#61cbff"), Color("#ffb564")]
const VIEW_CLAMP_RECT := Rect2(Vector2.ZERO, Vector2(1280.0, 720.0))

var _glass := ColorRect.new()
var _ink := ShaderMaterial.new()
var _view := SubViewport.new()
var _world := Node2D.new()
var _sky := Sprite2D.new()
var _sky_location:=""
var _meadow_sky:=AtlasTexture.new()
var _cave_roof:=AtlasTexture.new()
var _authored_sky:=AtlasTexture.new()
var _plate := Sprite2D.new()
var _cliff:=Sprite2D.new()
var _actors: Dictionary = {}


func _ready() -> void:
	_view.disable_3d = true
	_view.size = VIEW_SIZE
	_view.world_2d = World2D.new()
	_view.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_LINEAR
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_view)
	_meadow_sky.atlas = PLATE
	_meadow_sky.region = SKY_RECT
	_cave_roof.atlas=LAKE_PLATE
	var art_size:=LAKE_PLATE.get_size()
	_cave_roof.region=Rect2(art_size*Vector2(.40,.035),art_size*Vector2(.20,.11))
	_sky.texture = _meadow_sky
	_sky.centered = false
	_sky.scale = Vector2(VIEW_SIZE) / SKY_RECT.size
	_sky.z_index = -22
	_view.add_child(_sky)
	_view.add_child(_world)
	_world.y_sort_enabled = true
	_plate.texture = PLATE
	_plate.centered = false
	_plate.z_index = -20
	_world.add_child(_plate)
	WallSurface.setup_art(_cliff)
	_world.add_child(_cliff)
	_cliff.hide()
	_ink.shader = APERTURE
	_ink.set_shader_parameter(&"destination", _view.get_texture())
	_glass.material = _ink
	_glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_glass)
	hide()


static func aperture_size(wall: bool, size: float) -> Vector2:
	return (Vector2(WALL_WIDTH,WALL_HEIGHT) if wall else Vector2(FLOOR_WIDTH,FLOOR_HEIGHT))*size


static func aperture_center(point: Vector3, wall: bool, size:=1.0) -> Vector2:
	# A resized vertical aperture grows up from its actual wall-foot anchor.
	return Vector2(point.x,point.y-point.z-(WALL_HEIGHT*.5*size if wall else 0.0))


## world is the Meadows interface_demo scene; mouth coordinates use world X/Y + elevation.
## Slot is 0 for cyan or 1 for amber. The destination can be INF while unpaired.
func present(world: Node, slot: int, from: Vector3, to: Vector3,
		wall: bool, linked: bool, phase: float, flash: float, destination_wall: bool, size := 1.0, destination_size := 1.0, opening:=1.0) -> void:
	visible = from.is_finite()
	if not visible:
		_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	var aperture := aperture_size(wall,size)
	position = aperture_center(from,wall,size)
	z_index = 0 if wall else -1
	_glass.size = aperture * 1.20
	_glass.position = -_glass.size * 0.50
	_glass.pivot_offset = _glass.size*.5
	# Keep the real aperture dimensions and destination optics stable;
	# only the visible pane blooms outward from the precise shot center.
	var bloom:=maxf(.075,smoothstep(0.,1.,opening))
	_glass.scale = Vector2.ONE*bloom
	_glass.modulate.a=lerpf(.72,1.,bloom)
	var use_view := linked and to.is_finite()
	_ink.set_shader_parameter(&"rim", COLORS[clampi(slot, 0, 1)])
	_ink.set_shader_parameter(&"paired", linked)
	_ink.set_shader_parameter(&"phase", phase)
	_ink.set_shader_parameter(&"flash", maxf(flash,.65*(1.-bloom)))
	_ink.set_shader_parameter(&"has_view", use_view)
	_view.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if use_view else SubViewport.UPDATE_DISABLED
	if use_view:
		_update_destination(world, to, destination_wall, destination_size)


func _update_destination(world: Node, to: Vector3, wall: bool, size: float) -> void:
	var mouth := Vector2(to.x,to.y-to.z)
	var padding := Vector2(VIEW_SIZE)*0.50 * size / VIEW_ZOOM
	var center := mouth - Vector2(0.,46.0)
	var projection := Vector2.ONE*VIEW_ZOOM
	var location:String=world._entity_location(Vector2(to.x,to.y))
	if _sky_location!=location:
		_sky_location=location
		var region:Dictionary=world.spatial.regions.get(location,{})
		if region.get("kind")=="POLYGON":
			_authored_sky.atlas=region.plate
			var uv:Rect2=region.portal_sky_uv
			_authored_sky.region=Rect2(uv.position*region.plate.get_size(),uv.size*region.plate.get_size())
			_sky.texture=_authored_sky
		else:_sky.texture=_cave_roof if location==LakeGeometry.ID else _meadow_sky
		_sky.scale=Vector2(VIEW_SIZE)/_sky.texture.get_size()
	_sky.visible = not wall
	_plate.visible = wall
	_cliff.visible=wall and location==WallSurface.LOCATION and is_instance_valid(world.portal_cliff_visual)
	if _cliff.visible:
		_cliff.material=world.portal_cliff_visual.material
		_cliff.modulate=world.portal_cliff_visual.modulate
	if wall:
		center = center.clamp(VIEW_CLAMP_RECT.position + padding,VIEW_CLAMP_RECT.end - padding)
	else:
		# Looking up through a ground mouth: sky, plus bodies directly over it.
		# Nearby meadow terrain is behind the aperture plane, not in the view.
		center = mouth - Vector2(0.,28.0)
		projection = Vector2(1.95,2.7)
	projection /= size
	_world.position = Vector2(VIEW_SIZE)*0.50 - center*projection
	_world.scale = projection
	var seen: Dictionary = {}
	if world.has_method(&"_visual_for_target") and is_instance_valid(world.actor):
		_copy_sprite(&"LUNA", world._visual_for_target("LUNA"), world.actor.position, center,padding, Vector2(to.x,to.y), wall, size, seen)
		for id: String in world.entities.list_ids():
			var entity: Node = world.entities.get_entity(id)
			if entity is Node2D:
				_copy_sprite(StringName(id), world._visual_for_target(id), entity.position,center,padding,Vector2(to.x,to.y),wall,size,seen)
	for id: StringName in _actors.keys():
		if not seen.has(id):
			_actors[id].hide()
			_actors[id].queue_free()
			_actors.erase(id)


func _copy_sprite(id: StringName, sprite: Sprite2D, feet: Vector2, center: Vector2, padding: Vector2,
		mouth: Vector2, wall: bool, size: float, seen: Dictionary) -> void:
	if not is_instance_valid(sprite) or not sprite.is_visible_in_tree() or sprite.texture == null:
		return
	var delta := (sprite.global_position - center).abs()
	if wall:
		if delta.x > padding.x + 82.0 or delta.y > padding.y + 105.0:
			return
	elif absf(feet.x-mouth.x)>48.0*size or absf(feet.y-mouth.y)>31.0*size:
		return
	# Some player entity IDs resolve to the same live cel as the dedicated Luna
	# entry. Do not layer a duplicate or render the host portal itself.
	if seen.values().has(sprite.get_instance_id()):
		return
	seen[id] = sprite.get_instance_id()
	var copy: Sprite2D = _actors.get(id)
	if copy == null:
		copy = Sprite2D.new()
		_world.add_child(copy)
		_actors[id] = copy
	copy.texture = sprite.texture
	copy.hframes = sprite.hframes
	copy.vframes = sprite.vframes
	copy.frame = sprite.frame
	copy.region_enabled = sprite.region_enabled
	copy.region_rect = sprite.region_rect
	copy.centered = sprite.centered
	copy.offset = sprite.offset
	copy.flip_h = sprite.flip_h
	copy.flip_v = sprite.flip_v
	copy.transform = sprite.global_transform
	copy.material = sprite.material
	copy.texture_filter = sprite.texture_filter
	copy.modulate = sprite.modulate
	copy.self_modulate = sprite.self_modulate
