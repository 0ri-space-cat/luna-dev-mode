extends RefCounted
## Selected face 07, sculpted directly onto the deforming crown.
## The rooted tree remains the exact original sculpture.
const INK:="29383f"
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
var fronts:Array[Dictionary]=[]
var brow_nodes:Array[Node3D]=[]
var cheek_mouth:Array[Node3D]=[]
var gaze:=Vector2.ZERO
var clock:=0.
var blink:=1.
var awake_clock:=0.
var alive_before:=false
var next_blink:=1.7
var blink_start:=-10.
var eye_y:=.166

func make(target:Node3D)->Node3D:
	gait=target
	var crown_index:=4 if gait.variant==0 else 0
	center=gait.crown_centers[crown_index]
	surface=crown_index+1
	scale_factor=1. if gait.variant==0 else .86
	attachment=BoneAttachment3D.new();attachment.name="LivingFace07"
	attachment.bone_name=gait.skeleton.get_bone_name(gait.crown_bones[crown_index]);gait.skeleton.add_child(attachment)
	face=Node3D.new();attachment.add_child(face);face.hide()
	oval=SphereMesh.new();oval.radius=1.;oval.height=2.;oval.radial_segments=40;oval.rings=22
	eye_y=.166 if gait.variant==0 else .126
	for side:float in [-1.,1.]:
		var p:=_anchor(side*.204,eye_y,.168,.158,.083)
		_anime_eye(p,.168,.158,.083,side)
		_add_brow(side)
	_open_mouth(-.086,.082,.054,true)
	_cheeks(-.026,.315 if gait.variant==1 else .275,.049)
	return face

func update(dt:float,alive:bool,blend:float,direction:Vector3,walking:bool):
	var amount:=smoothstep(.30,.82,blend)
	face.visible=amount>.01
	if alive and not alive_before:
		awake_clock=0.
		clock=0.;next_blink=1.4;blink_start=-10.
	alive_before=alive
	if not face.visible:return
	clock+=dt;awake_clock+=dt
	if clock>=next_blink:
		blink_start=clock
		# Vary the interval deterministically per tree and per blink.
		next_blink=clock+2.35+(.5+.5*sin(clock*1.77+gait.variant*1.4))*1.35
	var t:=clock-blink_start
	# Eyelids close quickly, remain shut briefly, then reopen gently.
	blink=1.-smoothstep(0.,.065,t)*(1.-smoothstep(.105,.205,t))
	var calm:=1.-smoothstep(.30,1.05,awake_clock)
	var target_gaze:=Vector2(direction.x*.85,-direction.z*.54) if walking else Vector2(sin(clock*.71+gait.variant)*.22,cos(clock*.59)*.10)
	gaze=gaze.lerp(target_gaze,1.-exp(-dt*5.2))
	for e in fronts:
		var p:Node3D=e.pivot;var lid:Node3D=e.lid
		p.scale=Vector3.ONE*scale_factor*amount
		lid.scale=Vector3(1.,maxf(.045,blink*(1.+calm*.07)),lerpf(.72,1.,blink))
		e.white.visible=blink>.12;e.focus.visible=blink>.20
		var xy:=Vector2(gaze.x*.038,gaze.y*.025)
		e.focus.position=Vector3(float(e.side)*-.168*.018+xy.x,.158*.02+xy.y,.083*.89-xy.length()*.18)
	for brow in brow_nodes:
		brow.scale=Vector3.ONE*maxf(amount,.001)
		brow.position.y=float(brow.get_meta("base_y"))+(.024*calm-.011*(1.-blink))
		brow.rotation.z=float(brow.get_meta("side"))*(.16*calm+.045*gaze.x)
	for part in cheek_mouth:part.scale=Vector3.ONE*scale_factor*amount

func _anime_eye(p:Node3D,w:float,h:float,d:float,side:float):
	var lid:=Node3D.new();p.add_child(lid)
	_ellipsoid(lid,Vector3(0.,0.,-.009),Vector3(w*1.045,h*1.045,d*.90),"29424a")
	var white:=_ellipsoid(lid,Vector3.ZERO,Vector3(w,h,d),"fff6db")
	var iw:=w*.63;var ih:=h*.73
	var focus:=Node3D.new();lid.add_child(focus)
	focus.position=Vector3(-side*w*.018,h*.02,d*.89)
	_ellipsoid(focus,Vector3(0.,0.,-.004),Vector3(iw*1.035,ih*1.035,d*.23),"294b50")
	_ellipsoid(focus,Vector3.ZERO,Vector3(iw,ih,d*.22),"518f89")
	_ellipsoid(focus,Vector3(0.,ih*.10,d*.18),Vector3(iw*.72,ih*.72,d*.103),"263d46")
	_ellipsoid(focus,Vector3(-iw*.24,ih*.31,d*.25),Vector3(iw*.33,ih*.26,d*.065),WHITE)
	_ellipsoid(focus,Vector3(iw*.35,-ih*.26,d*.25),Vector3(iw*.115,ih*.105,d*.045),"d4f4e3")
	fronts.append({"pivot":p,"lid":lid,"white":white,"focus":focus,"side":side})

func _add_brow(side:float):
	var x:=side*(.204 if gait.variant==0 else .278)
	var y:=eye_y+(.205 if gait.variant==0 else .183)
	var parent:=Node3D.new();face.add_child(parent)
	parent.position=_point(x,y,.043)
	parent.set_meta("base_y",parent.position.y);parent.set_meta("side",side)
	var points:=PackedVector3Array()
	for i in 13:
		var t:=lerpf(-1.,1.,float(i)/12.)
		points.append(_point(x+.071*t,y+.022*(1.-t*t),.043)-parent.position)
	_stroke_path(points,.009*scale_factor,"394e44",parent)
	brow_nodes.append(parent)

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

func _stroke_path(points:PackedVector3Array,radius:float,color:String,parent:Node3D)->MeshInstance3D:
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
	stroke.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;parent.add_child(stroke)
	return stroke

func _point(x:float,y:float,offset:=.018)->Vector3:
	var x1:=x*scale_factor
	return Vector3(x1,y,_surface(x1,y)+offset)

func _open_mouth(y:float,w:float,h:float,tongue:bool):
	var p:=_anchor(0.,y,w,h,.032)
	cheek_mouth.append(p)
	_ellipsoid(p,Vector3.ZERO,Vector3(w,h,.031),INK)
	if tongue:
		_ellipsoid(p,Vector3(0.,-h*.39,.030),Vector3(w*.53,h*.24,.006),TONGUE)

func _cheeks(y:float,gap:float,w:float):
	for side:float in [-1.,1.]:
		var p:=_anchor(side*gap,y,w,w*.44,.027)
		cheek_mouth.append(p)
		p.rotation.z=side*.16
		_ellipsoid(p,Vector3.ZERO,Vector3(w,w*.44,.022),CHEEK)

var shade:=Color.WHITE
var underlayer:=false
func set_underlayer(enabled:bool):
	if underlayer==enabled:return
	underlayer=enabled
	_refresh_palette()
func _refresh_palette():
	for color:String in materials:
		var original:=Color(color)
		var l:=original.r*.299+original.g*.587+original.b*.114
		materials[color].albedo_color=Color("1b5268").lerp(Color("79dcec"),smoothstep(.15,.92,l)) if underlayer else original*shade
func set_ambient(value:Color):
	if shade==value:return
	shade=value
	_refresh_palette()
