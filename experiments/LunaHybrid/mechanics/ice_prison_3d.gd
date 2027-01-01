extends Node3D
## Visual-only ice enclosure. The authoritative creature freeze timer is the
## sole lifetime, and the original model and collision remain untouched.
const PrisonShader=preload("res://mechanics/ice_prison_3d.gdshader")
var target:Node3D
var enclosed_model:Node3D
var player_model:Node3D
var player_game:Node
var shell:MeshInstance3D
var material:ShaderMaterial
var bounds:=AABB()
var age:=0.
var bounds_refresh:=0.
static var _shape:ImmediateMesh

func build(body:Node3D,hero_model:Node3D=null,hero_game:Node=null):
 target=body;player_model=hero_model;player_game=hero_game
 shell=MeshInstance3D.new();shell.name="ClosedCrystalPrison"
 shell.mesh=_mesh()
 material=ShaderMaterial.new();material.shader=PrisonShader
 shell.material_override=material
 shell.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 shell.extra_cull_margin=1.
 add_child(shell)
 _refresh_bounds()

func _refresh_bounds():
 enclosed_model=player_model if is_instance_valid(player_model) else target.model
 if not is_instance_valid(enclosed_model):return
 if is_instance_valid(player_model):
  _refresh_player_bounds();return
 var first:=true
 var stack:Array[Node]=[enclosed_model]
 while not stack.is_empty():
  var node:Node=stack.pop_back()
  for c in node.get_children():stack.append(c)
  if not node is MeshInstance3D or not node.is_visible_in_tree() or node.mesh==null:continue
  var local:Transform3D=enclosed_model.global_transform.affine_inverse()*node.global_transform
  var b:AABB=node.mesh.get_aabb()
  for i in 8:
   var p:Vector3=local*b.get_endpoint(i)
   if first:bounds=AABB(p,Vector3.ZERO);first=false
   else:bounds=bounds.expand(p)
 if first:bounds=AABB(Vector3(-.5,0.,-.5),Vector3.ONE)
 # Octagonal beveled section contains the bounding box even at its corners.
 bounds=bounds.grow(.095)

func _refresh_player_bounds():
 var rig:Skeleton3D=player_model.rig;rig.force_update_all_bone_transforms()
 var poses:Array[Transform3D]=[]
 for bone in rig.get_bone_count():poses.append(rig.get_bone_global_pose(bone))
 var first:=true
 for sample:Dictionary in player_model.down_contact_samples:
  if not is_instance_valid(sample.mesh) or not sample.mesh.is_visible_in_tree():continue
  var point:=Vector3.ZERO
  for weight:Dictionary in sample.points:point+=(poses[weight.bone]*Vector3(weight.point))*float(weight.weight)
  point=player_model.to_local(rig.to_global(point))
  if first:bounds=AABB(point,Vector3.ZERO);first=false
  else:bounds=bounds.expand(point)
 if first:bounds=AABB(Vector3(-.5,0.,-.5),Vector3(1.,1.5,1.))
 bounds=bounds.grow(.095)
func sync(dt:float):
 if not is_instance_valid(target):hide();return
 var hero:=is_instance_valid(player_model)
 var model:Node3D=player_model if hero else target.model
 if not is_instance_valid(model):hide();return
 var remaining:float=float(target.get_meta("alchemy_ice_remaining",0.)) if hero else target.frozen
 if remaining<=0. or (player_game.world.player_outside or player_game.portals.player_transit.active() if hero else target.stored or target.portal_in_transit):hide();return
 show()
 age+=dt;bounds_refresh-=dt
 if bounds_refresh<=0. or enclosed_model!=model:
  bounds_refresh=.12
  _refresh_bounds()
 var reveal:=smoothstep(0.,.16,age)
 var thaw:=smoothstep(0.,.20,remaining)
 var half:=bounds.size*.5
 var extents:=Vector3(half.x*1.16,half.y*1.15,half.z*1.16)
 # Skin grows outward in its first 160 ms; after that it always encloses
 # the actual mesh. Final thaw fades the intact shell rather than crushing it.
 var scaled:=extents*lerpf(.72,1.,reveal)
 var local:=Transform3D(Basis.IDENTITY.scaled(scaled),bounds.get_center())
 global_transform=enclosed_model.global_transform*local
 material.set_shader_parameter("opacity",reveal*thaw)

static func _tri(mesh:ImmediateMesh,a:Vector3,b:Vector3,c:Vector3,value:float):
 # Godot front faces are clockwise. Guarantee outward normals and winding.
 var n:Vector3=(c-a).cross(b-a).normalized()
 if n.dot((a+b+c)/3.)<0.:
  var swap:=b;b=c;c=swap;n=-n
 mesh.surface_set_color(Color(value,1.,1.,1.))
 for row in [[a,Vector2(1.,0.)],[b,Vector2(0.,1.)],[c,Vector2.ZERO]]:
  mesh.surface_set_normal(n);mesh.surface_set_uv(row[1]);mesh.surface_add_vertex(row[0])

static func _mesh()->ImmediateMesh:
 if is_instance_valid(_shape):return _shape
 # Broad faceted planes, bevelled irregular shoulders, actual closed volume.
 var corners:=[Vector2(-1.,-.64),Vector2(-.65,-1.),Vector2(.65,-1.),Vector2(1.,-.64),Vector2(1.,.64),Vector2(.65,1.),Vector2(-.65,1.),Vector2(-1.,.64)]
 var rings:Array=[]
 for r in 4:
  var radius:float=[.86,1.,1.,.84][r]
  var y:float=[-1.11,-.72,.76,1.12][r]
  var ring:=PackedVector3Array()
  for i in 8:
   var p:Vector2=corners[i]
   var offset:=sin(float(i)*2.399+r*.7)*(.055 if r in [0,3] else .022)
   ring.append(Vector3(p.x*radius*(1.+offset),y+offset,p.y*radius*(1.-offset)))
  rings.append(ring)
 _shape=ImmediateMesh.new();_shape.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
 for j in 3:
  for i in 8:
   var n:=(i+1)%8
   var a:Vector3=rings[j][i];var b:Vector3=rings[j][n]
   var c:Vector3=rings[j+1][n];var d:Vector3=rings[j+1][i]
   var tint:=.25+.57*(.5+.5*sin(float(i)*2.1+j*.7))
   _tri(_shape,a,b,c,tint);_tri(_shape,a,c,d,tint*.94)
 for i in 8:
  var n:=(i+1)%8
  _tri(_shape,Vector3(0.,-1.13,0.),rings[0][i],rings[0][n],.53)
  _tri(_shape,Vector3(.09,1.19,-.06),rings[3][i],rings[3][n],.84)
 _shape.surface_end()
 return _shape
