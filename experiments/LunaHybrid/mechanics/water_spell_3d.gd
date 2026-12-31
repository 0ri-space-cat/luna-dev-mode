extends Node3D
## Actual short projectile and bounded hydrodynamic effect. A bubble is
## transient forces + a visible shell around the same living body, never
## another body, a teleport or a replacement for its parameter record.
const Fox=preload("res://mechanics/fox_body.gd")
const WaterShader=preload("res://mechanics/water_surface_3d.gdshader")
const BubbleShader=preload("res://mechanics/water_bubble_cel_3d.gdshader")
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
var bubble_sphere:SphereMesh
var jet:ImmediateMesh
var ball_shape:SphereShape3D
func setup(owner:Node):
	game=owner
	sphere=SphereMesh.new();sphere.radius=1.;sphere.height=2.;sphere.radial_segments=40;sphere.rings=20
	bubble_sphere=SphereMesh.new();bubble_sphere.radius=1.;bubble_sphere.height=2.;bubble_sphere.radial_segments=64;bubble_sphere.rings=32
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
	# Real round continuous core widens from the nozzle and disperses into
	# fast detached water droplets. No wandering central ribbon or bulb.
	var m:=ImmediateMesh.new();m.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings:Array[PackedVector3Array]=[]
	const ALONG:=80
	const AROUND:=48
	for i in ALONG+1:
		var t:=float(i)/ALONG
		var grow:=lerpf(.36,1.,smoothstep(0.,.20,t))
		var cap:=lerpf(1.,.08,smoothstep(.77,1.,t))
		var r:=grow*cap
		var ring:=PackedVector3Array()
		for j in AROUND:
			var a:=TAU*float(j)/AROUND;ring.append(Vector3(cos(a)*r,sin(a)*r,t))
		rings.append(ring)
	for i in ALONG:
		for j in AROUND:
			var k:=(j+1)%AROUND
			for p:Vector3 in [rings[i][j],rings[i+1][j],rings[i+1][k],rings[i][j],rings[i+1][k],rings[i][k]]:
				m.surface_set_normal(Vector3(p.x,p.y,0.).normalized());m.surface_add_vertex(p)
	# Fully closed, rounded ends rather than a pipe opening.
	for j in AROUND:
		var k:=(j+1)%AROUND
		for p:Vector3 in [Vector3.ZERO,rings[0][j],rings[0][k]]:
			m.surface_set_normal(Vector3.FORWARD);m.surface_add_vertex(p)
		for p:Vector3 in [Vector3.BACK,rings[ALONG][k],rings[ALONG][j]]:
			m.surface_set_normal(Vector3.BACK);m.surface_add_vertex(p)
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
	var root:=Node3D.new();root.name="WaterOrb";add_child(root);root.global_position=start
	# One rounded water orb: same bright drawn rim as the real bubble,
	# with a denser blue interior. Its visible radius matches the swept
	# collision sphere; there is no elongated head or rocket-like tail.
	var head:=MeshInstance3D.new();head.mesh=bubble_sphere;head.scale=Vector3.ONE*RADIUS
	var material:=ShaderMaterial.new();material.shader=BubbleShader
	material.set_shader_parameter("fill_alpha",.87)
	material.set_shader_parameter("fill_tint",Vector3(.34,.79,.96))
	head.material_override=material;head.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;root.add_child(head)
	var tail:Array[MeshInstance3D]=[]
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
func _geometry(b:Node3D)->Array[Dictionary]:
	# Actual sculpt vertices, not the diagonal of an oversized box.
	# Meshes are authored part geometry and jaw/tail/feet can move later.
	var result:Array[Dictionary]=[]
	var stack:Array[Node]=[b.model]
	while not stack.is_empty():
		var n:Node=stack.pop_back()
		for c in n.get_children():stack.append(c)
		if not n is MeshInstance3D or n.mesh==null:continue
		var points:=PackedVector3Array()
		for i in n.mesh.get_surface_count():
			var a:Array=n.mesh.surface_get_arrays(i)
			if not a.is_empty() and a[Mesh.ARRAY_VERTEX] is PackedVector3Array:points.append_array(a[Mesh.ARRAY_VERTEX])
		if points.is_empty():
			for i in 8:points.append(n.mesh.get_aabb().get_endpoint(i))
		result.append({"node":n,"points":points,"box":n.mesh.get_aabb()})
	return result
func _fit(b:Node3D,geometry:Array[Dictionary])->Dictionary:
	# Ritter's bounded enclosing sphere from real posed vertices. A
	# second exact pass ensures no sampled point is outside; there is no
	# oval scale, including when the fox turns sideways under the camera.
	var all:=PackedVector3Array()
	var inv:Transform3D=b.model.global_transform.affine_inverse()
	for part in geometry:
		var n:MeshInstance3D=part.node
		if not is_instance_valid(n) or not n.is_visible_in_tree():continue
		var t:Transform3D=inv*n.global_transform
		for p:Vector3 in part.points:all.append(t*p)
	if all.is_empty():
		for i in 8:all.append(AABB(Vector3(-.32,0,-.32),Vector3(.64,.74,.64)).get_endpoint(i))
	var a:Vector3=all[0];var far:=a;var dist:=0.
	for p in all:
		var d:=p.distance_squared_to(a)
		if d>dist:dist=d;far=p
	a=far;dist=0.
	for p in all:
		var d:=p.distance_squared_to(a)
		if d>dist:dist=d;far=p
	var center:Vector3=(a+far)*.5
	var radius:float=sqrt(dist)*.5
	for p in all:
		var d:=center.distance_to(p)
		if d>radius:
			var extra:=(d-radius)*.5
			center+=(p-center)*(extra/maxf(d,.0001))
			radius+=extra
	for p in all:radius=maxf(radius,center.distance_to(p))
	return {"center":center,"radius":radius}
func _required_radius(b:Node3D,geometry:Array[Dictionary],center:Vector3,seed:float)->float:
	# Per-frame articulated-pose check. Fast reject each part's posed box
	# when inside the sphere; only boundary parts need their real vertex
	# scan. Radius is always enough for all visible geometry.
	var inv:Transform3D=b.model.global_transform.affine_inverse()
	var r:=seed
	for part in geometry:
		var n:MeshInstance3D=part.node
		if not is_instance_valid(n) or not n.is_visible_in_tree():continue
		var t:Transform3D=inv*n.global_transform
		var upper:=0.
		for i in 8:upper=maxf(upper,center.distance_to(t*part.box.get_endpoint(i)))
		if upper<=r:continue
		if part.has("last_transform") and t.is_equal_approx(part.last_transform):
			r=maxf(r,float(part.last_radius));continue
		var actual:=0.
		for p:Vector3 in part.points:actual=maxf(actual,center.distance_to(t*p))
		part.last_transform=t;part.last_radius=actual
		r=maxf(r,actual)
	return r
func _bubble_scale(b:Node3D)->float:
	return maxf(b.model.global_basis.x.length(),maxf(b.model.global_basis.y.length(),b.model.global_basis.z.length()))
func _bubble_visual(entry:Dictionary):
	var b:Node3D=entry.body
	var radius:float=entry.radius*_bubble_scale(b)+.045*b.size_current
	entry.node.global_transform=Transform3D(Basis.IDENTITY,b.model.to_global(entry.center))
	entry.mesh.scale=Vector3.ONE*radius
func _capture(b:Node)->bool:
	if not _eligible(b) or bubbles.has(b.get_instance_id()) or bubbles.size()>=MAX_BUBBLES:return false
	# Keep the real capsule clear along upward travel; if there isn't room
	# even for the first rise, water splashes instead of locking the victim.
	if not b.can_place(b.global_position+Vector3.UP*.18,b.size_current):return false
	var geometry:=_geometry(b)
	var envelope:=_fit(b,geometry)
	var visual:=Node3D.new();visual.name="WaterBubble";add_child(visual)
	var mesh:=MeshInstance3D.new();mesh.mesh=bubble_sphere
	var material:=ShaderMaterial.new();material.shader=BubbleShader
	mesh.material_override=material;mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;visual.add_child(mesh)
	b.set_meta("water_bubble",true)
	var target_y:float=b.global_position.y+clampf(.78*b.size_current,.45,1.10)
	bubbles[b.get_instance_id()]={"body":b,"node":visual,"mesh":mesh,"age":0.,"damage":DAMAGE_INTERVAL,"epoch":b.local_history_epoch,"stage":_stage(),"height":target_y,"origin":b.global_position,"center":envelope.center,"radius":envelope.radius,"geometry":geometry,"model":b.model}
	_bubble_visual(bubbles[b.get_instance_id()])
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
	# A live size edit changes the radius uniformly. Changes of body
	# sculpt or animated pose are rechecked against real mesh vertices.
	if e.model!=b.model:
		e.model=b.model;e.geometry=_geometry(b)
		var fit:=_fit(b,e.geometry);e.center=fit.center;e.radius=fit.radius
	e.radius=_required_radius(b,e.geometry,e.center,maxf(.02,float(e.radius)-dt*.18))
	_bubble_visual(e)
	_signal(e.mesh,e.age,smoothstep(0.,.12,float(e.age))*smoothstep(0.,.16,BUBBLE_TIME-float(e.age)))

func _begin_stream():
	stream=Node3D.new();stream.name="WaterCurrent";add_child(stream)
	stream_mesh=_surface(stream,jet,.86,true);stream_stage=_stage();stream_age=0.;stream_t=0.
	beads.clear()
	for i in 32:
		var m:=_surface(stream,sphere,.77);beads.append(m)
func channel(start:Vector3,axis:Vector3,end:Vector3,hit:Dictionary,dt:float,pulse:bool):
	if not start.is_finite() or not axis.is_finite() or not end.is_finite():stop_channel();return
	if not is_instance_valid(stream):_begin_stream()
	if stream_stage!=_stage():stop_channel();_begin_stream()
	var normal:=axis.normalized();var length:=maxf(.015,start.distance_to(end))
	stream.global_position=start;stream.global_basis=Basis(Quaternion(Vector3.BACK,normal))
	stream_age+=dt;stream_t+=dt*2.7
	var width:=.172*lerpf(.4,1.,smoothstep(0.,.12,stream_age))
	# A tiny free droplet at the front stays inside the actual reach.
	stream_mesh.scale=Vector3(width,width,length*.952)
	_signal(stream_mesh,stream_t)
	for i in beads.size():
		var m:=beads[i]
		if i==0:
			var tip_radius:=minf(.035,length*.020)
			m.position=Vector3(width*.28*sin(stream_t*4.1),width*.22*cos(stream_t*4.2),length*.979)
			m.scale=Vector3(tip_radius,tip_radius,tip_radius*1.5);_signal(m,stream_t,.82);continue
		# Each droplet is emitted in a stable direction, advects
		# downstream and progressively fans away, rather than orbiting.
		var t:=fposmod(float(i)*.618033+stream_t*(1.12+.11*float(i%5)),1.)*.98
		var angle:=float(i)*2.399
		var spread:=.35+.32*float(i%7)
		var offset:=width*(.39+spread*pow(t,1.4))
		m.position=Vector3(cos(angle)*offset,sin(angle)*offset-.17*t*t,t*length)
		var r:=(.016+float(i%5)*.006)*lerpf(1.,.65,t)
		m.scale=Vector3(r,r,r*(1.6+1.4*float(i%3)/2.))
		_signal(m,stream_t,smoothstep(.04,.18,t)*smoothstep(0.,.11,1.-t))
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
