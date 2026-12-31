extends Node3D
## Earth: swept physical boulder, bounded solid growth from genuine terrain,
## and a temporary stone prison around the original registered rigid body.
const Ink=preload("res://mechanics/earth_ink_3d.gdshader")
const AMBER=preload("res://mechanics/amber_3d.gdshader")
const GLYPH=preload("res://mechanics/constellation_3d.gd")
const SPEED:=7.4
const SHORT_RADIUS:=.19
const ROCK_LIFE:=3.2
const PRISON_LIFE:=3.
const RISE:=.24
const MAX_ROCKS:=8
const MAX_SHOTS:=6
const MASK:=1|2|4|8
const SAND=[Color("#ffb436"),Color("#ffe09b"),Color("#e47731"),Color("#bd4936"),Color("#ff933e"),Color("#7c3143")]
var game:Node
var shots:Array[Dictionary]=[]
var rocks:Array[Dictionary]=[]
var prisons:Dictionary={}
var serial:=0
var trace:Node3D
var tracer:GLYPH
var trace_bits:Array[MeshInstance3D]=[]
var channel_on:=false
var last_point:=Vector3.INF
var last_target:=""
var trace_phase:=0.
func setup(owner:Node):
	game=owner;name="EarthMagic"
func active()->bool:return channel_on or not shots.is_empty() or not rocks.is_empty() or not prisons.is_empty()
func _space()->PhysicsDirectSpaceState3D:return game.world.get_world_3d().direct_space_state
func _shape(points:PackedVector3Array)->ConvexPolygonShape3D:
	var s:=ConvexPolygonShape3D.new();s.points=points;return s
func _query(shape:Shape3D,at:Vector3,exclude:Array[RID],mask:=MASK)->PhysicsShapeQueryParameters3D:
	var q:=PhysicsShapeQueryParameters3D.new();q.shape=shape;q.transform=Transform3D(Basis.IDENTITY,at);q.margin=.003;q.exclude=exclude;q.collision_mask=mask;return q
func _solid_clear(points:PackedVector3Array,at:Vector3,exclude:Array[RID])->bool:
	return _space().intersect_shape(_query(_shape(points),at,exclude),1).is_empty()
# Every visible crag is its own exact convex polyhedron. Unlike extruded
# rings, these point sets have unequal shoulders, a slanted ridge and a
# broad irregular foundation. They cannot read as a cylinder or an egg.
func _points(values:Array,extent:Vector3,offset:=Vector3.ZERO,angle:=0.)->PackedVector3Array:
	var result:=PackedVector3Array()
	for raw:Vector3 in values:
		result.append((raw*extent).rotated(Vector3.UP,angle)+offset)
	return result
func _chunk(extent:Vector3,seed:int)->PackedVector3Array:
	var values:Array[Vector3]=[
		Vector3(-.72,-.34,-.67),Vector3(-.88,-.22,.25),Vector3(-.28,-.48,.78),
		Vector3(.61,-.39,.60),Vector3(.88,-.14,-.24),Vector3(.34,-.32,-.79),
		Vector3(-.86,.13,-.30),Vector3(-.40,.43,.57),Vector3(.47,.37,.49),
		Vector3(.78,.22,-.32),Vector3(.12,.49,-.53),Vector3(-.27,.28,-.85)]
	return _points(values,extent,Vector3.ZERO,float(posmod(seed,5))*.17)
func _crag(extent:Vector3,offset:Vector3,angle:float,lean:float)->PackedVector3Array:
	var values:Array[Vector3]=[
		Vector3(-.82,0.,-.56),Vector3(.23,0.,-.88),Vector3(.91,0.,-.21),
		Vector3(.57,0.,.78),Vector3(-.62,0.,.66),Vector3(-.94,.39,-.30),
		Vector3(-.12,.51,-.82),Vector3(.81,.37,-.34),Vector3(.68,.53,.44),
		Vector3(-.45,.64,.59),
		Vector3(-.36+lean,1.08,-.24),Vector3(.20+lean,.93,.22)]
	return _points(values,extent,offset,angle)
func _prison_slice(extent:Vector3,index:int)->PackedVector3Array:
	# Three broad interlocking slabs. They deliberately overlap in X,
	# stagger in depth and have independent oblique ridges, while each
	# contains an entire one-third cross-section of the real creature.
	var lean:float=[-.32,.18,.40][index]
	var peak:float=[1.17,1.36,1.08][index]
	var values:Array[Vector3]=[
		Vector3(-.99,0.,-.97),Vector3(.96,0.,-.96),Vector3(1.,0.,.89),
		Vector3(.73,0.,1.02),Vector3(-.99,0.,.99),
		Vector3(-.99,.91,-.96),Vector3(.96,.88,-.96),
		Vector3(1.02,.92,.89),Vector3(.74,.87,1.04),Vector3(-1.,.90,.96),
		Vector3(lean-.18,peak,-.46),Vector3(lean+.17,peak-.11,.55),
		Vector3(.57,peak-.19,-.66)]
	var offset:=Vector3(float(index-1)*extent.x*.53,0.,extent.z*[.055,-.035,.10][index])
	return _points(values,extent*Vector3(.44,1.,1.),offset)
func _part_points(extent:Vector3,kind:int,seed:int)->Array[PackedVector3Array]:
	var parts:Array[PackedVector3Array]=[]
	if kind==0:parts.append(_chunk(extent,seed))
	elif kind==1:
		# Tall oblique crag, two visually separate front shoulders, and a
		# broad grounded plinth. Each is a true solid with its own hull.
		var turn:=float(posmod(seed,3)-1)*.43
		parts.append(_crag(extent*Vector3(.77,1.,.72),Vector3.ZERO,turn,.19))
		parts.append(_crag(extent*Vector3(.56,.70,.53),Vector3(-extent.x*.64,0.,extent.z*.32),turn+.70,-.24))
		parts.append(_crag(extent*Vector3(.57,.53,.57),Vector3(extent.x*.64,0.,extent.z*.47),turn-.82,.20))
		parts.append(_crag(extent*Vector3(1.02,.22,.85),Vector3(0.,0.,extent.z*.28),turn+.18,-.05))
	else:
		# No monolithic block behind decorative points: all three broad
		# staggered slabs are the enclosing solids, plus one actual side
		# crag. Their union continuously covers the creature box.
		for index in 3:parts.append(_prison_slice(extent,index))
		parts.append(_crag(extent*Vector3(.40,.81,.45),Vector3(extent.x*.78,0.,-extent.z*.36),-.90,.26))
	return parts
func _tri(mesh:ImmediateMesh,a:Vector3,b:Vector3,c:Vector3,normal:Vector3,center:Vector3,tint:Color,outline:ImmediateMesh):
	# Godot's front face winding is clockwise. Smooth hull normals are
	# only used on the ink, so the sandstone retains actual planar facets.
	if (c-a).cross(b-a).dot(normal)<0.:
		var sw:=b;b=c;c=sw
	for v:Vector3 in [a,b,c]:
		mesh.surface_set_normal(normal);mesh.surface_set_color(tint);mesh.surface_add_vertex(v)
		outline.surface_set_normal((v-center).normalized());outline.surface_add_vertex(v)
func _planes(points:PackedVector3Array)->Array[Dictionary]:
	var planes:Array[Dictionary]=[]
	var eps:=.000025
	# Small bounded hull (12–13 points per stone). Extract actual support
	# planes, collect coplanar corners once, and triangulate with no gaps.
	for i in points.size()-2:
		for j in range(i+1,points.size()-1):
			for k in range(j+1,points.size()):
				var n:Vector3=(points[j]-points[i]).cross(points[k]-points[i])
				if n.length_squared()<.000000001:continue
				n=n.normalized()
				var d:=n.dot(points[i]);var positive:=false;var negative:=false
				for p in points:
					var v:=n.dot(p)-d
					if v>eps:positive=true
					elif v<-eps:negative=true
					if positive and negative:break
				if positive and negative:continue
				if positive:n=-n;d=-d
				var duplicate:=false
				for row in planes:
					if n.dot(row.normal)>.99998 and absf(d-row.d)<eps*3.:duplicate=true;break
				if not duplicate:planes.append({"normal":n,"d":d})
	return planes
func _hull_faces(points:PackedVector3Array,mesh:ImmediateMesh,outline:ImmediateMesh,creases:ImmediateMesh,seed:int,slab_tone:Color=Color.WHITE,slab_strength:=0.)->Array[Dictionary]:
	var center:=Vector3.ZERO
	for point in points:center+=point
	center/=float(points.size())
	var planes:=_planes(points)
	var eps:=.000025
	var edges:Dictionary={}
	for row in planes:
		var n:Vector3=row.normal;var vertices:Array[Vector3]=[]
		var mean:=Vector3.ZERO
		for point in points:
			if absf(n.dot(point)-row.d)<=eps*3.:vertices.append(point);mean+=point
		if vertices.size()<3:continue
		mean/=float(vertices.size())
		var u:Vector3=(vertices[0]-mean).normalized()
		var v:=n.cross(u).normalized()
		vertices.sort_custom(func(a:Vector3,b:Vector3):return atan2((a-mean).dot(v),(a-mean).dot(u))<atan2((b-mean).dot(v),(b-mean).dot(u)))
		# Stronger terracotta side planes against warm gold and pale lifts.
		# Angular orientation, not a random color on each triangle.
		var lit:=n.dot(Vector3(-.84,.42,.39).normalized())
		var tint:Color=SAND[1] if n.y>.65 else SAND[0] if lit>.58 else SAND[4] if lit>.10 else SAND[2] if lit>-.27 else SAND[3] if lit>-.62 else SAND[5]
		if n.y<-.45:tint=SAND[5]
		var subtle:=float(posmod(seed+roundi((n.x+n.z)*19.),3))*.11
		tint=tint.lerp(SAND[1 if lit>.35 else 3],subtle).lerp(slab_tone,slab_strength)
		for j in range(1,vertices.size()-1):_tri(mesh,vertices[0],vertices[j],vertices[j+1],n,center,tint,outline)
		for j in vertices.size():
			var a:Vector3=vertices[j];var b:Vector3=vertices[(j+1)%vertices.size()]
			var ai:=points.find(a);var bi:=points.find(b)
			var key:="%d:%d"%[mini(ai,bi),maxi(ai,bi)]
			if not edges.has(key):edges[key]={"a":a,"b":b,"normals":[]}
			edges[key].normals.append(n)
	# A narrow crease exists only on a real shared hull edge. No painted
	# fake scratches, UV shapes or arbitrary triangulation lines.
	for edge in edges.values():
		var normals:Array=edge.normals
		if normals.size()!=2:continue
		var n0:Vector3=normals[0];var n1:Vector3=normals[1]
		if n0.dot(n1)>.66 or n0.y<-.65 or n1.y<-.65:continue
		var bias:Vector3=(n0+n1).normalized()*.0025
		creases.surface_set_color(Color("ffeda0") if maxf(n0.y,n1.y)>.48 else Color("8a3741"));creases.surface_add_vertex(edge.a+bias)
		creases.surface_set_color(Color("ffeda0") if maxf(n0.y,n1.y)>.48 else Color("8a3741"));creases.surface_add_vertex(edge.b+bias)
	return planes
func _rock_geometry(extent:Vector3,kind:int,seed:int)->Dictionary:
	var parts:=_part_points(extent,kind,seed)
	var points:=PackedVector3Array()
	var mesh:=ImmediateMesh.new();mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var outline:=ImmediateMesh.new();outline.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var creases:=ImmediateMesh.new();creases.surface_begin(Mesh.PRIMITIVE_LINES)
	var support_planes:Array=[]
	for i in parts.size():
		points.append_array(parts[i])
		var tone:Color=[SAND[2],SAND[1],SAND[3],SAND[4]][i] if kind==2 else Color.WHITE
		var strength:float=[.22,.18,.28,.16][i] if kind==2 else 0.
		if kind==2 and i<3:
			# Preserve the clearance envelope. Ridges and the cut shoulders
			# are surface relief and never affect a physical sweep.
			support_planes.append(_planes(parts[i]))
			var ridge:=parts[i].duplicate()
			for k in range(5,10):
				var side:=signf(ridge[k].z)
				var lean:=float(i-1)
				ridge[k].x+=extent.x*(.10*lean+.038*cos(k*2.+i))
				ridge[k].z-=side*extent.z*(.06+.10*absf(lean))
				ridge[k].y*=.79+.18*sin(float(k*7+i)*2.1)
			for side:float in [-1.,1.]:
				var x:=float(i-1)*.53+.17*cos(3.*i+side)
				ridge.append(Vector3(x,.26+.22*float(i%2),side*1.14)*extent)
				ridge.append(Vector3(x+.08,.73+.11*sin(i+side),side*.91)*extent)
			_hull_faces(ridge,mesh,outline,creases,seed+i*7,tone,strength)
		else:
			support_planes.append(_hull_faces(parts[i],mesh,outline,creases,seed+i*7,tone,strength))
	# The stone around a prisoner is supported by four physical
	# hulls. Small flared facets at the foot break the parallel edges.
	# They grow with the parent surface, never adding a fifth collider.
	if kind>0:
		for j in (7 if kind==2 else 4):
			var a:=TAU*(j+.21)/float(7 if kind==2 else 4)
			var direction:=Vector3(cos(a),0.,sin(a))
			var offset:=extent*direction*(1.09 if kind==2 else .81)
			var size:=extent*Vector3(.31,.24+.24*fposmod(j*.64+.37,1.),.29)
			var flint:=_crag(size,offset,-a,.39)
			_hull_faces(flint,mesh,outline,creases,j+1,SAND[3],.13)
	mesh.surface_end();outline.surface_end();creases.surface_end()
	return {"mesh":mesh,"extent":extent,"kind":kind,"ink":outline,"points":points,"parts":parts,"planes":support_planes,"creases":creases}
func _parts_clear(parts:Array,at:Vector3,exclude:Array[RID],height_factor:=1.)->bool:
	for points:PackedVector3Array in parts:
		if not _solid_clear(_scaled_points(points,height_factor),at,exclude):return false
	return true
func _covers_model_box(plane_sets:Array,box:AABB,at:Vector3)->bool:
	# Exact union proof: each of the three convex sandstone slabs must
	# contain every corner of its assigned continuous rectangular slice.
	# Convexity then guarantees the entire slice (not a sparse sample)
	# is inside it; overlapping slabs cover the whole actual model box.
	if plane_sets.size()<3:return false
	for i in 3:
		var slice_box:=AABB(box.position+Vector3.RIGHT*box.size.x*float(i)/3.,Vector3(box.size.x/3.,box.size.y,box.size.z))
		for j in 8:
			var p:=slice_box.get_endpoint(j)-at;p.y=maxf(.001,p.y)
			for plane in plane_sets[i]:
				if (plane.normal as Vector3).dot(p)>float(plane.d)+.008:return false
	return true
func _add_colliders(body:StaticBody3D,parts:Array,growth:float)->Array[CollisionShape3D]:
	var colliders:Array[CollisionShape3D]=[]
	for points:PackedVector3Array in parts:
		var collider:=CollisionShape3D.new();collider.shape=_shape(_scaled_points(points,growth));body.add_child(collider);colliders.append(collider)
	return colliders
func _visual(parent:Node3D,geometry:Dictionary)->MeshInstance3D:
	var model:=MeshInstance3D.new();model.mesh=geometry.mesh
	var mat:=ShaderMaterial.new();mat.shader=AMBER
	mat.set_shader_parameter("extent",geometry.extent)
	mat.set_shader_parameter("kind",geometry.kind)
	model.material_override=mat;model.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;parent.add_child(model)
	var ink:=MeshInstance3D.new();ink.mesh=geometry.ink;var outline:=ShaderMaterial.new();outline.shader=Ink;ink.material_override=outline;ink.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;model.add_child(ink)
	var lines:=MeshInstance3D.new();lines.mesh=geometry.creases;var crease_mat:=StandardMaterial3D.new();crease_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;crease_mat.vertex_color_use_as_albedo=true;crease_mat.vertex_color_is_srgb=true;lines.material_override=crease_mat;lines.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;model.add_child(lines)
	return model
func short(start:Vector3,axis:Vector3,reach:float)->bool:
	if not start.is_finite() or not axis.is_finite() or axis.length_squared()<.001 or not is_finite(reach) or reach<=0. or shots.size()>=MAX_SHOTS:return false
	serial+=1;var b:=Node3D.new();b.name="EarthBoulder%d"%serial;add_child(b);b.global_position=start
	var geom:=_rock_geometry(Vector3(SHORT_RADIUS,.35,SHORT_RADIUS),0,serial)
	_visual(b,geom)
	var shape:=_shape(geom.parts[0])
	shots.append({"node":b,"shape":shape,"position":start,"axis":axis.normalized(),"left":reach,"age":0.})
	return true
func _sweep(row:Dictionary,motion:Vector3)->Dictionary:
	var query:=_query(row.shape,row.position,[game.world.player.get_rid()],1|4|8)
	query.transform.basis=row.node.global_basis
	# Starting overlap is a real overlap. cast_motion alone ignores it.
	var inside:=_space().intersect_shape(query,1)
	if not inside.is_empty():return {"fraction":0.,"collider":inside[0].collider,"position":row.position}
	query.motion=motion
	var travel:=_space().cast_motion(query)
	if travel.size()!=2 or travel[0]>=.999:return {}
	query.transform.origin=row.position+motion*minf(1.,travel[1]+.005)
	query.motion=Vector3.ZERO
	var rest:=_space().get_rest_info(query)
	var d:=_space().intersect_shape(query,1)
	var body:Node=d[0].collider if not d.is_empty() else null
	if not is_instance_valid(body) and int(rest.get("collider_id",0))>0:body=instance_from_id(int(rest.collider_id)) as Node
	return {"fraction":travel[0],"collider":body,"position":row.position+motion*travel[0]}
func _live(body:Node)->bool:
	return is_instance_valid(body) and "entity_id" in body and game.foxes.get(body.entity_id)==body and not body.is_queued_for_deletion() and not body.stored and not body.held and not body.portal_pending() and not body.in_stasis() and not body.freeze and bool(body.get_parameter("alive"))
func _impact(at:Vector3,axis:Vector3,body:Node):
	if _live(body):
		body.damage(8);body.sim_impulse(axis.normalized()*body.mass*.9)
		game.last_spell_contact=body.entity_id;last_target=body.entity_id
	# Three little solid-looking chips are cosmetic only. The collision
	# authority was the swept boulder, not these fragments.
	for i in 3:
		var chip:=Node3D.new();add_child(chip);chip.global_position=at+Vector3.UP*.025
		_visual(chip,_rock_geometry(Vector3.ONE*.064,0,serial+i))
		var side:=axis.cross(Vector3.UP).normalized();var velocity:=Vector3.UP*(.20+i*.06)+side*(i-1)*.19
		var tween:=chip.create_tween().set_parallel();tween.tween_property(chip,"global_position",at+velocity,.25);tween.tween_property(chip,"scale",Vector3.ZERO,.29);tween.chain().tween_callback(chip.queue_free)
func _support(hit:Dictionary)->bool:
	if hit.is_empty() or not hit.get("collider") is StaticBody3D or (hit.normal as Vector3).y<.83:return false
	var stage:Node3D=game.world.stage
	return hit.collider.get_parent()==stage and stage.is_walkable(hit.position) and not stage.in_water(hit.position) and (hit.position as Vector3).is_finite()
func _scaled_points(points:PackedVector3Array,growth:float)->PackedVector3Array:
	var result:=PackedVector3Array()
	for p in points:result.append(Vector3(p.x,p.y*growth,p.z))
	return result
func _grow(hit:Dictionary)->bool:
	if not _support(hit) or rocks.size()>=MAX_ROCKS:return false
	var point:Vector3=hit.position+Vector3.UP*.025
	for row in rocks:
		if (row.position as Vector3).distance_to(point)<.52:return false
	serial+=1;var variation:=float(serial%3)
	var geom:=_rock_geometry(Vector3(.34+variation*.038,.66+variation*.11,.29+variation*.032),1,serial)
	# Reserve a dry, stable footprint before any collision may exist.
	var stage:Node3D=game.world.stage
	for p:Vector3 in geom.points:
		var at:=point+Vector3(p.x,0.,p.z)
		if not stage.is_walkable(at) or stage.in_water(at) or absf(stage.height_at(Vector2(at.x,at.z),-4.)-point.y)>.13:return false
	if not _parts_clear(geom.parts,point,[]):return false
	var solid:=StaticBody3D.new();solid.name="EarthGrowth%d"%serial;solid.collision_layer=1|8;solid.collision_mask=0;add_child(solid);solid.global_position=point
	var model:=_visual(solid,geom);model.scale.y=.035
	var colliders:=_add_colliders(solid,geom.parts,.035)
	rocks.append({"body":solid,"mesh":model,"collider":colliders[0],"colliders":colliders,"parts":geom.parts,"points":geom.points,"position":point,"age":0.,"growth":.035})
	return true
func _bounds(body:Node3D)->AABB:
	var box:=AABB(body.global_position,Vector3.ZERO);var stack:Array[Node]=[body.model]
	while not stack.is_empty():
		var node:Node=stack.pop_back()
		for c in node.get_children():stack.append(c)
		if node is MeshInstance3D and node.mesh!=null and node.is_visible_in_tree():
			var a:AABB=node.mesh.get_aabb()
			for i in 8:box=box.expand(node.global_transform*a.get_endpoint(i))
	return box
func _encase(body:Node)->bool:
	if not _live(body) or not body.grounded or prisons.size()>=MAX_ROCKS:return false
	if prisons.has(body.entity_id):return false
	var box:=_bounds(body)
	var center:=box.get_center();var foot:Vector3=body.global_position
	var ground:float=game.world.stage.height_at(Vector2(foot.x,foot.z),foot.y)
	center.y=maxf(ground,box.position.y)+.025
	var ext:=Vector3(maxf(body.collider.shape.radius,box.size.x*.5)*1.23+.04,maxf(body.collider.shape.height,box.size.y)*1.15+.09,maxf(body.collider.shape.radius,box.size.z*.5)*1.23+.04)
	serial+=1
	var geom:=_rock_geometry(ext,2,serial)
	if not _covers_model_box(geom.planes,box,center):return false
	if not _parts_clear(geom.parts,center,[body.get_rid()]):return false
	if not body.begin_earth_encase():return false
	var solid:=StaticBody3D.new();solid.name="EarthPrison%d"%serial;solid.collision_layer=1|8;solid.collision_mask=0;add_child(solid);solid.global_position=center
	var model:=_visual(solid,geom)
	model.scale.y=.035
	var colliders:=_add_colliders(solid,geom.parts,1.)
	prisons[body.entity_id]={"body":solid,"target":body,"mesh":model,"collider":colliders[0],"colliders":colliders,"parts":geom.parts,"age":0.}
	# Actual shell blocks other physical actors, while its target remains
	# the same frozen original body and is the sole owner of its ID.
	body.add_collision_exception_with(solid)
	last_target=body.entity_id;game.last_spell_contact=body.entity_id
	return true
func _release(id:String):
	var row:Dictionary=prisons[id];prisons.erase(id)
	var target:Node=row.target
	if is_instance_valid(target):
		if is_instance_valid(row.body):target.remove_collision_exception_with(row.body)
		target.end_earth_encase()
	if is_instance_valid(row.body):
		for c in row.colliders:c.disabled=true
		row.body.queue_free()
func _show_trace(start:Vector3,end:Vector3,dt:float):
	trace_phase=fposmod(trace_phase+maxf(0.,dt)*1.48,1.)
	if not is_instance_valid(trace):
		trace=Node3D.new();add_child(trace)
		tracer=GLYPH.new();trace.add_child(tracer)
		for j in 3:
			trace_bits.append(_visual(trace,_rock_geometry(Vector3.ONE*(.033+.012*j),0,j+43)))
	trace.show()
	trace.global_position=start
	var axis:=start.direction_to(end)
	var offset:=axis.cross(Vector3.UP).normalized()
	var length:=start.distance_to(end)
	var width:=minf(.19,length*.115)
	tracer.begin()
	for arm in 2:
		var pts:=PackedVector3Array()
		for i in 19:
			var u:=float(i)/18.
			var a:=TAU*(.76*u-trace_phase)+arm*PI
			var wave:=(offset*cos(a)+Vector3.UP*sin(a))*(width*sin(PI*u))
			pts.append(axis*length*u+wave+Vector3.UP*sin(PI*u)*width*.36)
		tracer.stroke(pts,minf(.024,length*.018)*(.55 if arm else 1.),Color("ff9939"),Color("fff7a4"))
	var view:Basis=game.world.camera.global_basis
	for j in trace_bits.size():
		var bit:=trace_bits[j]
		var u:=fposmod([.0,.41,.69][j]+trace_phase,1.)
		var envelope:=sin(PI*u)
		var a:=TAU*(.76*u-trace_phase)
		bit.visible=length>.22
		bit.position=axis*length*u+width*envelope*(offset*cos(a)+Vector3.UP*(.36+sin(a)))
		bit.rotation=Vector3(u*3.,u*7.,u*2.)
		bit.scale=Vector3.ONE*maxf(.022,envelope)
		tracer.star(bit.position+Vector3.UP*.075*envelope,view,.049*envelope,Color("ffdd70"))
	tracer.finish()
func channel(start:Vector3,axis:Vector3,end:Vector3,hit:Dictionary,dt:float,pulse:bool):
	if not start.is_finite() or not end.is_finite():return
	channel_on=true
	_show_trace(start,end,dt)
	if not pulse or dt<=0.:return
	if _support(hit):_grow(hit)
	elif not hit.is_empty() and _live(hit.get("collider")):_encase(hit.collider)
func stop_channel():
	channel_on=false;last_point=Vector3.INF
	if is_instance_valid(trace):trace.hide()
func tick(sim_dt:float):
	if sim_dt<=0.:return
	for i in range(shots.size()-1,-1,-1):
		var row:Dictionary=shots[i]
		var distance:=minf(float(row.left),SPEED*sim_dt)
		var motion:Vector3=row.axis*distance
		var hit:=_sweep(row,motion)
		row.age+=sim_dt;row.left-=distance
		row.node.get_child(0).material_override.set_shader_parameter("age",row.age)
		if not hit.is_empty():
			_impact(hit.position,row.axis,hit.collider);row.node.queue_free();shots.remove_at(i)
		elif row.left<=.001:
			row.node.queue_free();shots.remove_at(i)
		else:
			row.position+=motion;row.node.global_position=row.position;row.node.rotation+=Vector3(.4,.8,.2)*sim_dt*4.
	for i in range(rocks.size()-1,-1,-1):
		var row:Dictionary=rocks[i];row.age+=sim_dt
		row.mesh.material_override.set_shader_parameter("age",row.age)
		if row.age>=ROCK_LIFE:
			for c in row.colliders:c.disabled=true
			row.body.queue_free();rocks.remove_at(i);continue
		var factor:=smoothstep(0.,RISE,float(row.age))*smoothstep(0.,.24,ROCK_LIFE-float(row.age))
		factor=maxf(.035,factor)
		if factor>row.growth and not _parts_clear(row.parts,row.position,[row.body.get_rid()],factor):factor=row.growth
		if absf(factor-float(row.growth))>.0005:
			row.growth=factor;row.mesh.scale.y=factor
			for part in row.parts.size():row.colliders[part].shape=_shape(_scaled_points(row.parts[part],factor))
	for id:String in prisons.keys():
		var row:Dictionary=prisons[id];row.age+=sim_dt
		row.mesh.material_override.set_shader_parameter("age",row.age)
		# The target freezes on contact. Its visible shell closes in six
		# ticks at 30 Hz and sinks into the soil before the timed release.
		var opening:=smoothstep(.0,.20,float(row.age))
		var closing:=smoothstep(.0,.15,PRISON_LIFE-float(row.age))
		var settle:=.046*sin(PI*smoothstep(.15,.31,float(row.age)))
		row.mesh.scale.y=maxf(.035,opening*closing+settle)
		var b:Node=row.target
		if not is_instance_valid(b) or b.is_queued_for_deletion() or row.age>=PRISON_LIFE or not b.earth_encased or b.stored or b.portal_pending() or not bool(b.get_parameter("alive")):_release(id)
func _exit_tree():
	for id:String in prisons.keys():_release(id)
