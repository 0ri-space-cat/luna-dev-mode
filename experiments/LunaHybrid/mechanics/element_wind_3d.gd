extends Node3D
## Directional, spatial wind. Broad swept mint blades and small tapered
## translucent filaments are closed lenticular meshes, not billboards.
## The held stream uses the actual wand ray/end supplied by ElementArt;
## the short whirlwind travels by the existing projectile integration.
const VAPOR=preload("res://mechanics/element_vapor_3d.gdshader")
const CLOUD=preload("res://mechanics/wind_cloud_3d.gdshader")
static var puff_bank:Dictionary={}
const DEEP=Color("#176592")
const TEAL=Color("#00aeac")
const MINT=Color("#46efd2")
const PALE=Color("#edfff8")
const IMPACT_SECONDS:=.76
var mesh_node:MeshInstance3D
var mesh:ImmediateMesh
var material:ShaderMaterial
var age:=0.
var mode:=""
var radius_scale:=1.
var follow:Node3D
var drawable:=false
var whirl_clouds:Array[MeshInstance3D]=[]

static func frame(axis:Vector3)->Basis:
	var up:=Vector3.UP if absf(axis.dot(Vector3.UP))<.96 else Vector3.FORWARD
	var x:=axis.cross(up).normalized()
	return Basis(x,axis.cross(x).normalized(),axis)

# Cross-sections are closed thin lenses. Their long dimension measures
# across the wind blade, and the short dimension gives real curvature
# and lighting from every camera angle, including an edge-on view.
static func ribbon(put:Callable,points:PackedVector3Array,radials:PackedVector3Array,widths:PackedFloat32Array,inks:PackedColorArray,outer:bool,slices:int=8):
	if points.size()<2:return
	var p:=PackedVector3Array();var n:=PackedVector3Array();var colors:=PackedColorArray()
	for i in points.size():
		var tangent:=(points[mini(i+1,points.size()-1)]-points[maxi(i-1,0)]).normalized()
		if tangent.is_zero_approx():tangent=Vector3.BACK
		var across:Vector3=radials[i]-tangent*radials[i].dot(tangent)
		if across.length_squared()<.001:across=frame(tangent).x
		across=across.normalized()
		var thick:=tangent.cross(across).normalized()
		var width:float=maxf(.0015,widths[i])
		var thickness:=maxf(.001,width*(.13 if outer else .19))
		for j in slices:
			var angle:=TAU*float(j)/float(slices)
			var u:=cos(angle);var v:=sin(angle)
			p.append(points[i]+across*width*u+thick*thickness*v)
			n.append((across*u*.30+thick*v).normalized())
			var base:Color=inks[i]
			var edge:=absf(u)
			# Pale central ridge, aqua body and darker transparent outer edge.
			var col:=base.lerp(PALE,smoothstep(.86,.10,edge)*(.10 if outer else .30))
			col=col.lerp(DEEP,smoothstep(.60,1.,edge)*(.48 if outer else .32))
			col.a=base.a*(1.-smoothstep(.72,1.,edge)*(.40 if outer else .14))
			colors.append(col)
	for i in range(points.size()-1):
		for j in slices:
			var k:=i*slices+j;var k1:=i*slices+(j+1)%slices
			var l:=k+slices;var l1:=k1+slices
			put.call(p[k],p[l],p[k1],n[k],n[l],n[k1],colors[k],colors[l],colors[k1])
			put.call(p[k1],p[l],p[l1],n[k1],n[l],n[l1],colors[k1],colors[l],colors[l1])
	# Tiny pointed ends still have physically closed caps.
	for end_index in [0,points.size()-1]:
		var center:Vector3=points[end_index]
		var normal:Vector3=(points[0]-points[1]).normalized() if end_index==0 else (points[-1]-points[-2]).normalized()
		for j in slices:
			var k:int=end_index*slices+j;var k1:int=end_index*slices+(j+1)%slices
			if end_index==0:put.call(center,p[k],p[k1],normal,normal,normal,inks[end_index],colors[k],colors[k1])
			else:put.call(center,p[k1],p[k],normal,normal,normal,inks[end_index],colors[k1],colors[k])

# Soft, actual rounded mesh volumes. Each is cached once; continuous wind
# simply advects and deforms its transform, not a row of generated sprites.
static func _puff_shape(seed:int)->ImmediateMesh:
	if puff_bank.has(seed):return puff_bank[seed]
	var m:=ImmediateMesh.new();m.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	const LAT:=13;const LON:=24
	var points:=PackedVector3Array();var normals:=PackedVector3Array()
	for i in LAT+1:
		var lat:=PI*float(i)/LAT
		for j in LON:
			var a:=TAU*float(j)/LON
			var d:=Vector3(sin(lat)*cos(a),cos(lat),sin(lat)*sin(a))
			var bump:=1.+.11*sin(a*3.+seed*1.7)*sin(lat*2.5)+.095*cos(a*4.-seed+lat*3.)*sin(lat)
			points.append(d*bump);normals.append(d)
	for i in LAT:
		for j in LON:
			var k:=i*LON+j;var k1:=i*LON+(j+1)%LON;var l:=k+LON;var l1:=k1+LON
			for ix in [k,l,k1,k1,l,l1]:m.surface_set_normal(normals[ix]);m.surface_add_vertex(points[ix])
	m.surface_end();puff_bank[seed]=m;return m
static func _new_puff(parent:Node3D,index:int)->MeshInstance3D:
	var n:=MeshInstance3D.new();n.name="AirVolume";n.mesh=_puff_shape(posmod(index,8));n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m:=ShaderMaterial.new();m.shader=CLOUD;n.material_override=m
	parent.add_child(n);n.top_level=true;n.hide();return n
static func _place_puff(n:MeshInstance3D,center:Vector3,basis:Basis,radii:Vector3,color:Color,a:Vector3,b:Vector3,axis:Vector3):
	if color.a<.006 or radii.length_squared()<.00003:n.hide();return
	n.global_transform=Transform3D(basis.scaled_local(radii),center)
	var m:=n.material_override as ShaderMaterial
	m.set_shader_parameter("start_point",a);m.set_shader_parameter("stop_point",b);m.set_shader_parameter("forward_axis",axis)
	m.set_shader_parameter("cloud_tint",color);m.set_shader_parameter("soft_tail",true)
	n.show()
static func _profile(t:float)->float:
	return pow(maxf(0.,sin(PI*t)),.58)*(.46+.62*t)
static func _envelope(t:float)->float:
	return smoothstep(.0,.10,t)*(1.-smoothstep(.68,1.,t))

static func draw_channel(owner:Node3D,a:Vector3,b:Vector3,fade:float,short:bool=false):
	var span:=a.distance_to(b)
	if span<.012:return
	var axis:=a.direction_to(b);var plane:=frame(axis);var now:float=owner.now
	var breadth:=minf(span*.29,.58)
	var put:=func(p0:Vector3,p1:Vector3,p2:Vector3,n0:Vector3,n1:Vector3,n2:Vector3,c0:Color,c1:Color,c2:Color):
		owner._triangle(owner.vapor,p0,p1,p2,n0,n1,n2,c0,c1,c2)
	# Low-contrast broad flow inside the wind: only gentle flutter, no corkscrew.
	# The radius widens out from the star, then dissolves gradually over the last
	# third of the actual ray. A continuous airy body reaches the wispy shoulder.
	for strand in 3:
		var pts:=PackedVector3Array();var dirs:=PackedVector3Array();var widths:=PackedFloat32Array();var inks:=PackedColorArray()
		var direction:=float(strand)*TAU/3.+.39
		for j in 29:
			var t:=float(j)/28.;var profile:=_profile(t);var env:=_envelope(t)
			var sway:=direction+.23*sin(t*4.8+now*3.6+strand*1.9)
			var radial:=plane.x*cos(sway)+plane.y*sin(sway)
			var center:=a.lerp(b,t)+radial*breadth*profile*(.22+.10*sin(strand*2.1+t*4.-now*4.))
			pts.append(center);dirs.append(radial)
			widths.append(maxf(.0015,breadth*.50*profile*(.86+.13*sin(t*7.-now*3.+strand))))
			var col:=MINT.lerp(PALE,.43+.09*cos(strand*2.));col.a=fade*.27*env;inks.append(col)
		ribbon(put,pts,dirs,widths,inks,true,10)
	# Long fine wisps travel downstream with overlapping phases. Angular drift
	# stays under a quarter turn over the whole span: actual air streaks, not braids.
	for strand in (4 if short else 6):
		var seed:=float(posmod(strand*19+5,37))/37.
		var seg:=.32+.25*seed;var offset:=fposmod(now*(.72+.34*seed)+float(strand)*.137,1.)*(1.+seg)-seg
		var lo:=maxf(0.,offset);var hi:=minf(1.,offset+seg)
		if hi-lo<.005:continue
		var pts:=PackedVector3Array();var dirs:=PackedVector3Array();var widths:=PackedFloat32Array();var inks:=PackedColorArray()
		var direction:=float(strand)*2.399
		for j in 22:
			var t:=lerpf(lo,hi,float(j)/21.);var local:=clampf((t-offset)/seg,0.,1.)
			var prof:=_profile(t);var env:=_envelope(t)
			var sway:=direction+.32*sin(t*4.2+now*2.8+strand*.67)+.24*t
			var radial:=plane.x*cos(sway)+plane.y*sin(sway)
			var center:=a.lerp(b,t)+radial*breadth*prof*(.30+.54*seed)+plane.y*breadth*.08*sin(t*5.7-now*3.2+strand)
			var taper:=pow(maxf(0.,sin(local*PI)),.72)
			pts.append(center);dirs.append(radial)
			widths.append(maxf(.0015,breadth*(.048+.078*seed)*prof*taper))
			var col:=MINT.lerp(PALE,.62+.35*seed) if strand%4!=0 else TEAL.lerp(MINT,.74)
			col.a=fade*(.61+.23*seed)*env*taper;inks.append(col)
		ribbon(put,pts,dirs,widths,inks,false,8)
	# Two swept curls with a continuous tangent between shaft and hook.
	# Changing the length of the shaft makes each gust breathe downstream.
	for j in 2:
		var hand:= -1. if j==0 else 1.
		var up:=(plane.y*hand+plane.x*(.32 if j==0 else .44)).normalized()
		var swell:=sin(now*3.6+float(j)*PI*.74)
		var reach:=span*((.75 if j==0 else .57)+.102*swell)
		var radius:=breadth*(.48 if j==0 else .32)*(1.+.25*swell)
		var lift:=radius*(.19+.45*sin(now*3.4+j))
		var path:=PackedVector3Array();var widths:=PackedVector2Array();var inks:=PackedColorArray()
		for k in 50:
			var u:=float(k)/49.
			var stem:=minf(float(k)/25.,1.)
			var curl:=maxf(0.,float(k-25)/24.)
			var theta:=curl*TAU*.98
			var r:=radius*(1.-.88*smoothstep(.04,1.,curl))
			var y:=lift*smoothstep(0.,1.,stem)+radius-r*cos(theta)
			y+=radius*sin(stem*5.9-now*4.6+j*2.)*pow(sin(stem*PI),2.)*.78
			path.append(a+axis*(reach*stem+r*sin(theta))+up*y)
			var width:=minf(radius*.206,.055)*pow(maxf(0.,sin(PI*u)),.89)*(.79+.20*sin(u*10.-now*6.))
			widths.append(Vector2.ONE*maxf(.001,width))
			var color:=TEAL.lerp(PALE,.24+.63*smoothstep(.3,.87,u))
			color.a=(.82+.17*smoothstep(-.8,.4,swell))*fade;inks.append(color)
		owner._tube(owner.vapor,path,widths,inks,10)
	# Cloud layers are real drifting softly shaded lumpy volumes, stretched with
	# the flow. Their supports taper before both endpoints, and the private shader
	# additionally diffuses the tail before the exact physical stop plane.
	var pool:Array=owner.get_meta("wind_air_pool",[])
	var count:=18
	while pool.size()<count:
		var puff:=_new_puff(owner,pool.size());pool.append(puff);owner.pool.append(puff)
	owner.set_meta("wind_air_pool",pool)
	for i in count:
		var seed:=float(posmod(i*43+17,71))/71.
		var t:=fposmod(now*(.58+.18*seed)+float(i)/count,1.)
		var profile:=_profile(t);var envelope:=_envelope(t)
		var theta:=float(i)*2.399+.29*sin(now*2.+i*.72)+t*.34
		var radial:=plane.x*cos(theta)+plane.y*sin(theta)
		var p:=a.lerp(b,t)+radial*breadth*profile*(.11+.53*seed)
		var side:=breadth*profile*(.29+.28*seed)
		var depth:=minf(span*(.125+.072*seed)*profile,span*minf(t,1.-t)*.79)
		var radii:=Vector3(side*.78,side,depth)
		var color:=MINT.lerp(PALE,.55+.40*seed) if i%3==0 else TEAL.lerp(MINT,.74+.21*seed)
		color.a=fade*(.22+.16*seed)*envelope
		_place_puff(pool[i],p,plane,radii,color,a,b,axis)

func _create_mesh():
	mesh_node=MeshInstance3D.new();mesh=ImmediateMesh.new();mesh_node.mesh=mesh
	mesh_node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material=ShaderMaterial.new();material.shader=VAPOR
	material.set_shader_parameter("style",3);mesh_node.material_override=material
	add_child(mesh_node)
func start_projectile():
	mode="projectile";_create_mesh()
func start_impact(at:Vector3,target:Node3D=null):
	mode="impact";follow=target;global_position=at
	radius_scale=clampf(float(target.get("size_current")),.55,2.) if is_instance_valid(target) else .72
	_create_mesh()
func start_landing(at:Vector3,size_value:float):
	mode="landing";global_position=at;radius_scale=clampf(size_value,.55,1.55)
	_create_mesh()
func _put(p0:Vector3,p1:Vector3,p2:Vector3,n0:Vector3,n1:Vector3,n2:Vector3,c0:Color,c1:Color,c2:Color):
	for v in [[p0,n0,c0],[p1,n1,c1],[p2,n2,c2]]:
		mesh.surface_set_normal(v[1]);mesh.surface_set_color(v[2]);mesh.surface_add_vertex(v[0])
	drawable=true
func _vortex_ribbon(id:int,at_age:float,fade:float,height:float,radius:float,bottom:float):
	var outer:=id<2
	var fine:=id>=8
	var pts:=PackedVector3Array();var dirs:=PackedVector3Array();var widths:=PackedFloat32Array();var inks:=PackedColorArray()
	var steps:=28 if not fine else 19
	# Rising, tapered winds wrapped around a small upright funnel
	# (narrow at the base, broadest near the shoulder).
	var seg:=.74 if outer else .69 if not fine else .46
	var start:=fposmod(at_age*.95+float(id)*.143,1.)*(1.+seg)-seg
	var lo:=maxf(0.,start);var hi:=minf(1.,start+seg)
	if hi-lo<.005:return
	for j in steps:
		var t:=lerpf(lo,hi,float(j)/float(steps-1))
		var u:=clampf((t-start)/seg,0.,1.)
		var theta:=id*2.399+t*TAU*1.68-at_age*12.0
		var radial:=Vector3(cos(theta),0.,sin(theta))
		var r:=radius*(.11+.89*pow(t,.70))*(1.14 if outer else .88)
		pts.append(radial*r+Vector3.UP*(bottom+t*height))
		dirs.append(radial)
		widths.append(maxf(.002,radius*(.49 if outer else .37 if not fine else .095)*(.5+.5*t)*pow(maxf(0.,sin(u*PI)),.58)))
		var c:=TEAL.lerp(DEEP,.5) if outer else MINT if not fine else PALE
		c.a=fade*(.55 if outer else 1. if not fine else .77)*sin(PI*u)
		inks.append(c)
	ribbon(_put,pts,dirs,widths,inks,outer,8 if not fine else 6)
# A continuous translucent tornado core fills gaps in the accepted oscillating
# blades. The silhouette has a tight bottom, wider upper shoulder and diffuse cap.
func _vortex_envelope(at_age:float,fade:float,height:float,radius:float,bottom:float):
	var points:=PackedVector3Array();var normals:=PackedVector3Array();var colors:=PackedColorArray()
	const RINGS:=18;const SIDES:=24
	for i in RINGS+1:
		var t:=float(i)/RINGS
		var envelope:=smoothstep(.0,.11,t)*(1.-smoothstep(.75,1.,t))
		var r:=radius*(.07+.91*pow(t,.72))*pow(maxf(.002,sin(PI*t)),.35)
		for j in SIDES:
			var a:=TAU*float(j)/SIDES;var d:=Vector3(cos(a),0.,sin(a))
			var irregular:=1.+.12*sin(a*3.+t*8.-at_age*12.)+.05*cos(a*5.-t*6.+at_age*9.)
			points.append(d*r*irregular+Vector3.UP*(bottom+t*height)+Vector3(sin(t*4.-at_age*6.),0.,cos(t*3.-at_age*6.))*radius*.04*t)
			normals.append((d+Vector3.UP*.13).normalized())
			var color:=TEAL.lerp(MINT,.42+.14*sin(a*2.+t*5.-at_age*8.));color.a=.35*fade*envelope;colors.append(color)
	for i in RINGS:
		for j in SIDES:
			var k:=i*SIDES+j;var k1:=i*SIDES+(j+1)%SIDES;var l:=k+SIDES;var l1:=k1+SIDES
			_put(points[k],points[l],points[k1],normals[k],normals[l],normals[k1],colors[k],colors[l],colors[k1]);_put(points[k1],points[l],points[l1],normals[k1],normals[l],normals[l1],colors[k1],colors[l],colors[l1])
func _vortex_clouds(at_age:float,fade:float,height:float,radius:float,bottom:float):
	while whirl_clouds.size()<8:whirl_clouds.append(_new_puff(self,whirl_clouds.size()))
	var start:=global_position+Vector3.UP*(bottom-.05);var end:=global_position+Vector3.UP*(bottom+height+radius*.22)
	for i in whirl_clouds.size():
		var seed:=float(posmod(i*31+7,53))/53.;var t:=fposmod(at_age*(.69+.22*seed)+float(i)/8.,1.)
		var a:=float(i)*2.399+at_age*9.5-t*4.6
		var d:=Vector3(cos(a),0.,sin(a));var r:=radius*(.16+.76*pow(t,.78))
		var p:=global_position+Vector3.UP*(bottom+t*height)+d*r
		var profile:=pow(maxf(.0,sin(PI*t)),.60);var s:=radius*(.20+.22*seed)*profile
		var color:=MINT.lerp(PALE,.51+.38*seed);color.a=(.25+.22*seed)*profile*fade
		_place_puff(whirl_clouds[i],p,Basis(Vector3.UP,a+.7),Vector3(s*1.65,s*.74,s),color,start,end,Vector3.UP)
func _ground_ribbons(at_age:float,fade:float,radius:float,y:float,wide:bool):
	for i in (8 if wide else 4):
		var outer:=i<2
		var fine:=i>=6
		var pts:=PackedVector3Array();var dirs:=PackedVector3Array();var widths:=PackedFloat32Array();var inks:=PackedColorArray()
		for j in 35:
			var u:=float(j)/34.
			var theta:=i*2.399+u*(PI*(1.38 if outer else 1.12))-at_age*8.6
			var radial:=Vector3(cos(theta),0.,sin(theta))
			var r:=radius*(.54+.43*u)*(1.2 if outer else 1.)
			var h:=y+radius*(.02+.075*sin(u*PI))
			pts.append(radial*r+Vector3.UP*h)
			dirs.append(radial)
			var taper:=pow(maxf(.0,sin(u*PI)),.61)
			widths.append(maxf(.0015,radius*(.24 if outer else .15 if not fine else .035)*taper))
			var c:=TEAL.lerp(DEEP,.45) if outer else TEAL.lerp(MINT,.58+.21*sin(i)) if not fine else PALE
			c.a=fade*(.30 if outer else .91 if not fine else .61)*sin(PI*u)
			inks.append(c)
		ribbon(_put,pts,dirs,widths,inks,outer,8 if not fine else 6)
# Short angular swept crescents: expanding spiral, not concentric hoops.
func _landing_ribbons(at_age:float,fade:float,radius:float,y:float):
	for i in 8:
		var outer:=i<3
		var fine:=i>=6
		var pts:=PackedVector3Array();var dirs:=PackedVector3Array();var widths:=PackedFloat32Array();var inks:=PackedColorArray()
		for j in 35:
			var u:=float(j)/34.
			var theta:=float(i)*TAU/3.+u*PI*(1.15 if not fine else .63)-at_age*14.+sin(i)*.27
			var radial:=Vector3(cos(theta),0.,sin(theta))
			var r:=radius*(.25+.83*pow(u,.80))*(1.25 if outer else .88 if not fine else 1.21)
			var h:=y+radius*(.025+.28*sin(u*PI)*pow(u,.42))
			pts.append(radial*r+Vector3.UP*h)
			dirs.append((radial*.77+Vector3.UP*.48).normalized())
			var taper:=pow(maxf(.0,sin(u*PI)),.42)*(1.13-.27*u)
			widths.append(maxf(.0015,radius*(.40 if outer else .33 if not fine else .069)*taper))
			var c:=DEEP.lerp(TEAL,.50) if outer else TEAL.lerp(MINT,.43+.25*sin(i)) if not fine else PALE
			c.a=fade*(.60 if outer else .99 if not fine else .77)*smoothstep(0.,.09,u)*(1.-smoothstep(.88,1.,u))
			inks.append(c)
		ribbon(_put,pts,dirs,widths,inks,outer,8 if not fine else 6)
func _process(dt:float):
	# STOP freezes presentation age with the native projectile/world domain.
	var owner:=get_parent()
	if is_instance_valid(owner) and "world_clock" in owner and owner.world_clock!=null:
		if owner.world_clock.simulation_scale()<=0. and (mode!="beam" or owner.world_clock.luna_scale()<=0.):dt=0.
	if not is_instance_valid(mesh):return
	age+=dt
	var life:=IMPACT_SECONDS if mode=="impact" else .62 if mode=="landing" else -1.
	if life>0. and age>life:queue_free();return
	if is_instance_valid(follow):
		if bool(follow.get("stored")) or bool(follow.get("portal_in_transit")):queue_free();return
		global_position=follow.global_position
	elif mode=="impact" and follow!=null:queue_free();return
	var fade:=1. if life<0. else 1.-smoothstep(life*.53,life,age)
	var height:=.94*radius_scale if mode=="projectile" else .97*radius_scale
	var radius:=.41*radius_scale if mode=="projectile" else .50*radius_scale
	var bottom:=maxf(-.30,-global_position.y+.025) if mode=="projectile" else .045
	if mode=="landing":
		radius=lerpf(.36,1.58,smoothstep(0.,life,age))*radius_scale
		bottom=.065
	else:
		var growth:=maxf(.10,smoothstep(.0,.085,age))
		radius*=growth;height*=growth
	material.set_shader_parameter("start_point",global_position+Vector3.UP*(bottom-.06))
	material.set_shader_parameter("stop_point",global_position+Vector3.UP*(bottom+height+radius*.24+.20))
	material.set_shader_parameter("forward_axis",Vector3.UP)
	mesh.clear_surfaces();mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES);drawable=false
	if mode=="landing":_landing_ribbons(age,fade,radius,bottom)
	else:
		_vortex_envelope(age,fade,height,radius,bottom)
		for i in 11:_vortex_ribbon(i,age,fade,height,radius,bottom)
		_ground_ribbons(age,fade,radius*.75,bottom+.025,false)
		_vortex_clouds(age,fade,height,radius,bottom)
	if drawable:mesh.surface_end()
	else:mesh.clear_surfaces()
