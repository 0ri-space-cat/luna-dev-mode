extends "res://alpha2d/scripts/skeleton/projection_passage_2d.gd"
const InclineMotion=preload("res://alpha2d/scripts/skeleton/elevation_motion_2d.gd")
## Opt-in geometry probe for the render pass. It adds no story routes and is
## never mounted in the normal Meadows entry.

const SEAM := {"bounds": Rect2(694,326,16,76), "height": 96.0, "layer": 1}
const PROBE_HEIGHT := 14.0
const LEDGE := {"bounds": Rect2(666,326,112,76), "height": PROBE_HEIGHT, "safe": false}
const LEDGE_OUTLINE := [
	Vector2(666,344), Vector2(692,326), Vector2(752,326), Vector2(778,343),
	Vector2(778,386), Vector2(748,402), Vector2(687,402), Vector2(666,382),
]


func mount(world: Node) -> void:
	var support := LEDGE.duplicate()
	support["outline"] = PackedVector2Array(LEDGE_OUTLINE)
	mount_passage(world, SEAM, LEDGE["bounds"], support)


func player_outside() -> bool:
	return is_instance_valid(home.actor) and home.wand_pair.outside_all_on_plane(home.actor.position)


func visible_support_mesh(include_world := false) -> ArrayMesh:
	# Return true 3D edges, not a 2D screen outline. Y is elevation; X/Z
	# follow the same plane the bodies already use. No camera or art style here.
	var mesh := ArrayMesh.new()
	if not include_world and not player_outside():
		return mesh
	var edges := PackedVector3Array()
	for surface: Dictionary in home._surfaces:
		if (not surface.has("outline") and not surface.has("ramp_axis")) or home._entity_location(surface.bounds.get_center())!=home._entity_location(home.actor.position):
			continue
		var outline:PackedVector2Array=surface.get("outline",InclineMotion.ramp_outline(surface))
		for i in outline.size():
			var a := outline[i]
			var b := outline[(i + 1) % outline.size()]
			edges.append(Vector3(a.x,InclineMotion.surface_height(surface,a),a.y))
			edges.append(Vector3(b.x,InclineMotion.surface_height(surface,b),b.y))
		for i in surface.get("holes",[]).size():
			var ring:=InclineMotion.ramp_outline({"bounds":surface.holes[i]})
			for k in ring.size():
				var a:=ring[k]
				var b:=ring[(k+1)%ring.size()]
				edges.append_array(PackedVector3Array([Vector3(a.x,surface.height,a.y),Vector3(b.x,surface.height,b.y),Vector3(a.x,surface.height,a.y),Vector3(a.x,surface.basin_depths[i],a.y)]))
	if not edges.is_empty():
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = edges
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arrays)
	return mesh


func visible_surface_mesh(include_world := false) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if not include_world and not player_outside():
		return mesh
	var faces := PackedVector3Array()
	for surface: Dictionary in home._surfaces:
		if (not surface.has("outline") and not surface.has("ramp_axis")) or home._entity_location(surface.bounds.get_center())!=home._entity_location(home.actor.position):
			continue
		var outline:PackedVector2Array=surface.get("outline",InclineMotion.ramp_outline(surface))
		var pieces:Array=surface.render_pieces if surface.has("render_pieces") else [outline]
		for piece:PackedVector2Array in pieces:
			for i in Geometry2D.triangulate_polygon(piece):
				var p:=piece[i]
				faces.append(Vector3(p.x,InclineMotion.surface_height(surface,p),p.y))
		for i in surface.get("holes",[]).size():
			var ring:=InclineMotion.ramp_outline({"bounds":surface.holes[i]})
			for k in ring.size():
				var p:=ring[k]
				var q:=ring[(k+1)%ring.size()]
				var a:=Vector3(p.x,surface.height,p.y)
				var b:=Vector3(q.x,surface.height,q.y)
				var low:=Vector3(0.,float(surface.basin_depths[i])-float(surface.height),0.)
				faces.append_array(PackedVector3Array([a,b,a+low,a+low,b,b+low]))
		if surface.get("basin_bed",false):continue
		# The downward faces communicate edge and depth. They are render-only;
		# there is no walkable underside, no new collision and no hidden slab.
		for i in outline.size():
			var ap:=outline[i]
			var bp:=outline[(i+1)%outline.size()]
			var a:=Vector3(ap.x,InclineMotion.surface_height(surface,ap),ap.y)
			var b:=Vector3(bp.x,InclineMotion.surface_height(surface,bp),bp.y)
			var low:=Vector3(0.,-minf(118.,minf(a.y,b.y)+96.),0.)
			faces.append_array(PackedVector3Array([a,b,a + low,a + low,b,b + low]))
	if not faces.is_empty():
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = faces
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
