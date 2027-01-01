extends RefCounted
## A small, independent reaction on the same held wand at the registered
## physical contact. No creature materials, hand meshes, or world props.
const GHOST=preload("res://rendering/wand_glitch_ghost_3d.gdshader")
const LENGTH:=.22
const PAINTS:=["res://tools3d/tool_paint.gdshader","res://luna/cel.gdshader"]
var model:Node3D
var age:=-1.
var rows:Array[Dictionary]=[]
var paints:Array[ShaderMaterial]=[]
var count:=0
func active()->bool:return age>=0. and is_instance_valid(model)
func begin(wand:Node3D):
 stop()
 if not is_instance_valid(wand):return
 model=wand
 var seen:Dictionary={}
 for child:Node in wand.get_children():
  if not child is MeshInstance3D or not child.material_override is ShaderMaterial:continue
  var mat:ShaderMaterial=child.material_override
  if mat.shader==null or mat.shader.resource_path not in PAINTS or seen.has(mat.get_instance_id()):continue
  seen[mat.get_instance_id()]=true;paints.append(mat)
  var tail:Material=mat;var guard:=0
  while is_instance_valid(tail.next_pass) and guard<16:tail=tail.next_pass;guard+=1
  if guard>=16:continue
  var pink:=ShaderMaterial.new();pink.shader=GHOST;pink.render_priority=1;pink.set_shader_parameter("register_color",Vector3(.95,.12,.68))
  var cyan:=ShaderMaterial.new();cyan.shader=GHOST;cyan.render_priority=1;cyan.set_shader_parameter("register_color",Vector3(.07,.82,1.))
  pink.next_pass=cyan;tail.next_pass=pink;rows.append({"tail":tail,"pink":pink,"cyan":cyan})
 if paints.is_empty():stop();return
 age=0.;count+=1;_present()
func _present():
 var t:=clampf(age/LENGTH,0.,1.);var fade:=1.-smoothstep(.42,1.,t)
 var cel:=mini(4,floori(t*5.))
 var offsets:=[Vector2(-1.3,.25),Vector2(.6,0),Vector2(1.4,-.3),Vector2(-.65,.15),Vector2.ZERO]
 var strength:=.12*fade
 for m in paints:
  if is_instance_valid(m):m.set_shader_parameter("wand_glitch_wash",strength)
 for row:Dictionary in rows:
  if is_instance_valid(row.pink):
   row.pink.set_shader_parameter("registration_px",offsets[cel]);row.pink.set_shader_parameter("register_opacity",.30*fade)
  if is_instance_valid(row.cyan):
   row.cyan.set_shader_parameter("registration_px",-offsets[cel]*.84);row.cyan.set_shader_parameter("register_opacity",.26*fade)
func step(dt:float):
 if age<0.:return
 if not is_instance_valid(model):stop();return
 age+=dt
 if age>=LENGTH:stop();return
 _present()
func stop():
 for m in paints:
  if is_instance_valid(m):m.set_shader_parameter("wand_glitch_wash",0.)
 for row:Dictionary in rows:
  if is_instance_valid(row.tail) and row.tail.next_pass==row.pink:row.tail.next_pass=null
  if is_instance_valid(row.pink):row.pink.next_pass=null
 paints.clear();rows.clear();age=-1.;model=null
