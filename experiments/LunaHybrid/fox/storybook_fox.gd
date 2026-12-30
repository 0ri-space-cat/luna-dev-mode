extends "res://fox/sculpt.gd"
## New volumetric sculpt based on the approved illustrated meadow fox:
## a compact, magical fennec-like character, not the realistic peach fox.
const GOLD:=Color("ffdba8")
const WARM:=Color("f3bfa4")
const IVORY:=Color("fff0dc")
const PALE:=Color("f9e4dc")
const LILAC:=Color("d4aedb")
const PINK:=Color("f0b5d8")
const PLUM:="401535"

func coat_color(c:Color)->Color:
 c.a=.8
 return c

func tail_joint_offsets()->Array[Vector3]:
 return [Vector3.ZERO,Vector3(.02,.18,-.56),Vector3(.02,.28,-.35)]

func tail_weights(v:Vector3)->Vector2:
 return Vector2(smoothstep(.15,.60,-v.z),smoothstep(.50,.94,-v.z))

func face_point(t,h):
 var coslat:float=sqrt(maxf(0.,1.-h*h))
 var cheek:float=.93+.13*exp(-pow((h+.29)*4.,2.))
 var x:float=.465*coslat*sin(t)*cheek
 var z:float=.391*coslat*cos(t)+.031*pow(maxf(0.,cos(t)),.65)
 var front:float=.095*exp(-pow((h+.29)*3.15,2.)-pow(t*1.83,2.))*maxf(0.,cos(t))
 return Vector3(x,h*.425,z+front)

func mask_line(t):
 # Ivory muzzle spreads across both cheeks, curls down behind the jaw.
 return -.25+.16*exp(-pow(t*2.,2.))+.29*exp(-pow((absf(t)-1.0)*2.,2.))-.30*smoothstep(1.40,2.70,absf(t))

func face_band(low,col):
 var start=verts.size()
 for i in 81:
  var t:float=TAU*(i/80.-.5)
  for j in 23:
   var edge:float=mask_line(t)
   var h:float=lerpf(-1.,edge,j/22.) if low else lerpf(edge,1.,j/22.)
   verts.append(face_point(t,h))
   var tone:Color=IVORY.lerp(PALE,.43*smoothstep(-.40,-1.,h)) if low else coat_color(GOLD.lerp(WARM,.31*smoothstep(.12,1.,h)))
   colors.append(tone)
   if i*j:
    var v=start+i*23+j
    tri(v,v-1,v-23);tri(v-1,v-24,v-23)

func create_face(head:Node3D,variant:int)->Node3D:
 var face:=Node3D.new()
 face.name="Face%d"%variant
 head.add_child(face)
 # Characteristic small dark violet nose, joyful lifted smile and a tiny
 # pale muzzle highlight, all on the real surface.
 eye_patch(0.,-.133,.100,.066,.028,PLUM)
 eye_patch(-.024,-.109,.030,.018,.032,"b88da8")
 face_arc(Vector2(0.,-.302),.178,.067,.012,PLUM,-1.)
 for side in [-1,1]:
  eye_patch(side*.76,-.267,.098,.035,.012,"f6c1ac")
 finish(face,"Muzzle",Vector3.ZERO,false,false)
 for stage in 6:
  var f:float=stage*.20
  for s in [-1,1]:
   var t:float=.515*s
   var h:float=lerpf(.108,.070,f)
   var w:float=.225*(1.-.10*f)
   var r:float=.267*(1.-f)
   if variant==1:r*=1.08
   if variant==4:r*=1.13
   if variant==5 and s>0:r*=1.08
   if variant==3 or stage==5:
    # Downward happy eyelid crescent, like the approved 2D blink.
    face_arc(Vector2(t,.075),.200,.090,.015,PLUM,-1.)
    continue
   # Delicate plum rim and warm white sclera surround a handsome, smaller
   # oval plum iris. Twin highlights match the original drawn expression.
   eye_patch(t,h,w,r+.025,.011,PLUM)
   eye_patch(t,h-.017*(1.-f),w*.91,r*.92,.018,"fff7ec")
   var iris_t:float=t-.024*s
   eye_patch(iris_t,h-.002,w*.71,r*.88,.028,"381332")
   if stage<4:
    eye_patch(iris_t-.048,h+r*.36,.047,r*.23,.037,"fff9f7")
    eye_patch(iris_t+.041,h-r*.24,.020,r*.098,.039,"f3cadf")
  finish(face,"Gaze%d"%stage,Vector3.ZERO,false,false).visible=stage==0
 return face

func torso_sculpt(root:Node3D):
 # Soft pear-shaped body with substantial little shoulders and hips.
 # Rings are longitudinal so chest, abdomen and neck have continuous volume.
 var guide:Array[Vector4]=[
  Vector4(-.665,.603,.007,.012),Vector4(-.568,.618,.205,.226),
  Vector4(-.380,.627,.300,.303),Vector4(-.10,.635,.310,.278),
  Vector4(.167,.676,.292,.272),Vector4(.355,.715,.265,.287),
  Vector4(.49,.800,.212,.244),Vector4(.56,.895,.155,.16),
  Vector4(.61,.943,.004,.006)]
 var n:=32
 for j in range((guide.size()-1)*6+1):
  var raw:float=j/6.
  var k:int=mini(guide.size()-2,floori(raw))
  var v:Vector4=guide[k].cubic_interpolate(guide[k+1],guide[maxi(0,k-1)],guide[mini(guide.size()-1,k+2)],raw-k)
  for i in n:
   var a:float=TAU*i/n
   var side:float=cos(a)
   var up:float=sin(a)
   verts.append(Vector3(maxf(.003,v.z)*side,v.y+maxf(.003,v.w)*up,v.x))
   # The cream bib wraps up towards the chest and down around the tummy.
   var cream_limit:float=-.57+.94*smoothstep(.18,.52,v.x)
   var tone:Color=IVORY.lerp(PALE,.47*smoothstep(-.25,-1.,up)) if up<cream_limit else coat_color(GOLD.lerp(WARM,.26*smoothstep(-.1,1.,up)))
   colors.append(tone)
   if j>0:
    var q:int=verts.size()-1
    var m:int=q+1 if i<n-1 else q-(n-1)
    tri(q-n,q,m);tri(q-n,m,m-n)
 # A three-pronged white chest ruff, with tapered soft tufts integrated at
 # the neck, matching the side profile of the source sprite.
 for s in [-1,0,1]:
  var x:float=s*.102
  var start:int=verts.size()
  sweep([Vector4(x,.846,.467,.070),Vector4(x*1.21,.741,.55,.101),
   Vector4(x*1.14,.580+abs(s)*.043,.577,.069),
   Vector4(x*1.09,.444+abs(s)*.075,.566,.003)],"fff0dc")
  for i in range(start,verts.size()):
   colors[i]=IVORY.lerp(PALE,.36*smoothstep(.73,.48,verts[i].y))
 finish(root,"Torso")

func leg_sculpt(root:Node3D,s:int,j:int):
 var x:float=.191*s
 var z:float=.304 if j>0 else -.357
 var fore:bool=j>0
 var start:=verts.size()
 # Plump paws with a gentle hind-leg curve and smoothly tapering ankle,
 # staying anatomically connected throughout the three-bone trot.
 sweep([Vector4(x,.737,z,.055),Vector4(x,.568,z,.127 if fore else .161),
  Vector4(x,.392,z+.023 if fore else z+.10,.101),
  Vector4(x,.210,z-.013 if fore else z-.05,.093),
  Vector4(x,.114,z+.050,.104)],"ffdba8")
 ball(Vector3(x,.097,z+.085),Vector3(.122,.097,.145),"fff0dc",24)
 for i in range(start,verts.size()):
  var y:float=verts[i].y
  if y<.27:
   colors[i]=LILAC.lerp(IVORY,smoothstep(.01,.24,y))
  else:
   colors[i]=coat_color(GOLD.lerp(IVORY,1.-smoothstep(.27,.47,y)))
 # Source sprite's tiny violet toe divisions, only enough to read as paws.
 for side in [-1,1]:
  rod(Vector3(x+.035*side,.043,z+.211),Vector3(x+.039*side,.100,z+.229),.007,"9e72b8",.007,10)
 finish(root,"Paw%d_%d"%[s,j],Vector3(x,.56,z),true)

func ear_sculpt(side:int):
 var basis:Basis=Basis(Vector3.UP,.25*side)*Basis(Vector3.BACK,-.43*side)
 var origin:=Vector3(.277*side,.166,-.049)
 var first:=verts.size()
 rings(origin,[
  Vector3(.242,0.,.157),Vector3(.238,.120,.148),Vector3(.197,.270,.124),
  Vector3(.143,.425,.092),Vector3(.085,.557,.055),
  Vector3(.039,.615,.027),Vector3(.012,.642,.012),Vector3(.001,.646,.001)],"ffdba8",28,basis)
 for i in range(first,verts.size()):
  var tip:float=smoothstep(.41,.83,verts[i].y)
  colors[i]=coat_color(GOLD.lerp(Color("f1b6ca"),tip*.83))
 # Tapered violet inner fur patch follows the curvature instead of
 # protruding as a second ear, with a small scalloped cream tuft at the base.
 var rows:=[Vector4(.045,.241,.155,.137),Vector4(.135,.234,.146,.179),
  Vector4(.26,.199,.126,.143),Vector4(.41,.148,.096,.100),
  Vector4(.54,.093,.063,.050),Vector4(.608,.044,.032,.006)]
 var m:=17
 for j in rows.size():
  var row:Vector4=rows[j]
  for i in m:
   var x:float=lerpf(-row.w,row.w,i/float(m-1))
   var z:float=row.z*sqrt(maxf(.02,1.-pow(x/row.y,2.)))+.008
   verts.append(origin+basis*Vector3(x,row.x,z))
   var c:=Color("a584c6").lerp(Color("d8b8e4"),j/float(rows.size()-1))
   colors.append(c)
   if i*j:
    var k:=verts.size()-1
    tri(k,k-m,k-1);tri(k-1,k-m,k-m-1)
 for j in 2:
  var p:Vector3=origin+basis*Vector3(-side*.060,.087+.045*j,.154)
  ball(p,Vector3(.065,.049,.032),IVORY,16,basis)

func cheek_tufts(side:int):
 # The source character has wide white cheeks with two distinct, soft
 # pointed wisps, rather than a completely smooth spherical face.
 for j in 2:
  var p:=Vector3(.338*side,-.105-.092*j,.048)
  var start:=verts.size()
  sweep([Vector4(p.x,p.y,p.z,.084),
   Vector4((.412-.023*j)*side,p.y-.031,p.z+.011,.086),
   Vector4((.490-.031*j)*side,p.y-.010,p.z-.065,.050),
   Vector4((.545-.054*j)*side,p.y+.006,p.z-.155,.002)],"fff0dc",Vector3.BACK)
  for i in range(start,verts.size()):
   colors[i]=IVORY.lerp(PALE,.25*j)

func fringe_sculpt():
 # The signature tousled forelock curls to one side with two tapered,
 # closed-volume layers. No flat billboard hair.
 var start:=verts.size()
 sweep([Vector4(-.174,.249,.255,.063),Vector4(-.116,.332,.262,.074),
  Vector4(.014,.391,.261,.074),Vector4(.145,.368,.289,.063),
  Vector4(.226,.328,.315,.036),Vector4(.242,.285,.333,.002)],"ffdba8",Vector3.BACK)
 for i in range(start,verts.size()):
  colors[i]=coat_color(GOLD.lerp(IVORY,.71*smoothstep(.20,.45,verts[i].y)))

func tail_sample(guide:Array,t:float)->Vector4:
 var k:int=mini(6,int(clampf(t,0.,7.)))
 return guide[k].cubic_interpolate(guide[k+1],guide[maxi(0,k-1)],guide[mini(7,k+2)],clampf(t,0.,7.)-k)

func tail_sculpt(root:Node3D):
 # A distinctive fluffy lilac-to-pink curled brush, kept below the ear
 # silhouette. Cream tip has the illustrated character's soft three tufts.
 var guide=[Vector4(0.,0.,0.,.063),Vector4(.004,.012,-.19,.166),
  Vector4(.012,.078,-.37,.282),Vector4(.029,.232,-.56,.344),
  Vector4(.055,.414,-.69,.359),Vector4(.061,.563,-.82,.294),
  Vector4(.038,.590,-.981,.158),Vector4(.004,.490,-1.088,.002)]
 var n:=32
 for band in 2:
  for j in n+1:
   var a:float=TAU*j/n
   var split:float=4.26+.52*pow(absf(sin(a*3.)),.70)
   for i in 33:
    var t:float=lerpf(0.,split,i/32.) if band==0 else lerpf(split,7.,i/32.)
    var v:Vector4=tail_sample(guide,t)
    var d:Vector4=tail_sample(guide,t+.035)-tail_sample(guide,t-.035)
    var tangent:=Vector3(d.x,d.y,d.z).normalized()
    var u:Vector3=tangent.cross(Vector3.RIGHT).normalized()
    var w:Vector3=u.cross(tangent)
    verts.append(Vector3(v.x,v.y,v.z)+(w*cos(a)+u*sin(a))*maxf(.001,v.w))
    var gradient:float=.08+smoothstep(.2,4.7,t)*.58+.33*smoothstep(-.80,.90,sin(a))
    colors.append(IVORY if band==1 else coat_color(Color("bb86d0").lerp(Color("f1afd4"),gradient)))
    if i*j:
     var k:=verts.size()-1
     tri(k,k-1,k-33);tri(k-1,k-34,k-33)
 finish(root,"Tail",Vector3(0,.503,-.562))

func fox(root):
 torso_sculpt(root)
 for s in [-1,1]:
  for j in [-1,1]:leg_sculpt(root,s,j)
 face_band(true,cream)
 face_band(false,coat)
 for side in [-1,1]:
  cheek_tufts(side)
  ear_sculpt(side)
 fringe_sculpt()
 var head=finish(root,"Head",Vector3(0,1.082,.438))
 create_face(head,0)
 tail_sculpt(root)
