extends MeshInstance3D
## Same rising optical aura as the approved 2D stance, placed behind the
## real actor along the camera depth axis, with normal depth testing.
const AURA=preload("res://mechanics/element_stance_3d.gdshader")
var phase:=0.
var strength:=0.
var material:ShaderMaterial
func _ready():
	add_child(star);star.top_level=true
	var q:=QuadMesh.new();q.size=Vector2.ONE;mesh=q
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material=ShaderMaterial.new();material.shader=AURA;material_override=material
	hide()
func present(active:bool,tint:Color,dt:float,feet:Vector3,size_value:float,camera:Camera3D):
	strength=move_toward(strength,1. if active else 0.,dt*(7. if active else 4.5))
	visible=strength>.005
	if not visible:star.hide();phase=0.;return
	phase=fposmod(phase+dt/1.65,64.)
	var v:=camera.global_basis
	var height:=2.15*size_value
	var width:=1.62*size_value
	var center:=feet+v.y*height*.48-v.z*.38*size_value
	global_transform=Transform3D(Basis(v.x*width,v.y*height,v.z),center)
	material.set_shader_parameter("element_color",tint)
	material.set_shader_parameter("flow_phase",phase)
	material.set_shader_parameter("charge_strength",strength)

# Only the optical haze sits behind the actor. The little four-point
# glint has depth and stays on the real world-space tip as the arm turns.
var star=preload("res://mechanics/constellation_3d.gd").new()
func focus(point:Vector3,view:Basis,tint:Color,size_value:float,casting:bool):
	if not visible:return
	star.global_transform=Transform3D(Basis.IDENTITY,point)
	var pulse:=.9+.10*cos(phase*TAU*3.)
	var size:=size_value*strength*(.118 if casting else .071)*pulse
	star.begin()
	star.star(view.z*.025*size_value,view,size,tint.lightened(.42),.30*sin(phase*TAU))
	if casting:
		star.star((view.x*.11+view.y*.10)*size_value,view,size*.34,Color("fff2b1"))
	star.finish()
