extends Node3D
## Disabled development core of F6 R42 thrown dose. No recipe, input or
## world-history registration until the authored Black Void route exists.
const Stage=preload("res://world/hybrid_stage.gd")
const RADIUS:=126.*Stage.UNIT
const CAPTURE_RADIUS:=23.*Stage.UNIT
const MAX_CAPTURED:=4
const LEVEL_EPS:=.045
var world:Node3D
var stage:Node3D
var center:=Vector3.ZERO
var remaining:=0.
var captured:Dictionary={}
var art:MeshInstance3D

func setup(owner:Node3D):
	world=owner
	art=MeshInstance3D.new();art.name="VortexField";add_child(art)
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo=true
	art.material_override=mat;art.hide()

func busy()->bool:return remaining>0. or not captured.is_empty()

func _floor(point:Vector3)->bool:
	if not is_instance_valid(stage) or not stage.is_walkable(point) or stage.in_water(point):return false
	var q:=PhysicsRayQueryParameters3D.create(point+Vector3.UP*.13,point-Vector3.UP*.13,1)
	var hit:=world.get_world_3d().direct_space_state.intersect_ray(q)
	return not hit.is_empty() and (hit.normal as Vector3).y>.7 and absf((hit.position as Vector3).y-center.y)<LEVEL_EPS and not (hit.collider as Node).has_meta("temporary_support")

func open_at(point:Vector3,seconds:float)->bool:
	if busy() or not point.is_finite() or not is_finite(seconds) or seconds<=0. or seconds>18.:return false
	stage=world.stage
	center=point
	if not _floor(point):return false
	for i in range(8):
		var angle:=TAU*float(i)/8.
		if not _floor(point+Vector3(cos(angle),0.,sin(angle))*14.*Stage.UNIT):return false
	remaining=seconds
	_redraw()
	return true

func _clear_path(body:RigidBody3D)->bool:
	var q:=PhysicsRayQueryParameters3D.create(center+Vector3.UP*8.*Stage.UNIT,body.global_position+Vector3.UP*8.*Stage.UNIT,1|8,[body.get_rid()])
	return world.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func tick(delta:float,identities:Dictionary):
	if delta<=0. or not busy():return
	remaining=maxf(0.,remaining-delta)
	if remaining<=0.:
		release();return
	if stage!=world.stage:return
	for identity in identities:
		if captured.size()>=MAX_CAPTURED:break
		var b:RigidBody3D=identities[identity]
		if not is_instance_valid(b) or not b.has_method("can_vortex_capture") or not b.can_vortex_capture():continue
		if b.species=="giant_axolotl" or absf(b.global_position.y-center.y)>LEVEL_EPS or not _floor(b.global_position):continue
		var offset:=Vector3(center.x-b.global_position.x,0.,center.z-b.global_position.z)
		var distance:=offset.length()
		if distance>RADIUS or not _clear_path(b):continue
		if distance<=CAPTURE_RADIUS:
			if b.begin_vortex_capture():captured[identity]=b
		elif _floor(b.global_position+offset.normalized()*18.*Stage.UNIT):
			# F6 applies its ground-plane impulse after the ground drag.
			# Native contact friction would cancel that small impulse entirely.
			# Add only the actual support's Coulomb threshold; keep the body's
			# own material, mass, inertia, contact and velocity unchanged.
			var q:=PhysicsRayQueryParameters3D.create(b.global_position+Vector3.UP*.13,b.global_position-Vector3.UP*.13,1)
			var hit:=world.get_world_3d().direct_space_state.intersect_ray(q)
			var body_mat:PhysicsMaterial=b.physics_material_override
			var ground_mat:PhysicsMaterial=(hit.collider as StaticBody3D).physics_material_override if hit.get("collider") is StaticBody3D else null
			var body_friction:=body_mat.friction if body_mat!=null else 1.
			var ground_friction:=ground_mat.friction if ground_mat!=null else 1.
			var friction:=minf(body_friction,ground_friction)
			if body_mat!=null and body_mat.rough:friction=body_friction
			if ground_mat!=null and ground_mat.rough:friction=maxf(friction,ground_friction) if body_mat!=null and body_mat.rough else ground_friction
			var gravity:=float(ProjectSettings.get_setting("physics/3d/default_gravity",9.8))*b.gravity_scale/maxf(.001,b.time_pace*b.time_pace)
			var compensation:=friction*gravity*b.mass*delta
			b.sim_impulse(offset.normalized()*(minf(210.*delta,85.*b.mass)*Stage.UNIT+compensation))
	_redraw()

func release():
	remaining=0.
	art.hide()
	for id in captured.keys():
		var b:RigidBody3D=captured[id]
		# Never replace or relocate a captured entity, even when another body
		# occupies its exact safe position. Wait instead of introducing overlap.
		if not is_instance_valid(b) or b.release_vortex_capture():captured.erase(id)

func _redraw():
	var mesh:=ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	mesh.surface_set_color(Color("171327"))
	for i in range(48):
		var a:=TAU*float(i)/48.
		var b:=TAU*float(i+1)/48.
		mesh.surface_add_vertex(Vector3.ZERO)
		mesh.surface_add_vertex(Vector3(cos(a),0.,sin(a))*19.*Stage.UNIT)
		mesh.surface_add_vertex(Vector3(cos(b),0.,sin(b))*19.*Stage.UNIT)
	for ring in range(3):
		var start:=float(ring)*2.1+remaining*.8
		var radius:=(23.+ring*8.)*Stage.UNIT
		mesh.surface_set_color(Color("9273c4"))
		for i in range(26):
			var a:=start+4.5*float(i)/26.;var b:=start+4.5*float(i+1)/26.
			var u:=Vector3(cos(a),0.,sin(a));var v:=Vector3(cos(b),0.,sin(b))
			var lo:=radius-Stage.UNIT;var hi:=radius+Stage.UNIT
			for p in [u*lo,u*hi,v*hi,u*lo,v*hi,v*lo]:mesh.surface_add_vertex(p)
	mesh.surface_end()
	art.mesh=mesh
	art.global_position=center+Vector3.UP*.019
	art.show()
