extends RefCounted

# Model-space rest landmarks. The origin of the foot is inside the shoe.
const PELVIS = .895
const KNEE = .569
const ANKLE = .191
const HALF_WIDTH = .121
const SOCKET = Vector3(.257,.88,.036)
var skeleton := Skeleton3D.new()
var paint := ShaderMaterial.new()
var bones := {}
var rest := {}
var verts := PackedVector3Array()
var idx := PackedInt32Array()
var colors := PackedColorArray()
var uv := PackedVector2Array()
var ids := PackedInt32Array()
var weights := PackedFloat32Array()

func bone(label:String, parent:String, origin:Vector3):
	var i = skeleton.add_bone(label)
	bones[label] = i
	rest[label] = origin
	if not parent.is_empty():
		skeleton.set_bone_parent(i,bones[parent])
		origin -= rest[parent]
	skeleton.set_bone_rest(i,Transform3D(Basis.IDENTITY,origin))
	skeleton.set_bone_pose_position(i,origin)

func build(parent):
	paint.shader = preload("res://luna/cel.gdshader")
	paint.next_pass = ShaderMaterial.new()
	paint.next_pass.shader = preload("res://luna/line.gdshader")
	skeleton.name = "LunaRig"
	parent.add_child(skeleton)
	bone("Pelvis","",Vector3.UP*PELVIS)
	bone("Spine","Pelvis",Vector3.UP*1.04)
	bone("Head","Spine",Vector3.UP*1.49)
	bone("Locks","Head",Vector3.UP*1.65)
	for s in [-1,1]:
		var suffix = "L" if s<0 else "R"
		bone("Shoulder"+suffix,"Spine",Vector3(s*.18,1.39,0))
		bone("Thigh"+suffix,"Pelvis",Vector3(s*HALF_WIDTH,PELVIS,0))
		bone("Shin"+suffix,"Thigh"+suffix,Vector3(s*HALF_WIDTH,KNEE,0))
		bone("Foot"+suffix,"Shin"+suffix,Vector3(s*HALF_WIDTH,ANKLE,0))
	var skin = skeleton.create_skin_from_rest_transforms()
	for line in FileAccess.get_file_as_string("res://luna/luna.meshdata").split("\n",false):
		var fields = line.split(" ")
		var part = fields[0]
		var buf = Marshalls.base64_to_raw(fields[2]).decompress(int(fields[1]),FileAccess.COMPRESSION_DEFLATE)
		read_group(part,buf)
		finish(part,skin)
	for side in ["L","R"]:
		leg(side)
		finish("Leg"+side,skin)
	make_wand()
	for j in verts.size():
		uv.append(Vector2(.86,.8))
	finish("Wand",null)

func bind(a:String,b:String="",t:float=0.):
	ids.append_array(PackedInt32Array([bones[a],bones.get(b,0),0,0]))
	weights.append_array(PackedFloat32Array([1.-t,t,0.,0.]))

func read_group(part:String,buf:PackedByteArray):
	var i = 0
	var group_index:=0
	var side = part.right(1)
	while i < buf.size():
		var color = Color8(buf[i],buf[i+1],buf[i+2])
		var nv = buf.decode_u16(i+3)
		var ni = buf.decode_u16(i+5)
		i += 7
		var start = verts.size()
		var first_index = idx.size()
		var short_side = "L" if buf.decode_s16(i)<0 else "R"
		var look = Vector2(1.,1.)
		# The glasses and facial details already contain their own dark strokes.
		if part=="face":
			look = Vector2(.70 if nv==5112 else .33,.34) if color.to_html(false)=="ffcfb4" else Vector2(0.,0.)
		elif part.begins_with("Blink"):
			look = Vector2.ZERO
		elif part=="locks" or part=="hair":
			look = Vector2(.77,.85)
		elif part=="hat" and nv<400:
			look = Vector2(.48,.78) if nv!=336 else Vector2(1.,.86)
			if color.to_html(false) in ["ffdb83","ffe1fa"]:look=Vector2(0.,.30)
		elif part.begins_with("boot"):
			look.x = .86
		elif part=="body" and color.to_html(false) in ["190f21","fff9ff"]:
			# Real narrow seam and emblem geometry is already painted
			# dark/white; an additional inverted hull creates black specks.
			look = Vector2(0.,.20)
		elif part=="body" and color.to_html(false)=="ffcfb4":
			look = Vector2(.25,.34)
		# Keep source colours as binding IDs. Only the displayed paint changes.
		var swatch = color.to_html(false)
		var ink = color
		if swatch=="ff97cb":
			# Deliberate pink families per sculpted lock. A subtle separation
			# of the overlapped curls makes the silhouette less like plastic.
			var tones:Array[Color]=[Color("f396c8"),Color("e782ba"),Color("f8a7d2"),Color("ed87bd")]
			ink=tones[group_index%tones.size()] if part=="locks" else (Color("f5a0ce") if group_index in [4,6,7,8] else Color("ef89c2"))
		if swatch=="ff509e": ink=Color("f266a6")
		if part.begins_with("boot") and nv==240:
			if swatch=="fff9ff": ink=Color("f5e2fb")
			if swatch=="924cc3": ink=Color("833fb7")
		# This is a geometric material region, not a threshold over a
		# rendered image. Preserve the skin, eyes, hair, prints and seams.
		ink.a=1. if (part in ["hat","body","armL","armR","bootL","bootR"] and swatch in ["924cc3","7734a4","713385"]) else 0.
		for j in nv:
			var v = Vector3(buf.decode_s16(i),buf.decode_s16(i+2),buf.decode_s16(i+4))/7200.
			if part=="hat" and color.to_html(false) in ["ffdb83","ffe1fa"]:
				v.z += .009
			elif part=="face" and (nv==5112 or swatch=="ffb69e"):
				# Round the cheek and carry its blush, leaving lenses and mouth clear.
				v.x *= 1.+.055*exp(-pow((v.y-1.665)/.052,2.))
			elif part=="locks":
				var curl = 1.-smoothstep(1.32,1.67,v.y)
				v.x -= .037*curl*smoothstep(.1,.45,-v.x)
				v.z += .032*sin((1.6-v.y)*17.)*curl
			elif part.begins_with("boot"):
				# Round the toe and follow it with the sole and both laces.
				var toe = smoothstep(.042,.21,v.z)*(1.-smoothstep(.16,.29,v.y))
				var axis = HALF_WIDTH if side=="R" else -HALF_WIDTH
				v.x += (v.x-axis)*.078*toe
				v.z += .012*toe
			# Whole-group correction: keep all brim, crown, embroidery and
			# pom-pom parts registered while opening up the face in profile.
			# The original broad x silhouette stays; an overly deep brim
			# hid the eyes whenever the model turned sideways.
			if part=="hat":
				v.y += .070-.13*v.x-.075*v.z
				v.z *= .77
			elif part=="face" or part.begins_with("Blink"):
				# Keep sclera, iris, pupil, highlight and closed lids registered.
				# At gameplay size the inner eye was barely readable.
				var eye_scale:=1.
				if part.begins_with("Blink") or (part=="face" and swatch=="fff9ff" and nv==290):eye_scale=1.12
				elif part=="face" and swatch in ["713b9b","332046","fff6ff"]:eye_scale=1.27
				if eye_scale>1.:
					var centre:=.096*signf(v.x)
					v.x=centre+(v.x-centre)*eye_scale
					v.y=1.755+(v.y-1.755)*lerpf(1.,eye_scale,.6)
				if part=="face" and swatch=="2b1632" and nv==920:
					# Thicken the actual glasses ring, not an image overlay.
					var centre:=.097*signf(v.x)
					var radial:=Vector2((v.x-centre)/.072,(v.y-1.756)/.078)
					var rr:=radial.length()
					if rr>.01:
						var factor:float=(1.+(rr-1.)*1.28)/rr
						v.x=centre+(v.x-centre)*factor
						v.y=1.756+(v.y-1.756)*factor
				if part=="face" and swatch=="381c35":
					v.x*=1.16
					v.y=1.662+(v.y-1.662)*1.22
				v.x *= 1.12
				v.y = 1.81+(v.y-1.81)*1.10
				v.z *= 1.05
			elif part=="hair":
				v.x *= 1.075
			elif part=="locks":
				v.x *= 1.10
				v.y = 1.76+(v.y-1.76)*1.045
			i += 6
			verts.append(v)
			colors.append(ink)
			uv.append(look)
			if part.begins_with("boot"):
				# Sock follows shin, cuff cross-fades to the rigid shoe.
				bind("Foot"+side,"Shin"+side,smoothstep(.222,.315,v.y))
			elif part.begins_with("arm"):
				bind("Shoulder"+side)
			elif part=="body" and color.to_html(false)=="ff509e":
				bind("Pelvis","Thigh"+short_side,.78*(1.-smoothstep(.795,.924,v.y)))
			elif part=="body":
				bind("Pelvis","Spine",smoothstep(.89,1.23,v.y))
			elif part=="locks":
				bind("Head","Locks",1.-smoothstep(1.25,1.74,v.y))
			else:
				bind("Head")
		for j in ni:
			idx.append(start+buf.decode_u16(i))
			i += 2

		if part=="hat" and nv==480:
			soften_crown(start,first_index)
		group_index+=1

# Split just the coarse crown, projecting each edge midpoint onto the two
# endpoint tangent planes. Existing vertices and decorations stay in place.
func soften_crown(first:int,first_index:int):
	var original = idx.slice(first_index)
	idx.resize(first_index)
	var ns = PackedVector3Array()
	ns.resize(verts.size())
	for i in range(0,original.size(),3):
		var a = original[i]
		var b = original[i+1]
		var c = original[i+2]
		var n = (verts[b]-verts[a]).cross(verts[c]-verts[a]).normalized()
		for j in [a,b,c]:
			ns[j] += n
	for i in range(first,ns.size()):
		ns[i] = ns[i].normalized()
	var mid = {}
	for i in range(0,original.size(),3):
		var points = []
		for j in 3:
			var a = original[i+j]
			var b = original[i+(j+1)%3]
			var key = Vector2i(mini(a,b),maxi(a,b))
			if not mid.has(key):
				var center = verts[a].lerp(verts[b],.5)
				var offset = ns[a]*(verts[a]-center).dot(ns[a])+ns[b]*(verts[b]-center).dot(ns[b])
				mid[key] = verts.size()
				verts.append(center+offset.limit_length(.026)*.27)
				colors.append(colors[a])
				uv.append(uv[a])
				bind("Head")
			points.append(mid[key])
		for j in 3:
			tri(original[i+j],points[j],points[(j+2)%3])
		tri(points[0],points[1],points[2])

func leg(side:String):
	var x = rest["Shin"+side].x
	# One continuous ring loft, dense across the kneecap. Hidden end inside sock.
	const PROFILE = [[.899,.051],[.856,.074],[.799,.078],[.72,.073],[.65,.068],
		[.614,.065],[.593,.064],[.58,.064],[.569,.064],[.558,.063],[.545,.062],
		[.523,.062],[.493,.061],[.461,.057],[.434,.051],[.397,.047],[.35,.043]]
	const N = 24
	for j in PROFILE.size():
		var y = PROFILE[j][0]
		var radius = PROFILE[j][1]*1.075
		for k in N:
			var theta = TAU*k/N
			var z = .004*exp(-pow((y-KNEE)/.038,2.))-.009*(1.-smoothstep(.37,.49,y))
			verts.append(Vector3(x+radius*cos(theta),y,z+radius*sin(theta)))
			colors.append(Color("ffcfb4",0.0))
			uv.append(Vector2(.91,.42))
			bind("Thigh"+side,"Shin"+side,1.-smoothstep(KNEE-.067,KNEE+.067,y))
			if j:
				var a = j*N+k
				var b = j*N+(k+1)%N
				tri(a-N,b-N,a)
				tri(a,b-N,b)

func finish(label:String,skin:Skin):
	var normals = PackedVector3Array()
	normals.resize(verts.size())
	for i in range(0,idx.size(),3):
		var a = idx[i]
		var b = idx[i+1]
		var c = idx[i+2]
		var n = (verts[b]-verts[a]).cross(verts[c]-verts[a]).normalized()
		normals[a] += n
		normals[b] += n
		normals[c] += n
		# Source is right-handed CCW. Godot's front faces are clockwise.
		idx[i+1] = c
		idx[i+2] = b
	for i in normals.size():
		normals[i] = normals[i].normalized() if normals[i].length_squared()>.00001 else Vector3.UP
	# Weld only lighting normals across coincident compatible vertices.
	# The original topology, bone weights, garment regions and sharp folds
	# are untouched. This removes split sphere seams under cel shading.
	var seams:Dictionary={}
	for i in verts.size():
		var p:=verts[i]*5000.
		var tag:=Vector4i(roundi(p.x),roundi(p.y),roundi(p.z),int(colors[i].to_rgba32()))
		if not seams.has(tag):seams[tag]=[]
		seams[tag].append(i)
	var smooth:=normals.duplicate()
	for group:Array in seams.values():
		if group.size()<2:continue
		for i:int in group:
			var total:=Vector3.ZERO
			for j:int in group:
				if normals[i].dot(normals[j])>.82:total+=normals[j]
			if total.length_squared()>.0001:smooth[i]=total.normalized()
	normals=smooth
	var data = []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = verts
	data[Mesh.ARRAY_NORMAL] = normals
	data[Mesh.ARRAY_COLOR] = colors
	data[Mesh.ARRAY_TEX_UV] = uv
	data[Mesh.ARRAY_INDEX] = idx
	if skin:
		data[Mesh.ARRAY_BONES] = ids
		data[Mesh.ARRAY_WEIGHTS] = weights
	var obj := MeshInstance3D.new()
	obj.name = label
	obj.mesh = ArrayMesh.new()
	obj.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	obj.material_override = paint
	obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	skeleton.add_child(obj)
	if skin:
		obj.skin = skin
		obj.skeleton = NodePath("..")
	verts = PackedVector3Array()
	colors = PackedColorArray()
	idx = PackedInt32Array()
	uv = PackedVector2Array()
	weights = PackedFloat32Array()
	ids = PackedInt32Array()

# Crescent, handle and star from Meadows3D, 6ec9112.
func tri(a,b,c):
	idx.append(a)
	idx.append(b)
	idx.append(c)

func quad(a,b,c,d,col):
	var i = verts.size()
	for v in [a,b,c,d]:
		verts.append(v)
		colors.append(Color(col,0.0))
	tri(i,i+1,i+2)
	tri(i,i+2,i+3)

func rings(pos, profile, col, n=14, basis=Basis.IDENTITY):
	var first = verts.size()
	var color = Color(col)
	for j in profile.size():
		var row=profile[j]
		for i in n:
			var a=TAU*i/n
			verts.append(pos+basis*Vector3(row.x*cos(a),row.y,row.z*sin(a)))
			colors.append(Color(color,0.0))
			if j:
				var k=first+j*n+i
				var m=first+j*n+(i+1)%n
				tri(k-n,k,m)
				tri(k-n,m,m-n)

func ball(pos, size, col, n=14, basis=Basis.IDENTITY):
	var profile=[]
	var steps=maxi(4,n/2)
	for j in steps+1:
		var h=PI*(float(j)/steps-.5)
		profile.append(size*Vector3(cos(h),sin(h),cos(h)))
	rings(pos,profile,col,n,basis)

func rod(p,q,r,col,end=-1.0,n=10):
	var d=q-p
	var e=r if end<0 else end
	var up=d.normalized()
	var side=up.cross(Vector3.FORWARD if abs(up.z)<.95 else Vector3.UP).normalized()
	var h=d.length()
	rings(p,[Vector3.ZERO,Vector3(r,0,r),Vector3(e,h,e),Vector3(0,h,0)],col,n,Basis(side,up,side.cross(up)))

func star(pos,r,col):
	for i in 10:
		var a=TAU*i/10
		var b=TAU*(i+1)/10
		var u=pos+Vector3(sin(a),cos(a),0)*r*(.46 if i%2 else 1.0)
		var v=pos+Vector3(sin(b),cos(b),0)*r*(1.0 if i%2 else .46)
		quad(pos+Vector3(0,0,r*.17),u,v,pos-Vector3(0,0,r*.17),col)

func make_wand():
	var axis=Vector3(.519,.855,0)
	var hub=axis*.559
	rod(-axis*.149,axis*.432,.036,"ce9ae7",.036,24)
	ball(-axis*.149,Vector3.ONE*.036,"ce9ae7",18)
	var band=axis*.403
	rod(band-axis*.022,band+axis*.022,.069,"ff7fb9",.069,24)
	for side in [-1,1]:
		ball(band+Vector3(axis.y,-axis.x,0)*.05*side,Vector3.ONE*.028,"ff7fb9",16)
	# Join paired arcs at the horns of an open crescent.
	var outer=.172
	var offset=.085
	var inner=.139
	var joint=(outer*outer+offset*offset-inner*inner)/(2.*offset)
	var a0=acos(joint/outer)
	var b0=acos((joint-offset)/inner)
	var rot=Basis(Vector3.BACK,.21)
	for j in 65:
		var f=j/64.
		var a=lerpf(a0,TAU-a0,f)
		var b=lerpf(b0,TAU-b0,f)
		var left=Vector3(cos(a),sin(a),0)*outer
		var right=Vector3(offset,0,0)+Vector3(cos(b),sin(b),0)*inner
		for i in 17:
			var u=TAU*i/16.
			var pt=left.lerp(right,.5+.5*cos(u))
			pt.z=.036*sin(u)*pow(sin(PI*f),.56)
			verts.append(hub+rot*pt)
			colors.append(Color(Color("a86bd2").lerp(Color("e5adff"),.5-.44*cos(u)),0.0))
			if i*j:
				var k=verts.size()-1
				tri(k,k-1,k-17)
				tri(k-1,k-18,k-17)
	var center=hub+rot*Vector3(.056,0,0)
	star(center,.091,"8a366e")
	star(center-Vector3.BACK*.008,.077,"ff86bd")
	star(center+Vector3.BACK*.008,.077,"ff86bd")
