extends "res://astra/forms.gd"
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
 finish(head,"Gaze"+str(stage)).visible=stage==0

func fox(root):
 ball(Vector3(0,.52,-.088),Vector3(.307,.299,.59),coat,26)
 ball(Vector3(0,.641,.32),Vector3(.257,.278,.208),cream,22)
 for i in [-1,0,1]:
  rod(Vector3(i*.09,.646,.44),Vector3(i*.142,.391+abs(i)*.072,.492),.094,cream,.001)
 finish(root,"Paws")
 for s in [-1,1]:
  for j in [-1,1]:
   var x=.179*s
   var z=.33*j-.059-s*.031
   var hind=j<0
   sweep([Vector4(x,.66,z,.039),Vector4(x,.493,z,.156 if hind else .105),Vector4(x,.317,z-.092 if hind else z,.092),Vector4(x,.166,z-.033,.075),Vector4(x,.094,z,.084)],coat)
   ball(Vector3(x,.091,z+.044),Vector3(.1,.088,.134),"ffe8e4",16)
   for k in [-1,1]:
    rod(Vector3(x+.031*k,.033,z+.146),Vector3(x+.031*k,.081,z+.176),.005,"9a558e")
   finish(root,"Leg"+str(s)+"x"+str(j))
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
 for j in 16:rod(smile_point(-.096+.012*j),smile_point(-.084+.012*j),.011,grape)
 rings(Vector3(0,-.119,.483),[Vector3(.004,-.042,.006),Vector3(.049,-.003,.028),Vector3(.053,.017,.03),Vector3(.037,.028,.023),Vector3(0,.031,0)],grape,16)
 sweep([Vector4(-.154,.342,.185,.082),Vector4(-.046,.479,.203,.072),Vector4(.081,.523,.187,.055),Vector4(.197,.484,.21,.001)],coat,Vector3.BACK)
 var head=finish(root,"Head",Vector3(0,1.063,.469))
 for i in 6:expression(head,i)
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
 var axis=Vector3(.519,.855,0)
 var hub=axis*.559
 rod(-axis*.149,axis*.432,.036,"ce9ae7",.036,24)
 ball(-axis*.149,Vector3.ONE*.036,"ce9ae7",18)
 var band=axis*.403
 rod(band-axis*.022,band+axis*.022,.069,"ff7fb9",.069,24)
 for side in [-1,1]:
  ball(band+Vector3(axis.y,-axis.x,0)*.05*side,Vector3.ONE*.028,"ff7fb9",16)
 # Join paired arcs at the horns of an open crescent.
 var outer=.172
 var offset=.085
 var inner=.139
 var joint=(outer*outer+offset*offset-inner*inner)/(2.*offset)
 var a0=acos(joint/outer)
 var b0=acos((joint-offset)/inner)
 var rot=Basis(Vector3.BACK,.21)
 for j in 65:
  var f=j/64.
  var a=lerpf(a0,TAU-a0,f)
  var b=lerpf(b0,TAU-b0,f)
  var left=Vector3(cos(a),sin(a),0)*outer
  var right=Vector3(offset,0,0)+Vector3(cos(b),sin(b),0)*inner
  for i in 17:
   var u=TAU*i/16.
   var pt=left.lerp(right,.5+.5*cos(u))
   pt.z=.036*sin(u)*pow(sin(PI*f),.56)
   verts.append(hub+rot*pt)
   colors.append(Color("a86bd2").lerp(Color("e5adff"),.5-.44*cos(u)))
   if i*j:
    var k=verts.size()-1
    tri(k,k-1,k-17)
    tri(k-1,k-18,k-17)
 var center=hub+rot*Vector3(.056,0,0)
 star(center,.091,"8a366e")
 star(center+Vector3.BACK*.008,.077,"ff86bd")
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
