extends Node3D
## Visual status indicator of the existing actual burning timer. This node
## never causes damage, writes creature state or creates a collision object.
const MATERIAL=preload("res://mechanics/fauna_burn_smoke.gdshader")
const MAX_PUFFS:=7
const Flame=preload("res://mechanics/fire_gas_volume.gd")
var body:Node3D
var player_source:Node # Optional actual Luna controller, no duplicate body
var pool:Array[MeshInstance3D]=[]
var puffs:Array[Dictionary]=[]
var emission:=0.
var serial:=0
var shape:SphereMesh
var flame:MeshInstance3D
var tint_material:ShaderMaterial
var flame_age:=0.
var burn_glow:=0.
func _ready():
	body=get_parent() as Node3D
	shape=SphereMesh.new();shape.radius=.5;shape.height=1.;shape.radial_segments=18;shape.rings=12
	flame=Flame.new();flame.name="BurningFlame";add_child(flame);flame.top_level=true;flame.setup(0)
func _mesh(index:int)->MeshInstance3D:
	if index<pool.size():return pool[index]
	var n:=MeshInstance3D.new();n.mesh=shape
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m:=ShaderMaterial.new();m.shader=MATERIAL;n.material_override=m
	add_child(n);n.top_level=true;pool.append(n);return n
func _player()->bool:return is_instance_valid(player_source)
func _size()->float:return float(player_source.world.hero_state_for(body).physical_size) if _player() else float(body.size_current)
func _pace()->float:return float(player_source.world.hero_pace(body)) if _player() else float(body.time_pace)
func _paint_glow(value:float):
	if _player():return
	var paint:ShaderMaterial=body.model.sculpt.paint if is_instance_valid(body.model) and "sculpt" in body.model else null
	if tint_material!=paint and is_instance_valid(tint_material):tint_material.set_shader_parameter("burn_tint",0.)
	tint_material=paint
	if is_instance_valid(paint):paint.set_shader_parameter("burn_tint",value)
func _show_flame(active:bool,dt:float):
	burn_glow=move_toward(burn_glow,1. if active else 0.,dt*(12. if active else 9.))
	_paint_glow(burn_glow)
	if burn_glow<.01:
		flame.hide();flame.drawable=false;return
	flame_age+=dt
	var size:float=_size()
	var camera:=get_viewport().get_camera_3d()
	var behind:Vector3=-camera.global_basis.z if is_instance_valid(camera) else Vector3.FORWARD
	behind.y=0.;behind=behind.normalized()
	var side:Vector3=behind.cross(Vector3.UP).normalized()
	# Anchored behind the living silhouette, not floating over its face.
	var a:Vector3=body.global_position+(behind*.26+Vector3.UP*.015+side*.045)*size
	var height:float=1.05 if _player() else .93 if body.species=="fox" else .82
	var b:Vector3=a+Vector3.UP*height*size
	flame.present(a,b,flame_age,burn_glow,false,1.05 if _player() else 1.85)
func clear_smoke():
	burn_glow=0.;_paint_glow(0.)
	if is_instance_valid(flame):flame.hide();flame.drawable=false
	puffs.clear();emission=0.
	for n in pool:n.hide()
func _process(real_dt:float):
	if not is_instance_valid(body):return
	var hidden:bool=(player_source.world.hero_state_for(body)==null or not body.visible or not player_source.world.hero_state_for(body).model_for(body).visible or player_source.world.hero_in_transit(body)) if _player() else (body.stored or body.portal_in_transit or not body.visible)
	if hidden:clear_smoke();return
	var dt:=clampf(real_dt*_pace(),0.,.10)
	var active:bool=body.has_meta("alchemy_burn_active") or (not _player() and body.burned>0.)
	_show_flame(active,dt)
	if active:
		emission+=dt
		if puffs.is_empty() and emission<.13:emission=.13
		while emission>=.13:
			emission-=.13;serial+=1
			if puffs.size()>=MAX_PUFFS:puffs.pop_front()
			var seed:=float(serial)*2.399
			var size:float=_size()
			var height:=1.22 if _player() else .78 if body.species=="fox" else .59 if body.species=="turtle" else .54
			var offset:=Vector3(cos(seed)*.08,height,sin(seed)*.08)*size
			var velocity:=Vector3(cos(seed)*.07,.42+sin(seed)*.06,sin(seed)*.07)*size
			puffs.append({"pos":body.global_position+offset,"vel":velocity,"age":0.,"life":.60+.12*sin(seed),"scale":size,"seed":seed})
	else:emission=0.
	for i in range(puffs.size()-1,-1,-1):
		var p:Dictionary=puffs[i];p.age=float(p.age)+dt
		if not active:p.age=float(p.age)+real_dt*.7 # existing puffs disperse promptly when the real burn ends
		if p.age>=p.life:puffs.remove_at(i);continue
		p.pos=(p.pos as Vector3)+(p.vel as Vector3)*dt
	for i in puffs.size():
		var p:Dictionary=puffs[i];var u:=clampf(float(p.age)/float(p.life),0.,1.)
		var d:=float(p.scale)*lerpf(.085,.245,smoothstep(.0,1.,u))
		var n:=_mesh(i)
		n.global_transform=Transform3D(Basis(Vector3.UP,float(p.seed)+u).scaled(Vector3(d,d*.87,d)),p.pos)
		var m:=n.material_override as ShaderMaterial
		m.set_shader_parameter("morph",float(p.seed)+float(p.age)*2.)
		m.set_shader_parameter("opacity",smoothstep(.0,.14,u)*(1.-smoothstep(.54,1.,u))*.72)
		n.show()
	for i in range(puffs.size(),pool.size()):pool[i].hide()
