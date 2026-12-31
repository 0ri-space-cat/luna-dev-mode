extends Node3D
## Cosmetic local landing reactions for the three elemental stances.
## The source is meadow.magic_landed: no spell casts, hit tests against
## creatures, damage, movement, mana or gameplay collision is added here.
const ART=preload("res://mechanics/element_landing_3d.gdshader")
const DURATIONS:=[.66,.86,.54]
const ICE:=[Color("#72b8f5"),Color("#c1f3ff"),Color("#89d9f9"),Color("#e7fbff"),Color("#699bdf"),Color("#a1d9ff")]
const LIGHT=Color("#f4fcff")
const BLUE=Color("#80d0ff")
var kind:=-1
var age:=0.
var duration:=0.
var size_value:=1.
var solid:ImmediateMesh
var smoke:ImmediateMesh
var solid_node:MeshInstance3D
var smoke_node:MeshInstance3D
var vertices:=0
var smoke_vertices:=0
var drawable:=false

func start_landing(element:int,at:Vector3,s:float):
	if element not in [0,1,2]:queue_free();return
	kind=element;duration=DURATIONS[kind];size_value=clampf(s,.55,1.55)
	global_position=at
	name="ElementLanding%d"%kind;add_to_group("element_landing_fx")
	solid_node=_make_mesh(kind);solid=solid_node.mesh
	if kind==0:smoke_node=_make_mesh(3);smoke=smoke_node.mesh
	_rebuild()

func _make_mesh(material_kind:int)->MeshInstance3D:
	var n:=MeshInstance3D.new();n.mesh=ImmediateMesh.new()
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m:=ShaderMaterial.new();m.shader=ART;m.set_shader_parameter("kind",material_kind)
	n.material_override=m;add_child(n)
	return n

func _physics_process(dt:float):
	if kind<0:return
	age+=dt
	if age>=duration:queue_free();return
	_rebuild()

func _rebuild():
	vertices=0;smoke_vertices=0;drawable=false
	solid.clear_surfaces();solid.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	if is_instance_valid(smoke):smoke.clear_surfaces();smoke.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	match kind:
		0:_fire()
		1:_ice()
		2:_lightning()
	if vertices>0:solid.surface_end();solid_node.show()
	else:solid.clear_surfaces();solid_node.hide()
	if is_instance_valid(smoke):
		if smoke_vertices>0:smoke.surface_end();smoke_node.show()
		else:smoke.clear_surfaces();smoke_node.hide()
	drawable=vertices+smoke_vertices>0

func _floor(p:Vector3)->Vector3:
	# Art hugs the real supporting surface, rather than a screen ring.
	# Skip an outer arc/crystal over the edge or much lower terrain.
	var w:=global_position+p
	var q:=PhysicsRayQueryParameters3D.create(w+Vector3.UP*.43*size_value,w-Vector3.UP*.38*size_value,1)
	var hit:=get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or hit.normal.y<.60:return Vector3.INF
	var pos:Vector3=hit.position
	return pos-global_position+Vector3.UP*.018

func _direction(angle:float)->Vector3:return Vector3(cos(angle),0.,sin(angle))

func _frame_x(axis:Vector3)->Vector3:
	return axis.cross(Vector3.UP if absf(axis.y)<.94 else Vector3.FORWARD).normalized()

func _vert(mesh:ImmediateMesh,p:Vector3,n:Vector3,c:Color):
	mesh.surface_set_normal(n);mesh.surface_set_color(c);mesh.surface_add_vertex(p)
	if mesh==solid:vertices+=1
	else:smoke_vertices+=1

func _tri(mesh:ImmediateMesh,a:Vector3,b:Vector3,c:Vector3,na:Vector3,nb:Vector3,nc:Vector3,ca:Color,cb:Color,cc:Color):
	_vert(mesh,a,na,ca);_vert(mesh,b,nb,cb);_vert(mesh,c,nc,cc)

func _tube(mesh:ImmediateMesh,points:PackedVector3Array,radii:PackedVector2Array,inks:PackedColorArray,slices:=8):
	if points.size()<2:return
	var p:=PackedVector3Array();var n:=PackedVector3Array()
	var last:=Vector3.ZERO
	for i in points.size():
		var axis:Vector3=(points[mini(i+1,points.size()-1)]-points[maxi(i-1,0)]).normalized()
		if axis.is_zero_approx():axis=Vector3.UP
		var x:=last-axis*last.dot(axis)
		if x.length_squared()<.001:x=_frame_x(axis)
		x=x.normalized();last=x
		var y:=axis.cross(x).normalized()
		for j in slices:
			var a:=TAU*float(j)/slices
			p.append(points[i]+x*cos(a)*radii[i].x+y*sin(a)*radii[i].y)
			n.append((x*cos(a)+y*sin(a)).normalized())
	for i in points.size()-1:
		for j in slices:
			var a:=i*slices+j;var b:=i*slices+(j+1)%slices
			var c:=a+slices;var d:=b+slices
			_tri(mesh,p[a],p[c],p[b],n[a],n[c],n[b],inks[i],inks[i+1],inks[i])
			_tri(mesh,p[b],p[c],p[d],n[b],n[c],n[d],inks[i],inks[i+1],inks[i+1])
	for i in [0,points.size()-1]:
		var axis:Vector3=(points[0]-points[1]).normalized() if i==0 else(points[-1]-points[-2]).normalized()
		for j in slices:
			var a:int=i*slices+j;var b:int=i*slices+(j+1)%slices
			_tri(mesh,points[i],p[a],p[b],axis,axis,axis,inks[i],inks[i],inks[i])

func _ellipsoid(mesh:ImmediateMesh,center:Vector3,ext:Vector3,ink:Color,seed:float):
	const LAT:=9
	const LON:=14
	var pts:=PackedVector3Array();var normals:=PackedVector3Array()
	for i in LAT+1:
		var lat:=PI*float(i)/LAT
		for j in LON:
			var a:=TAU*float(j)/LON
			var d:=Vector3(cos(a)*sin(lat),cos(lat),sin(a)*sin(lat))
			var r:=1.+.11*sin(3.*a+seed)*sin(lat)*sin(lat)+.065*cos(4.*lat+seed)
			pts.append(center+d*ext*r);normals.append(d)
	for i in LAT:
		for j in LON:
			var a:=i*LON+j;var b:=i*LON+(j+1)%LON;var c:=a+LON;var d:=b+LON
			_tri(mesh,pts[a],pts[c],pts[b],normals[a],normals[c],normals[b],ink,ink,ink)
			_tri(mesh,pts[b],pts[c],pts[d],normals[b],normals[c],normals[d],ink,ink,ink)

func _fire():
	var u:=clampf(age/duration,0.,1.);var s:=size_value
	var spread:=.15+.89*smoothstep(0.,.77,u)
	var fade:=1.-smoothstep(.46,1.,u)
	# Join the tongues into four overlapping rolling fire fronts, not
	# separate orange droplets. These broad, low, rounded ribbons travel
	# outward over the real support as one short-lived ring.
	var ring_life:=smoothstep(0.,.10,u)*fade*(1.-smoothstep(.27,.53,u))
	for sector in 4:
		if ring_life<.025:break
		var points:=PackedVector3Array();var widths:=PackedVector2Array();var ink:=PackedColorArray()
		for j in 17:
			var t:=float(j)/16.
			var angle:=float(sector)*PI*.5+t*1.49+.025*sin(age*12.+float(sector))
			var d:=_direction(angle)
			var ground:=_floor(d*spread*s*(1.+.065*sin(t*4.4+age*18.+sector)))
			if not ground.is_finite():continue
			points.append(ground+Vector3.UP*(.03+.032*sin(t*PI))*s)
			var amount:=ring_life*(.43+.57*sin(t*PI))
			widths.append(Vector2.ONE*maxf(.0015,.095*s*amount)*Vector2(1.40,.54))
			var color:=Color("#e1491f").lerp(Color("#ffa133"),.5+.5*sin(t*8.+age*15.+sector))
			color.a=fade*(1.-smoothstep(.24,.56,u));ink.append(color)
		if points.size()>=2:_tube(solid,points,widths,ink,10)
	# Outward rolling crown of asymmetric overlapping flame tongues.
	for i in 16:
		var phi:=float(i)*TAU/16.+.072*sin(i*2.7+age*12.)
		var d:=_direction(phi);var t:=Vector3.UP.cross(d)
		var base:=_floor(d*spread*s*(.93+.09*sin(i*3.1)))
		if not base.is_finite():continue
		var life:=smoothstep(0.,.12,u)*fade*(.78+.22*sin(i*2.1+age*20.))
		var tall:=(.32+.14*sin(i*2.5+age*18.))*s*life
		var points:=PackedVector3Array();var r:=PackedVector2Array();var col:=PackedColorArray()
		for j in 8:
			var h:=float(j)/7.
			points.append(base+d*(.06+.23*h*h)*s*life+t*sin(h*PI+age*11.+i)*.055*s*life+Vector3.UP*(.012+tall*h))
			var w:=maxf(.0015,.145*s*life*(.50+.70*sin(h*PI))*pow(1.-h,.72))
			r.append(Vector2(w,w*.72))
			var color:=Color("#ee5227").lerp(Color("#ffcf42"),smoothstep(.10,.60,h)).lerp(Color("#fff29a"),smoothstep(.55,1.,h))
			color.a=fade
			col.append(color)
		_tube(solid,points,r,col,10)
	# A few low smoke rolls trail the fiery wave. They drift and
	# dissolve instead of turning the landing into a lingering hazard.
	for i in 10:
		var phi:=i*TAU/10.+.17+.12*sin(i*2.8)
		var d:=_direction(phi);var side:=Vector3.UP.cross(d)
		var base:=_floor(d*maxf(.12,spread-.10)*s)
		if not base.is_finite():continue
		var life:=smoothstep(.02,.23,u)*(1.-smoothstep(.55,1.,u))
		var a:=Color("#70606d");a.a=life*.54
		var radius:=(.070+.10*u)*s*life
		var center:=base+d*.13*u*s+side*.06*sin(i*4.1+age*9.)*s+Vector3.UP*(.055+.66*u+.08*sin(i*2.1)*u)*s
		_ellipsoid(smoke,center,Vector3(radius*1.14,radius*1.25,radius),a,float(i)*2.1)
		var lighter:=Color("#8b7683");lighter.a=life*.43
		if i%2==0:_ellipsoid(smoke,center+side*radius*.61+Vector3.UP*radius*.38,Vector3.ONE*radius*.57,lighter,float(i)*3.9)

func _crystal(at:Vector3,d:Vector3,h:float,radius:float,alpha:float,seed:int):
	if h<.006 or radius<.002:return
	var axis:Vector3=(Vector3.UP+d*.38).normalized()
	var x:=_frame_x(axis);var y:=axis.cross(x).normalized()
	var base:=PackedVector3Array();var shoulder:=PackedVector3Array()
	const FACES:=6
	for i in FACES:
		var a:=TAU*float(i)/FACES+seed*.4
		var radial:=x*cos(a)+y*sin(a)
		base.append(at+radial*radius*.68)
		shoulder.append(at+axis*h*.63+radial*radius)
	var tip:=at+axis*h
	for i in FACES:
		var j: int=(i+1)%FACES
		var face:Vector3=(base[j]-base[i]).cross(shoulder[i]-base[i]).normalized()
		var color:Color=ICE[(i+seed)%ICE.size()];color.a=alpha
		var highlight:Color=color.lerp(Color("#eafaff"),.55);highlight.a=alpha
		_tri(solid,base[i],base[j],shoulder[i],face,face,face,color,color,highlight)
		_tri(solid,base[j],shoulder[j],shoulder[i],face,face,face,color,highlight,highlight)
		var apex_normal:Vector3=(shoulder[j]-shoulder[i]).cross(tip-shoulder[i]).normalized()
		_tri(solid,shoulder[i],shoulder[j],tip,apex_normal,apex_normal,apex_normal,highlight,highlight,highlight)
		_tri(solid,at,base[j],base[i],-axis,-axis,-axis,color,color,color)

func _rod(a:Vector3,b:Vector3,r:float,c:Color):
	var widths:=PackedVector2Array([Vector2.ONE*r,Vector2.ONE*r*.78])
	_tube(solid,PackedVector3Array([a,b]),widths,PackedColorArray([c,c]),6)

func _ice():
	var u:=clampf(age/duration,0.,1.);var s:=size_value
	var vanish:=1.-smoothstep(.55,1.,u)
	for i in 11:
		var angle:=i*TAU/11.+.09*sin(i*2.6)
		var d:=_direction(angle)
		var distance:=.35+.47*float(i%3)/2.
		var at:=_floor(d*distance*s)
		if not at.is_finite():continue
		var delay:=.055+distance*.21
		var rise:=smoothstep(delay,delay+.16,u)*vanish
		var h:=(.23+.055*float(i%4))*s*rise
		var r:=(.075+.013*float(i%3))*s*rise
		_crystal(at,d,h,r,vanish,i)
		# Two smaller bevels alternate around the major radial shards.
		for j in [-1,1]:
			var side:=Vector3.UP.cross(d)*float(j)
			_crystal(at+side*.085*s,d*.50+side*.75,h*(.50+.08*float(j+1)),r*.56,vanish,i+j+2)
	# A few six-point snow crystals sparkle low around the crystal bloom.
	for i in 6:
		var phi:=i*TAU/6.+.42+age*.64
		var d:=_direction(phi);var p:=_floor(d*(.27+.79*smoothstep(.04,.8,u))*s)
		if not p.is_finite():continue
		p+=Vector3.UP*(.04+.10*sin(u*PI))*s
		var r:=.12*s*(.52+.48*sin(u*PI))
		var a:=Color("#dcfaff");a.a=sin(PI*u)*vanish
		for j in 6:
			var dir:=_direction(float(j)*TAU/6.+phi)
			var q:=p+dir*r
			_rod(p,q,.009*s,a)
			var arm:=p+dir*r*.65
			for turn in [-1,1]:
				var fork:=dir.rotated(Vector3.UP,float(turn)*.92)
				_rod(arm,arm+fork*r*.26,.006*s,a)

func _lightning():
	var u:=clampf(age/duration,0.,1.);var s:=size_value
	var fade:=1.-smoothstep(.48,1.,u)
	var drift:=.12+.66*smoothstep(0.,.85,u)
	for i in 8:
		var phi:=i*TAU/8.+.12*sin(age*12.+i)
		var d:=_direction(phi);var side:=Vector3.UP.cross(d)
		var start:=_floor(d*drift*s)
		var reach:=(.36+.24*absf(sin(i*1.8)))*s
		var end:=_floor(d*(drift*s+reach))
		if not start.is_finite() or not end.is_finite():continue
		var glow:=(.66+.34*absf(sin(i*4.1+age*31.)))*fade
		var p:=PackedVector3Array();var r:=PackedVector2Array();var colors:=PackedColorArray()
		for j in 7:
			var t:=float(j)/6.
			var jitter:=signf(sin(j*2.72+i*3.7+age*24.))*(.045+.030*absf(sin(j*7.1+i+age*19.)))*s*sin(t*PI)
			p.append(start.lerp(end,t)+side*jitter+Vector3.UP*(.025+.055*sin(t*PI))*s)
			r.append(Vector2.ONE*maxf(.0017,.026*s*glow*(.5+.5*sin(t*PI))))
			var c:Color=LIGHT.lerp(BLUE,.23*float(i%3));c.a=fade
			colors.append(c)
		_tube(solid,p,r,colors,8)
		# A tiny fork crawling sideways, not a rising projectile or blast.
		var q:Vector3=p[3]+d*.14*s+side*(.10 if i%2==0 else -.10)*s
		_tube(solid,PackedVector3Array([p[3],p[3].lerp(q,.53)+side*.033*s,q]),PackedVector2Array([r[3]*.56,r[3]*.36,Vector2.ONE*.002]),PackedColorArray([colors[3],colors[3],colors[3]]),6)
