extends Node3D
## F6 radial force, measured in the hybrid's calibrated world units.
const Stage=preload("res://world/hybrid_stage.gd")
const Fox=preload("res://mechanics/fox_body.gd")
const RADIUS:=150.*Stage.UNIT
const HEIGHT:=44.*Stage.UNIT
const MASS_LIMIT:=4.
const VELOCITY_LIMIT:=210.*Stage.UNIT
const FLASH_SECONDS:=.48
var gameplay:Node
var world:Node3D
var last_hits:Array[String]=[]
var visual:MeshInstance3D
var material:ShaderMaterial
var flash:MeshInstance3D
var flash_material:StandardMaterial3D
var age:=FLASH_SECONDS
func setup(g:Node):
	gameplay=g;world=g.world
	visual=MeshInstance3D.new();visual.name="NovaWave"
	var torus:=TorusMesh.new();torus.inner_radius=.83;torus.outer_radius=1.;torus.rings=48;torus.ring_segments=12
	visual.mesh=torus;visual.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material=ShaderMaterial.new();material.shader=preload("res://mechanics/supernova_3d.gdshader")
	visual.material_override=material;add_child(visual);visual.hide()
	flash=MeshInstance3D.new();flash.name="NovaFlash";flash.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var orb:=SphereMesh.new();orb.radius=.18;orb.height=.36;orb.radial_segments=32;orb.rings=16;flash.mesh=orb
	flash_material=StandardMaterial3D.new();flash_material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;flash_material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;flash_material.albedo_color=Color(1.,.96,.68,.85)
	flash.material_override=flash_material;add_child(flash);flash.hide()
func eligible()->bool:
	return gameplay.wands.can_cast_profile_spell(10) and gameplay.eyes_open() and not gameplay.modal() and not gameplay.portals.player_transit.active()
func _impulse(at:Vector3,body:PhysicsBody3D,center:Vector3,mass:float,power:int)->Vector3:
	if mass>MASS_LIMIT or (at.x>20.)!=(body.global_position.x>20.):return Vector3.ZERO
	var flat:=Vector3(center.x-at.x,0.,center.z-at.z)
	var distance:=flat.length()
	if distance<.00001 or distance>RADIUS or absf(center.y-at.y)>HEIGHT:return Vector3.ZERO
	var q:=PhysicsRayQueryParameters3D.create(at,center,1|2);q.exclude=[world.player.get_rid(),body.get_rid()]
	if not world.get_world_3d().direct_space_state.intersect_ray(q).is_empty():return Vector3.ZERO
	var force:=16.*float(power)*Stage.UNIT*lerpf(1.,.25,distance/RADIUS)
	return flat.normalized()*minf(force,mass*VELOCITY_LIMIT)
func release(power:int)->bool:
	if not eligible() or not gameplay.script_recovery.reserve_supernova():return false
	last_hits.clear()
	var at:Vector3=world.player.global_position+Vector3.UP*(10.*Stage.UNIT)
	for body in gameplay.foxes.values():
		if not is_instance_valid(body) or body.stored or body.held or body.portal_pending() or not body.visible or body.freeze or body.frozen>0. or body.in_stasis():continue
		var center:Vector3=body.global_position+Vector3.UP*(body.collider.shape.height*.55)
		var impulse:=_impulse(at,body,center,body.mass,power)
		if impulse.is_zero_approx():continue
		body.sim_impulse(impulse);last_hits.append(body.entity_id)
	for id in gameplay.inventory.records:
		var r:Dictionary=gameplay.inventory.records[id]
		if r.carried or not is_instance_valid(r.body) or not r.body.visible or r.body.freeze:continue
		var b:RigidBody3D=r.body
		var impulse:=_impulse(at,b,b.global_position,b.mass,power)
		if impulse.is_zero_approx():continue
		b.apply_central_impulse(impulse*float(r.pace));last_hits.append(id)
	# Clones use a CharacterBody with no mass parameter in this prototype;
	# no fictitious impulse or mass is assigned to them.
	visual.global_position=at;flash.global_position=at+Vector3.UP*.13;age=0.;visual.show();flash.show();tick(0.)
	return true
func tick(sim_dt:float):
	if age>=FLASH_SECONDS:return
	age=minf(FLASH_SECONDS,age+sim_dt)
	var t:=age/FLASH_SECONDS
	visual.scale=Vector3.ONE*(RADIUS*lerpf(.12,1.,t))
	visual.scale.y*=.72
	flash.scale=Vector3.ONE*lerpf(1.3,3.8,smoothstep(0.,.42,t))
	flash_material.albedo_color.a=.84*pow(1.-smoothstep(0.,.52,t),1.6)
	flash.visible=t<.52
	material.set_shader_parameter("progress",t)
	if age>=FLASH_SECONDS:visual.hide();flash.hide()
