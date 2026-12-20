extends "res://garden.gd"
var coat="ffd59a"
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
 return -.379+.054*exp(-pow((absf(t)-1.44)*2.5,2.))+.158*exp(-t*t*8.)-.18*smoothstep(1.48,2.5,absf(t))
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
 var y=-.235+.036*pow(x/.095,2.)
 var t=asin(x/(.494*sqrt(1.-pow(y/.445,2.))))
 return face_point(t,y/.445)+Vector3(0,0,.005)
func fox(root):
 ball(Vector3(0,.52,-.088),Vector3(.265,.265,.587),coat,26)
 ball(Vector3(0,.641,.32),Vector3(.221,.248,.199),cream,22)
 for i in [-1,0,1]:
  rod(Vector3(i*.09,.646,.44),Vector3(i*.142,.391+abs(i)*.072,.492),.094,cream,.001)
 for s in [-1,1]:
  for j in [-1,1]:
   var x=.179*s
   var z=.33*j-.059-s*.031
   var hind=j<0
   sweep([Vector4(x,.66,z,.039),Vector4(x,.493,z,.156 if hind else .105),Vector4(x,.317,z-.092 if hind else z,.092),Vector4(x,.166,z-.033,.075),Vector4(x,.094,z,.084)],coat)
   ball(Vector3(x,.091,z+.044),Vector3(.1,.088,.134),"ffe8e4",16)
   for k in [-1,1]:
    rod(Vector3(x+.031*k,.033,z+.146),Vector3(x+.031*k,.081,z+.176),.005,"9a558e")
 finish(root,"Paws")
 face_band(true,cream)
 face_band(false,coat)
 for s in [-1,1]:
  var b=Basis(Vector3.BACK,-.386*s)
  rings(Vector3(.266*s,.209,-.066),[Vector3(.226,0,.147),Vector3(.217,.163,.15),Vector3(.165,.318,.106),Vector3(.089,.49,.068),Vector3(.032,.572,.024),Vector3(0,.581,0)],coat,22,b)
  rings(Vector3(.273*s,.242,.029),[Vector3(.16,0,.077),Vector3(.157,.16,.081),Vector3(.103,.336,.037),Vector3(.024,.455,.014),Vector3(0,.474,0)],"9867b8",20,b)
  for j in 2:
   ball(Vector3((.328+j*.05)*s,.377-j*.041,.154),Vector3(.062,.04,.026),cream,12)
   var q=Vector3(.302*s,-.184-.058*j,.068)
   rod(q,Vector3((.595-j*.11)*s,-.167-j*.12,.112),.087,cream,.002,14)
  var base=face_point(.46*s,.055)
  var rot=Basis(Vector3.UP,.403*s)
  ball(base+rot*Vector3(0,.009,0),Vector3(.099,.136,.042),grape,24,rot)
  ball(base+rot*Vector3(-.003,-.002,.01),Vector3(.097,.126,.044),"fffdfa",24,rot)
  ball(base+rot*Vector3(.005,.007,.047),Vector3(.056,.09,.019),grape,24,rot)
  ball(base+rot*Vector3(.019,.052,.069),Vector3(.015,.021,.007),"fffafa",12,rot)
  ball(face_point(.49*s,.49),Vector3(.041,.009,.017),"6c385d",14,Basis(Vector3.BACK,s*.26))
 for j in 16:rod(smile_point(-.096+.012*j),smile_point(-.084+.012*j),.009,grape)
 rings(Vector3(0,-.119,.483),[Vector3(.004,-.042,.006),Vector3(.049,-.003,.028),Vector3(.053,.017,.03),Vector3(.037,.028,.023),Vector3(0,.031,0)],grape,16)
 sweep([Vector4(-.154,.342,.185,.082),Vector4(-.046,.479,.203,.072),Vector4(.081,.523,.187,.055),Vector4(.197,.484,.21,.001)],coat,Vector3.BACK)
 finish(root,"Head",Vector3(0,1.063,.469))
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
     tri(k,k-1,k-26)
     tri(k-1,k-27,k-26)
 finish(root,"Tail",Vector3(0,.446,-.447))
func stick(parent):
 rod(Vector3(0,-.17,0),Vector3(.185,.6,.12),.033,"60314f",.046)
 rod(Vector3(.17,.53,.112),Vector3(.208,.68,.13),.054,"ffc453")
 ball(Vector3(.22,.73,.14),Vector3.ONE*.124,"583583",16)
 star(Vector3(.22,.73,.266),.124,"ffdf73")
 return finish(parent,"Wand")
func legs(parent,parts):
 for side in ["L","R"]:
  var sign_x=-1 if side=="L" else 1
  var x=.12*sign_x
  var pigment="ffcfb4"
  for key in ["hip","knee"]:
   var len_y=.258 if key=="hip" else .231
   rod(Vector3.ZERO,Vector3(0,-len_y,0),.076 if key=="hip" else .064,pigment,.064 if key=="hip" else .055,14)
   ball(Vector3(0,-len_y,0),Vector3.ONE*.064,pigment,12)
   parts[key+side]=finish(parent,key+side,Vector3(x,.86,0))
