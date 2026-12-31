extends Node3D
## Visual status indicator of the existing actual burning timer. This node
## never causes damage, writes creature state or creates a collision object.
const MATERIAL=preload("res://mechanics/fauna_burn_smoke.gdshader")
const MAX_PUFFS:=7
var body:RigidBody3D
var pool:Array[MeshInstance3D]=[]
var puffs:Array[Dictionary]=[]
var emission:=0.
var serial:=0
var shape:SphereMesh
func _ready():
	body=get_parent() as RigidBody3D
	shape=SphereMesh.new();shape.radius=.5;shape.height=1.;shape.radial_segments=18;shape.rings=12
func _mesh(index:int)->MeshInstance3D:
	if index<pool.size():return pool[index]
	var n:=MeshInstance3D.new();n.mesh=shape
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m:=ShaderMaterial.new();m.shader=MATERIAL;n.material_override=m
	add_child(n);n.top_level=true;pool.append(n);return n
func clear_smoke():
	puffs.clear();emission=0.
	for n in pool:n.hide()
func _process(real_dt:float):
	if not is_instance_valid(body):return
	if body.stored or body.portal_in_transit or not body.visible:
		clear_smoke();return
	var dt:=clampf(real_dt*float(body.time_pace),0.,.10)
	var active:bool=body.burned>0.
	if active:
		emission+=dt
		if puffs.is_empty() and emission<.13:emission=.13
		while emission>=.13:
			emission-=.13;serial+=1
			if puffs.size()>=MAX_PUFFS:puffs.pop_front()
			var seed:=float(serial)*2.399
			var size:float=body.size_current
			var height:=.61 if body.species=="fox" else .45 if body.species=="turtle" else .40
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
