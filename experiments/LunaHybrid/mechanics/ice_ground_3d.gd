extends Node3D
## Grounded magical ice traces and impact clusters. They grow from actual
## collision contacts and melt; no new collision bodies, damage or obstacles.
const Ice=preload("res://mechanics/element_ice_3d.gd")
const SPACING:=.31
const MAX_GROUPS:=56
const TRAIL_LIFE:=1.12
const IMPACT_LIFE:=1.30
var groups:Dictionary={}
var serial:=0
var trace_count:=0
var impact_count:=0

func _key(point:Vector3,impact:bool)->String:
	var step:=.41 if impact else SPACING
	return "%s:%d:%d:%d"%["I" if impact else "T",roundi(point.x/step),roundi(point.y/.24),roundi(point.z/step)]

func _ground(point:Vector3,space:PhysicsDirectSpaceState3D,exclude:Array)->Dictionary:
	if not point.is_finite():return {}
	# Query real terrain, never project onto the decorative painting.
	var ray:=PhysicsRayQueryParameters3D.create(point+Vector3.UP*.15,point-Vector3.UP*1.18,1|8)
	var ignored:Array[RID]=[];ignored.assign(exclude);ray.exclude=ignored
	var hit:=space.intersect_ray(ray)
	if hit.is_empty() or (hit.normal as Vector3).y<.56 or not hit.collider is StaticBody3D:return {}
	return hit

func trace(a:Vector3,b:Vector3,space:PhysicsDirectSpaceState3D,exclude:Array):
	var distance:=a.distance_to(b)
	if distance<.012:return
	var axis:=a.direction_to(b)
	var count:=maxi(1,ceili(distance/SPACING))
	for j in count+1:
		var sample:=a.lerp(b,float(j)/count)
		var hit:=_ground(sample,space,exclude)
		if hit.is_empty():continue
		var point:Vector3=hit.position
		var key:=_key(point,false)
		if groups.has(key):continue
		_make_group(key,point,hit.normal,axis,false)
		trace_count+=1

func impact(point:Vector3,normal:Vector3,axis:Vector3,collider:Node,space:PhysicsDirectSpaceState3D,exclude:Array)->bool:
	if not point.is_finite():return false
	var p:=point
	var n:=normal
	# A direct impact on a creature raises ice from the actual support
	# beneath its feet rather than sticking decorative spikes in its skin.
	if not collider is StaticBody3D:
		# Raised crystals sit on the entry side of a creature's real capsule,
		# never inside it. A projectile that strikes its rounded shoulder
		# may project inside the footprint; offset the visual to the nearest
		# support just outside that collision shape before raycasting down.
		var sample:=point
		var backward:=Vector3(-axis.x,0.,-axis.z).normalized()
		var shape_node:Variant=collider.get("collider") if is_instance_valid(collider) and "collider" in collider else null
		if is_instance_valid(shape_node) and shape_node.shape is CapsuleShape3D and backward.length_squared()>.01:
			var body_center:Vector3=collider.global_position
			var outside:Vector3=body_center+backward*(float(shape_node.shape.radius)+.15)
			sample.x=outside.x;sample.z=outside.z
		var hit:=_ground(sample,space,exclude)
		if hit.is_empty():hit=_ground(point,space,exclude)
		if hit.is_empty():return false
		p=hit.position;n=hit.normal
	if n.length_squared()<.01:return false
	n=n.normalized()
	var key:=_key(p,true)
	if not groups.has(key):
		_make_group(key,p,n,axis,true)
		impact_count+=1
	return true

func _make_group(key:String,point:Vector3,normal:Vector3,axis:Vector3,impact:bool):
	if groups.size()>=MAX_GROUPS:
		var oldest:String=groups.keys()[0]
		_free(oldest)
	serial+=1
	var group:=Node3D.new()
	group.name="IceImpact_%d"%serial if impact else "IceTrace_%d"%serial
	add_child(group)
	group.global_position=point+normal*.006
	var tangent:=axis-normal*axis.dot(normal)
	if tangent.length_squared()<.002:tangent=normal.cross(Vector3.RIGHT if absf(normal.x)<.8 else Vector3.FORWARD)
	tangent=tangent.normalized()
	var side:=normal.cross(tangent).normalized()
	var rng:=RandomNumberGenerator.new()
	rng.seed=absi(key.hash())
	# The frost starts as a broad 3D ice crust, touching the support plane.
	# Each trail section extends slightly past the next sample. Overlapping
	# irregular plates form one joined crystalline growth, not a lane of
	# unrelated vertical spikes.
	var plate:=MeshInstance3D.new();plate.name="IceCrust"
	plate.mesh=Ice.base_mesh(rng.randi_range(0,2));plate.material_override=Ice.material(false)
	plate.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;group.add_child(plate)
	var plate_basis:=Basis(tangent,normal,-side)
	var plate_size:=Vector3(rng.randf_range(.66,.79),rng.randf_range(.09,.115),rng.randf_range(.59,.72)) if impact else Vector3(rng.randf_range(.50,.59),rng.randf_range(.046,.070),rng.randf_range(.31,.41))
	plate.hide()
	var parts:Array[Dictionary]=[]
	var count:=8 if impact else 4
	var primary_height:=rng.randf_range(.25,.48)
	if not impact and rng.randf()<.23:primary_height=rng.randf_range(.14,.21)
	for i in count:
		var n:Vector3
		var offset:Vector3
		var height:float
		var width:float
		var variant:=0
		if impact:
			if i==0:
				n=(normal+tangent*.045).normalized()
				offset=Vector3.ZERO;height=.96;width=.168
			elif i<=5:
				# Broad crystalline plates fan out from a joined base.
				# Nearby roots deliberately overlap the central shoulder.
				var angle:=float(i)*2.399+rng.randf_range(-.29,.29)
				var radial:=tangent*cos(angle)+side*sin(angle)
				offset=radial*rng.randf_range(.055,.16)
				n=(normal+radial*rng.randf_range(.43,.88)+tangent*.11).normalized()
				height=rng.randf_range(.37,.63)
				width=rng.randf_range(.088,.13)
				variant=1 if i%2==0 else 0
			else:
				var angle:=float(i)*2.399
				var radial:=tangent*cos(angle)+side*sin(angle)
				offset=radial*rng.randf_range(.20,.27)
				n=(normal+radial*rng.randf_range(.55,1.08)).normalized()
				height=rng.randf_range(.12,.23);width=rng.randf_range(.059,.086);variant=2
		else:
			if i==0:
				# Deliberate alternating low and tall central formations.
				offset=tangent*rng.randf_range(-.060,.064)
				n=(normal+tangent*rng.randf_range(.15,.55)+side*rng.randf_range(-.26,.26)).normalized()
				height=primary_height;width=height*rng.randf_range(.23,.29)
			elif i in [1,2]:
				var sign_value:float=-1. if i==1 else 1.
				var side_offset:=sign_value*rng.randf_range(.027,.088)
				offset=side*side_offset+tangent*rng.randf_range(-.105,.10)
				n=(normal+tangent*rng.randf_range(.12,.62)+side*sign_value*rng.randf_range(.30,.70)).normalized()
				height=primary_height*rng.randf_range(.43,.81)
				width=height*rng.randf_range(.27,.34);variant=1
			else:
				offset=side*rng.randf_range(-.13,.13)+tangent*rng.randf_range(-.20,.20)
				n=(normal+tangent*rng.randf_range(-.55,.55)+side*rng.randf_range(-.54,.54)).normalized()
				height=rng.randf_range(.072,.135);width=rng.randf_range(.043,.061);variant=2
		var shard:=MeshInstance3D.new()
		shard.mesh=Ice.crystal_mesh(variant)
		shard.material_override=Ice.material(false,.85 if impact and i==0 else .0)
		shard.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		group.add_child(shard)
		var x:=normal.cross(n).normalized()
		if x.length_squared()<.001:x=side
		var y:=n.cross(x).normalized()
		var spin:=rng.randf_range(-PI,PI)
		var basis:=Basis(x*cos(spin)+y*sin(spin),y*cos(spin)-x*sin(spin),n)
		parts.append({"mesh":shard,"base":offset,"basis":basis,"length":height,"width":width,"delay":.025 if i==0 else rng.randf_range(.035,.095)})
		shard.hide()
	groups[key]={"node":group,"age":0.,"life":IMPACT_LIFE if impact else TRAIL_LIFE,"parts":parts,"impact":impact,"plate":plate,"plate_basis":plate_basis,"plate_size":plate_size,"normal":normal}

func advance(dt:float):
	if dt<=0.:return
	for key in groups.keys():
		var entry:Dictionary=groups[key]
		entry.age+=dt
		if entry.age>=entry.life:
			_free(key);continue
		var melt:=1.-smoothstep(entry.life*.53,entry.life-.075,entry.age)
		var fade:=1.-smoothstep(entry.life*.73,entry.life-.075,entry.age)
		# The substrate freezes outward first, then the crystal faces grow
		# out of it. Both thaw/melt in sync and stay attached to the support.
		var crust_growth:=smoothstep(0.,.135,entry.age)
		var spread:=sqrt(crust_growth)*sqrt(melt)
		var plate:MeshInstance3D=entry.plate
		var plate_scale:Vector3=entry.plate_size
		plate.scale=Vector3.ONE
		plate.basis=(entry.plate_basis as Basis).scaled_local(Vector3(maxf(.001,plate_scale.x*spread),maxf(.001,plate_scale.y*crust_growth*melt),maxf(.001,plate_scale.z*spread)))
		plate.visible=spread>.002
		Ice.opacity(plate.material_override as ShaderMaterial,fade)
		for part:Dictionary in entry.parts:
			var node:MeshInstance3D=part.mesh
			var age:float=entry.age-part.delay
			var growth:=smoothstep(0.,.16 if entry.impact else .21,age)
			if growth<=.002 or melt<=.002:node.hide();continue
			node.show()
			var length:float=part.length*growth*melt
			var width:float=part.width*sqrt(growth)*sqrt(melt)
			var basis:Basis=part.basis
			# The roots penetrate the broad ice plate, not a series of
			# isolated feet suspended over the illustrated grass.
			var root_offset:Vector3=(entry.normal as Vector3)*plate_scale.y*crust_growth*melt*.47
			node.position=part.base+root_offset+basis.z*length*.5
			node.basis=basis.scaled_local(Vector3(width,width,length))
			Ice.opacity(node.material_override as ShaderMaterial,fade)

func _free(key:String):
	if not groups.has(key):return
	var entry:Dictionary=groups[key]
	if is_instance_valid(entry.node):entry.node.queue_free()
	groups.erase(key)
