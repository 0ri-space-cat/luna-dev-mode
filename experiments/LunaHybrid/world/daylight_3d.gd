extends Node
## Canonical F6 continuous ambient and palette keys driven by the existing
## WorldClock. No separate lighting clock, overlay or user-data mutation.
## Cave art is already emissive/unshaded in F6; its physical inhabitants
## receive a fixed soft cave ambient while the ordinary clock advances.
const CAVE_AMBIENT:=Color("#d3e4fa")
const KEYS:=[
	[0.,Color("#8298df"),.82,0.],
	[280.,Color("#8298df"),.82,0.],
	[325.,Color("#b2ade1"),.61,.12],
	[360.,Color("#ffe6c9"),0.,.48],
	[420.,Color("#fff0d9"),0.,.27],
	[540.,Color.WHITE,0.,0.],
	[1010.,Color.WHITE,0.,0.],
	[1080.,Color("#ffe8c9"),0.,.32],
	[1140.,Color("#ffd0ab"),.015,.60],
	[1200.,Color("#b7adf0"),.59,.12],
	[1320.,Color("#8298df"),.82,0.],
	[1440.,Color("#8298df"),.82,0.]]
const WORLD_MATERIALS:=["res://luna/cel.gdshader","res://luna/line.gdshader","res://fox/paint.gdshader","res://fox/line.gdshader","res://tools3d/tool_paint.gdshader","res://tools3d/tool_line.gdshader","res://tools3d/lab_glass.gdshader"]
var world:Node3D
var ambient:=Color.WHITE
var outside_ambient:=Color.WHITE
var night_mix:=0.
var warmth:=0.
var _cache:Dictionary={}
var _sample:Dictionary={}
var _refresh_age:=1.
func setup(w:Node3D):world=w;name="WorldDaylight";present(0.)
static func at_minute(minute:float)->Dictionary:
	var time:=fposmod(minute,1440.)
	for i in range(1,KEYS.size()):
		var end:Array=KEYS[i]
		if time<=float(end[0]):
			var start:Array=KEYS[i-1]
			var t:=smoothstep(0.,1.,inverse_lerp(float(start[0]),float(end[0]),time))
			var a:Color=start[1];var b:Color=end[1]
			return {"ambient":a.lerp(b,t),"night":lerpf(float(start[2]),float(end[2]),t),"warmth":lerpf(float(start[3]),float(end[3]),t)}
	return {"ambient":Color.WHITE,"night":0.,"warmth":0.}
func _collect_material(m:Material,seen:Dictionary,output:Array[ShaderMaterial]):
	if not is_instance_valid(m) or seen.has(m.get_instance_id()):return
	seen[m.get_instance_id()]=true
	if m is ShaderMaterial and is_instance_valid(m.shader) and m.shader.resource_path in WORLD_MATERIALS:output.append(m)
	if is_instance_valid(m.next_pass):_collect_material(m.next_pass,seen,output)
func _materials(root:Node3D,refresh:bool)->Array:
	var id:=root.get_instance_id()
	if refresh or not _cache.has(id):
		var result:Array[ShaderMaterial]=[];var seen:Dictionary={}
		for mesh:MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
			if mesh.is_queued_for_deletion():continue
			_collect_material(mesh.material_override,seen,result)
			if mesh.mesh!=null:
				for i in mesh.mesh.get_surface_count():_collect_material(mesh.get_active_material(i),seen,result)
		_cache[id]={"ref":weakref(root),"materials":result}
	return _cache[id].materials
func _shade(root:Node3D,at:Vector3,refresh:bool,seen:Dictionary):
	if not is_instance_valid(root):return
	var shade:=CAVE_AMBIENT if at.x>20. else outside_ambient
	var v:=Vector3(shade.r,shade.g,shade.b)
	for material:ShaderMaterial in _materials(root,refresh):
		if not is_instance_valid(material) or seen.has(material.get_instance_id()):continue
		seen[material.get_instance_id()]=true
		if material.get_shader_parameter("daylight_ambient")!=v:material.set_shader_parameter("daylight_ambient",v)
func present(real_dt:float):
	if not is_instance_valid(world) or not is_instance_valid(world.gameplay) or not is_instance_valid(world.lake):return
	var g:Node=world.gameplay
	var sample:=at_minute(g.world_clock.precise_minute_of_day())
	outside_ambient=sample.ambient
	var cave:bool=world.lake.inside
	ambient=CAVE_AMBIENT if cave else outside_ambient
	night_mix=.82 if cave else sample.night
	warmth=0. if cave else sample.warmth
	if _sample!=sample:
		world.lake.meadow.set_daylight(sample.night,sample.warmth,sample.ambient)
		_sample=sample
	# Refresh changed model/material membership at bounded real intervals;
	# the actual palette uniform updates every frame. UI SubViewport meshes
	# are never visited and use the exact default white shader values.
	_refresh_age+=real_dt;var refresh:=_refresh_age>=.10
	if refresh:
		_refresh_age=0.
		for id in _cache.keys():
			if not is_instance_valid(_cache[id].ref.get_ref()):_cache.erase(id)
	var seen:Dictionary={}
	_shade(world.girl,world.player.global_position,refresh,seen)
	for body in g.foxes.values():
		if is_instance_valid(body):_shade(body.model,body.global_position,refresh,seen)
	for body in world.lake.clones.values():
		if is_instance_valid(body):_shade(body.girl,body.global_position,refresh,seen)
	for r:Dictionary in g.inventory.records.values():
		if is_instance_valid(r.model):_shade(r.model,world.player.global_position if r.carried else r.body.global_position,refresh,seen)
	# A deployed dimensional door and capsule launch are independent
	# physical models; do not grade their emissive portal surfaces.
	if is_instance_valid(g.capsule_node):_shade(g.capsule_node,g.capsule_node.global_position,refresh,seen)
