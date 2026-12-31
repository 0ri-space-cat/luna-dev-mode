extends MeshInstance3D
## Same rising optical aura as the approved 2D stance, placed behind the
## real actor along the camera depth axis, with normal depth testing.
const AURA=preload("res://mechanics/element_stance_3d.gdshader")
var phase:=0.
var strength:=0.
var material:ShaderMaterial
func _ready():
	var q:=QuadMesh.new();q.size=Vector2.ONE;mesh=q
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material=ShaderMaterial.new();material.shader=AURA;material_override=material
	hide()
func present(active:bool,tint:Color,dt:float,feet:Vector3,size_value:float,camera:Camera3D):
	strength=move_toward(strength,1. if active else 0.,dt*(7. if active else 4.5))
	visible=strength>.005
	if not visible:phase=0.;return
	phase=fposmod(phase+dt/1.65,64.)
	var v:=camera.global_basis
	var height:=2.15*size_value
	var width:=1.53*size_value
	var center:=feet+v.y*height*.48-v.z*.38*size_value
	global_transform=Transform3D(Basis(v.x*width,v.y*height,v.z),center)
	material.set_shader_parameter("element_color",tint)
	material.set_shader_parameter("flow_phase",phase)
	material.set_shader_parameter("charge_strength",strength)
