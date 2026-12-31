extends MeshInstance3D
## One continuously tessellated, closed rainbow ribbon. Only its sampled
## front travels; the physical cross-section of the old tail tapers out.
const COLORS=[Color("#623b7b"),Color("#fff0ef"),Color("#ac8df1"),Color("#6edafa"),Color("#81e5b7"),Color("#ffed91"),Color("#ffaf87"),Color("#f46290"),Color("#fff0ef"),Color("#623b7b")]
const WIDTHS=[-.148,-.140,-.132,-.088,-.044,0.,.044,.088,.132,.140,.148]
const FIRST_LENGTH:=1.00
const ARCH_LENGTH:=1.08
const SPEED:=3.25
const WINDOW:=1.90
const STEPS:=48
# Spread turns over more than the ribbon half-width, so the inner
# stripes do not fold over each other at a ground bounce.
const TURN_SPAN:=.25
const FADE_LENGTH:=.46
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
  p.y=floor+(from.y-floor)*cos(u*PI*.50)+.13*sin(u*PI)
 else:
  var u:=fposmod((x-FIRST_LENGTH)/ARCH_LENGTH,1.)
  p.y=floor+.55*sin(u*PI)
 return p

func configure(a:Vector3,b:Vector3,stage:Node,space:PhysicsDirectSpaceState3D,exclude:Array[RID]):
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

func _section(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,d:Vector3,ca:Color,cb:Color):
 var n:Vector3=(c-a).cross(b-a).normalized()
 for v in [a,b,c,a,c,d]:
  st.set_normal(n)
  st.set_color(ca if v==a or v==d else cb)
  st.add_vertex(v)

func _taper(x:float)->float:
 var rear:=smoothstep(0.,lerpf(.16,FADE_LENGTH,smoothstep(0.,.30,tail)),x-tail)
 var nose:=smoothstep(0.,.17,front-x)
 return maxf(.009,rear*nose)

func _build(stage:Node):
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 var samples:=maxi(2,ceili((front-tail)*27.))
 var sections:Array=[]
 centerline.clear()
 for i in range(samples+1):
  var x:=lerpf(tail,front,float(i)/samples)
  var p:=curve(x,stage)
  var tangent:=curve(minf(allowed_span,x+TURN_SPAN),stage)-curve(maxf(0.,x-TURN_SPAN),stage)
  if tangent.is_zero_approx():tangent=heading
  var cross:=tangent.normalized().cross(side).normalized()
  var t:=_taper(x)
  var alpha:=smoothstep(0.,1.,t)
  var rows:Array=[]
  for j in WIDTHS.size():
   var width:float=WIDTHS[j]*t
   var depth:float=(.036+.018*sin(float(j)/float(WIDTHS.size()-1)*PI))*t
   rows.append([p+cross*width+side*depth,p+cross*width-side*depth])
  sections.append({"rows":rows,"alpha":alpha})
  centerline.append(p)
 for i in samples:
  var a:Dictionary=sections[i];var b:Dictionary=sections[i+1]
  for j in COLORS.size():
   var c0:Color=COLORS[j];var c1:=c0;c0.a=a.alpha;c1.a=b.alpha
   var u:Array=a.rows[j];var v:Array=a.rows[j+1];var x:Array=b.rows[j];var y:Array=b.rows[j+1]
   _section(st,u[0],x[0],y[0],v[0],c0,c1)
   _section(st,v[1],y[1],x[1],u[1],c0,c1)
   if j==0:_section(st,u[1],x[1],x[0],u[0],c0,c1)
   if j==COLORS.size()-1:_section(st,v[0],y[0],y[1],v[1],c0,c1)
 # End caps close the actual moving interval, not a fully formed arch.
 for i in [0,samples]:
  var a:Dictionary=sections[i]
  for j in COLORS.size():
   var c:Color=COLORS[j];c.a=a.alpha
   var u:Array=a.rows[j];var v:Array=a.rows[j+1]
   _section(st,u[0],u[1],v[1],v[0],c,c)
 mesh=st.commit();section_count=samples;show()
