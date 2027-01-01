extends RefCounted
## Original collectible art bank. All shapes are ordinary closed native meshes;
## colors use the approved shared sketchbook material. No new gameplay effects.
const Tools=preload("res://tools3d/held_tools.gd")
const Glass=preload("res://items3d/potion_glass.gdshader")
const Paint=preload("res://items3d/collectible_paint.gdshader")
const Line=preload("res://items3d/collectible_ink.gdshader")
const Cloth=preload("res://items3d/pollen_cloth.gdshader")
const FOODS: Array[String] = ["donut","pizza","sushi","cupcake","cake","burger"]
const FAMILIES: Array[String] = ["vital","element","nature","energy","time","cosmic","shadow"]
const FOOD_NAMES={"donut":"Пончик","pizza":"Пицца","sushi":"Суши-ролл","cupcake":"Кексик","cake":"Тортик","burger":"Бургер"}
const FAMILY_EFFECTS={"vital":["HEAL","REGEN","CHARM","ANIMATE_COMPANION"],"nature":["ROOTS","GARDEN","TREE_SUPPORT","GRASS_BRIDGE"],"energy":["ELECTRO","ENERGY","MAGNET","WIND","JET","GLIDE","FLY","VORTEX"],"time":["TEMPO","WORLD_HASTE"],"cosmic":["SHIFT","PHASE_SHIFT","COSMO","GROW","SHRINK","GLOW","ANGEL_AURA","TITAN"],"shadow":["NIGHT","SLEEP","MORI","DORMANT","GHOST","CLEAR","RAGE","ANIMATE_UMBRELLA"],"element":["STONE","HYDRO","PYRO","CHILL","ICE","SWIM","FREEZE_WATER","MIST","MAGMA","SINK"]}
const FAMILY_TONES={"vital":"fd465f","element":"0dd1d8","nature":"8bd623","energy":"fec830","time":"ad57e6","cosmic":"727ef3","shadow":"8631b5"}
const EFFECT_TONES={"HEAL":"fd465f","REGEN":"fd465f","CHARM":"f49ace","ANIMATE_COMPANION":"efb3c9","HYDRO":"0dd1d8","STONE":"d7b16e","PYRO":"f06942","CHILL":"a1e7ff","ICE":"58bfed","FREEZE_WATER":"88d9f2","SWIM":"35bce2","MIST":"b29eff","MAGMA":"ff8a4c","SINK":"d29b56","ROOTS":"8bd623","TREE_SUPPORT":"70b44c","GARDEN":"b1db56","GRASS_BRIDGE":"7ad05d","ELECTRO":"fec830","ENERGY":"62dfcf","MAGNET":"a395eb","WIND":"6fc9cb","JET":"ff9f70","GLIDE":"92d8ee","FLY":"83c5ee","VORTEX":"77bccd","TEMPO":"ad57e6","WORLD_HASTE":"c27ce9","SHIFT":"e75dd8","PHASE_SHIFT":"d48cf4","COSMO":"727ef3","GROW":"e78ed5","SHRINK":"9275e1","GLOW":"ffe279","ANGEL_AURA":"fff09b","TITAN":"f4a977","NIGHT":"8631b5","SLEEP":"a481cb","MORI":"8172a3","DORMANT":"afa0c9","GHOST":"b1cce9","CLEAR":"a88bc9","RAGE":"e57956","ANIMATE_UMBRELLA":"b987cf"}
static func visual_tint(effects:Array,source:Color)->Color:
 if effects.any(func(e):return e.id=="ANGEL_AURA"):return Color(EFFECT_TONES.ANGEL_AURA)
 for e in effects:
  if EFFECT_TONES.has(e.id):return Color(EFFECT_TONES[e.id])
 return Color.from_hsv(source.h,clampf(source.s,.45,.82),clampf(source.v,.75,.98))
static func _style(root:Node3D):
 for child in root.get_children():
  if not child is MeshInstance3D:continue
  var mat:=child.material_override as ShaderMaterial
  if mat==null:continue
  if mat.shader==Tools.PAINT:
   var col:Color=mat.get_shader_parameter("ink")
   mat.shader=Paint;mat.set_shader_parameter("ink",col)
  var line:=mat.next_pass as ShaderMaterial
  if line!=null:
   var stroke:float=line.get_shader_parameter("stroke")
   var weight:float=line.get_shader_parameter("ink_weight")
   var extent:Vector3=line.get_shader_parameter("ink_extent")
   var welded:bool=line.get_shader_parameter("ink_welded_normal")
   line.shader=Line;line.set_shader_parameter("stroke",stroke)
   line.set_shader_parameter("ink_weight",weight);line.set_shader_parameter("ink_extent",extent);line.set_shader_parameter("ink_welded_normal",welded)

const CORK="d49b58"
const INK="432b53"
static var labels:Dictionary={}
static func food_variant(id:String)->String:
 var code:=id.to_lower()
 for v in FOODS:
  if code==v or code.begins_with(v+"_"):return v
 return "donut"
static func family(effects:Array)->String:
 if effects.any(func(e):return e.id=="ANGEL_AURA"):return "cosmic"
 for fam in FAMILIES:
  if effects.any(func(e):return e.id in FAMILY_EFFECTS[fam]):return fam
 return "element"
static func food(id:String)->Node3D:
 var r:=Node3D.new();r.name="Snack_"+id
 match id:
  "pizza":_pizza(r)
  "sushi":_sushi(r)
  "cupcake":_cupcake(r)
  "cake":_cake(r)
  "burger":_burger(r)
  "pollen":_pollen(r)
  _:_donut(r)
 _style(r)
 return r
static func _lathe(r:Node3D, p:Array[Vector2], color:String, stroke:=.0026, scale_z:=1.,at:=Vector3.ZERO):
 return Tools._add(r,Tools._lathe_profile(p,scale_z),at,Basis.IDENTITY,color,stroke)
static func _profile(r:Node3D,values:Array,col:String,stroke:=.0026,scale_z:=1.,at:=Vector3.ZERO):
 var p:Array[Vector2]=[];for v in values:p.append(Vector2(v[0],v[1]))
 return _lathe(r,p,col,stroke,scale_z,at)
static func _strip(r:Node3D,path:PackedVector3Array,thick:float,col:String,stroke:=.0014):
 # The continuous sweep uses a transported up frame instead of a frame that
 # flips on the curved crust/cord; no segmented tube seams.
 var v:=PackedVector3Array();var n:=PackedVector3Array();var ids:=PackedInt32Array();const N=24
 var previous:=Vector3.UP
 for i in path.size():
  var tangent:Vector3=(path[mini(path.size()-1,i+1)]-path[maxi(0,i-1)]).normalized()
  var axis:Vector3=previous-tangent*previous.dot(tangent)
  if axis.length()<.05:axis=Vector3.FORWARD-tangent*Vector3.FORWARD.dot(tangent)
  axis=axis.normalized();previous=axis;var side:=tangent.cross(axis).normalized()
  var t:=float(i)/float(path.size()-1);var radius:=thick*lerpf(.18,1.,smoothstep(0.,.10,minf(t,1.-t)))
  for j in N:
   var a:=TAU*j/N;var normal:=axis*cos(a)+side*sin(a);v.append(path[i]+normal*radius);n.append(normal)
 for i in path.size()-1:
  for j in N:
   var k:=i*N+j;var l:=i*N+(j+1)%N;ids.append_array([k,k+N,l,l,k+N,l+N])
 # Close both caps; dark ink is only the normal silhouette.
 for i in [0,path.size()-1]:
  var center:=v.size();v.append(path[i]);n.append((path[1]-path[0]).normalized()*-1. if i==0 else (path[-1]-path[-2]).normalized())
  for j in N:ids.append_array([center,i*N+j,i*N+(j+1)%N] if i==0 else [center,i*N+(j+1)%N,i*N+j])
 Tools._add(r,Tools._mesh_shell(v,n,ids),Vector3.ZERO,Basis.IDENTITY,col,stroke)
static func _sculpt_surface(sample:Callable)->ArrayMesh:
 var v:=PackedVector3Array();var n:=PackedVector3Array();var ids:=PackedInt32Array()
 const N=72
 const M=64
 for j in M+1:
  var t:=float(j)/M
  for i in N+1:
   var a:=TAU*i/N;var p:Vector3=sample.call(t,a)
   var da:Vector3=sample.call(t,a+.001)-sample.call(t,a-.001)
   var dt:Vector3=sample.call(minf(t+.001,1.),a)-sample.call(maxf(t-.001,0.),a)
   var no:=dt.cross(da).normalized();v.append(p);n.append(no if no.length()>.1 else Vector3.UP)
 for j in M:
  for i in N:
   var k:=j*(N+1)+i;ids.append_array([k,k+1,k+N+1,k+1,k+N+2,k+N+1])
 for j in [0,M]:
  var p:Vector3=sample.call(float(j)/M,0.);var k:=v.size();v.append((p+sample.call(float(j)/M,PI))*.5);n.append(Vector3.DOWN if j==0 else Vector3.UP)
  for i in N:ids.append_array([k,j*(N+1)+i+1,j*(N+1)+i] if j==0 else [k,j*(N+1)+i,j*(N+1)+i+1])
 return Tools._mesh_shell(v,n,ids)
static func _horizontal_poly(r:Node3D,p:PackedVector2Array,y:float,h:float,col:String,stroke:=.0023):
 Tools._poly(r,p,Vector3(0,y,0),h,col,stroke,Basis(Vector3.RIGHT,-PI*.5))
static func _ring_mesh(icing:bool)->ArrayMesh:
 var v:=PackedVector3Array();var n:=PackedVector3Array();var ids:=PackedInt32Array()
 const N=72
 const M=32
 for i in N+1:
  var a:=TAU*i/N
  var drip:=.08+.68*pow(.5+.5*cos(a*5.+sin(a*3.)*.8),2.2)
  var major:=.115*(1.+.018*sin(a*3.+.4));var minor:=.060*(1.+.025*cos(a*4.))
  for j in M+1:
   var b:=lerpf(-drip,PI+.045,float(j)/M) if icing else TAU*j/M
   var rr:=minor+.004 if icing else minor
   var no:=Vector3(cos(a)*cos(b),sin(b),sin(a)*cos(b))
   v.append(Vector3(cos(a)*(major+rr*cos(b)),rr*sin(b)*1.12+.002,sin(a)*(major+rr*cos(b))))
   n.append(Vector3(no.x,no.y/1.12,no.z).normalized())
 for i in N:
  for j in M:
   var k:=i*(M+1)+j;ids.append_array([k,k+M+1,k+1,k+1,k+M+1,k+M+2])
 # Pastry shell is closed; icing lip is sewn inside the golden dough.
 if icing:
  for j in [0,M]:
   for i in N:
    var k:int=i*(M+1)+int(j);var l:int=k+M+1;var a:=v[k]-n[k]*.009;var b:=v[l]-n[l]*.009;var h:=v.size()
    v.append_array([v[k],v[l],a,b]);n.append_array([n[k],n[l],n[k],n[l]]);ids.append_array([h,h+2,h+1,h+2,h+3,h+1] if j==0 else [h,h+1,h+2,h+2,h+1,h+3])
 return Tools._mesh_shell(v,n,ids)
static func _donut(r:Node3D):
 Tools._add(r,_ring_mesh(false),Vector3.ZERO,Basis.IDENTITY,"f7ad3e",.0032)
 Tools._add(r,_ring_mesh(true),Vector3.ZERO,Basis.IDENTITY,"fb4c99",.0024)
 # Confetti follows the rounded iced top, not floating above it.
 var colors:=["ffdf43","5bd4ee","a9e85c","fff7ed","ffcf41","9867dd","6be0d8"]
 for i in colors.size():
  var a:=TAU*(float(i)+.17)/colors.size();var radial:=.116+.009*sin(i*2.7)
  var p:=Vector3(cos(a)*radial,.077,sin(a)*radial);var angle:=a*1.77+.5
  var spr:MeshInstance3D=Tools._sphere(r,p,Vector3(.046,.018,.025),colors[i],.00095);spr.rotate_y(angle)
 # Hand-drawn cream glints on the baked edge.
 for a in [.25,2.1,4.4]:
  var p:=Vector3(cos(a)*.167,-.009,sin(a)*.167)
  Tools._sphere(r,p,Vector3(.013,.009,.013),"fbc477",0.)
static func _soft_slab(r:Node3D,raw:PackedVector2Array,y0:float,y1:float,col:String,stroke:float,soft:float,wave:float=0.,top_swell:float=0.):
 var p:=PackedVector2Array();var center:=Vector2.ZERO
 for q in raw:center+=q
 center/=raw.size()
 for i in raw.size():
  var a:=raw[(i+raw.size()-1)%raw.size()];var b:=raw[i];var c:=raw[(i+1)%raw.size()]
  var q0:=a.lerp(b,.78);var q1:=b.lerp(c,.22)
  for j in 5:
   var t:=float(j)/4.;p.append(q0.lerp(b,t).lerp(b.lerp(q1,t),t))
 var maxradius:=0.;var signed:=0.
 for i in p.size():
  maxradius=maxf(maxradius,p[i].distance_to(center));signed+=p[i].cross(p[(i+1)%p.size()])
 var count:=p.size();var v:=PackedVector3Array();var ns:=PackedVector3Array();var ids:=PackedInt32Array()
 var bands:=[Vector2(1.-soft/maxradius,y0),Vector2(.995,y0+soft*.6),Vector2(1.,y1-soft*.6),Vector2(1.-soft/maxradius,y1)]
 for band in bands.size():
  for i in count:
   var q:=p[i];var point:Vector2=center+(q-center)*float(bands[band].x)
   var tan:Vector2=(p[(i+1)%count]-p[(i+count-1)%count]).normalized()
   var outward:Vector2=Vector2(tan.y,-tan.x) if signed>0. else Vector2(-tan.y,tan.x)
   v.append(Vector3(point.x,bands[band].y+wave*sin(TAU*i*4./count),point.y))
   ns.append(Vector3(outward.x,-.75 if band==0 else .75 if band==3 else 0.,outward.y).normalized())
 for band in 3:
  for i in count:
   var k:=band*count+i;var l:=band*count+(i+1)%count
   ids.append_array([k,l,k+count,l,l+count,k+count] if signed>0. else [k,k+count,l,l,k+count,l+count])
 for top in [false,true]:
  var c:=v.size();v.append(Vector3(center.x,y1+top_swell if top else y0,center.y));ns.append(Vector3.UP if top else Vector3.DOWN)
  var row:=3*count if top else 0
  for i in count:
   var x:=row+i;var z:=row+(i+1)%count
   ids.append_array([c,x,z] if (signed>0.)==top else [c,z,x])
 Tools._add(r,Tools._mesh_shell(v,ns,ids),Vector3.ZERO,Basis.IDENTITY,col,stroke)
static func _pizza(r:Node3D):
 var base:=PackedVector2Array([Vector2(0,-.17),Vector2(.016,-.16),Vector2(.136,.102),Vector2(.125,.138),Vector2(.071,.159),Vector2(0,.165),Vector2(-.071,.159),Vector2(-.125,.138),Vector2(-.136,.102),Vector2(-.016,-.16)])
 _soft_slab(r,base,-.020,.006,"e6a14a",.0027,.010)
 var sauce:=PackedVector2Array();for p in base:sauce.append(p*.94)
 _soft_slab(r,sauce,.005,.014,"e34e3b",.0014,.006,.003)
 var cheese:=PackedVector2Array([Vector2(0,-.151),Vector2(.02,-.127),Vector2(.106,.096),Vector2(.091,.118),Vector2(.013,.132),Vector2(-.08,.121),Vector2(-.112,.094),Vector2(-.021,-.131)])
 _soft_slab(r,cheese,.013,.028,"ffd966",.002,.007,.002)
 var crust:=PackedVector3Array()
 for i in 25:
  var x:=lerpf(-.127,.127,float(i)/24);crust.append(Vector3(x,.027,.143-.041*pow(x/.127,2.)))
 _strip(r,crust,.033,"f0ad4a",.003)
 for p in [Vector3(-.052,.032,.048),Vector3(.052,.032,.035),Vector3(-.009,.032,-.070)]:
  Tools._cyl(r,p,.033,.011,"e44c3d",Basis.IDENTITY,.0014)
  Tools._sphere(r,p+Vector3(.006,.007,-.007),Vector3(.018,.006,.012),"f5764e",0.)
static func _sushi(r:Node3D):
 _profile(r,[[.001,-.059],[.104,-.059],[.139,-.043],[.142,-.014],[.142,.032],[.132,.053],[.001,.054]],"35422e",.003,.94)
 var rice:=_sculpt_surface(func(t:float,a:float)->Vector3:
  var rr:=.125*sin(PI*t)*(1.+.035*cos(a*10.))
  return Vector3(rr*cos(a),.040+.023*t,rr*sin(a)*.94))
 Tools._add(r,rice,Vector3.ZERO,Basis.IDENTITY,"fff5df",.0018)
 for sign_x in [-1,1]:
  var half:=PackedVector2Array()
  for i in 19:
   var a:=PI*float(i)/18.-PI*.5;half.append(Vector2(sign_x*(.003+.075*cos(a)),.060*sin(a)))
  _soft_slab(r,half,.060,.073,"ff805c" if sign_x<0 else "a4d64f",.0015,.007)
 for i in 3:
  Tools._sphere(r,Vector3(-.040,.074,-.034+.033*i),Vector3(.039,.005,.008),"ffc095",0.)
 for i in 10:
  var a:=TAU*i/10;Tools._sphere(r,Vector3(.103*cos(a),.064,.095*sin(a)),Vector3(.022,.007,.014),"fffaf0",0.)
static func _ruffle_mesh(bottom:float,top:float,h0:float,h1:float,folds:int,amp:float)->ArrayMesh:
 var v:=PackedVector3Array();var n:=PackedVector3Array();var ids:=PackedInt32Array()
 const N=96
 for j in 17:
  var t:=float(j)/16.;var y:=lerpf(h0,h1,t);var radius:=lerpf(bottom,top,t)
  for i in N+1:
   var a:=TAU*i/N;var rr:=radius+amp*cos(a*folds)*sin(PI*t*.94);v.append(Vector3(cos(a)*rr,y,sin(a)*rr));n.append(Vector3(cos(a),-(top-bottom)/(h1-h0),sin(a)).normalized())
 for j in 16:
  for i in N:
   var k:=j*(N+1)+i;ids.append_array([k,k+1,k+N+1,k+1,k+N+2,k+N+1])
 for j in [0,16]:
  var k:=v.size();v.append(Vector3(0,h0 if j==0 else h1,0));n.append(Vector3.DOWN if j==0 else Vector3.UP)
  for i in N:ids.append_array([k,j*(N+1)+i+1,j*(N+1)+i] if j==0 else [k,j*(N+1)+i,j*(N+1)+i+1])
 return Tools._mesh_shell(v,n,ids)
static func _cupcake(r:Node3D):
 Tools._add(r,_ruffle_mesh(.078,.125,-.132,-.010,13,.009),Vector3.ZERO,Basis.IDENTITY,"a866dc",.0029)
 _profile(r,[[.001,-.035],[.113,-.032],[.124,-.006],[.120,.009],[.085,.019],[.001,.021]],"e7a24a",.0023)
 # One closed sculpted frosting surface; the spiral ridge is part of
 # its shape, never overlapping coils. Cream has clean uninterrupted ink.
 var icing:=_sculpt_surface(func(t:float,a:float)->Vector3:
  var wave:=.012*cos(a-TAU*1.9*t)*pow(maxf(0.,sin(PI*t)),.45)
  var profile:=.130*pow(1.-t,.67)+.001
  return Vector3(cos(a)*(profile+wave),.010+.153*t,sin(a)*(profile+wave)))
 Tools._add(r,icing,Vector3.ZERO,Basis.IDENTITY,"f78fba",.0027)
 Tools._sphere(r,Vector3(.008,.181,.006),Vector3(.001,.001,.001),"e8465b",0.)
 _berry(r,Vector3(.008,.202,.006),1.04)
 for i in 7:
  var a:=TAU*i/7;var t:=.23+.085*(i%3);var rr:=.131*pow(1.-t,.67)+.012*cos(a-TAU*1.9*t)*pow(sin(PI*t),.45)+.002
  var spr:MeshInstance3D=Tools._sphere(r,Vector3(cos(a)*rr,.010+.153*t,sin(a)*rr),Vector3(.022,.011,.012),["fff3b1","6ed5ed","ffffff","ffd65a","bde467","fff6c4","9ee7f5"][i],.00085);spr.rotate_y(a*.6)
static func _berry(r:Node3D,at:Vector3,scale_v:float=1.):
 var fruit:=_sculpt_surface(func(t:float,a:float)->Vector3:
  var rr:=.040*pow(maxf(.001,sin(PI*t)),.70)*(.72+.43*t)
  return Vector3(rr*cos(a),-.052+.094*t,rr*sin(a)*.93)*scale_v)
 Tools._add(r,fruit,at,Basis.IDENTITY,"ec465c",.0019)
 for i in 3:
  var a:=TAU*i/3;var leaf:MeshInstance3D=Tools._sphere(r,at+Vector3(cos(a)*.020,.041,sin(a)*.020)*scale_v,Vector3(.037,.013,.016)*scale_v,"77bf43",.0009);leaf.rotate_y(-a)
 for i in 6:
  var a:=TAU*i/6;Tools._sphere(r,at+Vector3(cos(a)*.035,-.003,sin(a)*.033)*scale_v,Vector3(.008,.010,.007)*scale_v,"ffe59b",0.)
static func _cake(r:Node3D):
 var wedge:=PackedVector2Array([Vector2(0,-.146),Vector2(.014,-.137),Vector2(.125,.103),Vector2(.113,.131),Vector2(0,.148),Vector2(-.113,.131),Vector2(-.125,.103),Vector2(-.014,-.137)])
 _soft_slab(r,wedge,-.120,-.067,"f8bc6c",.0028,.025,.002)
 _soft_slab(r,wedge,-.069,-.046,"f68db6",.0023,.019,.009)
 _soft_slab(r,wedge,-.049,-.038,"ec5268",.0018,.009,.009)
 _soft_slab(r,wedge,-.041,.018,"ffc983",.0028,.025,.003)
 _soft_slab(r,wedge,.012,.061,"f8a6c8",.0026,.027,.009,.014)
 Tools._sphere(r,Vector3(-.013,.064,.035),Vector3(.149,.061,.147),"ffe0de",.0016)
 _berry(r,Vector3(.018,.114,.035),1.10)
static func _burger(r:Node3D):
 _profile(r,[[.001,-.115],[.096,-.115],[.137,-.096],[.145,-.075],[.13,-.057],[.001,-.051]],"eba146",.003)
 _profile(r,[[.001,-.061],[.13,-.06],[.148,-.049],[.15,-.027],[.132,-.016],[.001,-.016]],"8d4a3b",.0025)
 var cheese:=PackedVector2Array([Vector2(-.129,-.104),Vector2(.106,-.13),Vector2(.135,.105),Vector2(-.095,.128)])
 _horizontal_poly(r,cheese,-.007,.014,"ffcc4b",.0017)
 _profile(r,[[.001,.004],[.132,.005],[.145,.017],[.134,.034],[.001,.034]],"e85245",.002)
 # A thin connected scalloped lettuce layer under the golden bun.
 var greens:=_sculpt_surface(func(t:float,a:float)->Vector3:
  var rad:=.001+(.158+.014*cos(a*9))*sin(PI*t)
  return Vector3(rad*cos(a),.033+.030*t+.008*sin(a*7)*sin(PI*t),rad*sin(a)))
 Tools._add(r,greens,Vector3.ZERO,Basis.IDENTITY,"92d53b",.0026)
 _profile(r,[[.001,.049],[.13,.047],[.147,.06],[.143,.085],[.118,.125],[.075,.151],[.001,.155]],"f7b755",.003)
 for i in 11:
  var a:=TAU*i/11;var rr:=.067+.04*(i%3)/2.;var y:=.161-.025*smoothstep(.075,.118,rr)
  var p:=Vector3(cos(a)*rr,y,sin(a)*rr);var q:MeshInstance3D=Tools._sphere(r,p,Vector3(.028,.013,.013),"fff1bf",.0011);q.rotate_y(a*.75+.55)
static func _pollen(r:Node3D):
 # One softly fluted gathered fabric surface. The flared lip has a
 # folded, concave center, so it reads as drawstring cloth, not bottle cap.
 var bag:=_sculpt_surface(func(t:float,a:float)->Vector3:
  var p:Array[Vector2]=[Vector2(.001,-.13),Vector2(.069,-.128),Vector2(.109,-.106),Vector2(.126,-.051),Vector2(.114,.012),Vector2(.062,.074),Vector2(.041,.094),Vector2(.052,.126),Vector2(.076,.150),Vector2(.001,.131)]
  var f:=t*float(p.size()-1);var i:=mini(p.size()-2,int(f));var frac:=f-i
  var q:Vector2=p[i].cubic_interpolate(p[i+1],p[maxi(0,i-1)],p[mini(p.size()-1,i+2)],frac)
  var lip:=smoothstep(.64,.86,t)*(1.-smoothstep(.92,1.,t));var folds:=.007*cos(a*5.)*lip+.003*cos(a*5.)*sin(PI*t)
  var rr:=maxf(.001,q.x+folds);return Vector3(rr*cos(a),q.y+.008*cos(a*5.+.3)*lip,rr*sin(a)*.8))
 var fabric:MeshInstance3D=Tools._add(r,bag,Vector3.ZERO,Basis.IDENTITY,"be91e8",.0032)
 var cloth_mat:ShaderMaterial=fabric.material_override;cloth_mat.shader=Cloth
 var cord:=PackedVector3Array()
 for i in 51:
  var a:=TAU*i/50;cord.append(Vector3(cos(a)*.052,.101+sin(a*5)*.004,sin(a)*.043))
 _strip(r,cord,.008,"eab855",.0017)
 var loop:=PackedVector3Array()
 for i in 41:
  var a:=TAU*float(i)/40.;loop.append(Vector3(.047+.038*sin(a*.5)+.023*sin(a),.103+.020*sin(a),.045+.006*cos(a)))
 _strip(r,loop,.0075,"f0c05e",.0019)
 _strip(r,PackedVector3Array([Vector3(.033,.104,.049),Vector3(.051,.092,.057),Vector3(.061,.055,.071)]),.008,"f3cb73",.0018)
 _strip(r,PackedVector3Array([Vector3(.027,.101,.047),Vector3(.034,.079,.063),Vector3(.040,.044,.075)]),.007,"f3cb73",.0016)
 Tools._sphere(r,Vector3(.027,.101,.05),Vector3(.026,.023,.023),"ffd482",.0015)
static func _sample_profile(p:Array[Vector3],t:float)->Vector3:
 var f:=clampf(t,0.,1.)*float(p.size()-1);var i:=mini(p.size()-2,int(f));var frac:=f-i
 return p[i].cubic_interpolate(p[i+1],p[maxi(0,i-1)],p[mini(p.size()-1,i+2)],frac)
static func _loft_bottle(values:Array,depth:float,curved:bool=false)->ArrayMesh:
 var p:Array[Vector3]=[]
 for q in values:p.append(Vector3(q[0],q[1],q[2]))
 return _sculpt_surface(func(t:float,a:float)->Vector3:
  var q:=_sample_profile(p,t);var axis:=Vector2.RIGHT
  if curved:
   # Differentiate the continuous spline, not its discrete control segment.
   # The transported tangent avoids cracks at each loft station.
   var d:=_sample_profile(p,t+.001)-_sample_profile(p,t-.001)
   axis=Vector2(d.y,-d.z).normalized()
   if axis.length()<.1:axis=Vector2.RIGHT
  var rr:=maxf(.001,q.x)
  return Vector3(q.z+axis.x*rr*cos(a),q.y+axis.y*rr*cos(a),rr*sin(a)*depth))
static func _leaf(r:Node3D,origin:Vector3,tip:Vector3,width:float,col:String):
 var side:=Vector3(-(tip-origin).y,(tip-origin).x,0.).normalized()
 var shape:=_sculpt_surface(func(t:float,a:float)->Vector3:
  var swell:=pow(maxf(.001,sin(PI*t)),.76)
  var c:=origin.lerp(tip,t)+side*.009*sin(PI*t)
  return c+side*cos(a)*width*swell+Vector3.FORWARD*sin(a)*.011*swell)
 Tools._add(r,shape,Vector3.ZERO,Basis.IDENTITY,col,.0019)
static func potion(fam:String,tint:Color)->Node3D:
 var r:=Node3D.new();r.name="Potion_"+fam
 var profile:Array;var depth:=.85;var top:=.105;var neckx:=0.;var fill:=.04;var leaf:="79c84d";var twin:=false
 match fam:
  "vital":profile=[[.001,-.139,0],[.065,-.137,0],[.112,-.105,0],[.135,-.048,0],[.125,.018,0],[.073,.066,0],[.037,.101,0],[.038,.125,0],[.001,.127,0]];top=.125;leaf="ff8eae";twin=true
  "nature":profile=[[.001,-.14,0],[.052,-.132,0],[.110,-.089,0],[.124,-.031,0],[.103,.026,-.008],[.059,.070,-.005],[.032,.105,0],[.031,.145,0],[.001,.148,0]];top=.145;depth=.77;twin=true
  "energy":profile=[[.001,-.15,-.016],[.045,-.135,-.020],[.077,-.078,-.020],[.074,-.021,-.012],[.056,.036,.006],[.038,.083,.013],[.028,.116,.014],[.001,.135,.010]];top=.132;neckx=.010;leaf="ffd64d"
  "time":profile=[[.001,-.141,0],[.063,-.137,0],[.108,-.106,0],[.094,-.060,0],[.043,-.014,0],[.045,.011,0],[.093,.055,0],[.106,.079,0],[.081,.105,0],[.036,.123,0],[.001,.132,0]];top=.13;depth=.74;twin=true
  "cosmic":profile=[[.001,-.112,.033],[.007,-.103,.043],[.010,-.113,.060],[.012,-.139,.058],[.015,-.156,.027],[.029,-.141,-.014],[.060,-.108,-.038],[.099,-.064,-.037],[.115,-.012,-.012],[.099,.037,.006],[.056,.076,.004],[.034,.112,-.002],[.001,.131,-.002]];top=.128;neckx=-.002;depth=.72;leaf="ffd64d";fill=.027
  "shadow":profile=[[.001,-.114,-.05],[.061,-.121,-.039],[.137,-.094,-.026],[.15,-.045,.000],[.133,.012,.023],[.071,.058,.020],[.037,.11,.008],[.001,.127,.006]];top=.125;neckx=.006;depth=.68;leaf="b658db"
  _:profile=[[.001,-.137,.012],[.064,-.136,.008],[.135,-.109,.006],[.141,-.064,-.003],[.114,-.013,-.012],[.106,.037,.006],[.052,.076,.008],[.038,.105,-.011],[.001,.122,-.015]];top=.119;neckx=-.015;depth=.73
 var glass:MeshInstance3D=Tools._add(r,_loft_bottle(profile,depth,fam=="cosmic"),Vector3.ZERO,Basis.IDENTITY,"e7d7f4",.0034)
 var m:ShaderMaterial=glass.material_override;m.shader=Glass;m.set_shader_parameter("liquid_color",tint);m.set_shader_parameter("fill_y",fill);m.set_shader_parameter("bottom_y",float(profile[0][1]));m.set_shader_parameter("hourglass",fam=="time")
 Tools._ring(r,Vector3(neckx,top-.004,0),.035,.010,Basis.IDENTITY,"ffce48",.0026)
 var origin:=Vector3(neckx,top+.001,0)
 _leaf(r,origin,origin+Vector3(.072,.105,.003),.027,leaf)
 if twin:_leaf(r,origin,origin+Vector3(-.058,.075,.008),.024,leaf)
 if fam=="nature":
  var sprout:=Vector3(-.052,.063,.022)
  _leaf(r,sprout,sprout+Vector3(-.038,.048,.008),.017,leaf)
  _leaf(r,sprout,sprout+Vector3(.002,.059,.011),.016,leaf)
 for child in r.get_children():
  child.scale.y*=1.13;child.position.y*=1.13
 _style(r)
 return r
static func purpose_symbol(fam:String)->String:
 match fam:
  "vital":return "M0 10Q-18-1-10-9Q-4-14 0-7Q4-14 10-9Q18-1 0 10Z"
  "nature":return "M-9 11Q-16-8 14-13Q11 9-9 11Z"
  "energy":return "M5-14L-12 3H-2L-6 15L13-5H3Z"
  "time":return "M-9-10H9L1 0L9 10H-9L-1 0Z"
  "cosmic":return "M0-15L4-5L15-4L7 3L10 14L0 8L-10 14L-7 3L-15-4L-4-5Z"
  "shadow":return "M4-13Q-18-13-15 5Q-11 19 8 10Q-5 10-5-2Q-4-9 4-13Z"
 return "M0-14Q4-6 11 2Q17 14 0 14Q-17 14-11 2Z"
static func label_texture(fam:String,tint:Color)->Texture2D:
 var key:=fam+tint.to_html(false)
 if labels.has(key):return labels[key]
 var svg:='<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 44 44"><circle cx="22" cy="22" r="19" fill="#fff0d4" stroke="#593c60" stroke-width="2"/><path transform="translate(22 22)" d="%s" fill="#%s" stroke="#644a6b" stroke-width="1.3" stroke-linejoin="round"/></svg>'%[purpose_symbol(fam),tint.darkened(.24).to_html(false)]
 var img:=Image.new();assert(img.load_svg_from_string(svg)==OK);var tex:=ImageTexture.create_from_image(img);labels[key]=tex;return tex
