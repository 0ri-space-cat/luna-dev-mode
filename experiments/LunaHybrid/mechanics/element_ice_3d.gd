extends RefCounted
## Sculpted icy shapes from the author's crystal references. Real beveled
## polygons, a pointed lead crystal, and two continuous spatial helices.
## The host owns the original actual wand ray, stop plane and particle pool.
const ICE_SHADER=preload("res://mechanics/element_ice_3d.gdshader")
const FACETS:=[Color("#ccf4ff"),Color("#8ed9f3"),Color("#62bce4"),Color("#418eb9"),Color("#80c7e9"),Color("#b9eaff")]
const EDGE:=Color("#e9fbff")
static var _crystal:ImmediateMesh

static func _tri(mesh:ImmediateMesh,p:Array,normal:Vector3,color:Color):
	var verts:Array=p.duplicate()
	# Godot's visible polygon winding is clockwise, so enforce the actual
	# outward surface orientation instead of depending on screen angle.
	if (verts[2]-verts[0]).cross(verts[1]-verts[0]).dot(normal)<0.:verts.reverse()
	for q:Vector3 in verts:
		mesh.surface_set_normal(normal);mesh.surface_set_color(color);mesh.surface_add_vertex(q)

static func _face(mesh:ImmediateMesh,vertices:Array,outward:Vector3,color:Color):
	var n:Vector3=(vertices[2]-vertices[0]).cross(vertices[1]-vertices[0]).normalized()
	if n.dot(outward)<0.:n=-n
	for i in range(1,vertices.size()-1):
		_tri(mesh,[vertices[0],vertices[i],vertices[i+1]],n,color)

static func _ring(z:float,scale_value:float,shift:Vector2)->PackedVector3Array:
	# Two cut vertices around each hexagonal corner make a thin real bevel
	# facet. A subtly asymmetric section prevents a generic gem diamond.
	var corners:=PackedVector3Array()
	var widths:=[.91,1.0,.90,1.06,.87,.96]
	for j in 6:
		var angle:=TAU*float(j)/6.+.19
		corners.append(Vector3(cos(angle)*widths[j]*scale_value+shift.x,sin(angle)*widths[j]*scale_value+shift.y,z))
	var out:=PackedVector3Array()
	for j in 6:
		out.append(corners[j].lerp(corners[posmod(j-1,6)],.045))
		out.append(corners[j].lerp(corners[(j+1)%6],.045))
	return out

static func crystal_mesh()->ImmediateMesh:
	if is_instance_valid(_crystal):return _crystal
	_crystal=ImmediateMesh.new()
	_crystal.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var rear:=Vector3(-.08,-.05,-.50)
	var lower:=_ring(-.32,1.,Vector2(-.04,-.01))
	var upper:=_ring(.07,.79,Vector2(.065,.018))
	var tip:=Vector3(.13,-.04,.50)
	for j in 12:
		var next:=posmod(j+1,12)
		var outward:Vector3=lower[j]+lower[next];outward.z=0.
		var bevel:=j%2==0
		var col:Color=EDGE if bevel else FACETS[j/2]
		# The tapered rear, long shaft, and very long leading point have
		# independent painted planes. All are part of the same closed hull.
		_face(_crystal,[rear,lower[j],lower[next]],outward-Vector3.BACK,col.lerp(Color("#8ecfec"),.22))
		_face(_crystal,[lower[j],upper[j],upper[next],lower[next]],outward,col)
		var tip_col:=col.lerp(Color("#e1faff"),.28 if not bevel else .40)
		_face(_crystal,[upper[j],tip,upper[next]],outward+Vector3.BACK,tip_col)
	_crystal.surface_end()
	return _crystal

static func material(clipped:=true)->ShaderMaterial:
	var mat:=ShaderMaterial.new();mat.shader=ICE_SHADER
	mat.set_shader_parameter("clip_enabled",clipped)
	return mat

static func crystal(host:Node3D,at:Vector3,axis:Vector3,length:float,radius:float,spin:=0.0):
	if length<.008 or radius<.002:return
	var n:MeshInstance3D=host._particle_node(false)
	n.mesh=crystal_mesh()
	var mat:=n.material_override as ShaderMaterial
	if mat.shader!=ICE_SHADER:
		n.material_override=material()
		host._configure(n)
	var basis:Basis=host._frame(axis)
	var x:=basis.x*cos(spin)+basis.y*sin(spin)
	var y:=basis.y*cos(spin)-basis.x*sin(spin)
	n.global_transform=Transform3D(Basis(x*radius,y*radius,axis*length),at)

static func draw(host:Node3D,a:Vector3,b:Vector3,short:bool,fade:float):
	var span:=a.distance_to(b)
	var axis:=a.direction_to(b)
	var frame:Basis=host._frame(axis)
	if short:
		# One heroic crystal, not a row of smaller chunks. Leading edge
		# lands exactly on the swept projectile head; the tail stays in
		# the part of its path that has already actually been traversed.
		crystal(host,a.lerp(b,.50),axis,span,minf(.168,span*.21),.22)
		return
	var radius:=minf(.37,span*.24)
	var time:float=host.now
	# A connected, slightly translucent low-poly body of snowy air. The
	# lead spear and distinct helix retain their silhouettes above it.
	var body:=PackedVector3Array()
	var body_radius:=PackedVector2Array()
	var body_color:=PackedColorArray()
	for i in 25:
		var t:=float(i)/24.
		body.append(a.lerp(b,t))
		var envelope:=pow(sin(t*PI),.46)*(.64+.26*t)
		body_radius.append(Vector2.ONE*maxf(.003,radius*envelope))
		var ink:=Color("#8edcf7");ink.a=.55*fade
		body_color.append(ink)
	host._tube(host.vapor,body,body_radius,body_color,14)
	# Two coherent twisting thick ribbons of icy air. A paler narrow
	# ridge travels beside each curl. The paths wrap a real cylindrical
	# volume and never face the camera or change the spell's actual axis.
	for strand in 2:
		var points:=PackedVector3Array()
		var ribbons:=PackedVector2Array()
		var colors:=PackedColorArray()
		var crests:=PackedVector3Array()
		var seams:=PackedVector2Array()
		var seam_colors:=PackedColorArray()
		for i in 57:
			var t:=float(i)/56.
			var theta:=t*TAU*(2.18 if strand==0 else 2.55)-time*10.+strand*2.35+.32*sin(t*9.-time*2.)
			var envelope:=pow(sin(PI*t),.55)
			var radial:=frame.x*cos(theta)+frame.y*sin(theta)
			var r:=radius*(.08+.88*t)*(.86+.14*cos(theta))*(1.-.24*smoothstep(.83,1.,t))*(1. if strand==0 else .78)
			var center:=a.lerp(b,t)+radial*r
			points.append(center)
			var width:=minf(span*.09,.125 if strand==0 else .096)*envelope*(.60+.56*t)*(.86+.14*sin(theta*1.7+t*16.))
			ribbons.append(Vector2(maxf(.003,width),maxf(.002,width*.62)))
			var col:=Color("#72c8f2" if strand==0 else "#c1f0ff")
			col.a=fade*.88
			colors.append(col)
			crests.append(center+radial*.018)
			seams.append(Vector2.ONE*maxf(.002,width*.18))
			var edge:=Color("#f0fdff");edge.a=fade*.65
			seam_colors.append(edge)
		host._tube(host.vapor,points,ribbons,colors,12)
		host._tube(host.vapor,crests,seams,seam_colors,8)
	# Sparse overlapping, softly rounded snowy puffs reinforce the body
	# near the center, not a row of uniformly sized white spheres.
	for i in 12:
		var u:=fposmod(time*.88+float(i)/12.,1.)
		var life:=sin(u*PI)*fade
		var angle:=u*TAU*2.45-time*10.+PI*.5
		var radial:=frame.x*cos(angle)+frame.y*sin(angle)
		var p:=a.lerp(b,u)+radial*radius*(.16+.31*u)
		var r:=radius*(.56+.21*u)*life
		var tint:=Color("#d2f6ff");tint.a=life*.56
		host._lumpy_cloud(host.vapor,p,Vector3(r*1.35,r*.90,r),i*.71,tint)
	# The visible snowy crystals ride the same spatial spiral with slight
	# irregular spacing. Keep the point visibly bigger than everything else.
	for i in 34:
		var u:=fposmod(time*.94+float(i)/34.+.014*sin(i*2.9),1.)
		var life:=smoothstep(.0,.13,u)*(1.-smoothstep(.88,1.,u))*fade
		var theta:=u*TAU*(2.18 if i%2==0 else 2.55)-time*10.+float(i%2)*2.35+.32*sin(u*9.-time*2.)
		var radial:=frame.x*cos(theta)+frame.y*sin(theta)
		var pos:=a.lerp(b,u)+radial*radius*(.15+.89*u)
		var size:=minf(span*.17,.104+.026*float(i%3))*life
		if i%3==0:
			host._flake(pos,(radial*.92+axis*.38).normalized(),size*1.12,theta+time*.8)
		else:
			crystal(host,pos,(axis*.76+radial*.60).normalized(),size*1.65,size*.32,theta)
	var length:=minf(.75,span*.31)
	crystal(host,b-axis*length*.50,axis,length,minf(.15,length*.23),.24)
