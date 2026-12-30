extends "res://grove/puffs.gd"

const Land=preload("res://grove/relief.gd")
var toon=material(preload("res://grove/toon.gdshader"))
var paint=material(preload("res://grove/paint.gdshader"))
var rng=RandomNumberGenerator.new()
var root:Node3D
var shadows=[]

func build(parent):
	root=parent
	rng.seed=177
	toon.next_pass=material(preload("res://grove/outline.gdshader"))
	horizon()
	preload("res://grove/islet.gd").new().build(root)
	tree()
	plants()
	beds()
	for s in shadows:
		spot(s)
	if not shadows.is_empty(): surface(root,"Dapple",material(preload("res://grove/shade.gdshader")))

func horizon():
	# Two depths of cloud banks and folded distant ridges.
	for j in 2:
		var col=Color("ffe4fa") if j==0 else Color("ddc7fd")
		for i in 16:
			var x=-4.+i*1.02
			var z=-17.+j*1.44
			var y=-4.72+.36*cos(x*1.65)-j*.03
			var h = rng.randf_range(.59,1.36)
			lobe(Vector3(x,y,z),Vector3(1.03,h,.61),col,.0,.07,20)
	surface(root,"Clouds",paint)
	for j in 2:
		grid_start()
		for i in 43:
			var x=-7.+i*.446
			var peak=sin(x*2.4)+.43*sin(x*5.25)+.38*cos(x*1.72)
			var z=-13.6+1.6*j
			var y=-2.39+.22*peak+j*.39
			var color=Color("b593e9") if j==0 else Color("8c8ed9")
			point(Vector3(x,y,z),color.lightened(.10))
			point(Vector3(x+.18,y-.35,z+.13),color)
			point(Vector3(x-.31,-6.,z+.2),Color("66acdc"))
			stitch(3)
	surface(root,"DistantHills",paint)

func pos(x:float,z:float,high:=false)->Vector3:
	var h=Land.shelf(x,z) if high else Land.ground(x,z)
	return Vector3(x,h,z)

func branch(base:Vector3,rows:Array):
	grid_start()
	for r in rows:
		for i in 14:
			var a=TAU*i/14.
			var p=Vector3(r[0]+r[3]*cos(a),r[1],r[2]+r[3]*sin(a))
			var col=Color("da716c").lerp(Color("8c3f72"),.31+.13*sin(3.*a)+.15*sin(7.*a))
			if r[1]>3.58: col=col.lerp(Color("65355d"),.44)
			point(base+p,col,Vector2(1.25,0))
		stitch(14,true)

func tree():
	var base=pos(-5.65,5.08)
	branch(base,[[0,-.17,0,.62],[0,.12,0,.439],[-.15,1.1,-.02,.332],[-.26,1.52,0,.34],[-.29,1.78,0,.362],[-.246,2.,0,.356],[-.13,2.24,0,.306],[.23,3.02,0,.226],[.25,3.29,0,.214],[.10,3.74,.06,.196],[-.16,4.11,.12,.164],[-.65,4.84,.12,.114]])
	branch(base,[[-.32,1.7,.0,.27],[-.78,2.26,.084,.22],[-1.28,2.57,.14,.18],[-1.25,4.86,.32,.13]])
	branch(base,[[.02,2.51,.02,.20],[.41,2.91,.04,.207],[.73,3.17,.05,.166],[.84,3.36,.07,.159],[.91,3.68,.09,.143],[.89,3.82,.12,.13],[.74,4.14,.14,.119],[.37,5.1,.12,.083]])
	for i in 5:
		var a=TAU*i/5.
		var dx=.81*cos(a)
		var dz=.69*sin(a)
		branch(base,[[dx,-.12,dz,.15],[dx*.73,.086,dz*.78,.218],[dx*.24,.34,dz*.32,.195],[.0,.56,.0,.08]])
	surface(root,"RowanTrunk",toon,base)
	shadows.append([base+Vector3(1.09,0,.08),1.9,.84])
	var crown=base+Vector3(-1.11,5.48,.0)
	for a in [[-.75,-.53,.1,1.03],[.22,-.45,.19,.834],[1.15,-.27,.086,.74],[1.86,.125,0,.53],[1.55,.59,.22,.82],[.70,.96,.0,1.1],[-.26,1.23,-.16,1.26],[-1.53,.56,-.1,1.04]]:
		var p = crown+Vector3(a[0],a[1],a[2])
		var r = a[3]
		var col = Color("246464") if a[1]<.5 else Color("84b639")
		if a[1]<.5:
			lobe(p-Vector3.UP*.13,Vector3(1.2,.93,.97)*r,Color("21436b"),.09,.12,26,Vector2(1.32,0))
		lobe(p,Vector3(1.21,.92,1.)*r,col,.09,.13,26,Vector2(1.24,0))
	# Layer small scalloped sprays on the lit face of each crown.
	for a in [[-1.14,.0,.89,1.1],[-.24,.23,1.04,.94],[.79,.18,.89,.76],[1.52,.23,.55,.68],[1.51,.83,.62,.68],[.57,.944,1.1,.98],[-.51,1.24,1.08,1.]]:
		var p=crown+Vector3(a[0],a[1],a[2])
		var r=a[3]
		var light=Color("bcd938") if a[1]>.6 else Color("78ae38")
		for j in 7:
			var t=TAU*j/7.
			var d=Vector3(cos(t)*.49,sin(t)*.32,.08*sin(t*3.))*r
			var col=light.darkened(.16) if j>=4 else light
			lobe(p+d,Vector3(.461,.46,.49)*r,col,rng.randf_range(-.23,.23),.12,18,Vector2(1.,0))
		lobe(p+Vector3(0,.13,.239)*r,Vector3(.64,.54,.42)*r,light,.12,.08,18,Vector2(.94,0))
	for i in 12:
		var a=TAU*i/12.
		var p = base+Vector3(.56+.46*cos(a),4.87+.22*sin(a),.34+.42*sin(a))
		lobe(p,Vector3(.42,.37,.45),Color("185066") if i<6 else Color("286859"),.18,.13,18,Vector2(1.05,0))
	for i in 8:
		var a=TAU*i/8.
		var p=base+Vector3(.58+.42*cos(a),5.13+.34*sin(a),.88+.12*sin(2.*a))
		lobe(p,Vector3(.33,.31,.33),Color("81b732") if i<5 else Color("4a963d"),.01,.12,18,Vector2(1.06,0))
	surface(root,"RowanCanopy",toon,crown)

func bush(base:Vector3,size:float,palette:int):
	var dark=[Color("225767"),Color("297968"),Color("519144")][palette]
	var light=[Color("298475"),Color("57a444"),Color("9ac239")][palette]
	for i in 7:
		var a = TAU*i/7.
		var r = size*(.43+.095*cos(2.1*a))
		var p = base+Vector3(.58*cos(a),.31+.13*cos(a*3.),.403*sin(a))*size
		var col = dark.lerp(light,rng.randf_range(.0,.56))
		lobe(p,Vector3(1.09,1.,.98)*r,col,.16*cos(a),.081,14,Vector2(.94,.16))
	lobe(base+Vector3.UP*.53*size,Vector3(.6,.58,.52)*size,light,-.077,.106,18,Vector2(.95,.18))

func blade(p:Vector3,d:Vector3,width:float,col:Color,ink:=.73):
	var axis=d.normalized()
	var side=axis.cross(Vector3.BACK).normalized()
	var ortho=side.cross(axis)
	grid_start()
	for j in 8:
		var t=j/7.
		var r=width*pow(sin(.001+3.139*t),.59)*(.65+.58*t)
		var center=p+d*t+Vector3.UP*(.108*d.length()*sin(t*PI))+Vector3.BACK*.056*t*t
		for i in 8:
			var a = TAU*i/8.
			var s = side*cos(a)+ortho*.45*sin(a)
			point(center+s*r,Color("246b57" if ink>.01 else "8db448").lerp(col,smoothstep(.04,.51,t)),Vector2(ink,t*t))
		stitch(8,true)

func fan(base:Vector3,size:float,col:Color):
	for j in [-2,-1,0,1,2]:
		var d=Vector3(j*.251+.055,.881-.12*j*j,.13+sin(2.35*j)*.22)
		blade(base,d*size*rng.randf_range(.82,1.19),.124*size,col if j%2==0 else col.darkened(.12))

func plants():
	for a in [[-6.02,6.72,.92,0],[-4.92,6.98,.67,1],[-3.93,7.53,.94,0],[-2.8,8.2,.72,1],[-1.89,8.45,.83,0],[.38,9.12,.64,0],[1.65,8.61,.91,0],[2.67,8.28,.86,1],[3.75,8.19,1.09,0],[4.92,7.51,.92,0],[5.87,6.96,1.18,0],[6.68,5.52,1.15,1],[6.88,4.24,.89,0],[6.91,2.72,.92,1],[6.57,-1.44,.64,1],[6.7,-2.36,.63,2],[-5.69,-2.84,.58,1],[-5.19,-3.82,.38,2],[-.64,-4.88,.44,1],[.21,-5.70,.34,2],[.6,-6.12,.33,1],[4.69,-6.42,.51,1],[5.38,-6.16,.41,2],[5.95,-5.87,.49,1]]:
		bush(pos(a[0],a[1]),a[2],a[3])
		shadows.append([pos(a[0]+.13,a[1]+.05),a[2]*1.17,a[2]*.74])
	surface(root,"Hedges",toon)
	for a in [[-5.7,-5.96,.68,0],[-5.10,-6.01,.42,2],[-4.6,-6.56,.36,1],[-1.30,-6.88,.47,1],[-.63,-6.76,.44,2],[-.112,-7.77,.67,0],[.41,-8.51,.53,1]]:
		bush(pos(a[0],a[1],true),a[2],a[3])
	surface(root,"UpperHedges",toon)
	for a in [[-6.4,6.9,.87],[-5.35,6.72,.864],[-4.72,7.25,.78],[-3.37,7.9,.62],[1.54,8.35,.49],[3.37,8.01,.93],[4.,7.53,.71],[5.6,6.26,1.01],[6.24,5.56,.87],[6.13,4.29,.68],[6.48,2.41,.63],[5.64,-5.39,.46],[-.28,-4.56,.53],[-5.54,-2.56,.77]]:
		fan(pos(a[0],a[1]+.47)+Vector3.UP*.22,a[2],Color("cbe035"))
	surface(root,"Sprays",toon)

func spot(a):
	var center=a[0]
	grid_start()
	for r in [.0,.32,.64,.89,1.]:
		for i in 18:
			var angle=TAU*i/18.
			var x=center.x+a[1]*cos(angle)*r
			var z=center.z+a[2]*sin(angle)*r
			if center.x>Land.bank(center.z): x=maxf(x,Land.bank(z)+.1)
			else: x=minf(x,Land.far_bank(z)-.1)
			point(Vector3(x,Land.ground(x,z)+.015,z),Color.WHITE,Vector2(r,0.))
		stitch(18,true)



func blossom(p:Vector3,r:float,pink:bool):
	var rot = Basis(Vector3.RIGHT,rng.randf_range(.62,1.14))*Basis(Vector3.UP,rng.randf_range(0.,TAU))
	var petals = Color("ff9cde") if pink else Color("fffdeb")
	var n = 5
	for j in n:
		var angle = TAU*j/n
		var petal = rot*Basis(Vector3.UP,angle)*Basis(Vector3.BACK,.18)
		var q = p+petal*Vector3.RIGHT*r*.568
		lobe(q,Vector3(.58,.222,.452)*r,petals,.0,.014,10,Vector2(.6,.56),petal)
	lobe(p+rot*Vector3.UP*r*.22,Vector3(.384,.26,.384)*r,Color("ffcc47"),.0,.0,12,Vector2(.61,.55),rot)

func bunch(x:float,z:float,r:float,pink:bool,count:int,up:=false):
	var base=pos(x,z,up)
	for i in count:
		var h = TAU*i/count+.62
		var d = Vector3(cos(h)*1.41,0,sin(h)*1.14)*r*(.0 if count==1 else 1.)
		var p = pos(x+d.x,z+d.z,up)
		var s = rng.randf_range(.78,1.16)*r
		var head = p+Vector3.UP*(s*(1.16+.81*rand_height(i)))
		blade(p,(head-p)+Vector3(-1.43*s,-s*.55,0),s*.44,Color("78b23e"),.42)
		blade(p,(head-p)+Vector3(1.55*s,-s*.38,.0),s*.46,Color("adc52d"),.42)
		blade(p,head-p,.17*s,Color("3c8c42"),.26)
		blossom(head,s,pink)
	if count>3: blossom(base+Vector3.UP*2.35*r,r*.88,pink)
	if not up: shadows.append([base+Vector3.RIGHT*r*.44,(1.59 if count==1 else 3.)*r,1.36*r])

func rand_height(i:int):
	return .5+.5*cos(i*2.3)

func shard(base:Vector3,h:float,tilt:float,r:float):
	var turn=Basis(Vector3.BACK,tilt)
	var tip = base+turn*Vector3.UP*h
	var shades = ["9947d3","dc71f6","ae46d8","ed88ff","ae62ec","9c47d3"]
	for i in 6:
		var a = TAU*(i+.22)/6.
		var b = TAU*(i+1.22)/6.
		var q = turn*Vector3(cos(a),0,sin(a))*r
		var t = turn*Vector3(cos(b),0,sin(b))*r
		var upper = base+turn*Vector3.UP*h*.73
		var low = Color("7037ac")
		var top = Color(shades[i])
		var start=v.size()
		point(base+q*.69,low)
		point(base+t*.69,low)
		point(upper+t,top)
		point(upper+q,top)
		quad(start,start+1,start+2,start+3)
		start = v.size()
		point(upper+t,top.lightened(.10))
		point(upper+q,top.lightened(.22))
		point(tip,Color("fff1ff"))
		triangle(start,start+1,start+2)
		for edge in [[base+q*.69,upper+q],[upper+q,upper+t],[upper+q,tip]]:
			var j=v.size()
			var w = (edge[1]-edge[0]).normalized().cross(Vector3(0,.44,.898)).normalized()*clampf(h*.010,.004,.014)
			for p in [edge[0]-w,edge[0]+w,edge[1]+w,edge[1]-w]:
				point(p+q*.038,Color("ffdeff"))
			quad(j,j+1,j+2,j+3)

func crystal(pos0:Vector3,h:float):
	shard(pos0+Vector3(0,-.076,0),h,.115,h*.169)
	shard(pos0+Vector3(.16,-.052,.08)*h,h*.68,-.425,h*.127)
	shard(pos0+Vector3(-.14,-.066,.118)*h,h*.57,.62,h*.105)

func beds():
	for a in [[-4.51,5.13,1.43],[4.92,4.67,1.56],[5.69,-2.16,.83],[-.65,-3.84,.927],[-5.48,-3.36,.91],[-1.14,-6.76,.704]]:
		var higher = a[1]<-6.
		var p = pos(a[0],a[1],higher)
		crystal(p,a[2])
		if not higher: shadows.append([p+Vector3.RIGHT*.11,a[2]*.62,a[2]*.32])
	surface(root,"Quartz",paint)
	for a in [[-4.46,5.42,1.34],[4.92,5.03,1.44],[5.72,-1.92,.74],[-.61,-3.56,1.02],[-5.21,-3.26,.69]]:
		var p=pos(a[0],a[1])
		for i in 7:
			var d=Vector3(cos(TAU*i/7.)*.41,0,sin(TAU*i/7.)*.21)*a[2]
			fan(p+d,rng.randf_range(.23,.47)*a[2],Color("93c537") if i%2 else Color("4c9f49"))
	surface(root,"QuartzFerns",toon)
	for a in [[-3.66,5.58,.14,4],[-3.61,4.89,.089,2],[-2.63,7.01,.135,3],[2.46,7.32,.16,4],[4.13,5.05,.118,3],[5.85,3.01,.13,4],[3.77,-.32,.12,4],[4.13,-.54,.088,2],[5.07,-5.7,.095,3],[-.74,-2.56,.116,4],[-1.57,-1.34,.097,3],[-5.49,-1.95,.13,4]]:
		bunch(a[0],a[1],a[2],true,a[3])
	bunch(-4.65,-5.82,.094,true,4,true)
	bunch(-1.06,-5.94,.104,true,3,true)
	for a in [[-2.95,2.16,.073,2],[-1.81,3.45,.092,1],[-1.57,3.42,.054,1],[-1.16,5.82,.086,3],[.95,5.14,.065,1],[2.43,2.84,.093,2],[2.78,2.93,.077,1],[4.89,1.18,.081,2],[3.66,4.46,.079,1],[1.27,-1.84,.069,2],[1.53,-2.,.058,1],[3.27,-4.41,.069,3],[2.03,-5.42,.067,1],[.16,-4.6,.096,2],[-2.09,.22,.077,1]]:
		bunch(a[0],a[1],a[2],false,a[3])
	surface(root,"Daisies",toon)
	# Small, low-contrast blades leave a clear swathe along the walking line.
	for i in 246:
		var z=rng.randf_range(-6.,7.74)
		var x=rng.randf_range(-6.42,6.88)
		if (x<1.28 and x>-.63 and z<2.82 and z>-.96) or x<Land.bank(z)+.19 or absf(x+.59*z-1.05-.46*cos(1.05*z))<.55: continue
		var p=pos(x,z)
		var r=rng.randf_range(.048,.139)
		var col=Color("f9fc76") if i%3 else Color("a8cf3e")
		for j in [-1,0,1]:
			var d=Vector3(j*.89+.35,.64+.44*cos(j*2.3),.0)*r
			blade(p,d,.237*r,col,.0)
	surface(root,"Grasses",toon)
	for a in [[-6.02,7.42,.65,.79],[-4.56,7.74,.66,.64],[-3.06,8.51,.74,.54],[2.13,8.99,.74,.65],[4.21,8.62,.92,.79],[5.28,7.93,.84,.83],[6.05,7.49,.96,.96],[6.48,6.11,.93,.95]]:
		var p=pos(a[0],a[1])+Vector3.UP*a[2]
		fan(p,a[3],Color("bedf3a"))
	for a in [[-5.67,7.4,.91],[-3.95,8.1,.97],[2.39,8.82,1.06],[3.57,8.76,1.07],[4.96,8.04,1.13],[5.95,7.68,1.31]]:
		var p=pos(a[0],a[1])+Vector3.UP*a[2]
		blossom(p,.173,true)
		blossom(p+Vector3(-.25,-.16,.0),.122,true)
	surface(root,"Foreground",toon)
