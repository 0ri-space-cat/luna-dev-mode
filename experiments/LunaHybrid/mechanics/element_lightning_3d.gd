extends RefCounted
## Living electrical geometry. Each branch occupies real 3D space with
## continuous rounded cross-sections, and converges on the actual emitter.
const CYAN=Color("#88acff")
const BLUE=Color("#7760ea")
const PALE=Color("#cebdff")
const WHITE=Color("#f8fcff")
var branch_count:=0
var spark_count:=0
var core_radius:=0.

func _hash(n:float)->float:
	return fposmod(sin(n*12.9898+78.233)*43758.5453,1.)*2.-1.

func _flicker(seed:float,t:float)->float:
	var k:=floorf(t)
	return lerpf(_hash(seed+k*17.53),_hash(seed+(k+1.)*17.53),smoothstep(0.,1.,t-k))

func _line(art:Node3D,points:PackedVector3Array,width:float,color:Color,taper:=true):
	if points.size()<2:return
	var widths:=PackedVector2Array()
	var colors:=PackedColorArray()
	for i in points.size():
		var u:=float(i)/float(points.size()-1)
		var strength:=1.
		if taper:strength=lerpf(1.,.29,pow(u,2.4))
		strength*=.85+.22*absf(sin(i*3.71+points[0].length()*7.8))
		widths.append(Vector2.ONE*maxf(.0015,width*strength))
		var current:=smoothstep(.69,1.,sin(u*9.-art.now*19.))
		colors.append(color.lerp(WHITE,.17*sin(PI*u)+.62*current))
	art._tube(art.solid,points,widths,colors,8)

func _sphere(art:Node3D,center:Vector3,radius:float,charged:=false):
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
			colors.append(Color.WHITE if charged else PALE.lerp(WHITE,smoothstep(-.8,.7,n.dot(Vector3(-.25,.78,.58)))))
	for i in LAT:
		for j in LON:
			var a:=i*LON+j;var b:=i*LON+(j+1)%LON
			var c:=a+LON;var d:=b+LON
			art._triangle(art.solid,vertices[a],vertices[c],vertices[b],normals[a],normals[c],normals[b],colors[a],colors[c],colors[b])
			art._triangle(art.solid,vertices[b],vertices[c],vertices[d],normals[b],normals[c],normals[d],colors[b],colors[c],colors[d])

func _soft_plasma(art:Node3D,center:Vector3,extent:Vector3,color:Color,seed:float):
	# A translucent, gently breathing 3D volume; the actual vapor shader
	# attenuates the silhouette, rather than drawing a solid colored rim.
	const LAT:=10
	const LON:=20
	var pos:=PackedVector3Array();var norms:=PackedVector3Array()
	for i in LAT+1:
		var lat:=PI*float(i)/LAT
		for j in LON:
			var a:=TAU*float(j)/LON
			var n:=Vector3(sin(lat)*cos(a),cos(lat),sin(lat)*sin(a))
			var shimmer:=1.+.055*sin(a*3.+seed)*sin(lat)+.036*cos(lat*4.-seed+2.*a)
			pos.append(center+n*extent*shimmer);norms.append(n)
	for i in LAT:
		for j in LON:
			var a:=i*LON+j;var b:=i*LON+(j+1)%LON;var c:=a+LON;var d:=b+LON
			art._triangle(art.vapor,pos[a],pos[c],pos[b],norms[a],norms[c],norms[b],color,color,color)
			art._triangle(art.vapor,pos[b],pos[c],pos[d],norms[b],norms[c],norms[d],color,color,color)

func ball(art:Node3D,a:Vector3,b:Vector3):
	branch_count=0;spark_count=0
	var axis:=a.direction_to(b)
	var frame:Basis=art._frame(axis)
	var time:float=art.now
	var radius:=minf(.225,a.distance_to(b)*.36)
	core_radius=radius
	var center:=b-axis*radius*1.28
	# Keep the ball opaque. Only the thin outer field is translucent.
	var halo:=Color("#80dfff");halo.a=.085
	_soft_plasma(art,center,Vector3.ONE*radius*1.14,halo,time*8.)
	_sphere(art,center,radius,true)
	# Tilted great circles carry short broken discharges. Project every kink
	# back onto the sphere so the far half disappears behind the white core.
	var charge:=floorf(time*18.)
	for i in 6:
		var az:=TAU*i/6.+time*3.2
		var pole:Vector3=frame.x*cos(az)+frame.y*sin(az)
		var equator:=axis.cross(pole)
		var meridian:=axis.rotated(equator,.48)
		var normal:=meridian.cross(equator)
		var phase:=time*(9.+i*.65)+i*2.4
		var path:=PackedVector3Array()
		for j in 12:
			var angle:=phase+(.182 if i%2==0 else .145)*j
			var radial:=meridian*cos(angle)+equator*sin(angle)
			var kink:=.18*_hash(i*79.+j*23.+charge*5.)
			path.append(center+(radial+normal*kink).normalized()*radius*1.052)
		_line(art,path,radius*(.087 if i%2==0 else .053),Color("#5344bc") if i%2==0 else Color("#267fe6"))
		branch_count+=1
		for j in [3,7]:
			var d:Vector3=(path[j]-center).normalized()
			var sign_y:=1. if j==3 else -1.
			var tip:Vector3=(d+normal*sign_y*.35).normalized()
			var bend:Vector3=(d+normal*sign_y*.20+d.cross(normal)*.11).normalized()
			_line(art,PackedVector3Array([path[j],center+bend*radius*1.065,center+tip*radius*1.04]),radius*.043,Color("#438ee8"))
			spark_count+=1

func fan(art:Node3D,a:Vector3,b:Vector3):
	branch_count=0;spark_count=0;core_radius=0.
	var span:=a.distance_to(b);var axis:=a.direction_to(b);var frame:Basis=art._frame(axis)
	if span<.005:return
	# Replace the entire discharge every 1/15 s. Both anchors still follow
	# the live world each frame. Keep brightness continuous, with no strobe.
	var flash:=floorf(art.now*15.)*131.
	var breadth:=minf(.78,span*.27)
	var jitter:=minf(.22,span*.078)
	var thick:=minf(.038,span*.061)
	# A very short charged knot, at the exact emitter, joins the branches.
	_sphere(art,a+axis*minf(.045,span*.05),minf(.052,span*.09))
	for i in 5:
		var az:=.13+float(i-1)*TAU/4.+.41*_hash(flash+float(i)*2.1)
		var radial:Vector3=frame.x*cos(az)+frame.y*sin(az)
		var length:float=1. if i==0 else [.67,.88,.79,.97][i-1]
		var spread:float=.15 if i==0 else [.71,.78,.85,.66][i-1]
		var points:=PackedVector3Array()
		var count:=16
		for j in count+1:
			var t:=float(j)/count
			var reach:=span*length*t
			var envelope:=smoothstep(0.,.20,t)*(1.-.15*smoothstep(.87,1.,t))
			var lateral:=radial*breadth*spread*pow(t,.95)
			var kink:Vector3=frame.x*_hash(flash+21.3*i+11.7*j)+frame.y*_hash(flash+74.1*i+18.2*j+.37)
			if i==0 and j==count:lateral=Vector3.ZERO;kink=Vector3.ZERO
			points.append(a+axis*reach+lateral+kink*jitter*envelope)
		_line(art,points,thick*(1. if i==0 else .32+.17*float(i%2)),WHITE if i==0 else (CYAN if i%2==0 else PALE))
		branch_count+=1
		# Secondary branches originate on the parent tube, fork at varied
		# distances, and always reach farther in the overall aim direction.
		for j in [3+i%3,10+i%2]:
			var base:Vector3=points[j]
			var off:Vector3=(radial*.77+frame.x*sin(az+float(j))*.54+frame.y*cos(az+float(j))*.49).normalized()
			var fork:=minf(span*.25,.55)*(.78+.14*float(j%3))
			var tip:=base+axis*fork+off*breadth*.53
			var upper:float=clampf((tip-a).dot(axis),0.,span)
			tip=tip+axis*(upper-(tip-a).dot(axis))
			var mid:=base.lerp(tip,.45)+frame.x*_hash(flash+float(i*13+j))*jitter*.65
			var bend:=base.lerp(tip,.75)+frame.y*_hash(flash+float(i*11+j+8))*jitter*.56
			_line(art,PackedVector3Array([base,mid,bend,tip]),thick*(.32 if i==0 else .18),PALE)
			branch_count+=1

func _surface_hit(art:Node3D,point:Vector3,n:Vector3,rid:RID=RID())->Dictionary:
	var query:=PhysicsRayQueryParameters3D.create(point+n*.16,point-n*.23,1|4|8)
	var hit:=art.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or (rid.is_valid() and hit.rid!=rid):return {}
	if (hit.normal as Vector3).dot(n)<.26:return {}
	return hit

func _surface_point(art:Node3D,point:Vector3,n:Vector3,rid:RID,ground:bool)->Vector3:
	var h:=_surface_hit(art,point,n,rid)
	# Terrain crackles must stick to actually struck terrain, and never
	# extend unsupported over an edge. A curved fauna collider may end
	# beside the visible ear/fur, so keep its tiny crackles on that tangent.
	if h.is_empty():return Vector3.INF if ground and rid.is_valid() else point+n*.070
	return (h.position as Vector3)+(h.normal as Vector3)*(.014 if ground else .070)

func contact(art:Node3D,at:Vector3,normal:Vector3,age:float,life:float):
	branch_count=0;spark_count=0;core_radius=0.
	var n:=normal.normalized() if not normal.is_zero_approx() else Vector3.UP
	var f:Basis=art._frame(n)
	var fade:=1.-smoothstep(life*.23,life,age)
	if fade<.02:return
	var hit:=_surface_hit(art,at,n)
	var rid:RID=hit.get("rid",RID())
	var ground:bool=n.y>.65
	if not hit.is_empty() and hit.collider is RigidBody3D:ground=false
	# Distributed little micro-arcs. They flash and branch in-place
	# across the struck patch, not seven arms emanating from one center.
	var radius:=.23 if ground else .17
	for i in 8:
		var pos_dir:=float(i)*2.399+_hash(float(i+11))*.29
		var patch:Vector3=at+(f.x*cos(pos_dir)+f.y*sin(pos_dir))*radius*(.32+.67*absf(_hash(float(i*17+2))))
		var angle:=_hash(float(i*31+22))*PI+.28*_flicker(float(i*15+11),age*22.)
		var dir:Vector3=f.x*cos(angle)+f.y*sin(angle)
		var side:=n.cross(dir).normalized()
		var length:float=(.090+.070*absf(_flicker(float(i*31),age*27.)))*(.92 if not ground else 1.)
		var strength:=fade*(.46+.54*absf(_flicker(float(i*41+8),age*31.)))
		var points:=PackedVector3Array()
		for j in 5:
			var u:=float(j)/4.
			var jerk:=signf(sin(float(j)*2.4+i*3.1+floorf(age*23.)))*length*.16*sin(PI*u)
			var p:=_surface_point(art,patch+dir*(u-.5)*length+side*jerk,n,rid,ground)
			if not p.is_finite():break
			points.append(p)
		if points.size()<3:continue
		_line(art,points,maxf(.002,.018*strength),PALE if i%2==0 else CYAN,true)
		branch_count+=1
		# A few short local split-off cracks, both ends staying on the
		# surface. Their tiny span and constant elevation avoid tentacles.
		if i%2==0 and points.size()>=4:
			var base:Vector3=points[2]
			var tip:=_surface_point(art,base+side*length*.33+dir*length*.13,n,rid,ground)
			var mid:=_surface_point(art,base.lerp(tip,.46)+dir*length*.11,n,rid,ground) if tip.is_finite() else Vector3.INF
			if tip.is_finite() and mid.is_finite():
				_line(art,PackedVector3Array([base,mid,tip]),maxf(.002,.011*strength),PALE)
				spark_count+=1
