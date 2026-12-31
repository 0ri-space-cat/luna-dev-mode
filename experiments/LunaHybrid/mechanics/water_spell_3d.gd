extends Node3D
## Actual short projectile and bounded hydrodynamic effect. A bubble is
## transient forces + a visible shell around the same living body, never
## another body, a teleport or a replacement for its parameter record.
const Fox=preload("res://mechanics/fox_body.gd")
const WaterShader=preload("res://mechanics/water_surface_3d.gdshader")
const SPEED:=8.4
const RADIUS:=.145
const BUBBLE_TIME:=4.0
const DAMAGE_INTERVAL:=.65
const MAX_BUBBLES:=6
const MAX_SHOTS:=12
const MASK:=1|4|8
var game:Node
var shots:Array[Dictionary]=[]
var bubbles:Dictionary={}
var splashes:Array[Dictionary]=[]
var stream:Node3D
var stream_mesh:MeshInstance3D
var beads:Array[MeshInstance3D]=[]
var stream_age:=0.
var stream_t:=0.
var stream_stage:=0
var sphere:SphereMesh
var jet:ImmediateMesh
var ball_shape:SphereShape3D
func setup(owner:Node):
	game=owner
	sphere=SphereMesh.new();sphere.radius=1.;sphere.height=2.;sphere.radial_segments=40;sphere.rings=20
	ball_shape=SphereShape3D.new();ball_shape.radius=RADIUS
	jet=_make_jet()
func active()->bool:return not shots.is_empty() or not bubbles.is_empty() or is_instance_valid(stream)
func _stage()->int:return game.world.stage.get_instance_id()
func _surface(parent:Node3D,mesh:Mesh,density:float,current:=false)->MeshInstance3D:
	var part:=MeshInstance3D.new();part.mesh=mesh
	var mat:=ShaderMaterial.new();mat.shader=WaterShader
	mat.set_shader_parameter("density",density);mat.set_shader_parameter("current",current)
	part.material_override=mat;part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part);return part
func _make_jet()->ImmediateMesh:
	# Several wide sections form one connected taper, rather than a chain
	# of disconnected blobs. The rippling silhouette is still true geometry.
	var m:=ImmediateMesh.new();m.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings:Array[PackedVector3Array]=[]
	for i in 25:
		var t:=float(i)/24.
		var r:=lerpf(.30,1.,smoothstep(0.,.26,t))*lerpf(1.,.04,smoothstep(.91,1.,t))
		r*=1.+.085*sin(t*TAU*4.)
		var ring:=PackedVector3Array()
		for j in 16:
			var a:=TAU*float(j)/16.;ring.append(Vector3(cos(a)*r,sin(a)*r,t))
		rings.append(ring)
	for i in 24:
		for j in 16:
			var k:=(j+1)%16
			for p:Vector3 in [rings[i][j],rings[i+1][j],rings[i+1][k],rings[i][j],rings[i+1][k],rings[i][k]]:
				m.surface_set_normal(Vector3(p.x,p.y,0.).normalized());m.surface_add_vertex(p)
	m.surface_end();return m
func _signal(part:MeshInstance3D,age:float,presence:=1.):
	part.material_override.set_shader_parameter("water_time",age)
	part.material_override.set_shader_parameter("presence",presence)
func _new_splash(at:Vector3,axis:Vector3):
	if splashes.size()>=12:return
	var root:=Node3D.new();root.name="WaterSplash";add_child(root);root.global_position=at
	var drops:Array[Dictionary]=[]
	var across:=axis.cross(Vector3.UP).normalized()
	if across.is_zero_approx():across=Vector3.RIGHT
	var up:=across.cross(axis).normalized()
	for i in 7:
		var a:=TAU*float(i)/7.
		var v:Vector3=(across*cos(a)+up*sin(a))*(.68+float(i%3)*.14)-axis*.30+Vector3.UP*.44
		var m:=_surface(root,sphere,.64);var size:=.055+float(i%3)*.021;m.scale=Vector3(size,size*1.35,size)
		drops.append({"node":m,"velocity":v,"base":m.scale})
	splashes.append({"root":root,"drops":drops,"age":0.})
func short(start:Vector3,axis:Vector3,reach:float):
	if not start.is_finite() or not axis.is_finite() or axis.length_squared()<.5 or not is_finite(reach) or reach<=0. or shots.size()>=MAX_SHOTS:return
	var root:=Node3D.new();root.name="WaterOrb";add_child(root);root.global_position=start;root.global_basis=Basis(Quaternion(Vector3.BACK,axis.normalized()))
	var head:=_surface(root,sphere,.57);head.scale=Vector3(RADIUS,RADIUS,RADIUS*1.17)
	var tail:Array[MeshInstance3D]=[]
	for i in 3:
		var m:=_surface(root,sphere,.45);var r:=.065-float(i)*.013;m.scale=Vector3(r,r,r*1.28);tail.append(m)
	shots.append({"root":root,"head":head,"tail":tail,"pos":start,"axis":axis.normalized(),"left":minf(8.,reach),"age":0.,"stage":_stage()})
func _sweep(start:Vector3,delta:Vector3)->Dictionary:
	var space:=get_world_3d().direct_space_state
	var q:=PhysicsShapeQueryParameters3D.new();q.shape=ball_shape;q.collision_mask=MASK;q.exclude=[game.world.player.get_rid()];q.transform=Transform3D(Basis.IDENTITY,start)
	var initial:=space.intersect_shape(q,1)
	if not initial.is_empty():return {"collider":initial[0].collider,"position":start}
	q.motion=delta
	var distances:=space.cast_motion(q)
	if distances.size()!=2 or distances[1]>=1.:return {}
	var p:=start+delta*minf(1.,distances[1]+.025/maxf(delta.length(),.001))
	q.transform.origin=p;q.motion=Vector3.ZERO
	var rest:=space.get_rest_info(q)
	if not rest.is_empty():
		return {"collider":instance_from_id(rest.collider_id),"position":start+delta*distances[0]}
	var hits:=space.intersect_shape(q,1)
	# If the swept sphere met a surface but its owner can't be resolved,
	# terminate at contact rather than tunnel or invent a victim.
	return {"collider":null if hits.is_empty() else hits[0].collider,"position":start+delta*distances[0]}
func _eligible(b:Node)->bool:
	return is_instance_valid(b) and b is Fox and not b.is_queued_for_deletion() and not b.stored and not b.held and not b.hand_carried and not b.portal_pending() and not b.in_stasis() and not b.freeze and b.frozen<=0. and b.hp>0 and bool(b.get_parameter("alive")) and b.is_visible_in_tree()
func _fit(b:Node3D)->Dictionary:
	# Fit the actual mesh parts in species-model space. A full diagonal
	# sphere makes the tail look like three fox widths of empty water from
	# the front. A gently rounded ellipsoid encloses the same complete body.
	var found:=false;var bounds:=AABB()
	var points:=PackedVector3Array()
	var stack:Array[Node]=[b.model]
	while not stack.is_empty():
		var n:Node=stack.pop_back()
		for c in n.get_children():stack.append(c)
		if not n is MeshInstance3D or not n.is_visible_in_tree() or n.mesh==null:continue
		var local:Transform3D=b.model.global_transform.affine_inverse()*n.global_transform
		for i in 8:
			var p:Vector3=local*n.mesh.get_aabb().get_endpoint(i);points.append(p)
			if not found:bounds=AABB(p,Vector3.ZERO);found=true
			else:bounds=bounds.expand(p)
	if not found:bounds=AABB(Vector3(-.32,0,-.32),Vector3(.64,.74,.64))
	bounds=bounds.grow(.062)
	var center:=bounds.get_center()
	var half:Vector3=(bounds.size*.5).max(Vector3.ONE*.10)
	var fit:=1.
	for p in points:fit=maxf(fit,((p-center)/half).length())
	half*=fit+.07
	# Preserve a naturally rounded water volume instead of a tight pill.
	var roundness:=maxf(half.x,half.y)*.87
	half.x=maxf(half.x,roundness);half.y=maxf(half.y,roundness)
	half.z=maxf(half.z,maxf(half.x,half.y)*.87)
	return {"center":center,"half":half}
func _capture(b:Node)->bool:
	if not _eligible(b) or bubbles.has(b.get_instance_id()) or bubbles.size()>=MAX_BUBBLES:return false
	# Keep the real capsule clear along upward travel; if there isn't room
	# even for the first rise, water splashes instead of locking the victim.
	if not b.can_place(b.global_position+Vector3.UP*.18,b.size_current):return false
	var envelope:=_fit(b)
	var visual:=Node3D.new();visual.name="WaterBubble";add_child(visual)
	var mesh:=_surface(visual,sphere,.135)
	visual.global_transform=Transform3D(b.model.global_basis,b.model.to_global(envelope.center))
	mesh.scale=envelope.half
	b.set_meta("water_bubble",true)
	var target_y:float=b.global_position.y+clampf(.78*b.size_current,.45,1.10)
	bubbles[b.get_instance_id()]={"body":b,"node":visual,"mesh":mesh,"age":0.,"damage":DAMAGE_INTERVAL,"epoch":b.local_history_epoch,"stage":_stage(),"height":target_y,"origin":b.global_position,"center":envelope.center,"half":envelope.half}
	game.last_spell_contact=b.entity_id
	return true
func _drop(id:int):
	var entry:Dictionary=bubbles[id]
	var b:Node=entry.body
	if is_instance_valid(b) and b.has_meta("water_bubble"):b.remove_meta("water_bubble")
	if is_instance_valid(entry.node):entry.node.hide();entry.node.queue_free()
	bubbles.erase(id)
func _step_bubble(id:int,dt:float):
	var e:Dictionary=bubbles[id];var b:Node=e.body
	if not _eligible(b) or e.epoch!=b.local_history_epoch or e.stage!=_stage():_drop(id);return
	e.age+=dt
	if e.age>=BUBBLE_TIME:_new_splash(e.node.global_position,Vector3.UP);_drop(id);return
	# Actual gravity compensation plus a critically damped velocity target,
	# not gravity parameter hijacking. The solver still owns intersections.
	var velocity:Vector3=b.sim_velocity()
	var rise:=smoothstep(0.,.48,float(e.age))
	var target:float=lerpf(e.origin.y,e.height,rise)
	if target>b.global_position.y+.06 and not b.can_place(b.global_position+Vector3.UP*.09,b.size_current):
		# A ceiling or another body interrupts rather than forcing passage.
		_drop(id);return
	var gravity:float=float(ProjectSettings.get_setting("physics/3d/default_gravity",19.))*float(b.get_parameter("gravity_scale"))*b.gravity_multiplier
	var y_accel:=clampf((target-b.global_position.y)*24.-velocity.y*9.+gravity,-32.,maxf(32.,minf(gravity+22.,100.)))
	var horizontal:Vector3=Vector3(e.origin.x-b.global_position.x,0.,e.origin.z-b.global_position.z)*12.-Vector3(velocity.x,0.,velocity.z)*6.
	b.sim_force((horizontal.limit_length(12.)+Vector3.UP*y_accel)*b.mass)
	e.damage-=dt
	while e.damage<=0.:
		e.damage+=DAMAGE_INTERVAL;b.damage(1)
	if not _eligible(b):_drop(id);return
	e.node.global_transform=Transform3D(b.model.global_basis,b.model.to_global(e.center))
	var reveal:=lerpf(.84,1.,smoothstep(0.,.18,float(e.age)))
	var wobble:=sin(float(e.age)*7.)*.025
	e.mesh.scale=Vector3(1.+wobble,1.-wobble*.55,1.+wobble)*e.half*reveal
	_signal(e.mesh,e.age,smoothstep(0.,.15,float(e.age))*smoothstep(0.,.22,BUBBLE_TIME-float(e.age)))
func _begin_stream():
	stream=Node3D.new();stream.name="WaterCurrent";add_child(stream)
	stream_mesh=_surface(stream,jet,.81,true);stream_stage=_stage();stream_age=0.;stream_t=0.
	beads.clear()
	for i in 20:
		var m:=_surface(stream,sphere,.64);beads.append(m)
func channel(start:Vector3,axis:Vector3,end:Vector3,hit:Dictionary,dt:float,pulse:bool):
	if not start.is_finite() or not axis.is_finite() or not end.is_finite():stop_channel();return
	if not is_instance_valid(stream):_begin_stream()
	if stream_stage!=_stage():stop_channel();_begin_stream()
	var normal:=axis.normalized();var length:=maxf(.015,start.distance_to(end))
	stream.global_position=start;stream.global_basis=Basis(Quaternion(Vector3.BACK,normal))
	stream_age+=dt;stream_t+=dt*2.7
	var width:=.155*lerpf(.4,1.,smoothstep(0.,.12,stream_age))
	stream_mesh.scale=Vector3(width,width,length)
	_signal(stream_mesh,stream_t)
	for i in beads.size():
		var m:=beads[i];var t:=fposmod(float(i)/beads.size()+stream_t,1.)
		var angle:=float(i)*2.399
		var offset:=width*(.72+1.05*t)*(.95+.22*sin(float(i)*2.399+stream_t*.9))
		m.position=Vector3(cos(angle)*offset,sin(angle)*offset,t*length)
		var r:=.035+float(i%4)*.009;m.scale=Vector3(r,r,r*(1.15+.42*t))
		_signal(m,stream_t,smoothstep(0.,.15,t)*smoothstep(0.,.12,1.-t))
	if pulse and not hit.is_empty():
		var b:Node=hit.get("collider")
		if _eligible(b):
			b.sim_impulse(normal*.34*b.mass);game.last_spell_contact=b.entity_id
		_new_splash(end,normal)
func stop_channel():
	if is_instance_valid(stream):stream.hide();stream.queue_free()
	stream=null;stream_mesh=null;beads.clear()
func tick(sim_dt:float):
	if sim_dt<=0.:return
	for i in range(shots.size()-1,-1,-1):
		var s:Dictionary=shots[i]
		if s.stage!=_stage():s.root.queue_free();shots.remove_at(i);continue
		var delta:Vector3=s.axis*minf(SPEED*sim_dt,float(s.left))
		var hit:=_sweep(s.pos,delta)
		s.age+=sim_dt;s.left-=delta.length()
		if not hit.is_empty() or s.left<=.001:
			if not hit.is_empty():
				var b:Node=hit.collider
				_capture(b);_new_splash(hit.position,s.axis)
			else:_new_splash(s.pos+delta,s.axis)
			s.root.queue_free();shots.remove_at(i);continue
		s.pos+=delta;s.root.global_position=s.pos
		_signal(s.head,s.age)
		for j in s.tail.size():
			var m:MeshInstance3D=s.tail[j];m.position=Vector3(sin(s.age*12.+j)*.025,cos(s.age*8.+j)*.022,-.19-.11*j)
			_signal(m,s.age,1.-float(j)*.19)
	for id in bubbles.keys():_step_bubble(id,sim_dt)
	if is_instance_valid(stream) and stream_stage!=_stage():stop_channel()
	for i in range(splashes.size()-1,-1,-1):
		var sp:Dictionary=splashes[i];sp.age+=sim_dt
		if sp.age>=.46:sp.root.queue_free();splashes.remove_at(i);continue
		for d in sp.drops:
			var m:MeshInstance3D=d.node;var t:float=sp.age
			m.position=d.velocity*t-Vector3.UP*1.35*t*t
			m.scale=d.base*lerpf(1.,.25,t/.46);_signal(m,t,smoothstep(0.,.19,.46-t))
func _exit_tree():
	for id in bubbles.keys():
		var b:Node=bubbles[id].body
		if is_instance_valid(b) and b.has_meta("water_bubble"):b.remove_meta("water_bubble")
