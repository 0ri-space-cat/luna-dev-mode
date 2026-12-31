extends MeshInstance3D
## Bounded, real volumetric held fire. A is the illustrated default; B
## remains a softer comparison variant. No smoke is emitted by the jet.
const VOLUME=preload("res://mechanics/fire_gas_volume.gdshader")
var material:ShaderMaterial
var variant:=0
var drawn_start:=Vector3.ZERO
var drawn_end:=Vector3.ZERO
var drawn_axis:=Vector3.BACK
var drawable:=false
var last_x:=Vector3.ZERO
func setup(which:int):
	var box:=BoxMesh.new();box.size=Vector3.ONE;mesh=box
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material=ShaderMaterial.new();material.shader=VOLUME;material_override=material
	variant=clampi(which,0,1)
	material.set_shader_parameter("visual_variant",variant)
	hide()
func present(a:Vector3,b:Vector3,age:float,fade:float,ball:=false,width_scale:=1.):
	var length:=a.distance_to(b)
	drawn_start=a;drawn_end=b;drawn_axis=a.direction_to(b)
	drawable=length>.012 and fade>.001
	visible=drawable
	if not drawable:return
	var axis:=drawn_axis
	var up:=Vector3.UP if absf(axis.dot(Vector3.UP))<.96 else Vector3.FORWARD
	# Parallel-transport the cross-section during continuous turns. Using
	# a fresh world-up basis snaps the turbulence near vertical headings.
	var x:=last_x-axis*last_x.dot(axis)
	if x.length_squared()<.005:x=up.cross(axis)
	x=x.normalized();last_x=x
	var y:=axis.cross(x).normalized()
	# The box has real width, depth and the collision-checked longitudinal
	# extent. The shader never draws its faces, only density within it.
	var diameter:=minf(length*1.04,.59) if ball else minf(length*.64*width_scale,1.08*width_scale)
	global_transform=Transform3D(Basis(x*diameter,y*diameter,axis*length),a.lerp(b,.5))
	material.set_shader_parameter("volume_kind",1 if ball else 0)
	material.set_shader_parameter("age",age)
	material.set_shader_parameter("fade",fade)
	material.set_shader_parameter("span_scale",maxf(2.4,length*3.35))
