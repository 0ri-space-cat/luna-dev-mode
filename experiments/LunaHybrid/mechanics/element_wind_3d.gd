extends Node3D
## Directional, spatial wind. Broad swept mint blades and small tapered
## translucent filaments are closed lenticular meshes, not billboards.
## The held stream uses the actual wand ray/end supplied by ElementArt;
## the short whirlwind travels by the existing projectile integration.
const VAPOR=preload("res://mechanics/element_vapor_3d.gdshader")
const DEEP=Color("#087f9b")
const TEAL=Color("#12c5c6")
const MINT=Color("#56f4dc")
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

static func draw_channel(owner:Node3D,a:Vector3,b:Vector3,fade:float,short:bool=false):
	var span:=a.distance_to(b)
	if span<.012:return
	var axis:=a.direction_to(b);var plane:=frame(axis)
	var now:float=owner.now
	var breadth:=minf(span*.34,.63)
	var put:=func(p0:Vector3,p1:Vector3,p2:Vector3,n0:Vector3,n1:Vector3,n2:Vector3,c0:Color,c1:Color,c2:Color):
		owner._triangle(owner.vapor,p0,p1,p2,n0,n1,n2,c0,c1,c2)
	# Connected little gust leaving the actual star. Its cross-section
	# expands forward and disappears beneath the larger swept blades.
	for i in 2:
		var pts:=PackedVector3Array();var dirs:=PackedVector3Array();var widths:=PackedFloat32Array();var inks:=PackedColorArray()
		for k in 13:
			var u:=float(k)/12.
			var theta:=i*PI+u*2.9-now*7.
			var radial:=plane.x*cos(theta)+plane.y*sin(theta)
			var t:=u*.35
			pts.append(a.lerp(b,t)+radial*breadth*t*.62)
			dirs.append(radial)
			widths.append(maxf(.0015,breadth*.24*pow(sin(u*PI),.66)))
			var col:=MINT;col.a=fade*.78
			inks.append(col)
		ribbon(put,pts,dirs,widths,inks,false)
	# Individual long crescent blades advect toward the aim. They are
	# separate swept arcs with different lengths, angles and broad
	# shoulders, avoiding the regular look of a spring or a circle
	# around Luna. All lengths are fractions of the collision-limited ray.
	for strand in (10 if short else 15):
		var outer:=strand<3
		var fine:=strand>=10
		var seg:=.67 if outer else .43+.16*sin(strand*2.17) if not fine else .27+.08*cos(strand*2.2)
		var u:=fposmod(now*(.75 if outer else 1.16 if fine else .87)+float(strand)*.173,1.)
		var t0:=u*(1.+seg)-seg
		var lo:=maxf(0.,t0);var hi:=minf(1.,t0+seg)
		if hi-lo<.005:continue
		var pts:=PackedVector3Array();var dirs:=PackedVector3Array();var widths:=PackedFloat32Array();var inks:=PackedColorArray()
		var steps:=16 if fine else 29
		for j in steps:
			var t:=lerpf(lo,hi,float(j)/float(steps-1))
			var life:=clampf((t-t0)/seg,0.,1.)
			var taper:=pow(maxf(.0,sin(life*PI)),.43)*(1.50-.88*life)
			var theta:=t*TAU*(1.23+.40*sin(strand*1.1))+strand*2.399-now*(5.2+.22*sin(strand))+sin(t*5.+strand)*.13
			var radial:=plane.x*cos(theta)+plane.y*sin(theta)
			var radial_profile:=.10+.90*pow(t,.71)
			var dist:=breadth*radial_profile*(1.16 if outer else .83+.11*sin(strand*1.7))
			var drift:=plane.y*breadth*.13*sin(t*3.1+strand+now*2.)
			pts.append(a.lerp(b,t)+radial*dist+drift)
			dirs.append(radial)
			widths.append(maxf(.0015,breadth*(.64 if outer else .58 if not fine else .078)*radial_profile*taper))
			var col:=DEEP.lerp(TEAL,.42+.14*sin(strand)) if outer else TEAL.lerp(MINT,.38+.29*sin(strand*1.8)) if not fine else PALE
			col.a=fade*(.55 if outer else .99 if not fine else .76)*smoothstep(.0,.09,life)*(1.-smoothstep(.93,1.,life))
			inks.append(col)
		ribbon(put,pts,dirs,widths,inks,outer,8 if not fine else 6)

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
	var fine:=id>=6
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
	if not is_instance_valid(mesh):return
	age+=dt
	var life:=IMPACT_SECONDS if mode=="impact" else .62 if mode=="landing" else -1.
	if life>0. and age>life:queue_free();return
	if is_instance_valid(follow):
		if bool(follow.get("stored")) or bool(follow.get("portal_in_transit")):queue_free();return
		global_position=follow.global_position
	elif mode=="impact" and follow!=null:queue_free();return
	var fade:=1. if life<0. else 1.-smoothstep(life*.53,life,age)
	var height:=.83*radius_scale if mode=="projectile" else .86*radius_scale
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
		for i in 8:_vortex_ribbon(i,age,fade,height,radius,bottom)
		_ground_ribbons(age,fade,radius*.75,bottom+.025,false)
	if drawable:mesh.surface_end()
	else:mesh.clear_surfaces()
