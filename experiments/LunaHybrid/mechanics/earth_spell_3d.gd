extends Node3D
## Earth: swept physical boulder, bounded solid growth from genuine terrain,
## and a temporary stone prison around the original registered rigid body.
const Ink=preload("res://mechanics/earth_ink_3d.gdshader")
const SPEED:=7.4
const SHORT_RADIUS:=.19
const ROCK_LIFE:=3.2
const PRISON_LIFE:=3.
const RISE:=.24
const MAX_ROCKS:=8
const MAX_SHOTS:=6
const MASK:=1|2|4|8
const BROWNS=[Color("#b7977f"),Color("#caba97"),Color("#a98575"),Color("#967264"),Color("#d3b99a")]
var game:Node
var shots:Array[Dictionary]=[]
var rocks:Array[Dictionary]=[]
var prisons:Dictionary={}
var serial:=0
var trace:Node3D
var trace_material:StandardMaterial3D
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
func _rings(extent:Vector3,kind:int,seed:int)->Array[PackedVector3Array]:
	var n:=7 if kind!=2 else 8
	var output:Array[PackedVector3Array]=[]
	var profile:Array=[.76,1.,.86,.34] if kind==1 else [.72,1.,.89,.57] if kind==0 else [.88,1.,1.,.88]
	var heights:Array=[0.,.20,.70,1.] if kind!=0 else [-.48,-.19,.25,.50]
	for j in 4:
		var ring:=PackedVector3Array()
		for i in n:
			var angle:=TAU*float(i)/n+float(seed%31)*.027
			var irregular:=1.+.075*sin(i*2.399+seed*.83)
			var crown:float=.045*sin(float(i)*2.1+float(seed)) if j==3 else 0.
			ring.append(Vector3(cos(angle)*extent.x*profile[j]*irregular,(float(heights[j])+crown)*extent.y,sin(angle)*extent.z*profile[j]*irregular))
		output.append(ring)
	return output
func _tri(mesh:ImmediateMesh,a:Vector3,b:Vector3,c:Vector3,center:Vector3,tint:Color,outline:ImmediateMesh):
	var normal:Vector3=(c-a).cross(b-a).normalized()
	if normal.dot((a+b+c)/3.-center)<0.:
		var swap:=b;b=c;c=swap;normal=-normal
	for v in [a,b,c]:
		mesh.surface_set_normal(normal);mesh.surface_set_color(tint);mesh.surface_add_vertex(v)
		outline.surface_set_normal(((v as Vector3)-center).normalized());outline.surface_add_vertex(v)
func _rock_geometry(extent:Vector3,kind:int,seed:int)->Dictionary:
	var rings:=_rings(extent,kind,seed)
	var points:=PackedVector3Array()
	for ring in rings:points.append_array(ring)
	var mesh:=ImmediateMesh.new();mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var outline:=ImmediateMesh.new();outline.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var center:=Vector3(0.,0. if kind==0 else extent.y*.5,0.)
	var n:=rings[0].size()
	for j in 3:
		for i in n:
			var k:=(i+1)%n
			var shade:Color=BROWNS[posmod(i+seed+j*2,BROWNS.size())]
			# One plane on each facet; subtler adjacent triangle variation.
			_tri(mesh,rings[j][i],rings[j][k],rings[j+1][i],center,shade,outline)
			_tri(mesh,rings[j][k],rings[j+1][k],rings[j+1][i],center,shade.lerp(BROWNS[0],.14),outline)
	var top_y:=0.
	for vertex in rings[3]:top_y+=vertex.y/float(n)
	var top_center:=Vector3(0.,top_y,0.)
	for i in n:
		var k:=(i+1)%n
		_tri(mesh,Vector3(0.,rings[0][i].y,0.),rings[0][k],rings[0][i],center,BROWNS[3],outline)
		_tri(mesh,top_center,rings[3][i],rings[3][k],center,BROWNS[1],outline)
	mesh.surface_end();outline.surface_end()
	return {"mesh":mesh,"ink":outline,"points":points}
func _visual(parent:Node3D,geometry:Dictionary)->MeshInstance3D:
	var model:=MeshInstance3D.new();model.mesh=geometry.mesh
	var mat:=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.vertex_color_use_as_albedo=true;mat.vertex_color_is_srgb=true
	model.material_override=mat;model.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;parent.add_child(model)
	var ink:=MeshInstance3D.new();ink.mesh=geometry.ink;var outline:=ShaderMaterial.new();outline.shader=Ink;ink.material_override=outline;ink.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;model.add_child(ink)
	return model
func short(start:Vector3,axis:Vector3,reach:float)->bool:
	if not start.is_finite() or not axis.is_finite() or axis.length_squared()<.001 or not is_finite(reach) or reach<=0. or shots.size()>=MAX_SHOTS:return false
	serial+=1;var b:=Node3D.new();b.name="EarthBoulder%d"%serial;add_child(b);b.global_position=start
	var geom:=_rock_geometry(Vector3(SHORT_RADIUS,.35,SHORT_RADIUS),0,serial)
	_visual(b,geom)
	var shape:=SphereShape3D.new();shape.radius=SHORT_RADIUS
	shots.append({"node":b,"shape":shape,"position":start,"axis":axis.normalized(),"left":reach,"age":0.})
	return true
func _sweep(row:Dictionary,motion:Vector3)->Dictionary:
	var query:=_query(row.shape,row.position,[game.world.player.get_rid()],1|4|8)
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
	var geom:=_rock_geometry(Vector3(.29+variation*.034,.66+variation*.11,.26+variation*.025),1,serial)
	# Reserve a dry, stable footprint before any collision may exist.
	var stage:Node3D=game.world.stage
	for p:Vector3 in geom.points:
		var at:=point+Vector3(p.x,0.,p.z)
		if not stage.is_walkable(at) or stage.in_water(at) or absf(stage.height_at(Vector2(at.x,at.z),-4.)-point.y)>.13:return false
	if not _solid_clear(geom.points,point,[]):return false
	var solid:=StaticBody3D.new();solid.name="EarthGrowth%d"%serial;solid.collision_layer=1|8;solid.collision_mask=0;add_child(solid);solid.global_position=point
	var model:=_visual(solid,geom);model.scale.y=.035
	var collider:=CollisionShape3D.new();collider.shape=_shape(_scaled_points(geom.points,.035));solid.add_child(collider)
	rocks.append({"body":solid,"mesh":model,"collider":collider,"points":geom.points,"position":point,"age":0.,"growth":.035})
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
	if not _solid_clear(geom.points,center,[body.get_rid()]):return false
	if not body.begin_earth_encase():return false
	var solid:=StaticBody3D.new();solid.name="EarthPrison%d"%serial;solid.collision_layer=1|8;solid.collision_mask=0;add_child(solid);solid.global_position=center
	var model:=_visual(solid,geom)
	var collider:=CollisionShape3D.new();collider.shape=_shape(geom.points);solid.add_child(collider)
	prisons[body.entity_id]={"body":solid,"target":body,"mesh":model,"collider":collider,"age":0.}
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
	if is_instance_valid(row.body):row.collider.disabled=true;row.body.queue_free()
func _show_trace(start:Vector3,end:Vector3,dt:float):
	trace_phase=fposmod(trace_phase+maxf(0.,dt)*2.1,1.)
	# A broken cluster of small spinning mineral grains connects wand and
	# geological endpoint. It is not a fake damaging beam.
	if not is_instance_valid(trace):
		trace=Node3D.new();add_child(trace)
		for j in 7:
			var bit:=_visual(trace,_rock_geometry(Vector3.ONE*(.038+float(j%3)*.008),0,j+43))
			trace_bits.append(bit)
	trace.show()
	var d:=end-start;var length:=d.length()
	for j in trace_bits.size():
		var bit:=trace_bits[j];var fraction:=fposmod(float(j)/trace_bits.size()+trace_phase,1.)
		bit.visible=length>.15;bit.global_position=start+d*fraction
		bit.rotation=Vector3(fraction*3.,fraction*7.,fraction*2.)
		bit.scale=Vector3.ONE*lerpf(.25,1.,sin(fraction*PI))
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
		if not hit.is_empty():
			_impact(hit.position,row.axis,hit.collider);row.node.queue_free();shots.remove_at(i)
		elif row.left<=.001:
			row.node.queue_free();shots.remove_at(i)
		else:
			row.position+=motion;row.node.global_position=row.position;row.node.rotation+=Vector3(.4,.8,.2)*sim_dt*4.
	for i in range(rocks.size()-1,-1,-1):
		var row:Dictionary=rocks[i];row.age+=sim_dt
		if row.age>=ROCK_LIFE:
			row.collider.disabled=true;row.body.queue_free();rocks.remove_at(i);continue
		var factor:=smoothstep(0.,RISE,float(row.age))*smoothstep(0.,.24,ROCK_LIFE-float(row.age))
		factor=maxf(.035,factor)
		if factor>row.growth and not _solid_clear(_scaled_points(row.points,factor),row.position,[row.body.get_rid()]):factor=row.growth
		if absf(factor-float(row.growth))>.0005:
			row.growth=factor;row.mesh.scale.y=factor;row.collider.shape=_shape(_scaled_points(row.points,factor))
	for id:String in prisons.keys():
		var row:Dictionary=prisons[id];row.age+=sim_dt
		var b:Node=row.target
		if not is_instance_valid(b) or b.is_queued_for_deletion() or row.age>=PRISON_LIFE or not b.earth_encased or b.stored or b.portal_pending() or not bool(b.get_parameter("alive")):_release(id)
func _exit_tree():
	for id:String in prisons.keys():_release(id)
