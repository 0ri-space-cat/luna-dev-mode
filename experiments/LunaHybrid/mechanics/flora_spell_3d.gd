extends Node3D
## Seventh-school Flora. Seed and held growth collide with the real stage,
## roots restrict a living body's own locomotion without changing its record.
const Fox=preload("res://mechanics/fox_body.gd")
const Paint=preload("res://mechanics/flora_vine_3d.gdshader")
const Ink=preload("res://tools3d/tool_line.gdshader")
const SPEED:=8.4
const SHORT_SECONDS:=3.5
const HELD_SECONDS:=2.7
const MAX_LEASES:=12
const MAX_PROJECTILES:=6
const META:=&"flora_rooted"
const GREENS:=[Color("#356b3f"),Color("#44964c"),Color("#62b34d"),Color("#a3da68"),Color("#c1e886")]
var gameplay:Node
var world:Node3D
var flights:Array[Dictionary]=[]
var leases:Dictionary={}
var stream:MeshInstance3D
var stream_age:=0.
var stream_visible:=false
var last_contact:=""
var art_clock:=0.
func setup(g:Node):
 gameplay=g;world=g.world;name="FloraSpell"
 stream=_mesh(self,"GrowingVines");stream.hide()
func active()->bool:return stream_visible or not flights.is_empty() or not leases.is_empty()
func has_leases()->bool:return not leases.is_empty()
func _mesh(parent:Node3D,label:String)->MeshInstance3D:
 var n:=MeshInstance3D.new();n.name=label;n.mesh=ImmediateMesh.new()
 var mat:=ShaderMaterial.new();mat.shader=Paint;mat.set_shader_parameter("use_vertex_ink",true)
 var ink:=ShaderMaterial.new();ink.shader=Ink;ink.set_shader_parameter("stroke",.0045);mat.next_pass=ink
 n.material_override=mat;n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;parent.add_child(n)
 return n
func _frame(t:Vector3)->Basis:
 var x:=t.cross(Vector3.UP if absf(t.y)<.96 else Vector3.FORWARD).normalized()
 return Basis(x,t.cross(x).normalized(),t)
func _vertex(m:ImmediateMesh,p:Vector3,n:Vector3,c:Color):
 m.surface_set_normal(n);m.surface_set_color(c);m.surface_add_vertex(p)
func _tri(m:ImmediateMesh,a:Vector3,b:Vector3,c:Vector3,na:Vector3,nb:Vector3,nc:Vector3,ink:Color):
 # Godot front faces are clockwise. Match actual outward vertex normals.
 _vertex(m,a,na,ink)
 if (b-a).cross(c-a).dot(na+nb+nc)>0.:
  _vertex(m,c,nc,ink);_vertex(m,b,nb,ink)
 else:
  _vertex(m,b,nb,ink);_vertex(m,c,nc,ink)
func _tube(m:ImmediateMesh,points:PackedVector3Array,width:float,ink:Color,strong:=false):
 if points.size()<2:return
 var pos:=PackedVector3Array();var normals:=PackedVector3Array()
 const S:=12
 for i in points.size():
  var t:Vector3=points[mini(i+1,points.size()-1)]-points[maxi(i-1,0)]
  if t.length_squared()<.000001:t=Vector3.UP
  var b:=_frame(t.normalized())
  var u:=float(i)/maxf(1.,points.size()-1.)
  var radius:=width*lerpf(1.,.04,smoothstep(.88,1.,u) if strong else pow(u,3.8))
  if strong:radius*=lerpf(.035,1.,smoothstep(0.,.042,u))
  for j in S:
   var theta:=TAU*float(j)/S;var n:=b.x*cos(theta)+b.y*sin(theta)
   pos.append(points[i]+n*radius);normals.append(n)
 for i in range(points.size()-1):
  for j in S:
   var a:=i*S+j;var b:=i*S+(j+1)%S;var c:=a+S;var d:=b+S
   _tri(m,pos[a],pos[b],pos[c],normals[a],normals[b],normals[c],ink)
   _tri(m,pos[b],pos[d],pos[c],normals[b],normals[d],normals[c],ink)
 # Closed ends; the pointed tip is never an open hollow tube.
 for i in [0,points.size()-1]:
  var n:Vector3=(points[0]-points[1]).normalized() if i==0 else (points[-1]-points[-2]).normalized()
  for j in S:
   var a:int=i*S+j;var b:int=i*S+(j+1)%S
   if i==0:_tri(m,points[i],pos[b],pos[a],n,n,n,ink)
   else:_tri(m,points[i],pos[a],pos[b],n,n,n,ink)
func _leaf(m:ImmediateMesh,at:Vector3,axis:Vector3,width:Vector3,length:float,ink:Color):
 if length<.008:return
 var f:=axis.normalized();var x:Vector3=(width-f*width.dot(f)).normalized()
 if x.is_zero_approx():x=_frame(f).x
 var n:=x.cross(f).normalized();var rim:=PackedVector3Array()
 const N:=12
 for i in N:
  var a:=TAU*float(i)/N;var t:=(1.-cos(a))*.5
  rim.append(at+f*length*t+x*sin(a)*pow(maxf(0.,sin(PI*t)),.36)*length*.34)
 var center:=at+f*length*.46;var top:=center+n*length*.10;var bottom:=center-n*length*.075
 for i in N:
  var j:=(i+1)%N
  _tri(m,top,rim[j],rim[i],n,n,n,ink)
  _tri(m,bottom,rim[i],rim[j],-n,-n,-n,ink.darkened(.13))
 # A thin raised central vein in the leaf's own volume.
 _tube(m,PackedVector3Array([at+n*.003,top+n*.003,at+f*length*.92+n*.003]),length*.028,ink.darkened(.16))
func _eligible(body:Node)->bool:
 return is_instance_valid(body) and body is Fox and bool(body.get_parameter("alive")) and not body.stored and not body.held and not body.hand_carried and not body.portal_pending() and not body.in_stasis() and not body.freeze
func _root(body:Node,seconds:float)->bool:
 if not _eligible(body) or not body.grounded:return false
 var key:=body.get_instance_id()
 if leases.has(key):
  leases[key].remaining=maxf(float(leases[key].remaining),seconds);return true
 if leases.size()>=MAX_LEASES:return false
 var mesh:=_mesh(self,"LivingRootCage")
 var at:Vector3=body.global_position
 mesh.global_position=at
 leases[key]={"body":body,"anchor":at,"remaining":seconds,"age":0.,"epoch":body.local_history_epoch,"mesh":mesh,"refresh":0.}
 body.set_meta(META,true)
 last_contact=body.entity_id
 return true
func release_body(body:Node):
 if not is_instance_valid(body):return
 var key:=body.get_instance_id()
 if not leases.has(key):return
 var row:Dictionary=leases[key]
 if body.has_meta(META):body.remove_meta(META)
 if is_instance_valid(row.mesh):row.mesh.queue_free()
 leases.erase(key)
func _contact(hit:Dictionary,seconds:float):
 if not hit.is_empty() and _root(hit.collider,seconds):
  last_contact=hit.collider.entity_id
  gameplay.last_spell_contact=last_contact
func short(start:Vector3,axis:Vector3,reach:float)->bool:
 if not start.is_finite() or not axis.is_finite() or axis.length_squared()<.001 or reach<=0. or flights.size()>=MAX_PROJECTILES:return false
 var node:=_mesh(self,"SeedSprout")
 var m:ImmediateMesh=node.mesh;m.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
 var points:=PackedVector3Array([Vector3(0.,0.,-.12),Vector3.ZERO,Vector3(0.,0.,.11)])
 _tube(m,points,.045,GREENS[2])
 _leaf(m,Vector3.ZERO,Vector3(.58,.50,.30),Vector3.UP,.18,GREENS[3])
 _leaf(m,Vector3(0.,0.,-.025),Vector3(-.64,.25,.25),Vector3.UP,.16,GREENS[2])
 m.surface_end()
 node.global_transform=Transform3D(_frame(axis.normalized()),start)
 flights.append({"node":node,"at":start,"axis":axis.normalized(),"left":reach})
 return true
func channel(start:Vector3,axis:Vector3,end:Vector3,hit:Dictionary,dt:float,pulse:bool):
 if not start.is_finite() or not end.is_finite() or not axis.is_finite() or axis.length_squared()<.0001:return
 stream_visible=true;stream_age+=dt;stream.show()
 if pulse:_contact(hit,HELD_SECONDS)
 stream.global_position=start
 var path:=end-start;var length:=path.length()
 if length<.015:stream.hide();return
 var direction:=path/length;var b:=_frame(direction)
 var m:ImmediateMesh=stream.mesh;m.clear_surfaces();m.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
 var visible_length:=minf(length,stream_age*15.)
 for strand in 2:
  var pts:=PackedVector3Array()
  var count:=maxi(2,ceili(visible_length*12.))
  for i in count:
   var s:=float(i)/float(count-1);var world_d:=visible_length*s
   var angle:=float(strand)*PI+world_d*4.3-stream_age*4.1
   var radius:=sin(PI*s)*(.080+.068*s)+.012*s
   var radial:=b.x*cos(angle)+b.y*sin(angle)
   pts.append(direction*world_d+radial*radius)
   if i>1 and i<count-1 and i==clampi(roundi(float(count-1)*(.35 if strand==0 else .69)),2,count-2):
    var leaf_growth:=smoothstep(.0,.18,visible_length-world_d)
    var leaf_axis:Vector3=direction*(.30 if strand==0 else -.22)+radial*.30+Vector3.UP*.92
    _leaf(m,pts[-1],leaf_axis,direction,.26*leaf_growth,GREENS[4])
  _tube(m,pts,.045+.005*strand,GREENS[1+strand],true)
 m.surface_end()
func stop_channel():
 stream_visible=false;stream_age=0.
 if is_instance_valid(stream):stream.hide()
# Two continuous closed vine bodies. The main vine starts at a ground
# root, circles the ankles, then winds over the torso to the upper
# shoulders. The shorter diagonal vine braces the other side. Their
# local layout follows the actual creature facing and physical scale.
func _draw_cage(row:Dictionary):
 var b:Node3D=row.body;var n:MeshInstance3D=row.mesh
 var age:float=row.age;var growth:=smoothstep(0.,.61,age)
 var s:float=b.size_current;var shape:CapsuleShape3D=b.collider.shape
 n.global_transform=Transform3D(b.model.global_basis.orthonormalized(),b.global_position)
 var is_fox:bool=b.species=="fox"
 var r:=maxf(.22,shape.radius*1.14)
 var depth:=r*(1.46 if is_fox else 1.35)
 var h:=shape.height*(.79 if is_fox else .73)
 var face_ceiling:=.40*s if is_fox else .28*s
 var center_z:= -.09*s if is_fox else -.035*s
 var m:ImmediateMesh=n.mesh;m.clear_surfaces()
 var decay:=smoothstep(0.,.24,float(row.remaining))
 var grown:=growth*decay
 if grown<.007:return
 m.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
 var main:=PackedVector3Array()
 const SAMPLES:=100
 # 2.65 turns, with a lowered lip at front so eyes/nose stay visible.
 for i in SAMPLES:
  var t:=float(i)/float(SAMPLES-1)*grown
  var a:= -.5*PI+t*TAU*2.65
  var front:=smoothstep(-.06,.83,sin(a))
  var radius:=lerpf(1.19,1.05,smoothstep(0.,.30,t))
  var neck:=smoothstep(.48,.92,t)
  var z_center:=center_z+(.22*s if is_fox else .065*s)*neck
  var depth_here:=depth*lerpf(1.,.58,neck)
  var y:=.060*s+h*t
  y=lerpf(y,minf(y,face_ceiling),front*smoothstep(.52,.92,t))
  # The rear arc follows the lower shoulders, not a floating hoop
  # behind the head; upper coils narrow toward the actual neck.
  var back:=smoothstep(.05,.86,-sin(a))
  y=lerpf(y,minf(y,.44*s if is_fox else .34*s),back*neck)
  # A single continuous, sinuous living tube grows from an anchored
  # root. The upper arcs wrap the sides, not an arbitrary loose ring.
  var wave:=sin(age*4.+t*9.)*.008*s*decay
  var p:=Vector3(cos(a)*r*radius,y+wave,z_center+sin(a)*depth_here*radius)
  if i==0:main.append(p+Vector3(0.,-.035*s,-.22*s))
  main.append(p)
 _tube(m,main,.056*s*decay,GREENS[1],true)
 # One opposing vine crosses the lower/middle body and arcs up behind
 # the shoulder. It is visibly rooted, continuous and never floats.
 var brace:=PackedVector3Array()
 for i in 65:
  var t:=float(i)/64.*grown
  var a:=.34*PI-t*TAU*1.20
  var radius:=lerpf(1.23,1.13,smoothstep(0.,.40,t))
  var front:=smoothstep(-.04,.80,sin(a))
  var y:=.075*s+h*.78*t
  y=lerpf(y,minf(y,face_ceiling-.05*s),front*smoothstep(.55,.95,t))
  var p:=Vector3(cos(a)*r*radius,y,center_z+sin(a)*depth*radius)
  if i==0:brace.append(p+Vector3(.16*s,-.046*s,.11*s))
  brace.append(p)
 _tube(m,brace,.050*s*decay,GREENS[2],true)
 # A few clearly attached, broad waxy leaves. All are on already-grown
 # stem samples, never independent strips scattered around a receiver.
 for item in [[main,16,GREENS[3]],[main,33,GREENS[3]],[brace,45,GREENS[3]]]:
  var line:PackedVector3Array=item[0]
  var at_index:int=item[1]
  if grown<float(at_index)/float(line.size())*.69:continue
  var at:Vector3=line[at_index]
  var outward:=Vector3(at.x,0.,at.z-center_z).normalized()
  _leaf(m,at,outward*.72+Vector3.UP*.70,Vector3.UP.cross(outward),.23*s*decay,item[2])
 m.surface_end()
func tick(sim_dt:float):
 if sim_dt<=0.:return
 for i in range(flights.size()-1,-1,-1):
  var row:Dictionary=flights[i];var old:Vector3=row.at
  var delta:=minf(float(row.left),SPEED*sim_dt)
  var dest:Vector3=old+row.axis*delta
  var q:=PhysicsRayQueryParameters3D.create(old,dest,1|4|8);q.exclude=[world.player.get_rid()]
  var hit:=world.get_world_3d().direct_space_state.intersect_ray(q)
  if not hit.is_empty() or float(row.left)<=delta+.0001:
   _contact(hit,SHORT_SECONDS);row.node.queue_free();flights.remove_at(i)
  else:
   row.at=dest;row.left-=delta;row.node.global_position=dest;row.node.rotate_object_local(Vector3.BACK,sim_dt*4.)
 for key in leases.keys():
  var row:Dictionary=leases[key];var b:Node=row.body
  if not is_instance_valid(b):
   if is_instance_valid(row.mesh):row.mesh.queue_free()
   leases.erase(key);continue
  if not _eligible(b) or b.local_history_epoch!=row.epoch or b.global_position.distance_to(row.anchor)>maxf(.55,b.size_current*.64):
   release_body(b);continue
  var pace:float=b.time_pace/maxf(.01,gameplay.world_clock.simulation_scale())
  var elapsed:=sim_dt*pace
  row.remaining-=elapsed;row.age+=elapsed;row.refresh+=sim_dt
  if row.remaining<=0.:release_body(b);continue
  if row.refresh>=1./24.:
   row.refresh=0.;_draw_cage(row)
