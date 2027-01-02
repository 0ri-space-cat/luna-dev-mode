extends RefCounted
## Same approved eight-cel 03 registration on a real tool model. The mesh
## transforms alone are displaced; body, collider, custody and paint stay.
const Ghost=preload("res://rendering/wand_glitch_ghost_3d.gdshader")
const Feedback=preload("res://mechanics/wand_hack_feedback_3d.gd")
var age:=-1.
var meshes:Array[Dictionary]=[]
var paints:Array[ShaderMaterial]=[]
var ghosts:Array[Dictionary]=[]
func start(model:Node3D):
 stop()
 if not is_instance_valid(model):return
 var seen:Dictionary={};var tails:Dictionary={}
 for mesh:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
  if mesh.mesh==null:continue
  meshes.append({"mesh":mesh,"transform":mesh.transform})
  var mat:Material=mesh.material_override
  if not mat is ShaderMaterial or mat.shader==null or mat.shader.resource_path!="res://tools3d/tool_paint.gdshader" or seen.has(mat.get_instance_id()):continue
  seen[mat.get_instance_id()]=true;paints.append(mat)
  var tail:Material=mat;var guard:=0
  while is_instance_valid(tail.next_pass) and guard<16:tail=tail.next_pass;guard+=1
  if guard>=16 or tails.has(tail.get_instance_id()):continue
  tails[tail.get_instance_id()]=true
  var mag:=ShaderMaterial.new();mag.shader=Ghost;mag.render_priority=1;mag.set_shader_parameter("register_color",Vector3(.95,.12,.68))
  var cyan:=ShaderMaterial.new();cyan.shader=Ghost;cyan.render_priority=1;cyan.set_shader_parameter("register_color",Vector3(.07,.82,1.))
  mag.next_pass=cyan;tail.next_pass=mag;ghosts.append({"tail":tail,"mag":mag,"cyan":cyan})
 if not paints.is_empty():age=0.
func present(dt:float,cam:Camera3D):
 if age<0.:return
 age+=dt
 if age>=Feedback.BURST:stop();return
 var u:=clampf(age/Feedback.BURST,0.,1.);var cel:=mini(7,floori(u*8.))
 var horizontal:float=Feedback.SHIFTS[2][cel]
 var vertical:=sin(float(cel)*4.1)*minf(1.3,absf(horizontal)*.22) if cel!=7 else 0.
 var shift:Vector3=(cam.global_basis.x*horizontal-cam.global_basis.y*vertical)*cam.size/maxf(1.,cam.get_viewport().get_visible_rect().size.y)
 for row in meshes:
  if not is_instance_valid(row.mesh):continue
  var mesh:MeshInstance3D=row.mesh
  if mesh.is_inside_tree() and is_instance_valid(mesh.get_parent()) and mesh.get_parent().is_inside_tree():
   mesh.transform=row.transform;mesh.position+=mesh.get_parent().global_basis.inverse()*shift
 var reg:Array[Vector2]=[Vector2(-3.2,1.2),Vector2(-2.2,0.),Vector2(4.3,-1.),Vector2(-2.8,-1.),Vector2(2.2,0.),Vector2(-2.4,.4),Vector2(3.8,1.5),Vector2.ZERO]
 var ghost:=0. if cel==7 else .55 if cel in [1,4,5] else 1.
 var fade:=1.-smoothstep(.74,1.,u)
 for mat in paints:
  if is_instance_valid(mat):mat.set_shader_parameter("wand_glitch_wash",(.79 if cel in [0,6] else .93)*fade)
 for row in ghosts:
  row.mag.set_shader_parameter("registration_px",reg[cel]*Feedback.GHOST_WIDTHS[2]);row.mag.set_shader_parameter("register_opacity",.96*ghost*fade)
  row.cyan.set_shader_parameter("registration_px",-reg[cel]*Feedback.GHOST_WIDTHS[2]*.85);row.cyan.set_shader_parameter("register_opacity",.92*ghost*fade)
func stop():
 for row in meshes:
  if is_instance_valid(row.mesh):row.mesh.transform=row.transform
 for mat in paints:
  if is_instance_valid(mat):mat.set_shader_parameter("wand_glitch_wash",0.)
 for row in ghosts:
  if is_instance_valid(row.tail) and row.tail.next_pass==row.mag:row.tail.next_pass=null
  if is_instance_valid(row.mag):row.mag.next_pass=null
 meshes.clear();paints.clear();ghosts.clear();age=-1.
