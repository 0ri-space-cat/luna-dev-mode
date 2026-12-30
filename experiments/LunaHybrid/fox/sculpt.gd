# Preserved original Astra fox sculpt from 6ec9112, actors.gd.
# Body/leg group split enables articulation without resculpting the character.
extends "res://fox/forms.gd"
var coat="ffdba8"
var cream="fff0dc"
var grape="371337"

# Smooth distinct profiles for legs, chest, sweeping tail and tall ears.
func sweep(rows,col,axis=Vector3.RIGHT):
 var first=verts.size()
 var points=[]
 for i in rows.size()-1:
  var r0=rows[maxi(i-1,0)]
  var r1=rows[i]
  var r2=rows[i+1]
  var r3=rows[mini(i+2,rows.size()-1)]
  for j in 5:points.append(r1.cubic_interpolate(r2,r0,r3,j*.2))
 points.append(rows[-1])
 var n=24
 for j in points.size():
  var row=points[j]
  var p=Vector3(row.x,row.y,row.z)
  var d=points[mini(j+1,points.size()-1)]-points[maxi(j-1,0)]
  var t=Vector3(d.x,d.y,d.z).normalized()
  var u=t.cross(axis).normalized()
  var v=u.cross(t)
  for k in n:
   var a=k*TAU/n
   verts.append(p+(v*cos(a)+u*sin(a))*maxf(.001,row.w))
   colors.append(Color(col))
   if j>0:
    var i=first+j*n+k
    var m=first+j*n+(k+1)%n
    tri(i-n,i,m)
    tri(i-n,m,m-n)

func face_point(t,h):
 var coslat=sqrt(maxf(0.,1.-h*h))
 var x=.494*coslat*sin(t)
 var z=.412*coslat*cos(t)
 var lift=exp(-pow((h+.29)*4.1,2.)-pow(x*5.,2.))*maxf(0.,cos(t))
 return Vector3(x,h*.445,z+.089*lift)
func mask_line(t):
 return -.409+.054*exp(-pow((absf(t)-1.44)*2.5,2.))+.188*exp(-t*t*8.)-.18*smoothstep(1.48,2.5,absf(t))
func face_band(low,col):
 var start=verts.size()
 for i in 81:
  var t=TAU*(i/80.-.5)
  for j in 21:
   var m=mask_line(t)
   var h=lerpf(-1.,m,j*.05) if low else lerpf(m,1.,j*.05)
   verts.append(face_point(t,h))
   colors.append(Color(col))
   if i*j:
    var v=start+i*21+j
    tri(v,v-1,v-21)
    tri(v-1,v-22,v-21)
func smile_point(x):
 var y=-.227+.035*pow(x/.095,2.)
 var t=asin(x/(.494*sqrt(1.-pow(y/.445,2.))))
 return face_point(t,y/.445)+Vector3(0,0,.005)
# Curved eye patches follow the muzzle even in profile.
func eye_patch(t,h,w,r,depth,col,bend=0.):
 for j in 8:
  for i in 37:
   var a=TAU*i/36.
   var x=cos(a)*j/7.
   var b=t+x*w
   var y=h+sin(a)*r*j/7.+bend*(1.-x*x)
   verts.append(face_point(b,y)+Vector3(sin(b),0,cos(b))*depth)
   colors.append(Color(col))
   if i*j:
    var k=verts.size()-1
    tri(k,k-1,k-37)
    tri(k-1,k-38,k-37)

func expression(head,stage):
 var f=stage*.2
 for side in [-1,1]:
  var t=.472*side
  var h=.054-.15*f
  var r=.304*(1.-f)
  eye_patch(t,h+.025,.239-.043*f,r+.025,.006,grape,.097*f)
  if stage<5:
   eye_patch(t,h-.017,.221-.039*f,r,.012,"fff9f3",.097*f)
   var iris=t-.069
   eye_patch(iris,h-.012,.145-.03*f,r*.84,.018,"401439",.097*f)
   eye_patch(iris+.036,h+r*.396,.039,r*.179,.024,"fffaff",.097*f)
  eye_patch(t+.014*side,-.281,.097,.028,.006,"ffb493")
 finish(head,"Gaze"+str(stage), Vector3.ZERO, false, false).visible=stage==0

# Six gaze banks per selectable personality. Original Astra face retained as 0.
# Every feature follows the real curved head, not a billboard.
func face_surface(t:float,h:float,depth:float=.012)->Vector3:
 return face_point(t,h)+Vector3(sin(t),0,cos(t))*depth

func face_stroke(path:Array[Vector2],radius:float,color:String,offset:=.014):
 for i in range(path.size()-1):
  rod(face_surface(path[i].x,path[i].y,offset),face_surface(path[i+1].x,path[i+1].y,offset),radius,color,radius,10)

func face_arc(center:Vector2,width:float,height:float,radius:float,color:String,bend:float=1.):
 var path:Array[Vector2]=[]
 for j in 19:
  var x:float=lerpf(-1.,1.,j/18.)
  path.append(center+Vector2(x*width,bend*height*(1.-x*x)))
 face_stroke(path,radius,color,.018)

func create_face(head:Node3D,variant:int)->Node3D:
 var face:=Node3D.new()
 face.name="Face%d"%variant
 head.add_child(face)
 if variant==0:
  for j in 16:rod(smile_point(-.096+.012*j),smile_point(-.084+.012*j),.011,grape)
  rings(Vector3(0,-.119,.483),[Vector3(.004,-.042,.006),Vector3(.049,-.003,.028),Vector3(.053,.017,.03),Vector3(.037,.028,.023),Vector3(0,.031,0)],grape,16)
  finish(face,"Muzzle")
  for i in 6:expression(face,i)
  return face
 var eye_width:float=[.247,.248,.273,.227,.270][variant-1]
 var eye_radius:float=[.329,.310,.185,.365,.309][variant-1]
 var eye_t:float=[.447,.466,.481,.434,.467][variant-1]
 var eye_h:float=[.176,.168,.132,.206,.168][variant-1]
 var iris_fraction:float=[.81,.94,.86,.72,.88][variant-1]
 var pupil_color:String=["41243e","4c2b45","59364d","4f3455","57304d"][variant-1]
 # The nose is small with a soft highlight, no overhanging muzzle slab.
 eye_patch(0.,-.183,.106,.067,.027,"4c2845")
 eye_patch(-.024,-.161,.036,.018,.032,"bd8ca7")
 # Cheeks spaced under the eyes, without eyebrows slanting into a frown.
 for side in [-1,1]:
  eye_patch(side*(eye_t+.105),-.175,.123,.055,.020,"f7b59d")
  if variant==5:
   for j in 3:
    eye_patch(side*(eye_t+.06+.072*j),-.168+.012*j,.023,.023,.020,"b47872")
 if variant in [1,2,5]:
  # Soft little catlike double smile. Each outer corner curls UP.
  for side in [-1,1]:
   var points:Array[Vector2]=[]
   for j in 17:
    var x:float=j/16.
    points.append(Vector2(side*x*.205,-.311-.053*sin(PI*x)+.025*x))
   face_stroke(points,.008 if variant==2 else .010,"583248",.023)
  face_stroke([Vector2(0.,-.242),Vector2(0.,-.311)],.006,"583248",.023)
 elif variant==3:
  # Mouth curls in a small contented smile, not a frown.
  face_arc(Vector2(0.,-.309),.195,.065,.010,"583248",-1.)
 else:
  # Little open, interested mouth, soft lower tongue.
  eye_patch(0.,-.329,.153,.083,.026,"583248")
  eye_patch(0.,-.36,.09,.028,.032,"e497a2")
 finish(face,"Muzzle",Vector3.ZERO,false,false)
 for stage in 6:
  var f:float=stage*.20
  for side in [-1,1]:
   var t:float=eye_t*side
   var h:float=lerpf(eye_h,.132,f) if variant==2 else eye_h-.115*f
   var w:float=eye_width*(1.-.065*f)
   var r:float=eye_radius*(1.-f)
   if variant==5 and side>0:r*=1.13
   if variant==5 and side<0:h+=.045
   if variant==3:
    # Cheerful crescent eyes, visibly happy on the gameplay camera; the
    # arc relaxes a little through the same lid frames.
    face_arc(Vector2(t,h+.015),w*.88,.119-.032*f,.012,"4c2b45",1.)
    continue
   if stage==5:
    if variant==2:
     # The approved #3 joyful eye contour, exactly as sculpted in its
     # open-neutral expression. Only the eyes change; muzzle stays #2.
     face_arc(Vector2(.481*side,.147),.273*.88,.119,.012,"4c2b45",1.)
    else:
     face_arc(Vector2(t,h),w*.82,.075,.009,"4c2b45",1.)
    continue
   # Light rim and symmetric iris direction remove the old startled side-eye.
   eye_patch(t,h,w,r+.016,.010,pupil_color)
   if variant==2:
    # Rounded plum eyes with a pale gradient at their lower edge.
    eye_patch(t,h-.028*(1.-f),w*.90,r*.88,.018,"744861")
    eye_patch(t,h+.035*(1.-f),w*.84,r*.83,.025,pupil_color)
   else:
    eye_patch(t,h-.011,w*.90,r*.90,.017,"fff8eb")
    var iris_t:float=t-.013*side
    var iris_h:float=h+.009
    eye_patch(iris_t,iris_h,w*iris_fraction,r*.86,.024,pupil_color)
    eye_patch(iris_t,iris_h-.092*(1.-f),w*iris_fraction*.75,r*.46,.029,"885d76")
    eye_patch(iris_t,iris_h+.015,w*iris_fraction*.84,r*.69,.031,pupil_color)
   if stage<4:
    # Consistent window catchlight and a secondary reflection.
    eye_patch(t-.052,h+r*.37,.044-.006*f,r*.17,.037,"fff9f3")
    eye_patch(t+.047,h-r*.26,.025,r*.084,.038,"e8b6d2")
   if variant==5 and side>0 and stage<3:
    face_arc(Vector2(t,.54),w*.53,.045,.006,"ba826c",1.)
   if variant==4 and stage<3:
    # Small relaxed eyebrow, high enough never to appear scowling.
    face_arc(Vector2(t,.62),w*.53,.046,.006,"ba826c",1.)
  finish(face,"Gaze%d"%stage,Vector3.ZERO,false,false).visible=stage==0
 return face

func fox(root):
 ball(Vector3(0,.52,-.088),Vector3(.265,.265,.587),coat,26)
 ball(Vector3(0,.641,.32),Vector3(.221,.248,.199),cream,22)
 for i in [-1,0,1]:
  rod(Vector3(i*.09,.646,.44),Vector3(i*.142,.391+abs(i)*.072,.492),.094,cream,.001)
 finish(root,"Torso")
 for s in [-1,1]:
  for j in [-1,1]:
   var x=.179*s
   var z=.33*j-.059-s*.031
   var hind=j<0
   sweep([Vector4(x,.66,z,.039),Vector4(x,.493,z,.156 if hind else .105),Vector4(x,.317,z-.092 if hind else z,.092),Vector4(x,.166,z-.033,.075),Vector4(x,.094,z,.084)],coat)
   ball(Vector3(x,.091,z+.044),Vector3(.1,.088,.134),"ffe8e4",16)
   for k in [-1,1]:
    rod(Vector3(x+.031*k,.033,z+.146),Vector3(x+.031*k,.081,z+.176),.005,"9a558e")
   finish(root, "Paw%d_%d"%[s,j], Vector3(x,.52,z), true)
 face_band(true,cream)
 face_band(false,coat)
 for s in [-1,1]:
  var b=Basis(Vector3.BACK,-.386*s)
  rings(Vector3(.266*s,.209,-.066),[Vector3(.226,0,.147),Vector3(.217,.163,.15),Vector3(.165,.318,.106),Vector3(.089,.49,.068),Vector3(.032,.572,.024),Vector3(0,.581,0)],coat,22,b)
  rings(Vector3(.273*s,.242,.029),[Vector3(.16,0,.077),Vector3(.157,.16,.081),Vector3(.103,.336,.037),Vector3(.024,.455,.014),Vector3(0,.474,0)],"9867b8",20,b)
  for j in 2:
   ball(Vector3((.328+j*.05)*s,.377-j*.041,.154),Vector3(.062,.04,.026),cream,12)
   var q=Vector3(.302*s,-.184-.058*j,.068)
   sweep([Vector4(q.x,q.y,q.z,.074),Vector4((.391-j*.068)*s,-.204-j*.092,.085,.076),Vector4((.487-j*.094)*s,-.202-j*.109,.099,.042),Vector4((.546-j*.104)*s,-.168-j*.119,.112,.006)],cream,Vector3.BACK)
 sweep([Vector4(-.154,.342,.185,.082),Vector4(-.046,.479,.203,.072),Vector4(.081,.523,.187,.055),Vector4(.197,.484,.21,.001)],coat,Vector3.BACK)
 var head=finish(root,"Head",Vector3(0,1.063,.469))
 create_face(head,0)
 # One curling brush-shaped plume. The colour boundary follows three tufts.
 var guide=[Vector4(0.,0.,0.,.04),Vector4(.07,.061,-.225,.17),Vector4(.16,.18,-.494,.321),Vector4(.192,.406,-.703,.424),Vector4(.219,.702,-.79,.499),Vector4(.25,.98,-.946,.362),Vector4(.24,1.038,-1.21,.175),Vector4(.19,.92,-1.446,.001)]
 for layer in 2:

  for j in 35:
   var a=TAU*j/34.
   var split=4.48+.38*pow(absf(sin(a*3.)),.75)
   for i in 26:
    var t=lerpf(0.,split,i/25.) if not layer else lerpf(split,7.,i/25.)
    var q=mini(6,int(t))
    var v=guide[q].cubic_interpolate(guide[q+1],guide[maxi(0,q-1)],guide[mini(7,q+2)],t-q)
    var tilt=smoothstep(.6,6.94,t)*1.61-.85+smoothstep(4.5,7.,t)*1.09
    var u=Vector3(cos(a),sin(a)*sin(tilt),sin(a)*cos(tilt))
    verts.append(Vector3(v.x,v.y,v.z)+u*v.w)
    var color=Color("efa6e3").lerp(Color("ac63c3"),1.-smoothstep(.3,4.7,t))
    colors.append(Color(cream) if layer else color)
    if i*j:
     var k=verts.size()-1
     tri(k,k-26,k-1)
     tri(k-1,k-26,k-27)
 finish(root,"Tail",Vector3(0,.446,-.447))
