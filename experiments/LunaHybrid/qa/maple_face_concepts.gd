extends RefCounted
## Five review-only facial sculpts on the existing crown bone. The actual
## approved game tree's original awakening eyes are not replaced here.
const INK:="29383f"
const BUTTON:="293a44"
const CREAM:="fff3d3"
const WHITE:="fffdf0"
const CHEEK:="e5ae77"
const TONGUE:="f2a59a"
var gait:Node3D
var attachment:BoneAttachment3D
var face:Node3D
var center:=Vector3.ZERO
var surface:=0
var scale_factor:=1.
var oval:SphereMesh
var materials:Dictionary={}

func make(target:Node3D,concept:int)->BoneAttachment3D:
	gait=target
	var crown_index:=4 if gait.variant==0 else 0
	center=gait.crown_centers[crown_index]
	surface=crown_index+1
	scale_factor=1. if gait.variant==0 else .86
	attachment=BoneAttachment3D.new();attachment.name="ReviewFace_%02d"%concept
	attachment.bone_name=gait.skeleton.get_bone_name(gait.crown_bones[crown_index]);gait.skeleton.add_child(attachment)
	face=Node3D.new();attachment.add_child(face)
	gait.eyes.hide()
	oval=SphereMesh.new();oval.radius=1.;oval.height=2.;oval.radial_segments=40;oval.rings=22
	# Lift individual eye centers slightly from the lower foliage rim.
	var eye_y:=.166 if gait.variant==0 else .126
	match concept:
		1: # Gentle cream eyes and a quiet, open-hearted smile.
			for side:float in [-1.,1.]:
				var p:=_anchor(side*.183,eye_y,.139,.140,.073)
				_eye(p,.139,.140,.073,CREAM,.48,.0,1.0,side)
			_smile(-.075,.095,.044,.014,0.)
		2: # Big soft button eyes, two distinct highlights, delighted mouth.
			for side:float in [-1.,1.]:
				var p:=_anchor(side*.204,eye_y,.168,.158,.083)
				_eye(p,.168,.158,.083,BUTTON,0.,-.015*side,2.,side)
			_open_mouth(-.086,.082,.054,true)
			_cheeks(-.026,.315 if gait.variant==1 else .275,.049)
		3: # Traditional upright cartoon ink ovals, lively tilted smirk.
			for side:float in [-1.,1.]:
				var tall:=.155 if gait.variant==1 else .173
				var p:=_anchor(side*.154,eye_y+(.020 if gait.variant==1 else .005),.095,tall,.060)
				p.rotation.z=-side*.065
				_eye(p,.095,tall,.060,"253642",0.,0.,3.,side)
			_smile(-.101 if gait.variant==1 else -.085,.102,.043,.015,.022)
		4: # Uneven surprised expression, raised brows and a round O.
			var left:=_anchor(-.194,eye_y+.027,.155,.153,.079)
			left.rotation.z=-.12
			_eye(left,.155,.153,.079,CREAM,.43,.20,1.,-1.)
			var right:=_anchor(.184,eye_y-.011,.119,.110,.069)
			right.rotation.z=.10
			_eye(right,.119,.110,.069,CREAM,.50,-.13,1.,1.)
			if gait.variant==1:
				# The upper tier occludes the center of the lower crown.
				# Keep these eyebrows on its exposed lateral shoulders.
				_brow(-.277,eye_y+.171,.065,.022,-.016)
				_brow(.228,eye_y+.155,.075,.023,.018)
			else:
				_brow(-.194,eye_y+.218,.104,.035,-.028)
				_brow(.184,eye_y+.162,.083,.025,.018)
			_open_mouth(-.089,.049,.059,false)
		5: # Minimal tender dot eyes and tiny U, like a woodland spirit.
			for side:float in [-1.,1.]:
				var p:=_anchor(side*.128,eye_y-.01,.062,.074,.048)
				_eye(p,.062,.074,.048,"293a43",0.,0.,0.,side)
			_smile(-.066,.062,.033,.012,0.)
			_cheeks(-.037,.193,.032)
		6,7: # Concept 02: round anime eyes, warm sclera and coloured iris.
			for side:float in [-1.,1.]:
				var p:=_anchor(side*.204,eye_y,.168,.158,.083)
				_anime_eye(p,.168,.158,.083,.75 if concept==6 else .63,.84 if concept==6 else .73,side)
			_open_mouth(-.086,.082,.054,true)
			_cheeks(-.026,.315 if gait.variant==1 else .275,.049)
	return attachment

func _material(color:String)->StandardMaterial3D:
	if not materials.has(color):
		var m:=StandardMaterial3D.new();m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;m.albedo_color=Color(color)
		materials[color]=m
	return materials[color]

func _ellipsoid(parent:Node3D,pos:Vector3,radii:Vector3,color:String)->MeshInstance3D:
	var mesh:=MeshInstance3D.new()
	mesh.mesh=oval;mesh.position=pos;mesh.scale=radii
	mesh.material_override=_material(color);mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mesh)
	return mesh

func _surface(x:float,y:float)->float:
	return gait._front_at(surface,Vector2(center.x+x,center.y+y))-center.z

func _anchor(x:float,y:float,w:float,h:float,depth:float)->Node3D:
	var p:=Node3D.new()
	x*=scale_factor;w*=scale_factor;h*=scale_factor;depth*=scale_factor
	var front:=_surface(x,y)
	for off:Vector2 in [Vector2(-w*.54,0.),Vector2(w*.54,0.),Vector2(0.,-h*.54),Vector2(0.,h*.54)]:
		front=maxf(front,_surface(x+off.x,y+off.y))
	p.position=Vector3(x,y,front+depth*.10)
	# Tilt with the rounded crown's forward face, never a camera billboard.
	p.rotation.x=-.19
	p.scale=Vector3.ONE*scale_factor
	face.add_child(p)
	return p

func _eye(p:Node3D,w:float,h:float,d:float,color:String,pupil_ratio:float,look:float,style:float,side:float):
	if color==CREAM:
		_ellipsoid(p,Vector3(0.,0.,-.009),Vector3(w*1.07,h*1.07,d*.87),INK)
		_ellipsoid(p,Vector3.ZERO,Vector3(w,h,d),color)
		var focus:=Vector3(w*look,h*.018,d*.94)
		_ellipsoid(p,focus,Vector3(w*pupil_ratio,h*pupil_ratio*1.02,d*.23),"353044")
		_ellipsoid(p,focus+Vector3(-w*.10,h*.13,d*.24),Vector3(w*.12,h*.12,d*.055),WHITE)
	else:
		_ellipsoid(p,Vector3(0.,0.,-.008),Vector3(w*1.05,h*1.05,d*.88),"21343c")
		_ellipsoid(p,Vector3.ZERO,Vector3(w,h,d),color)
		if style==2.:
			_ellipsoid(p,Vector3(-w*.24,h*.27,d*.91),Vector3(w*.30,h*.23,d*.07),WHITE)
			_ellipsoid(p,Vector3(w*.26,-h*.19,d*.96),Vector3(w*.092,h*.09,d*.043),"b5e5d7")
		elif style==3.:
			_ellipsoid(p,Vector3(-w*.12,h*.35,d*.93),Vector3(w*.23,h*.24,d*.052),WHITE)
		else:
			# The minimal dots intentionally have no glossy sticker shine.
			pass

func _anime_eye(p:Node3D,w:float,h:float,d:float,rx:float,ry:float,side:float):
	# Entire eye remains the same round volumetric 02 shape. No billboard,
	# no thick black button: a narrow ink rim, cream sclera and coloured iris.
	_ellipsoid(p,Vector3(0.,0.,-.009),Vector3(w*1.045,h*1.045,d*.90),"29424a")
	_ellipsoid(p,Vector3.ZERO,Vector3(w,h,d),"fff6db")
	var iw:=w*rx;var ih:=h*ry
	var focus:=Vector3(-side*w*.018,h*.02,d*.89)
	_ellipsoid(p,focus-Vector3(0.,0.,.004),Vector3(iw*1.035,ih*1.035,d*.23),"294b50")
	_ellipsoid(p,focus,Vector3(iw,ih,d*.22),"518f89")
	# Soft dark pupil; lower curved rim stays green and luminous.
	_ellipsoid(p,focus+Vector3(0.,ih*.10,d*.18),Vector3(iw*.72,ih*.72,d*.103),"263d46")
	_ellipsoid(p,focus+Vector3(-iw*.24,ih*.31,d*.25),Vector3(iw*.33,ih*.26,d*.065),WHITE)
	_ellipsoid(p,focus+Vector3(iw*.35,-ih*.26,d*.25),Vector3(iw*.115,ih*.105,d*.045),"d4f4e3")

func _stroke_path(points:PackedVector3Array,radius:float,color:String):
	# A true closed smooth stroke with a face-normal frame. Reusing the
	# arbitrary tool-handle tube here flips its ring basis near horizontal
	# tangents and leaves a distracting split in the middle of a smile.
	var verts:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var indices:=PackedInt32Array()
	const N:=16
	for i in points.size():
		var tangent:Vector3=(points[mini(i+1,points.size()-1)]-points[maxi(i-1,0)]).normalized()
		var u:Vector3=(Vector3.BACK-tangent*tangent.z).normalized()
		if u.length_squared()<.001:u=Vector3.UP
		var v:=tangent.cross(u).normalized()
		var t:=float(i)/float(points.size()-1)
		var r:=radius*sin(clampf(minf(t,1.-t)*7.,.025,1.)*PI*.5)
		for j in N:
			var a:=TAU*float(j)/N
			var n:=u*cos(a)+v*sin(a)
			verts.append(points[i]+n*r);normals.append(n)
	for i in range(points.size()-1):
		for j in N:
			var k:=i*N+j;var k1:=i*N+(j+1)%N
			indices.append_array([k,k+N,k1,k1,k+N,k1+N])
	for endpoint in [0,points.size()-1]:
		var cap:=verts.size()
		verts.append(points[endpoint])
		normals.append((points[0]-points[1]).normalized() if endpoint==0 else (points[-1]-points[-2]).normalized())
		for j in N:
			var k:int=endpoint*N+j;var k1:int=endpoint*N+(j+1)%N
			indices.append_array([cap,k,k1] if endpoint==0 else [cap,k1,k])
	var arr:=[];arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX]=verts;arr[Mesh.ARRAY_NORMAL]=normals;arr[Mesh.ARRAY_INDEX]=indices
	var shape:=ArrayMesh.new();shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	var stroke:=MeshInstance3D.new();stroke.mesh=shape;stroke.material_override=_material(color)
	stroke.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;face.add_child(stroke)

func _point(x:float,y:float,offset:=.018)->Vector3:
	var x1:=x*scale_factor
	return Vector3(x1,y,_surface(x1,y)+offset)

func _smile(y:float,width:float,depth:float,radius:float,tilt:float):
	var points:=PackedVector3Array()
	for i in 19:
		var t:=lerpf(-1.,1.,float(i)/18.)
		var x:=width*t
		var yy:=y+depth*t*t+tilt*t
		points.append(_point(x,yy,.043))
	_stroke_path(points,radius*scale_factor,INK)

func _open_mouth(y:float,w:float,h:float,tongue:bool):
	var p:=_anchor(0.,y,w,h,.032)
	_ellipsoid(p,Vector3.ZERO,Vector3(w,h,.031),INK)
	if tongue:
		_ellipsoid(p,Vector3(0.,-h*.39,.030),Vector3(w*.53,h*.24,.006),TONGUE)

func _cheeks(y:float,gap:float,w:float):
	for side:float in [-1.,1.]:
		var p:=_anchor(side*gap,y,w,w*.44,.027)
		p.rotation.z=side*.16
		_ellipsoid(p,Vector3.ZERO,Vector3(w,w*.44,.022),CHEEK)

func _brow(x:float,y:float,width:float,arch:float,tilt:float):
	var points:=PackedVector3Array()
	for i in 13:
		var t:=lerpf(-1.,1.,float(i)/12.)
		points.append(_point(x+width*t,y+arch*(1.-t*t)+tilt*t,.042))
	_stroke_path(points,.012*scale_factor,INK)
