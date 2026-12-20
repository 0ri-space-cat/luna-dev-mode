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
# Join consecutive sampled profiles with interpolated colours.
func sample_grid(pt,tone,row,col,width):
 verts.append(pt)
 colors.append(Color(tone))
 if row*col:
  var k=verts.size()-1
  tri(k,k-1,k-width)
  tri(k-1,k-width-1,k-width)

func grass_surface():
 var edge=PackedVector2Array()
 var n=rim.size()
 for i in n:
  for j in 6:
   edge.append(rim[i].cubic_interpolate(rim[(i+1)%n],rim[(i+n-1)%n],rim[(i+2)%n],j/6.))
 var faces=Geometry2D.triangulate_polygon(edge)
 for i in range(0,faces.size(),3):
  var points=[]
  for j in 3:
   var p=edge[faces[i+j]]
   points.append(pos(p.x,p.y))
  panel(points[0],points[1],points[2],"bcde79")
 for i in edge.size()+1:
  var v=edge[i%edge.size()]
  var c=pos(v.x,v.y)
  var d=edge[(i+1)%edge.size()]-edge[i-1]
  var normal=Vector3(d.y,0,-.44*d.x).normalized()
  bank(c,normal,.5+.28*sin(c.x*2.+c.z)+.22*cos(c.z*3.),i)
 for i in 560:
  var p=pos(roll(0,1280),roll(122,690),.002+i*.00001)
  var a=roll(.05,.295)
  if on_bank(p+Vector3.RIGHT*a) and on_bank(p-Vector3.RIGHT*a):
   disc(p.x,p.z,a,roll(.026,.112),choose(["c6e480","b5d976","cfe886","b1d978"]),p.y)
 for i in 180:
  var p=pos(roll(0,1280),roll(121,690),.01)
  if on_bank(p):
   var tint=choose(["99c66e","ecf39d","a1ce6b"])
   for j in 3:leaf(p+Vector3(j*.035,0,0),Vector3((j-1)*.059,roll(.032,.086),0),.014,tint)

func bank(p,outward,f,row):
 var profile=[[0.,0.,"bcde79"],[.064,.014,"c3df79"],[.09,.062,"a7ce72"],[.083,.113+.067*f,"7dbb77"],[.046,.14+.072*f,"7dbb77"],[.039,.146+.073*f,"e7a3a8"],[.027,.255+.12*f,"d68eab"],[.018,.289+.12*f,"b174ac"],[.01,.54+.24*f,"a26baf"],[.022,.57+.24*f,"9260a5"],[.014,.99+.26*f,"82549f"],[0.,2.3,"624583"],[0.,4.,"604281"]]
 for j in profile.size():
  var a=profile[j]
  sample_grid(p+outward*a[0]+Vector3.DOWN*a[1],a[2],row,j,profile.size())

func leaf(p,d,w,col):
 var u=Vector3(d.y,-d.x,.01).normalized()*w
 for j in 13:
  var t=j/12.
  var c=p+d*t+Vector3.UP*d.length()*.15*sin(PI*t)
  var span=u*pow(maxf(0.,sin(PI*t)),.61)*(.64+.62*t)
  for i in 2:
   sample_grid(c+span*(i*2-1),Color(col).lerp(Color("d4f798"),.13*t),j,i,2)
func shrub(p,size):
 ball(p,Vector3(.54,.42,.45)*size,"214765",14)
 for j in 5:
  var a=TAU*j/5
  var c=p+Vector3(.31*sin(a),.18+.16*cos(a),.19*cos(a*3))*size
  ball(c,Vector3(.32,.288,.263)*size,choose(["246075","246c76","265574","286574"]),16)
 for i in 5:
  var dir=Vector3((i-2)*.26,roll(.28,.65),.23)
  leaf(p+Vector3(0,.12,.34)*size,dir*size,size*.13,choose(["52ab87","30968a","62b88b","399d87"]))
func flower(p,s,col):
 var c=p+Vector3(.05,.178,.025)*s
 leaf(p,Vector3(-.194,.127,0)*s,s*.045,"4e9255")
 leaf(p,Vector3(.235,.094,0)*s,s*.064,"629d42")
 rod(p,c,.012*s,"4f9953",.01*s,5)
 for j in 5:
  var a=TAU*j/5
  ball(c+Vector3(.064*cos(a),.062*sin(a),0)*s,Vector3(.053,.056,.034)*s,col,8)
 ball(c+Vector3(0,0,.043)*s,Vector3.ONE*.04*s,"ffb734",8)


func crystal(p,s):
 var palette=choose([["935eba","e295f2"],["6863bb","a3c0ff"],["aa62b6","ffa1d3"],["7253bf","d89dfc"]])
 var count=choose([1,2,2,3,4])
 var lean=roll(-.39,.39)
 var flip=choose([-1,1])
 for k in count:
  var sign_x=flip*(1 if k%2 else -1)
  var h=s*(roll(.87,1.18) if not k else roll(.46,.79))
  var w=h*roll(.154,.297)
  var b=Basis(Vector3.BACK,lean-sign_x*k*roll(.21,.5))
  var c=p+Vector3(.102*sign_x*k,.035,.109*k)*s
  var neck=roll(.52,.8)
  var shape=[[.0,.48],[.124,.76],[neck-.14,.99],[neck-.037,1.],[neck,.97],[neck+.036,.91],[.964,.199],[.994,.081],[1.,0.]]
  for j in shape.size():
   var t=shape[j][0]
   var r=w*shape[j][1]
   for i in 21:
    var a=i*TAU/20.
    var tone=Color(palette[0]).lerp(Color(palette[1]),clampf(t-.19*cos(a),0.,1.))
    tone=tone.lerp(Color("ffefff"),smoothstep(neck-.07,1.,t)*.79+.18*pow(maxf(0.,sin(a-.32)),18.))
    sample_grid(c+b*Vector3(r*cos(a),h*t,r*sin(a)),tone,j,i,21)
  ball(c+b*Vector3(-.49*w,h*(neck-.141),w*.874),Vector3(.099*w,.087*h,.084*w),"ffedfa",12,b)
 for i in 5:leaf(p+Vector3(0,0,.29)*s,Vector3((i-2)*.154,roll(.11,.29),0)*s,s*.069,choose(["41a997","a3d869","64ac7a"]))

func mesa(x,z,r,h):
 var p=Vector3(x,h,z)
 for j in 121:
  var a=TAU*j/120
  var u=Vector3(cos(a),0,sin(a)*.75)
  var v=Vector3(cos(a+TAU/120),0,sin(a+TAU/120)*.75)
  if j<120:panel(p,p+u*r,p+v*r,"bcde79")
 for j in 121:
  var a=TAU*j/120
  var u=Vector3(cos(a),0,sin(a)*.75)
  bank(p+u*r,u.normalized(),.5+.34*sin(a*7+x)+.16*cos(a*13.),j)
 for i in 80:
  var a=roll(0,TAU)
  var b=r*roll(.16,.88)
  disc(x+b*cos(a),z+.75*b*sin(a),roll(.07,.24),.074,choose(["cbe681","b2d876"]),h+.005+i*.00003)

# Cubic stream centreline rolls over the rock, then flares at the pool.
func cascade(x,z,w,h):
 var guide=[Vector3(-.86,h+.041,-3.6),Vector3(-.83,h+.052,-2.61),Vector3(-.36,h+.05,-1.89),Vector3(-.32,h+.059,-1.),Vector3(-.19,h+.068,-.47),Vector3(-.06,h+.06,-.17),Vector3(0,h+.016,-.025),Vector3(.039,h-.096,.083),Vector3(.074,h-.29,.162),Vector3(.083,h*.36,.252),Vector3(.076,.053,.362),Vector3(.089,-.286,.49),Vector3(.09,-.378,.66)]
 for i in 121:
  var t=i*.1
  var j=mini(11,int(t))
  var c=guide[j].cubic_interpolate(guide[j+1],guide[maxi(0,j-1)],guide[mini(12,j+2)],t-j)
  var span=w*(.61+.083*cos(t*1.12)+.32*smoothstep(9.,12.,t))
  for k in 51:
   var u=k/25.-1.
   var a=u+.027*sin(1.48*t+u*5.)
   var q=c+Vector3(u*span,.009*cos(a*12.)-.047*u*u,.028*sin(a*11.))
   var tone=Color("50d3ed").lerp(Color("439be4"),smoothstep(6.,10.4,t))
   var glint=.58*pow(maxf(0.,cos(11.*a+1.6)),9.)+.36*pow(maxf(0.,cos(19.*a)),19.)
   glint+=.47*exp(-pow((t-6.1+u*.36)*1.25,2.))+.72*smoothstep(.86,1.,absf(u))+.7*smoothstep(9.8,11.3,t)
   sample_grid(Vector3(x,0,z)+q,tone.lerp(Color("e5ffff"),minf(glint,.96)),i,k,51)
 for i in 3:
  disc(x+.09,z+.6,w*(1.34-.18*i),.59-.135*i,["64e1ed","bbfafa","52d4ed"][i],-.38+i*.007)
 for i in 32:
  var u=roll(-.87,.87)
  var p=Vector3(x+.082+u*w,roll(-.205,-.069),z+roll(.32,.566))
  ball(p,Vector3(1.22,1.,1.)*roll(.065,.153),choose(["ebffff","c9faff","acf5fc"]),16)

func crown(p,s):
 for j in 11:
  var a=TAU*j/11
  var c=p+Vector3(.83*cos(a),.53*sin(a),.35*sin(2*a))*s
  ball(c,Vector3(.7,.61,.58)*s,"214961",22)
  ball(c+Vector3(.02,.13,.08)*s,Vector3(.64,.57,.6)*s,"297379",22)
 for j in 16:
  var c=p+Vector3(roll(-1.07,1.14),roll(.12,.79),roll(.34,.62))*s
  ball(c,Vector3(.52,.46,.39)*s,choose(["53a57e","6db879","a2d579","8fc877"]),22)
 for j in 18:
  var c=p+Vector3(roll(-1,1),roll(.55,.94),.87)*s
  ball(c,Vector3(.26,.26,.23)*s,choose(["bfe889","c2e98a","aed97c"]),12)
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
  ball(c,Vector3(1.74,h,.74),"9997eb",24)

 for i in 12:
  var p=Vector3(-9+i*1.52,-.76+roll(.03,.21),-10.7)
  for j in 5:
   var a=p+Vector3(j*.29,roll(-.21,.19),j*.096)
   ball(a,Vector3(.52,.46,.237),"ffd6f6",18)
   ball(a+Vector3(.03,-.136,.064),Vector3(.51,.42,.248),"d3a6ff",18)
 castle(Vector3(3.09,.28,-7.12))
 box(Vector3(0,-.565,3.1),Vector3(24,.32,22),"28c5df")
 for i in 205:
  var x=roll(-7.8,7.8)
  var z=roll(-7.3,.65)
  disc(x,z,roll(.06,.36),roll(.016,.09),choose(["69faff","20a7ea","6bdffe","defcfd"]),-.394+i*.00001)
 mesa(-4.18,-6.69,2.99,1.42)
 mesa(-.62,-7.34,2.38,1.03)
 mesa(6.48,-6.93,2.42,.47)
 mesa(-6.18,-2.27,1.91,.96)
 cascade(-1.69,-4.65,.655,1.425)
 cascade(-5.09,-.89,.824,.98)
 for spec in [[-.015,-5.75,.54],[1.23,-5.02,.36],[6.27,-4.37,.7],[-5.77,-.19,.45]]:
  crystal(Vector3(spec[0],-.39,spec[1]),spec[2])
 grass_surface()
 maple(Vector3(-5.95,0,.52),1.03)
 crown(Vector3(7.23,1.69,-1.55),.86)
 for i in 46:
  var x=-8.2+i*.359
  var z=7.24-4.95*smoothstep(-1.,7.3,x)+.36*sin(i*.57)
  shrub(Vector3(x,-.1,z),roll(.83,1.24))
  shrub(Vector3(x,-.24,z+.72),roll(1.12,1.39))
  ball(Vector3(x,-.51,z+1.64),Vector3(.92,.57,1.55),"224568",24)
  for j in 3:
   ball(Vector3(x,-.32,z+2.6+j*1.05),Vector3(.89,.59,1.16),["254966","213e61","20395a"][j],16)
 for p in [Vector3(-6.02,0,1.29),Vector3(-5.91,0,2.23),Vector3(-6.36,0,5.23),Vector3(6.56,0,.22),Vector3(6.21,0,1.32),Vector3(6.18,0,2.23)]:
  shrub(p,1.15)
 for params in [[-5.98,1.97,1.22],[5.91,3.93,1.05],[-1.85,8.1,1.12],[3.91,6.37,1.16],[-.01,-4.73,.61],[4.63,-3.39,.4]]:
  crystal(Vector3(params[0],.32 if params[1]>1. else 0.,params[1]),params[2])
 for a in [[302,212],[488,223],[523,207],[1103,241],[984,261],[1125,369],[325,478],[482,574],[686,394],[193,584],[190,478],[1190,335],[643,167],[782,174],[939,193]]:
  var col=choose(["ff96ec","fffced","ffb8ec","fffceb"])
  for j in 5:
   flower(pos(a[0]+roll(-29,29),a[1]+roll(-9,9),.012),roll(.45,1.05),col)
 for i in 52:
  var p=pos(roll(0,1280),roll(173,632),.013)
  if on_bank(p) and p.distance_to(pos(240,440))>.58 and p.distance_to(pos(536,298))>.78:flower(p,roll(.33,.65),"ffffe9")
 accents()
 finish(root,"Meadows")
 for i in 54:
  var far=i%2==1
  var x=-1.69 if far else -5.09
  var z=-4.27 if far else -.34
  ball(Vector3(x+roll(-.54,.54),roll(-.19,.162),z+roll(.016,.23)),Vector3.ONE*roll(.014,.042),"d6ffff",6)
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
 # Hanging pairs of soft leaves break up the bare cliff.
 for spec in [[-4.18,-6.69,2.99,1.42,[1.76,1.67,1.09,.99,.38]],[-.62,-7.34,2.38,1.03,[1.27,1.16,.71,.67,.59]],[6.48,-6.93,2.42,.47,[2.42,2.27,1.96]]]:
  for a in spec[4]:
   var start=Vector3(spec[0]+cos(a)*(spec[2]+.115),spec[3]+.013,spec[1]+sin(a)*(.75*spec[2]+.119))
   var prev=start
   for i in rng.randi_range(3,8):
    var c=start+Vector3(.044*sin(i*.88),-.098*i,.04)
    rod(prev,c,.013,"458581")
    prev=c
    var d=Vector3(.12 if i%2 else -.12,-.17,.055)
    leaf(c,d,.062,"62b78c" if i%2 else "489e83")
 for i in 48:
  var x=-7.+.31*i
  var z=9.19-5.3*smoothstep(-1.,7.3,x)+.24*cos(x*2.)
  for j in 4:
   leaf(Vector3(x,.26,z),Vector3((j-1.6)*.33,.33+.17*sin(i*1.6+j),.06),.15,["225876","275f74","246879","257580"][j])

 for spec in [[-3.49,1.42,-5.27,.63],[.42,1.03,-6.41,.57],[5.16,.47,-6.18,.69]]:
  crystal(Vector3(spec[0],spec[1],spec[2]),spec[3])
 for i in 32:
  var x=roll(-6.81,6.51)
  var z=8.39-5.3*smoothstep(-1.,7.3,x)
  for j in 5:
   leaf(Vector3(x,.34,z),Vector3((j-2)*.283,roll(.31,.8),.43),.143,choose(["329780","54bb8e","73c889","94d87c"]))
