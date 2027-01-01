extends RefCounted
## Declarative authoring: every screen has a small versioned layout file.
## Compiler always feeds the same LevelStructure renderer/physics contract.
const Geometry=preload("res://world/level_structure_3d.gd")

static func load_layout(path:String)->Dictionary:
	var input:=FileAccess.get_file_as_string(path)
	var raw=JSON.parse_string(input)
	assert(raw is Dictionary and raw.get("version",0)==1,"Invalid level blueprint: "+path)
	return raw

static func polygon(layout:Dictionary,name:String)->PackedVector2Array:
	var pts:=PackedVector2Array()
	assert(layout.polygons.has(name),"Missing blueprint polygon: "+name)
	for p in layout.polygons[name]:pts.append(Vector2(float(p[0]),float(p[1])))
	assert(pts.size()>=3 and not Geometry2D.triangulate_polygon(pts).is_empty(),"Invalid polygon: "+name)
	return pts

static func _face(stage:Node3D,p:PackedVector2Array,height:float,reverse:=false,height_profile:Array=[])->PackedVector3Array:
	var inds:=Geometry2D.triangulate_polygon(p);var f:=PackedVector3Array()
	assert(height_profile.is_empty() or height_profile.size()==p.size())
	for i in range(0,inds.size(),3):
		for k in ([0,2,1] if reverse else [0,1,2]):
			var idx:int=inds[i+k]
			f.append(stage.ground_point(p[idx])+Vector3.UP*(float(height_profile[idx]) if not height_profile.is_empty() else height))
	return f

static func _walls(stage:Node3D,p:PackedVector2Array,bottom:float,top:float,reverse:=false,top_profile:Array=[],skip_edges:Array=[])->PackedVector3Array:
	var f:=PackedVector3Array()
	for i in p.size():
		if skip_edges.has(i):continue
		var a:Vector3=stage.ground_point(p[i]);var b:Vector3=stage.ground_point(p[(i+1)%p.size()])
		var al:=a+Vector3.UP*bottom;var bl:=b+Vector3.UP*bottom
		var ah:=a+Vector3.UP*(float(top_profile[i]) if not top_profile.is_empty() else top)
		var bh:=b+Vector3.UP*(float(top_profile[(i+1)%p.size()]) if not top_profile.is_empty() else top)
		if reverse:f.append_array(PackedVector3Array([ah,bh,bl,ah,bl,al]))
		else:f.append_array(PackedVector3Array([al,bl,bh,al,bh,ah]))
	return f

static func compile(stage:Node3D,layout:Dictionary)->Array[StaticBody3D]:
	var result:Array[StaticBody3D]=[];var used:Dictionary={}
	for descriptor:Dictionary in layout.surfaces:
		var id:String=descriptor.id;assert(not used.has(id),"Duplicate surface id: "+id);used[id]=true
		var p:=polygon(layout,descriptor.polygon)
		var faces:=PackedVector3Array()
		match String(descriptor.kind):
			"face":faces=_face(stage,p,float(descriptor.height),false,descriptor.get("height_profile",[]))
			"edge_walls":
				var profile:Array=descriptor.get("top_profile",[])
				assert(profile.is_empty() or profile.size()==p.size(),"Height profile does not match polygon")
				faces=_walls(stage,p,float(descriptor.bottom),float(descriptor.top),false,profile,descriptor.get("skip_edges",[]))
			"closed_skirt":
				faces=_walls(stage,p,float(descriptor.bottom),float(descriptor.top),true)
				faces.append_array(_face(stage,p,float(descriptor.bottom),true))
			_:assert(false,"Unknown geometry primitive: "+String(descriptor.kind))
		result.append(Geometry.make_body(stage,id,faces,int(descriptor.layer),String(descriptor.role)))
	return result
