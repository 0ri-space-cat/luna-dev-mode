extends RefCounted
## Volumetric held props; local origin is the grip, +Y up, +Z aim/front.
const PAINT=preload("res://tools3d/tool_paint.gdshader")
const LINE=preload("res://tools3d/tool_line.gdshader")

static func make(tool_id: StringName) -> Node3D:
	var root := Node3D.new()
	var id := String(tool_id).to_lower().replace("_","-")
	match id:
		"remote": _remote(root)
		"gravity-gun","gravitygun","grav-gun": _gun(root)
		"gravity-compass","compass","gravitycompass": _compass(root)
		"pokeball","poke-ball","pokéball","poké-ball": _ball(root)
		"wand": _wand(root)
		_:
			root.free()
			return null
	root.name="Held_"+id.replace("-","_")
	return root

static func recolor(root: Node3D, tint: Color, strength: float = 1.0) -> void:
	for child in root.get_children():
		if child is MeshInstance3D:
			var mat := child.material_override as ShaderMaterial
			if mat and child.has_meta("recolorable"):
				mat.set_shader_parameter("tint",tint)
				mat.set_shader_parameter("recolor_strength",clampf(strength,0.,1.))

static func _add(p: Node3D, mesh: Mesh, pos: Vector3, basis: Basis, col: String, stroke: float=.004, dye: bool=false) -> MeshInstance3D:
	var inst := MeshInstance3D.new()
	inst.mesh=mesh
	inst.transform=Transform3D(basis,pos)
	var material := ShaderMaterial.new()
	material.shader=PAINT
	material.set_shader_parameter("ink",Color(col))
	if stroke>0.:
		var line := ShaderMaterial.new()
		line.shader=LINE
		line.set_shader_parameter("stroke",stroke)
		material.next_pass=line
	inst.material_override=material
	if dye: inst.set_meta("recolorable",true)
	p.add_child(inst)
	return inst

# Rounded box is an actual closed sculpted solid (six subdivided rounded faces)
# rather than intersecting primitive panels. Positions and normals are rounded
# from the same bevel surface so there are no internal contour seams.
static func _box_mesh(size: Vector3, radius: float) -> ArrayMesh:
	var v:=PackedVector3Array()
	var n:=PackedVector3Array()
	var ids:=PackedInt32Array()
	var half:=size*.5
	var core:=half-Vector3.ONE*radius
	for face in 6:
		var axis:=face/2
		var signum:=1. if face%2==0 else -1.
		var a:=(axis+1)%3
		var b:=(axis+2)%3
		var start:=v.size()
		const STEPS=12
		for j in STEPS+1:
			for i in STEPS+1:
				var pos:=Vector3.ZERO
				pos[axis]=signum*half[axis]
				pos[a]=lerpf(-half[a],half[a],float(i)/STEPS)
				pos[b]=lerpf(-half[b],half[b],float(j)/STEPS)
				var c:=pos.clamp(-core,core)
				var normal:=(pos-c).normalized()
				v.append(c+normal*radius);n.append(normal)
		for j in STEPS:
			for i in STEPS:
				var k:=start+j*(STEPS+1)+i
				var x:=k+1; var y:=k+STEPS+1;var z:=y+1
				if signum>0.:ids.append_array([k,y,x,x,y,z])
				else:ids.append_array([k,x,y,x,z,y])
	var arr:=[];arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX]=v;arr[Mesh.ARRAY_NORMAL]=n;arr[Mesh.ARRAY_INDEX]=ids
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	return mesh

static func _box(p:Node3D,pos:Vector3,size:Vector3,r:float,col:String,stroke:float=.004,basis:Basis=Basis.IDENTITY,dye:bool=false):
	return _add(p,_box_mesh(size,r),pos,basis,col,stroke,dye)

static func _sphere(p:Node3D,pos:Vector3,size:Vector3,col:String,stroke:float=.004,dye:bool=false):
	var mesh:=SphereMesh.new();mesh.radius=.5;mesh.height=1.;mesh.radial_segments=40;mesh.rings=24
	return _add(p,mesh,pos,Basis.from_scale(size),col,stroke/maxf(.05,minf(size.x,minf(size.y,size.z))),dye)

static func _cyl(p:Node3D,pos:Vector3,r:float,h:float,col:String,basis:Basis=Basis.IDENTITY,stroke:float=.003):
	var mesh:=CylinderMesh.new();mesh.top_radius=r;mesh.bottom_radius=r;mesh.height=h;mesh.radial_segments=48
	return _add(p,mesh,pos,basis,col,stroke)

static func _ring(p:Node3D,pos:Vector3,r:float,thick:float,basis:Basis,col:String,stroke:float=.003):
	var mesh:=TorusMesh.new();mesh.inner_radius=r-thick;mesh.outer_radius=r+thick;mesh.rings=48;mesh.ring_segments=16
	return _add(p,mesh,pos,basis,col,stroke)

static func _mesh_shell(points:PackedVector3Array, normals:PackedVector3Array, indices:PackedInt32Array)->ArrayMesh:
	var arr:=[];arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX]=points;arr[Mesh.ARRAY_NORMAL]=normals;arr[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr);return mesh

# Closed polygon extrusion with a shallow bevel, used for faceted jewels,
# arrows and buttons. Ring points must be CCW as seen from positive Z.
static func _poly(p:Node3D, pts:PackedVector2Array,pos:Vector3,depth:float,col:String,stroke:float=.003,basis:Basis=Basis.IDENTITY):
	var v:=PackedVector3Array();var n:=PackedVector3Array();var ids:=PackedInt32Array()
	var cnt:=pts.size()
	var center:=Vector2.ZERO
	for q in pts:center+=q
	center/=cnt
	for side in [-1,1]:
		var start:=v.size()
		v.append(Vector3(center.x,center.y,side*depth*.5));n.append(Vector3(0,0,side))
		for q in pts:
			v.append(Vector3(q.x,q.y,side*depth*.5));n.append(Vector3(0,0,side))
		for i in cnt:
			var a:=start+1+i;var b:=start+1+(i+1)%cnt
			if side>0:ids.append_array([start,b,a])
			else:ids.append_array([start,a,b])
	for i in cnt:
		var a:=pts[i];var b:=pts[(i+1)%cnt]
		var normal:=Vector3(b.y-a.y,a.x-b.x,0).normalized();var k:=v.size()
		for q in [a,b,b,a]:
			var local:=v.size()-k
			v.append(Vector3(q.x,q.y,depth*(.5 if local<2 else -.5)));n.append(normal)
		ids.append_array([k,k+2,k+1,k,k+3,k+2])
	_add(p,_mesh_shell(v,n,ids),pos,basis,col,stroke)

static func _remote(p:Node3D):
	var face:=Basis(Vector3.RIGHT,PI*.5)
	_box(p,Vector3(0,.14,0),Vector3(.32,.78,.15),.053,"9f487d",.005)
	_box(p,Vector3(0,.14,.012),Vector3(.312,.77,.145),.049,"f97fbf",.003,Basis.IDENTITY,true)
	_box(p,Vector3(0,.14,.084),Vector3(.246,.70,.043),.02,"eee5fa",.002)
	_box(p,Vector3(0,.493,.079),Vector3(.27,.105,.04),.019,"f5eafa",.002)
	var wheel:=Vector3(0,.374,.125)
	_cyl(p,wheel,.136,.039,"e0a127",face)
	_ring(p,wheel+Vector3(0,0,.022),.120,.012,face,"ffd766")
	var colors:=["f8ea29","fd9238","ed54a3","cb40d3","8f4cef","5238f0","249dec","48e1e4","73ea48"]
	for i in colors.size():
		var a:=TAU*i/colors.size();var b:=TAU*(i+1)/colors.size()
		var pts:=PackedVector2Array([Vector2.ZERO])
		for j in 7:
			var t:=lerpf(a,b,float(j)/6);pts.append(Vector2(cos(t),sin(t))*.111)
		_poly(p,pts,wheel+Vector3(0,0,.021),.012,colors[i],0.)
	_sphere(p,wheel+Vector3(0,0,.036),Vector3(.087,.087,.033),"ff75be",.0025)
	for s in [-1,1]:
		var y:float=.151+s*.044
		_box(p,Vector3(0,y,.126),Vector3(.194,.080,.045),.024,"f56cb1",.0028)
		var pts:=PackedVector2Array([Vector2(-.030,-.016*s),Vector2(.030,-.016*s),Vector2(0,.025*s)])
		if s<0:pts.reverse()
		_poly(p,pts,Vector3(0,y,.152),.004,"fff1b7",.001)
	_box(p,Vector3(0,.015,.126),Vector3(.157,.118,.043),.026,"ffedc8",.003)
	for i in 3:
		_sphere(p,Vector3((i-1)*.041,.015+(i-1)*.026,.155),Vector3(.027,.027,.014),"622b68",0.)
	_box(p,Vector3(0,-.139,.125),Vector3(.225,.135,.046),.036,"f978b8",.003)
	_box(p,Vector3(.166,.20,.030),Vector3(.047,.140,.052),.012,"f7bd4c",.003)
	_sphere(p,Vector3(.175,.231,.062),Vector3(.027,.027,.011),"ffd36e",.001)

static func _gun(p:Node3D):
	var z_axis:=Basis(Vector3.RIGHT,PI*.5)
	_box(p,Vector3(0,-.01,-.065),Vector3(.185,.265,.255),.066,"8d4aa7",.005,Basis(Vector3.RIGHT,-.23),true)
	_box(p,Vector3(0,.140,-.068),Vector3(.32,.26,.45),.075,"394bb4",.0055,Basis.IDENTITY,true)
	_box(p,Vector3(0,.21,-.055),Vector3(.257,.143,.386),.053,"5376dc",.003,Basis.IDENTITY,true)
	for s in [-1,1]:
		for i in 2:
			_box(p,Vector3(s*.163,.145+i*.062,-.075),Vector3(.015,.028,.157),.006,"40e6f4",.001)
		_sphere(p,Vector3(s*.173,.146,.119),Vector3(.117,.163,.163),"5867e4",.0035)
		_sphere(p,Vector3(s*.236,.146,.119),Vector3(.036,.103,.103),"d9abfb",.002)
	_cyl(p,Vector3(0,.146,.176),.144,.117,"354597",z_axis,.004)
	_cyl(p,Vector3(0,.146,.242),.102,.045,"7289e9",z_axis,.003)
	_sphere(p,Vector3(0,.146,.295),Vector3(.16,.16,.13),"2ee2ed",.003)
	_cyl(p,Vector3(0,.305,-.129),.092,.045,"8e3156",Basis.IDENTITY,.004)
	_sphere(p,Vector3(0,.335,-.129),Vector3(.158,.066,.158),"fb737f",.003)
	# Two swept gripper horns. The silhouettes copy the approved rounded blue
	# horseshoe arms and are closed continuous meshes.
	for s in [-1,1]:
		var path:=PackedVector3Array()
		for i in 25:
			var t:=float(i)/24
			path.append(Vector3(0,.146+s*(.075+.115*sin(t*PI*.78)),.189+.325*t))
		_tube(p,path,.066,.044,"6aabea",.0045)
		_tube(p,path,.047,.034,"83bcf9",0.,Vector3(-.027,0.,0.))

static func _tube(p:Node3D, path:PackedVector3Array, r0:float,r1:float,col:String,stroke:float=.003,offset:Vector3=Vector3.ZERO):
	var v:=PackedVector3Array();var n:=PackedVector3Array();var ids:=PackedInt32Array()
	const N=24
	for i in path.size():
		var f:=float(i)/(path.size()-1)
		var tangent:=(path[mini(path.size()-1,i+1)]-path[maxi(0,i-1)]).normalized()
		var u:=Vector3.RIGHT
		if absf(tangent.dot(u))>.98:u=Vector3.UP
		var w:=tangent.cross(u).normalized();u=w.cross(tangent).normalized()
		var radius:=lerpf(r0,r1,f)*sin(clampf(minf(f,1.-f)*7.,.015,1.)*PI*.5)
		for j in N:
			var a:=TAU*j/N;var normal:=u*cos(a)+w*sin(a)
			v.append(path[i]+offset+normal*radius);n.append(normal)
	for i in path.size()-1:
		for j in N:
			var k:=i*N+j;var l:=i*N+(j+1)%N
			ids.append_array([k,k+N,l,l,k+N,l+N])
	_add(p,_mesh_shell(v,n,ids),Vector3.ZERO,Basis.IDENTITY,col,stroke)

static func _compass(p:Node3D):
	var center:=Vector3(0,.12,0)
	_ring(p,center,.26,.037,Basis(Vector3.RIGHT,PI*.5),"d8a0f4",.0045)
	_ring(p,center,.23,.030,Basis(Vector3.FORWARD,.36),"68a8ec",.004)
	_ring(p,center+Vector3(0,.31,0),.052,.014,Basis(Vector3.RIGHT,PI*.5),"f9c986",.003)
	for s in [-1,1]:
		_sphere(p,center+Vector3(s*.218,s*.082,0),Vector3(.08,.084,.085),"ffcf81",.003)
	_sphere(p,center+Vector3(0,.268,0),Vector3(.087,.069,.081),"f7cc85",.002)
	# Actual faceted amethyst bipyramid.
	var v:=PackedVector3Array();var n:=PackedVector3Array();var ids:=PackedInt32Array()
	const sides=6
	for k in sides:
		var a:=TAU*k/sides;var b:=TAU*(k+1)/sides
		for signum in [-1,1]:
			var tri:=[Vector3(0,signum*.145,0),Vector3(cos(a)*.094,0,sin(a)*.094),Vector3(cos(b)*.094,0,sin(b)*.094)]
			if signum<0:tri.reverse()
			var normal:Vector3=(tri[2]-tri[0]).cross(tri[1]-tri[0]).normalized()
			if normal.dot(tri[0]+tri[1]+tri[2])<0.:
				tri.reverse();normal=-normal
			for q in tri:ids.append(v.size());v.append(q);n.append(normal)
	_add(p,_mesh_shell(v,n,ids),center,Basis(Vector3.UP,.23),"ba7bf4",.0035,true)

static func _ball(p:Node3D):
	var center:=Vector3(0,.035,.025)
	# Single spherical body divided by latitude, not overlapping half-spheres.
	var radius:=.194
	for half in 3:
		var v:=PackedVector3Array();var n:=PackedVector3Array();var ids:=PackedInt32Array()
		var a:float=[0.,PI*.5-.05,PI*.5+.05][half]
		var b:float=[PI*.5-.05,PI*.5+.05,PI][half]
		for row in 25:
			var phi:=lerpf(a,b,float(row)/24)
			for j in 49:
				var theta:=TAU*j/48;var norm:=Vector3(sin(phi)*cos(theta),cos(phi),sin(phi)*sin(theta))
				v.append(norm*radius);n.append(norm)
		for row in 24:
			for j in 48:
				var k:=row*49+j
				ids.append_array([k,k+49,k+1,k+1,k+49,k+50])
		_add(p,_mesh_shell(v,n,ids),center,Basis.IDENTITY,["c89ae9","513161","f1e8fa"][half],.004 if half!=1 else .002,half==0)
	var face:=Basis(Vector3.RIGHT,PI*.5)
	_cyl(p,center+Vector3(0,0,.183),.079,.037,"60406f",face,.0035)
	_cyl(p,center+Vector3(0,0,.210),.056,.023,"ddd5e4",face,.002)
	_sphere(p,center+Vector3(0,0,.228),Vector3(.081,.081,.022),"fffaff",.001)

static func _wand(p:Node3D):
	# The original rig's crescent and handle are authored in build.gd;
	# reuse it as a static mesh instead of approximating the established model.
	var build:=preload("res://luna/build.gd").new()
	build.paint.shader=preload("res://luna/cel.gdshader")
	build.paint.next_pass=ShaderMaterial.new()
	build.paint.next_pass.shader=preload("res://luna/line.gdshader")
	build.make_wand()
	for j in build.verts.size():
		build.uv.append(Vector2(.86,.8));build.contour.append(Vector2.ZERO)
	build.finish("Wand",null)
	var wand_mesh:=build.skeleton.get_node_or_null("Wand")
	if wand_mesh:
		build.skeleton.remove_child(wand_mesh)
		p.add_child(wand_mesh)
	build.skeleton.free()
