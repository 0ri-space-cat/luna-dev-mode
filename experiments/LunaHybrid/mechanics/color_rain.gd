extends Node3D
## Volumetric equivalent of the authored paint rain. Individual soft
## coloured streaks arrive at real model surface at different times,
## followed by the masked fur fill. No whole-character screen filter.
const INKS:=[Color("#ed78c4"),Color("#82d3f0"),Color("#fae6a1"),Color("#b49bef"),Color("#91e6ce"),Color("#f7a8c2")]
var target:Node3D
var t:=0.
var drops:Array[MeshInstance3D]=[]
var splashes:Array[MeshInstance3D]=[]
var rng:=RandomNumberGenerator.new()
func _init(body:Node3D):
	target=body
	rng.seed=913+body.get_instance_id()
func _ready():
	for i in 26:
		var d:=MeshInstance3D.new()
		var mesh:=CapsuleMesh.new()
		mesh.radius=.014
		mesh.height=.17+.035*(i%3)
		mesh.radial_segments=12
		mesh.rings=4
		d.mesh=mesh
		var m:=StandardMaterial3D.new();m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;m.albedo_color=INKS[i%INKS.size()]
		d.material_override=m
		add_child(d);drops.append(d)
		var s:=MeshInstance3D.new()
		var ring:=TorusMesh.new();ring.inner_radius=.028;ring.outer_radius=.047;ring.rings=16;ring.ring_segments=8
		s.mesh=ring;s.material_override=m
		add_child(s);splashes.append(s)
func _process(dt:float):
	if not is_instance_valid(target) or target.stored:queue_free();return
	t+=dt*target.time_pace;global_position=target.global_position
	var scale:=float(target.size_current)
	for i in drops.size():
		var a:=float(i)*2.3998
		var start:=float(i)*.025
		var u:=clampf((t-start)/.26,0.,1.)
		var off:=Vector3(cos(a),0.,sin(a))*(.09+.040*float(i%5))*scale
		var d:=drops[i]
		d.visible=t>=start and u<1.
		d.position=off+Vector3.UP*(lerpf(1.56,.60,u)*scale)
		d.scale=Vector3.ONE*maxf(.6,scale)
		var s:=splashes[i]
		var splash_age:=t-start-.26
		s.visible=splash_age>=0. and splash_age<.19
		s.position=off+Vector3.UP*.61*scale
		s.scale=Vector3.ONE*scale*(.6+clampf(splash_age/.19,0.,1.)*1.6)
	if t>1.16:queue_free()
