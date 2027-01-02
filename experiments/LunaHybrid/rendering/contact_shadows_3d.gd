extends Node3D
## Presentation only. Every sample is projected onto an actual dry supporting
## collider; never darken the authored backdrop, HUD or underlayer directly.
const SHADER=preload("res://rendering/contact_shadow_3d.gdshader")
const PROFILE_04:=Vector2(.44,.30)
# At the ordinary Luna jump apex (~.50 m), and well before the taller
# creature jump apex, the contact mark must be entirely absent.
const AIR_FADE_START:=.045
const AIR_FADE_END:=.44
const SMALL_ITEM_ALPHA:=.78
const SMALL_ITEM_FOOTPRINT:=.56
const SMALL_ITEM_EDGE:=.035
const RAYS:=16
var world:Node3D
var entries:Dictionary={}
var metrics:Dictionary={}
var seen:Dictionary={}
# Approved dynamic geometry profile. 0 retains the original contact 04
# comparison; fixed experiments 1–3 remain available for visual QA.
const DEFAULT_PHYSICAL_PROFILE:=4
var physical_profile:=DEFAULT_PHYSICAL_PROFILE
var physical_renderer:Node3D

func set_physical_profile(value:int):
	physical_profile=clampi(value,0,4)
	if physical_profile==0 and is_instance_valid(physical_renderer):physical_renderer.suspend()

func setup(w:Node3D):
	world=w

func update():
	if not is_instance_valid(world.gameplay):return
	if physical_profile>0:
		if not is_instance_valid(physical_renderer):
			physical_renderer=preload("res://rendering/physical_mesh_shadows_3d.gd").new();add_child(physical_renderer);physical_renderer.setup(world,self)
		world.shadow.hide()
		for e:MeshInstance3D in entries.values():e.hide()
		metrics.clear()
		physical_renderer.present(physical_profile)
		return
	if is_instance_valid(physical_renderer) and physical_renderer.current_profile!=0:physical_renderer.suspend()
	seen.clear()
	if not world.contact_shadows_enabled or world.stage.underlayer_visible:
		world.shadow.hide()
		for e:MeshInstance3D in entries.values():e.hide()
		metrics.clear()
		return
	var g:Node=world.gameplay
	_cast("luna",world.player.global_position,Vector2(.31,.24)*world.physical_size,
		not world.player_outside and world.girl.is_visible_in_tree() and not g.portals.player_transit.active())
	for id in g.foxes:
		var b:RigidBody3D=g.foxes[id]
		if not is_instance_valid(b):continue
		var radius:float=b.collider.shape.radius
		var width:float=radius*1.35
		var length:float=radius*(1.9 if b.species=="fox" or b.species=="cat" else 1.4)
		_cast("fauna:"+id,b.global_position,Vector2(width,length),not b.stored and not b.hand_carried and not b.portal_pending() and b.model.is_visible_in_tree(),b.model.global_rotation.y)
		if entries.has("fauna:"+id):world.fox_shadows[id]=entries["fauna:"+id]
	for id in world.maples:
		var b:Node3D=world.maples[id]
		if is_instance_valid(b):_cast("tree:"+id,b.global_position,Vector2(.92,.62)*b.current_size,b.is_visible_in_tree())
	for id in world.lake.clones:
		var b:Node3D=world.lake.clones[id]
		if is_instance_valid(b):_cast("clone:"+id,b.global_position,Vector2(.31,.24)*b.body_size,not b.portal_in_transit and b.girl.is_visible_in_tree())
	for id in g.inventory.records:
		var r:Dictionary=g.inventory.records[id]
		_item("tool:"+id,r,not r.carried)
	for id in g.pockets.records:
		var r:Dictionary=g.pockets.records[id]
		_item("item:"+id,r,r.slot==-1)
	for key in entries.keys():
		if seen.has(key):continue
		if key=="luna":entries[key].hide()
		else:entries[key].queue_free();entries.erase(key)
		metrics.erase(key)
	for id in world.fox_shadows.keys():
		if not g.foxes.has(id):world.fox_shadows.erase(id)
		elif not is_instance_valid(world.fox_shadows[id]):world.fox_shadows.erase(id)

func _item(key:String,r:Dictionary,ground:bool):
	var b:RigidBody3D=r.get("body")
	var c:CollisionShape3D=r.get("collider")
	if not is_instance_valid(b) or not is_instance_valid(c) or not c.shape is BoxShape3D:return
	var half:Vector3=c.shape.size*.5
	var bounds:AABB=c.global_transform*AABB(-half,half*2.)
	var base:Vector3=bounds.get_center()
	base.y=bounds.position.y
	_cast(key,base,Vector2(bounds.size.x,bounds.size.z)*SMALL_ITEM_FOOTPRINT+Vector2.ONE*SMALL_ITEM_EDGE,ground and b.is_visible_in_tree() and not c.disabled,0.,SMALL_ITEM_ALPHA)

func _receiver(at:Vector3)->Dictionary:
	var query:=PhysicsRayQueryParameters3D.create(at+Vector3.UP*.15,at-Vector3.UP*2.7,1)
	var hit:=world.get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or hit.normal.y<.59:return {}
	var body:Node=hit.collider
	if not body is StaticBody3D:return {}
	var role:String=body.get_meta("structure_role","")
	if role not in ["floor","terrace"] and not body.has_meta("temporary_alchemy_support") and not body.has_meta("temporary_ice"):return {}
	if is_instance_valid(world.temporal_realm) and world.temporal_realm.realm.active and body==world.temporal_realm.realm.floor:return hit
	var stage:Node=world.lake.cave if hit.position.x>20. else world.lake.meadow
	if stage.liquid_contact(hit.position):return {}
	return hit

func _cast(key:String,feet:Vector3,radii:Vector2,active:bool,angle:=0.,opacity_scale:=1.):
	seen[key]=true
	var shade:MeshInstance3D=entries.get(key)
	if not active and not is_instance_valid(shade):return
	if not is_instance_valid(shade):
		if key=="luna":shade=world.shadow
		else:
			shade=MeshInstance3D.new();shade.name="PhysicalContactShadow";add_child(shade)
		var mat:=ShaderMaterial.new();mat.shader=SHADER;mat.render_priority=-2
		shade.material_override=mat;shade.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shade.hide();entries[key]=shade
	if not active:
		shade.hide();metrics.erase(key);return
	var center:=_receiver(feet)
	if center.is_empty():
		shade.hide();metrics.erase(key);return
	var point:Vector3=center.position
	var altitude:=maxf(0.,feet.y-point.y)
	var airborne:=smoothstep(AIR_FADE_START,AIR_FADE_END,altitude)
	var fade:=1.-airborne
	if altitude>=AIR_FADE_END:
		shade.hide();metrics.erase(key);return
	var spread:=1.-.60*airborne
	var radius:Vector2=radii*spread
	var profile:Vector2=PROFILE_04
	var mat:ShaderMaterial=shade.material_override
	mat.set_shader_parameter("strength",profile.x*opacity_scale*fade*lerpf(1.,.72,world.daylight.night_mix))
	mat.set_shader_parameter("core",profile.y)
	mat.set_shader_parameter("ink",Color("#1a2e47") if point.x>20. else Color("#263b23"))
	# No world transforms changed: world-space mesh vertices are local to the
	# shadow center. Reuse geometry until motion or support actually changes.
	var old:Dictionary=metrics.get(key,{})
	if old.is_empty() or point.distance_to(old.point)>.019 or radius.distance_to(old.radius)>.008 or absf(angle-old.angle)>.06 or old.rid!=center.rid or Engine.get_physics_frames()-int(old.frame)>8:
		var vertices:=PackedVector3Array()
		var uv:=PackedVector2Array()
		var rings:Array[Dictionary]=[]
		for i in RAYS:
			var a:=TAU*float(i)/RAYS
			var unit:=Vector2(cos(a),sin(a))
			var delta:Vector2=(unit*radius).rotated(-angle)
			var sample:=_receiver(Vector3(point.x+delta.x,point.y+.12,point.z+delta.y))
			var fraction:=1.
			# Shorten at a terrain edge rather than drawing over vegetation
			# and water. No triangle whose receiver falls off the support.
			for j in 4:
				if not sample.is_empty() and sample.rid==center.rid and absf(sample.position.y-point.y)<.22:break
				fraction*=.5
				sample=_receiver(Vector3(point.x+delta.x*fraction,point.y+.12,point.z+delta.y*fraction))
			if sample.is_empty() or sample.rid!=center.rid or absf(sample.position.y-point.y)>=.22:
				rings.append({"pos":Vector3.ZERO,"uv":Vector2(.5,.5)})
			else:rings.append({"pos":sample.position-point,"uv":Vector2(.5,.5)+unit*fraction*.5})
		for i in RAYS:
			var a:Dictionary=rings[i];var b:Dictionary=rings[(i+1)%RAYS]
			if a.pos==Vector3.ZERO or b.pos==Vector3.ZERO:continue
			# Test actual triangle interior too (concave banks).
			var probe:=_receiver(point+(a.pos+b.pos)/3.+Vector3.UP*.10)
			if probe.is_empty() or probe.rid!=center.rid:continue
			vertices.append_array(PackedVector3Array([Vector3.ZERO,a.pos,b.pos]))
			uv.append_array(PackedVector2Array([Vector2(.5,.5),a.uv,b.uv]))
		if vertices.is_empty():shade.hide();metrics.erase(key);return
		var arrays:Array=[];arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX]=vertices;arrays[Mesh.ARRAY_TEX_UV]=uv
		var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays);shade.mesh=mesh
		metrics[key]={"point":point,"radius":radius,"angle":angle,"rid":center.rid,"frame":Engine.get_physics_frames(),"fade":fade}
	else:metrics[key].fade=fade
	shade.global_position=point+Vector3.UP*.012
	shade.scale=Vector3.ONE
	shade.show()
