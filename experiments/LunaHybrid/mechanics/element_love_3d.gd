extends Node3D
## Love is intentionally visual-only. Geometry occupies the real wand ray and
## is bounded by the physical hit endpoint; no critter enters the entity registry.
const Critters=preload("res://mechanics/love_creatures_3d.gd")
const Forms=preload("res://fox/forms.gd")
const Pigment=preload("res://mechanics/love_pigment_3d.gdshader")
const COLORS=[Color("#f46889"),Color("#ffa56f"),Color("#ffe366"),Color("#91db78"),Color("#5bcee6"),Color("#a58ce9")]
const HEART_COLORS=[Color("#ff7187"),Color("#f35c80"),Color("#ff9b9e")]
const PULSE_SPAN:=1.34
const PULSE_WIDTH:=.92
const PULSE_SPEED:=4.6
const PULSE_SPACING:=.96
static var rainbow_mesh:ArrayMesh
static var heart_mesh:ArrayMesh
static var cloud_scene:PackedScene
static var paint:ShaderMaterial
var age:=0.
var duration:=-1.
var mode:=""
var camera:Camera3D
var launch:=Vector3.ZERO
var axis:=Vector3.RIGHT
var beam_start:=Vector3.ZERO
var beam_end:=Vector3.ZERO
var critter_variant:=0
var pulses:Array[Dictionary]=[]
var hearts:Array[MeshInstance3D]=[]
var drawn_start:=Vector3.ZERO
var drawn_end:=Vector3.ZERO
var drawable:=false
var visible_impulses:=0
var visible_variants:Array[int]=[]
var aura_strength:=0.
var former_floor:=Vector3.INF
var leap_floor:=Vector3.INF
var leap_strength:=0.
var leap_age:=0.
var leap_active:=false
var leap_previous_height:=0.
var leap_retract:=false
var was_grounded:=true
var landing_center:=Vector3.ZERO
var burst_axis:=Vector3.ZERO

func setup_art(view:Camera3D):
 camera=view
 if paint==null:paint=ShaderMaterial.new();paint.shader=Pigment
 if rainbow_mesh==null:_make_rainbow()
 if heart_mesh==null:_make_heart()
 if cloud_scene==null:_build_cloud()
func _ready():
 name="LoveMagic3D"
 if paint==null:setup_art(null)

func _triangle(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,color:Color,n:Vector3):
 st.set_color(color);st.set_normal(n);st.add_vertex(a)
 st.set_color(color);st.set_normal(n);st.add_vertex(b)
 st.set_color(color);st.set_normal(n);st.add_vertex(c)
func _quad(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,color:Color):
 var n:Vector3=(c-a).cross(b-a).normalized()
 _triangle(st,a,b,c,color,n);_triangle(st,a,c,d,color,n)
func _arch_point(r:float,t:float,z:float)->Vector3:return Vector3(cos(t)*r,sin(t)*r,z)
func _front(r:float)->float:
 # One rounded profile across all six contiguous radial bands. Their surfaces
 # share boundaries exactly, without overlapping or coplanar strip artifacts.
 return .045+.024*sin(clampf((r-.235)/.27,0.,1.)*PI)
func _make_rainbow():
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 const N:=64
 for band in 6:
  var color:Color=COLORS[5-band]
  var r0:=.235+.045*band;var r1:=r0+.045
  for i in N:
   var a:=PI*float(i)/N;var b:=PI*float(i+1)/N
   for side in [-1.,1.]:
    var p:=_arch_point(r0,a,_front(r0)*side);var q:=_arch_point(r1,a,_front(r1)*side)
    var r:=_arch_point(r1,b,_front(r1)*side);var s:=_arch_point(r0,b,_front(r0)*side)
    if side>0.:_quad(st,p,s,r,q,color)
    else:_quad(st,p,q,r,s,color)
   # Close visible outer and inner edges only; band boundaries have no duplicate faces.
   if band==0:_quad(st,_arch_point(r0,a,-_front(r0)),_arch_point(r0,b,-_front(r0)),_arch_point(r0,b,_front(r0)),_arch_point(r0,a,_front(r0)),color)
   if band==5:_quad(st,_arch_point(r1,a,-_front(r1)),_arch_point(r1,a,_front(r1)),_arch_point(r1,b,_front(r1)),_arch_point(r1,b,-_front(r1)),color)
  for t in [0.,PI]:
   var p:=_arch_point(r0,t,-_front(r0));var q:=_arch_point(r1,t,-_front(r1));var r:=_arch_point(r1,t,_front(r1));var s:=_arch_point(r0,t,_front(r0))
   if t==0.:_quad(st,p,q,r,s,color)
   else:_quad(st,p,s,r,q,color)
 rainbow_mesh=st.commit()
func _make_heart():
 # Coral pixel-heart voxel silhouette, real depth and stepped side faces.
 var rows:Array[String]=["0110110","1111111","1111111","0111110","0011100","0001000"]
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var cell:=1./7.
 for y in rows.size():
  for x in 7:
   if rows[y][x]!="1":continue
   var x0:=(x-3.5)*cell;var x1:=x0+cell;var y1:=(3.-y)*cell;var y0:=y1-cell
   var a:=Vector3(x0,y0,.16);var b:=Vector3(x1,y0,.16);var c:=Vector3(x1,y1,.16);var d:=Vector3(x0,y1,.16)
   var e:=Vector3(x0,y0,-.16);var f:=Vector3(x1,y0,-.16);var g:=Vector3(x1,y1,-.16);var h:=Vector3(x0,y1,-.16)
   var tone:Color=HEART_COLORS[0] if x>0 and y>0 else HEART_COLORS[2]
   _quad(st,a,d,c,b,tone);_quad(st,e,f,g,h,tone)
   if x==0 or rows[y][x-1]!="1":_quad(st,e,h,d,a,HEART_COLORS[1])
   if x==6 or rows[y][x+1]!="1":_quad(st,b,c,g,f,HEART_COLORS[1])
   if y==0 or rows[y-1][x]!="1":_quad(st,d,h,g,c,HEART_COLORS[2])
   if y==rows.size()-1 or rows[y+1][x]!="1":_quad(st,a,b,f,e,HEART_COLORS[1])
 heart_mesh=st.commit()
func _build_cloud():
 var cloud:=Node3D.new();cloud.name="RoundedCloud"
 var sc=Forms.new()
 # A puffy cluster with pale lavender underside, analogous to the white clouds
 # on the approved rainbow reference. No billboard or thin flat disc.
 for row in [
  [Vector3(-.14,.015,.0),Vector3(.12,.085,.12)],[Vector3(-.045,.065,.01),Vector3(.13,.12,.12)],[Vector3(.085,.048,-.015),Vector3(.125,.095,.13)],
  [Vector3(.15,.004,.015),Vector3(.105,.072,.10)],[Vector3(.0,-.025,.075),Vector3(.12,.075,.09)],[Vector3(.10,-.018,.07),Vector3(.095,.066,.083)]]:
  sc.ball(row[0],row[1],"fff8fb",24)
 var m:MeshInstance3D=sc.finish(cloud,"CloudPuffs",Vector3.ZERO,false,false);m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;m.owner=cloud
 cloud_scene=PackedScene.new();cloud_scene.pack(cloud);cloud.free()
func _mesh(parent:Node3D,shape:Mesh)->MeshInstance3D:
 var v:=MeshInstance3D.new();v.mesh=shape;v.material_override=paint;v.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;parent.add_child(v);return v
func _pulse(index:int,kind:int)->Dictionary:
 while index>=pulses.size():
  var root:=Node3D.new();root.name="RainbowPulse";add_child(root);root.top_level=true;root.hide()
  _mesh(root,rainbow_mesh)
  for side in [-1.,1.]:
   var cloud:Node3D=cloud_scene.instantiate();root.add_child(cloud);cloud.position=Vector3(side*.39,.0,0.)
  pulses.append({"root":root,"creature":null,"kind":-1})
 var row:Dictionary=pulses[index]
 if row.kind!=kind:
  if is_instance_valid(row.creature):row.root.remove_child(row.creature);row.creature.queue_free()
  var animal:=Critters.new().instance(kind);row.root.add_child(animal);row.creature=animal;row.kind=kind
 row.root.show();return row
func _heart(index:int)->MeshInstance3D:
 while index>=hearts.size():
  var node:=_mesh(self,heart_mesh);node.top_level=true;node.hide();hearts.append(node)
 return hearts[index]
func _frame(heading:Vector3)->Basis:
 var x:=heading.normalized()
 if x.is_zero_approx():x=Vector3.RIGHT
 var y:=Vector3.UP-x*x.dot(Vector3.UP)
 if y.length_squared()<.01:y=Vector3.FORWARD-x*x.dot(Vector3.FORWARD)
 y=y.normalized();var z:=x.cross(y).normalized();return Basis(x,y,z)
func _present(index:int,kind:int,center:Vector3,heading:Vector3,scale_value:float,local_age:float):
 if scale_value<.025:return
 var row:=_pulse(index,kind);var frame:=_frame(heading)
 row.root.global_transform=Transform3D(frame.scaled_local(Vector3.ONE*scale_value),center)
 var camera_front:=camera.global_basis.z if is_instance_valid(camera) else Vector3.BACK
 var sign_value:=1. if frame.z.dot(camera_front)>=0. else -1.
 # Individual animal is a real 3D figure, upright and looking along the route
 # and gently to the player. The rainbow itself never turns toward camera.
 var front:Vector3=(frame.z*sign_value+heading*.32);front.y=0.
 if front.length_squared()<.02:front=Vector3.BACK
 var rotation:=Basis(Quaternion(Vector3.BACK,front.normalized()))*Basis(Vector3.BACK,sin(local_age*11.)*.09)
 var animal_pos:=center+heading*.16*scale_value+frame.z*sign_value*.17*scale_value+Vector3.UP*(.018+.035*sin(local_age*13.))*scale_value
 var animal_factor:=.68 if mode=="projectile" else .59
 animal_factor*=lerpf(1.,.83,absf(heading.y))
 var animal_basis:=rotation.scaled_local(Vector3.ONE*scale_value*animal_factor)
 # Exact support of the actual critter meshes along the cast axis. This
 # keeps upward/near-wall casts from showing an animal beyond the ray.
 var min_extent:=INF;var max_extent:=-INF
 for child:Node in row.creature.get_children():
  if child is MeshInstance3D:
   var box:AABB=child.mesh.get_aabb()
   for k in 8:
    var p:Vector3=child.transform*(box.position+Vector3(box.size.x if k&1 else 0.,box.size.y if k&2 else 0.,box.size.z if k&4 else 0.))
    var distance:float=(animal_pos-center+animal_basis*p).dot(heading)
    min_extent=minf(min_extent,distance);max_extent=maxf(max_extent,distance)
 var half:=PULSE_SPAN*.5*scale_value
 if is_finite(max_extent):
  var nudge:=0.
  if max_extent>half:nudge=half-max_extent
  if min_extent+nudge< -half:nudge=-half-min_extent
  animal_pos+=heading*nudge
 row.creature.global_transform=Transform3D(animal_basis,animal_pos)
 visible_impulses+=1;visible_variants.append(kind)
func _hide_all():
 for row:Dictionary in pulses:row.root.hide()
 for h:MeshInstance3D in hearts:h.hide()
 visible_impulses=0;visible_variants.clear();drawable=false
func _place_heart(i:int,p:Vector3,size_value:float,turn:float=0.,face:=Basis.IDENTITY):
 if size_value<.006:return
 var h:=_heart(i);h.show()
 h.global_transform=Transform3D((face*Basis(Vector3.UP,turn)*Basis(Vector3.BACK,.14*sin(turn*2.))).scaled_local(Vector3.ONE*size_value),p)
func projectile(_spell:int=12,variant:int=0):
 mode="projectile";critter_variant=posmod(variant,4);launch=global_position;axis=global_basis.z.normalized()
func beam(_spell:int,a:Vector3,b:Vector3):
 mode="beam";beam_start=a;beam_end=b
func burst(_spell:int,point:Vector3,heading:=Vector3.ZERO):
 mode="burst";duration=.55;landing_center=point;burst_axis=heading.normalized()
func on_magic_landed(kind:int,point:Vector3,size_value:float):
 if kind!=12:return
 var effect:Node3D=get_script().new();get_parent().add_child(effect);effect.setup_art(camera);effect.landing(point,size_value)
func landing(point:Vector3,size_value:float):
 mode="landing";duration=.62;landing_center=point;critter_variant=0;leap_strength=size_value
func _process(dt:float):
 if mode.is_empty():return
 age+=dt
 match mode:
  "projectile":_short()
  "beam":_channel()
  "burst":_impact(false)
  "landing":_impact(true)
 if duration>0. and age>duration:queue_free()
func _short():
 _hide_all();var forward:float=maxf(0.,(global_position-launch).dot(axis));drawn_start=launch;drawn_end=launch+axis*forward
 if forward<.02:return
 var scale_value:=minf(.86,forward/PULSE_SPAN)*smoothstep(0.,.06,age)
 var center:=drawn_end-axis*(PULSE_SPAN*.5*scale_value)
 _present(0,critter_variant,center,axis,scale_value,age)
 var trail:=maxf(0.,minf(.75,forward-PULSE_SPAN*scale_value))
 for i in 8:
  var u:=float(i+1)/9.;var p:=center-axis*(PULSE_SPAN*.5*scale_value+trail*u)+_frame(axis).y*sin(age*12.+i*2.1)*.063
  if trail>.03:_place_heart(i,p,.095*(1.-u*.5),age*2.+i*.3)
 drawable=visible_impulses>0
func _channel():
 _hide_all();drawn_start=beam_start;drawn_end=beam_end
 var span:=beam_start.distance_to(beam_end)
 if span<.02:return
 var heading:=beam_start.direction_to(beam_end);var frame:=_frame(heading)
 var speed:=PULSE_SPEED;var clock:=age*speed
 var latest:=floori(clock/PULSE_SPACING)
 for n in 9:
  var seq:=latest-n
  if seq<0:continue
  var travel:=clock-float(seq)*PULSE_SPACING
  if travel<.0 or travel>span+PULSE_WIDTH*.2:continue
  # Each pulse fits whole between star and actual collision stop plane. Its
  # extent grows at emission and shrinks at contact instead of clipping faces.
  var head:=minf(travel,span)
  var shrink:=1.-smoothstep(span-.14,span+PULSE_WIDTH*.2,travel)
  var scale_value:=minf(PULSE_WIDTH/PULSE_SPAN,head/PULSE_SPAN)*shrink
  if scale_value<.025:continue
  var center:=beam_start+heading*(head-PULSE_SPAN*.5*scale_value)
  _present(posmod(seq,8),posmod(critter_variant+seq,4),center,heading,scale_value,travel/speed)
 for n in 24:
  var t:=fposmod(float(n)*.21+clock,span)
  if t>.06 and t<span-.06:
   var p:=beam_start+heading*t+frame.y*(.10+.08*sin(float(n)*3.2))+frame.z*(.11*sin(float(n)*2.1))
   _place_heart(n,p,.070+.036*float(n%4)/3.,age*1.5+float(n)*.48)
 drawable=visible_impulses>0
func _impact(is_landing:bool):
 _hide_all();var progress:=clampf(age/duration,0.,1.)
 var reach:float=(.75 if is_landing else .62)*(1.-pow(1.-progress,2.))*(leap_strength if is_landing else 1.)
 var count:=28 if is_landing else 16
 for i in count:
  var a:=TAU*float(i)/float(count)+.2;var outward:=Vector3(cos(a),0.,sin(a))
  var radial:=reach*(.78 if is_landing and i%2==0 else 1.)
  var p:=landing_center+outward*radial+Vector3.UP*(.06+.20*sin(PI*progress)*(1. if i%2==0 else .60))
  if not burst_axis.is_zero_approx():p-=burst_axis*maxf(0.,(p-landing_center).dot(burst_axis)+.07)
  _place_heart(i,p,.12*(1.-smoothstep(.45,1.,progress))*(1.+.14*sin(i*3.1)),a+age*.8)
func present_aura(active:bool,t:float,feet:Vector3,size_value:float,view:Camera3D,grounded:bool):
 # Real pixel-heart volumes rise in a dense cloud behind the actor. On the
 # held magic jump the cloud becomes a tight column under the actual feet.
 if camera==null:setup_art(view)
 age+=t
 aura_strength=move_toward(aura_strength,1. if active else 0.,t*(7. if active else 4.5))
 if grounded:former_floor=feet
 if active and not grounded and was_grounded and former_floor.is_finite():
  leap_floor=former_floor;leap_age=0.;leap_strength=1.;leap_active=true;leap_previous_height=0.;leap_retract=false
 if grounded and not was_grounded and leap_active:
  leap_strength=0.;leap_active=false
 if leap_active and leap_floor.is_finite() and feet.distance_to(leap_floor)>4.*maxf(1.,size_value):leap_active=false
 was_grounded=grounded
 _hide_all()
 var frame:=view.global_basis;var size_factor:=maxf(.25,size_value)
 if aura_strength>.005:
  for i in 76:
   var seed:=float(posmod(i*73+19,101))/101.
   var u:=fposmod(age*(.58+.32*seed)+float(i)/76.,1.)
   var spread:=size_factor*(.23+.40*seed)*(.74+.26*sin(u*PI))
   var x:float=(-1. if i%2==0 else 1.)*spread+sin(age*4.+i*2.1)*.042
   var p:=feet+frame.x*x+frame.y*size_factor*(.05+1.93*u)-frame.z*(.70+.13*seed)*size_factor
   var fade:=smoothstep(0.,.11,u)*(1.-smoothstep(.75,1.,u))*aura_strength
   _place_heart(i,p,size_factor*(.098+.047*seed)*fade,seed*.30-.15+.08*sin(age*1.6+i),frame)
 if leap_active and leap_floor.is_finite():
  leap_age+=t
  var height:=maxf(0.,feet.y-leap_floor.y)
  if (leap_age>.10 and height<leap_previous_height-.004) or leap_age>.70:leap_retract=true
  leap_previous_height=height
  if leap_retract:leap_strength=move_toward(leap_strength,0.,t/.23)
  if leap_strength<=.005:leap_active=false;return
  if height>.07:
   for i in 52:
    var seed:=float(posmod(i*19+3,47))/47.;var u:=fposmod(float(i)/52.+age*2.6,1.)
    var r:float=size_factor*(.08+.085*seed);var a:=float(i)*2.35+age*7.
    var center:=Vector3(feet.x,leap_floor.y+height*u,feet.z)
    _place_heart(76+i,center+Vector3(cos(a)*r,0.,sin(a)*r),size_factor*.123*(.7+.3*seed)*leap_strength,.18*sin(a),frame)
