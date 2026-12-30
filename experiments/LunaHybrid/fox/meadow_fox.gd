extends "res://fox/sculpt.gd"
## Alternative natural quadruped sculpt: rounded fox silhouette, tapered head,
## apricot-peach coat, cream chest and cheek fur, and the same articulated rig.
const PEACH:=Color("f4c4a0")
const CORAL:=Color("dc937e")
const LIGHT:=Color("f9dcb6")
const IVORY:=Color("fff0dc")
const PAW:=Color("987164")
const INK:="4c3041"

# Marker in the alpha channel is a shader mask, not transparency.
func dyed(c:Color)->Color:
 c.a=.80
 return c

func tail_joint_offsets()->Array[Vector3]:
 return [Vector3.ZERO,Vector3(0,-.17,-.51),Vector3(.05,-.03,-.42)]

func tail_weights(v:Vector3)->Vector2:
 return Vector2(smoothstep(.18,.68,-v.z),smoothstep(.60,1.04,-v.z))

func face_point(t,h):
 var coslat:float=sqrt(maxf(0.,1.-h*h))
 var cheek:float=.80+.20*smoothstep(-.75,-.10,h)
 var x:float=.402*coslat*sin(t)*cheek
 var z:float=.341*coslat*cos(t)
 # One continuous tapered skull/muzzle, shaped into the head instead of
 # stacking a nose cylinder on a oversized sphere.
 var snout:float=.228*exp(-pow((h+.26)*3.35,2.)-pow(t*1.72,2.))*maxf(0.,cos(t))
 return Vector3(x,h*.337,z+snout)

func mask_line(t):
 return -.36+.42*exp(-pow(t*1.50,2.))+.42*exp(-pow((absf(t)-1.05)*1.8,2.))-.20*smoothstep(1.7,2.7,absf(t))

func face_band(low,col):
 var start=verts.size()
 for i in 81:
  var t:float=TAU*(i/80.-.5)
  for j in 21:
   var m:float=mask_line(t)
   var h:float=lerpf(-1.,m,j*.05) if low else lerpf(m,1.,j*.05)
   verts.append(face_point(t,h))
   var blend:float=smoothstep(.02,.95,h)*.56+.23*smoothstep(1.0,2.8,absf(t))
   colors.append(IVORY if low else dyed(PEACH.lerp(CORAL,blend)))
   if i*j:
    var v=start+i*21+j
    tri(v,v-1,v-21)
    tri(v-1,v-22,v-21)

func create_face(head:Node3D,variant:int)->Node3D:
 var face:=Node3D.new()
 face.name="Face%d"%variant
 head.add_child(face)
 # Fox's triangular snout, small warm-brown nose and simple friendly mouth
 # lie on the curved surface and are not affected by coat recoloring.
 eye_patch(0.,-.23,.121,.072,.020,INK)
 eye_patch(-.034,-.205,.034,.018,.024,"b68d91")
 for side in [-1,1]:
  var points:Array[Vector2]=[]
  for j in 13:
   var x:float=j/12.
   points.append(Vector2(side*x*.20,-.395-.045*sin(PI*x)+.020*x))
  face_stroke(points,.0065,INK,.018)
  eye_patch(side*.76,-.246,.112,.032,.011,"eeb3a4")
 face_stroke([Vector2(0.,-.292),Vector2(0.,-.395)],.006,INK,.017)
 finish(face,"Muzzle",Vector3.ZERO,false,false)
 for stage in 6:
  var f:float=stage*.20
  for side in [-1,1]:
   var t:float=.685*side
   var h:float=lerpf(.18,.15,f)
   var w:float=.191
   var r:float=.213*(1.-f)
   if variant==1:r*=1.13
   if variant==4:r*=1.26
   if variant==5 and side>0:r*=1.14
   if variant==3 or stage==5:
    face_arc(Vector2(t,.15),.17,.094,.009,INK,1.)
    continue
   # Deliberately small glossy black-plum button eyes; small highlights
   # remain readable at gameplay scale, without stark white eyeballs.
   eye_patch(t,h,w,r+.009,.010,INK)
   eye_patch(t,h-.012*(1.-f),w*.87,r*.84,.016,"65454f")
   eye_patch(t,h+.026*(1.-f),w*.80,r*.72,.020,INK)
   if stage<4:
    eye_patch(t-.037,h+r*.36,.035,r*.21,.028,"fff9ee")
    eye_patch(t+.035,h-r*.24,.017,r*.10,.029,"daa6ab")
  finish(face,"Gaze%d"%stage,Vector3.ZERO,false,false).visible=stage==0
 return face

func body_sculpt(root:Node3D):
 # Cross-sections are longitudinal, so the shoulders, back, belly, chest
 # and short upright neck form one soft sculpted volume without ball seams.
 var guide:Array[Vector4]=[
  Vector4(-.79,.65,.012,.014),Vector4(-.68,.64,.20,.21),
  Vector4(-.46,.63,.286,.28),Vector4(-.16,.65,.285,.27),
  Vector4(.17,.69,.275,.26),Vector4(.42,.70,.255,.29),
  Vector4(.57,.77,.21,.27),Vector4(.70,.84,.15,.19),
  Vector4(.78,.89,.008,.01)]
 var n:=28
 for j in range((guide.size()-1)*6+1):
  var raw:float=j/6.
  var k:int=mini(guide.size()-2,floori(raw))
  var v:Vector4=guide[k].cubic_interpolate(guide[k+1],guide[maxi(0,k-1)],guide[mini(guide.size()-1,k+2)],raw-k)
  for i in n:
   var a:float=TAU*i/n
   var point:=Vector3(maxf(.003,v.z)*1.10*cos(a),v.y+maxf(.003,v.w)*1.09*sin(a),v.x*.84)
   verts.append(point)
   # Warm coral back, creamy lower chest. Protected white patches are
   # defined in vertex data, so remote paint can never bleed into them.
   var cream_limit:float=-.45+.84*smoothstep(.18,.67,v.x)
   var tone:Color=PEACH.lerp(CORAL,smoothstep(-.07,1.,sin(a))*.68)
   colors.append(IVORY if sin(a)<cream_limit else dyed(tone))
   if j>0:
    var q:int=verts.size()-1
    var m:int=q+1 if i<n-1 else q-(n-1)
    tri(q-n,q,m);tri(q-n,m,m-n)
 finish(root,"Torso")

func leg_sculpt(root:Node3D,s:int,j:int):
 var x:float=.198*s
 var z:float=.342 if j>0 else -.391
 var fore:bool=j>0
 var start:=verts.size()
 # Real limb lengths, curved hindquarters, slender ankle and soft paw
 # all skinned together by the inherited three-joint skeleton.
 sweep([Vector4(x,.72,z,.05),
  Vector4(x,.58,z,.115 if fore else .15),
  Vector4(x,.38,z+.015 if fore else z+.10,.081),
  Vector4(x,.21,z-.012 if fore else z-.065,.062),
  Vector4(x,.095,z+.025,.068)],"f4c4a0")
 ball(Vector3(x,.077,z+.066),Vector3(.086,.076,.113),"987164",20)
 for i in range(start,verts.size()):
  var y:float=verts[i].y
  if y<.17:colors[i]=PAW.lerp(PEACH,smoothstep(.10,.19,y))
  else:colors[i]=dyed(PEACH.lerp(CORAL,smoothstep(.35,.68,y)*.28))
 # Two dainty toe separations, subdued and without bright outlines.
 for side in [-1,1]:
  rod(Vector3(x+.028*side,.050,z+.153),Vector3(x+.028*side,.089,z+.170),.0035,"79594f",.0035,8)
 finish(root,"Paw%d_%d"%[s,j],Vector3(x,.56,z),true)

func ear_sculpt(side:int):
 var basis=Basis(Vector3.BACK,-.34*side)
 var first:=verts.size()
 rings(Vector3(.255*side,.147,-.008),[
  Vector3(.173,0.,.12),Vector3(.162,.11,.11),Vector3(.114,.27,.078),
  Vector3(.055,.432,.042),Vector3(.012,.503,.013),Vector3(.001,.510,.001)],"f4c4a0",24,basis)
 for i in range(first,verts.size()):
  colors[i]=dyed(PEACH.lerp(CORAL,smoothstep(.28,.65,verts[i].y)*.58))
 # Inner ear a tapered inset with a small cream tuft. No glossy plastics.
 var ear_root:=Vector3(.255*side,.147,-.008)
 # Inset follows the actual front of the triangular ear at every row.
 # Since it is a shallow surface patch, it cannot float in the side view.
 var rows:=[Vector4(.04,.152,.117,.090),Vector4(.12,.159,.108,.125),
  Vector4(.26,.117,.080,.084),Vector4(.39,.072,.052,.041),Vector4(.46,.036,.027,.005)]
 var m:=13
 var start:=verts.size()
 for j in rows.size():
  var row:Vector4=rows[j]
  for i in m:
   var x:float=lerpf(-row.w,row.w,i/float(m-1))
   var z:float=row.z*sqrt(maxf(.02,1.-pow(x/row.y,2.)))+.008
   verts.append(ear_root+basis*Vector3(x,row.x,z))
   colors.append(Color("bd8886").lerp(Color("e5ad9e"),j/4.))
   if i*j:
    var k:int=verts.size()-1
    tri(k,k-m,k-1);tri(k-1,k-m,k-m-1)
 var tuft:=Vector3(.275*side,.221,.106)
 sweep([Vector4(tuft.x,tuft.y,tuft.z,.036),Vector4(tuft.x+side*.022,tuft.y+.057,tuft.z,.025),Vector4(tuft.x+side*.043,tuft.y+.071,tuft.z,.002)],"fff0dc",Vector3.BACK)

func tail_sample(guide:Array,t:float)->Vector4:
 var k:int=mini(6,int(clampf(t,0.,7.)))
 return guide[k].cubic_interpolate(guide[k+1],guide[maxi(0,k-1)],guide[mini(7,k+2)],clampf(t,0.,7.)-k)

func tail_sculpt(root:Node3D):
 # Long low brush extending behind the fox, with a lightly lifted tip.
 # The three bone offsets follow the actual, non-vertical curve.
 var guide=[Vector4(0.,0.,0.,.065),Vector4(.015,-.06,-.23,.145),
  Vector4(.032,-.135,-.46,.219),Vector4(.055,-.215,-.73,.266),
  Vector4(.08,-.212,-.97,.282),Vector4(.105,-.145,-1.20,.221),
  Vector4(.12,-.055,-1.40,.11),Vector4(.13,.01,-1.52,.001)]
 var n:=28
 for band in 2:
  for j in n+1:
   var a:float=TAU*j/n
   var split:float=4.75+.22*pow(absf(sin(a*3.)),.75)
   for i in 31:
    var t:float=lerpf(0.,split,i/30.) if band==0 else lerpf(split,7.,i/30.)
    var v:Vector4=tail_sample(guide,t)
    var d:Vector4=tail_sample(guide,t+.035)-tail_sample(guide,t-.035)
    var tangent:=Vector3(d.x,d.y,d.z*.80).normalized()
    var u:Vector3=tangent.cross(Vector3.RIGHT).normalized()
    var w:Vector3=u.cross(tangent)
    var point:=Vector3(v.x,v.y,v.z*.80)+(w*cos(a)+u*sin(a))*maxf(.001,v.w*1.14)
    verts.append(point)
    var tone:Color=PEACH.lerp(CORAL,.32+.43*smoothstep(-.05,1.,sin(a)))
    colors.append(IVORY if band==1 else dyed(tone))
    if i*j:
     var k:=verts.size()-1
     tri(k,k-1,k-31);tri(k-1,k-32,k-31)
 finish(root,"Tail",Vector3(0,.691,-.584))

func fox(root):
 body_sculpt(root)
 for s in [-1,1]:
  for j in [-1,1]:leg_sculpt(root,s,j)
 face_band(true,cream)
 face_band(false,coat)
 for side in [-1,1]:ear_sculpt(side)
 var head=finish(root,"Head",Vector3(0,1.016,.525))
 create_face(head,0)
 tail_sculpt(root)
