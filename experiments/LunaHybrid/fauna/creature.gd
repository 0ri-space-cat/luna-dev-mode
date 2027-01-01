extends Node3D
## Rounded hand-built, volumetric meadow companions, using exactly the
## plush fox's smooth mesh and contour materials. Facial marks curve on
## the actual face; legs and gills animate as little hinged parts.
const Shapes=preload("res://fox/forms.gd")
const PLUM="431d3c"
const TURTLE=Color("acc17a")
const AXO=Color("f8b4ce")
var sculpt:RefCounted
var species:String
var original:Color
var pivots:Array[Node3D]=[]
var fins:Array[Node3D]=[]
var eyes:Array[Node3D]=[]
var head:Node3D
var angry_brows:Node3D
var tail:Node3D
var last_fur:Color
var last_strength:=0.0
var blink_seed:=0.
var down_floor:=preload("res://fauna/pose_floor_3d.gd").new()
var down_offset:=0.
var down_rotated:=false
var down_yaw:=0.
func _init(kind:String):
 species=kind
 original=TURTLE if kind=="turtle" else AXO
 last_fur=original
 sculpt=Shapes.new()
 blink_seed=float(abs(get_instance_id())%173)*.021
 if kind=="turtle":build_turtle()
 else:build_axo()
func tint(s:String)->Color:
 var c:=Color(s);c.a=.8;return c
func joint(label:String,at:Vector3,parent:Node3D=null)->Node3D:
 var j:=Node3D.new();j.name=label;(self if parent==null else parent).add_child(j);j.position=at;return j
func ell(parent:Node3D,label:String,p:Vector3,s:Vector3,c,basis:=Basis.IDENTITY,stroke:=true):
 sculpt.ball(p,s,c,28,basis)
 return sculpt.finish(parent,label,Vector3.ZERO,false,stroke)
func stroke(parent:Node3D,label:String,path:Array[Vector3],r:float,c:String):
 for i in path.size()-1:
  sculpt.rod(path[i],path[i+1],r,c,r,12)
 sculpt.finish(parent,label,Vector3.ZERO,false,false)
# Map the facial artwork onto the same continuous oval, instead of
# attaching a second muzzle volume or flat ornaments that float in profile.
# X/Y are the projected facial coordinates; the surface and its outward
# normal determine depth. A tiny lift prevents coincident triangles.
func axo_surface(p:Vector2,w:float,hh:float,d:float,lift:=.003)->Vector3:
 var z:=d*sqrt(maxf(.0001,1.-pow(p.x/w,2.)-pow(p.y/hh,2.)))
 var n:=Vector3(p.x/(w*w),p.y/(hh*hh),z/(d*d)).normalized()
 return Vector3(p.x,p.y,z)+n*lift
func axo_patch(parent:Node3D,label:String,center:Vector2,radius:Vector2,w:float,hh:float,d:float,ink,origin:=Vector3.ZERO,lift:=.003):
 var n:=40
 var rings:=5
 var color:=Color(ink)
 sculpt.verts.append(axo_surface(center,w,hh,d,lift)-origin)
 sculpt.colors.append(color)
 for ring in range(1,rings+1):
  for i in n:
   var p:=center+Vector2.from_angle(TAU*float(i)/n)*radius*(float(ring)/rings)
   sculpt.verts.append(axo_surface(p,w,hh,d,lift)-origin)
   sculpt.colors.append(color)
   var a:=1+(ring-1)*n+i
   var b:=1+(ring-1)*n+(i+1)%n
   if ring==1:sculpt.tri(0,b,a)
   else:
    sculpt.tri(a-n,b,a)
    sculpt.tri(a-n,b-n,b)
 sculpt.finish(parent,label,Vector3.ZERO,false,false)
func axo_face_features(h:Node3D,w:float,hh:float,d:float):
 for side in [-1,1]:
  var pos:=Vector2(side*w*.54,hh*.10)
  var anchor:=axo_surface(pos,w,hh,d,0.)
  var eye:=joint("Eye%d"%side,anchor,h)
  axo_patch(eye,"Button",pos,Vector2(w*.19,hh*.34),w,hh,d,PLUM,anchor)
  axo_patch(eye,"Highlight",pos+Vector2(-.011,hh*.13),Vector2(.013,.018),w,hh,d,"fff7f5",anchor,.005)
  eyes.append(eye)
  axo_patch(h,"Cheek%d"%side,Vector2(side*w*.65,-hh*.36),Vector2(w*.15,hh*.095),w,hh,d,tint("ed91ad"))
 # The ink itself is a smooth ribbon on the ellipsoid, including its
 # rounded endpoints. The same head geometry determines every vertex.
 var n:=36
 var span:=w*.21
 for i in n+1:
  var t:=float(i)/n
  var x:=lerpf(-span-.003,span+.003,t)
  var f:=clampf(x/span,-1.,1.)
  var y:=-hh*.27-hh*.17*(1.-f*f)
  var tangent:=Vector2(1.,2.*hh*.17*f/span).normalized()
  var perpendicular:=Vector2(-tangent.y,tangent.x)
  var width:=.008*sqrt(maxf(.002,1.-pow(clampf(1.-minf(t,1.-t)*18.,0.,1.),2.)))
  for side in [-1.,1.]:
   sculpt.verts.append(axo_surface(Vector2(x,y)+perpendicular*width*side,w,hh,d,.003))
   sculpt.colors.append(Color(PLUM))
  if i>0:
   var a:=2*(i-1)
   sculpt.tri(a,a+2,a+1)
   sculpt.tri(a+1,a+2,a+3)
 sculpt.finish(h,"Smile",Vector3.ZERO,false,false)
func face_features(h:Node3D,w:float,hh:float,d:float,axolotl:bool):
 if axolotl:
  axo_face_features(h,w,hh,d)
  _build_brows(h,w,hh,d,true)
  return
 for side in [-1,1]:
  var pos:=Vector3(side*w*.54,hh*.10,d*.82)
  var eye:=joint("Eye%d"%side,pos,h)
  eye.rotation.y=.38*side
  ell(eye,"Button",Vector3.ZERO,Vector3(w*.205,hh*.34,.018),PLUM,Basis.IDENTITY,false)
  ell(eye,"Highlight",Vector3(-.011,hh*.13,.018),Vector3(.013,.018,.006),"fff7f5",Basis.IDENTITY,false)
  eyes.append(eye)
  var blush:=Vector3(side*w*.65,-hh*.29,d*.69)
  ell(h,"Cheek%d"%side,blush,Vector3(w*.16,hh*.095,.014),"f0d99e",Basis(Vector3.UP,.47*side),false)
 var points:Array[Vector3]=[]
 for i in 11:
  var x:float=lerpf(-w*.21,w*.21,i/10.)
  points.append(Vector3(x,-hh*.27-hh*.17*(1.-pow(x/(w*.21),2.)),d*.98))
 stroke(h,"Smile",points,.008,PLUM)
 _build_brows(h,w,hh,d,false)
func _build_brows(h:Node3D,w:float,hh:float,d:float,axo:bool):
 angry_brows=joint("AngryBrows",Vector3.ZERO,h)
 for side in [-1,1]:
  var path:Array[Vector3]=[]
  for j in 12:
   var u:=j/11.
   var p:=Vector2(side*w*lerpf(.28,.75,u),hh*lerpf(.42,.64,u))
   path.append(axo_surface(p,w,hh,d if axo else .183,.008))
  stroke(angry_brows,"Brow%d"%side,path,.012 if axo else .010,PLUM)
 angry_brows.hide()
func present_aggression(value:bool,attack_phase:String):
 angry_brows.visible=value
 if value:head.rotation.x+=.10 if attack_phase=="WINDUP" else -.06 if attack_phase=="LUNGE" else .04
func foot(label:String,p:Vector3,size:Vector3,c,fore:bool):
 var j:=joint(label,p)
 ell(j,"SoftPaw",Vector3(0.,-.055,.035 if fore else -.01),size,c)
 # Soft toe pads give a clear species silhouette without detached toes.
 for i in [-1,0,1]:
  ell(j,"Toe%d"%i,Vector3(i*size.x*.46,-.085,size.z*.71),Vector3(size.x*.20,.025,.024),"ffe2c1" if species=="turtle" else tint("ffe0eb"),Basis.IDENTITY,false)
 pivots.append(j)
func shell_point(x:float,z:float)->Vector3:
 return Vector3(x,.24+.30*sqrt(maxf(.0,1.-pow(x/.31,2.)-pow((z+.02)/.40,2.))),z)
func build_turtle():
 ell(self,"Belly",Vector3(0,.19,-.02),Vector3(.305,.14,.395),"ffe0a0")
 # The shell's own continuous rounded volume and golden lip.
 ell(self,"Shell",Vector3(0,.24,-.02),Vector3(.31,.30,.40),"c8a05b")
 ell(self,"Rim",Vector3(0,.235,-.02),Vector3(.323,.055,.414),"ffcf81",Basis.IDENTITY,false)
 # Rounded amber center with curved division lines and olive panels.
 var c:=Vector3(0,.0,-.035)
 var corners:Array[Vector3]=[]
 for i in 6:
  var a:=TAU*i/6+PI/6
  corners.append(shell_point(c.x+cos(a)*.151,c.z+sin(a)*.197))
 for i in 6:
  var a:=corners[i];var b:=corners[(i+1)%6]
  var p:Array[Vector3]=[]
  for n in 11:
   var at:=a.lerp(b,n/10.)
   p.append(shell_point(at.x,at.z)+Vector3.UP*.008)
  stroke(self,"CentralSeam%d"%i,p,.009,"76513c")
  var v:=Vector2(a.x,a.z).normalized()
  var q:Array[Vector3]=[]
  for n in 12:
   var at:=Vector2(a.x,a.z).lerp(Vector2(v.x*.299,v.y*.385),n/11.)
   q.append(shell_point(at.x,at.y)+Vector3.UP*.008)
  stroke(self,"RadialSeam%d"%i,q,.008,"76513c")
 head=joint("Head",Vector3(0,.26,.38))
 ell(head,"Neck",Vector3(0,-.035,-.035),Vector3(.13,.135,.16),tint("aec17c"))
 ell(head,"Head",Vector3(0,.095,.105),Vector3(.211,.19,.183),tint("c2d18a"))
 ell(head,"FaceCream",Vector3(0,.04,.235),Vector3(.168,.103,.071),"ffe8b6",Basis.IDENTITY,false)
 var face:=joint("Face",(Vector3(0,.095,.105)),head)
 face_features(face,.211,.19,.209,false)
 for s in [-1,1]:
  foot("Front%d"%s,Vector3(s*.23,.13,.21),Vector3(.104,.09,.135),tint("adbf79"),true)
  foot("Rear%d"%s,Vector3(s*.23,.13,-.26),Vector3(.113,.09,.127),tint("a7bb72"),false)
 tail=joint("TailBase",Vector3(0,.17,-.38))
 ell(tail,"Tail",Vector3(0,-.012,-.09),Vector3(.065,.061,.126),tint("b4c680"))
func build_axo():
 # All pigmented skin participates in the same Remote wave, including
 # translucent-looking fins and gills. Their differing base luminance
 # retains contrast; eyes and the smile remain the character’s ink.
 ell(self,"Body",Vector3(0,.205,-.085),Vector3(.215,.173,.337),tint("f5b1ca"))
 ell(self,"Belly",Vector3(0,.12,-.045),Vector3(.187,.092,.272),tint("ffe0e8"),Basis.IDENTITY,false)
 head=joint("Head",Vector3(0,.26,.225))
 sculpt.ball(Vector3.ZERO,Vector3(.295,.213,.231),tint("ffd0dd"),56)
 sculpt.finish(head,"Head",Vector3.ZERO,false,true)
 face_features(head,.295,.213,.231,true)
 # Three rounded feathery gills on each side, visibly separate petals.
 for side in [-1,1]:
  for i in 3:
   var j:=joint("Gill%d_%d"%[side,i],Vector3(side*.23,.035+(i-1)*.056,-.045-(i-1)*.018),head)
   j.rotation.z=side*deg_to_rad(-38.+float(i)*29.)
   ell(j,"Stem",Vector3(side*.085,.027,0),Vector3(.116,.032,.039),tint("d983aa"))
   ell(j,"Petal",Vector3(side*.166,.041,0),Vector3(.089,.052,.044),tint("f39abc"))
   for k in [-1,1]:
    ell(j,"Frill%d"%k,Vector3(side*.15,.041+k*.042,.003),Vector3(.054,.028,.027),tint("f6b2cf"),Basis(Vector3.BACK,side*k*.46),false)
   fins.append(j)
 for side in [-1,1]:
  foot("Front%d"%side,Vector3(side*.17,.12,.13),Vector3(.077,.060,.094),tint("eaa4c4"),true)
  foot("Rear%d"%side,Vector3(side*.17,.12,-.28),Vector3(.079,.060,.085),tint("eaa4c4"),false)
 tail=joint("TailBase",Vector3(0,.19,-.34))
 ell(tail,"Fin",Vector3(0,.01,-.19),Vector3(.052,.126,.31),tint("f19fc3"))
 ell(tail,"TailMuscle",Vector3(0,-.022,-.115),Vector3(.091,.080,.21),tint("f8bdd3"))
func _ready():
 sculpt.paint.set_shader_parameter("height_scale",.36)
 down_floor.setup(self,species)
func set_face_variant(_style:int):pass
func reset_motion():
 _reset_down_root()
 for limb in pivots:limb.rotation=Vector3.ZERO
func set_fur_color(color:Color,strength:=1.):
 last_fur=color;last_strength=0. if color.is_equal_approx(original) else strength
 sculpt.paint.set_shader_parameter("fur_from",color)
 sculpt.paint.set_shader_parameter("fur_to",color)
 sculpt.paint.set_shader_parameter("previous_strength",last_strength)
 sculpt.paint.set_shader_parameter("recolor_strength",last_strength)
 sculpt.paint.set_shader_parameter("wave",1.)
func set_color_wave(from:Color,to:Color,progress:float):
 sculpt.paint.set_shader_parameter("ground_y",global_position.y)
 sculpt.paint.set_shader_parameter("height_scale",global_basis.get_scale().y*.36)
 sculpt.paint.set_shader_parameter("fur_from",from)
 sculpt.paint.set_shader_parameter("fur_to",to)
 sculpt.paint.set_shader_parameter("previous_strength",0. if from.is_equal_approx(original) else 1.)
 sculpt.paint.set_shader_parameter("recolor_strength",0. if to.is_equal_approx(original) else 1.)
 sculpt.paint.set_shader_parameter("wave",clampf(progress,0.,1.))
 if progress>=1.:set_fur_color(to)
func motion_pose(phase:float,strength:float,clock:float,_run:float,_air:float,_vy:float,dt:float,_vel:Vector3,grounded:bool):
 _reset_down_root()
 var mix_value:=1.-exp(-dt*12.)
 for i in pivots.size():
  var swing:=sin(TAU*phase+(PI if i in [1,2] else 0.))*strength*.38
  pivots[i].rotation.x=lerpf(pivots[i].rotation.x,swing if grounded else -.25,mix_value)
  pivots[i].rotation.z=0.
 head.rotation.x=sin(clock*2.7)*.035+sin(TAU*phase*2.)*strength*.035
 head.rotation.z=0.
 tail.rotation.y=sin(clock*2.7)*.14+sin(TAU*phase)*strength*.32
 for i in fins.size():fins[i].rotation.y=sin(clock*3.1+i*.7)*.12
 var blink:=fposmod(clock+blink_seed,4.2)
 var open:=1.-.92*maxf(0.,1.-absf(blink-.14)/.14)
 for eye in eyes:eye.scale.y=open

func present_joy(t:float,strength:float):
 angry_brows.hide()
 for eye in eyes:eye.scale.y=.12
 head.rotation.x-=.18*strength
 tail.rotation.y+=.46*sin(t*20.)*strength

func present_sleep()->void:
 for eye in eyes:eye.scale.y=.08
 head.rotation.x=.13

func present_window_brace(impulse:Vector3):
 var local:Vector3=global_basis.orthonormalized().inverse()*impulse
 var amount:=clampf(impulse.length()/2.2,0.,1.)
 head.rotation.x+=clampf(local.z*.065,-.14,.14)
 head.rotation.z+=clampf(-local.x*.075,-.16,.16)
 for limb:Node3D in pivots:limb.rotation.z=signf(limb.position.x)*.12*amount

func _reset_down_root():
 if down_rotated:
  position.y-=down_offset;down_offset=0.;rotation=Vector3(0.,down_yaw,0.);down_rotated=false
func present_knockdown(state:RefCounted,foot_y:float):
 var weights:Vector2=state.pose_weights();var lie:=weights.x;var catch_pose:=weights.y
 var side:float=state.side;var mix_value:=clampf(maxf(lie,catch_pose*.8),0.,1.)
 if mix_value<=.001:return
 down_rotated=true
 # Turtle really lands on its rounded shell, axolotl on its side.
 down_yaw=state.yaw
 var axis:=Vector3.UP.cross(Vector3(state.local_direction)).normalized()
 if axis.is_zero_approx():axis=Vector3.FORWARD
 quaternion=Quaternion(Vector3.UP,down_yaw)*Quaternion(axis,lie*(PI if species=="turtle" else 1.43)+catch_pose*.22)*Quaternion(Vector3.RIGHT,.08*catch_pose)
 head.rotation.x=lerpf(head.rotation.x,-.16 if species=="turtle" else .18,mix_value)
 head.rotation.z=lerpf(head.rotation.z,side*.19,mix_value)
 tail.rotation.y=lerpf(tail.rotation.y,-side*.24,mix_value)
 for j in pivots.size():
  var limb:Node3D=pivots[j]
  var side_limb:=signf(limb.position.x)
  limb.rotation.x=lerpf(limb.rotation.x,.38 if j%2==0 else -.36,mix_value)
  limb.rotation.z=side_limb*(.35+.10*sin(state.age*15.+j))*mix_value
 var minimum:=down_floor.minimum_y()
 if is_finite(minimum):
  # Position is in the body's coordinates. The model's own scale is
  # already present in the measured transformed vertices.
  down_offset=clampf(foot_y+.015-minimum,-.65,.85)*smoothstep(0.,.35,mix_value)
  position.y+=down_offset
