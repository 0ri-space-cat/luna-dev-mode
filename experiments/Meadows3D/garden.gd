extends "res://forms.gd"
# Projected coordinates of the original walkable shore in the 1280 by 720 plate.
const RIM=[
	Vector2(145,348), Vector2(214,316), Vector2(258,289), Vector2(262,269),
	Vector2(243,238), Vector2(217,222), Vector2(231,192), Vector2(282,181),
	Vector2(355,167), Vector2(410,187), Vector2(470,186), Vector2(532,177),
	Vector2(568,159), Vector2(629,148), Vector2(695,132), Vector2(746,126),
	Vector2(805,135), Vector2(850,148), Vector2(917,152), Vector2(983,159),
	Vector2(1045,177), Vector2(1102,191), Vector2(1157,212), Vector2(1228,246),
	Vector2(1253,273), Vector2(1268,317), Vector2(1251,354), Vector2(1223,381),
	Vector2(1178,397), Vector2(1149,425), Vector2(1112,449), Vector2(1072,484),
	Vector2(1029,513), Vector2(983,532), Vector2(944,549), Vector2(901,541),
	Vector2(869,520), Vector2(827,505), Vector2(787,507), Vector2(751,517),
	Vector2(719,544), Vector2(703,567), Vector2(650,586), Vector2(603,608),
	Vector2(555,634), Vector2(503,662), Vector2(459,674), Vector2(402,686),
	Vector2(341,686), Vector2(297,674), Vector2(238,656), Vector2(194,637),
	Vector2(151,619), Vector2(116,592), Vector2(92,557), Vector2(57,540),
	Vector2(31,516), Vector2(16,495), Vector2(69,468), Vector2(113,445),
	Vector2(133,420), Vector2(141,385)
]
const BRIDGE_X=2.58
const PER_PIXEL=.01
var rng=RandomNumberGenerator.new()
var blockers=[]
var fridge_mesh
var ripples
var pollen
var rim=PackedVector2Array(RIM)
func roll(a,b):
 return rng.randf_range(a,b)
func choose(items):
 return items[rng.randi_range(0,items.size()-1)]
func pos(x,y,h=0.):
 return Vector3((x-640.)*.01,h,(y-360.)/44.)
func on_bank(p):
 return Geometry2D.is_point_in_polygon(Vector2(640+p.x*100,360+p.z*44),rim)
func disc(x,z,w,h,color,y=.012):
 var p=Vector3(x,y,z)
 for k in 20:
  var a=TAU*k/20
  var b=TAU*(k+1)/20
  panel(p,p+Vector3(w*cos(a),0,h*sin(a)),p+Vector3(w*cos(b),0,h*sin(b)),color)
func panel(p,q,r,col):
 var n=verts.size()
 for v in [p,q,r]:
  verts.append(v)
  colors.append(Color(col))
 tri(n,n+1,n+2)
func strip(points,col):
 for i in range(2,points.size()):
  panel(points[i-2],points[i-1],points[i],col)
func grass_surface():
 var faces=Geometry2D.triangulate_polygon(rim)
 for i in range(0,faces.size(),3):
  var points=[]
  for j in 3:
   var p=rim[faces[i+j]]
   points.append(pos(p.x,p.y))
  panel(points[0],points[1],points[2],"bfda51")
 for i in rim.size():
  var a=pos(rim[i].x,rim[i].y)
  var b=pos(rim[(i+1)%rim.size()].x,rim[(i+1)%rim.size()].y)
  var n=maxi(1,int(a.distance_to(b)/.26))
  for j in n:
   var c=a.lerp(b,float(j)/n)
   var d=a.lerp(b,float(j+1)/n)
   var t=Vector3.DOWN*roll(.09,.2)
   quad(c,d,d+Vector3.DOWN*3,c+Vector3.DOWN*3,choose(["623487","472d72","543477","7c438e"]))
   quad(c+Vector3.UP*.008,d+Vector3.UP*.008,d+t+(d-c).cross(Vector3.UP)*.022,c+t+(d-c).cross(Vector3.UP)*.022,"94b447")
 # Flat, angular patches following the wind.
 for i in 1400:
  var x=roll(0,1280)
  var y=roll(122,690)
  var a=roll(.045,.41)
  var p=pos(x,y,.002+i*.000004)
  if not on_bank(p+Vector3.RIGHT*a) or not on_bank(p-Vector3.RIGHT*a):continue
  var d=Vector3(a,0,-a*.47)
  var w=Vector3(0,0,roll(.014,.175))
  strip([p-d,p-d*.49+w,p-w*.36,p+d*.49+w*.71,p+d],choose(["cde251","c6df4e","b6d64f","accf53","d7e854","bbd34c"]))
 for i in 590:
  var p=pos(roll(0,1280),roll(121,690),.01)
  if not on_bank(p):continue
  var tint=choose(["9cbf4a","e2ed59","e6e952","9ac251","e8ed72"])
  for j in 3:
   var a=p+Vector3(j*.038,0,0)
   panel(a,a+Vector3(.027,0,0),a+Vector3((j-1)*.041+.045,roll(.031,.088),0),tint)

func leaf(p,d,w,col):
 var u=Vector3(d.y,-d.x,.01).normalized()*w
 strip([p,p+d*.41+u,p+d*.53-u*.76,p+d*.78+u*.58,p+d],col)
func shrub(p,size):
 ball(p,Vector3(.54,.42,.45)*size,"143456",10)
 for j in 7:
  var a=TAU*j/7
  var c=p+Vector3(.31*sin(a),.18+.16*cos(a),.19*cos(a*3))*size
  ball(c,Vector3(.285,.237,.248)*size,choose(["155267","15706e","215974","15506a"]),10)
 for i in 5:
  var dir=Vector3((i-2)*.24,roll(.28,.65),.14)
  leaf(p+Vector3(0,.12,.28)*size,dir*size,size*.112,choose(["52a762","27906c","9bc73d","2a986e"]))
func flower(p,s,col):
 var c=p+Vector3(.05,.178,.025)*s
 leaf(p,Vector3(-.194,.127,0)*s,s*.045,"4e9255")
 leaf(p,Vector3(.235,.094,0)*s,s*.064,"629d42")
 rod(p,c,.012*s,"4f9953",.01*s,5)
 for j in 5:
  var a=TAU*j/5
  ball(c+Vector3(.064*cos(a),.062*sin(a),0)*s,Vector3(.053,.056,.034)*s,col,8)
 ball(c+Vector3(0,0,.043)*s,Vector3.ONE*.04*s,"ffb734",8)

func gem(p,s,angle):
 var b=Basis(Vector3.BACK,angle)
 var top=p+b*Vector3(0,1.08,0)*s
 var t=[]
 var base=[]
 for j in 5:
  var a=TAU*j/5+.28
  t.append(p+b*Vector3(.192*cos(a),.8+.046*sin(a),.18*sin(a))*s)
  base.append(p+b*Vector3(.132*cos(a),0,.135*sin(a))*s)
 for i in 5:
  var j=(i+1)%5
  quad(base[i],base[j],t[j],t[i],["c046fb","8234db","6523ac","9928d6","e360fc"][i])
  panel(t[i],t[j],top,["fff4ff","ff9dff","ac42eb","f480fb","ffbffa"][i])
  rod(t[i],t[j],.009*s,"ffebff",.008*s,5)
  rod(t[i],top,.008*s,"fff5fe",.006*s,5)
  rod(t[i],base[i],.006*s,"ffb3ff",.003*s,5)
func crystal(p,s):
 gem(p,s,.14)
 gem(p+Vector3(.09,0,.1)*s,s*.79,-.41)
 gem(p+Vector3(-.13,0,.18)*s,s*.56,.73)
 for i in 5:leaf(p+Vector3(0,0,.29)*s,Vector3((i-2)*.23,roll(.11,.29),0)*s,s*.1,choose(["10a392","bcdf36","488d59"]))

func mesa(x,z,r,h):
 var p=Vector3(x,0,z)
 for j in 20:
  var a=TAU*j/20
  var b=TAU*(j+1)/20
  var u=p+Vector3(cos(a)*r,h,sin(a)*r*.75)
  var v=p+Vector3(cos(b)*r,h,sin(b)*r*.75)
  var d=Vector3.DOWN*roll(.25,.55)
  var color=choose(["63318c","7e389e","8544a1","9647ad","6d328c"])
  quad(u,v,v+Vector3.DOWN*4,u+Vector3.DOWN*4,color)
  quad(u,v,v+d+(u-p)*.006,u+d+(u-p)*.006,choose(["ae5eb1","c469ad","ef99b3"]))
  panel(p+Vector3.UP*h,u,v,"c6d538")
  for i in 6:
   var c=u.lerp(v,i/6.)
   var q=u.lerp(v,(i+1)/6.)
   var out=Vector3(c.x-x,0,c.z-z).normalized()*.038
   panel(c+out,q+out,c+out+Vector3.DOWN*roll(.044,.144),"d6e447")
   panel(c,q,q+out*1.6,"e4ec48")
   panel(c,q+out*1.6,c+out*1.6,"d6e447")

func cascade(x,z,w,h):
 var p=Vector3(x,-.38,z)
 var y=h+.38
 for i in 16:
  var l=w*(i/16.-.5)
  var r=l+w/16.
  var col=choose(["02c4ed","25e3ff","2ad7fa","08cef6","10adf5"])
  var pts=[]
  for k in [Vector3(0,y,-.79),Vector3(0,y+.024,-.1),Vector3(0,y-.045,.024),Vector3(0,y*.84,.1),Vector3(0,0,.29)]:
   pts.append(p+k+Vector3(l,0,0))
   pts.append(p+k+Vector3(r,0,0))
  strip(pts,col)
  if i%4==0:
   var u=p+Vector3(l,y-.12,.089)
   panel(u,u+Vector3(.016,0,0),u+Vector3(.014,-y*.64,.162),"c8ffff")
 for i in 27:
  var c=p+Vector3(roll(-.64,.64)*w,roll(.015,.12),roll(.28,.52))
  ball(c,Vector3.ONE*roll(.043,.122),choose(["eeffff","8cfcff","dcfdff"]),8)

func crown(p,s):
 for j in 11:
  var a=TAU*j/11
  var c=p+Vector3(.83*cos(a),.53*sin(a),.35*sin(2*a))*s
  ball(c,Vector3(.7,.61,.58)*s,"103d59",14)
  ball(c+Vector3(.02,.13,.08)*s,Vector3(.64,.57,.6)*s,"146165",14)
 for j in 16:
  var c=p+Vector3(roll(-1.07,1.14),roll(.12,.79),roll(.34,.62))*s
  ball(c,Vector3(.52,.46,.39)*s,choose(["589638","7eb436","b1d32a","92bc25"]),14)
 for j in 18:
  var c=p+Vector3(roll(-1,1),roll(.55,.94),.87)*s
  ball(c,Vector3(.26,.26,.23)*s,choose(["d9e929","e3eb3d","c1df24"]),12)
func maple(p,s):
 var pts=[Vector3(-.54,0,0),Vector3(-.19,1,0),Vector3(.39,2,0),Vector3(1.28,3.04,0)]
 for i in 3:
  var a=p+pts[i]*s
  var b=p+pts[i+1]*s
  rod(a,b,s*(.42-.095*i),"763368",s*(.33-.095*i),7)
  rod(a+Vector3(.08,0,.1)*s,b+Vector3(.08,0,.1)*s,s*(.36-.095*i),"d55773",s*(.26-.095*i),7)
  rod(a+Vector3(.196,0,.188)*s,b+Vector3(.19,0,.182)*s,s*(.18-.05*i),"ff916c",s*(.14-.05*i),6)
 rod(p+Vector3(0,1.47,0)*s,p+Vector3(-1.3,2.77,.04)*s,.228*s,"9d4067",.099*s)
 crown(p+Vector3(.81,3.35,0)*s,1.12*s)
 crown(p+Vector3(-.71,2.95,.36)*s,.96*s)
func castle(p):
 rings(p,[Vector3(0,-.669,0),Vector3(.25,-.29,.19),Vector3(.47,0,.35),Vector3.ZERO],"7734bf",9)
 for j in 7:
  var d=Vector3(.107*(j-3),0,roll(-.086,.072))
  var h=[.18,.305,.236,.53,.26,.38,.158][j]
  var a=p+d
  box(a+Vector3.UP*h*.5,Vector3(.119,h,.136),"bb5df1")
  box(a+Vector3(-.022,h*.5,.063),Vector3(.065,h,.008),"ff9dff")
  rod(a+Vector3.UP*h,a+Vector3.UP*(h+.17),.094,"6936d7",0,6)
  box(a+Vector3(0,h*.76,.075),Vector3(.026,.06,.008),"ffffbb")
 for j in 48:
  var a=TAU*j/48
  var b=TAU*(j+1)/48
  rod(p+Vector3(.635*cos(a),.05+.12*sin(a),.53*sin(a)),p+Vector3(.635*cos(b),.05+.12*sin(b),.53*sin(b)),.016,"b6ffff",.016,6)
func fridge(p):
 box(p+Vector3(0,.84,0),Vector3(.96,1.64,.77),"397b82")
 for s in [-1,1]:
  box(p+Vector3(.32*s,.07,0),Vector3(.14,.14,.51),"604463")
 for h in [.6,1.36]:
  box(p+Vector3(0,h,.411),Vector3(.935,.962 if h<1 else .482,.1),"9be6d6")
  box(p+Vector3(-.32,h,.497),Vector3(.067,.29,.085),"ffffcc")
 star(p+Vector3(.19,1.4,.47),.13,"ff856b")
 box(p+Vector3(.08,.84,.475),Vector3(.32,.34,.016),"fff3bc",Basis(Vector3.BACK,-.15))
 ball(p+Vector3(.07,.985,.5),Vector3.ONE*.045,"ee5366",10)
 blockers.append(Vector3(p.x,p.z,.58))

func garden(root):
 rng.seed=491
 # The horizon and distant floating palace stay behind the two shelves.
 for j in 17:
  var x=-10.+1.31*j
  var c=Vector3(x,-1.27,-10.0)
  var h=roll(.33,.96)
  panel(c+Vector3(-1.6,0,0),c+Vector3(0,h,0),c+Vector3(1.7,0,0),"8388ea")
  panel(c+Vector3(-1.6,0,0),c+Vector3(0,h,0),c+Vector3(-.15,0,.01),"a7a4fb")
 for i in 12:
  var p=Vector3(-9+i*1.52,-.76+roll(.03,.21),-10.7)
  for j in 5:
   var a=p+Vector3(j*.29,roll(-.21,.19),j*.096)
   ball(a,Vector3(.52,.46,.237),"ffd6f6",18)
   ball(a+Vector3(.03,-.136,.064),Vector3(.51,.42,.248),"d3a6ff",18)
 castle(Vector3(3.09,.28,-7.12))
 box(Vector3(0,-.565,3.1),Vector3(24,.32,22),"11c6e4")
 for i in 205:
  var x=roll(-7.8,7.8)
  var z=roll(-7.3,.65)
  disc(x,z,roll(.06,.36),roll(.016,.09),choose(["69faff","20a7ea","6bdffe","defcfd"]),-.394+i*.00001)
 mesa(-4.18,-6.69,2.99,1.42)
 mesa(-.62,-7.34,2.38,1.03)
 mesa(6.48,-6.93,2.42,.47)
 mesa(-6.18,-2.27,1.91,.96)
 cascade(-1.69,-4.65,.655,1.425)
 cascade(-5.09,-.65,.824,.98)
 for spec in [[-3.18,-3.95,.36],[-.015,-5.75,.54],[1.23,-5.02,.36],[4.66,-4.59,.48],[6.27,-4.37,.7],[-5.43,-.19,.67]]:
  crystal(Vector3(spec[0],-.39,spec[1]),spec[2])
 grass_surface()
 maple(Vector3(-5.95,0,.52),1.03)
 crown(Vector3(7.23,1.69,-1.55),.86)
 for i in 46:
  var x=-8.2+i*.359
  var z=7.24-4.95*smoothstep(-1.,7.3,x)+.36*sin(i*.57)
  shrub(Vector3(x,-.1,z),roll(.83,1.37))
  shrub(Vector3(x,-.24,z+.72),roll(1.3,1.67))
  ball(Vector3(x,-.51,z+1.47),Vector3(1.,.809,4.5),"142f58",12)
 for p in [Vector3(-6.02,0,1.29),Vector3(-5.91,0,2.23),Vector3(-6.36,0,5.23),Vector3(6.56,0,.22),Vector3(6.21,0,1.32),Vector3(6.18,0,2.23)]:
  shrub(p,1.15)
 for params in [[-5.98,1.97,1.22],[5.91,3.93,1.05],[-1.85,8.48,.95],[3.91,6.37,1.16],[-2.65,-4.56,.37],[-.01,-5.09,.61],[4.63,-4.41,.4]]:
  crystal(Vector3(params[0],0,params[1]),params[2])
 for a in [[302,212],[488,223],[523,207],[1103,241],[984,261],[1125,369],[325,478],[482,574],[686,394],[193,584],[190,478],[1190,335],[643,167],[782,174],[939,193]]:
  var col=choose(["ff96ec","fffced","ffb8ec","fffceb"])
  for j in 5:
   flower(pos(a[0]+roll(-29,29),a[1]+roll(-9,9),.012),roll(.45,1.05),col)
 for i in 52:
  var p=pos(roll(0,1280),roll(173,632),.013)
  if on_bank(p) and p.distance_to(pos(240,440))>.58:flower(p,roll(.33,.65),"ffffe9")
 accents()
 finish(root,"Meadows")
 for i in 54:
  var far=i%2==1
  var x=-1.69 if far else -5.09
  var z=-4.27 if far else -.19
  ball(Vector3(x+roll(-.54,.54),roll(-.37,-.048),z+roll(.016,.23)),Vector3.ONE*roll(.012,.036),"d6ffff",6)
 ripples=finish(root,"Mist")
 for j in 59:
  var c=Vector3(roll(-5.65,5.87),roll(.15,1.28),roll(-3.2,5.4))
  var r=roll(.007,.023)
  var a=c-Vector3.RIGHT*r
  var b=c+Vector3.RIGHT*r
  panel(a,c+Vector3.UP*r*2,b,"fffcd2")
  panel(a,c-Vector3.UP*r*2,b,"fffcd2")
 pollen=finish(root,"Fireflies")
 fridge(Vector3(3.55,0,-1.88))
 fridge_mesh=finish(root,"Fridge")
 fridge_mesh.visible=false
 blockers.clear()
 for i in 9:
  box(Vector3(BRIDGE_X,.018,-4.56-.234*i),Vector3(1.01,.028,.192),"f9da8c")
 return finish(root,"Secret")
func accents():
 # Chiselled stone faces and a few bright strata below the sod.
 for spec in [[-4.18,-6.69,2.99,1.42],[-.62,-7.34,2.38,1.03],[6.48,-6.93,2.42,.47],[-6.18,-2.27,1.91,.96]]:
  var x=spec[0]
  var z=spec[1]
  var r=spec[2]
  var h=spec[3]
  for i in 10:
   var a=TAU*i/20
   var b=TAU*(i+1)/20
   var u=Vector3(x+cos(a)*r,h,z+.75*sin(a)*r+.022)
   var v=Vector3(x+cos(b)*r,h,z+.75*sin(b)*r+.022)
   var f=u.lerp(v,.15)+Vector3.DOWN*roll(.17,.48)
   var g=u.lerp(v,.81)+Vector3.DOWN*roll(.28,.61)
   var q=v+Vector3.DOWN*roll(.74,1.64)
   panel(f,g,q,choose(["9342b2","a451b1","7a35a1"]))
   var low=u+Vector3.DOWN*roll(.84,1.41)
   panel(low,q,v+Vector3.DOWN*1.67,"522480")
   rod(u+Vector3.DOWN*.037,v+Vector3.DOWN*.037,.017,"ffcf70",.012,5)
   for j in 4:
    var start=u.lerp(v,roll(.06,.91))+Vector3.DOWN*roll(.32,1.51)
    var d=Vector3(.018,0,.01)
    panel(start,start+d,start+Vector3.DOWN*roll(.06,.48),choose(["59287a","c760bb","662492"]))
   for j in 9:
    var w=u.lerp(v,roll(.04,.96))
    var d=(Vector3(x,h,z)-w)*roll(.035,.41)
    var c=w+d+Vector3.UP*.012
    panel(c,c+Vector3(.23,0,-.071),c+Vector3(-.126,0,-.012),"e2e841")
 # Small highlights on the crests and luminous bands flowing over the lip.
 for spec in [[-1.69,-4.65,.655,1.425],[-5.09,-.65,.824,.98]]:
  var p=Vector3(spec[0],spec[3]+.044,spec[1])
  var w=spec[2]
  for i in 8:
   var a=p+Vector3((i/8.-.5)*w,0,0)
   var d=Vector3(w/8.,0,0)
   var e=Vector3(-.85,0,-2.62)
   var col=choose(["1cf6ff","00ceff","10b4f4","4dfcff"])
   quad(a,a+d,a+d+e,a+e,col)
   quad(a,a+d,a+d+Vector3(0,-.128,.104),a+Vector3(0,-.128,.104),col)
   if i%2==1:
    rod(a,a+Vector3(.064,0,0),.021,"f9ffff",.021,5)
    panel(a+Vector3(0,-.111,.104),a+Vector3(.025,-.111,.104),a+Vector3(.032,-.865,.247),"eaffff")
  for i in 13:
   var a=p+Vector3(roll(-.45,.45)*w,.014,-.008)
   var end=a+Vector3(-.85,0,-2.62)*roll(.16,.66)
   panel(a,a+Vector3(.022,0,0),end,"93feff")
  for i in 37:
   var c=Vector3(p.x+roll(-.61,.62)*w,roll(-.227,.061),p.z+roll(.27,.44))
   ball(c,Vector3.ONE*roll(.034,.12),choose(["ffffff","c1feff","79edff"]),9)
 for j in 48:
  var c=Vector3(roll(.7,4.91),-.371,roll(-7.23,-4.97))
  panel(c,c+Vector3(.37,0,-.04),c+Vector3(.086,0,.027),"a9ffff")
 # A broken trail of bright fragments below the floating citadel.
 for j in 17:
  var p=Vector3(3.09+roll(-.67,.67),roll(-.31,.59),-6.97)
  var r=roll(.012,.043)
  panel(p,p+Vector3(r,r*2,0),p+Vector3(r*2,0,0),"fffabe")
  panel(p,p+Vector3(r,-r*2,0),p+Vector3(r*2,0,0),"fffabe")
 for spec in [[-3.56,1.42,-5.27,.68],[-2.63,1.42,-5.12,.52],[-.19,1.03,-6.01,.47],[.72,1.03,-6.58,.65],[4.92,.47,-6.34,.66],[5.29,.47,-6.02,.37]]:
  crystal(Vector3(spec[0],spec[1],spec[2]),spec[3])
 for i in 47:
  var p=Vector3(-8.2+i*.359,-.39,7.44-4.95*smoothstep(-1.,7.3,-8.2+i*.359))
  ball(p,Vector3(.88,.54,1.18),"143b56",9)
 for i in 33:
  var x=roll(-6.81,6.51)
  var z=8.39-5.3*smoothstep(-1.,7.3,x)
  for j in 5:
   leaf(Vector3(x,.45,z),Vector3((j-2)*.258,roll(.24,.71),.56),.126,choose(["2ba688","52c887","95d341","ceed23"]))
