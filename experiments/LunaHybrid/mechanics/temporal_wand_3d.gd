extends Node3D
## Single real local-time suspension, tied to the physical wand's own F6 profile.
## TIME_ECHO remains locked until the 3D world has authoritative snapshot history.
const Stage=preload("res://world/hybrid_stage.gd")
const Lake=preload("res://world/lake_stage.gd")
var world:Node3D
var gameplay:Node
var active:Node3D
var visual:Node3D
var duration:=0.
func setup(w:Node3D,g:Node):
	world=w;gameplay=g;name="TemporalWand"
func supports_stasis()->bool:return is_instance_valid(world)
func _eligible(body:Node3D)->bool:
	if not is_instance_valid(body) or not body.visible or not body.has_method("begin_magic_stasis"):return false
	if body is RigidBody3D:
		if not gameplay.foxes.has(body.entity_id) or gameplay.foxes[body.entity_id]!=body:return false
		if body.stored or body.held or body.portal_pending() or not bool(body.get_parameter("alive")):return false
		if gameplay.capsule_flight.get("body")==body:return false
	elif not is_instance_valid(world.lake) or not world.lake.clones.has(body.entity_id) or world.lake.clones[body.entity_id]!=body or body.portal_in_transit or body.action=="BIRTH":return false
	var stage:Node3D=world.lake.cave if body.global_position.x>20. else world.stage
	if is_instance_valid(stage) and stage.in_water(body.global_position):return false
	return true
func cast_stasis(screen:Vector2)->bool:
	if is_instance_valid(active) and active.in_stasis():return false
	if gameplay.active_tool!="wand" or not gameplay.tool_is_carried("wand") or not gameplay.eyes_open() or gameplay.modal() or gameplay.portals.player_transit.active():return false
	var wand:Node=gameplay.wands
	if not wand.can_cast_profile_spell(7) or wand.legacy_preview or gameplay.spell!=7:return false
	if not screen.is_finite() or not world.get_viewport().get_visible_rect().has_point(screen) or gameplay.hud.is_pointer_over_ui(screen):return false
	if gameplay.mana<16. or float(gameplay.cooldowns.get(7,0.))>0.:return false
	var hit:Dictionary=gameplay.cursor_ray(screen)
	var body:Node3D=hit.get("collider") as Node3D
	if not _eligible(body) or body.in_stasis():return false
	var from:Vector3=world.player.global_position
	if (from.x>20.)!=(body.global_position.x>20.):return false
	var source:Vector2=world.stage.source_point(Vector3(from.x,0.,from.z))
	var target:Vector2=world.stage.source_point(Vector3(body.global_position.x,0.,body.global_position.z))
	if Vector2(source.distance_to(target),absf(from.y-body.global_position.y)/Stage.UNIT).length()>150.:return false
	var req:=PhysicsRayQueryParameters3D.create(from+Vector3.UP*.43,hit.position,1|8)
	req.exclude=[world.player.get_rid(),body.get_rid()]
	if not world.get_world_3d().direct_space_state.intersect_ray(req).is_empty():return false
	duration=float(wand.magic.power(7))
	if not body.begin_magic_stasis(duration):return false
	active=body;gameplay.mana-=16.;gameplay.cooldowns[7]=6.;gameplay.releases+=1
	gameplay.last_spell_contact=body.entity_id;gameplay.click_goal=Vector3.INF;gameplay.show_tool(hit.position)
	_build_visual(body)
	return true
func tick(real_dt:float):
	if not is_instance_valid(active):
		_clear();return
	if not _eligible(active) or not active.in_stasis():
		active.end_magic_stasis();_clear();return
	var rate:float=active.time_pace if active is RigidBody3D else gameplay.world_clock.simulation_scale()
	var remaining:float=active.magic_stasis_remaining-real_dt*rate
	if remaining<=0.:
		active.end_magic_stasis();_clear();return
	active.magic_stasis_remaining=remaining
	if is_instance_valid(visual):
		visual.global_position=active.global_position+Vector3.UP*.10
		var amount:=smoothstep(0.,.20,duration-remaining)*smoothstep(0.,.22,remaining)
		visual.scale=Vector3.ONE*maxf(.001,amount)
func _clear():
	active=null
	if is_instance_valid(visual):visual.queue_free()
	visual=null
func _build_visual(body:Node3D):
	visual=Node3D.new();add_child(visual);visual.global_position=body.global_position+Vector3.UP*.10
	var radius:float=body.collider.shape.radius*1.35+.15
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color=Color("#b9a2ff");mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	var mesh:=ImmediateMesh.new();mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES,mat)
	for part in 3:
		for i in 18:
			var a:float=part*TAU/3.+.15+i*1.75/18.
			var b:float=a+1.75/18.
			for k in 6:
				var u:float=k*TAU/6.;var v:float=(k+1)*TAU/6.
				var p1:=_point(radius,a,u);var p2:=_point(radius,b,u);var p3:=_point(radius,b,v);var p4:=_point(radius,a,v)
				for p in [p1,p2,p3,p1,p3,p4]:mesh.surface_add_vertex(p)
	mesh.surface_end()
	var arc:=MeshInstance3D.new();arc.mesh=mesh;arc.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;visual.add_child(arc)
	for i in 12:
		var tick_mesh:=BoxMesh.new();tick_mesh.size=Vector3(.028,.018,.065 if i%3==0 else .035)
		var tick_node:=MeshInstance3D.new();tick_node.mesh=tick_mesh;tick_node.material_override=mat;tick_node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var a:float=i*TAU/12.;tick_node.position=Vector3(sin(a)*radius,0.,cos(a)*radius);tick_node.rotation.y=a;visual.add_child(tick_node)
func _point(radius:float,a:float,u:float)->Vector3:return Vector3(sin(a)*(radius+.011*cos(u)),.011*sin(u),cos(a)*(radius+.011*cos(u)))
