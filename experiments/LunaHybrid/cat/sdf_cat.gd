extends Node3D
## Original continuous watertight cat mesh. The conventional opaque mesh
## is baked offline, shared across every instance, and packaged losslessly.
const COAT=preload("res://cat/sdf_cat.gdshader")
const INK=preload("res://cat/sdf_cat_line.gdshader")
const DATA=preload("res://cat/sdf_cat_mesh_data.gd")
# Coat identity is independent of a remote-applied tint.
enum Coat { CALICO, SNOW, INK_BLACK, MARMALADE }
const COATS:=[
 {"label":"Трёхцветный","tint":Color("#f18130")},
 {"label":"Белый","tint":Color("#fff9f3")},
 {"label":"Чёрный","tint":Color("#302c40")},
 {"label":"Рыжий","tint":Color("#ff993d")},
]
const BIRTH_SIZE:=.56
static func youth(size:float)->float:return 1.-smoothstep(.60,1.,size)
static func portrait_id(size:float,pattern:int)->String:
 if size<.8:return "kitten-"+str(pattern)
 return "cat" if pattern==Coat.CALICO else "cat-"+str(pattern)

var kitten:=0.
func proportions(size:float,pattern:int):
 kitten=youth(size)
 for m:ShaderMaterial in [material,outline]:m.set_shader_parameter("kitten",kitten)
 material.set_shader_parameter("pattern",pattern)

const ORIGINAL:=Color("#f18130")
static var cached_mesh:ArrayMesh
var material:ShaderMaterial
var outline:ShaderMaterial
var sculpt:Dictionary={} # the actual shared paint contract used by burn/rain
var head:MeshInstance3D # continuous skin includes the real head/ears
var time:=0.
var cycle:=0.
var pace:=0.
var target_pace:=0.
var model:MeshInstance3D
var blink_seed:=1.
var driven_by_body:=false
var last_fur:=ORIGINAL
var down_floor:=preload("res://fauna/pose_floor_3d.gd").new()
var down_offset:=0.
var down_rotated:=false
var down_yaw:=0.
func _ready():
 if cached_mesh==null:cached_mesh=_load_mesh()
 model=MeshInstance3D.new();model.name="ContinuousSdfSkin";model.mesh=cached_mesh
 model.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 material=ShaderMaterial.new();material.shader=COAT
 outline=ShaderMaterial.new();outline.shader=INK;outline.set_shader_parameter("outline_scale",.75);material.next_pass=outline
 model.material_override=material;add_child(model)
 sculpt={"paint":material};head=model
 blink_seed=float(get_instance_id()%23)*.071
 down_floor.setup(self,"cat_continuous")
func _load_mesh()->ArrayMesh:
 var raw:PackedByteArray=DATA.bytes()
 assert(raw.size()==DATA.RAW_SIZE,"Lossless cat mesh payload unavailable")
 var count:=raw.decode_u32(0);var index_count:=raw.decode_u32(4)
 assert(count>1000 and index_count%3==0)
 var a:=raw.slice(8,8+count*12).to_float32_array();var b:=raw.slice(8+count*12,8+count*24).to_float32_array();var ids:=raw.slice(8+count*24).to_int32_array()
 var vs:=PackedVector3Array();var ns:=PackedVector3Array();vs.resize(count);ns.resize(count)
 for i in count:
  vs[i]=Vector3(a[i*3],a[i*3+1],a[i*3+2]);ns[i]=Vector3(b[i*3],b[i*3+1],b[i*3+2])
 var arrays:=[];arrays.resize(Mesh.ARRAY_MAX);arrays[Mesh.ARRAY_VERTEX]=vs;arrays[Mesh.ARRAY_NORMAL]=ns;arrays[Mesh.ARRAY_INDEX]=ids
 var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays);return mesh
func motion(speed:float):target_pace=clampf(speed/.9,0.,1.)
func _pose(phase:float,strength:float,clock:float,blink:float):
 for m:ShaderMaterial in [material,outline]:
  m.set_shader_parameter("idle_time",clock);m.set_shader_parameter("gait_phase",phase);m.set_shader_parameter("gait_amount",strength);m.set_shader_parameter("blink",blink)
func _blink(clock:float)->float:
 var t:=fposmod(clock+blink_seed,3.8);return maxf(0.,1.-absf(t-.15)/.115)
func _process(dt:float):
 if driven_by_body:return
 time+=dt;pace=lerpf(pace,target_pace,1.-exp(-dt*12.));cycle+=dt*(2.0+pace*9.0)
 _pose(cycle,pace,time,_blink(time))
func set_face_variant(_style:int):pass
func reset_motion():
 _reset_down_root();pace=0.;target_pace=0.;_pose(cycle,0.,time,_blink(time))
func set_fur_color(color:Color,strength:=1.):
 last_fur=color;var amount:=0. if color.is_equal_approx(ORIGINAL) else strength
 material.set_shader_parameter("fur_from",color);material.set_shader_parameter("fur_to",color)
 material.set_shader_parameter("previous_strength",amount);material.set_shader_parameter("recolor_strength",amount);material.set_shader_parameter("wave",1.)
func set_color_wave(from:Color,to:Color,progress:float):
 material.set_shader_parameter("fur_from",from);material.set_shader_parameter("fur_to",to)
 material.set_shader_parameter("previous_strength",0. if from.is_equal_approx(ORIGINAL) else 1.)
 material.set_shader_parameter("recolor_strength",0. if to.is_equal_approx(ORIGINAL) else 1.);material.set_shader_parameter("wave",clampf(progress,0.,1.))
 if progress>=1.:set_fur_color(to)
func motion_pose(phase:float,strength:float,clock:float,_run:float,_air:float,_vy:float,dt:float,_vel:Vector3,grounded:bool):
 driven_by_body=true;_reset_down_root();time=clock;cycle=phase*TAU
 pace=lerpf(pace,strength if grounded else 0.,1.-exp(-dt*12.))
 _pose(cycle,pace,time,_blink(time))
func present_sleep():_pose(cycle,0.,time,1.)
func present_joy(t:float,strength:float):_pose(cycle,pace,time+t*.2,strength)
func present_aggression(_value:bool,_attack_phase:String):pass
func present_window_brace(_impulse:Vector3):pass
func _reset_down_root():
 if down_rotated:
  position.y-=down_offset;down_offset=0.;rotation=Vector3(0.,down_yaw,0.);down_rotated=false
func present_knockdown(state:RefCounted,foot_y:float):
 var weights:Vector2=state.pose_weights();var lie:=weights.x;var catch_pose:=weights.y
 var mix_value:=clampf(maxf(lie,catch_pose*.8),0.,1.)
 if mix_value<=.001:return
 down_rotated=true;down_yaw=state.yaw
 var axis:=Vector3.UP.cross(Vector3(state.local_direction)).normalized()
 if axis.is_zero_approx():axis=Vector3.FORWARD
 quaternion=Quaternion(Vector3.UP,down_yaw)*Quaternion(axis,lie*1.43+catch_pose*.22)*Quaternion(Vector3.RIGHT,.08*catch_pose)
 _pose(cycle,0.,time,mix_value*.70)
 var minimum:=down_floor.minimum_y()
 if is_finite(minimum):
  down_offset=clampf(foot_y+.015-minimum,-.65,.85)*smoothstep(0.,.35,mix_value);position.y+=down_offset
