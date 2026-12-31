extends StaticBody3D
## The actual painted maple texture is projected onto its closed tree relief.
## Separate 3D geometry, scale, collision, picking and editable pigment.
const Shape=preload("res://art/meadow-maple-relief.res")
const Pigment=preload("res://art/meadow-maple-relief.webp")
const Paint=preload("res://world/maple_relief.gdshader")
const BASE_SCALE:=.82
var collider:CollisionShape3D
var model:MeshInstance3D
var mat:ShaderMaterial
var requested_size:=1.0
var current_size:=1.0
var spring_speed:=0.0
var hue:=0.0
var pick:Area3D
var pick_shape:CollisionShape3D
func _ready():
 name="PaintedMapleVolume"
 collision_layer=4;collision_mask=0
 model=MeshInstance3D.new();model.mesh=Shape;model.scale=Vector3.ONE*BASE_SCALE
 mat=ShaderMaterial.new();mat.shader=Paint;mat.set_shader_parameter("pigment",Pigment)
 model.material_override=mat;model.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(model)
 collider=CollisionShape3D.new();var shape:=CapsuleShape3D.new();shape.radius=.24*BASE_SCALE;shape.height=1.48*BASE_SCALE
 collider.shape=shape;collider.position=Vector3(-.10,.74,0.)*BASE_SCALE;add_child(collider)
 pick=Area3D.new();pick.collision_layer=16;pick.collision_mask=0;add_child(pick)
 pick_shape=CollisionShape3D.new();pick_shape.shape=Shape.create_convex_shape(true);pick_shape.scale=Vector3.ONE*BASE_SCALE;pick.add_child(pick_shape)
func set_tree_size(value:float)->bool:
 if value<.7 or value>1.3 or not is_finite(value):return false
 requested_size=value;return true
func set_tree_hue(amount:float):
 hue=clampf(amount,0.,1.);mat.set_shader_parameter("hue_shift",hue)
func _physics_process(dt:float):
 spring_speed+=(requested_size-current_size)*165.*dt;spring_speed*=exp(-dt*15.0)
 current_size=clampf(current_size+spring_speed*dt,.68,1.32)
 var scale_factor:=current_size*BASE_SCALE
 model.scale=Vector3.ONE*scale_factor
 pick.scale=Vector3.ONE*current_size
 var shape:=collider.shape as CapsuleShape3D
 shape.radius=.24*scale_factor;shape.height=1.48*scale_factor
 collider.position=Vector3(-.10,.74,0.)*scale_factor
