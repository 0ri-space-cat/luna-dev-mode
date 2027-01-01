extends Node3D
## Presentation of the existing physical knockdown, with face-local spirals
## and orbiting illustrated stars. These meshes never affect collision or
## enter skinned floor-envelope sampling.
var world:Node3D
var rows:Dictionary={}
var gold:StandardMaterial3D
var cream:StandardMaterial3D
var ink:StandardMaterial3D
var star_gold:StandardMaterial3D
var star_ink:StandardMaterial3D
var star_mesh:ArrayMesh
var spiral_mesh:ArrayMesh
var disk_mesh:ArrayMesh
func _material(color:Color)->StandardMaterial3D:
 var m:=StandardMaterial3D.new();m.albedo_color=color;m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;m.cull_mode=BaseMaterial3D.CULL_DISABLED
 return m
func _triangles(v:PackedVector3Array)->ArrayMesh:
 var a:Array=[];a.resize(Mesh.ARRAY_MAX);a[Mesh.ARRAY_VERTEX]=v
 var m:=ArrayMesh.new();m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a);return m
func _disc(star:bool)->ArrayMesh:
 var v:=PackedVector3Array();var n:=10 if star else 30
 for i in n:
  var r:=1. if not star or i%2==0 else .46
  var r2:=1. if not star or (i+1)%2==0 else .46
  var a:=Vector2.from_angle(PI*.5+TAU*i/n)*r;var b:=Vector2.from_angle(PI*.5+TAU*(i+1)/n)*r2
  v.append_array(PackedVector3Array([Vector3.ZERO,Vector3(a.x,a.y,0),Vector3(b.x,b.y,0)]))
 return _triangles(v)
func _star()->ArrayMesh:
 # Single colored mesh, so transparent material sorting can never hide
 # the gold center underneath its darker silhouette.
 var v:=PackedVector3Array();var colors:=PackedColorArray()
 var fill:=Color("#ffdf77");var border:=Color("#70445a")
 for i in 10:
  var r:=1. if i%2==0 else .46
  var r2:=1. if (i+1)%2==0 else .46
  var a:=Vector2.from_angle(PI*.5+TAU*i/10.)*r;var b:=Vector2.from_angle(PI*.5+TAU*(i+1)/10.)*r2
  var ia:=a*.74;var ib:=b*.74
  v.append_array(PackedVector3Array([Vector3.ZERO,Vector3(ia.x,ia.y,0),Vector3(ib.x,ib.y,0)]))
  colors.append_array(PackedColorArray([fill,fill,fill]))
  v.append_array(PackedVector3Array([Vector3(ia.x,ia.y,0),Vector3(a.x,a.y,0),Vector3(b.x,b.y,0),Vector3(ia.x,ia.y,0),Vector3(b.x,b.y,0),Vector3(ib.x,ib.y,0)]))
  colors.append_array(PackedColorArray([border,border,border,border,border,border]))
 var arrays:Array=[];arrays.resize(Mesh.ARRAY_MAX);arrays[Mesh.ARRAY_VERTEX]=v;arrays[Mesh.ARRAY_COLOR]=colors
 var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays);return mesh
func _spiral()->ArrayMesh:
 var v:=PackedVector3Array();var last:=Vector2.ZERO;var width:=.145
 for i in range(1,73):
  var t:=i/72.;var point:=Vector2.from_angle(t*TAU*1.35)*(.88*t)
  var off:=(point-last).normalized().orthogonal()*width
  v.append_array(PackedVector3Array([Vector3(last.x+off.x,last.y+off.y,.009),Vector3(last.x-off.x,last.y-off.y,.009),Vector3(point.x+off.x,point.y+off.y,.009),Vector3(point.x+off.x,point.y+off.y,.009),Vector3(last.x-off.x,last.y-off.y,.009),Vector3(point.x-off.x,point.y-off.y,.009)]))
  last=point
 return _triangles(v)
func setup(owner:Node3D):
 world=owner;name="WindowDizzyPresentation"
 gold=_material(Color("#ffdc7e"));cream=_material(Color("#fff4d6"));ink=_material(Color("#59314f"))
 star_gold=_material(Color.WHITE);star_gold.vertex_color_use_as_albedo=true
 star_gold.no_depth_test=true;star_gold.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;star_gold.render_priority=3
 star_mesh=_star();disk_mesh=_disc(false);spiral_mesh=_spiral()
func _mesh(parent:Node3D,mesh:Mesh,mat:Material)->MeshInstance3D:
 var n:=MeshInstance3D.new();n.mesh=mesh;n.material_override=mat;n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;parent.add_child(n);return n
func _row(id:String)->Dictionary:
 if rows.has(id):return rows[id]
 var root:=Node3D.new();root.name="Dizzy_"+id;add_child(root)
 var stars:Array[Node3D]=[];var eyes:Array[Node3D]=[]
 for i in 3:
  var star:=Node3D.new();root.add_child(star)
  _mesh(star,star_mesh,star_gold)
  stars.append(star)
 for i in 2:
  var eye:=Node3D.new();root.add_child(eye)
  _mesh(eye,disk_mesh,cream);_mesh(eye,spiral_mesh,ink);eyes.append(eye)
 rows[id]={"root":root,"stars":stars,"eyes":eyes}
 return rows[id]
func _face(model:Node3D,species:String)->Dictionary:
 var points:Array[Transform3D]=[];var head:=Vector3.ZERO
 if species=="luna":
  model.rig.force_update_all_bone_transforms()
  var h:Transform3D=model.rig.global_transform*model.rig.get_bone_global_pose(model.joints.Head);head=h.origin+h.basis*Vector3(0.,.26,.04)
  for side in [-1,1]:
   points.append(h*Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*.053),Vector3(.09*side,.267,.227)))
 elif species=="fox":
  var h:Transform3D=model.head.global_transform;head=h.origin
  for side in [-1,1]:
   var normal:=Vector3(sin(.5*side),0.,cos(.5*side))
   var p:Vector3=model.sculpt.face_point(.50*side,.178)+normal*.046
   points.append(h*Transform3D(Basis(Vector3.UP,.50*side).scaled(Vector3.ONE*.086),p))
 elif species=="cat":
  var h:Transform3D=model.model.global_transform;head=h*Vector3(0.,.57,.22)
  for side in [-1,1]:points.append(h*Transform3D(Basis(Vector3.UP,.16*side).scaled(Vector3.ONE*.052),Vector3(.143*side,.573,.487)))
 else:
  head=model.head.global_position
  for e:Node3D in model.eyes:
   var sc:=e.global_basis.x.length();var b:=e.global_basis.orthonormalized()
   points.append(Transform3D(b.scaled(Vector3.ONE*.056*sc),e.global_position+b.z*.031*sc))
 return {"head":head,"eyes":points}
func _present(id:String,body:Node3D,model:Node3D,state:RefCounted,species:String,size_value:float,seen:Dictionary):
 if not state.active() or not model.is_visible_in_tree() or not body.is_visible_in_tree():return
 seen[id]=true;var row:=_row(id);row.root.show()
 var face:=_face(model,species);var camera:Camera3D=world.camera
 var h:Vector3=face.head;var camera_basis:=camera.global_basis.orthonormalized()
 var scale_value:=sqrt(clampf(size_value,.3,4.))
 for i:int in row.stars.size():
  var star:Node3D=row.stars[i];var a:float=state.age*7.+i*TAU/3.
  # The orbit is above the *projected* real posed head, not inside
  # its hat or the fox's ears. It is still a world-space presentation.
  var pos:=h+camera_basis.y*(.38+.065*sin(a))*scale_value+camera_basis.x*(.20*cos(a)*scale_value)+camera_basis.z*.31*scale_value
  star.global_transform=Transform3D(camera_basis*Basis(Vector3.FORWARD,a*.32).scaled(Vector3.ONE*(.078+.012*sin(a))*scale_value),pos)
 for i in mini(row.eyes.size(),face.eyes.size()):
  var eye:Node3D=row.eyes[i];var t:Transform3D=face.eyes[i]
  eye.global_transform=t
  eye.visible=t.basis.z.normalized().dot(camera_basis.z)>.08
func _process(_dt:float):
 if not is_instance_valid(world):return
 var seen:Dictionary={}
 if not world.stage.underlayer_visible:
  if not world.player_outside:_present("luna",world.player,world.girl,world.window_slide.knockdown,"luna",world.physical_size,seen)
  for b:RigidBody3D in world.gameplay.foxes.values():
   if is_instance_valid(b) and not b.stored and not b.portal_pending():_present(b.entity_id,b,b.model,b.window_knockdown,b.species,b.size_current,seen)
  for c:CharacterBody3D in world.lake.clones.values():
   if is_instance_valid(c) and not c.portal_in_transit:_present(c.entity_id,c,c.girl,c.window_slide.knockdown,"luna",c.body_size,seen)
 for id in rows.keys():
  if not seen.has(id):rows[id].root.hide()
