extends Node3D
## Presentation of a fictional spatial link. Trails are camera-facing tapered
## ribbons in world geometry, never a screen-space overlay or a projectile hit.
## The accepted physical placement is owned by SpatialPortalPair.
const LAYER:=1<<19
var flight_mesh:ImmediateMesh
var flight_model:MeshInstance3D
var impact_mesh:ImmediateMesh
var impact_model:MeshInstance3D
var start:Vector3
var end:Vector3
var color:Color
var axis:Vector3
var side:Vector3
var up:Vector3
var camera:Camera3D
var mouth:Dictionary
var age:=0.
var duration:=.15
const UNFURL:=.48

func setup(from:Vector3,to:Vector3,cam:Camera3D,hue:Color,aperture:Dictionary):
	start=from;end=to;camera=cam;color=hue;mouth=aperture
	axis=(end-start).normalized()
	if axis.length_squared()<.001:axis=Vector3.UP
	var cross:=axis.cross(Vector3.UP)
	side=cross.normalized() if cross.length_squared()>.01 else Vector3.RIGHT
	up=axis.cross(side).normalized()
	duration=clampf(start.distance_to(end)/25.,.085,.30)
	flight_mesh=ImmediateMesh.new()
	flight_model=_instance(flight_mesh)
	impact_mesh=ImmediateMesh.new()
	impact_model=_instance(impact_mesh)
	impact_model.hide()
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

func _draw_impact(t:float):
	impact_mesh.clear_surfaces()
	impact_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var basis:Basis=mouth.basis
	var radius:Vector2=mouth.radii
	var center:Vector3=mouth.center+mouth.normal*.063
	var envelope:=sin(PI*t)
	# Three fine arcs chase the active spiral seam and lift subtly
	# from the surface. They stay inside the fitted ellipse.
	for arm in 3:
		var pts:=PackedVector3Array();var widths:=PackedFloat32Array();var cols:=PackedColorArray()
		for j in 15:
			var u:=float(j)/14.
			var angle:=TAU*(t*1.4+arm/3.-u*.24)
			var r:=clampf(lerpf(.08,.99,smoothstep(0.,.9,t)+u*.10),.05,1.)
			pts.append(center+basis.x*cos(angle)*radius.x*r+basis.y*sin(angle)*radius.y*r+mouth.normal*(.035*sin(u*PI)+.028*envelope))
			widths.append(.023*envelope*sin(u*PI)+.001)
			var tint:=color.lerp(Color.WHITE,.70);tint.a=envelope*.90;cols.append(tint)
		_ribbon(impact_mesh,pts,widths,cols)
	# Tiny tapered rays mark the exact impact while the aperture opens.
	if t<.52:
		for spark in 8:
			var theta:=TAU*float(spark)/8.+.35
			var direction:=basis.x*cos(theta)+basis.y*sin(theta)
			var r:=radius.x*.52*smoothstep(0.,.52,t)
			var a:Vector3=center+direction*r+mouth.normal*.08*sin(t*PI)
			var b:Vector3=a+direction*.10*(1.-2.*t)
			var tint:=color.lerp(Color.WHITE,.72);tint.a=1.-t*1.8
			_ribbon(impact_mesh,PackedVector3Array([a,a.lerp(b,.40),b]),PackedFloat32Array([.001,.018,.001]),PackedColorArray([tint,tint,tint]))
	impact_mesh.surface_end()

## -1 means the energy has not reached the fitted plane; 0..1 describes
## the actual aperture's reveal. Clocked by gameplay dt, not wall time.
func advance(dt:float)->float:
	age+=dt
	if age<duration:
		_draw_flight(age/duration);return -1.
	flight_model.hide()
	var t:=clampf((age-duration)/UNFURL,0.,1.)
	if t<1.:
		impact_model.show();_draw_impact(t)
	else:
		impact_model.hide()
	return t
