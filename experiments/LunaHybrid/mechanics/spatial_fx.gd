extends Node3D
## Short-lived real geometry for elemental spells and the capsule flash.
## The physical ray/rigid force is owned by playtest mechanics, not this effect.
const ElementArt=preload("res://mechanics/element_art_3d.gd")
const COLORS={
	0:Color("ff9454"),1:Color("8ad8ff"),2:Color("b1a2ff"),3:Color("44eccb"),
	4:Color("ff9ce6"),5:Color("77edff"),6:Color("ffe49a"),7:Color("b29aff"),
	8:Color("ffa7ea"),9:Color("91a2ff"),10:Color("ffbd69"),11:Color.WHITE,
	12:Color("ff8294"),13:Color("ffb454"),14:Color("37ceff"),15:Color("5ae59e")}
var constellation
var age:=0.
var duration:=-1.
var nodes:Array[MeshInstance3D]=[]
var beam_color:Color
var mode:=""
var pool:Array[MeshInstance3D]=[]
var used:=0
var pooling:=false
var elemental_art:Node3D
var elemental_kind:=-1
var beam_start:=Vector3.ZERO
var beam_end:=Vector3.ZERO
var launch:=Vector3.ZERO
var stopped_birth_extent:=0.
var impact_normal:=Vector3.ZERO
var contact_target:Node3D
var contact_local:=Vector3.ZERO
var contact_normal:=Vector3.UP
var contact_world:=Vector3.ZERO
var contact_world_normal:=Vector3.UP
func setup_art(camera:Camera3D):
	elemental_art=ElementArt.new();add_child(elemental_art);elemental_art.setup(camera)
static func _mat(color:Color)->StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color=color
	m.cull_mode=BaseMaterial3D.CULL_DISABLED
	return m
func orb(radius:float,color:Color,pos:Vector3=Vector3.ZERO)->MeshInstance3D:
	var n:MeshInstance3D
	if pooling and used<pool.size():
		n=pool[used]
	else:
		n=MeshInstance3D.new()
		var mesh:=SphereMesh.new();mesh.radius=.5;mesh.height=1.;mesh.radial_segments=18;mesh.rings=9
		n.mesh=mesh
		n.material_override=_mat(color);add_child(n)
		if pooling:pool.append(n)
	if pooling:used+=1
	n.visible=true;n.position=pos;n.basis=Basis.from_scale(Vector3.ONE*maxf(.001,radius*2.))
	(n.material_override as StandardMaterial3D).albedo_color=color
	return n
func ring(radius:float,color:Color,pos:Vector3=Vector3.ZERO)->MeshInstance3D:
	var n:=MeshInstance3D.new()
	var mesh:=TorusMesh.new();mesh.inner_radius=radius*.82;mesh.outer_radius=radius;mesh.rings=32;mesh.ring_segments=12
	n.mesh=mesh;n.material_override=_mat(color);n.position=pos;add_child(n)
	return n
func rod(a:Vector3,b:Vector3,r:float,color:Color)->MeshInstance3D:
	var n:MeshInstance3D
	if pooling and used<pool.size():
		n=pool[used]
	else:
		n=MeshInstance3D.new()
		var mesh:=CylinderMesh.new();mesh.top_radius=.37;mesh.bottom_radius=.5;mesh.height=1.;mesh.radial_segments=12
		n.mesh=mesh
		n.material_override=_mat(color);add_child(n)
		if pooling:pool.append(n)
	if pooling:used+=1
	n.visible=true;n.position=(a+b)*.5
	var rot:=Basis(Quaternion(Vector3.UP,(b-a).normalized())) if a.distance_to(b)>.001 else Basis.IDENTITY
	n.basis=rot.scaled_local(Vector3(r*2.,maxf(.001,a.distance_to(b)),r*2.))
	(n.material_override as StandardMaterial3D).albedo_color=color
	return n
func projectile(spell:int):
	mode="projectile"
	elemental_kind=spell
	launch=global_position
	if is_instance_valid(elemental_art) and spell in [0,1,2]:return
	beam_color=COLORS.get(spell,Color.WHITE)
	if spell==1:
		var outer:=MeshInstance3D.new()
		var mesh:=PrismMesh.new();mesh.size=Vector3(.14,.20,.14)
		outer.mesh=mesh;outer.material_override=_mat(beam_color)
		add_child(outer)
		orb(.055,Color("#d7f6ff"))
	elif spell==12:
		for i in 6:
			var c:=Color.from_hsv(float(i)/6.,.62,1.)
			orb(.038,c,Vector3(cos(i*TAU/6.)*.07,sin(i*TAU/6.)*.07,0.))
	else:
		orb(.075,beam_color)
		orb(.047,Color("#fff6c4" if spell==0 else "#ffffe6"))
		for i in 3:orb(.045-float(i)*.008,beam_color,Vector3(0.,0.,-.07-float(i)*.06))
func beam(spell:int,a:Vector3,b:Vector3):
	mode="beam"
	elemental_kind=spell;beam_start=a;beam_end=b
	if is_instance_valid(elemental_art) and spell in [0,1,2,3]:
		return
	beam_color=COLORS.get(spell,Color.WHITE)
	pooling=true;used=0
	var d:=b-a
	if d.length()<.015:
		for n:MeshInstance3D in pool:n.hide()
		pooling=false
		return
	var axis:=d.normalized()
	var side:=axis.cross(Vector3.UP).normalized()
	if side.length()<.01:side=Vector3.RIGHT
	var up:=side.cross(axis).normalized()
	match spell:
		0:
			# Irregular warm layered flames with soft tapered tips.
			for i in 13:
				var t:=float(i)/13.
				var p:=a+d*t+side*sin(age*12.+t*13.)*.037+up*cos(age*9.+t*9.)*.035
				var size:=.035+.115*sin(PI*t*.94)
				orb(size,Color("#f48842"),p)
				orb(size*.72,Color("#ffbd63"),p+Vector3.UP*.012)
				orb(size*.39,Color("#fff1ac"),p)
		1:
			for i in 10:
				var t:=float(i)/10.
				var p:=a+d*t+side*cos(age*12.+i)*.055
				orb(.035+.076*sin(PI*t),Color("#8bd6ef"),p)
				orb(.025,Color("#effcff"),p+up*.04)
		2:
			var prior:=a
			for i in range(1,11):
				var t:=float(i)/10.
				var p:=a+d*t+side*sin(i*7.+age*22.)*.06*sin(t*PI)+up*cos(i*4.+age*18.)*.07*sin(t*PI)
				rod(prior,p,.030,Color("#f2c955"))
				rod(prior,p,.012,Color("#fffbe6"))
				prior=p
		3,-2:
			for i in 14:
				var t:=fposmod(float(i)/14.+age*.8,1.)
				var angle:=t*TAU*2.7
				var r:=.03+t*.11
				var p:=a+d*t+side*cos(angle)*r+up*sin(angle)*r
				var q:=a+d*minf(1.,t+.055)+side*cos(angle+.94)*r+up*sin(angle+.94)*r
				rod(p,q,.021,Color("#99d6ff") if spell==-2 else Color("#c1f6df"))
		12:
			for i in 6:
				var c:=Color.from_hsv(float(i)/6.,.58,1.)
				rod(a+side*(float(i)-2.5)*.032,b+side*(float(i)-2.5)*.032,.023,c)
	for i in range(used,pool.size()):pool[i].hide()
	pooling=false
func burst(spell:int,at:Vector3,normal:=Vector3.ZERO):
	if spell==0:
		mode="fire_impact";duration=.40
		global_position=at;impact_normal=normal
		if not is_instance_valid(elemental_art):setup_art(null)
		return
	mode="burst"
	duration=.33
	position=at
	beam_color=COLORS.get(spell,Color.WHITE)
	constellation=preload("res://mechanics/constellation_3d.gd").new()
	add_child(constellation)
	elemental_kind=spell
	constellation.pulse(.0,Basis.IDENTITY,beam_color,spell)
func electrify(at:Vector3,normal:Vector3,target:Node3D=null):
	mode="lightning_contact";elemental_kind=2;age=0.;duration=.78
	contact_world=at;contact_world_normal=normal.normalized()
	contact_target=target
	if is_instance_valid(target):
		contact_local=target.to_local(at);contact_normal=target.global_basis.inverse()*contact_world_normal
	if not is_instance_valid(elemental_art):setup_art(null)
func contact_matches(at:Vector3,target:Node3D)->bool:
	return mode=="lightning_contact" and contact_target==target and contact_world.distance_to(at)<.22

func _process(dt:float):
	# STOP freezes presentation age with the native projectile/world domain.
	var host:=get_parent()
	var stopped_world:bool=is_instance_valid(host) and "world_clock" in host and host.world_clock!=null and host.world_clock.simulation_scale()<=0.
	if stopped_world and (mode!="beam" or host.world_clock.luna_scale()<=0.):dt=0.
	age+=dt
	if is_instance_valid(elemental_art):
		if mode=="lightning_contact":
			if is_instance_valid(contact_target):
				if not contact_target.visible:queue_free();return
				contact_world=contact_target.to_global(contact_local)
				contact_world_normal=(contact_target.global_basis*contact_normal).normalized()
			elemental_art.lightning_contact(contact_world,contact_world_normal,age,duration)
		elif mode=="beam" and elemental_kind in [0,1,2,3]:
			elemental_art.channel(elemental_kind,beam_start,beam_end,age,duration)
		elif mode=="projectile" and elemental_kind in [0,1,2]:
			var axis:=global_basis.z.normalized()
			var shown_origin:=launch
			# A short cast by exempt Luna is born at the actual wand tip while
			# the world is stopped. The approved art ignores zero-length travel;
			# give that same mesh a short birth extent ending at the exact head.
			# Keep this visual extent until normal travel catches up; never move
			# the physical projectile or change its launch point/range/lifetime.
			var travelled:=launch.distance_to(global_position)
			if stopped_world and travelled<.005:stopped_birth_extent=.28
			if stopped_birth_extent>0.:
				if travelled<stopped_birth_extent:shown_origin=global_position-axis*stopped_birth_extent
				else:stopped_birth_extent=0.
			elemental_art.projectile(elemental_kind,shown_origin,global_position,axis,age)
		elif mode=="fire_impact":elemental_art.fire_impact(global_position,impact_normal,age,duration)
	if mode=="burst":
		var cam:=get_viewport().get_camera_3d()
		constellation.pulse(age/duration,cam.global_basis if cam else Basis.IDENTITY,beam_color,elemental_kind)
	if duration>0. and age>duration:queue_free()
