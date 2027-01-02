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
var contour := PackedVector2Array()
var ids := PackedInt32Array()
var weights := PackedFloat32Array()
var lock_ranges:Array[Vector2]=[]
var lock_depth_centres:Array[float]=[]
var rig_lock_ranges:Array[Vector2]=[]

func bone(label:String, parent:String, origin:Vector3):
	var i = skeleton.add_bone(label)
	bones[label] = i
	rest[label] = origin
	if not parent.is_empty():
		skeleton.set_bone_parent(i,bones[parent])
		origin -= rest[parent]
	skeleton.set_bone_rest(i,Transform3D(Basis.IDENTITY,origin))
	skeleton.set_bone_pose_position(i,origin)

func build_rig(parent):
	paint.shader = preload("res://luna/cel.gdshader")
	paint.next_pass = ShaderMaterial.new()
	paint.next_pass.shader = preload("res://luna/line.gdshader")
	paint.next_pass.set_shader_parameter("outline_scale",.75)
	skeleton.name = "LunaRig"
	parent.add_child(skeleton)
	bone("Pelvis","",Vector3.UP*PELVIS)
	bone("Spine","Pelvis",Vector3.UP*1.04)
	bone("Head","Spine",Vector3.UP*1.49)
	bone("Locks","Head",Vector3.UP*1.65)
	# Connected sculpted hat bones, separate from the head and face.
	bone("HatRoot","Head",Vector3(0.,1.94,0.))
	bone("HatCurl","HatRoot",Vector3(-.12,2.29,0.))
	bone("HatTip","HatCurl",Vector3(-.50,2.06,0.))
	for s in [-1,1]:
		var suffix = "L" if s<0 else "R"
		bone("Shoulder"+suffix,"Spine",Vector3(s*.18,1.39,0))
		bone("Elbow"+suffix,"Shoulder"+suffix,Vector3(s*.235,1.125,.012))
		bone("Wrist"+suffix,"Elbow"+suffix,Vector3(s*.235,.90,.018))
		bone("Thigh"+suffix,"Pelvis",Vector3(s*HALF_WIDTH,PELVIS,0))
		bone("Shin"+suffix,"Thigh"+suffix,Vector3(s*HALF_WIDTH,KNEE,0))
		bone("Foot"+suffix,"Shin"+suffix,Vector3(s*HALF_WIDTH,ANKLE,0))

func build(parent):
	build_rig(parent)
	var lines=FileAccess.get_file_as_string("res://luna/luna.meshdata").split("\n",false)
	# Use the actual sculpted locks to author the bone locations. Every long
	# clump has a root anchored to the head and its own mid/tip chain.
	for line in lines:
		var fields=line.split(" ")
		if fields[0]=="locks":
			prepare_locks(Marshalls.base64_to_raw(fields[2]).decompress(int(fields[1]),FileAccess.COMPRESSION_DEFLATE))
	var skin = skeleton.create_skin_from_rest_transforms()
	for line in lines:
		var fields = line.split(" ")
		var part = fields[0]
		var buf = Marshalls.base64_to_raw(fields[2]).decompress(int(fields[1]),FileAccess.COMPRESSION_DEFLATE)
		read_group(part,buf,skin)
		if not verts.is_empty():finish(part,skin)
	for side in ["L","R"]:
		leg(side)
		finish("Leg"+side,skin)
	make_wand()
	for j in verts.size():
		uv.append(Vector2(.86,.8))
		contour.append(Vector2.ZERO)
	finish("Wand",null)

func bind(a:String,b:String="",t:float=0.):
	ids.append_array(PackedInt32Array([bones[a],bones.get(b,0),0,0]))
	weights.append_array(PackedFloat32Array([1.-t,t,0.,0.]))

func prepare_locks(buf:PackedByteArray):
	var i:=0
	var group:=0
	while i<buf.size():
		var nv:int=buf.decode_u16(i+3)
		var ni:int=buf.decode_u16(i+5)
		i+=7
		var samples:=PackedVector3Array()
		var ymin:=INF
		var ymax:=-INF
		for j in nv:
			var v:=Vector3(buf.decode_s16(i),buf.decode_s16(i+2),buf.decode_s16(i+4))/7200.
			i+=6
			samples.append(v)
			ymin=minf(ymin,v.y);ymax=maxf(ymax,v.y)
		i+=ni*2
		var span:=maxf(.1,ymax-ymin)
		var depth:=0.
		for point:Vector3 in samples:depth+=point.z
		lock_depth_centres.append(depth/float(samples.size()))
		lock_ranges.append(Vector2(ymin,ymax))
		# Rig the final draped sculpt, not the old wind-swept outline.
		# The middle/tip locations and skin gradients must agree with the
		# curved geometry. Otherwise curls bend around an invisible hinge.
		var shaped:=PackedVector3Array()
		var ymin_shaped:=INF
		var ymax_shaped:=-INF
		for point:Vector3 in samples:
			var shaped_point:=volume_lock(point,group)
			shaped.append(shaped_point)
			ymin_shaped=minf(ymin_shaped,shaped_point.y)
			ymax_shaped=maxf(ymax_shaped,shaped_point.y)
		var shaped_span:=maxf(.1,ymax_shaped-ymin_shaped)
		rig_lock_ranges.append(Vector2(ymin_shaped,ymax_shaped))
		var mid:=lock_section(shaped,ymin_shaped+shaped_span*.57,shaped_span*.16)
		var tip:=lock_section(shaped,ymin_shaped+shaped_span*.22,shaped_span*.17)
		bone("HairMid%d"%group,"Head",mid)
		bone("HairTip%d"%group,"HairMid%d"%group,tip)
		group+=1

func lock_section(samples:PackedVector3Array,y:float,band:float)->Vector3:
	var total:=Vector3.ZERO
	var n:=0
	for v:Vector3 in samples:
		if absf(v.y-y)<=band:total+=v;n+=1
	if n>0:return total/float(n)
	return samples[samples.size()/2]

func volume_lock(v:Vector3,group:int)->Vector3:
	var curl:=1.-smoothstep(1.32,1.67,v.y)
	# The authored three wide swept strands should no longer look
	# frozen in a permanent gust. Redistribute tips around the back
	# of the head, taking the root and mid/tip rig through the same map.
	if group in [7,8,9]:
		var hang:=1.-smoothstep(1.36,1.82,v.y)
		var pivot:=Vector3(-.13,1.76,-.13)
		var droop:float=[.63,.70,.43][group-7]*hang
		var behind:float=-[.34,.46,.54][group-7]*hang
		v=pivot+Basis(Vector3.UP,behind)*Basis(Vector3.BACK,droop)*(v-pivot)
	else:
		v.x-=.019*curl*smoothstep(.1,.45,-v.x)
	v.z+=.032*sin((1.6-v.y)*17.)*curl
	v.x*=1.10
	v.y=1.76+(v.y-1.76)*1.045
	# A fan of layered curls rather than one flat sheet. Closed convex
	# clumps retain their thickness and roots remain anchored to the head.
	var center:float=lock_depth_centres[group]
	var r:Vector2=lock_ranges[group]
	var tail:=1.-smoothstep(r.x+(r.y-r.x)*.18,r.y,v.y)
	# Scale each curl around its own cross-section: real rounded mass,
	# not simply pushing the whole sheet farther away from the head.
	v.z=(center+(v.z-center)*(1.+.48*tail))*1.12-.018*curl*sin(float(group)*1.93)
	return v

func bind_blend(a:int,b:int,t:float):
	var mix_weights:Dictionary={}
	for k in 4:
		var ia:int=ids[a*4+k]
		var ib:int=ids[b*4+k]
		mix_weights[ia]=float(mix_weights.get(ia,0.))+weights[a*4+k]*(1.-t)
		mix_weights[ib]=float(mix_weights.get(ib,0.))+weights[b*4+k]*t
	var ordered:Array=mix_weights.keys()
	ordered.sort_custom(func(x,y):return float(mix_weights[x])>float(mix_weights[y]))
	var total:=0.
	for k in mini(4,ordered.size()):total+=float(mix_weights[ordered[k]])
	for k in 4:
		ids.append(int(ordered[k]) if k<ordered.size() else 0)
		weights.append(float(mix_weights[ordered[k]])/maxf(.0001,total) if k<ordered.size() else 0.)

func bind_hat(v:Vector3,nv:int,swatch:String):
	if swatch=="ffd2ea":bind("HatTip");return
	if nv in [336,252,144]:bind("HatRoot");return
	# Root holds the brim, band and lower crown. The curled upper mass
	# can bend and the pom is one real volume following its tip.
	# Crown's bottom ring stays attached to the pink band. The low
	# curled free end lies well to the left, so its independent weight
	# increases only beyond the crown base, not at the band seam.
	var upper:=clampf(maxf(smoothstep(2.07,2.35,v.y),smoothstep(.35,.52,-v.x)),0.,1.)
	var tip:=smoothstep(.31,.53,-v.x)*upper
	ids.append_array(PackedInt32Array([bones.HatRoot,bones.HatCurl,bones.HatTip,0]))
	weights.append_array(PackedFloat32Array([1.-upper,upper-tip,tip,0.]))

func read_group(part:String,buf:PackedByteArray,skin:Skin):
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
		var overlap:=0.
		# Ink is deliberately assigned to major shapes, not every
		# intersecting piece of sculpt. Tiny seams, bands, decorations,
		# lace and individual curl overlaps are defined by color alone.
		if part=="face":
			look=Vector2(.58 if nv==5112 else .0,.20) if color.to_html(false)=="ffcfb4" else Vector2.ZERO
		elif part.begins_with("Blink"):
			look=Vector2.ZERO
		elif part=="locks":
			look=Vector2(.81,.68)
		elif part=="hair":
			look=Vector2(.68,.62)
		elif part=="hat":
			look=Vector2(.90,.82) if nv in [336,480] else Vector2.ZERO
			if color.to_html(false)=="ffd2ea":look=Vector2(.0,.30) if group_index!=15 else Vector2(.55,.35)
			elif nv==252 or nv==144:look=Vector2(0.,.56)
		elif part.begins_with("boot"):
			look=Vector2(.77,.65) if group_index in [0,1,6,7,8] else Vector2(0.,.30)
			if group_index in [0,7,8]:look.x=.24
		elif part.begins_with("arm"):
			look=Vector2(.87,.75) if group_index==2 else Vector2(.53,.32) if group_index==1 else Vector2(0.,.24)
		elif part=="body":
			look=Vector2(.92,.74) if group_index in [4,7,11,16,17] else Vector2(0.,.32)
			if group_index in [16,17]:look.x=.50
			if group_index in [13,15]:look.x=.25
		# Selectively bring the ink closer on major overlaps. This is
		# the same single hull, not a second line laid over the silhouette.
		# Face details, laces, embroidery and overlapping hair tips keep
		# the cleaner deep/no-ink settings from the approved iteration.
		if part=="hair" and group_index in [0,1,2,3,4,5,7,9,10]:
			overlap=.72
			look.x=.66
		elif part=="locks" and group_index in [10,11]:
			overlap=.50
		elif part.begins_with("arm") and group_index==2:
			overlap=.80
			look.x=.83
		elif part=="body" and group_index in [11,18,19]:
			overlap=.78
			look.x=.58 if group_index!=11 else .78
		elif part=="body" and group_index==7:
			overlap=.44
		elif part=="hat" and nv==252:
			look.x=.32
			overlap=.66
		# Keep source colours as binding IDs. Only the displayed paint changes.
		var swatch = color.to_html(false)
		var ink = color
		if swatch=="ff97cb":
			# Deliberate pink families per sculpted lock. A subtle separation
			# of the overlapped curls makes the silhouette less like plastic.
			var tones:Array[Color]=[Color("f396c8"),Color("ed88c0"),Color("f8a1cf"),Color("f08cc3")]
			ink=tones[group_index%tones.size()] if part=="locks" else (Color("f5a0ce") if group_index in [4,6,7,8] else Color("ef89c2"))
		if swatch=="ff509e": ink=Color("f266a6")
		if part.begins_with("boot") and nv==240:
			if swatch=="fff9ff": ink=Color("f5e2fb")
			if swatch=="924cc3": ink=Color("833fb7")
		# This is a geometric material region, not a threshold over a
		# rendered image. Preserve the skin, eyes, hair, prints and seams.
		ink.a=1. if (part in ["hat","body","armL","armR","bootL","bootR"] and swatch in ["924cc3","7734a4","713385"]) else 0.
		# The hat band is a fitted seven-ring bevel, not a flat cylinder.
		# Find the top/bottom authored lip in each angular cross-section
		# instead of drawing a screen-space line through its curved volume.
		var band_lips:Dictionary={}
		if part=="hat" and group_index==16:
			for n in nv:
				var p=Vector3(buf.decode_s16(i+n*6),buf.decode_s16(i+n*6+2),buf.decode_s16(i+n*6+4))/7200.
				var a:=posmod(roundi(atan2(p.z/.338,(p.x+.035)/.350)*36./TAU),36)
				var lips:Vector2=band_lips.get(a,Vector2(INF,-INF))
				band_lips[a]=Vector2(minf(lips.x,p.y),maxf(lips.y,p.y))
		for j in nv:
			var v = Vector3(buf.decode_s16(i),buf.decode_s16(i+2),buf.decode_s16(i+4))/7200.
			var source_v:Vector3=v
			if part=="hat" and color.to_html(false) in ["ffdb83","ffe1fa"]:
				v.z += .009
			elif part=="face" and (nv==5112 or swatch=="ffb69e"):
				# Round the cheek and carry its blush, leaving lenses and mouth clear.
				v.x *= 1.+.055*exp(-pow((v.y-1.665)/.052,2.))
			elif part=="locks":
				v=volume_lock(v,group_index)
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
				# Restore thickness in profile without lowering the brim into
				# Luna's face. A soft warped rim is genuinely spatial.
				if nv in [336,144]:
					var radius:=clampf(Vector2(v.x/.62,v.z/.5).length(),0.,1.)
					# Bend only the free rim; the unwarped inner seat and band
					# stay registered even while the crown flexes.
					v.y+=smoothstep(.68,1.,radius)*(.073*sin(atan2(v.z,v.x)*2.+.55)+.024*cos(atan2(v.z,v.x)+.4))
					v.z*=.9
				elif nv==252:
					v.z*=.90
					v.y-=.009
				elif swatch=="ffd2ea":v.z*=1.13
				else:
					# The actual fitted crown/band share depth at their seam.
					# Expand only the upper and free curled portion, not the
					# seated base; embroidered stars follow the same warp.
					var bulk:=maxf(smoothstep(2.07,2.35,v.y),smoothstep(.35,.52,-v.x))
					v.z*=lerpf(.90,1.14,bulk)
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
					v.z+=.008
				v.x *= 1.12
				v.y = 1.81+(v.y-1.81)*1.10
				v.z *= 1.05
			elif part=="hair":
				v.x *= 1.075

			i += 6
			verts.append(v)
			colors.append(ink)
			uv.append(look)
			# One local ink mask, confined to the inward-facing portion of
			# the purple sleeve. Feather at the cuff/shoulder and towards the
			# outer sleeve; never change the silhouette or other body parts.
			var sleeve_inner:=0.
			if part.begins_with("arm") and group_index==2:
				sleeve_inner=(1.-smoothstep(.205,.275,absf(v.x)))*smoothstep(.987,1.038,v.y)*(1.-smoothstep(1.38,1.448,v.y))
			# Signed UV2.y distinguishes the older sleeve-only refinement
			# from the new, independently reversible authored join ink.
			# Select the actual garment and hair components, not every
			# polygon along a colour change and never the facial features.
			var join_ink:=0.
			if part=="hair" and group_index in [0,1,2,3,4,5,6,7,8,9,10]:
				var forward:=smoothstep(-.075,.055,v.z)
				join_ink=.83*forward*smoothstep(1.54,1.66,v.y)
			elif part=="locks" and group_index in [10,11]:
				join_ink=.48*smoothstep(-.13,-.02,v.z)*smoothstep(1.48,1.63,v.y)
			elif part=="body" and group_index in [18,19]:
				join_ink=4.+.91
			elif part=="body" and group_index==15:
				join_ink=.94
			elif part=="body" and group_index in [16,17]:
				join_ink=4.+.95*(1.-smoothstep(.88,.96,v.y))
			elif part.begins_with("boot") and group_index==4:
				# Dark lip only across the physical top ring. The stripe,
				# laces, and entire leg paint are left intact.
				join_ink=lerpf(.72,2.12,smoothstep(.420,.440,source_v.y))
				if source_v.y<.363:join_ink=.62
			elif part=="hat" and group_index==16:
				var a:=posmod(roundi(atan2(source_v.z/.338,(source_v.x+.035)/.350)*36./TAU),36)
				var lips:Vector2=band_lips[a]
				var lip_dist:=minf(absf(source_v.y-lips.x),absf(lips.y-source_v.y))
				join_ink=5.+.90+(.77*smoothstep(-.05,.10,source_v.z)*(1.-smoothstep(.003,.009,lip_dist)))
			elif part=="hat" and group_index in range(5,16):
				# The pom is one collection of round tuft volumes. Give
				# them a shallow coarse common silhouette, still behind
				# adjacent lobes, rather than black internal petal seams.
				join_ink=3.0+.68
			contour.append(Vector2(overlap,sleeve_inner-join_ink))
			if part.begins_with("boot"):
				# Sock follows shin, cuff cross-fades to the rigid shoe.
				bind("Foot"+side,"Shin"+side,smoothstep(.222,.315,v.y))
			elif part.begins_with("arm"):
				if v.y<1.01:bind("Elbow"+side,"Wrist"+side,1.-smoothstep(.86,1.01,v.y))
				else:bind("Shoulder"+side,"Elbow"+side,1.-smoothstep(1.045,1.23,v.y))
			elif part=="body" and color.to_html(false)=="ff509e":
				bind("Pelvis","Thigh"+short_side,.78*(1.-smoothstep(.795,.924,v.y)))
			elif part=="body":
				bind("Pelvis","Spine",smoothstep(.89,1.23,v.y))
			elif part=="locks":
				var r:Vector2=rig_lock_ranges[group_index]
				var t:=clampf((r.y-v.y)/maxf(.1,r.y-r.x),0.,1.)
				if t<.58:bind("Head","HairMid%d"%group_index,smoothstep(.05,.58,t))
				else:bind("HairMid%d"%group_index,"HairTip%d"%group_index,smoothstep(.58,.98,t))
			elif part=="hat":
				bind_hat(v,nv,swatch)
			else:
				bind("Head")
		for j in ni:
			idx.append(start+buf.decode_u16(i))
			i += 2

		if part=="hat" and nv==480:
			soften_crown(start,first_index)
		if part.begins_with("arm"):
			var label:String=part if group_index==2 else ("OpenPalm"+side if group_index==1 else ("OpenThumb"+side if group_index==3 else "Cuff"+side))
			finish(label,skin)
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
				contour.append(contour[a])
				bind_blend(a,b,.5)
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
			contour.append(Vector2.ZERO)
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
	data[Mesh.ARRAY_TEX_UV2] = contour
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
	contour = PackedVector2Array()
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
