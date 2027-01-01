extends RigidBody3D
## A loose physical item's authored base. All orientation changes after release
## pass through the native rigid-body solver: never move its centre, replace
## the RID, freeze, or force an overlapping target transform.
const REST_QUIET:=.14
var rest_enabled:=true
var rest_pace:=1.
var rest_suspended:=false
var _quiet:=0.
var _correcting:=false
var _command:=Vector3.ZERO

static func artifact_basis(id:String,factor:float)->Basis:
	# The model's original +Z is its illustrated face; +Y is the base-up
	# direction for bottles, electronics, and open laptop.
	var pose:=Basis(Vector3.RIGHT,-PI*.5)
	if id in ["gravity-gun","portal-gun","scanner"]:
		# Their barrels run along +Z, unlike a book's +Z face.
		# A face-up book pose would put the entire barrel upright.
		pose=Basis(Vector3.FORWARD,PI*.5)
	elif id in ["hourglass","laptop","camera","prism","time-button","mia-lab","stamp","lantern","luna-door"]:
		pose=Basis.IDENTITY
	return (Basis(Vector3.UP,.76)*pose).scaled(Vector3.ONE*factor)

func reset_rest():
	_quiet=0.;_correcting=false;_command=Vector3.ZERO
	if not can_sleep:can_sleep=true

func _integrate_forces(state:PhysicsDirectBodyState3D):
	if not rest_enabled or rest_suspended or freeze or collision_layer==0 or rest_pace<=0. or gravity_scale<=0. or has_meta("hourglass_stop_motion") or has_meta("alchemy_rooted") or has_meta("alchemy_sink_active") or has_meta("alchemy_ghost_active"):
		reset_rest();return
	var supported:=false
	for i in state.get_contact_count():
		if state.get_contact_collider_object(i) is StaticBody3D:
			supported=true;break
	if not supported:
		reset_rest();return
	var collider:CollisionShape3D
	for child in get_children():
		if child is CollisionShape3D:collider=child;break
	if collider==null or not collider.shape is BoxShape3D:return
	var half:Vector3=collider.shape.size*.5
	var b:=state.transform.basis
	var ray:=PhysicsRayQueryParameters3D.create(state.transform.origin,state.transform.origin-Vector3.UP*(half.length()*1.25+.045),1)
	ray.exclude=[get_rid()]
	var floor:=state.get_space_state().intersect_ray(ray)
	if floor.is_empty() or not floor.collider is StaticBody3D or (floor.normal as Vector3).y<.985:
		reset_rest();return
	var normal:Vector3=floor.normal
	var extent:=absf(b.x.dot(normal))*half.x+absf(b.y.dot(normal))*half.y+absf(b.z.dot(normal))*half.z
	if (state.transform.origin-(floor.position as Vector3)).dot(normal)>extent+.045:
		reset_rest();return
	var step:=state.step*rest_pace
	var linear:=state.linear_velocity/rest_pace
	var angular:=state.angular_velocity/rest_pace
	if linear.length()>(.95 if _correcting else .36) or angular.length()>(3.6 if _correcting else .75):
		reset_rest();return
	var up:=b.y.normalized()
	var gap:=up.angle_to(normal)
	if gap<.025:
		reset_rest();return
	# A maturing contact is eligible for correction, so don't let the
	# backend's existing sleep timer consume the brief quiet debounce.
	# Every ineligible/blocked/aligned branch restores ordinary sleeping.
	if can_sleep:can_sleep=false
	_quiet+=step
	if _quiet<REST_QUIET:return
	var axis:=up.cross(normal)
	if axis.length_squared()<.00001:axis=b.x.normalized()
	else:axis=axis.normalized()
	# Angular velocity only: collision impulses still determine whether the
	# body can turn, lift, slide, or is blocked by a ceiling or wall.
	_correcting=true
	var desired:=axis*minf(1.7,gap*5.)
	var axial:=normal*angular.dot(normal)
	_command=_command.lerp(desired,1.-exp(-step*12.))
	var next:=_command+axial
	
	# Roll about the supporting edge, not about an immovable centre. When
	# the next increment needs more vertical clearance, the centre rises
	# by that geometric amount through velocity, never a position write.
	# Contacts against a low ceiling can still veto the lift/rotation.
	var future:=Basis(axis,next.dot(axis)*step)*b
	var future_extent:=absf(future.x.dot(normal))*half.x+absf(future.y.dot(normal))*half.y+absf(future.z.dot(normal))*half.z
	var lift:=clampf((future_extent-extent)/maxf(state.step,.001),0.,.48)
	# If the next physical increment would meet a different collider,
	# refrain from authoring a torque into the obstruction. The supporting
	# plane is excluded because its required normal clearance is above.
	var clearance:=PhysicsShapeQueryParameters3D.new()
	clearance.shape=collider.shape
	clearance.collision_mask=collision_mask
	clearance.exclude=[get_rid(),floor.rid]
	# If the final authored pose will not physically fit (e.g. low roof)
	# do not begin an otherwise harmless turn and wedge at mid-rotation.
	var target:=Basis(axis,gap)*b
	var target_extent:=absf(target.x.dot(normal))*half.x+absf(target.y.dot(normal))*half.y+absf(target.z.dot(normal))*half.z
	var support_distance:float=(state.transform.origin-(floor.position as Vector3)).dot(normal)
	clearance.transform=Transform3D(target,state.transform.origin+normal*(target_extent-support_distance+.018))
	if not state.get_space_state().intersect_shape(clearance,1).is_empty():
		reset_rest();return
	clearance.transform=Transform3D(future,state.transform.origin+normal*(lift*state.step+.015))
	if not state.get_space_state().intersect_shape(clearance,1).is_empty():
		reset_rest();return
	state.angular_velocity=next*rest_pace
	if lift>.001:
		var wanted:=lift+maxf(.17*rest_pace,absf(state.total_gravity.dot(normal))*state.step*.65)
		state.linear_velocity+=normal*maxf(0.,wanted-state.linear_velocity.dot(normal))
