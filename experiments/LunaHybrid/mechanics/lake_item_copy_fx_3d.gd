extends Node3D
## The 2D copy presentation in real world coordinates: two water-only
## expanding cyan arcs, a brief overlay on the actual native model, and
## six pale flecks at the real destination. No extra physics body.
const Lake=preload("res://world/lake_stage.gd")
const Overlay=preload("res://world/lake_item_materialize_3d.gdshader")
const DURATION:=.83
var cave:Node3D
var clock:RefCounted
var target:RigidBody3D
var source:Vector3
var destination:Vector3
var height:=1.
var elapsed:=0.
var ring:=ImmediateMesh.new()
var ring_mat:=StandardMaterial3D.new()
var tint:=ShaderMaterial.new()
var applied:Array[MeshInstance3D]=[]
var flecks:Array[MeshInstance3D]=[]
var fleck_mat:=StandardMaterial3D.new()
func begin(lake:Node3D,world_clock:RefCounted,contact:Vector3,birth:Vector3,body:RigidBody3D,model:Node3D,body_height:float):
 cave=lake;clock=world_clock;source=contact;destination=birth;target=body;height=body_height
 add_to_group("lake_item_copy_fx")
 ring_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;ring_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;ring_mat.vertex_color_use_as_albedo=true;ring_mat.cull_mode=BaseMaterial3D.CULL_DISABLED
 var node:=MeshInstance3D.new();node.mesh=ring;node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(node)
 if not is_instance_valid(target) or not is_instance_valid(model):return
 tint.shader=Overlay
 tint.set_shader_parameter("body_center",target.global_position.y);tint.set_shader_parameter("body_height",height)
 for m:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
  if m.material_overlay!=null:continue
  m.material_overlay=tint;applied.append(m)
 fleck_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;fleck_mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
 for i in 6:
  var ball:=SphereMesh.new();ball.radius=(1.4+float(i%2)*.6)*Lake.UNIT;ball.height=ball.radius*2.;ball.radial_segments=8;ball.rings=4
  var fleck:=MeshInstance3D.new();fleck.mesh=ball;fleck.material_override=fleck_mat;fleck.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(fleck);flecks.append(fleck)
func _process(dt:float):
 if not is_instance_valid(cave) or not is_instance_valid(clock):queue_free();return
 elapsed+=maxf(0.,dt)*maxf(0.,float(clock.simulation_scale()))
 if elapsed>=DURATION:queue_free();return
 ring.clear_surfaces()
 for i in 2:
  var t:float=(elapsed-float(i)*.12)/.65
  if t<=0. or t>=1.:continue
  var r:=lerpf(9.,67.,1.-pow(1.-t,1.65))*Lake.UNIT
  var alpha:=sin(t*PI)*(.50 if i==0 else .30)
  var pairs:=PackedVector3Array()
  for j in 96:
   var a:=TAU*float(j)/96.;var b:=TAU*float(j+1)/96.
   var first:=Vector3(source.x+cos(a)*r,.026,source.z+sin(a)*r)
   var last:=Vector3(source.x+cos(b)*r,.026,source.z+sin(b)*r)
   if cave.in_water(first) and cave.in_water(last):pairs.append(first);pairs.append(last)
  if pairs.is_empty():continue
  ring.surface_begin(Mesh.PRIMITIVE_LINES,ring_mat)
  for point:Vector3 in pairs:
   ring.surface_set_color(Color(.60,.95,1.,alpha));ring.surface_add_vertex(to_local(point))
  ring.surface_end()
 if is_instance_valid(target) and target.visible:
  tint.set_shader_parameter("progress",clampf(elapsed/.55,0.,1.));tint.set_shader_parameter("body_center",target.global_position.y)
  var t:=clampf(elapsed/.70,0.,1.);fleck_mat.albedo_color=Color(.50,.90,1.,sin(t*PI)*.58)
  for i in flecks.size():
   var phase:=TAU*float(i)/6.+.45
   flecks[i].global_position=destination+Vector3(cos(phase)*lerpf(12.,34.,t)*Lake.UNIT,sin(t*PI)*19.*Lake.UNIT,sin(phase)*lerpf(4.,11.,t)*Lake.UNIT)
 elif not applied.is_empty():
  for f in flecks:f.hide()
func _exit_tree():
 for m:MeshInstance3D in applied:
  if is_instance_valid(m) and m.material_overlay==tint:m.material_overlay=null
