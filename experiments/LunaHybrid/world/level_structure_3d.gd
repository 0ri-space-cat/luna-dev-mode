extends RefCounted
## One authoring contract: authoritative triangle data -> the real collider,
## while the underside queries that exact collider. Never duplicate topology.
const SURFACE_SHADER=preload("res://world/underlayer_surface_3d.gdshader")
const FLOOR_SHADER=preload("res://world/underlayer_floor_3d.gdshader")
const EDGE_SHADER=preload("res://world/underlayer_edge_3d.gdshader")
const EDGE_COLOR:=Color("#43dbe9")
const BACKGROUND:=Color("#041524")
const NORMAL_BACKGROUND:=Color("#268afa")

static func make_body(stage:Node3D,label:String,faces:PackedVector3Array,layer:int,role:String)->StaticBody3D:
	assert(faces.size()>=3 and faces.size()%3==0,"Invalid authored level surface: "+label)
	var body:=StaticBody3D.new()
	body.name=label;body.collision_layer=layer;body.collision_mask=0
	body.set_meta("structure_role",role)
	var shape:=ConcavePolygonShape3D.new();shape.backface_collision=true;shape.set_faces(faces)
	var coll:=CollisionShape3D.new();coll.shape=shape;body.add_child(coll);stage.add_child(body)
	return body

static func _key(v:Vector3)->String:
	return "%d,%d,%d"%[roundi(v.x*100000.),roundi(v.y*100000.),roundi(v.z*100000.)]

static func _remember_edge(edges:Dictionary,a:Vector3,b:Vector3,n:Vector3):
	var ak:=_key(a);var bk:=_key(b)
	if ak==bk:return
	var key:=ak+"/"+bk if ak<bk else bk+"/"+ak
	if not edges.has(key):edges[key]={"a":a,"b":b,"normals":[]}
	edges[key].normals.append(n)

static func create_view(body:StaticBody3D)->MeshInstance3D:
	var coll:=body.get_child(0) as CollisionShape3D
	assert(coll!=null and coll.shape is ConcavePolygonShape3D)
	var faces:PackedVector3Array=(coll.shape as ConcavePolygonShape3D).get_faces()
	var st:=SurfaceTool.new();st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var edges:Dictionary={}
	for i in range(0,faces.size(),3):
		var a:=faces[i];var b:=faces[i+1];var c:=faces[i+2]
		var n:Vector3=(b-a).cross(c-a).normalized()
		for v:Vector3 in [a,b,c]:st.set_normal(n);st.add_vertex(v)
		_remember_edge(edges,a,b,n);_remember_edge(edges,b,c,n);_remember_edge(edges,c,a,n)
	var m:=MeshInstance3D.new();m.name=body.name+"ActualSurface";m.mesh=st.commit()
	# Stable sibling of the physical body; no mutation of the actual collider.
	m.transform=body.transform*coll.transform
	m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat:=ShaderMaterial.new()
	var role:String=body.get_meta("structure_role","wall")
	var solid_surface:=role in ["floor","terrace"]
	mat.shader=FLOOR_SHADER if solid_surface else SURFACE_SHADER
	mat.set_shader_parameter("base_color",Color("#061d30") if solid_surface else Color("#092a3c"))
	mat.set_shader_parameter("grid_strength",.09 if solid_surface else .70)
	if not solid_surface:mat.set_shader_parameter("surface_alpha",.23)
	m.material_override=mat
	m.set_meta("source_body_rid",body.get_rid());m.set_meta("source_triangle_count",faces.size()/3)
	var ls:=SurfaceTool.new();ls.begin(Mesh.PRIMITIVE_TRIANGLES)
	var line_count:=0
	for e:Dictionary in edges.values():
		var ns:Array=e.normals
		# True boundaries and geometric creases only. Strip out arbitrary
		# coplanar triangulation seams, including opposite triangle winding.
		var draw:bool=ns.size()==1
		for j in range(1,ns.size()):
			if absf((ns[0] as Vector3).dot(ns[j]))<.97:draw=true
		if draw:
			var tangent:Vector3=(e.b-e.a).normalized()
			# The two sides of each ribbon are expanded in view space by the
			# shader. Its center is the exact authoritative edge.
			for pair:Array in [[e.a,-1.],[e.a,1.],[e.b,1.],[e.a,-1.],[e.b,1.],[e.b,-1.]]:
				ls.set_normal(tangent);ls.set_uv(Vector2(float(pair[1]),0.));ls.add_vertex(pair[0])
			line_count+=1
	if line_count>0:
		var ink:=MeshInstance3D.new();ink.name="PhysicalCreases";ink.mesh=ls.commit()
		ink.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var ink_mat:=ShaderMaterial.new();ink_mat.shader=EDGE_SHADER
		ink_mat.set_shader_parameter("ink",EDGE_COLOR)
		ink.material_override=ink_mat;m.add_child(ink)
	m.set_meta("physical_edge_count",line_count)
	return m

static func show_geometry(stage:Node3D,bodies:Array[StaticBody3D],views:Array[MeshInstance3D],enabled:bool):
	RenderingServer.set_default_clear_color(BACKGROUND if enabled else NORMAL_BACKGROUND)
	if enabled and views.is_empty():
		for body in bodies:
			var view:=create_view(body);stage.add_child(view);views.append(view)
	for view in views:view.visible=enabled
