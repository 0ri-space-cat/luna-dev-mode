extends "res://grove/mesh.gd"

const LEVEL = -.30
const CREST = 1.57
const DROP = -3.02
const LIP = -5.00
const HALF = .82
const END = .78
var paint = material(preload("res://grove/paint.gdshader"))
var lawn = material(preload("res://grove/lawn.gdshader"))
var root:Node3D

# The same curves define the turf, the stream bed and the waterline.
static func bank(z:float)->float:
	z = maxf(z,-5.27)
	return -1.12-.69*(z+2.75)-.25*sin(z*2.15)-.75*(1.-smoothstep(-4.9,-3.,z))+.14*sin(z*.95)

static func far_bank(z:float)->float:
	return -5.33-.56*(z+3.16)-.61*cos(z*1.34+.3)-.14*sin(2.83*z)

static func rim(x:float)->float:
	return -7.82+.53*cos(.88*x-.38)+.26*sin(1.73*x+1.)+.65*exp(-pow((x-2.85)/1.52,2.))

static func ground(x:float,z:float)->float:
	var path = x+.59*z-1.05-.46*cos(1.05*z)
	return .028+.047*sin(x*1.38+z*.8)+.052*cos(z*1.27-x*.7) + .58*exp(-pow((x-4.57)/2.64,2.)-pow((z+2.)/3.82,2.))+.18*exp(-pow((x+1.)/1.49,2.)-pow((z-5.8)/1.85,2.))-.038*exp(-path*path)

static func wall(x:float)->float:
	return LIP-.14+(.20*sin(x*2.91)+.11*sin(x*6.4))*smoothstep(.87,1.35,absf(x-DROP))-3.4*pow(smoothstep(-1.85,END+.43,x),1.68)

static func shelf(x:float,z:float)->float:
	return CREST+.089+.11*sin(1.66*x+.50*z)*smoothstep(.75,1.8,absf(x-DROP))+.085*maxf(0.,-z+LIP-.8)

static func water_axis(z:float)->float:
	return DROP+.39*sin((z-LIP)*1.27)*smoothstep(.0,1.15,LIP-z)

func build(parent):
	root = parent
	meadow(1)
	meadow(-1)
	terrace()
	basin()
	ribbon()

func meadow(side:int):
	const M=116
	const N=96
	var left = side<0
	var label = "West" if left else "Clearing"
	grid_start()
	for j in M+1:
		var s = j/float(M)
		for i in N+1:
			var u = i/float(N)
			var z = lerpf(-8.6,10.8,s)
			var x0 = (far_bank(z) if left else bank(z))
			var x = x0+side*(.10+14.5*pow(u,1.32))
			if not left:
				z += (rim(x)+8.6)*(1.-smoothstep(0.,.17,s))*smoothstep(.0,.13,u)
			var y = ground(x,z)
			var occlusion = .36*(1.-smoothstep(-.25,1.25,z-wall(x)))*(1.-smoothstep(.08,1.3,x))
			occlusion += .51*(1.-smoothstep(.1,2.12,absf(x+4.92-.25*(z-5.))))*smoothstep(2.7,4.11,z)
			point(Vector3(x,y,z),Color.WHITE,Vector2(u*14.,occlusion))
		stitch(N+1)
	surface(root,label,lawn)
	grid_start()
	for j in M+1:
		var z = lerpf(-8.6,10.8,j/float(M))
		var x = far_bank(z) if left else bank(z)
		var y = ground(x+side*.10,z)
		var h = .028*sin(16.*z)+.015*cos(8.*z)
		for vtx in [[.10,.002,"bcd122"],[.033,-.012,"cddd28"],[-.018,-.073+h,"97c74a"],[-.026,-.112+h,"487c54"],[.013,-.156+h,"533669"],[.003,-.289,"8b5190"],[-.077,-.37,"614e87"],[-.125,-.86,"433976"]]:
			point(Vector3(x+vtx[0]*side,y+vtx[1],z),Color(vtx[2]))
		stitch(8)
	surface(root,label+"Bank",paint)

func terrace():
	# Irregular facets, continuous crest and two shoulders flanking the feed.
	var xs = PackedFloat32Array([-11.])
	var rng = RandomNumberGenerator.new()
	rng.seed = 987
	while xs[-1]<END-.01:
		xs.append(minf(END,xs[-1]+rng.randf_range(.27,.66)))
	for i in range(xs.size()-1):
		var x0 = xs[i]
		var x1 = xs[i+1]
		var key = rng.randf_range(.0,.4)
		var recess = rng.randf_range(.055,.175)
		grid_start()
		for q in [0.,.12,.84,1.]:
			var x = lerpf(x0,x1,q)
			var z = wall(x)
			var y = shelf(x,z)-.093*(1.-smoothstep(.775,.94,absf(x-DROP)))
			var out = recess if q>0. and q<1. else 0.
			var dark = 1.-smoothstep(.42,1.24,absf(x-DROP))
			var shade = key+.28*dark+(.26 if q<.1 else .0)
			var top = Color("b950c3").lerp(Color("752199"),shade)
			var mid = Color("9d35b9").lerp(Color("561987"),shade)
			var low = Color("6c289a").lerp(Color("3a196f"),shade)
			for a in [[y-.086,0.,0.,low],[y-.21,out,.0,mid],[y-.40,out,.0,top],[.64+.16*sin(4.*x),out,.08,mid],[.43+.16*sin(4.*x),out+.03,.08,mid],[.16,out+.09,-.02,low],[-1.,out+.16,-.02,low]]:
				point(Vector3(x+a[2],a[0],z+a[1]),Color(a[3],key*2.5),Vector2(q,y-a[0]))
			stitch(7)
	surface(root,"Basalt",material(preload("res://grove/rock.gdshader")))
	# Keep the channel undercut closed as it makes the lip.
	grid_start()
	for j in 17:
		var x = DROP-.99+1.98*j/16.
		point(Vector3(x,CREST-.115,LIP-.48),Color("634183"))
		point(Vector3(x,CREST-.15,LIP-.07),Color("745095"))
		point(Vector3(x,LEVEL-.6,LIP-.07),Color("353469"))
		stitch(3)
	surface(root,"Weir",paint)
	grid_start()
	for j in 386:
		var x = lerpf(-11.,END,j/385.)
		var z = wall(x)
		var y = shelf(x,z)-.093*(1.-smoothstep(.775,.94,absf(x-DROP)))
		var h = .028*sin(44.*x)+.015*cos(13.*x)-.049*(j%2)
		for p in [[0.,0.,"c1e057"],[.098,-.021,"d4df24"],[.177,-.052+h*.5,"d8e524"],[.21,-.088+h,"aac61a"],[.202,-.111+h,"493068"],[-.05,-.238+h,"563968"]]:
			point(Vector3(x,y+p[1],z+p[0]),Color(p[2]))
		stitch(6)
	surface(root,"CrestLip",paint)
	for side in [-1,1]:
		grid_start()
		for j in 51:
			for i in 137:
				var u = i/136.
				var outer = -11. if side<0 else END
				var x = lerpf(DROP+side*(HALF-.092),outer,u)
				var z = lerpf(lerpf(wall(x)+.055,LIP+.014,(1.-smoothstep(.73,1.19,absf(x-DROP)))),-13.,j/50.)
				x += (water_axis(z)-DROP)*(1.-u)*smoothstep(.0,3.,float(j))
				var inlet = absf(x-water_axis(z))
				var notch = (1.-smoothstep(.76,.92,inlet))*.104
				point(Vector3(x,shelf(x,z)-notch,z),Color.WHITE,Vector2(u*3.2,0.))
			stitch(137)
		surface(root,"HighGrass"+str(side),lawn)

func basin():
	grid_start()
	for j in 121:
		var z = lerpf(-5.72,7.5,j/120.)
		var a = far_bank(z)-.085
		var b = bank(z)+.085
		for i in 33:
			var t = i/32.
			var x = lerpf(a,b,t)
			var depth = minf(x-a,b-x)
			var col = Color("7bf9ef").lerp(Color("318bd3"),smoothstep(.0,1.7,depth))
			point(Vector3(x,LEVEL,z),col,Vector2(depth,z))
		stitch(33)
	surface(root,"Pool",material(preload("res://grove/water.gdshader")))

func ribbon():
	# Arc-length V goes from the upper brook across the bend into the pool.
	var path = PackedVector3Array()
	for i in 37:
		var z = lerpf(-11.5,LIP,i/36.)
		path.append(Vector3(water_axis(z),CREST+.096+.085*maxf(0.,-z+LIP-.8),z))
	for j in range(1,49):
		var t = j/48.
		path.append(Vector3(DROP,lerpf(CREST+.096,LEVEL-.075,t*t),LIP+.69*(1.-pow(1.-t,2.55))+.11*t))
	grid_start()
	var length = 0.
	for j in path.size():
		if j: length += path[j].distance_to(path[j-1])
		for i in 41:
			var f = i/40.
			var mid = path[j]
			var fall = smoothstep(36.,84.,float(j))
			var offset = (f-.5)*(1.70+.186*fall-.11*sin(fall*PI))
			var p = mid+Vector3(offset,.008*cos(f*21.)-.024*pow(absf(f*2.-1.),8.),fall*.077*cos(f*11.))
			point(p,Color("3ad8f9").lerp(Color("49a8ef"),fall),Vector2(f,length))
		stitch(41)
	surface(root,"Waterfall",material(preload("res://grove/flow.gdshader")),Vector3(DROP,LEVEL,LIP))
