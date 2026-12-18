extends Node2D
## A real 3D render of the 2D+height nav surface. The projected camera axes
## reproduce the authored 2D framing, so this never changes where feet land.

const FLOOR = preload("res://assets/meadows_slice/fx/underside_floor.gdshader")
const WASH = preload("res://assets/meadows_slice/fx/underside_wash.gdshader")
const TILT := 0.95
var _volume := SubViewport.new()
var _camera := Camera3D.new()
var _floor := MeshInstance3D.new()
var _edges := MeshInstance3D.new()
var _screen := Sprite2D.new()
var _wash := ColorRect.new()
var _drawn_open := false


func _ready() -> void:
	z_index = -18
	_volume.transparent_bg = true
	_volume.msaa_3d = Viewport.MSAA_2X
	_volume.own_world_3d = true
	_volume.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_volume)
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.far = 6000.0
	_volume.add_child(_camera)
	_camera.make_current()
	var height_map := Vector3(1.0,1.0 / cos(TILT),1.0 / sin(TILT))
	_floor.scale = height_map
	var floor_material := ShaderMaterial.new()
	floor_material.shader = FLOOR
	_floor.material_override = floor_material
	_volume.add_child(_floor)
	_edges.scale = height_map
	_edges.position.y = .07
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color = Color("#58cce0")
	_edges.material_override = ink
	_volume.add_child(_edges)
	var wash_material := ShaderMaterial.new()
	wash_material.shader = WASH
	_wash.material = wash_material
	_wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_wash)
	_screen.centered = false
	_screen.texture = _volume.get_texture()
	add_child(_screen)
	hide()


func present(probe, viewport: Viewport) -> void:
	if not probe.player_outside():
		if visible:
			hide()
			_volume.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	if not visible or _drawn_open != probe.open:
		_drawn_open = probe.open
		_floor.mesh = probe.visible_surface_mesh()
		_edges.mesh = probe.visible_support_mesh()
		_volume.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		show()
	var canvas := viewport.get_canvas_transform()
	var raster := viewport.get_visible_rect().size
	if raster.x < 2.0 or raster.y < 2.0:
		return
	transform = canvas.affine_inverse()
	var pixels := Vector2i(raster)
	if _volume.size != pixels:
		_volume.size = pixels
		_wash.size = raster
	var center := transform * (raster * .5)
	var target := Vector3(center.x,0.0,center.y / sin(TILT))
	var backwards := Vector3(0.0,sin(TILT),cos(TILT))
	_camera.size = raster.y / canvas.y.length()
	_camera.look_at_from_position(target + backwards * 2300.0,target)
