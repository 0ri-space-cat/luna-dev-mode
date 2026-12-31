extends Node3D
## Presentation of a fictional spatial link. Trails are camera-facing tapered
## ribbons in world geometry, never a screen-space overlay or a projectile hit.
## The accepted physical placement is owned by SpatialPortalPair.
const LAYER:=1<<19
var flight_mesh:ImmediateMesh
var flight_model:MeshInstance3D
var start:Vector3
var end:Vector3
var color:Color
var axis:Vector3
var side:Vector3
var up:Vector3
var camera:Camera3D
var age:=0.
var duration:=.15
const OPEN_DURATION:=.48

func setup(from:Vector3,to:Vector3,cam:Camera3D,hue:Color,_aperture:Dictionary):
	start=from;end=to;camera=cam;color=hue
	axis=(end-start).normalized()
	if axis.length_squared()<.001:axis=Vector3.UP
	var cross:=axis.cross(Vector3.UP)
	side=cross.normalized() if cross.length_squared()>.01 else Vector3.RIGHT
	up=axis.cross(side).normalized()
	duration=clampf(start.distance_to(end)/25.,.085,.30)
	flight_mesh=ImmediateMesh.new()
	flight_model=_instance(flight_mesh)
	_draw_flight(0.)

func _instance(mesh:ImmediateMesh)->MeshInstance3D:
	var m:=MeshInstance3D.new();m.mesh=mesh
	m.layers=LAYER
	m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material:=StandardMaterial3D.new()
	material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo=true
	material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	material.depth_draw_mode=BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.material_override=material
	add_child(m)
	return m

func _ribbon(mesh:ImmediateMesh,points:PackedVector3Array,widths:PackedFloat32Array,colors:PackedColorArray):
	if points.size()<2:return
	var view:=camera.global_basis.z if is_instance_valid(camera) else Vector3.BACK
	for i in points.size()-1:
		var tangent:Vector3=(points[i+1]-points[i]).normalized()
		var lateral:=view.cross(tangent).normalized()
		if lateral.length_squared()<.001:lateral=side
		var previous_left:=points[i]-lateral*widths[i]
		var previous_right:=points[i]+lateral*widths[i]
		var next_left:=points[i+1]-lateral*widths[i+1]
		var next_right:=points[i+1]+lateral*widths[i+1]
		mesh.surface_set_color(colors[i]);mesh.surface_add_vertex(previous_left)
		mesh.surface_set_color(colors[i]);mesh.surface_add_vertex(previous_right)
		mesh.surface_set_color(colors[i+1]);mesh.surface_add_vertex(next_left)
		mesh.surface_set_color(colors[i]);mesh.surface_add_vertex(previous_right)
		mesh.surface_set_color(colors[i+1]);mesh.surface_add_vertex(next_right)
		mesh.surface_set_color(colors[i+1]);mesh.surface_add_vertex(next_left)

func _draw_flight(t:float):
	flight_mesh.clear_surfaces()
	flight_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var position:=start.lerp(end,t)
	var span:=minf(start.distance_to(end)*t,1.30)
	# Two winding filaments frame an ivory-hot core. The first/last
	# points taper to nothing, avoiding the old elongated sphere shape.
	for strand in 4:
		var pts:=PackedVector3Array();var widths:=PackedFloat32Array();var cols:=PackedColorArray()
		for j in 17:
			var u:=float(j)/16.
			var length:=span*(.88 if strand<2 else 1.)
			var taper:=pow(sin(u*PI),.64)
			var helix:float=sin(u*PI)*.105 if strand<2 else 0.
			var angle:float=age*36.+u*TAU*1.35+strand*PI
			var offset:Vector3=(side*cos(angle)+up*sin(angle))*helix
			pts.append(position-axis*length*(1.-u)+offset)
			widths.append(taper*(.024 if strand<2 else .072 if strand==2 else .032)+.001)
			var tint:=color.lerp(Color.WHITE,.08 if strand<2 else .35 if strand==2 else .88)
			tint.a=clampf(.20+.80*u,0.,1.)*(.92 if strand<2 else .98)
			cols.append(tint)
		_ribbon(flight_mesh,pts,widths,cols)
	flight_mesh.surface_end()

## -1 means the energy has not reached the fitted plane; 0..1 describes
## the actual aperture's reveal. Clocked by gameplay dt, not wall time.
func advance(dt:float)->float:
	age+=dt
	if age<duration:
		_draw_flight(age/duration);return -1.
	flight_model.hide()
	return clampf((age-duration)/OPEN_DURATION,0.,1.)
