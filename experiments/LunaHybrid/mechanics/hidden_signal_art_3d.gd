extends Node3D
## Cosmetic signal attached to the existing ranged shot. The transport owns
## contact, reflection and permissions. This node owns no ray or area.
const INK=preload("res://mechanics/hidden_signal_3d.gdshader")
const Brush=preload("res://mechanics/constellation_3d.gd")
const CYAN=Color("#28ddff")
const PINK=Color("#ff329f")
const PLUM=Color("#512383")
const WHITE=Color("#fff6ff")
const MUZZLE:=.205
const BOUNCE:=.23
const CONTACT:=.335
var core:=MeshInstance3D.new()
var paint:=ShaderMaterial.new()
var lines:=Brush.new()
var age:=0.
var duration:=0.
var heading:=Vector3.FORWARD
var origin:=Vector3.ZERO
var view:Camera3D
var surface:=Vector3.ZERO

func start(direction:Vector3,camera:Camera3D,seconds:=.0,normal:=Vector3.ZERO):
	surface=normal.normalized()
	view=camera
	duration=seconds
	redirect(direction)
	var bubble:=SphereMesh.new()
	bubble.radius=1.;bubble.height=2.;bubble.radial_segments=32;bubble.rings=16
	core.mesh=bubble
	core.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	paint.shader=INK
	paint.set_shader_parameter("pulse",duration>0.)
	core.material_override=paint
	add_child(core);add_child(lines)
	_layout()

func redirect(direction:Vector3):
	heading=direction.normalized()
	origin=global_position

func advance(dt:float):
	age+=dt
	if not is_instance_valid(view) or (duration>0. and age>=duration):
		hide();queue_free();return
	_layout()

func _layout():
	var axes:=view.global_basis.orthonormalized()
	# Keep the burst on the impact plane. A nearly edge-on wall would
	# flatten the entire star, so let its near half break away in depth.
	if surface!=Vector3.ZERO:
		var facing:=surface.dot(axes.z)
		var tangent:=axes.y.cross(surface)
		if facing>.38 and tangent.length_squared()>.001:
			var x:=tangent.normalized()
			axes=Basis(x,surface.cross(x),surface)
		core.position=surface*(.024 if facing>.38 else .076)
	var u:=clampf(age/duration,0.,1.) if duration>0. else .0
	var radius:=.353
	if duration>0.:
		var reach:=.79 if duration==CONTACT else .51 if duration==BOUNCE else .39
		radius=reach*(.32+.68*(1.-pow(1.-u,3.)))
	core.basis=axes.scaled_local(Vector3(radius,radius,radius*.42))
	paint.set_shader_parameter("clock",age)
	paint.set_shader_parameter("life",u)
	lines.begin()
	if duration>0.:_breakup(axes,u,radius)
	else:_wake(axes)
	lines.finish()

func _wake(axes:Basis):
	# A reflection resets the tail at the wall. It never stretches behind
	# the muzzle or backwards through the wall as the packet changes course.
	var length:=minf(.93,global_position.distance_to(origin))
	if length<.1:return
	var split:=axes.y*lerpf(.046,.089,.5+.5*sin(age*34.))
	var tick:=floorf(age*17.)
	for i in 3:
		var signum:=float(i-1)
		var offset:=split*signum
		var glitch:=axes.x*(.033*sin(tick*2.7+float(i)))*signum
		var limit:=length*(1.-absf(signum)*.20)
		var path:=PackedVector3Array()
		for j in 8:
			var t:=float(j)/7.
			var jump:=axes.y*(.033*sin(tick+1.6*i)) if j in [3,4] else Vector3.ZERO
			path.append(-heading*limit*t+offset+glitch+jump)
		var color:Color=[CYAN,PLUM,PINK][i]
		lines.stroke(path,.036 if i==1 else .024,color,color.lightened(.42))
		if i==1:lines.stroke(path,.013,WHITE,CYAN)
		var tip:=path[6]+offset*.70
		lines.stroke(PackedVector3Array([tip,tip-heading*.05,tip-heading*.105]),.021,color,WHITE)

func _breakup(axes:Basis,u:float,radius:float):
	var fall:=1.-smoothstep(.42,.85,u)
	if fall<=0.:return
	for i in 6:
		var a:=TAU*i/6.+.42
		var dir:=axes.x*cos(a)+axes.y*sin(a)
		var at:=dir*radius*(.54+.34*u)+axes.z*radius*(.15+.09*sin(3.*a))
		var dx:=axes.x*radius*(.14+.09*sin(i+floorf(age*17.)))
		var color:=PINK if i%2==0 else CYAN
		lines.stroke(PackedVector3Array([at-dx,at,at+dx]),.028*fall,color,WHITE)
		if i%3==0:lines.star(at-dx,axes,radius*.137*fall,color)
