extends Node3D
## QA-only native visual alternatives. No physics, custody, rift rules or product scene modifications.
const Stage=preload("res://world/hybrid_stage.gd")
const Grain=preload("res://qa/rift_volume_grain_3d.gdshader")
const CYAN:=Color("#56d7e9")
const MAGENTA:=Color("#e874ce")
var grain:ShaderMaterial
var flat:ShaderMaterial
var points:PackedVector2Array
var mid:=Vector2.ZERO
var mode:=2
var normal_depth:float=0.
func setup(original:Node,variant:int):
 name="NativeTornVolume_%02d"%variant;mode=variant
 points=original.outline.duplicate()
 var y0:=INF;var y1:=-INF
 for p:Vector2 in points:y0=minf(y0,p.y);y1=maxf(y1,p.y)
 mid=Vector2(0.,(y0+y1)*.5)
 flat=ShaderMaterial.new();flat.shader=Grain;flat.set_shader_parameter("noise_enabled",false)
 grain=ShaderMaterial.new();grain.shader=Grain
 match mode:
  2:_folded()
  3:_recessed()
  4:_split()
  5:_strata()
func present(t:float):grain.set_shader_parameter("tick",t)
func _vertex(p:Vector2,z:float)->Vector3:
 # Project exactly like the existing fixed view while adding real world depth.
 return Vector3(p.x,p.y+z*Stage.S/Stage.C,z)
func _uv(v:Vector3)->Vector2:
 return Vector2(v.x/Stage.UNIT/70.+.5,((v.y-v.z*Stage.S/Stage.C)*Stage.C/Stage.UNIT-8.)/197.)
func _triangle(st:SurfaceTool,a:Vector3,b:Vector3,c:Vector3,ink:Color):
 if (b-a).cross(c-a).length_squared()<.00000001:return
 var n:Vector3=(b-a).cross(c-a).normalized()
 for v:Vector3 in [a,b,c]:
  st.set_color(ink);st.set_uv(_uv(v));st.set_normal(n);st.add_vertex(v)
func _mesh(st:SurfaceTool,material:ShaderMaterial,label:String):
 var child:=MeshInstance3D.new();child.name=label;child.mesh=st.commit();child.material_override=material;child.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(child)
func _inset(x:float,y:float)->PackedVector2Array:
 var ring:=PackedVector2Array()
 for p:Vector2 in points:ring.append(mid+Vector2((p.x-mid.x)*x,(p.y-mid.y)*y))
 return ring
func _depth(base:float,variation:float,phase:=0.)->PackedFloat32Array:
 var z:=PackedFloat32Array()
 for i in points.size():
  z.append(base+variation*(sin(float(i)*2.19+phase)*.65+cos(float(i)*.83+phase)*.35))
 return z
func _fixed_depth(z:float)->PackedFloat32Array:
 var a:=PackedFloat32Array()
 for i in points.size():a.append(z)
 return a
func _shift(r:PackedVector2Array,d:Vector2)->PackedVector2Array:
 var q:=PackedVector2Array()
 for p in r:q.append(p+d)
 return q
func _ring(outer:PackedVector2Array,oz:PackedFloat32Array,inner:PackedVector2Array,iz:PackedFloat32Array,inks:Array[Color],label:String):
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for i in outer.size():
  var j:=(i+1)%outer.size()
  var a:=_vertex(outer[i],oz[i]);var b:=_vertex(outer[j],oz[j]);var c:=_vertex(inner[j],iz[j]);var d:=_vertex(inner[i],iz[i])
  _triangle(st,a,b,c,inks[i%inks.size()]);_triangle(st,a,c,d,inks[(i+1)%inks.size()])
 _mesh(st,flat,label)
func _face(r:PackedVector2Array,z:PackedFloat32Array,facets:bool,label:String,bias:=1.,contrast:=1.):
 var indices:=Geometry2D.triangulate_polygon(r)
 assert(not indices.is_empty(),"real torn face must triangulate")
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for i in range(0,indices.size(),3):
  var a:=_vertex(r[indices[i]],z[indices[i]]);var b:=_vertex(r[indices[i+1]],z[indices[i+1]]);var c:=_vertex(r[indices[i+2]],z[indices[i+2]])
  var shade:=1.
  if facets:
   var n:Vector3=(b-a).cross(c-a).normalized()
   if n.z<0.:n=-n
   shade=clampf(.96+contrast*(.085*n.x-.09*n.y),.72,1.)
  _triangle(st,a,b,c,Color(shade*bias,shade*bias,shade*bias+.008))
 _mesh(st,grain,label)
func _rgb(outer:PackedVector2Array,z:PackedFloat32Array,strength:float):
 var thin:=_inset(.948,.984)
 var behind:=PackedFloat32Array()
 for v:float in z:behind.append(v-.025)
 # Offset cut edge strips, not complete solid plates obscuring a recessed interior.
 var x:=1.75*Stage.UNIT*strength;var y:=.65*Stage.UNIT/Stage.C*strength
 _ring(_shift(outer,Vector2(-x,y)),behind,_shift(thin,Vector2(-x,y)),behind,[CYAN],"CyanCutEdge")
 _ring(_shift(outer,Vector2(x,-y)),behind,_shift(thin,Vector2(x,-y)),behind,[MAGENTA],"PinkCutEdge")
func _folded():
 # Narrow white paper-like fold, slight creases running through grain face.
 var outer_z:=_depth(.032,.050,.3)
 var inner:=_inset(.89,.972);var inner_z:=_depth(.014,.036,2.4)
 _rgb(points,outer_z,1.)
 _ring(points,outer_z,inner,inner_z,[Color("#efedf3"),Color("#c1c5d0"),Color("#dce0e6"),Color("#f9f8f6"),Color("#b9becb")],"ShallowFoldedTornLip")
 _face(inner,inner_z,true,"FoldedStaticGrain")
 normal_depth=.132
func _recessed():
 # One actual thin cavity. Its face remains the original gray-white noise.
 var outer_z:=_depth(.055,.032,1.)
 var bevel:=_inset(.91,.975);var bevel_z:=_depth(.026,.023,1.9)
 var inner:=_inset(.75,.916);var inner_z:=_depth(-.12,.025,3.)
 _rgb(points,outer_z,1.)
 _ring(points,outer_z,bevel,bevel_z,[Color("#f8f6f7"),Color("#d9dce7"),Color("#eae8ed"),Color("#bdc4d2")],"WhiteOuterTornLip")
 _ring(bevel,bevel_z,inner,inner_z,[Color("#b9beca"),Color("#939eaf"),Color("#d4d8e2"),Color("#b3b0bf"),Color("#a3aabd"),Color("#dce0e9")],"TrueInnerDepthFacets")
 _face(inner,inner_z,true,"RecessedStaticGrain")
 normal_depth=.23
func _fold_slivers(outer_z:PackedFloat32Array,inner:PackedVector2Array,inner_z:PackedFloat32Array,indices:Array[int],strong:=false):
 var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for i in indices:
  var j:=(i+1)%points.size()
  var p:=points[i];var q:=points[j];var v:=p.lerp(q,.36)
  var sign_x:=signf(v.x)
  var tip:=v+Vector2(sign_x*(.024 if strong else .012),.015*sin(float(i)*3.))
  var a:=_vertex(p,outer_z[i]+.014)
  var b:=_vertex(tip,lerpf(outer_z[i],outer_z[j],.36)+(.06 if strong else .033))
  var c:=_vertex(inner[i].lerp(inner[j],.44),inner_z[i]+.012)
  var d:=_vertex(q.lerp(p,.24),outer_z[j]+.013)
  _triangle(st,a,b,c,Color("#f6f3f5"))
  _triangle(st,b,d,c,Color("#c4c6d1"))
 _mesh(st,flat,"RestrainedFoldedMicroSlivers")
func _split_panels(strong:bool):
 # A genuine jagged internal fracture: two independently folded gray-white
 # surfaces meeting at a broken edge. No continuous thick metallic frame.
 var outer_z:=_depth(.04,.035,1.3);var lip:=_inset(.96,.988)
 var lip_z:=PackedFloat32Array()
 var amplitude:=.16 if strong else .085
 for i in points.size():
  if i==0 or i==10:lip_z.append(.018)
  else:lip_z.append((amplitude if i<10 else -amplitude*.85)+sin(float(i)*2.12)*.032)
 _rgb(points,outer_z,.86)
 _ring(points,outer_z,lip,lip_z,[Color("#efedf1"),Color("#cfd4df"),Color("#f5f4f4"),Color("#bfc5d0")],"ThinFracturedOuterEdge")
 var seam:=PackedVector2Array()
 var seam_l:=PackedVector2Array();var seam_r:=PackedVector2Array()
 var seam_lz:=PackedFloat32Array();var seam_rz:=PackedFloat32Array()
 var t_values:=[0.,.16,.33,.51,.69,.86,1.]
 var gap:=.023 if strong else .010
 for i in t_values.size():
  var t:float=t_values[i]
  var p:=lip[0].lerp(lip[10],t)
  if i>0 and i<t_values.size()-1:p.x+=sin(float(i)*2.25)*(.046 if strong else .032)
  seam.append(p)
  var g:=0. if i==0 or i==t_values.size()-1 else gap*(.62+.38*absf(sin(float(i)*1.45)))
  seam_l.append(p-Vector2(g,0.));seam_r.append(p+Vector2(g,0.))
  var depth:=sin(PI*t)*amplitude
  seam_lz.append(.018-depth*(.85+.22*sin(float(i)*1.8)))
  seam_rz.append(.018+depth*(.93+.24*cos(float(i)*1.9)))
 var right:=PackedVector2Array();var rz:=PackedFloat32Array()
 for i in range(0,11):right.append(lip[i]);rz.append(lip_z[i])
 for i in range(seam_r.size()-2,0,-1):right.append(seam_r[i]);rz.append(seam_rz[i])
 var left:=PackedVector2Array();var lz:=PackedFloat32Array()
 for i in range(10,points.size()):left.append(lip[i]);lz.append(lip_z[i])
 left.append(lip[0]);lz.append(lip_z[0])
 for i in range(1,seam_l.size()-1):left.append(seam_l[i]);lz.append(seam_lz[i])
 _face(left,lz,true,"FoldedLeftGrain",.88 if strong else .94,1.85)
 _face(right,rz,true,"FoldedRightGrain",.99,1.85)
 # Real irregular cross-section between independently displaced surfaces.
 var seam_mesh:=SurfaceTool.new();seam_mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
 var side_colors:Array[Color]=[Color("#aeb6c5"),Color("#dce0e9"),Color("#c2c8d3"),Color("#9da8ba"),Color("#e6e5ec")]
 for i in seam.size()-1:
  var a:=_vertex(seam_l[i],seam_lz[i]);var b:=_vertex(seam_l[i+1],seam_lz[i+1])
  var c:=_vertex(seam_r[i+1],seam_rz[i+1]);var d:=_vertex(seam_r[i],seam_rz[i])
  _triangle(seam_mesh,a,b,c,side_colors[i%side_colors.size()])
  _triangle(seam_mesh,a,c,d,side_colors[(i+2)%side_colors.size()])
 _mesh(seam_mesh,flat,"RealBrokenInnerSeamDepth")
 var sliver_indices:Array[int]=[2,14]
 if strong:sliver_indices.assign([2,6,14,17])
 _fold_slivers(outer_z,lip,lip_z,sliver_indices,strong)
 if strong:
  var chips:=SurfaceTool.new();chips.begin(Mesh.PRIMITIVE_TRIANGLES)
  for i in [2,4]:
   var p:=seam[i];var z:=seam_rz[i]+.024
   var a:=_vertex(p+Vector2(-.018,.042),z);var b:=_vertex(p+Vector2(.029,.006),z+.025);var c:=_vertex(p+Vector2(-.013,-.024),z-.01)
   _triangle(chips,a,b,c,Color("#e2e4ed"))
  _mesh(chips,flat,"TinyFractureChips")
 normal_depth=.34 if strong else .19
func _split():_split_panels(false)
func _strata():_split_panels(true)
