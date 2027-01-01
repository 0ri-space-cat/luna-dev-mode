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
		"pokeball","poke-ball","pokéball","poké-ball","tamagotchi": _ball(root)
		"wand": _wand(root)
		"portal-gun": _portal(root)
		"scanner": _scanner(root)
		"stamp": _stamp(root)
		"camera": _camera(root)
		"prism": _prism(root)
		"hourglass": _hourglass(root)
		"time-button": _time(root)
		"flute": _flute(root)
		"bestiary": _bestiary(root)
		"catalog": _catalog(root)
		"laptop": _laptop(root)
		"mia-lab": _lab(root)
		"luna-door": _door(root)
		"tamagotchi-care": _care(root)
		"lantern": _lantern(root)
		_:
			root.free()
			return null
	root.name="Held_"+id.replace("-","_")
	return root

const IDS: Array[String] = ["wand","remote","gravity-gun","portal-gun","compass","camera","prism","hourglass","time-button","flute","scanner","stamp","laptop","catalog","bestiary","mia-lab","luna-door","tamagotchi","tamagotchi-care"]
const TWO_HANDS: Array[String] = ["laptop","catalog","bestiary"]
static func bounds(root:Node3D)->AABB:
	var out:=AABB()
	var first:=true
	for item:Node in root.get_children():
		if item is MeshInstance3D:
			var a:AABB=item.transform*item.mesh.get_aabb()
			out=a if first else out.merge(a)
			first=false
	return out
static func recolor(root: Node3D, tint: Color, strength: float = 1.0) -> void:
	for child in root.get_children():
		if child is MeshInstance3D:
			var mat := child.material_override as ShaderMaterial
			if mat and child.has_meta("recolorable"):
				mat.set_shader_parameter("tint",tint)
				mat.set_shader_parameter("recolor_strength",clampf(strength,0.,1.))

# Exact authored F6 colourway families, mapped to the true 3D surfaces.
# The selected solar palette preserves the already approved geometry colours.
const TAMA_COATS:={"solar":["f9ca4e","fac72e","ff9d40","c38628","ffdf8d"],
	"rose":["ff9ec2","ffa5c4","df6e9a","ce6597","ffd6eb"],
	"lilac":["c5a0e9","d0a6f1","a06acb","9958ca","e6ceff"],
	"sky":["75cceb","87d5f7","4a8fcb","458abf","d4f5ff"],
	"mint":["a4e7bd","a0e5b6","ff9d40","39a67d","b8ffdf"],
	"coral":["f97176","ff8174","ff9d40","d65b50","ffd1bb"],
	"pearl":["c5cfdf","ffebc1","ff9d40","bc9b71","fff4d8"]}
const TAMA_LIGHT:={"solar":"ffb444","rose":"ff779e","lilac":"bb83ff",
	"sky":"5ccaff","mint":"78e7ae","coral":"ff8b79","pearl":"a5c9ef"}

static func apply_tama_theme(root:Node3D,part:String,palette:String,occupied:bool):
	if not is_instance_valid(root):return
	var coat:Array=TAMA_COATS.get(palette,TAMA_COATS.solar)
	for m in root.get_children():
		if not m is MeshInstance3D or not m.material_override is ShaderMaterial:continue
		var shader:ShaderMaterial=m.material_override
		if shader.shader!=PAINT:continue
		if not m.has_meta("tama_base_ink"):
			var ink:Color=shader.get_shader_parameter("ink")
			m.set_meta("tama_base_ink",ink.to_html(false))
		var code:String=m.get_meta("tama_base_ink")
		var next:=Color(code)
		if part=="ball":
			match code:
				"f9ca4e":next=Color(coat[0])
				"644438":
					if occupied:next=Color(TAMA_LIGHT.get(palette,TAMA_LIGHT.solar))
				"ffe5a0":
					if occupied:next=Color(TAMA_LIGHT.get(palette,TAMA_LIGHT.solar)).lerp(Color.WHITE,.28)
				"fff9e6":next=Color("fff9e6")
		elif part=="handheld":
			match code:
				"fac72e":next=Color(coat[1])
				"ff9d40":next=Color(coat[2])
				"3f3f1c":
					if occupied:next=Color(coat[3])
				"ffdf8d":next=Color(coat[4])
		if m.has_meta("tama_occupied_detail"):m.visible=occupied
		shader.set_shader_parameter("ink",next)

static func _add(p: Node3D, mesh: Mesh, pos: Vector3, basis: Basis, col: String, stroke: float=.004, dye: bool=false, authored_stroke:float=-1.) -> MeshInstance3D:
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
		line.set_shader_parameter("item_ink",true)
		# The old sphere stroke is divided by component scale so the spell ink
		# measured metres. Item ink uses the authored main/detail hierarchy,
		# not the inverse scale of a sesame seed or small ellipsoid.
		var authored:=stroke if authored_stroke<0. else authored_stroke
		line.set_shader_parameter("ink_weight",smoothstep(.00065,.0025,authored))
		line.set_shader_parameter("ink_extent",mesh.get_aabb().size)
		line.set_shader_parameter("ink_welded_normal",mesh is ArrayMesh and (mesh.surface_get_format(0)&Mesh.ARRAY_FORMAT_TEX_UV2)!=0)
		material.next_pass=line
	inst.material_override=material
	if dye: inst.set_meta("recolorable",true)
	p.add_child(inst)
	return inst

# Closed meshes often duplicate vertices at colour/material/normal seams.
# Give those positions one identical silhouette normal, while retaining the
# flat paint normal for the faceted bevels. UV2 is reserved here for this
# direction (octahedral encode); no source art UV or mesh dimensions change.
static func _outline_normal_uv(arr:Array):
	var points:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=arr[Mesh.ARRAY_NORMAL]
	var sum:Dictionary={}
	var keys:Array[Vector3i]=[]
	for i in points.size():
		var key:=Vector3i((points[i]*100000.).round())
		keys.append(key)
		sum[key]=sum.get(key,Vector3.ZERO)+normals[i]
	var data:=PackedVector2Array();data.resize(points.size())
	for i in points.size():
		var n:Vector3=sum[keys[i]]
		n=n.normalized() if n.length_squared()>.00001 else normals[i].normalized()
		n/=maxf(.00001,absf(n.x)+absf(n.y)+absf(n.z))
		var q:=Vector2(n.x,n.y)
		if n.z<0.:
			q=Vector2(1.-absf(q.y),1.-absf(q.x))*Vector2(-1. if q.x<0. else 1.,-1. if q.y<0. else 1.)
		data[i]=q
	arr[Mesh.ARRAY_TEX_UV2]=data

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
	_outline_normal_uv(arr)
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	return mesh

static func _box(p:Node3D,pos:Vector3,size:Vector3,r:float,col:String,stroke:float=.004,basis:Basis=Basis.IDENTITY,dye:bool=false):
	return _add(p,_box_mesh(size,r),pos,basis,col,stroke,dye)

static func _sphere(p:Node3D,pos:Vector3,size:Vector3,col:String,stroke:float=.004,dye:bool=false):
	var mesh:=SphereMesh.new();mesh.radius=.5;mesh.height=1.;mesh.radial_segments=40;mesh.rings=24
	return _add(p,mesh,pos,Basis.from_scale(size),col,stroke/maxf(.05,minf(size.x,minf(size.y,size.z))),dye,stroke)

static func _cyl(p:Node3D,pos:Vector3,r:float,h:float,col:String,basis:Basis=Basis.IDENTITY,stroke:float=.003):
	var mesh:=CylinderMesh.new();mesh.top_radius=r;mesh.bottom_radius=r;mesh.height=h;mesh.radial_segments=48
	return _add(p,mesh,pos,basis,col,stroke)

static func _ring(p:Node3D,pos:Vector3,r:float,thick:float,basis:Basis,col:String,stroke:float=.003):
	var mesh:=TorusMesh.new();mesh.inner_radius=r-thick;mesh.outer_radius=r+thick;mesh.rings=48;mesh.ring_segments=16
	return _add(p,mesh,pos,basis,col,stroke)

static func _mesh_shell(points:PackedVector3Array, normals:PackedVector3Array, indices:PackedInt32Array)->ArrayMesh:
	var arr:=[];arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX]=points;arr[Mesh.ARRAY_NORMAL]=normals;arr[Mesh.ARRAY_INDEX]=indices
	_outline_normal_uv(arr)
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr);return mesh

# Closed polygon extrusion with a shallow bevel, used for faceted jewels,
# arrows and buttons. Ring points must be CCW as seen from positive Z.
static func _poly(p:Node3D, pts:PackedVector2Array,pos:Vector3,depth:float,col:String,stroke:float=.003,basis:Basis=Basis.IDENTITY):
	var v:=PackedVector3Array();var n:=PackedVector3Array();var ids:=PackedInt32Array()
	pts=pts.duplicate()
	var cnt:=pts.size()
	var area:=0.
	for i in cnt:
		area+=pts[i].cross(pts[(i+1)%cnt])
	if area<0.:pts.reverse()
	var triangles:=Geometry2D.triangulate_polygon(pts)
	if triangles.is_empty():return
	for side in [-1,1]:
		var start:=v.size()
		for q in pts:
			v.append(Vector3(q.x,q.y,side*depth*.5));n.append(Vector3(0,0,side))
		for i in range(0,triangles.size(),3):
			var a:=start+triangles[i];var b:=start+triangles[i+1];var c:=start+triangles[i+2]
			if side>0:ids.append_array([a,c,b])
			else:ids.append_array([a,b,c])
	for i in cnt:
		var a:=pts[i];var b:=pts[(i+1)%cnt]
		var normal:=Vector3(b.y-a.y,a.x-b.x,0).normalized();var k:=v.size()
		for q in [a,b,b,a]:
			var local:=v.size()-k
			v.append(Vector3(q.x,q.y,depth*(.5 if local<2 else -.5)));n.append(normal)
		ids.append_array([k,k+1,k+2,k,k+2,k+3])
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
		_add(p,_mesh_shell(v,n,ids),center,Basis.IDENTITY,["f9ca4e","644438","fff0d3"][half],.004 if half!=1 else .002,half==0)
	var face:=Basis(Vector3.RIGHT,PI*.5)
	_cyl(p,center+Vector3(0,0,.183),.079,.037,"835937",face,.0035)
	_cyl(p,center+Vector3(0,0,.210),.056,.023,"ffe5a0",face,.002)
	_sphere(p,center+Vector3(0,0,.228),Vector3(.081,.081,.022),"fff9e6",.001)
	# A charged Pokeball lights the existing button rim and spherical seam.
	var charged:MeshInstance3D=_ring(p,center+Vector3(0,0,.219),.058,.004,face,"ffe5a0",.001)
	charged.set_meta("tama_occupied_detail",true);charged.hide()

static func _wand(p:Node3D):
	# Same physical origin, shaft direction, moon hub and star emitter as the
	# approved original. The actual bevelled crystal has broad lavender
	# facets like the original 2D icon, not a featureless rounded tube.
	var axis:=Vector3(.519,.855,0)
	var hub:=axis*.559
	var axis_basis:=Basis(Quaternion(Vector3.UP,axis.normalized()))
	var handle:Array[Vector2]=[Vector2(.001,-.185),Vector2(.020,-.181),Vector2(.033,-.165),Vector2(.036,-.143),Vector2(.035,.015),Vector2(.034,.180),Vector2(.040,.315),Vector2(.039,.402),Vector2(.001,.435)]
	_add(p,_lathe_profile(handle,1.0),Vector3.ZERO,axis_basis,"ce9ae7",.0035)
	# A softly bevelled rose clasp separates shaft and moon; no extraneous
	# decorative bands or a separate floating handle.
	var collar:Array[Vector2]=[Vector2(.038,-.039),Vector2(.047,-.035),Vector2(.056,-.021),Vector2(.058,0.),Vector2(.056,.021),Vector2(.047,.035),Vector2(.038,.038)]
	_add(p,_lathe_profile(collar),axis*.331,axis_basis,"ff85be",.0034)
	# Shaft ends inside the closed crystal; an overlaid socket would
	# produce a spurious round facet on the front of the crescent.
	var tilt:=Basis(Vector3.BACK,.21)
	_wand_crescent(p,hub,tilt)
	var star_center:=hub+(tilt*Vector3(.056,0,0))*Vector3(1.34,1.34,1.13)
	_wand_star(p,star_center,.111,tilt)

static func _wand_crescent(p:Node3D,center:Vector3,basis:Basis):
	# Paired circular arcs meet at both tapered horns. A closed octagonal
	# section along the curve yields a faceted jewel with a smooth outer
	# silhouette; shared smooth outline normals prevent double ink seams.
	const SEG:=28
	var outer:=.172*1.34
	var shift:=.085*1.34
	var inner:=.139*1.34
	var joint:float=(outer*outer+shift*shift-inner*inner)/(2.*shift)
	var a0:=acos(joint/outer)
	var b0:=acos((joint-shift)/inner)
	var v:=PackedVector3Array();var n:=PackedVector3Array();var colors:=PackedColorArray();var idx:=PackedInt32Array()
	var fractions:=[0.,.10,.49,.87,1.,.87,.49,.10]
	var depths:=[0.,.59,1.,.53,0.,-.53,-1.,-.59]
	var sections:Array[PackedVector3Array]=[];var section_normals:Array[PackedVector3Array]=[]
	for j in SEG+1:
		var f:=float(j)/SEG
		var a:=lerpf(a0,TAU-a0,f);var b:=lerpf(b0,TAU-b0,f)
		var out:=Vector3(cos(a),sin(a),0.)*outer
		var inside:=Vector3(shift,0.,0.)+Vector3(cos(b),sin(b),0.)*inner
		var inward:Vector3=out.direction_to(inside)
		if inward.length_squared()<.001:inward=Vector3.RIGHT
		var thickness:=.050*pow(maxf(0.,sin(PI*f)),.58)
		var row:=PackedVector3Array();var nr:=PackedVector3Array()
		for k in 8:
			var point:Vector3=out.lerp(inside,fractions[k])+Vector3.BACK*thickness*depths[k]
			row.append(point)
			var cross:Vector3=inward*(fractions[k]-.49)*1.70+Vector3.BACK*depths[k]
			nr.append(cross.normalized())
		sections.append(row);section_normals.append(nr)
	# Broad, intentionally chosen crystal faces. Seven colour regions,
	# subdivided only for a clean curved silhouette, not checker tiles.
	var face:=[Color("bd84dc"),Color("e1b4ef"),Color("b880d4"),Color("9461bc"),Color("ad76d1"),Color("d4a0e8"),Color("a971cb")]
	for j in SEG:
		for k in 8:
			var l:=(k+1)%8
			var col:Color=face[mini(6,j/4)]
			if k in [0,7]:col=col.lightened(.11)
			elif k in [2,3,4,5]:col=col.darkened(.11)
			elif k==6:col=col.lightened(.055)
			var points:=[sections[j][k],sections[j+1][k],sections[j+1][l],sections[j][l]]
			var normals:=[section_normals[j][k],section_normals[j+1][k],section_normals[j+1][l],section_normals[j][l]]
			for tri:Array in [[0,1,2],[0,2,3]]:
				var tx:=tri.duplicate()
				var expected:Vector3=(normals[tx[0]]+normals[tx[1]]+normals[tx[2]]).normalized()
				if (points[tx[1]]-points[tx[0]]).cross(points[tx[2]]-points[tx[0]]).dot(expected)>0.:
					var tmp=tx[1];tx[1]=tx[2];tx[2]=tmp
				var start:=v.size()
				for ii:int in tx:
					v.append(points[ii]);n.append(normals[ii]);colors.append(col)
				idx.append_array([start,start+1,start+2])
	var arrays:=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=v;arrays[Mesh.ARRAY_NORMAL]=n;arrays[Mesh.ARRAY_INDEX]=idx;arrays[Mesh.ARRAY_COLOR]=colors
	_outline_normal_uv(arrays)
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var solid:=_add(p,mesh,center,basis,"ffffff",.0034)
	(solid.material_override as ShaderMaterial).set_shader_parameter("use_vertex_ink",true)

static func _wand_star(p:Node3D,center:Vector3,radius:float,basis:Basis):
	# A single beveled star, not two stacked pyramids or an outline that
	# expands separate side normals into checkerboard speckles.
	var pts:=PackedVector2Array()
	for i in 10:
		var theta:=PI*.5+TAU*float(i)/10.
		pts.append(Vector2(cos(theta),sin(theta))*radius*(1. if i%2==0 else .44))
	var interior:=pts.duplicate()
	for i in interior.size():interior[i]*=.89
	var v:=PackedVector3Array();var n:=PackedVector3Array();var colors:=PackedColorArray();var ids:=PackedInt32Array()
	for signum in [-1,1]:
		var z:float=.018*signum
		for i in pts.size():
			var j:=(i+1)%pts.size();var a:=pts[i];var b:=pts[j];var u:=interior[i];var w:=interior[j]
			var normal:Vector3=(Vector3(b.y-a.y,a.x-b.x,0).normalized()+Vector3.BACK*signum).normalized()
			var c:=Color("91416e")
			_colored_triangle(v,n,colors,ids,Vector3(a.x,a.y,0),Vector3(b.x,b.y,0),Vector3(w.x,w.y,z),c,normal)
			_colored_triangle(v,n,colors,ids,Vector3(a.x,a.y,0),Vector3(w.x,w.y,z),Vector3(u.x,u.y,z),c,normal)
		var center_height:float=.034*signum
		for i in interior.size():
			var j:=(i+1)%interior.size();var a:=interior[i];var b:=interior[j]
			var tone:=Color("ffd0e1") if i in [0,1,2] else Color("fa8abd") if i in [3,4,5,9] else Color("e578ad")
			_colored_triangle(v,n,colors,ids,Vector3.ZERO+Vector3.BACK*center_height,Vector3(a.x,a.y,z),Vector3(b.x,b.y,z),tone,Vector3.BACK*signum)
	var arr:=[];arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX]=v;arr[Mesh.ARRAY_NORMAL]=n;arr[Mesh.ARRAY_INDEX]=ids;arr[Mesh.ARRAY_COLOR]=colors
	_outline_normal_uv(arr)
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	var solid:=_add(p,mesh,center,basis,"ffffff",.0022)
	(solid.material_override as ShaderMaterial).set_shader_parameter("use_vertex_ink",true)

# Decorative symbols are raised, closed relief polygons; all covers and
# screens have independent solid geometry, not a pasted image plane.
static func _star(p:Node3D,pos:Vector3,r:float,col:String,stroke:=.002,basis:=Basis.IDENTITY):
	var pts:=PackedVector2Array()
	for i in 10:
		var a:=PI*.5+TAU*i/10.
		pts.append(Vector2(cos(a),sin(a))*r*(1. if i%2==0 else .42))
	_poly(p,pts,pos,.014,col,stroke,basis)
static func _diamond(p:Node3D,pos:Vector3,r:float,col:String,basis:=Basis.IDENTITY):
	_poly(p,PackedVector2Array([Vector2(0,-r),Vector2(r*.56,0),Vector2(0,r),Vector2(-r*.56,0)]),pos,.04,col,.002,basis)
static func _arc(p:Node3D,center:Vector3,rad:Vector2,a:float,b:float,col:String,r:float,outline:=.003):
	var path:=PackedVector3Array()
	for i in 29:
		var t:=lerpf(a,b,float(i)/28.)
		path.append(center+Vector3(cos(t)*rad.x,sin(t)*rad.y,0))
	_tube(p,path,r,r,col,outline)


static func _portal(p:Node3D):
	var z:=Basis(Vector3.RIGHT,PI*.5)
	# Original white pod extends well past the dark emitter collar.
	_sphere(p,Vector3(0,.14,-.205),Vector3(.35,.34,.72),"f4edf5",.004,true)
	_sphere(p,Vector3(0,.032,-.135),Vector3(.30,.11,.52),"dac9ea",.002)
	_box(p,Vector3(0,.03,0),Vector3(.15,.23,.20),.047,"433959",.003)
	_cyl(p,Vector3(0,.14,.12),.151,.19,"51455f",z,.004)
	_cyl(p,Vector3(0,.14,.246),.157,.081,"3e3455",z,.003)
	_cyl(p,Vector3(0,.14,.306),.14,.057,"463a5b",z,.003)
	_ring(p,Vector3(0,.14,.338),.120,.019,z,"2be3f4",.002)
	_cyl(p,Vector3(0,.14,.342),.098,.020,"231c36",z,.003)
	for s in [-1,1]:
		_box(p,Vector3(s*.143,.14,.095),Vector3(.024,.068,.12),.012,"9b8cb2",.002)
	# Long three articulated claws arc around the emitter then curl forward
	# into a distinct tip, rather than disappearing into the short barrel.
	for i in 3:
		var path:=PackedVector3Array()
		var a:=TAU*i/3.+.24
		var spokes:=Vector3(cos(a),sin(a),0)
		var base:=Vector3(0,.14,.031)+spokes*.148
		_sphere(p,base,Vector3.ONE*.083,"6e6385",.0025)
		for j in 35:
			var t:=float(j)/34.
			var rad:=.148+.114*sin(t*PI*.88)-.014*t
			path.append(Vector3(0,.14,.031+t*.425)+spokes*rad)
		_tube(p,path,.024,.021,"514b6f",.003)
		_sphere(p,path[-1],Vector3.ONE*.049,"d7c6e8",.002)

static func _scanner(p:Node3D):
	_box(p,Vector3(0,-.015,-.03),Vector3(.16,.27,.15),.049,"8ea7d8",.004,Basis(Vector3.RIGHT,-.21),true)
	for i in 3:_box(p,Vector3(0,-.105+i*.06,-.104),Vector3(.10,.024,.016),.007,"6e83b0",.001)
	_box(p,Vector3(0,.155,.05),Vector3(.29,.20,.43),.055,"f4e4e1",.005)
	_box(p,Vector3(0,.155,.255),Vector3(.227,.147,.045),.024,"0b82a8",.003)
	_box(p,Vector3(0,.155,.281),Vector3(.18,.105,.024),.014,"32d0e3",.002)
	for s in [-1,1]:
		_box(p,Vector3(s*.142,.16,.085),Vector3(.014,.093,.23),.006,"0b82a8",.001)
		_box(p,Vector3(s*.152,.16,.09),Vector3(.012,.065,.185),.005,"32d0e3",.001)
	_box(p,Vector3(0,.048,.077),Vector3(.102,.060,.064),.020,"32d0e3",.002)
	_box(p,Vector3(0,.266,.005),Vector3(.09,.022,.096),.007,"fcecc8",.001)

static func _camera(p:Node3D):
	var z:=Basis(Vector3.RIGHT,PI*.5)
	_box(p,Vector3(0,.07,0),Vector3(.52,.34,.19),.10,"f3e1da",.005)
	_box(p,Vector3(-.208,.055,.075),Vector3(.13,.25,.085),.040,"ab67d1",.003)
	_cyl(p,Vector3(.065,.07,.111),.159,.104,"7e35b0",z,.004)
	_ring(p,Vector3(.065,.07,.182),.153,.030,z,"f3e1da",.003)
	_sphere(p,Vector3(.065,.07,.178),Vector3(.237,.237,.107),"7e35b0",.003)
	_sphere(p,Vector3(.102,.113,.229),Vector3(.05,.038,.015),"fceff0",0.)
	_cyl(p,Vector3(-.148,.254,-.01),.059,.028,"f7dec5",Basis.IDENTITY,.002)
	_box(p,Vector3(.14,.258,-.02),Vector3(.22,.038,.12),.018,"f3ded7",.003)

static func _stamp(p:Node3D):
	_box(p,Vector3(0,.02,.025),Vector3(.32,.23,.29),.045,"20c2cf",.004)
	_box(p,Vector3(0,-.08,.025),Vector3(.34,.07,.30),.022,"17eae3",.003)
	_box(p,Vector3(0,.055,.176),Vector3(.235,.10,.018),.012,"78ebed",.002)
	_diamond(p,Vector3(0,.055,.188),.042,"e6edfd")
	_arc(p,Vector3(0,.145,0),Vector2(.147,.22),0.,PI,"b0c6ea",.048,.003)
	_arc(p,Vector3(0,.145,.012),Vector2(.147,.22),.15,PI-.15,"e6edfd",.030,.001)
	for s in [-1,1]:_sphere(p,Vector3(s*.147,.145,0),Vector3(.069,.09,.08),"a0d8f8",.003)


# One closed convex mesh, with non-overlapping bevels and face facets.
# The separate coplanar relief triangles on the old bottom rim flickered
# at preview scale. Here each triangle has exactly one owner and material.
static func _colored_triangle(v:PackedVector3Array,n:PackedVector3Array,colors:PackedColorArray,ids:PackedInt32Array,a:Vector3,b:Vector3,c:Vector3,col:Color,normal:Vector3):
	var i:=v.size()
	if (b-a).cross(c-a).dot(normal)>0.:
		var temp:=b;b=c;c=temp
	v.append_array([a,b,c])
	for j in 3:n.append(normal);colors.append(col)
	ids.append_array([i,i+1,i+2])

static func _prism(p:Node3D):
	var pts:=PackedVector2Array([Vector2(-.29,-.12),Vector2(.24,-.12),Vector2(.29,-.085),Vector2(.19,.084),Vector2(.135,.182),Vector2(.037,.365),Vector2(.006,.382),Vector2(-.032,.366),Vector2(-.30,-.084)])
	var center:=Vector2(.0,.08)
	var inner:=PackedVector2Array()
	for q in pts:inner.append(center+(q-center)*.91)
	var verts:=PackedVector3Array();var normals:=PackedVector3Array();var colors:=PackedColorArray();var ids:=PackedInt32Array()
	var front_colors:=["79dce4","65bddb","659ece","f29bdb","9f91dc","a79bdf","a79bdf","a89ae2","b9b3ed"]
	for i in pts.size():
		var j:=(i+1)%pts.size()
		var a:=pts[i];var b:=pts[j];var u:=inner[i];var w:=inner[j]
		var side:=Vector3(b.y-a.y,a.x-b.x,0).normalized()
		var a0:=Vector3(a.x,a.y,-.055);var b0:=Vector3(b.x,b.y,-.055)
		var a1:=Vector3(a.x,a.y,.055);var b1:=Vector3(b.x,b.y,.055)
		var c:=Color("9285c9")
		_colored_triangle(verts,normals,colors,ids,a0,b0,b1,c,side)
		_colored_triangle(verts,normals,colors,ids,a0,b1,a1,c,side)
		for signum in [-1,1]:
			var z:float=.055*signum
			var zi:float=.082*signum
			var outer_a:=Vector3(a.x,a.y,z);var outer_b:=Vector3(b.x,b.y,z)
			var inner_a:=Vector3(u.x,u.y,zi);var inner_b:=Vector3(w.x,w.y,zi)
			var bevel_normal:Vector3=(side+Vector3.BACK*signum).normalized()
			var bevel_color:=Color("c4eff2" if i<2 or i==8 else "e5ddfa" if i>=6 else "aca3e6")
			_colored_triangle(verts,normals,colors,ids,outer_a,outer_b,inner_b,bevel_color,bevel_normal)
			_colored_triangle(verts,normals,colors,ids,outer_a,inner_b,inner_a,bevel_color,bevel_normal)
			var hub:=Vector3(.020,.026,zi)
			var face_color:=Color(front_colors[i])
			_colored_triangle(verts,normals,colors,ids,inner_a,inner_b,hub,face_color,Vector3.BACK*signum)
	var arr:=[];arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX]=verts;arr[Mesh.ARRAY_NORMAL]=normals;arr[Mesh.ARRAY_INDEX]=ids;arr[Mesh.ARRAY_COLOR]=colors
	_outline_normal_uv(arr)
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	var solid:=_add(p,mesh,Vector3.ZERO,Basis.IDENTITY,"ffffff",.0045)
	(solid.material_override as ShaderMaterial).set_shader_parameter("use_vertex_ink",true)
	# Two clean, inset glass glints, entirely above the continuous surface.
	for signum in [-1,1]:
		var f:=Vector3(0,0,.085*signum)
		_poly(p,PackedVector2Array([Vector2(-.133,.104),Vector2(-.107,.104),Vector2(-.050,.194),Vector2(-.078,.194)]),f,.002,"fff8eb",0.)
		_poly(p,PackedVector2Array([Vector2(-.167,.052),Vector2(-.139,.052),Vector2(-.116,.083),Vector2(-.144,.083)]),f,.002,"fff8eb",0.)


static func _hourglass(p:Node3D):
	# Honey-orange frame, light peach glass, sand with warmer highlights.
	for s in [-1,1]:
		_cyl(p,Vector3(0,.10+s*.30,0),.19,.065,"e9984c",Basis.IDENTITY,.004)
		_cyl(p,Vector3(0,.10+s*.255,0),.164,.030,"ffc583",Basis.IDENTITY,.002)
		_sphere(p,Vector3(0,.10+s*.15,0),Vector3(.281,.30,.281),"ffddc6",.004)
		_sphere(p,Vector3(0,.10+s*.191,.063),Vector3(.235,.105,.225),"f6b65b",.002)
		_sphere(p,Vector3(-.07,.10+s*.11,.125),Vector3(.034,.083,.012),"fff2d6",0.)
	_cyl(p,Vector3(0,.10,0),.025,.13,"ed9c45",Basis.IDENTITY,.001)
	var path:=PackedVector3Array()
	for i in 49:
		var t:=float(i)/48.
		path.append(Vector3(sin(TAU*t)*.207,-.18+t*.56,cos(TAU*t)*.165))
	_tube(p,path,.038,.038,"f0a25d",.004)

static func _time(p:Node3D):
	_cyl(p,Vector3(0,.015,0),.252,.15,"56145d",Basis.IDENTITY,.005)
	_cyl(p,Vector3(0,.118,0),.214,.085,"d53963",Basis.IDENTITY,.003)
	_sphere(p,Vector3(0,.155,0),Vector3(.41,.152,.41),"fd5d7e",.004)
	for i in 6:
		var a:=TAU*i/6
		_box(p,Vector3(sin(a)*.235,.015,cos(a)*.235),Vector3(.086,.098,.045),.012,"fedf9e",.002,Basis(Vector3.UP,a))
	for s in [-1,1]:
		_poly(p,PackedVector2Array([Vector2(-.065,0),Vector2(.028,-.055),Vector2(.028,.055)]),Vector3(s*.06,.246,0),.009,"fedf9e",.001,Basis(Vector3.RIGHT,-PI*.5))


static func _flute(p:Node3D):
	# Five hollow-topped hexagonal crystal tubes; tapered facets and
	# individual cut tips replicate the sculpted crystal pan flute.
	for i in 5:
		var l:=.56-i*.073
		var x:float=(i-2)*.103
		var top:=.25
		var tip:=top-l
		for facet in 8:
			var a:=TAU*facet/8.+PI/8.
			var b:=TAU*(facet+1)/8.+PI/8.
			var u:=Vector3(cos(a),0,sin(a));var v:=Vector3(cos(b),0,sin(b))
			var r0:=.052
			# Separate planar faces, not a smooth cylinder.
			var face:=[Vector3(x,top,0)+u*r0,Vector3(x,top,0)+v*r0,Vector3(x,tip+.10,0)+v*r0*.94,Vector3(x,tip+.10,0)+u*r0*.94]
			_facet(p,[face[0],face[3],face[2],face[1]],["aabefb","77a1f0","8ebbf4","b7a4f0","a088dc","8f82c9","9f99e8","aab9ff"][facet],.0018)
			_facet(p,[face[3],Vector3(x,tip,0),face[2]],["c0a3ed","a385e9","b0a7f6","c4abf5","9875d0","b799e7","d9bcff","bca0f2"][facet],.0018)
		# Real rim with an inset darker bore; the interior is not a painted hole.
		var rim:=TorusMesh.new();rim.inner_radius=.036;rim.outer_radius=.055;rim.rings=8;rim.ring_segments=12
		_add(p,rim,Vector3(x,top,0),Basis.IDENTITY,"d6bdf8",.002)
		_cyl(p,Vector3(x,top-.021,0),.039,.012,"554392",Basis.IDENTITY,.001)
		# A subtle actual seam picks out the facets in the original illustration.
		var line:=PackedVector3Array([Vector3(x-.020,top-.032,.046),Vector3(x-.020,tip+.096,.044),Vector3(x,tip+.015,.008)])
		_tube(p,line,.0035,.0035,"e0cbff",0.)
	for y in [.11,.18]:_box(p,Vector3(0,y,.003),Vector3(.55,.038,.135),.014,"edb955",.003)
	_diamond(p,Vector3(0,.147,.102),.076,"ffda76")

# Surface of a closed faceted solid, clockwise for Godot's front face.
static func _facet(p:Node3D,face:Array,col:String,stroke:float):
	var v:=PackedVector3Array(face)
	var normal:Vector3=(v[2]-v[0]).cross(v[1]-v[0]).normalized()
	var n:=PackedVector3Array()
	var ids:=PackedInt32Array()
	for q in v:n.append(normal)
	for j in range(1,v.size()-1):ids.append_array([0,j,j+1])
	_add(p,_mesh_shell(v,n,ids),Vector3.ZERO,Basis.IDENTITY,col,stroke)

static func _bestiary(p:Node3D):
	# Cream field guide; olive spine, stitched border and three relief creatures.
	_box(p,Vector3(0,.16,0),Vector3(.52,.65,.103),.029,"6c7036",.004)
	_box(p,Vector3(.014,.16,.01),Vector3(.47,.59,.109),.020,"f7e4c4",.002)
	_box(p,Vector3(0,.165,.075),Vector3(.49,.62,.034),.018,"fae6c6",.003)
	_box(p,Vector3(-.23,.16,.02),Vector3(.06,.64,.14),.016,"887d3c",.003)
	for y in [-.10,.42]:
		for i in 10:_box(p,Vector3(-.18+i*.041,y,.096),Vector3(.022,.008,.009),.003,"cea46d",0.)
	for x in [-.184,.195]:
		for i in 12:_box(p,Vector3(x,-.067+i*.042,.096),Vector3(.008,.021,.009),.003,"cea46d",0.)
	# Fox mask and ears
	_poly(p,PackedVector2Array([Vector2(-.095,.035),Vector2(-.09,.135),Vector2(-.025,.095),Vector2(.037,.135),Vector2(.06,.045),Vector2(-.01,-.055)]),Vector3(-.055,.27,.111),.022,"df7948",.003)
	_poly(p,PackedVector2Array([Vector2(-.065,.017),Vector2(0,-.04),Vector2(.047,.017),Vector2(0,-.055)]),Vector3(-.055,.27,.128),.008,"fde1c2",.001)
	# Rabbit ears and face
	for x in [.015,.071]:_sphere(p,Vector3(x,.18,.108),Vector3(.034,.10,.02),"f6d8af",.0015)
	_sphere(p,Vector3(.045,.12,.11),Vector3(.129,.084,.026),"fceaca",.002)
	# Mint slime, two eyes
	_sphere(p,Vector3(-.05,-.015,.109),Vector3(.132,.076,.025),"75bca8",.002)
	for x in [-.073,-.031]:_sphere(p,Vector3(x,-.012,.126),Vector3(.015,.021,.009),"fae6c6",0.)
	for i in 3:
		_sphere(p,Vector3(.11+i*.021,.34+i*.027,.112),Vector3(.042,.020,.013),"6c7036",0.)
	_box(p,Vector3(-.12,-.18,.042),Vector3(.065,.12,.022),.008,"df7948",.002)

static func _catalog(p:Node3D):
	for s in [-1,1]:
		var b:=Basis(Vector3.UP,-s*.13)
		var c:=Vector3(s*.195,.16,0)
		_box(p,c,Vector3(.39,.55,.067),.025,"dca4e9",.004,b)
		_box(p,c+Vector3(0,0,.049),Vector3(.344,.50,.040),.016,"11d1de",.003,b)
		_box(p,c+Vector3(0,0,.074),Vector3(.307,.46,.017),.012,"93edf5",.001,b)
		for i in 4:
			_box(p,c+Vector3(0,.09-.073*i,.09),Vector3(.24,.027,.014),.006,"0ec5dd",0.,b)
	for y in [-.11,.16,.43]:_sphere(p,Vector3(0,y,0),Vector3(.092,.10,.089),"dca4e9",.003)
	# The illustrated little fox badge on the right page.
	_box(p,Vector3(.21,.26,.106),Vector3(.155,.146,.018),.018,"f9deea",.002)
	_poly(p,PackedVector2Array([Vector2(-.06,.016),Vector2(-.055,.064),Vector2(-.01,.035),Vector2(.06,.062),Vector2(.055,.0),Vector2(0,-.039)]),Vector3(.21,.26,.121),.013,"e6b287",.002)
	for x in [.19,.23]:_sphere(p,Vector3(x,.253,.137),Vector3(.013,.016,.009),"3e4a89",0.)
	for s in [-1,1]:_box(p,Vector3(s*.402,.16,.012),Vector3(.055,.10,.067),.012,"f4d378" if s<0 else "97e4a4",.002)

static func _laptop(p:Node3D):
	_box(p,Vector3(0,.01,0),Vector3(.58,.064,.40),.032,"e999ed",.004)
	_box(p,Vector3(0,.045,0),Vector3(.544,.024,.375),.011,"fef6fc",.002)
	for row in 3:
		for col in 8:
			_box(p,Vector3((col-3.5)*.056,.061,-.125+row*.057),Vector3(.047,.009,.042),.004,"a88cd7",.0009)
	_box(p,Vector3(0,.061,.125),Vector3(.166,.009,.085),.009,"f0deee",.001)
	# One common hinge and inclined lid frame for *all* screen pieces.
	# The previous offsets were in world Z so the three planes and tiles did
	# not travel together on the inclined lid; the connectors were unrotated.
	var b:=Basis(Vector3.RIGHT,-.18)
	var hinge:=Vector3(0,.062,-.148)
	var lid:=hinge+b*Vector3(0,.199,0)
	_cyl(p,hinge,.019,.474,"d063bd",Basis(Vector3.BACK,PI*.5),.0025)
	_box(p,lid,Vector3(.576,.421,.065),.028,"e999ed",.004,b)
	_box(p,lid+b*Vector3(0,0,.033),Vector3(.533,.378,.038),.023,"fef6fc",.003,b)
	_box(p,lid+b*Vector3(0,0,.054),Vector3(.463,.301,.022),.016,"5546a2",.002,b)
	# Connected three-node Crystal mark, inset safely in the actual screen.
	for i in 2:
		_box(p,lid+b*Vector3((i-.5)*.133,-.011,.067),Vector3(.056,.013,.008),.003,"f0deee",0.,b)
	for i in 3:
		_box(p,lid+b*Vector3((i-1)*.133,-.011,.073),Vector3(.102,.078,.014),.012,["e999ed","92ebd4","f7e594"][i],.001,b)
	for s in [-1,1]:
		var pad:MeshInstance3D=_sphere(p,lid+b*Vector3(s*.255,.168,.006),Vector3(.080,.069,.072),"d063bd",.002)
		pad.basis=b*pad.basis


# Continuous rounded vessel with a shaped narrow neck and bulb. The
# profile is sampled smoothly rather than joining separate spheres.
static func _lathe_profile(profile:Array[Vector2],depth_scale:float=1.)->ArrayMesh:
	var verts:=PackedVector3Array();var normals:=PackedVector3Array();var ids:=PackedInt32Array()
	var rings:Array[Vector2]=[]
	for i in range(profile.size()-1):
		for step in 7:
			var t:=float(step)/7.
			var a:Vector2=profile[maxi(0,i-1)]
			var b:Vector2=profile[i];var c:Vector2=profile[i+1];var d:Vector2=profile[mini(profile.size()-1,i+2)]
			var q:Vector2=b.cubic_interpolate(c,a,d,t)
			q.x=maxf(.0001,q.x);rings.append(q)
	rings.append(profile[-1])
	const N:=72
	for i in rings.size():
		var point:=rings[i]
		var delta:Vector2=rings[mini(rings.size()-1,i+1)]-rings[maxi(0,i-1)]
		var slope:=delta.x/maxf(.0001,delta.y)
		for j in N+1:
			var theta:=TAU*float(j)/N
			verts.append(Vector3(point.x*cos(theta),point.y,point.x*sin(theta)*depth_scale))
			normals.append(Vector3(cos(theta),-slope,sin(theta)/depth_scale).normalized())
	for i in range(rings.size()-1):
		for j in N:
			var k:=i*(N+1)+j
			ids.append_array([k,k+1,k+N+1,k+1,k+N+2,k+N+1])
	return _mesh_shell(verts,normals,ids)

static func _profile_radius(profile:Array[Vector2],y:float)->float:
	for i in range(profile.size()-1):
		if y<=profile[i+1].y:
			return lerpf(profile[i].x,profile[i+1].x,clampf(inverse_lerp(profile[i].y,profile[i+1].y,y),0.,1.))
	return profile[-1].x

static func _lab_stopper(p:Node3D):
	var profile:Array[Vector2]=[Vector2(.096,.451),Vector2(.118,.462),Vector2(.105,.507),Vector2(.066,.536)]
	var v:=PackedVector3Array();var n:=PackedVector3Array();var color:=PackedColorArray();var ids:=PackedInt32Array()
	for i in 8:
		var theta:=TAU*float(i)/8.
		var next:=TAU*float(i+1)/8.
		var side:=Vector3(cos((theta+next)*.5),0,sin((theta+next)*.5))
		for k in range(profile.size()-1):
			var a:=profile[k];var b:=profile[k+1]
			var low_a:=Vector3(cos(theta)*a.x,a.y,sin(theta)*a.x)
			var low_b:=Vector3(cos(next)*a.x,a.y,sin(next)*a.x)
			var high_a:=Vector3(cos(theta)*b.x,b.y,sin(theta)*b.x)
			var high_b:=Vector3(cos(next)*b.x,b.y,sin(next)*b.x)
			var normal:Vector3=(side*(b.y-a.y)-Vector3.UP*(b.x-a.x)).normalized()
			var c:=Color(["397cce","609fe9","b2e3ff"][k])
			_colored_triangle(v,n,color,ids,low_a,low_b,high_b,c,normal)
			_colored_triangle(v,n,color,ids,low_a,high_b,high_a,c,normal)
		for k in [0,profile.size()-1]:
			var r:Vector2=profile[k]
			var c:=Color("d8efff" if k>0 else "397cce")
			_colored_triangle(v,n,color,ids,Vector3(0,r.y,0),Vector3(cos(theta)*r.x,r.y,sin(theta)*r.x),Vector3(cos(next)*r.x,r.y,sin(next)*r.x),c,Vector3.UP if k>0 else Vector3.DOWN)
	var arr:=[];arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX]=v;arr[Mesh.ARRAY_NORMAL]=n;arr[Mesh.ARRAY_INDEX]=ids;arr[Mesh.ARRAY_COLOR]=color
	_outline_normal_uv(arr)
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	var solid:=_add(p,mesh,Vector3.ZERO,Basis.IDENTITY,"ffffff",.0045)
	(solid.material_override as ShaderMaterial).set_shader_parameter("use_vertex_ink",true)

static func _lab(p:Node3D):
	var profile:Array[Vector2]=[Vector2(.001,-.095),Vector2(.083,-.085),Vector2(.149,-.060),Vector2(.192,-.020),Vector2(.214,.045),Vector2(.219,.114),Vector2(.200,.176),Vector2(.159,.233),Vector2(.108,.29),Vector2(.074,.343),Vector2(.071,.386),Vector2(.073,.407),Vector2(.001,.408)]
	var glass:=_add(p,_lathe_profile(profile,.89),Vector3.ZERO,Basis.IDENTITY,"d6f1ff",.0045)
	var material:=glass.material_override as ShaderMaterial
	material.shader=preload("res://tools3d/lab_glass.gdshader")
	# Faceted blue stopper and its pale ceramic collar from the 2D icon.
	_cyl(p,Vector3(0,.390,0),.083,.022,"589ee4",Basis.IDENTITY,.003)
	_cyl(p,Vector3(0,.418,0),.095,.032,"e7f5ff",Basis.IDENTITY,.0035)
	_cyl(p,Vector3(0,.446,0),.080,.025,"56a1e8",Basis.IDENTITY,.002)
	_lab_stopper(p)
	# Cyan belt sweeps along the curved glass to a centered white clasp.
	# Its two arms use identical geometry, no protruding offset patch.
	for signum in [-1,1]:
		var path:=PackedVector3Array()
		for i in 41:
			var t:=float(i)/40.
			var y:=lerpf(.080,-.038,t)
			var theta:=lerpf(1.58,.22,t)
			var radius:=_profile_radius(profile,y)+.013
			path.append(Vector3(signum*sin(theta)*radius,y,cos(theta)*radius*.89))
		_tube(p,path,.014,.014,"338cae",.0022)
		_tube(p,path,.009,.009,"59e6ed",0.,Vector3(0,0,.004))
	var face:=Basis(Vector3.RIGHT,PI*.5)
	var clasp:=Vector3(0,-.045,.171)
	_cyl(p,clasp,.062,.047,"f3faff",face,.004)
	_cyl(p,clasp+Vector3(0,0,.028),.036,.016,"3bd6eb",face,.0025)

static func _door(p:Node3D):
	var pts:=PackedVector2Array([Vector2(-.2,-.12),Vector2(.2,-.12),Vector2(.2,.36),Vector2(.15,.45),Vector2(0,.53),Vector2(-.15,.45),Vector2(-.2,.36)])
	_poly(p,pts,Vector3.ZERO,.10,"c565e3",.005)
	var inner:=PackedVector2Array()
	for q in pts:inner.append(Vector2(q.x*.80,.12+(q.y-.12)*.88))
	_poly(p,inner,Vector3(0,0,.06),.022,"573ea8",.002)
	for i in 4:_box(p,Vector3(-.113+i*.075,.11,.078),Vector3(.063,.41,.010),.004,"575abb",.001)
	_sphere(p,Vector3(.128,.11,.10),Vector3(.051,.051,.035),"f8d979",.002)
	var moon:=PackedVector2Array()
	var outer:=.054
	var inset:=.028
	var inner_radius:=.046
	var junc:=(outer*outer+inset*inset-inner_radius*inner_radius)/(2.*inset)
	var a:=acos(junc/outer)
	var b:=acos((junc-inset)/inner_radius)
	for j in 25:
		var t:=lerpf(a,TAU-a,float(j)/24.)
		moon.append(Vector2(cos(t),sin(t))*outer)
	for j in 25:
		var t:=lerpf(TAU-b,b,float(j)/24.)
		moon.append(Vector2(inset,0)+Vector2(cos(t),sin(t))*inner_radius)
	_poly(p,moon,Vector3(0,.325,.096),.015,"ffe6a4",.0015,Basis(Vector3.BACK,-.30))
	for q in [Vector3(-.13,.37,.09),Vector3(.07,.22,.09),Vector3(-.07,.03,.09)]:_star(p,q,.022,"e8dad3",.001)
	_diamond(p,Vector3(0,.49,.078),.068,"f8d979")
	for s in [-1,1]:_box(p,Vector3(s*.192,-.09,.03),Vector3(.064,.12,.135),.015,"d384e5",.003)

static func _care(p:Node3D):
	_box(p,Vector3(0,.135,0),Vector3(.39,.49,.125),.069,"fac72e",.005)
	for s in [-1,1]:
		_poly(p,PackedVector2Array([Vector2(-.059,-.015),Vector2(.059,-.015),Vector2(0,.11)]),Vector3(s*.115,.346,0),.105,"fac72e",.0025)
		_poly(p,PackedVector2Array([Vector2(-.032,0),Vector2(.032,0),Vector2(0,.062)]),Vector3(s*.115,.378,.057),.013,"ff9d40",.001)
	_box(p,Vector3(0,.21,.076),Vector3(.284,.184,.023),.019,"3f3f1c",.004)
	_box(p,Vector3(-.089,.018,.076),Vector3(.108,.033,.026),.008,"8c4558",.002)
	_box(p,Vector3(-.089,.018,.084),Vector3(.032,.108,.026),.007,"8c4558",.002)
	for s in [-1,1]:_sphere(p,Vector3(.09+s*.039,.023+s*.034,.088),Vector3(.052,.052,.028),"f19338",.002)
	for s in [-1,1]:_box(p,Vector3(s*.023,-.067,.077),Vector3(.03,.014,.025),.006,"8c4558",.001)
	# The occupied handheld displays the original cartridge's crescent and
	# tiny stars as real thin geometry, correctly inset on its own screen.
	var moon:=PackedVector2Array()
	const R:=.046
	const INNER:=.040
	const SHIFT:=.020
	var a:=acos((R*R+SHIFT*SHIFT-INNER*INNER)/(2.*R*SHIFT))
	var b:=acos((R*R-SHIFT*SHIFT-INNER*INNER)/(2.*SHIFT*INNER))
	for i in 25:
		var t:=lerpf(a,TAU-a,float(i)/24.)
		moon.append(Vector2(cos(t),sin(t))*R)
	for i in 25:
		var t:=lerpf(TAU-b,b,float(i)/24.)
		moon.append(Vector2(SHIFT,0)+Vector2(cos(t),sin(t))*INNER)
	var begin:=p.get_child_count()
	_poly(p,moon,Vector3(0,.21,.091),.004,"ffdf8d",.0008,Basis(Vector3.BACK,-.25))
	for q:Vector3 in [Vector3(-.085,.25,.091),Vector3(.080,.245,.091),Vector3(.075,.176,.091),Vector3(-.071,.171,.091)]:
		_star(p,q,.009,"ffdf8d",.0005)
	for i in range(begin,p.get_child_count()):
		var m:=p.get_child(i) as MeshInstance3D
		m.set_meta("tama_occupied_detail",true);m.hide()

static func _lantern(p:Node3D):
	_sphere(p,Vector3(0,.16,0),Vector3(.31,.38,.31),"81f49c",.004)
	for y in [-.025,.34]:_cyl(p,Vector3(0,y,0),.18,.082,"feb42c",Basis.IDENTITY,.004)
	_arc(p,Vector3(0,.34,0),Vector2(.19,.22),0.,PI,"fbe4c3",.029,.003)
	_star(p,Vector3(0,.15,.152),.065,"fcf0d7")
