extends Node3D
## A small warm halo on the actual local light source, no replacement
## of the approved model or aura's real social geometry.
var ring:MeshInstance3D
func _ready():
 name="AlchemyAngelHalo"
 ring=MeshInstance3D.new();var mesh:=TorusMesh.new();mesh.inner_radius=.92;mesh.outer_radius=1.08;mesh.rings=32;mesh.ring_segments=8;ring.mesh=mesh
 var mat:=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.albedo_color=Color("#ffe6a5");ring.material_override=mat;ring.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(ring)
func present(radius:float,height:float,luna:bool,phase:float):
 ring.scale=Vector3.ONE*(radius*1.12+.05);ring.position=Vector3.UP*(height*(1.15 if luna else 1.08)+.10+.014*sin(phase*3.))
