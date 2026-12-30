extends "res://fox/storybook_fox.gd"
## Concept 2: rounded plush meadow fox. All articulated surfaces are sculpted
## anew to this low, plump silhouette; no sprite plane or stock model.
const APRICOT:=Color("ffd3ad")
const BLUSH:=Color("edb3b0")
const SOFT_CREAM:=Color("fff0dc")
const PAW_LAVENDER:=Color("c9a0d4")
const BUTTON:="421532"

func tail_joint_offsets()->Array[Vector3]:
 return [Vector3.ZERO,Vector3(.026,-.024,-.49),Vector3(.025,.10,-.31)]

func tail_weights(v:Vector3)->Vector2:
 return Vector2(smoothstep(.15,.55,-v.z),smoothstep(.48,.92,-v.z))

func face_point(t,h):
 var coslat:float=sqrt(maxf(0.,1.-h*h))
 var cheek:float=.93+.15*exp(-pow((h+.26)*3.4,2.))
 # Wide, soft cheek mass and a small button snout. A tiny rounded front
 # lift is enough: the concept has almost no elongated fox muzzle.
 var x:float=.512*coslat*sin(t)*cheek
 var z:float=.439*coslat*cos(t)+.031*pow(maxf(0.,cos(t)),.65)
 var bump:float=.057*exp(-pow((h+.28)*3.6,2.)-pow(t*1.72,2.))*maxf(0.,cos(t))
 return Vector3(x,h*.429,z+bump)

func mask_line(t):
 # Ivory cheeks nearly meet the eyes, flare over the sides and narrow
 # across the nape, reproducing the broad concept-2 white cheek band.
 return -.19+.20*exp(-pow(t*2.15,2.))+.30*exp(-pow((absf(t)-.97)*1.95,2.))-.37*smoothstep(1.38,2.63,absf(t))

func face_band(low,col):
 var start=verts.size()
 for i in 97:
  var t:float=TAU*(i/96.-.5)
  for j in 27:
   var edge:float=mask_line(t)
   var h:float=lerpf(-1.,edge,j/26.) if low else lerpf(edge,1.,j/26.)
   verts.append(face_point(t,h))
   var tone:Color=SOFT_CREAM.lerp(Color("ecd4db"),.42*smoothstep(-.30,-1.,h)) if low else coat_color(APRICOT.lerp(BLUSH,.25*smoothstep(.12,1.,h)))
   colors.append(tone)
   if i*j:
    var k:=verts.size()-1
    tri(k,k-1,k-27);tri(k-1,k-28,k-27)

func create_face(head:Node3D,variant:int)->Node3D:
 var face:=Node3D.new()
 face.name="Face%d"%variant
 head.add_child(face)
 # The small violet nose and genuine upturned smile sit high enough on
 # the rounded muzzle to remain visible from a real game camera.
 eye_patch(0.,-.071,.091,.058,.027,BUTTON)
 eye_patch(-.024,-.052,.029,.015,.031,"c89caf")
 face_arc(Vector2(0.,-.239),.184,.062,.013,BUTTON,-1.)
 finish(face,"Muzzle",Vector3.ZERO,false,false)
 for stage in 6:
  var f:float=stage*.20
  for s in [-1,1]:
   var t:float=.50*s
   var h:float=lerpf(.178,.135,f)
   var w:float=.163
   var r:float=.212*(1.-f)
   if variant==1:r*=1.08
   if variant==4:r*=1.13
   if variant==5 and s>0:r*=1.08
   # Light cream oval markings behind the eyes, as illustrated in #2,
   # preserve the button-like look without stark white eyeball outlines.
   eye_patch(t,h+.07,.225,.282,.008,"fff0dc")
   if variant==3 or stage==5:
    face_arc(Vector2(t,.135),.149,.068,.0105,BUTTON,-1.)
    continue
   eye_patch(t-.009*s,h,w,r,.018,BUTTON)
   eye_patch(t-.009*s,h-r*.34,w*.70,r*.40,.022,"71425e")
   eye_patch(t-.009*s,h+.014*(1.-f),w*.84,r*.83,.024,BUTTON)
   if stage<4:
    eye_patch(t-.037,h+r*.36,.035,r*.20,.030,"fff9f5")
    eye_patch(t+.031,h-r*.26,.017,r*.085,.031,"edc7d9")
  finish(face,"Gaze%d"%stage,Vector3.ZERO,false,false).visible=stage==0
 return face

func torso_sculpt(root:Node3D):
 # Squat toy-like proportions but genuine quadruped anatomy: round
 # ribcage / hips, short neck, broad chest; belly sits above the paws.
 var guide:Array[Vector4]=[
  Vector4(-.584,.441,.006,.008),Vector4(-.49,.460,.238,.243),
  Vector4(-.29,.485,.337,.314),Vector4(-.09,.490,.347,.319),
  Vector4(.118,.495,.338,.287),Vector4(.291,.520,.302,.275),
  Vector4(.405,.634,.246,.259),Vector4(.486,.769,.178,.184),
  Vector4(.545,.859,.006,.006)]
 var n:=34
 for j in range((guide.size()-1)*6+1):
  var raw:float=j/6.
  var k:int=mini(guide.size()-2,floori(raw))
  var v:Vector4=guide[k].cubic_interpolate(guide[k+1],guide[maxi(0,k-1)],guide[mini(guide.size()-1,k+2)],raw-k)
  for i in n:
   var a:float=TAU*i/n
   var up:float=sin(a)
   verts.append(Vector3(maxf(.003,v.z)*cos(a),v.y+maxf(.003,v.w)*up,v.x))
   var cream_limit:float=-.54+.98*smoothstep(.11,.50,v.x)
   var c:Color=SOFT_CREAM.lerp(Color("ead2da"),.55*smoothstep(-.2,-1.,up)) if up<cream_limit else coat_color(APRICOT.lerp(BLUSH,.32*smoothstep(-.15,1.,up)))
   colors.append(c)
   if j>0:
    var q:int=verts.size()-1
    var m:int=q+1 if i<n-1 else q-(n-1)
    tri(q-n,q,m);tri(q-n,m,m-n)
 # Rounded white bib with a gentle central taper and two plush lobes.
 for side in [-1,1]:
  var x:float=.136*side
  var start:=verts.size()
  sweep([Vector4(x,.835,.424,.078),Vector4(x,.714,.491,.132),
   Vector4(x*.90,.557,.530,.110),Vector4(x*.63,.425,.525,.058),
   Vector4(x*.51,.398,.520,.027),Vector4(x*.43,.388,.514,.003)],"fff0dc",Vector3.BACK)
  for i in range(start,verts.size()):
   colors[i]=SOFT_CREAM.lerp(Color("ead1df"),.48*smoothstep(.68,.35,verts[i].y))
 var start:=verts.size()
 sweep([Vector4(0.,.816,.486,.094),Vector4(0.,.619,.550,.121),
  Vector4(0.,.429,.548,.079),Vector4(0.,.369,.540,.035),Vector4(0.,.357,.536,.003)],"fff0dc",Vector3.BACK)
 for i in range(start,verts.size()):
  colors[i]=SOFT_CREAM.lerp(Color("ead1df"),.48*smoothstep(.63,.31,verts[i].y))
 finish(root,"Torso")

func leg_sculpt(root:Node3D,s:int,j:int):
 var x:float=.207*s
 var z:float=.255 if j>0 else -.310
 var fore:bool=j>0
 var start:=verts.size()
 # Broad upper thigh and very short, pudding-soft paws. The three
 # articulated joint positions remain inside real curved limb volume.
 sweep([Vector4(x,.565,z,.051),Vector4(x,.453,z,.148 if fore else .185),
  Vector4(x,.297,z+.016 if fore else z+.046,.124),
  Vector4(x,.171,z-.014 if fore else z-.021,.112),
  Vector4(x,.104,z+.041,.132)],"ffd3ad")
 ball(Vector3(x,.097,z+.075),Vector3(.140,.097,.150),"fff0dc",26)
 for i in range(start,verts.size()):
  var y:float=verts[i].y
  if y<.275:colors[i]=PAW_LAVENDER.lerp(SOFT_CREAM,smoothstep(.007,.255,y))
  else:colors[i]=coat_color(APRICOT.lerp(SOFT_CREAM,1.-smoothstep(.275,.45,y)))
 for side in [-1,1]:
  rod(Vector3(x+.043*side,.037,z+.208),Vector3(x+.047*side,.090,z+.223),.007,"9d70b4",.007,10)
 finish(root,"Paw%d_%d"%[s,j],Vector3(x,.443,z),true)

func ear_sculpt(side:int):
 # Broad oval-triangle, roughly three quarters as tall as the previous
 # storybook ears. Extra side thickness prevents thin spikes in profile.
 var basis:Basis=Basis(Vector3.UP,.27*side)*Basis(Vector3.BACK,-.50*side)
 var origin:=Vector3(.305*side,.205,-.054)
 var start:=verts.size()
 rings(origin,[
  Vector3(.250,0.,.174),Vector3(.248,.104,.172),Vector3(.224,.211,.157),
  Vector3(.186,.312,.127),Vector3(.137,.395,.092),
  Vector3(.088,.457,.060),Vector3(.048,.489,.034),Vector3(.015,.506,.012),Vector3(.002,.510,.002)],"ffd3ad",32,basis)
 for i in range(start,verts.size()):
  colors[i]=coat_color(APRICOT.lerp(Color("efaec5"),smoothstep(.37,.73,verts[i].y)*.78))
 var rows:=[Vector4(.048,.249,.174,.160),Vector4(.115,.247,.171,.196),
  Vector4(.21,.224,.157,.170),Vector4(.31,.187,.128,.136),
  Vector4(.395,.137,.092,.093),Vector4(.453,.091,.063,.050),Vector4(.487,.050,.035,.008)]
 var m:=19
 for j in rows.size():
  var row:Vector4=rows[j]
  for i in m:
   var x:float=lerpf(-row.w,row.w,i/float(m-1))
   var z:float=row.z*sqrt(maxf(.02,1.-pow(x/row.y,2.)))+.012
   verts.append(origin+basis*Vector3(x,row.x,z))
   colors.append(Color("ad80c5").lerp(Color("d9b3dc"),j/float(rows.size()-1)))
   if i*j:
    var k:=verts.size()-1
    tri(k,k-m,k-1);tri(k-1,k-m,k-m-1)
 # Two cream round tufts in the inner base, matching the illustrated ears.
 for j in 2:
  var p:Vector3=origin+basis*Vector3(-side*.087,.090+.065*j,.170)
  ball(p,Vector3(.075,.054,.037),SOFT_CREAM,20,basis)

func cheek_tufts(side:int):
 # Flattened, broad white swept cheeks. They are intentionally rounder
 # and less pointed than the longer swept ruff of concept no. 4.
 for j in 2:
  var p:=Vector3(.374*side,-.068-.083*j,.073)
  var start:=verts.size()
  sweep([Vector4(p.x,p.y,p.z,.110),
   Vector4((.453-.025*j)*side,p.y-.024,p.z-.012,.108),
   Vector4((.542-.04*j)*side,p.y-.032,p.z-.066,.071),
   Vector4((.621-.078*j)*side,p.y-.018,p.z-.115,.004)],"fff0dc",Vector3.BACK)
  for i in range(start,verts.size()):colors[i]=SOFT_CREAM.lerp(Color("f0d7dc"),.24*j)

func tail_sculpt(root:Node3D):
 # Low curled brush trails on the ground behind the compact body; its
 # cream upper cap and pink-lilac lower gradient mirror the concept.
 var guide=[Vector4(0.,0.,0.,.069),Vector4(.005,-.025,-.172,.168),
  Vector4(.017,-.028,-.346,.264),Vector4(.035,.005,-.537,.315),
  Vector4(.056,.065,-.692,.335),Vector4(.060,.121,-.822,.273),
  Vector4(.043,.127,-.951,.151),Vector4(.014,.047,-1.046,.003)]
 var n:=36
 for band in 2:
  for j in n+1:
   var a:float=TAU*j/n
   var split:float=4.07+.39*pow(absf(sin(a*3.)),.75)
   for i in 35:
    var t:float=lerpf(0.,split,i/34.) if band==0 else lerpf(split,7.,i/34.)
    var v:Vector4=tail_sample(guide,t)
    var d:Vector4=tail_sample(guide,t+.035)-tail_sample(guide,t-.035)
    var tangent:=Vector3(d.x,d.y,d.z).normalized()
    var u:Vector3=tangent.cross(Vector3.RIGHT).normalized()
    var w:Vector3=u.cross(tangent)
    verts.append(Vector3(v.x,v.y,v.z)+(w*cos(a)+u*sin(a))*maxf(.001,v.w))
    var gradient:float=.07+.61*smoothstep(.10,4.4,t)+.30*smoothstep(-.9,.8,sin(a))
    colors.append(SOFT_CREAM if band==1 else coat_color(Color("b284ca").lerp(Color("f1abd4"),gradient)))
    if i*j:
     var k:=verts.size()-1
     tri(k,k-1,k-35);tri(k-1,k-36,k-35)
 finish(root,"Tail",Vector3(0,.314,-.487))

func fox(root):
 torso_sculpt(root)
 for s in [-1,1]:
  for j in [-1,1]:leg_sculpt(root,s,j)
 face_band(true,cream)
 face_band(false,coat)
 for side in [-1,1]:
  cheek_tufts(side)
  ear_sculpt(side)
 # No protruding forelock: concept two's round, clean forehead is its
 # distinguishing shape. Concept four can retain its separate fringe.
 var head=finish(root,"Head",Vector3(0,1.035,.407))
 create_face(head,0)
 tail_sculpt(root)
