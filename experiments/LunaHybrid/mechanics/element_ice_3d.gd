extends RefCounted
## Hand-shaped faceted ice, not a regular prism or a tiled field of spikes.
## Polygon hulls, white bevels and split planes borrow the game's illustrated
## crystal language. No image planes and no winding ribbons in the snow flow.
const ICE_SHADER=preload("res://mechanics/element_ice_3d.gdshader")
const INK_SHADER=preload("res://mechanics/element_ice_outline_3d.gdshader")
const FACETS:=[Color("#d5f5ff"),Color("#94f3ff"),Color("#567cde"),Color("#75bbfc"),Color("#bdeeff"),Color("#679efa"),Color("#d9f6ff"),Color("#8bcaff")]
const EDGE:=Color("#f0fcff")
static var _crystals:Dictionary={}
static var _bases:Dictionary={}

static func _tri(mesh:ImmediateMesh,p:Array,normal:Vector3,color:Color):
	var verts:Array=p.duplicate()
	if (verts[2]-verts[0]).cross(verts[1]-verts[0]).dot(normal)<0.:verts.reverse()
	for q:Vector3 in verts:
		mesh.surface_set_normal(normal);mesh.surface_set_color(color);mesh.surface_add_vertex(q)

static func _face(mesh:ImmediateMesh,vertices:Array,outward:Vector3,color:Color):
	# A separate normal per actual triangle preserves angular cuts in a
	# non-coplanar polygon. Coplanar sections remain broad and quiet.
	for i in range(1,vertices.size()-1):
		var n:Vector3=(vertices[i+1]-vertices[0]).cross(vertices[i]-vertices[0]).normalized()
		if n.dot(outward)<0.:n=-n
		_tri(mesh,[vertices[0],vertices[i],vertices[i+1]],n,color)

static func _ring(z:float,scale_value:float,shift:Vector2,layer:int,variant:int)->PackedVector3Array:
	# Hand-authored unequal octagonal sections. One shoulder has the
	# silhouette of an icy fin, a few opposing corners are cut back, and
	# the leading face is deliberately long rather than a symmetric gem.
	var corners:=PackedVector3Array()
	var widths:=[1.0,.76,1.02,.88,1.09,.79,.96,.89]
	var bend:=[.018,-.054,.031,-.018,.043,-.035,.010,.066]
	for j in 8:
		var jj:=posmod(j+variant,8)
		var angle:=TAU*float(j)/8.+.17+(.045 if j%2==0 else -.035)
		var radius:float=widths[jj]*scale_value
		var point_z:float=z+bend[jj]*(1. if layer in [1,2] else .40)
		# Two connected broad fins in the lower half, not glued-on shards.
		if layer==1 and jj==2:radius*=1.24;point_z-=.055
		if layer==2 and jj==2:radius*=.87;point_z+=.10
		if layer==1 and jj==5:radius*=1.07
		if layer==2 and jj==5:point_z-=.035
		if variant==1 and layer==2:radius*=1.07
		if variant==2 and layer==1:radius*=1.06
		corners.append(Vector3(cos(angle)*radius+shift.x,sin(angle)*radius+shift.y,point_z))
	var out:=PackedVector3Array()
	for j in 8:
		# The chamfer is deliberately broad enough to read as a white
		# icy bevel in gameplay, rather than a hairline technical wire.
		var bevel:=.092 if j%3!=1 else .065
		out.append(corners[j].lerp(corners[posmod(j-1,8)],bevel))
		out.append(corners[j].lerp(corners[(j+1)%8],bevel))
	return out

static func crystal_mesh(variant:=0)->ImmediateMesh:
	variant=posmod(variant,3)
	if _crystals.has(variant):return _crystals[variant]
	var shape:=ImmediateMesh.new()
	shape.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var rear:=Vector3(-.12,.06,-.50)
	var rings:Array[PackedVector3Array]=[
		_ring(-.39,.51,Vector2(-.085,.04),0,variant),
		_ring(-.22,1.,Vector2(-.055,.015),1,variant),
		_ring(.075,.80,Vector2(.065,-.035),2,variant),
		_ring(.235,.47,Vector2(.125,-.025),3,variant)
	]
	var tip:=Vector3(.17,-.07,.50)
	for j in 16:
		var next:=posmod(j+1,16)
		var outward:Vector3=rings[1][j]+rings[1][next];outward.z=0.
		var bevel:=j%2==0
		var index:=j/2
		var main:Color=EDGE if bevel else FACETS[posmod(index+variant,8)]
		var rear_col:=main.lerp(Color("#78c8ea"),.34) if not bevel else Color("#c7eeff")
		_face(shape,[rear,rings[0][j],rings[0][next]],outward-Vector3.BACK,rear_col)
		for k in 3:
			var a:Vector3=rings[k][j];var b:Vector3=rings[k+1][j]
			var c:Vector3=rings[k+1][next];var d:Vector3=rings[k][next]
			var first:=main;var second:=main
			if not bevel:
				# A small set of large, deliberate angular cuts gives real
				# jewel-like planes without photoreal cracks or noise.
				if k==0:
					first=main.lerp(Color("#75bfdf"),.29)
					second=main.lerp(Color("#d4f4ff"),.17)
				elif k==1:
					first=main.lerp(Color("#e1f8ff"),.24 if index%2==0 else .06)
					second=main.lerp(Color("#7ac6e8"),.15 if index%2==0 else .31)
				else:
					first=main.lerp(Color("#eafaff"),.47)
					second=main.lerp(Color("#c5eeff"),.21)
			else:
				first=EDGE.lerp(Color("#b3e4fa"),.12 if k==1 else .30)
				second=EDGE
			if (index+k)%2==0:
				_face(shape,[a,b,c],outward,first)
				_face(shape,[a,c,d],outward,second)
			else:
				_face(shape,[a,b,d],outward,first)
				_face(shape,[b,c,d],outward,second)
		var tip_col:=main.lerp(Color("#eafaff"),.46 if not bevel else .6)
		_face(shape,[rings[3][j],tip,rings[3][next]],outward+Vector3.BACK,tip_col)
	shape.surface_end()
	_crystals[variant]=shape
	return shape

static func base_mesh(variant:=0)->ImmediateMesh:
	# A wide, irregular connected ice crust. Its top is broken into a few
	# broad frosty planes; genuine bevel geometry joins to sloped sides.
	# Local X/Z span one unit, Y grows from the contacted support.
	variant=posmod(variant,3)
	if _bases.has(variant):return _bases[variant]
	var shape:=ImmediateMesh.new();shape.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var perimeter:Array[Vector2]=[
		Vector2(-.53,-.09),Vector2(-.40,-.39),Vector2(-.13,-.49),
		Vector2(.12,-.40),Vector2(.43,-.44),Vector2(.53,-.09),
		Vector2(.39,.28),Vector2(.09,.49),Vector2(-.25,.39),
		Vector2(-.47,.24)
	]
	var bottom:=PackedVector3Array();var edge:=PackedVector3Array();var top:=PackedVector3Array()
	for j in perimeter.size():
		var p:Vector2=perimeter[j]
		var irregular:=1.+.055*sin(j*2.7+variant*1.7)
		p*=irregular
		bottom.append(Vector3(p.x*.90,0.,p.y*.9))
		edge.append(Vector3(p.x,.22+.10*sin(j*1.9+variant),p.y))
		top.append(Vector3(p.x*.87,.68+.15*cos(j*2.1+variant),p.y*.86))
	var crest:=Vector3(.09*cos(variant*2.),1.,-.08*sin(variant*2.))
	var palette:=[Color("#c1ebfc"),Color("#eafaff"),Color("#a4def7"),Color("#d1f2ff"),Color("#8acfe9")]
	for j in top.size():
		var next:=posmod(j+1,top.size())
		var outward:Vector3=edge[j]+edge[next];outward.y=0.
		var side:=Color("#71badc").lerp(Color("#b3e6fb"),.42+.20*sin(j*1.4+variant))
		_face(shape,[bottom[j],edge[j],edge[next],bottom[next]],outward,side)
		_face(shape,[edge[j],top[j],top[next],edge[next]],outward+Vector3.UP,Color("#d6f4ff").lerp(palette[j%palette.size()],.26))
		_face(shape,[top[j],crest,top[next]],Vector3.UP,palette[posmod(j+variant,palette.size())])
		_face(shape,[Vector3.ZERO,bottom[next],bottom[j]],Vector3.DOWN,side)
	shape.surface_end();_bases[variant]=shape
	return shape

static func material(clipped:=true,stroke:=0.0)->ShaderMaterial:
	var mat:=ShaderMaterial.new();mat.shader=ICE_SHADER
	mat.set_shader_parameter("clip_enabled",clipped)
	if stroke>0.:
		var ink:=ShaderMaterial.new();ink.shader=INK_SHADER
		ink.set_shader_parameter("clip_enabled",clipped)
		ink.set_shader_parameter("stroke_px",stroke)
		mat.next_pass=ink
	return mat

static func opacity(mat:ShaderMaterial,value:float):
	mat.set_shader_parameter("opacity",value)
	if mat.next_pass is ShaderMaterial:mat.next_pass.set_shader_parameter("opacity",value)

static func crystal(host:Node3D,at:Vector3,axis:Vector3,length:float,radius:float,spin:=0.0,variant:=0,outline:=0.0):
	if length<.008 or radius<.002:return
	var n:MeshInstance3D=host._particle_node(false)
	n.mesh=crystal_mesh(variant)
	var mat:=n.material_override as ShaderMaterial
	if mat.shader!=ICE_SHADER:
		n.material_override=material(true,outline)
		mat=n.material_override as ShaderMaterial
		host._configure(n)
	elif outline>0. and mat.next_pass==null:
		var replacement:=material(true,outline)
		n.material_override=replacement;mat=replacement
		host._configure(n)
	elif outline<=0. and mat.next_pass!=null:mat.next_pass=null
	if mat.next_pass is ShaderMaterial:
		for parameter in ["start_point","stop_point","forward_axis"]:mat.next_pass.set_shader_parameter(parameter,mat.get_shader_parameter(parameter))
	var basis:Basis=host._frame(axis)
	var x:=basis.x*cos(spin)+basis.y*sin(spin)
	var y:=basis.y*cos(spin)-basis.x*sin(spin)
	n.global_transform=Transform3D(Basis(x*radius,y*radius,axis*length),at)

static func draw(host:Node3D,a:Vector3,b:Vector3,short:bool,fade:float):
	var span:=a.distance_to(b)
	var axis:=a.direction_to(b)
	var frame:Basis=host._frame(axis)
	if short:
		# Exactly one continuous sculpted mesh on the real swept head.
		crystal(host,a.lerp(b,.50),axis,span,minf(.192,span*.24),.32,0,1.1)
		return
	var radius:=minf(.365,span*.24)
	var time:float=host.now
	# A coherent snow-air core. Turbulent breadth varies with time, while
	# the actual cast axis stays absolutely straight and contact-clipped.
	# The two spiral "vines" have been removed entirely.
	var body:=PackedVector3Array();var body_radius:=PackedVector2Array();var body_color:=PackedColorArray()
	for i in 29:
		var t:=float(i)/28.
		var envelope:=pow(sin(t*PI),.46)*(.51+.42*t)
		var wave:=.90+.13*sin(t*19.-time*9.)+.055*cos(t*33.-time*13.)
		var r:=maxf(.003,radius*envelope*wave*.65)
		body.append(a.lerp(b,t)+(frame.x*sin(t*13.-time*8.)+frame.y*cos(t*11.-time*6.))*r*.07)
		body_radius.append(Vector2(r,r*.85))
		var ink:=Color("#568ced").lerp(Color("#95ecff"),.35+.24*sin(t*9.-time*4.))
		ink.a=.41*fade
		body_color.append(ink)
	host._tube(host.vapor,body,body_radius,body_color,16)
	# Connected overlapping soft snow volumes travel forward through the
	# core. They form changing scalloped icy silhouettes without any
	# long hairline twist, coil, or decorative ribbon.
	for i in 14:
		var u:=fposmod(time*.86+float(i)/14.+.015*sin(i*3.1),1.)
		var life:=smoothstep(.0,.13,u)*(1.-smoothstep(.88,1.,u))*fade
		var envelope:=pow(sin(u*PI),.56)
		var lateral:=frame.x*sin(i*2.399-time*3.5)+frame.y*cos(i*4.12+time*3.)
		var p:=a.lerp(b,u)+lateral*radius*(.07+.24*u)*envelope
		var r:=radius*(.29+.29*u)*life
		var tint:=Color("#b8eafa").lerp(Color("#f1fcff"),.38+.25*cos(i*1.8))
		tint.a=life*.19
		host._lumpy_cloud(host.vapor,p,Vector3(r*1.32,r*.94,r),i*.71,tint)
		# A few little chalky billows at the broad leading half.
		if i%3==0:
			var puff:=tint;puff.a*=.65
			host._lumpy_cloud(host.vapor,p+lateral*r*.45,Vector3.ONE*r*.57,i*1.4+2.,puff)
	# Spear-shaped glints streak out between the drifting facets.
	for i in 5:
		var az:=i*2.39
		var radial:=frame.x*cos(az)+frame.y*sin(az)
		var u:=fposmod(time*.97+.2*i,1.)
		var life:=sin(PI*u)*fade
		var pos:=a.lerp(b,u)+radial*radius*(.35+.68*u)*life
		var extent:=axis*minf(span*.15,.51)*life
		var widths:=PackedVector2Array([Vector2.ONE*.001,Vector2.ONE*maxf(.001,.018*life),Vector2.ONE*.001])
		var glow:=Color("#e9ffff")
		host._tube(host.solid,PackedVector3Array([pos-extent,pos,pos+extent*.21]),widths,PackedColorArray([Color("#86abff"),glow,glow]),6)
	# Snowflakes and crisp crystals drift through a turbulent volume, with
	# intentionally uneven spacing. Nothing traces a visible helix path.
	for i in 32:
		var u:=fposmod(time*(1.1+.08*sin(i*1.7))+float(i)/32.+.02*sin(i*2.9),1.)
		var life:=smoothstep(.0,.12,u)*(1.-smoothstep(.90,1.,u))*fade
		var theta:=i*2.399+time*(2.2+.22*sin(i))+.58*sin(time*4.+i*1.7)
		var radial:=frame.x*cos(theta)+frame.y*sin(theta)
		var spread:=radius*(.12+1.07*u)*(.61+.39*sin(i*3.2)*sin(i*3.2))
		var pos:=a.lerp(b,u)+radial*spread
		var size:=minf(span*.15,.082+.028*float(i%4))*life
		if i%4==0:host._flake(pos,(radial*.78+axis*.51).normalized(),size*1.18,theta+time*.8)
		else:crystal(host,pos,(axis*.93+radial*.31).normalized(),size*1.89,size*.38,theta,i%3)
	var length:=minf(.87,span*.35)
	crystal(host,b-axis*length*.50,axis,length,minf(.201,length*.25),.28)
