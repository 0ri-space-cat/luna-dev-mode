extends Node3D
## F6's pale eight-sided stone ward, adapted as a small spatial
## band around the actual living collider, not as a second body.
var band:MeshInstance3D
func _ready():
 name="AlchemyStoneWard";band=MeshInstance3D.new();var mesh:=TorusMesh.new()
 mesh.inner_radius=.91;mesh.outer_radius=1.09;mesh.rings=8;mesh.ring_segments=6
 band.mesh=mesh
 var mat:=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.albedo_color=Color("#b4adbd")
 band.material_override=mat;band.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(band)
func present(radius:float,height:float):
 var reach:=radius*1.50+.06
 band.position=Vector3.UP*height*.42;band.scale=Vector3(reach,reach*.78,reach)
