extends Node3D
## Seventh-school Flora. Seed and held growth collide with the real stage,
## roots restrict a living body's own locomotion without changing its record.
const Fox=preload("res://mechanics/fox_body.gd")
const Paint=preload("res://tools3d/tool_paint.gdshader")
const Ink=preload("res://tools3d/tool_line.gdshader")
const SPEED:=8.4
const SHORT_SECONDS:=3.5
const HELD_SECONDS:=2.7
const MAX_LEASES:=12
const MAX_PROJECTILES:=6
const META:=&"flora_rooted"
const GREENS:=[Color("#426c40"),Color("#589a49"),Color("#77bd55"),Color("#9dd56c"),Color("#b2dc84")]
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
 var ink:=ShaderMaterial.new();ink.shader=Ink;ink.set_shader_parameter("stroke",.0026);mat.next_pass=ink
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
func _tube(m:ImmediateMesh,points:PackedVector3Array,width:float,ink:Color):
 if points.size()<2:return
 var pos:=PackedVector3Array();var normals:=PackedVector3Array()
 const S:=8
 for i in points.size():
  var t:Vector3=points[mini(i+1,points.size()-1)]-points[maxi(i-1,0)]
  if t.length_squared()<.000001:t=Vector3.UP
  var b:=_frame(t.normalized())
  var radius:=width*lerpf(1.,.04,pow(float(i)/maxf(1.,points.size()-1.),3.8))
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
  rim.append(at+f*length*t+x*sin(a)*sin(PI*t)*length*.40)
 var center:=at+f*length*.46;var top:=center+n*length*.078;var bottom:=center-n*length*.055
 for i in N:
  var j:=(i+1)%N
  _tri(m,top,rim[j],rim[i],n,n,n,ink)
  _tri(m,bottom,rim[i],rim[j],-n,-n,-n,ink.darkened(.13))
 # A thin raised central vein in the leaf's own volume.
 _tube(m,PackedVector3Array([at+n*.003,top+n*.003,at+f*length*.92+n*.003]),length*.024,ink.lightened(.20))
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
 for strand in 3:
  var pts:=PackedVector3Array()
  var count:=maxi(2,ceili(visible_length*12.))
  for i in count:
   var s:=float(i)/float(count-1);var world_d:=visible_length*s
   var angle:=float(strand)*TAU/3.+world_d*5.2-stream_age*5.6
   var radius:=sin(PI*s)*(.055+.075*s)+.018*s
   var radial:=b.x*cos(angle)+b.y*sin(angle)
   pts.append(direction*world_d+radial*radius)
   if i>1 and i<count-1 and i%6==strand%2:
    var leaf_growth:=smoothstep(.0,.18,visible_length-world_d)
    _leaf(m,pts[-1],direction*.60+radial*.80,b.y,.11*leaf_growth,GREENS[2+strand%2])
  _tube(m,pts,.025+.003*strand,GREENS[strand])
 m.surface_end()
func stop_channel():
 stream_visible=false;stream_age=0.
 if is_instance_valid(stream):stream.hide()
func _draw_cage(row:Dictionary):
 var b:Node3D=row.body;var n:MeshInstance3D=row.mesh
 var age:float=row.age;var growth:=smoothstep(0.,.48,age)
 var s:float=b.size_current;var shape:CapsuleShape3D=b.collider.shape
 n.global_position=b.global_position
 var r:=maxf(.20,shape.radius*1.04);var h:=shape.height*.85
 var m:ImmediateMesh=n.mesh;m.clear_surfaces();m.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
 var shrink:=smoothstep(0.,.30,float(row.remaining))
 var g:=growth*shrink
 for strand in 4:
  var pts:=PackedVector3Array()
  var offset:=float(strand)*TAU/4.
  const K:=26
  for i in K:
   var t:=float(i)/float(K-1)*g
   var angle:=offset+t*TAU*(.82 if strand%2==0 else -.76)+.07*sin(age*4.+t*8.)
   var radial:=Vector3(cos(angle),0.,sin(angle))
   var rr:=r*lerpf(1.48,1.08,smoothstep(0.,.24,t))*lerpf(1.,.72,smoothstep(.70,1.,t))
   var y:=.025*s+h*t
   pts.append(radial*rr+Vector3.UP*y)
   if i>2 and i%6==strand%2:
    var axis:=radial*.7+Vector3.UP*.6
    _leaf(m,pts[-1],axis,Vector3.UP.cross(radial),.14*s*minf(1.,g*3.),GREENS[2+strand%2])
  _tube(m,pts,maxf(.012,.036*s),GREENS[strand%3])
  # The living stem visibly emerges from an actual ground-side root.
  var outward:=Vector3(cos(offset),0.,sin(offset))
  var foot:=outward*r*1.46+Vector3.UP*.025*s
  var root_tip:=foot+outward*r*.56*g+Vector3.UP*.004
  _tube(m,PackedVector3Array([foot,foot.lerp(root_tip,.46)+Vector3.UP*.013*s,root_tip]),.030*s,GREENS[0])
  _leaf(m,foot.lerp(root_tip,.56),outward*.8+Vector3.UP*.60,Vector3.UP.cross(outward),.13*s*g,GREENS[3])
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
