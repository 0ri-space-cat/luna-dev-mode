extends MeshInstance3D
## The closed arcs share a continuous moving interval on the real terrain.
const FIRST_LENGTH:=.96
const ARCH_LENGTH:=1.36
const SPEED:=3.25
const WINDOW:=2.04
const STEPS:=48
const SIDES:=12
var contact:Node
var from:=Vector3.ZERO
var heading:=Vector3.RIGHT
var side:=Vector3.BACK
var span:=0.
var allowed_span:=0.
var front:=0.
var tail:=0.
var progress:=0.
var draining:=false
var centerline:=PackedVector3Array()
var section_count:=0
var material:ShaderMaterial

func _ready():
 name="ContinuousRainbow"
 top_level=true
 global_transform=Transform3D.IDENTITY
 cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 material=ShaderMaterial.new();material.shader=preload("res://mechanics/love_ribbon_3d.gdshader")
 material_override=material
 hide()

func _floor(stage:Node,p:Vector3)->float:
 return stage.height_at(Vector2(p.x,p.z),from.y-.50) if is_instance_valid(stage) else from.y-.50

func curve(x:float,stage:Node)->Vector3:
 var p:=from+heading*x
 var floor:=_floor(stage,p)+.16
 if x<FIRST_LENGTH:
  var u:=clampf(x/FIRST_LENGTH,0.,1.)
  p.y=floor+(from.y-floor)*sqrt(maxf(0.,1.-u*u))+.18*sin(u*PI)
 else:
  var u:=fposmod((x-FIRST_LENGTH)/ARCH_LENGTH,1.)
  p.y=floor+.66*sqrt(maxf(0.,4.*u*(1.-u)))
 return p

func configure(a:Vector3,b:Vector3,stage:Node,space:PhysicsDirectSpaceState3D,exclude:Array[RID],target:Node=null):
 contact=target
 from=a
 var d:=b-a
 var horizontal:=Vector3(d.x,0.,d.z)
 span=horizontal.length();heading=horizontal.normalized()
 if span<.04:allowed_span=0.;return
 side=Vector3.UP.cross(heading).normalized()
 # The camera does not create an alternate physical ray. Real centerline
 # samples clip the visible curve at the nearest geometry along its own path.
 allowed_span=span
 var previous:=curve(0.,stage)
 for i in range(1,STEPS+1):
  var x:=span*float(i)/STEPS
  var p:=curve(x,stage)
  var q:=PhysicsRayQueryParameters3D.create(previous,p,1|4|8);q.exclude=exclude
  var hit:=space.intersect_ray(q)
  if not hit.is_empty():
   contact=hit.collider
   allowed_span=span*float(i-1)/STEPS+(hit.position-previous).dot(heading)
   allowed_span=clampf(allowed_span,0.,span)
   break
  previous=p

func advance(dt:float,stage:Node):
 if allowed_span<.035:
  hide();centerline.clear();section_count=0;return not draining
 progress+=SPEED*dt
 var window:=minf(WINDOW,maxf(.38,allowed_span*.90))
 if progress>allowed_span+window:
  if draining:hide();return false
  progress=fposmod(progress,allowed_span+window)
 front=minf(allowed_span,progress);tail=maxf(0.,progress-window)
 if front-tail<.012:hide();section_count=0;return true
 _build(stage)
 return true

func _vertex(st:SurfaceTool,p:Vector3,u:float,alpha:float):
 st.set_uv(Vector2(u,alpha))
 st.add_vertex(p)

# Four concave points. Each star flares once as the moving front
# crosses a bounce, then flickers away independently of the trailing arc.
func _shine(st:SurfaceTool,at:Vector3,r:float,view:Basis):
 if r<.006:return
 var center:=at+view.z*.14
 var prev:=center+view.x*r
 for i in range(1,25):
  var a:=TAU*i/24.
  var v:=Vector2(cos(a),sin(a))
  var point:=center+(view.x*v.x*v.x*v.x+view.y*v.y*v.y*v.y*1.24)*r
  _vertex(st,center,2.,1.)
  _vertex(st,prev,2.,1.)
  _vertex(st,point,2.,1.)
  prev=point

func _build(stage:Node):
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var view:=get_viewport().get_camera_3d().global_basis
 centerline.clear()
 section_count=0
 var start:=0.
 var finish:=FIRST_LENGTH
 while start<front:
  var left:=maxf(tail,start)
  var right:=minf(front,finish)
  var first:=start==0.
  var half:=FIRST_LENGTH if first else ARCH_LENGTH*.5
  var mid:=finish-half
  if right>left:
   # Sample each arch by angle. Its inner and outer edges are concentric,
   # including the near-vertical last few degrees of each landing.
   var a:=asin(clampf((left-mid)/half,-1.,1.))
   var b:=asin(clampf((right-mid)/half,-1.,1.))
   var count:=maxi(2,ceili((b-a)*16.))
   var prev:=PackedVector3Array()
   var last_alpha:=0.
   for i in count+1:
    var angle:=lerpf(a,b,float(i)/count)
    var x:=clampf(mid+half*sin(angle),left,right)
    var p:=curve(x,stage)
    centerline.append(p)
    var radial:=Vector3.UP*cos(angle)+heading*sin(angle)
    var rear:=smoothstep(0.,lerpf(.18,.63,smoothstep(0.,.24,tail)),x-tail)
    var nose:=smoothstep(0.,.14,front-x)
    var alpha:=rear*nose
    var width:=.222*sqrt(alpha)
    var ring:=PackedVector3Array()
    for j in SIDES:
     var phi:=TAU*j/SIDES
     var offset:Vector3=(radial*cos(phi)+side*.32*sin(phi))*width
     # Don't paint through a solid clipped endpoint.
     offset-=heading*maxf(0.,x+offset.dot(heading)-allowed_span)
     ring.append(p+offset)
    if i>0:
     for j in SIDES:
      var k:=(j+1)%SIDES
      var u:=.5+.5*cos(TAU*j/SIDES)
      var v:=.5+.5*cos(TAU*k/SIDES)
      _vertex(st,prev[j],u,last_alpha);_vertex(st,ring[j],u,alpha);_vertex(st,ring[k],v,alpha)
      _vertex(st,prev[j],u,last_alpha);_vertex(st,ring[k],v,alpha);_vertex(st,prev[k],v,last_alpha)
     section_count+=1
    prev=ring
    last_alpha=alpha
   var crown:=mid+half*.20
   var twinkle:=smoothstep(0.,.18,front-crown)*(1.-smoothstep(.0,.57,progress-crown))*smoothstep(0.,.28,crown-tail)
   _shine(st,curve(crown,stage)+Vector3.UP*.20,.10*twinkle,view)
  if front>=finish and tail<finish:
   var touch:=curve(finish,stage)
   var life:=clampf((progress-finish)/1.85,0.,1.)
   var size:=(1.-smoothstep(.27,1.,life))*smoothstep(0.,.34,finish-tail)
   _shine(st,touch+Vector3.UP*(.16+.27*life),.204*size,view)
   _shine(st,touch+Vector3.UP*(.51+.12*life),.114*size,view)
   for sign_x in [-1.,1.]:
    _shine(st,touch+heading*sign_x*(.11+.17*life)+Vector3.UP*(.37+.28*life+.084*sign_x),.108*size,view)
  start=finish
  finish+=ARCH_LENGTH
 mesh=st.commit();show()
