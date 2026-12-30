extends "res://fox/storybook_fox.gd"
## Concept 4: a compact, long-furred meadow fox. All forms are curved
## volumetric surfaces integrated into the animated head, legs and tail.

func face_point(t,h):
 var coslat:float=sqrt(maxf(0.,1.-h*h))
 var cheek:float=.98+.31*exp(-pow((h+.26)*3.9,2.))
 var x:float=.465*coslat*sin(t)*cheek
 var z:float=.369*coslat*cos(t)+.032*pow(maxf(0.,cos(t)),.65)
 var nose:float=.147*exp(-pow((h+.23)*4.,2.)-pow(t*1.9,2.))*maxf(0.,cos(t))
 return Vector3(x,h*.405,z+nose)

func mask_line(t):
 return -.195+.12*exp(-pow(t*2.7,2.))+.18*exp(-pow((absf(t)-1.04)*2.,2.))-.30*smoothstep(1.40,2.70,absf(t))

func cheek_tufts(side:int):
 # Petal-like cheeks taper backwards. The lower tuft is less prominent
 # than the upper one, preserving a readable silhouette in profile.
 for j in 2:
  var y:float=-.115-.106*j
  var start:=verts.size()
  sweep([Vector4(.360*side,y,-.014,.121),
   Vector4(.455*side,y-.027,.013,.149-.014*j),
   Vector4((.557-.029*j)*side,y-.019,-.041,.123-.013*j),
   Vector4((.637-.044*j)*side,y+.013,-.118,.071),
   Vector4((.674-.051*j)*side,y+.025,-.18,.003)],"fff0dc",Vector3.BACK)
  for i in range(start,verts.size()):
   colors[i]=IVORY.lerp(PALE,.20*j+.14*smoothstep(0.,-.25,verts[i].y))

func ear_sculpt(side:int):
 # Rounded triangular ears, softly spread rather than upright fennec ears.
 var start:=verts.size()
 super.ear_sculpt(side)
 var pivot:=Vector3(.277*side,.166,-.049)
 for i in range(start,verts.size()):
  var v:Vector3=verts[i]-pivot
  verts[i]=pivot+Vector3(v.x*1.06,v.y*.88,v.z*.93)
  if colors[i].a<.99:
   var tip:float=smoothstep(.35,.68,verts[i].y)
   colors[i]=coat_color(GOLD.lerp(Color("e5addc"),tip*.76))

func create_face(head:Node3D,variant:int)->Node3D:
 var face:=Node3D.new()
 face.name="Face%d"%variant
 head.add_child(face)
 eye_patch(0.,-.160,.092,.060,.019,PLUM)
 eye_patch(-.025,-.143,.031,.017,.024,"b486ad")
 face_arc(Vector2(0.,-.303),.174,.062,.010,PLUM,-1.)
 for side in [-1,1]:
  eye_patch(side*.76,-.257,.106,.043,.012,"f6c1ac")
 finish(face,"Muzzle",Vector3.ZERO,false,false)
 for stage in 6:
  var f:float=stage*.20
  for s in [-1,1]:
   var t:float=.497*s
   var h:float=.182-.060*f
   var width:float=.293*(1.-.12*f)
   var radius:float=.338*(1.-f)
   if variant==4:radius*=1.08
   if variant==3 or stage==5:
    face_arc(Vector2(t,h),width*.91,.070,.012,PLUM,1.)
    continue
   eye_patch(t,h,width,radius+.015,.010,PLUM)
   eye_patch(t,h-.017,width*.91,radius*.92,.016,"fff7ec")
   eye_patch(t-.007*s,h+.004,width*.78,radius*.86,.023,"4d2350")
   if stage<4:
    eye_patch(t-.042,h+radius*.38,.040,radius*.23,.030,"fff9f7")
    eye_patch(t+.043,h-radius*.27,.019,radius*.095,.032,"f3cadf")
    var points:Array[Vector2]=[
     Vector2(t+s*.174,h+.12),Vector2(t+s*.22,h+.16),Vector2(t+s*.262,h+.17)]
    face_stroke(points,.009,PLUM,.023)
    eye_patch(t,h+.375,.075,.025,.012,"f0adac")
  finish(face,"Gaze%d"%stage,Vector3.ZERO,false,false).visible=stage==0
 return face

func torso_sculpt(root:Node3D):
 # Lush chest and short back. The mantle uses a scalloped continuous
 # volume instead of stacked balls; downwards tapered locks frame the bib.
 var guide:Array[Vector4]=[
  Vector4(-.655,.565,.003,.004),Vector4(-.56,.579,.225,.245),
  Vector4(-.37,.596,.334,.302),Vector4(-.10,.604,.325,.290),
  Vector4(.128,.642,.317,.291),Vector4(.32,.70,.282,.290),
  Vector4(.478,.79,.217,.240),Vector4(.565,.88,.155,.145),
  Vector4(.595,.933,.004,.004)]
 var n:=40
 for j in range((guide.size()-1)*6+1):
  var raw:float=j/6.
  var k:int=mini(guide.size()-2,floori(raw))
  var v:Vector4=guide[k].cubic_interpolate(guide[k+1],guide[maxi(0,k-1)],guide[mini(guide.size()-1,k+2)],raw-k)
  for i in n:
   var a:float=TAU*i/n
   var up:float=sin(a)
   verts.append(Vector3(maxf(.003,v.z)*cos(a),v.y+maxf(.003,v.w)*up,v.x))
   var cream_limit:float=-.56+.96*smoothstep(.145,.53,v.x)
   var tone:Color=IVORY.lerp(PALE,.45*smoothstep(-.25,-1.,up)) if up<cream_limit else coat_color(GOLD.lerp(WARM,.2*smoothstep(-.1,1.,up)))
   colors.append(tone)
   if j>0:
    var q:int=verts.size()-1
    var m:int=q+1 if i<n-1 else q-(n-1)
    tri(q-n,q,m);tri(q-n,m,m-n)
 # Plush cream collar: broad chest and three deeply rounded lobes.
 # The center pendant ends lower, the two side lobes tuck behind it.
 var start:=verts.size()
 var p:=Vector3(0.,.728,.528)
 rings(p,[Vector3(.001,-.335,.001),Vector3(.092,-.302,.069),
  Vector3(.165,-.233,.134),Vector3(.213,-.148,.188),
  Vector3(.280,-.045,.204),Vector3(.350,.063,.193),
  Vector3(.34,.155,.172),Vector3(.27,.247,.111),
  Vector3(.17,.285,.060),Vector3(.001,.30,.001)],IVORY,40)
 for i in range(start,verts.size()):
  colors[i]=IVORY.lerp(PALE,.43*smoothstep(.72,.37,verts[i].y))
 for side in [-1,1]:
  start=verts.size()
  sweep([Vector4(side*.203,.893,.515,.102),Vector4(side*.257,.818,.588,.155),
   Vector4(side*.296,.731,.630,.151),Vector4(side*.268,.652,.646,.118),
   Vector4(side*.201,.599,.652,.078),Vector4(side*.157,.587,.630,.004)],IVORY,Vector3.BACK)
  for i in range(start,verts.size()):
   colors[i]=IVORY.lerp(PALE,.36*smoothstep(.80,.57,verts[i].y))
 finish(root,"Torso")

func leg_sculpt(root:Node3D,s:int,j:int):
 # Preserve the three-joint leg spacing so trot and contact are stable.
 super.leg_sculpt(root,s,j)

func tail_joint_offsets()->Array[Vector3]:
 return [Vector3.ZERO,Vector3(.02,.27,-.55),Vector3(.02,.40,-.22)]

func tail_weights(v:Vector3)->Vector2:
 return Vector2(smoothstep(.10,.67,-v.z+.26*v.y),smoothstep(.46,1.08,-v.z+.40*v.y))

func tail_sculpt(root:Node3D):
 # Soft upright brush: starts narrow at the rump, curls UP and forward,
 # and ends with a crescent-shaped cream tip like the selected sketch.
 var guide=[Vector4(0.,0.,0.,.063),Vector4(.008,.025,-.185,.151),
  Vector4(.017,.108,-.392,.314),Vector4(.029,.260,-.645,.414),
  Vector4(.051,.484,-.840,.401),Vector4(.062,.715,-.858,.326),
  Vector4(.065,.890,-.780,.201),Vector4(.068,.991,-.520,.001)]
 var n:=48
 for band in 2:
  for j in n+1:
   var a:float=TAU*j/n
   var split:float=4.2+.65*pow(absf(sin(a*2.5+.25)),.8)
   for i in 41:
    var t:float=lerpf(0.,split,i/40.) if band==0 else lerpf(split,7.,i/40.)
    var v:Vector4=tail_sample(guide,t)
    var d:Vector4=tail_sample(guide,t+.035)-tail_sample(guide,t-.035)
    var tangent:=Vector3(d.x,d.y,d.z).normalized()
    var u:Vector3=tangent.cross(Vector3.RIGHT).normalized()
    var w:Vector3=u.cross(tangent)
    var side:float=cos(a)
    var p:=Vector3(v.x,v.y,v.z)+(w*side*1.10+u*sin(a))*maxf(.001,v.w)
    verts.append(p)
    var gradient:float=.13+smoothstep(.1,5.,t)*.58+.22*smoothstep(-.8,.9,sin(a))
    colors.append(IVORY if band==1 else coat_color(Color("ae74c8").lerp(Color("efa7d5"),gradient)))
    if i*j:
     var k:=verts.size()-1
     tri(k,k-1,k-41);tri(k-1,k-42,k-41)
 finish(root,"Tail",Vector3(0,.503,-.562))

func fringe_sculpt():
 # Concept four deliberately leaves the forehead clean between the ears.
 pass
