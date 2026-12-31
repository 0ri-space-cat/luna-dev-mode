extends RefCounted
## Living electrical geometry. Each branch occupies real 3D space with
## continuous rounded cross-sections, and converges on the actual emitter.
const CYAN=Color("#73c9ff")
const BLUE=Color("#4299e8")
const PALE=Color("#d5f3ff")
const WHITE=Color("#f8fcff")
var branch_count:=0
var spark_count:=0
var core_radius:=0.

func _hash(n:float)->float:
	return fposmod(sin(n*12.9898+78.233)*43758.5453,1.)*2.-1.

func _flicker(seed:float,t:float)->float:
	var k:=floorf(t)
	return lerpf(_hash(seed+k*17.53),_hash(seed+(k+1.)*17.53),smoothstep(0.,1.,t-k))

func _line(art:Node3D,points:PackedVector3Array,width:float,color:Color,taper:=true,rounded:=false):
	if rounded and points.size()>2:
		var bent:=PackedVector3Array([points[0]])
		for i in range(1,points.size()-1):
			var before:=points[i].lerp(points[i-1],.17)
			var after:=points[i].lerp(points[i+1],.17)
			bent.append(before)
			bent.append((before+after)*.25+points[i]*.50)
			bent.append(after)
		bent.append(points[-1])
		points=bent
	if points.size()<2:return
	var widths:=PackedVector2Array()
	var colors:=PackedColorArray()
	for i in points.size():
		var u:=float(i)/float(points.size()-1)
		var strength:=1.
		if taper:strength=lerpf(1.,.29,pow(u,2.4))
		strength*=.85+.22*absf(sin(i*3.71+points[0].length()*7.8))
		widths.append(Vector2.ONE*maxf(.0015,width*strength))
		colors.append(color.lerp(WHITE,.28*sin(PI*u)))
	art._tube(art.solid,points,widths,colors,8)

func _sphere(art:Node3D,center:Vector3,radius:float):
	# A truly closed, rounded core. No billboard, no painted disc.
	const LAT:=12
	const LON:=24
	var vertices:=PackedVector3Array();var normals:=PackedVector3Array();var colors:=PackedColorArray()
	for i in LAT+1:
		var lat:=PI*float(i)/LAT
		for j in LON:
			var lng:=TAU*float(j)/LON
			var n:=Vector3(sin(lat)*cos(lng),cos(lat),sin(lat)*sin(lng))
			vertices.append(center+n*radius)
			normals.append(n)
			colors.append(PALE.lerp(WHITE,smoothstep(-.8,.7,n.dot(Vector3(-.25,.78,.58)))))
	for i in LAT:
		for j in LON:
			var a:=i*LON+j;var b:=i*LON+(j+1)%LON
			var c:=a+LON;var d:=b+LON
			art._triangle(art.solid,vertices[a],vertices[c],vertices[b],normals[a],normals[c],normals[b],colors[a],colors[c],colors[b])
			art._triangle(art.solid,vertices[b],vertices[c],vertices[d],normals[b],normals[c],normals[d],colors[b],colors[c],colors[d])

func ball(art:Node3D,a:Vector3,b:Vector3):
	branch_count=0;spark_count=0
	var span:=a.distance_to(b);var axis:=a.direction_to(b);var frame:Basis=art._frame(axis)
	var time:float=art.now
	var radius:=minf(.173,span*.34)*(.97+.035*sin(time*31.))
	core_radius=radius
	var center:=b-axis*radius*1.22
	_sphere(art,center,radius)
	# Surface-following electrical filaments: each crooked arc adheres to
	# the sphere along a different curved meridian, never a generic trail.
	for i in 7:
		var theta:=i*2.399+time*(4.4 if i%2==0 else -3.2)
		var x:=frame.x*cos(theta)+frame.y*sin(theta)
		var y:Vector3=axis*cos(theta*.37)+frame.y*sin(theta*.37)
		y=(y-x*y.dot(x)).normalized()
		var z:=x.cross(y).normalized()
		var points:=PackedVector3Array()
		for j in 10:
			var u:=float(j)/9.
			var angle:=theta*.4+u*lerpf(2.4,4.0,float(i%3)/2.)
			var zig:=.13*_flicker(float(i*100+j*7),time*23.)
			var n:Vector3=(x*cos(angle)+y*sin(angle)+z*zig).normalized()
			points.append(center+n*(radius*(1.07+.10*sin(u*PI))))
		_line(art,points,maxf(.004,radius*.082),CYAN if i%2==0 else BLUE,false)
		branch_count+=1
	# Tiny disconnected lightning strokes leap off the charged surface.
	for i in 7:
		var ph:=i*2.399+time*11.
		var dir:Vector3=(frame.x*cos(ph)+frame.y*sin(ph)+axis*_flicker(float(i+24),time*17.)*.9).normalized()
		var from:=center+dir*radius*1.13
		var off:=frame.x*sin(ph*1.4)+frame.y*cos(ph*1.7)
		var tip:=from+dir*radius*(.29+.40*absf(_flicker(float(i+8),time*26.)))+off*radius*.23
		var kink:=from.lerp(tip,.48)-off*radius*.17
		_line(art,PackedVector3Array([from,kink,tip]),maxf(.003,radius*.074),PALE if i%3==0 else CYAN)
		spark_count+=1

func fan(art:Node3D,a:Vector3,b:Vector3):
	branch_count=0;spark_count=0;core_radius=0.
	var span:=a.distance_to(b);var axis:=a.direction_to(b);var frame:Basis=art._frame(axis)
	if span<.005:return
	var time:float=art.now
	var breadth:=minf(.78,span*.27)
	var jitter:=minf(.135,span*.078)
	var thick:=minf(.041,span*.075)
	# A very short charged knot, at the exact emitter, joins the branches.
	_sphere(art,a+axis*minf(.045,span*.05),minf(.052,span*.09))
	for i in 5:
		var az:=.13+float(i-1)*TAU/4.+.14*sin(time*9.+float(i)*2.1)
		var radial:Vector3=frame.x*cos(az)+frame.y*sin(az)
		var length:float=1. if i==0 else [.88,.76,.95,.83][i-1]
		var spread:float=.15 if i==0 else [.87,.90,.96,1.][i-1]
		var points:=PackedVector3Array()
		var count:=15
		for j in count+1:
			var t:=float(j)/count
			var reach:=span*length*t
			var envelope:=smoothstep(0.,.20,t)*(1.-.15*smoothstep(.87,1.,t))
			var lateral:=radial*breadth*spread*pow(t,.95)
			var kink:Vector3=frame.x*_flicker(21.3*i+11.7*j,time*23.)+frame.y*_flicker(74.1*i+18.2*j,time*23.+.37)
			if i==0 and j==count:lateral=Vector3.ZERO;kink=Vector3.ZERO
			points.append(a+axis*reach+lateral+kink*jitter*envelope)
		_line(art,points,thick*(1. if i==0 else .78+.10*float(i%2)),WHITE if i%2==0 else PALE,true,true)
		branch_count+=1
		# Secondary branches originate on the parent tube, fork at varied
		# distances, and always reach farther in the overall aim direction.
		for j in [5,10]:
			var base:Vector3=points[j]
			var off:Vector3=(radial*.77+frame.x*sin(az+float(j))*.54+frame.y*cos(az+float(j))*.49).normalized()
			var fork:=minf(span*.25,.55)*(.78+.14*float(j%3))
			var tip:=base+axis*fork+off*breadth*.53
			var upper:float=clampf((tip-a).dot(axis),0.,span)
			tip=tip+axis*(upper-(tip-a).dot(axis))
			var mid:=base.lerp(tip,.45)+frame.x*_flicker(float(i*13+j),time*29.)*jitter*.65
			var bend:=base.lerp(tip,.75)+frame.y*_flicker(float(i*11+j+8),time*27.)*jitter*.56
			_line(art,PackedVector3Array([base,mid,bend,tip]),thick*.50,PALE,true,true)
			branch_count+=1

func contact(art:Node3D,at:Vector3,normal:Vector3,age:float,life:float):
	branch_count=0;spark_count=0;core_radius=0.
	var n:=normal.normalized() if not normal.is_zero_approx() else Vector3.UP
	var f:Basis=art._frame(n)
	var fade:=1.-smoothstep(life*.30,life,age)
	if fade<.02:return
	# Small intermittent crawling surface arcs; fixed anchor follows the
	# impacted collider (world point for terrain). No radial explosion.
	var center:=at+n*.055
	for i in 7:
		var theta:=i*2.399+.35*sin(age*12.+i)
		var dir:Vector3=f.x*cos(theta)+f.y*sin(theta)
		var side:Vector3=n.cross(dir)
		var length:=.15+.18*absf(_flicker(float(i*31),age*16.))
		var strength:=fade*(.65+.35*absf(sin(age*19.+i*2.4)))
		var points:=PackedVector3Array()
		for j in 6:
			var u:=float(j)/5.
			var jerk:float=_flicker(float(i*42+j*17),age*20.)*length*.17*sin(PI*u)
			points.append(center+dir*(u*length)+side*jerk+n*(.015+.065*sin(PI*u)))
		_line(art,points,.022*strength,PALE if i%2==0 else CYAN)
		branch_count+=1
