extends "res://cast/portraits.gd"
## Sleeve rings trace the centre of a relaxed arm. At the top the centre
## moves inwards, so that the shoulder flows into the neck on both sides.
func sleeve_band(rows:Array,c:String,line:=.76):
	var start:=verts.size()
	var sections:=[]
	for row in rows:
		sections.append([row[0],row[2],row[2]*1.035])
	stack(0,0,sections,c,line,.62)
	for i in rows.size():
		var p:Array=rows[i]
		var offset:=point(Vector3(p[1],0,p[3]))
		for j in 24:
			verts[start+i*24+j]+=offset

func tailored_arms(c:String,trim:String):
	var knit:=role=="toffi"
	var puff:=role=="leya"
	var narrow:=role=="ori"
	var lab_coat:=role in ["miya","yuki"]
	var wrist:=21.4 if narrow else 24.7 if knit else 23.2
	var w:=7.4 if lab_coat else 8.25 if narrow else 10.4 if knit else 9.55
	var elbow:=wrist+1.35
	var shoulder:=wrist-2.8
	var end:=120. if puff else 94.
	for side in [-1,1]:
		mirror=side
		joint="Shoulder"+side_name()
		oval(wrist,89,4,5.25,7.65,5.45,tone,.62,.34,-.13)
		oval(wrist-3.55,89,7.65,2.4,4,2.25,tone,.33,.32,-.24)
		if puff:
			sleeve_band([[90,wrist,4.4,3.8],[101,wrist+.8,5.35,1.7],[112,elbow,4.86,0],[125,22,5.85,0]],tone)
			sleeve_band([[120,23,7,0],[123,23,9.3,0],[127,22.7,10.4,0],[131,22.3,10.55,0],[135,21.3,10,0],[138,20,8.75,0],[140.5,18.75,6.1,0],[142.2,17,3.5,0],[143,15,0,0]],c)
		else:
			var first:=[[94,wrist,.01,3],[94,wrist,w*.7,3],[97,wrist+.4,w*.85,2.7],[101,wrist+.9,w*1.03,1.9]]
			var middle:=[[101,wrist+.9,w*1.03,1.9],[106,elbow,w*1.065,.8],[111,elbow,w*.994,0]]
			var upper:=[[111,elbow,w*.994,0],[115,elbow-.25,w*.96,-.3],[120,elbow-.9,w*.95,-.2]]
			var cap:=[[120,elbow-.9,w*.95,-.2],[125,wrist-.4,w*.97,0],[130,shoulder+1.65,w*.97,.1]]
			var slope:=[[130,shoulder+1.65,w*.97,.1],[133,shoulder+.94,w*.93,.1],[136,shoulder-.28,w*.86,0],[138.5,shoulder-1.6,w*.73,0],[140.5,shoulder-3.4,w*.61,0],[142.4,shoulder-5,w*.38,0],[143.5,shoulder-7,0,0]]
			for section in [first,middle,upper,cap,slope]:
				sleeve_band(section,trim if knit and section in [middle,cap] else c)
		var cuff_x:=23. if puff else wrist
		var z:=0. if puff else 3.
		var r:=7.5 if puff else w*.76
		stack(cuff_x,z,[[end-2,0],[end-2,r*.89],[end-1,r],[end+2,r*1.045],[end+3,r*.93],[end+3,0]],c if knit else trim,.56)
	mirror=1

# Separate from the chibi residents' outfit. Leave room for the large print.
const CHEST=[[81,0],[82,20.5,15],[87,21,16],[91,22.8,17],[104,22.6,17],[128,20.5,15],[134,19,14.4],[139,16,13],[143,10,10],[143,0]]
func pullover(c:String,trim:String):
	joint="Coat"
	stack(0,0,CHEST,c,.78,.62,40)
	stack(0,0,[[81,0],[81,20.5,15],[82,21,15.3],[86,21.5,16.3],[87,21,16]],trim,.48)
	oval(0,134,-12,19,12,14,c,.76)
	oval(0,141,1,14,6.6,13,c,.35)
	for s in [-1,1]:
		mirror=s
		oval(7,139,3,12,5.6,12.5,c,.62,.7,-.31)
		stroke([[6,140,15],[7,135,15.8],[8,129,15.7]],trim,.7)
		oval(8,128.8,15.8,1.52,1.91,1.35,"dfedff" if role=="ori" else WHITE,.4)
		stroke([[15,91,13],[12,94,15],[10,98,16.2],[0,98,17.2]],trim,.56)
	mirror=1
	tailored_arms(c,trim)

func striped_knit():
	var orange:="ffa12e"
	var amber:="ffd177"
	tailored_arms(amber,orange)
	joint="Coat"
	stack(0,0,[[68,0],[68,23.5,19.5],[69,23.6,19.6],[75,23.7,19.8],[78,24,20.4],[79,24.5,20.55]],amber)
	stack(0,0,[[79,24.5,20.55],[82,25,20.45],[89,25,19.7]],orange)
	stack(0,0,[[89,25,19.7],[99,24.3,18.4]],amber)
	stack(0,0,[[99,24.3,18.4],[111,23,17.2]],orange)
	stack(0,0,[[111,23,17.2],[120,22,16.7]],amber)
	stack(0,0,[[120,22,16.7],[130,21,16]],orange)
	stack(0,0,[[130,21,16],[136,21,15],[140,19,14],[143,12,11],[143,0]],amber)
	stack(0,0,[[140,0],[140,13.8,13],[148,14.4,14],[149,0]],amber)
	for j in range(-3,4):
		var x:=float(j)*3.2
		var z:=13.6*sqrt(1.-x*x/196.)
		stroke([[x*.98,141,z],[x,147,z+.6]],"e79e48",.27)
	# Ribbing follows the elliptical hem, including the rear of the knit.
	for j in 36:
		var a:=TAU*j/36.
		stroke([[23.75*cos(a),69,19.74*sin(a)],[23.87*cos(a),75,19.97*sin(a)],[24.16*cos(a),78,20.56*sin(a)]],"e79e48",.27)
	oval(8,126,15.6,6.65,6.65,1.95,WHITE,.58)
	oval(8,126,16.5,5.24,5.24,2.12,amber,0.)

func miya_plait():
	joint="Plait"
	# Route the braid from behind the ears, above the shoulder cap, then
	# in front of the lapel, clear of the arm's arc on forward strides.
	var path:=[[23,162,-6],[24,157,-1],[23,153,5],[21,149,10],[19,144.5,13],[17.7,139,14.4],[16,133,15],[15.4,127,15.4],[16.6,122,15.6],[18,117.7,15.8],[18.4,113.5,16]]
	var d:=1.
	for i in range(1,path.size()-1):
		var a:Array=path[i-1]
		var b:Array=path[i]
		var c:Array=path[i+1]
		var w:=4.42-i*.093
		tuft([[a[0]-d,a[1],a[2],w*.68],[b[0]+d,b[1],b[2],w],[c[0]-d,c[1],c[2],w*.64]],hair if d>0 else "6079ce",.48,.91)
		d=-d
	oval(18.4,114,16,3.8,1.65,3.8,"ef84bb",.56)
	tuft([[18.4,114,16,2],[18.6,110,16,3.24],[18,107,16,2.38],[16,105,16,.06]],hair)
	joint="Head"

# Extra cross-sections at the pocket base keep the cloth and trim on
# the same bend as the front of the coat lifts over the leading knee.
const COAT_HEM=[[68,0],[68,26,21],[70,26,21],[84,25,20]]
const COAT_BODY=[[96,20,15],[110,18,14],[134,20,14],[141,16,11],[144,0]]
const LAB_ROWS=COAT_HEM+COAT_BODY
const MIYA_ROWS=COAT_HEM+[[90,22.5,17.5],[93,21.25,16.25]]+COAT_BODY
func coat_depth(x:float,y:float)->float:
	for i in range(2,MIYA_ROWS.size()-1):
		var lo:Array=MIYA_ROWS[i-1]
		var hi:Array=MIYA_ROWS[i]
		if y>hi[0]:continue
		var t:=inverse_lerp(lo[0],hi[0],y)
		var radius:=lerpf(lo[1],hi[1],t)
		return lerpf(lo[2],hi[2],t)*sqrt(maxf(.01,1.-x*x/(radius*radius)))
	return 0.

func lab_seams():
	# Sample the same height breaks as the cloth so the placket never
	# disappears into the moving fold above the knee.
	var start:=verts.size()
	for i in range(1,MIYA_ROWS.size()-1):
		var row:Array=MIYA_ROWS[i]
		for s in [-1,1]:
			verts.append(point(Vector3(s*.38,row[0],row[2]+.26)))
			colors.append(Color(Color("7776a6"),0.))
		if i>1:
			var k:=verts.size()-2
			tri(k-2,k-1,k)
			tri(k-1,k+1,k)
	mark(start,0.,.04)
	for y in [84.,96.,106.,116.]:
		coat_dot(-2.66,y,1.,.51,"52518d")
		coat_dot(-2.87,y+.24,.25,.57,"dbebff")

# Lay the embroidery flat against the coat, including across a fold.
func coat_dot(cx:float,cy:float,r:float,lift:float,c:String):
	const N=20
	var start:=verts.size()
	for i in N+1:
		var t:=TAU*i/N
		var x:=cx+r*cos(t) if i else cx
		var y:=cy+r*sin(t) if i else cy
		verts.append(point(Vector3(x,y,coat_depth(x,y)+lift)))
		colors.append(Color(Color(c),0.))
	for i in N:tri(start,start+1+i,start+1+(i+1)%N)
	mark(start,0.,0.)

# Each band is part of the curved patch. The raised lip actually masks
# the glass. The piping and bottom follow the same surface as the cloth.
func pocket_band(y0:float,y1:float,c:String):
	const N=24
	var start:=verts.size()
	for y in [y0,y1]:
		for i in N+1:
			var u:=float(2*i)/N-1.
			var x:=10.95+6.46*u
			var edge:=absf(u)
			var bottom:=1.-smoothstep(90.,95.,y)
			var h:float=y+bottom*(1.9*pow(edge,5.))+.55*u*u
			var depth:=(1.-pow(edge,4.))*smoothstep(90.,103.,y)*6.15
			var z:=coat_depth(x,h)+.42+depth
			var shade:="918fbd" if i==0 or i==N else c
			verts.append(point(Vector3(x,h,z)))
			colors.append(Color(Color(shade),0.))
			if y==y1 and i:
				var k:=verts.size()-1
				var a:=k-N-2
				if mirror>0:
					tri(a,a+1,k)
					tri(a,k,k-1)
				else:
					tri(a,k,a+1)
					tri(a,k-1,k)
	mark(start,0.,.14)

func potion_pocket(side:int):
	var flask:=side<0
	var x:=10.73
	var z:=13.33
	var w:=3.29 if flask else 2.74
	var neck:=1.68 if flask else 2.29
	var top:=112. if flask else 114.
	# Opaque bands keep the little meniscus and the stopper legible in motion.
	stack(x,z,[[99,0],[99,w*.82],[102,w],[106.7,w]],"2bb4d7" if flask else "ef8860",.39,.31)
	stack(x,z,[[106.7,w],[107.46,w]],"76e7f8" if flask else "ffc08a",.39,.08)
	stack(x,z,[[107.46,w],[108.1,w],[109,w*.9],[110.1,neck],[top,neck]],"c4e7f8",.39,.27)
	stack(x,z,[[top,neck],[top+.24,neck+.49],[top+1.18,neck+.49],[top+1.46,neck],[top+1.46,0]],"91c5eb",.45,.24)
	stack(x,z,[[top+1.4,neck*.76],[top+3.1,neck*.85],[top+3.27,neck*.68],[top+3.27,0]],"ba705a",.41,.4)
	oval(x-1.25,106.97,z+w-.14,.39,1.92,.17,"f6ffff",0.,0.)
	oval(x-.73,top+.73,z+neck+.42,.68,.22,.11,WHITE,0.,0.)
	pocket_band(90.,90.56,"9697c7")
	for h in [90.56,93.,96.,99.]:
		pocket_band(h,93. if h<93. else h+3.,"edeefe")
	pocket_band(102.,102.44,"c3c5eb")
	pocket_band(102.44,103.98,"fafaff")
	pocket_band(103.98,104.64,"757ba9")

# A continuous skin-coloured contour with two slim, softly lit seams.
func android_legs():
	var k:=ONI_KNEE*100.
	var a:=ONI_ANKLE*100.
	for side in [-1,1]:
		mirror=side
		joint="OniLeg"
		bare_foot(tone,[[a-.54,4.17],[a,3.96],[a+.57,4.14],
			[a+1.6,4.42],[19,4.59],[24,4.98],[31,6.12],[36,6.48],[40,6.18],
			[k-3.1,5.64],[k-1.5,5.28],[k-.6,4.93],[k,4.75],[k+.6,4.94],
			[k+1.5,5.37],[k+3,5.8],[58,6.55],[68,7.62],[77,8.22],[90,7],[92,0]])
		for y in [a,k]:
			var r:=4.81 if y==k else 4.02
			stack(12,0,[[y-.75,r+.26],[y-.39,r+.24],[y,r+.21],[y+.39,r+.24],[y+.75,r+.26]],"95e3fa",0.,.04,32)
			stack(12,0,[[y-.27,r+.268],[y+.27,r+.268]],"dcfcff",0.,0.,32)
	mirror=1
