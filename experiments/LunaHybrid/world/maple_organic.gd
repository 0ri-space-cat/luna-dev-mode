extends StaticBody3D
## True sculpted woody trunk, tapered roots and independently rounded crowns.
## Pigment is generated from real 3D normals; the original art is thumbnail only.
const Shape=preload("res://art/organic-maple.res")
const TieredShape=preload("res://art/tiered-maple.res")
var variant:=0
var stem_radius:=.24
const Pigment=preload("res://art/meadow-maple-relief.webp")
const Paint=preload("res://world/maple_organic.gdshader")
const Ink=preload("res://world/maple_organic_ink.gdshader")
const BASE_SCALE:=.82
var collider:CollisionShape3D
var model:MeshInstance3D
var outline:MeshInstance3D
var leaf_materials:Array[ShaderMaterial]=[]
var requested_size:=1.0
var current_size:=1.0
var spring_speed:=0.0
var hue:=0.0
var pick:Area3D
var pick_shape:CollisionShape3D
func _ready():
 name="SculptedMeadowMaple"
 collision_layer=4;collision_mask=0
 var sculpt:ArrayMesh=Shape if variant==0 else TieredShape
 stem_radius=.24 if variant==0 else .13
 model=MeshInstance3D.new();model.mesh=sculpt;model.scale=Vector3.ONE*BASE_SCALE
 # Crown puffs are ordered so their local hues resemble the original teal/green
 # foliage, but are volumetric with controlled broad soft-cell lighting.
 var palette:Array=[
  ["9e4672","de6976","f68c81"],
  ["247567","83b940","d0e23d"],
  ["195d69","469659","8fbf43"],
  ["1b6670","579e4e","b2d23e"],
  ["1b5864","368973","86b84a"],
  ["287c60","8cbd42","c8dd39"],
 ]
 var centers:Array[Vector3]=[Vector3(-.12,2.79,-.17),Vector3(-.82,2.23,.03),Vector3(.79,2.24,.04),Vector3(.31,2.55,-.49),Vector3(-.28,2.57,.34)]
 var radii:Array[Vector3]=[Vector3(.61,.55,.60),Vector3(.51,.46,.51),Vector3(.54,.46,.54),Vector3(.51,.49,.50),Vector3(.60,.51,.57)]
 if variant==1:
  palette=[["944b75","de7480","f5867f"],["1d6567","6aa64b","a5ca46"],["256e62","82b943","c2da42"],["3c8260","97c34c","d2df46"],["5d9a51","aece47","dbe749"]]
 outline=MeshInstance3D.new();outline.mesh=sculpt;outline.scale=model.scale
 for i in sculpt.get_surface_count():
  var mat:=ShaderMaterial.new();mat.shader=Paint
  mat.set_shader_parameter("wood",i==0);mat.set_shader_parameter("leaf_layers",variant==0)
  for j in 3:mat.set_shader_parameter(["pigment_dark","pigment_mid","pigment_light"][j],Color(palette[i][j]))
  model.set_surface_override_material(i,mat)
  if i!=0:
   leaf_materials.append(mat)
   mat.set_shader_parameter("crown_center",centers[i-1]);mat.set_shader_parameter("crown_radii",radii[i-1]);mat.set_shader_parameter("crown_phase",float(i)*1.3)
  var ink:=ShaderMaterial.new();ink.shader=Ink;ink.set_shader_parameter("ink",Color("512c55") if i==0 else Color("154653"))
  outline.set_surface_override_material(i,ink)
 model.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(model)
 outline.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(outline)
 collider=CollisionShape3D.new();var shape:=CapsuleShape3D.new();shape.radius=stem_radius*BASE_SCALE;shape.height=1.48*BASE_SCALE
 collider.shape=shape;collider.position=Vector3(.06,.74,0.)*BASE_SCALE;add_child(collider)
 pick=Area3D.new();pick.collision_layer=16;pick.collision_mask=0;add_child(pick)
 pick_shape=CollisionShape3D.new();pick_shape.shape=sculpt.create_convex_shape(true);pick_shape.scale=Vector3.ONE*BASE_SCALE;pick.add_child(pick_shape)
func set_tree_size(value:float)->bool:
 if value<.7 or value>1.3 or not is_finite(value):return false
 requested_size=value;return true
func set_tree_hue(amount:float):
 hue=clampf(amount,0.,1.)
 for mat:ShaderMaterial in leaf_materials:mat.set_shader_parameter("hue_shift",hue)
func _physics_process(dt:float):
 spring_speed+=(requested_size-current_size)*165.*dt;spring_speed*=exp(-dt*15.0)
 current_size=clampf(current_size+spring_speed*dt,.68,1.32)
 var scale_factor:=current_size*BASE_SCALE
 model.scale=Vector3.ONE*scale_factor;outline.scale=model.scale
 pick.scale=Vector3.ONE*current_size
 var shape:=collider.shape as CapsuleShape3D
 shape.radius=stem_radius*scale_factor;shape.height=1.48*scale_factor
 collider.position=Vector3(.06,.74,0.)*scale_factor
