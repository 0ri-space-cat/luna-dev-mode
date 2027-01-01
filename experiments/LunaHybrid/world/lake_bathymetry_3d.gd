extends RefCounted
## One real lake floor and water surface, created from a sampled shore profile.
## Surface positions are world XZ projections; depth is physical vertical Y.
const DEPTH_SCALE:=.0055
const COLUMNS:=40
const ROW_LEVELS:=[-136.,-124.,-100.,-75.,-50.,-35.,-24.,-12.,0.,12.]

static func make(stage:Node3D)->Dictionary:
	var rows:=ROW_LEVELS.size()+1
	var vertices:=PackedVector3Array();var wet_poly:=PackedVector2Array()
	for i in COLUMNS+1:
		var x:=lerpf(stage.BANK.position.x,stage.BANK.end.x,float(i)/COLUMNS)
		var shore:float=stage.shore_y(x)
		for j in rows:
			var p:=Vector2(x,shore+ROW_LEVELS[j] if j<ROW_LEVELS.size() else stage.BANK.end.y)
			var v:Vector3=stage.ground_point(p)
			v.y=-clampf(shore-p.y,0.,stage.DEPTH)*DEPTH_SCALE;vertices.append(v)
		wet_poly.append(Vector2(x,shore-stage.DEPTH-12.))
	for i in range(COLUMNS,-1,-1):
		var x:=lerpf(stage.BANK.position.x,stage.BANK.end.x,float(i)/COLUMNS)
		wet_poly.append(Vector2(x,stage.shore_y(x)))
	var faces:=PackedVector3Array()
	for i in COLUMNS:
		for j in rows-1:
			var a:=i*rows+j;var b:=(i+1)*rows+j
			# triangles match physical collider exactly, never a separate heightmap
			faces.append_array(PackedVector3Array([vertices[a],vertices[b],vertices[b+1],vertices[a],vertices[b+1],vertices[a+1]]))
	var water_faces:=PackedVector3Array()
	for index in Geometry2D.triangulate_polygon(wet_poly):water_faces.append(stage.ground_point(wet_poly[index]))
	return {"floor":faces,"water":water_faces}

static func height(faces:PackedVector3Array,p:Vector2,fallback:float)->float:
	# Return support from the exact authored collision triangles. Barycentric
	# query uses XZ coordinate and allows sub-pixel interpolation at seams.
	for i in range(0,faces.size(),3):
		var a:=faces[i];var b:=faces[i+1];var c:=faces[i+2]
		var pa:=Vector2(a.x,a.z);var pb:=Vector2(b.x,b.z);var pc:=Vector2(c.x,c.z)
		if p.x<minf(pa.x,minf(pb.x,pc.x))-.0001 or p.x>maxf(pa.x,maxf(pb.x,pc.x))+.0001 or p.y<minf(pa.y,minf(pb.y,pc.y))-.0001 or p.y>maxf(pa.y,maxf(pb.y,pc.y))+.0001:continue
		var u:=pb-pa;var v:=pc-pa;var d:=p-pa;var den:=u.cross(v)
		if absf(den)<.000001:continue
		var s:=d.cross(v)/den;var t:=u.cross(d)/den
		if s>=-.0001 and t>=-.0001 and s+t<=1.0001:return a.y+(b.y-a.y)*s+(c.y-a.y)*t
	return fallback
