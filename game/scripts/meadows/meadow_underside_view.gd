extends CanvasLayer
## A perspectival render of the real 2D+height collision world, on its own
## camera. Stored physics and the ordinary camera never change.

const FLOOR = preload("res://assets/meadows_slice/fx/underside_floor.gdshader")
const PROJECTION = preload("res://assets/meadows_slice/fx/underside_projection.gdshader")
const FIGURE = preload("res://assets/meadows_slice/fx/underside_wire_actor.gdshader")
const PLATE = preload("res://assets/meadows_slice/world/meadow.webp")
var _volume := SubViewport.new()
var _camera := Camera3D.new()
var _floor := MeshInstance3D.new()
var _edges := MeshInstance3D.new()
var _composite := ColorRect.new()
var _screen_copy := BackBufferCopy.new()
var _material := ShaderMaterial.new()
var _drawn_open := false
var phase := 0.0
var island_radius := 0.0
var _figures := {}


func _ready() -> void:
	layer = 3
	_volume.own_world_3d = true
	_volume.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_volume.msaa_3d = Viewport.MSAA_2X
	add_child(_volume)
	_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	_camera.fov = 52.0
	_camera.far = 6000.0
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#031020")
	_camera.environment = environment
	_volume.add_child(_camera)
	_camera.make_current()
	var floor_material := ShaderMaterial.new()
	floor_material.shader = FLOOR
	_floor.material_override = floor_material
	_volume.add_child(_floor)
	_edges.position.y = .10
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color = Color("#61dbf1")
	_edges.material_override = ink
	_volume.add_child(_edges)
	_screen_copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(_screen_copy)
	_material.shader = PROJECTION
	_material.set_shader_parameter(&"ordinary_plate",PLATE)
	_composite.material = _material
	_composite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_composite)
	_disable()


func _disable() -> void:
	_composite.hide()
	_screen_copy.hide()
	_volume.render_target_update_mode = SubViewport.UPDATE_DISABLED
	island_radius = 0.0


func present(probe, viewport: Viewport, dt: float) -> void:
	var scene = probe.home
	var original = scene.wand_pair.original
	var replica = scene.wand_pair.duplicate
	var player: Vector2 = scene.actor.position
	var r: float = 0.0 if original.carried else player.distance_to(original.ground_position) / original.radius
	if replica != null:
		r = minf(r,0.0 if replica.carried else player.distance_to(replica.ground_position) / replica.radius)
	var goal := smoothstep(.59,1.14,r)
	phase = move_toward(phase,goal,dt * 3.4)
	if phase <= 0.0:
		_disable()
		return
	if not _composite.visible or _drawn_open != probe.open:
		_drawn_open = probe.open
		_floor.mesh = probe.visible_surface_mesh(true)
		_edges.mesh = probe.visible_support_mesh(true)
		_volume.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		_composite.show()
		_screen_copy.show()
	var canvas := viewport.get_canvas_transform()
	var raster := viewport.get_visible_rect().size
	if raster.x < 2.0 or raster.y < 2.0:
		return
	var pixels := Vector2i(raster)
	if _volume.size != pixels:
		_volume.size = pixels
	_composite.size = raster
	var pivot: Vector2 = player.lerp(original.ground_position,.22) if not original.carried and r < 2.4 else player
	var look := Vector3(pivot.x,0.0,pivot.y - 94.0)
	_camera.look_at_from_position(look + Vector3(0.0,422.0,610.0),look)
	_material.set_shader_parameter(&"underside_view",_volume.get_texture())
	_material.set_shader_parameter(&"phase",phase)
	_material.set_shader_parameter(&"ordinary_origin",canvas.origin)
	_material.set_shader_parameter(&"ordinary_zoom",Vector2(canvas.x.x,canvas.y.y))
	_material.set_shader_parameter(&"camera_origin",_camera.position)
	_material.set_shader_parameter(&"camera_right",_camera.basis.x)
	_material.set_shader_parameter(&"camera_up",_camera.basis.y)
	_material.set_shader_parameter(&"camera_forward",-_camera.basis.z)
	var vertical := tan(deg_to_rad(_camera.fov) * .5)
	_material.set_shader_parameter(&"camera_tangent",Vector2(vertical*raster.aspect(),vertical))
	island_radius = lerpf(original.radius * 2.25,original.radius * .29,smoothstep(0.0,.86,phase))
	_material.set_shader_parameter(&"wand_island",_island(original,phase))
	_material.set_shader_parameter(&"other_island",_island(replica,phase))
	_put_figure("luna",scene.actor,scene.moon._sprite)
	_put_figure("fox",scene._fox,scene._fox_cel)


func _island(field, strength: float) -> Vector3:
	if field == null or field.carried:
		return Vector3.ZERO
	var p: Vector2 = field.ground_position
	return Vector3(p.x,p.y,lerpf(field.radius*2.25,field.radius*.29,smoothstep(0.0,.86,strength)))


func _put_figure(key: String, body: Node2D, art: Sprite2D) -> void:
	if not is_instance_valid(body) or not is_instance_valid(art) or art.texture == null:
		if _figures.has(key):
			_figures[key].hide()
		return
	if not _figures.has(key):
		var proxy := MeshInstance3D.new()
		proxy.mesh = QuadMesh.new()
		var tint := ShaderMaterial.new()
		tint.shader = FIGURE
		proxy.material_override = tint
		_volume.add_child(proxy)
		_figures[key] = proxy
	var proxy: MeshInstance3D = _figures[key]
	proxy.visible = body.is_visible_in_tree() and art.visible
	if not proxy.visible:
		return
	var texture := art.texture
	var region := Vector4(0.0,0.0,1.0,1.0)
	if texture is AtlasTexture:
		var box: Rect2 = texture.region
		texture = texture.atlas
		var extent := texture.get_size()
		region = Vector4(box.position.x/extent.x,box.position.y/extent.y,box.size.x/extent.x,box.size.y/extent.y)
	var tint: ShaderMaterial = proxy.material_override
	tint.set_shader_parameter(&"source_sheet",texture)
	tint.set_shader_parameter(&"sheet_region",region)
	tint.set_shader_parameter(&"mirrored",art.flip_h)
	var rect := art.get_rect()
	var size: Vector2 = rect.size * art.scale.abs()
	proxy.mesh.size = size
	var center: Vector2 = art.global_position + rect.get_center() * art.scale
	proxy.position = Vector3(center.x,body.global_position.y - center.y,body.global_position.y)
