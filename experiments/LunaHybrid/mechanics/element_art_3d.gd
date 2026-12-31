extends Node3D
## Fully spatial closed geometry. No textures/quads, camera-facing billboards,
## or screen projections. These solids use the actual wand ray and collision
## stop planes. The gameplay hit tests and mana remain in SpatialMechanics.
const SOLID=preload("res://mechanics/element_art_3d.gdshader")
const VAPOR=preload("res://mechanics/element_vapor_3d.gdshader")
const FIRE_RED=Color("#e83640")
const FIRE_ORANGE=Color("#ff8536")
const FIRE_GOLD=Color("#ffcf52")
const FIRE_LIGHT=Color("#fff4b1")
const SMOKE_DARK=Color("#4f3d48")
const SMOKE_LIGHT=Color("#8c7471")
const ICE_COLORS=[Color("#58b8e4"),Color("#98eff7"),Color("#8795e9"),Color("#e0fcff"),Color("#65d9df"),Color("#b7c8f6")]
var camera:Camera3D # Setup API retained; geometry itself never depends on it.
var pool:Array[MeshInstance3D]=[]
var solid:ImmediateMesh
var vapor:ImmediateMesh
var drawn_start:=Vector3.ZERO
var drawn_end:=Vector3.ZERO
var drawn_axis:=Vector3.BACK
var drawable:=false
var now:=0.
var solid_vertices:=0
var vapor_vertices:=0
var cloud_bank:Dictionary={}
var crystal_bank:Dictionary={}
var flake_shape:ImmediateMesh
var cloud_nodes:Array[MeshInstance3D]=[]
var particle_nodes:Array[MeshInstance3D]=[]
var cloud_used:=0
var particle_used:=0
var clip_begin:=Vector3.ZERO
var clip_finish:=Vector3.ZERO
var effect_kind:=0


func setup(view:Camera3D):
	camera=view
	for shader in [SOLID,VAPOR]:
		var n:=MeshInstance3D.new();n.mesh=ImmediateMesh.new()
		n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m:=ShaderMaterial.new();m.shader=shader;n.material_override=m
		add_child(n);n.top_level=true;n.global_transform=Transform3D.IDENTITY
		pool.append(n);n.hide()
	solid=pool[0].mesh;vapor=pool[1].mesh

func _begin(kind:int,a:Vector3,b:Vector3,clip_start:Vector3,clip_end:Vector3):
	drawn_start=a;drawn_end=b;drawn_axis=a.direction_to(b)
	drawable=false;solid_vertices=0;vapor_vertices=0;cloud_used=0;particle_used=0
	clip_begin=clip_start;clip_finish=clip_end;effect_kind=kind
	for index in pool.size():
		var n:MeshInstance3D=pool[index]
		if index<2:(n.mesh as ImmediateMesh).clear_surfaces()
		var m:=n.material_override as ShaderMaterial
		m.set_shader_parameter("start_point",clip_start)
		m.set_shader_parameter("stop_point",clip_end)
		m.set_shader_parameter("forward_axis",drawn_axis)
		m.set_shader_parameter("style",kind)
		n.hide()
	solid.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	vapor.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
func _finish():
	# ImmediateMesh permits an empty mesh with no visible surfaces.
	if solid_vertices>0:solid.surface_end();pool[0].show()
	else:solid.clear_surfaces()
	if vapor_vertices>0:vapor.surface_end();pool[1].show()
	else:vapor.clear_surfaces()
	drawable=solid_vertices+vapor_vertices+cloud_used+particle_used>0

func _frame(axis:Vector3)->Basis:
	var up:=Vector3.UP if absf(axis.dot(Vector3.UP))<.96 else Vector3.FORWARD
	var x:=axis.cross(up).normalized()
	var y:=axis.cross(x).normalized()
	return Basis(x,y,axis)
func _v(mesh:ImmediateMesh,p:Vector3,n:Vector3,color:Color):
	mesh.surface_set_color(color);mesh.surface_set_normal(n);mesh.surface_add_vertex(p)
	if mesh==solid:solid_vertices+=1
	elif mesh==vapor:vapor_vertices+=1
func _triangle(mesh:ImmediateMesh,a:Vector3,b:Vector3,c:Vector3,na:Vector3,nb:Vector3,nc:Vector3,ca:Color,cb:Color,cc:Color):
	_v(mesh,a,na,ca);_v(mesh,b,nb,cb);_v(mesh,c,nc,cc)
func _heat(t:float,theta:float,seed:float)->Color:
	# A traveling color wave follows the billowing lobes, not a texture.
	var f:=.54+.26*sin(theta+t*4.-now*7.+seed)+.10*sin(theta*2.-t*7.+now*4.+seed)
	return FIRE_RED.lerp(FIRE_ORANGE,smoothstep(.03,.46,f)).lerp(FIRE_GOLD,smoothstep(.42,.78,f)).lerp(FIRE_LIGHT,smoothstep(.76,.97,f))
func _tube(mesh:ImmediateMesh,points:PackedVector3Array,radii:PackedVector2Array,colors:PackedColorArray,slices:int=10,heat_seed:float=-1.,faceted:=false):
	if points.size()<2:return
	var p:=PackedVector3Array();var n:=PackedVector3Array();var ink:=PackedColorArray()
	var last_x:=Vector3.ZERO
	for i in points.size():
		var tangent:Vector3=points[mini(i+1,points.size()-1)]-points[maxi(i-1,0)]
		if tangent.length_squared()<.000001:tangent=drawn_axis
		tangent=tangent.normalized()
		var x:=last_x-tangent*last_x.dot(tangent)
		if x.length_squared()<.001:x=_frame(tangent).x
		x=x.normalized();last_x=x
		var y:=tangent.cross(x).normalized()
		var t:=float(i)/float(points.size()-1)
		for j in slices:
			var theta:=TAU*float(j)/float(slices)
			var radial:=x*cos(theta)+y*sin(theta)
			var radius:Vector2=radii[i]
			var rr:=1.
			if heat_seed>=0.:rr+=.09*sin(theta*3.+t*9.-now*10.+heat_seed)+.045*cos(theta*4.-t*7.+now*8.)
			p.append(points[i]+(x*cos(theta)*radius.x+y*sin(theta)*radius.y)*rr)
			n.append(radial)
			var color:Color=colors[i]
			if heat_seed>=0.:color=_heat(t,theta,heat_seed).lerp(color,.20)
			elif faceted:color=color.lerp(ICE_COLORS[j%ICE_COLORS.size()],.55)
			ink.append(color)
	for i in range(points.size()-1):
		for j in slices:
			var k:=i*slices+j;var k1:=i*slices+(j+1)%slices
			var l: int=k+slices;var l1: int=k1+slices
			var na:Vector3=n[k];var nb:Vector3=n[k1];var nc:Vector3=n[l];var nd:Vector3=n[l1]
			if faceted:
				na=(p[k1]-p[k]).cross(p[l]-p[k]).normalized()
				nb=na;nc=na;nd=na
			_triangle(mesh,p[k],p[l],p[k1],na,nc,nb,ink[k],ink[l],ink[k1])
			_triangle(mesh,p[k1],p[l],p[l1],nb,nc,nd,ink[k1],ink[l],ink[l1])
	# Close both ends with real caps; no open shell or cut-off flat ribbon.
	for end_index in [0,points.size()-1]:
		var center:Vector3=points[end_index]
		var normal:Vector3=(points[0]-points[1]).normalized() if end_index==0 else (points[-1]-points[-2]).normalized()
		for j in slices:
			var k:int=end_index*slices+j;var k1:int=end_index*slices+(j+1)%slices
			if end_index==0:_triangle(mesh,center,p[k],p[k1],normal,normal,normal,colors[end_index],ink[k],ink[k1])
			else:_triangle(mesh,center,p[k1],p[k],normal,normal,normal,colors[end_index],ink[k1],ink[k])

func _configure(n:MeshInstance3D):
	var m:=n.material_override as ShaderMaterial
	m.set_shader_parameter("start_point",clip_begin)
	m.set_shader_parameter("stop_point",clip_finish)
	m.set_shader_parameter("forward_axis",drawn_axis)
	m.set_shader_parameter("style",effect_kind)
func _particle_node(cloud:bool)->MeshInstance3D:
	var list:Array[MeshInstance3D]=cloud_nodes if cloud else particle_nodes
	var index:=cloud_used if cloud else particle_used
	var n:MeshInstance3D
	if index<list.size():n=list[index]
	else:
		n=MeshInstance3D.new();n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m:=ShaderMaterial.new();m.shader=VAPOR if cloud else SOLID;n.material_override=m
		add_child(n);n.top_level=true;pool.append(n);list.append(n)
	if cloud:cloud_used+=1
	else:particle_used+=1
	_configure(n);n.show()
	return n
func _cloud_shape(seed:float)->ImmediateMesh:
	# Sculpt once, then instance the rounded lobes in real space. This
	# keeps turbulent 60Hz motion cheap even with a dense plume.
	var shape:=ImmediateMesh.new()
	shape.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	const LAT=11
	const LON=16
	var points:=PackedVector3Array();var normals:=PackedVector3Array();var colors:=PackedColorArray()
	for i in LAT+1:
		var lat:=PI*float(i)/LAT
		for j in LON:
			var a:=TAU*float(j)/LON
			var d:=Vector3(sin(lat)*cos(a),cos(lat),sin(lat)*sin(a))
			var bump:=1.+.12*sin(a*3.+seed)*sin(lat*2.7)+.09*cos(a*4.-seed+lat*3.)*sin(lat)
			points.append(d*bump);normals.append(d)
			var tone:=1.-.10*(.5+.5*cos(a*3.+lat*4.+seed))
			colors.append(Color(tone,tone,tone,1.))
	for i in LAT:
		for j in LON:
			var k:=i*LON+j;var k1:=i*LON+(j+1)%LON;var l:=k+LON;var l1:=k1+LON
			_triangle(shape,points[k],points[l],points[k1],normals[k],normals[l],normals[k1],colors[k],colors[l],colors[k1])
			_triangle(shape,points[k1],points[l],points[l1],normals[k1],normals[l],normals[l1],colors[k1],colors[l],colors[l1])
	shape.surface_end()
	return shape
func _lumpy_cloud(_mesh:ImmediateMesh,center:Vector3,radius:Vector3,seed:float,color:Color):
	if radius.length_squared()<.00002 or color.a<.008:return
	var id:=posmod(roundi(seed*10.),8)
	if not cloud_bank.has(id):cloud_bank[id]=_cloud_shape(id*1.173)
	var n:=_particle_node(true);n.mesh=cloud_bank[id]
	var basis:=Basis(Vector3.UP,seed+now*.48)*Basis(Vector3.RIGHT,now*.21+seed*.38)
	n.global_transform=Transform3D(basis.scaled_local(radius),center)
	(n.material_override as ShaderMaterial).set_shader_parameter("cloud_tint",color)

func _fire(a:Vector3,b:Vector3,short:bool,fade:float):
	var axis:=a.direction_to(b);var span:=a.distance_to(b);var frame:=_frame(axis)
	var radius:=minf(span*.29,.16 if short else .28)
	# Connected hot jet from the star, thin enough to leave the individual
	# rolling tongues visible. Its shape stays straight in actual space.
	var pts:=PackedVector3Array();var widths:=PackedVector2Array();var colors:=PackedColorArray()
	for i in 25:
		var t:=float(i)/24.
		var profile:=pow(sin(t*PI),.64)
		if short:profile*=.20+1.38*t
		else:profile*=.72+.12*sin(t*24.-now*11.)
		var r:=maxf(.002,radius*profile)
		pts.append(a.lerp(b,t)+frame.x*sin(t*18.-now*7.)*r*.08)
		widths.append(Vector2(r,r*.85))
		colors.append(FIRE_ORANGE)
	_tube(solid,pts,widths,colors,16,0.)
	# Rounded, tapering billows rise from real points around the central
	# jet. Each one is a shaped solid with a curved flame tip, not a sphere.
	var count:=7 if short else 17
	for tongue in count:
		var u:=fposmod(now*(1.9 if short else 1.22)+float(tongue)/float(count),1.)
		var life:=smoothstep(.0,.13,u)*(1.-smoothstep(.87,1.,u))
		var segment:=minf(span*.48,.40 if short else .64)*(.70+.30*life)
		var t0:=u*(1.-segment/maxf(span,.001))
		var theta:=float(tongue)*2.399+now*2.6+u*3.
		var side:=frame.x*cos(theta)+frame.y*sin(theta)
		var path:=PackedVector3Array();var rads:=PackedVector2Array();var tint:=PackedColorArray()
		for j in 11:
			var t:=float(j)/10.
			var at:=clampf(t0+segment/span*t,0.,1.)
			var envelope:=pow(sin(t*PI),.53)*life*(1.18-.48*t)
			# A broad rounded shoulder and curled forward tip make the
			# silhouette flicker as individual tongues.
			var drift:=side*radius*(.37+.60*t)*sin(at*PI)+frame.y*radius*.39*t*t
			path.append(a.lerp(b,at)+drift)
			var r:=maxf(.002,radius*.61*envelope)
			rads.append(Vector2(r,r*.81))
			var hot:=FIRE_ORANGE.lerp(FIRE_GOLD,.35+.42*sin(t*PI))
			tint.append(hot)
		_tube(solid,path,rads,tint,13,theta)
		# Small brighter solid tongue on the outer side of the rolling
		# shoulder, not the invisible center of an opaque core.
		if tongue%2==0:
			var inner:=PackedVector3Array();var inner_r:=PackedVector2Array();var inner_c:=PackedColorArray()
			for j in 7:
				var t:=float(j)/6.
				var at:=clampf(t0+segment/span*(.16+.75*t),0.,1.)
				var drift:=side*radius*(.87+.34*t)*sin(at*PI)+frame.y*radius*.36*t*t
				inner.append(a.lerp(b,at)+drift)
				inner_r.append(Vector2.ONE*maxf(.002,radius*.23*pow(sin(t*PI),.66)*life))
				inner_c.append(FIRE_GOLD)
			_tube(solid,inner,inner_r,inner_c,10,theta+2.7)
	# Small trailing filaments/sparks from the short travelling fireball.
	if short:
		for i in 3:
			var theta:=now*7.+i*TAU/3.
			var radial:=frame.x*cos(theta)+frame.y*sin(theta)
			var p0:=a+axis*span*.01+radial*radius*.23
			var p1:=a.lerp(b,.35)+radial*radius*.43
			var p2:=a.lerp(b,.61)+radial*radius*.60
			_tube(solid,PackedVector3Array([p0,p1,p2]),PackedVector2Array([Vector2.ONE*.002,Vector2.ONE*radius*.20,Vector2.ONE*.002]),PackedColorArray([FIRE_RED,FIRE_GOLD,FIRE_ORANGE]),10,theta)
		return
	# Overlapping rounded charcoal puffs roll forward/upward behind the
	# orange flow, with fractional edge transparency. Dense center and
	# translucent shrinking outer lobes avoid a row of angular rocks.
	for i in 18:
		var u:=fposmod(now*.86+float(i)/18.,1.)
		var life:=smoothstep(.05,.24,u)*(1.-smoothstep(.80,1.,u))*fade
		var r:=radius*(.49+.43*u)*life
		var theta:=float(i)*2.399+now*1.1
		var lateral:=frame.x*cos(theta)*radius*.48+frame.y*sin(theta)*radius*.19
		var p:=a.lerp(b,u)+Vector3.UP*radius*(.60+.56*u)+lateral
		var tint:=SMOKE_DARK.lerp(SMOKE_LIGHT,.21+.23*sin(float(i)*2.1));tint.a=life*.84
		_lumpy_cloud(vapor,p,Vector3(r*1.23,r*.91,r),i*1.17,tint)
		var d:=frame.x*cos(theta+1.2)*r*.48+Vector3.UP*r*.42
		var soft:=tint;soft.a*=.62
		_lumpy_cloud(vapor,p+d,Vector3.ONE*r*.57,i*1.7+1.,soft)

func _crystal(at:Vector3,axis:Vector3,length:float,radius:float,color:Color):
	if radius<.002 or length<.004:return
	var key:=color.to_html()
	if not crystal_bank.has(key):
		var shape:=ImmediateMesh.new();shape.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		var pts:=PackedVector3Array();var radii:=PackedVector2Array();var inks:=PackedColorArray()
		for u in [-.5,-.31,.16,.36,.5]:
			pts.append(Vector3.BACK*float(u))
			var r:=float({-.5:.005,-.31:.87,.16:1.,.36:.52,.5:.005}[u])
			radii.append(Vector2(r,r))
			inks.append(color.lerp(Color("#eaffff"),absf(float(u))*.6))
		_tube(shape,pts,radii,inks,6,-1.,true);shape.surface_end();crystal_bank[key]=shape
	var n:=_particle_node(false);n.mesh=crystal_bank[key]
	var basis:=_frame(axis)
	n.global_transform=Transform3D(Basis(basis.x*radius,basis.y*radius,axis*length),at)

func _prism_line(mesh:ImmediateMesh,a:Vector3,b:Vector3,r:float,c:Color):
	_tube(mesh,PackedVector3Array([a,a.lerp(b,.1),a.lerp(b,.9),b]),PackedVector2Array([Vector2.ONE*.002,Vector2.ONE*r,Vector2.ONE*r,Vector2.ONE*.002]),PackedColorArray([c,c,c,c]),4)
func _flake(at:Vector3,normal:Vector3,r:float,seed:float):
	if r<.006:return
	# Reusable six-armed solid extruded snow crystal with forked ends.
	if not is_instance_valid(flake_shape):
		flake_shape=ImmediateMesh.new();flake_shape.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		var c:=Color("#d7f8ff")
		for j in 6:
			var theta:=float(j)*TAU/6.
			var arm:=Vector3(cos(theta),sin(theta),0.)
			_prism_line(flake_shape,arm*.14,arm,.11,c)
			for sign_value in [-1.,1.]:
				var fork:=Vector3(cos(theta+float(sign_value)*.72),sin(theta+float(sign_value)*.72),0.)
				_prism_line(flake_shape,arm*.53,arm*.53+fork*.39,.085,c)
		flake_shape.surface_end()
	var model:=_particle_node(false);model.mesh=flake_shape
	var plane:=_frame(normal)
	var x:=plane.x*cos(seed)+plane.y*sin(seed)
	var y:=plane.y*cos(seed)-plane.x*sin(seed)
	model.global_transform=Transform3D(Basis(x*r,y*r,normal*r),at)

func _ice(a:Vector3,b:Vector3,short:bool,fade:float):
	var span:=a.distance_to(b);var axis:=a.direction_to(b);var plane:=_frame(axis)
	if short:
		_crystal(a.lerp(b,.63),axis,span*.72,minf(.11,span*.22),ICE_COLORS[1])
		for i in 4:
			var theta:=now*8.+i*TAU/4.
			var p:=a.lerp(b,.29+float(i)*.07)+(plane.x*cos(theta)+plane.y*sin(theta))*span*.11
			_crystal(p,(axis+plane.x*cos(theta)*.2).normalized(),span*.30,minf(.055,span*.1),ICE_COLORS[i])
		return
	var radius:=minf(.30,span*.21)
	# Cold rounded mist volume, intersecting but never replacing the solids.
	for i in 19:
		var u:=fposmod(now*1.42+float(i)/19.,1.)
		var life:=sin(u*PI)*fade
		var theta:=i*2.399+now*5.+u*7.
		var p:=a.lerp(b,u)+(plane.x*cos(theta)+plane.y*sin(theta))*radius*(.15+.56*u)
		var r:=radius*(.50+.43*u)*life
		var frost:=Color("#b3edf4");frost.a=life*.54
		_lumpy_cloud(vapor,p,Vector3(r*1.4,r*.86,r),i*.71,frost)
	# Dense snow and crystal stream moves within a genuine spatial vortex.
	for i in 64:
		var u:=fposmod(now*2.05+float(i)/64.+.021*sin(i*3.1),1.)
		var life:=smoothstep(0.,.16,u)*(1.-smoothstep(.88,1.,u))*fade
		var theta:=i*2.399+u*TAU*1.7+now*5.
		var radial:=plane.x*cos(theta)+plane.y*sin(theta)
		var p:=a.lerp(b,u)+radial*radius*(.18+.82*u)
		var size:=minf(span*.20,.075+.023*float(i%4))*life
		if i%4==0:
			_flake(p,(axis*.45+radial*.92).normalized(),size*.98,theta)
		else:
			var along:Vector3=(axis*.86+radial*.55+plane.y*sin(theta*1.7)*.30).normalized()
			_crystal(p,along,size*(1.65+.30*float(i%3)),size*.31,ICE_COLORS[i%ICE_COLORS.size()])

func _bolt(a:Vector3,b:Vector3,short:bool):
	var span:=a.distance_to(b);var axis:=a.direction_to(b);var plane:=_frame(axis)
	var p:=PackedVector3Array();var r:=PackedVector2Array();var c:=PackedColorArray()
	var age_step:=floori(now*24.)
	var count:=6 if short else 12
	for i in count+1:
		var t:=float(i)/float(count)
		var envelope:=sin(PI*t)*minf(.16,span*.17)
		var jitter:=Vector3.ZERO if i==0 or i==count else plane.x*sin(i*7.9+age_step*1.73)*envelope+plane.y*cos(i*4.31+age_step*2.12)*envelope*.92
		p.append(a.lerp(b,t)+jitter)
		var q:=minf(span*.075,.040 if short else .055)*(.45+.55*sin(PI*t))
		r.append(Vector2.ONE*maxf(.002,q));c.append(Color("#ffdf51"))
	_tube(solid,p,r,c,8)
	# Branches are joined to actual points on the main crooked 3D tube.
	for i in range(1,count-1,2):
		var base:Vector3=p[i]
		var tip:Vector3=p[i+2]+plane.x*sin(i*3.9+now*13.)*minf(span*.15,.18)+plane.y*cos(i*5.+now*10.)*minf(span*.10,.11)
		var mid:=base.lerp(tip,.45)+plane.y*sin(i*6.8+now*15.)*.055
		_tube(solid,PackedVector3Array([base,mid,tip]),PackedVector2Array([r[i]*.62,r[i]*.40,Vector2.ONE*.003]),PackedColorArray([c[i],c[i],c[i]]),6)

func _wind(a:Vector3,b:Vector3,fade:float):
	var span:=a.distance_to(b);var axis:=a.direction_to(b);var frame:=_frame(axis)
	var breadth:=minf(span*.21,.34)
	for strand in 3:
		var p:=PackedVector3Array();var radii:=PackedVector2Array();var inks:=PackedColorArray()
		for i in 49:
			var t:=float(i)/48.
			var theta:=t*TAU*(2.25 if strand<2 else 2.85)-now*8.0+strand*PI
			var r:=breadth*(.06+.94*t)*(1.-.12*smoothstep(.84,1.,t))*(1. if strand<2 else .75)
			var center:=a.lerp(b,t)+(frame.x*cos(theta)+frame.y*sin(theta))*r
			p.append(center)
			var envelope:=pow(sin(PI*t),.55)*(.46+.72*t)
			var width:=minf(span*.08,.14 if strand<2 else .048)*envelope
			radii.append(Vector2(maxf(.003,width),maxf(.002,width*.29)))
			var col:=Color("#79dabb" if strand==0 else "#e2fff0" if strand==1 else "#a5f2e7")
			col.a=fade*(.69+.20*sin(t*PI))
			inks.append(col)
		# Thick, rounded elliptical cross-section: curling ribbons occupy
		# actual space and remain visible when viewed from any direction.
		_tube(vapor,p,radii,inks,10)
	# Small drifting gusts are also volumetric tapered curls.
	for i in 8:
		var u:=fposmod(now*1.25+float(i)/8.,1.)
		var theta:=u*TAU*2.25-now*8.+i*2.399
		var origin:=a.lerp(b,u)+(frame.x*cos(theta)+frame.y*sin(theta))*breadth*u
		var end:=origin+axis*minf(.13,span*.04)
		var color:=Color("#d5fff2");color.a=sin(PI*u)*fade*.62
		_tube(vapor,PackedVector3Array([origin,origin.lerp(end,.5),end]),PackedVector2Array([Vector2.ONE*.002,Vector2(.035,.016),Vector2.ONE*.002]),PackedColorArray([color,color,color]),8)

func projectile(kind:int,origin:Vector3,head:Vector3,axis:Vector3,age:float):
	now=age
	var span:=minf(origin.distance_to(head),.71 if kind==0 else .44 if kind==1 else .66)
	if span<.005:return
	var start:=head-axis*span
	_begin(kind,start,head,origin,head)
	match kind:
		0:_fire(start,head,true,1.)
		1:_ice(start,head,true,1.)
		2:_bolt(start,head,true)
	_finish()
func channel(kind:int,a:Vector3,b:Vector3,age:float,life:float=-1.):
	now=age
	var span:=a.distance_to(b)
	if span<.012:
		for n in pool:n.hide()
		drawable=false;return
	var growth:=maxf(.035,smoothstep(0.,.14,age))
	var fade:=1. if life<0. else 1.-smoothstep(life*.70,life,age)
	var end:=a.lerp(b,growth)
	_begin(kind,a,b,a,b)
	match kind:
		0:_fire(a,end,false,fade)
		1:_ice(a,end,false,fade)
		2:_bolt(a,end,false)
		3:_wind(a,end,fade)
	_finish()
