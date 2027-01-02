extends "res://luna/build.gd"
## Same winding, skin, normals, contour and toon shader as Luna.
## Coordinates below are in centimetres, +Z faces the viewer.
var joint := "Head"
var skin:Skin
var mirror := 1
var tone := "ffcfb4"
var hair := "763c36"
var dark := "44263b"
var iris := "739262"
var role := ""
const INK="311c36"
const WHITE="fff8ed"
const ONI_KNEE=.485
const ONI_ANKLE=.129

func point(v:Vector3)->Vector3:
	return Vector3(v.x*mirror,v.y,v.z)*.01

func mark(first:int,line:float,light:float):
	for i in range(first,verts.size()):
		uv.append(Vector2(line,light))
		contour.append(Vector2(.82 if line>.1 else 0.,0.))
		var y:=verts[i].y
		var side:=joint.right(1)
		if joint=="OniLeg":
			if y<ONI_ANKLE+.065:
				bind("Foot"+side_name(),"Shin"+side_name(),smoothstep(ONI_ANKLE-.065,ONI_ANKLE+.065,y))
			else:
				bind("Shin"+side_name(),"Thigh"+side_name(),smoothstep(ONI_KNEE-.084,ONI_KNEE+.084,y))
		elif joint.begins_with("Thigh"):
			bind(joint,"Shin"+side,1.-smoothstep(.48,.65,y))
		elif joint.begins_with("Shoulder"):
			bind(joint,"Elbow"+side,1.-smoothstep(1.05,1.20,y))
		elif joint=="Plait":
			# Only the roots follow head turns. The drape stays over the coat.
			bind("Braid"+side_name(),"Head",smoothstep(1.47,1.66,y))
		elif joint=="Coat" and y<.98 and bones.has("HemFront"):
			var z:=verts[i].z
			var weight:=(1.-smoothstep(.77,.98,y))*smoothstep(.0,.075,absf(z))
			bind("Pelvis","HemFront" if z>0. else "HemBack",weight)
		elif joint=="Coat":
			bind("Pelvis","Spine",smoothstep(.86,1.22,y))
		else:bind(joint)

func oval(x,y,z,w,h,d,c,line=.72,light=.62,tilt=0.,n=20):
	var begin:=verts.size()
	ball(point(Vector3(x,y,z)),Vector3(w,h,d)*.01,c,n,Basis(Vector3.BACK,tilt*mirror))
	mark(begin,line,light)

func stack(x,z,rows,c,line=.80,light=.7,n=24):
	var profile:=[]
	for row in rows:
		profile.append(Vector3(row[1],row[0],row[2] if row.size()>2 else row[1])*.01)
	var begin:=verts.size()
	rings(point(Vector3(x,0,z)),profile,c,n)
	mark(begin,line,light)

# Parallel transport keeps a swept cross-section stable even on curled hair.
# A knot stores x, y, z and radius. A scalar radius makes a uniform stroke.
func sweep(knots:Array,c,r=-1.,line=.65,light=.6,depth=1.,steps:int=4,n:int=10):
	var path:Array[Vector4]=[]
	for row in knots:
		path.append(Vector4(row[0]*mirror,row[1],row[2],r if r>=0 else row[3]))
	var samples:Array[Vector4]=[]
	for j in path.size()-1:
		for k in steps:
			samples.append(path[j].cubic_interpolate(path[j+1],path[maxi(j-1,0)],path[mini(path.size()-1,j+2)],float(k)/steps))
	samples.append(path.back())
	var start:=verts.size()
	var axis:=Vector3.BACK
	for j in samples.size():
		var p:=samples[j]
		var v:=samples[mini(j+1,samples.size()-1)]-samples[maxi(0,j-1)]
		var tangent:=Vector3(v.x,v.y,v.z).normalized()
		if absf(axis.dot(tangent))>.998:axis=Vector3.RIGHT if absf(tangent.x)<.8 else Vector3.UP
		var side:=tangent.cross(axis).normalized()
		axis=side.cross(tangent)
		for k in n:
			var a:=TAU*k/n
			var offset:Vector3=(cos(a)*side+sin(a)*axis*depth)*maxf(.015,p.w)
			verts.append((Vector3(p.x,p.y,p.z)+offset)*.01)
			colors.append(Color(Color(c),0.))
			if j:
				var u:=start+j*n+k
				var b:=start+j*n+(k+1)%n
				tri(u-n,u,b)
				tri(u-n,b,b-n)
	mark(start,line,light)

func stroke(knots:Array,c=INK,r=.65):
	sweep(knots,c,r,0.,.04,1.,3,8)

func loop(x,y,z,w,h,c,r=.85):
	var pts:=[]
	for i in 25:
		var a:=TAU*i/24
		pts.append([x+w*cos(a),y+h*sin(a),z])
	stroke(pts,c,r)

func tuft(knots:Array,c,line=.57,depth=.68):
	sweep(knots,c,-1.,line,.62,depth,5,12)

func side_name()->String:
	return "L" if mirror<0 else "R"

func shoes(pant,shoe,sole,leg=8.5,foot=false):
	for s in [-1,1]:
		mirror=s
		joint="Thigh"+side_name()
		stack(12,0,[[11,0],[12,leg*.73],[22,leg*(.76 if foot else .92)],[38,leg],[53,leg*.87],[57,leg*.94],[62,leg*.95],[79,leg*1.16],[89,leg],[92,0]],pant,.77,.50)
		joint="Foot"+side_name()
		if foot:
			bare_foot(shoe)
		elif role in ["miya","yuki","leya"]:
			fitted_shoe(shoe,sole)
		else:
			stack(12,3,[[.6,0],[.6,8,13],[1.6,10,15],[5,10,15],[6,9,14],[6,0]],sole,.72,.44)
			stack(12,3,[[4,0],[4,9.7,14.7],[8,9.8,14.5],[11,9.3,13],[14,8.6,10],[19,8.6,9],[20,0]],shoe,.73)
			for k in 2:stroke([[8,12+k*2,15-k*1.7],[12,12.4+k*2,15.7-k*1.7],[16,12+k*2,15-k*1.7]],sole,.76)
	mirror=1

# Horizontal contours with an offset centre. A narrow heel, an arch on
# the inside and a broad asymmetric toe box form one continuous surface.
func foot_form(rows:Array,c:String,line:float,light:float,arch:=false):
	const N=36
	var start:=verts.size()
	for j in rows.size():
		var p:Array=rows[j] # height, width radius, heel, toe, forefoot bias
		for i in N:
			var a:=TAU*i/N
			var u:=cos(a)
			var v:=sin(a)
			var front:=maxf(0.,v)
			var toe_bias:=1.-smoothstep(4.,10.,p[0])
			var z:=lerpf(p[2],p[3],.5+.5*v)-1.15*u*front*front*toe_bias
			var x:float=12.+p[1]*(u*(1.+p[4]*v)-.08*front*front*toe_bias)
			var y:float=p[0]
			if arch:
				var hollow:=exp(-pow((z-4.)/4.2,2.))*maxf(0.,-u)
				y+=hollow*1.78*(1.-smoothstep(1.,6.,y))
				x+=hollow*.86
			verts.append(point(Vector3(x,y,z)))
			colors.append(Color(Color(c),0.))
			if j:
				var k:=start+j*N+i
				var m:=start+j*N+(i+1)%N
				if mirror>0:
					tri(k-N,k,m)
					tri(k-N,m,m-N)
				else:
					tri(k-N,m,k)
					tri(k-N,m-N,m)
	mark(start,line,light)

func bare_foot(c:String,leg_rows:Array=[]):
	# The toes share a low asymmetric tip.
	var foot_rows:=[[.22,0,5,5,0],[.26,3.8,-4.6,14,.22],[.6,4.87,-5.7,16,.22],
		[1.45,5.6,-6.45,17.4,.21],[2.65,5.85,-6.6,17.76,.21],
		[3.6,5.78,-6.54,17.25,.2],[4.4,5.59,-6.3,15.3,.16],
		[5.2,5.36,-6.14,12,.1],[6.36,5.1,-5.98,9.3,.08],
		[7.94,4.82,-5.76,7.36,.06],[9.85,4.55,-5.33,5.9,.04],
		[11.45,4.46,-4.46,4.46,0]]
	if leg_rows.is_empty():
		foot_rows.append_array([[13.2,4.41,-4.75,4.81,0],[14.,0,0,0,0]])
	else:
		for row in leg_rows:foot_rows.append([row[0],row[1],-row[1],row[1],0])
	foot_form(foot_rows,c,.68,.44,true)

func fitted_shoe(c:String,sole:String):
	foot_form([[.48,0,3,3,0],[.55,7.3,-9.6,15.8,.12],[1.3,8.48,-10.1,16.46,.12],
		[3.33,8.6,-10.03,16.55,.12],[3.85,8.18,-9.73,16.1,.12],[4.,0,3,3,0]],sole,.67,.40)
	foot_form([[3.,0,3,3,0],[3.45,8.15,-9.44,16.03,.12],[5.3,8.44,-9.62,16.15,.12],
		[7.4,8.23,-9.51,15.1,.11],[9.34,7.98,-9.35,12.62,.08],
		[12.4,7.74,-9.04,9.94,.04],[15,7.66,-8.56,8.58,0],
		[16.35,7.61,-8.06,8.06,0],[16.9,7.24,-7.65,7.73,0],[17,0,0,0,0]],c,.74,.57)
	for j in 2:
		var y:=10.+2.34*j
		var z:=12.38-2.06*j
		stroke([[8.8,y,z-1.11],[12,y+.23,z],[15.2,y,z-1.22]],sole,.59)

func arms(sleeve,cuff,width=9.,short_sleeve=false):
	for s in [-1,1]:
		mirror=s
		var end:=120 if short_sleeve else 94
		joint="Shoulder"+side_name()
		oval(23.5,90,2,5.6,8,5.5,tone,.62,.34)
		oval(20,90,6,2.8,4,2.6,tone,.33,.32)
		if short_sleeve:stack(23.5,1,[[90,4.6],[104,5.5],[115,5.2],[132,5.4]],tone,.66,.42)
		stack(23,1,[[end,0],[end,width*.68],[end+4,width],[end+9,width*1.1],[134,width],[139,width*.92],[142,width*.65],[144,0]],sleeve,.83)
		stack(23,1,[[end-2,0],[end-2,width*.7],[end+3,width*.78],[end+4,0]],cuff,.48)
	mirror=1

func hoodie(c,trim):
	joint="Coat"
	stack(0,0,[[81,0],[82,21,15],[87,22,16],[91,24,17],[104,23,17],[128,21,15],[138,19,14],[142,12,10],[142,0]],c)
	stack(0,0,[[81,0],[81,21,15],[86,22.4,16.3],[87,21,16]],trim,.48)
	oval(0,134,-12,24,12,15,c,.8)
	oval(0,141,1,16,6.6,13,c,.35)
	for s in [-1,1]:
		mirror=s
		oval(10,139,3,15,6,13,c,.62,.7,.33)
		stroke([[5,138,15],[4,132,16],[5,124,16.8]],trim,1.)
		oval(5,124,17,1.4,2,1.2,WHITE,0.)
		stroke([[15,94,13],[12,98,15],[10,102,16.2],[0,102,17.1]],trim,.66)
	mirror=1
	arms(c,trim,9.7)

func head_base(w=29.,h=28.):
	joint="Head"
	oval(0,173,2,w,h,25,tone,.74,.32,0.,40)
	for s in [-1,1]:
		mirror=s
		oval(w-1,168,2,4.8,6,4.3,tone,.46,.35)
	mirror=1

func zface(x:float,y:float)->float:
	return 2.+25.*sqrt(maxf(.02,1.-pow(x/29.,2)-pow((y-173.)/28.,2)))

func face(simple=false,glasses=false,sleeping=false):
	joint="Head"
	for s in [-1,1]:
		mirror=s
		var z:=zface(11,170)
		if not sleeping:
			joint="Eyes"
			if simple:
				oval(11,169,z,2.2,4.3,1.3,INK,0.,0.)
			else:
				oval(11,170,z,5.45,7.15,2.2,INK,0.,0.)
				oval(11,169.6,z+.53,4.9,6.52,2.2,"fffdf6",0.,0.)
				oval(10.5,170,z+1.66,3.65,5.65,1.85,iris,0.,.24)
				oval(10.4,170.8,z+2.55,2.5,4.65,1.48,INK,0.,0.)
				oval(10.4+1.18*s,173,z+3.83,1.39,1.53,.62,WHITE,0.,0.)
				stroke([[6,175,z+1.4],[10,177,z+1.3],[15,176,z+.4],[17,177,z-.2]],INK,.76)
				joint="Head"
				stroke([[7,181,25.4],[11,182,23.7],[15,181,22.1]],dark,.71)
		else:
			stroke([[6,169,26.8],[11,167,25.5],[16,168,23.3],[18,169,21.6]],dark,1.06)
		joint="Head"
		oval(15,161,zface(15,161),3.7,1.48,1.55,"f29590" if tone!="894e38" else "bf6650",0.,.0)
		if glasses:
			loop(11.4,170,29.8,10.1,9.9,INK,1.07)
			stroke([[21,170,29.8],[25,170,19],[29,171,4]],INK,.88)
	mirror=1
	if glasses:stroke([[-2,170,29.7],[0,171,30],[2,170,29.7]],INK,1.)
	stroke([[-3,161,24.6],[0,160,24.4],[3,161,24.6]],dark,.64)

func crown(c):
	joint="Head"
	oval(0,179,-6,32,31.5,28,c,.83,.68,0.,36)
	oval(0,192,3,30.5,19,25,c,.69,.66,0.,32)
	for s in [-1,1]:
		mirror=s
		tuft([[22,193,9,6],[27,184,9,7],[28,174,10,4],[25,166,12,.1]],c)
	mirror=1

func fringe(c):
	for i in 5:
		var x:float=(i-2)*10.
		var z:float=27.-x*x*.015
		tuft([[x*.5,204,13,3],[x*.87,197,z-3,8],[x,188,z,6.7],[x+3,180+(i%2)*2,z,.2]],c,.5)
