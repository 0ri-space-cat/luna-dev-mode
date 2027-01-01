extends Node
## Canonical F6 continuous ambient and palette keys driven by the existing
## WorldClock. No separate lighting clock, overlay or user-data mutation.
## Cave art is already emissive/unshaded in F6; its physical inhabitants
## receive a fixed soft cave ambient while the ordinary clock advances.
const Stage=preload("res://world/hybrid_stage.gd")
const Lake=preload("res://world/lake_stage.gd")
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
const WORLD_MATERIALS:=["res://luna/cel.gdshader","res://luna/line.gdshader","res://fox/paint.gdshader","res://fox/line.gdshader","res://cat/sdf_cat.gdshader","res://cat/sdf_cat_line.gdshader","res://tools3d/tool_paint.gdshader","res://tools3d/tool_line.gdshader","res://tools3d/lab_glass.gdshader","res://mechanics/flora_vine_3d.gdshader","res://world/maple_organic.gdshader","res://world/maple_organic_ink.gdshader"]
var world:Node3D
var ambient:=Color.WHITE
var outside_ambient:=Color.WHITE
var night_mix:=0.
var warmth:=0.
var _cache:Dictionary={}
var _sample:Dictionary={}
var _glows:Array[Dictionary]=[]
var _refresh_age:=1.
var _dirty_roots:Dictionary={}
var _mesh_roots:Dictionary={}
var _material_roots:Dictionary={}
func setup(w:Node3D):
	world=w;name="WorldDaylight"
	# Model membership changes invalidate only the relevant cache. Ordinary
	# VFX/HUD nodes outside these physical model roots do not trigger rescans.
	get_tree().node_added.connect(_topology_changed)
	get_tree().node_removed.connect(_topology_changed)
	present(0.)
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
func _topology_changed(node:Node):
	if not node is Node3D:return
	var id:=node.get_instance_id()
	if _cache.has(id):_dirty_roots[id]=true
	for owner_id in _mesh_roots.get(id,[]):_dirty_roots[owner_id]=true
	var ancestor:=node.get_parent()
	while is_instance_valid(ancestor) and ancestor!=world:
		var parent_id:=ancestor.get_instance_id()
		if _cache.has(parent_id):_dirty_roots[parent_id]=true
		ancestor=ancestor.get_parent()
func _collect_material(m:Material,seen:Dictionary,output:Array[ShaderMaterial],links:Array):
	if not is_instance_valid(m) or seen.has(m.get_instance_id()):return
	seen[m.get_instance_id()]=true
	links.append([m,m.next_pass])
	if m is ShaderMaterial and is_instance_valid(m.shader) and m.shader.resource_path in WORLD_MATERIALS:output.append(m)
	if is_instance_valid(m.next_pass):_collect_material(m.next_pass,seen,output,links)
func _belongs(mesh:MeshInstance3D,root:Node3D)->bool:
	# Carried artifacts reparent under Luna's rig but retain their own
	# physical model root. Shade them once via inventory, not stale rig data.
	var ancestor:Node=mesh
	while ancestor!=root:
		if not is_instance_valid(ancestor) or ancestor.has_meta("artifact_id"):return false
		ancestor=ancestor.get_parent()
	return true
func _forget(id:int):
	if _cache.has(id):
		for mat:ShaderMaterial in _cache[id].materials:
			if not is_instance_valid(mat):continue
			var mid:=mat.get_instance_id()
			if not _material_roots.has(mid):continue
			var mat_owners:Array=_material_roots[mid];mat_owners.erase(id)
			if mat_owners.is_empty():_material_roots.erase(mid)
		for row:Array in _cache[id].meshes:
			var mesh_id:int=row[0]
			if not _mesh_roots.has(mesh_id):continue
			var owners:Array=_mesh_roots[mesh_id];owners.erase(id)
			if owners.is_empty():_mesh_roots.erase(mesh_id)
		_cache.erase(id)
	_dirty_roots.erase(id)
func _changed(entry:Dictionary)->bool:
	# The original periodic check still detects in-place resource/next-pass
	# replacements. It examines cached handles, not the whole scene subtree.
	for row:Array in entry.meshes:
		var mesh:MeshInstance3D=row[1].get_ref()
		if not is_instance_valid(mesh) or mesh.is_queued_for_deletion() or mesh.mesh!=row[2] or mesh.material_override!=row[3]:return true
		if mesh.mesh!=null and mesh.material_override==null:
			var surfaces:Array=row[4]
			if mesh.mesh.get_surface_count()!=surfaces.size():return true
			for i in surfaces.size():
				if mesh.get_active_material(i)!=surfaces[i]:return true
	for link:Array in entry.links:
		if not is_instance_valid(link[0]) or link[0].next_pass!=link[1]:return true
	return false
func _materials(root:Node3D,refresh:bool)->Array:
	var id:=root.get_instance_id()
	if not _cache.has(id) or _dirty_roots.has(id) or (refresh and _changed(_cache[id])):
		_forget(id)
		var result:Array[ShaderMaterial]=[];var seen:Dictionary={};var checks:Array=[];var links:Array=[]
		for mesh:MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
			if mesh.is_queued_for_deletion() or not _belongs(mesh,root):continue
			var mesh_id:=mesh.get_instance_id();var surfaces:Array=[]
			_collect_material(mesh.material_override,seen,result,links)
			if mesh.mesh!=null and mesh.material_override==null:
				for i in mesh.mesh.get_surface_count():
					var m:=mesh.get_active_material(i);surfaces.append(m);_collect_material(m,seen,result,links)
			checks.append([mesh_id,weakref(mesh),mesh.mesh,mesh.material_override,surfaces])
			var owners:Array=_mesh_roots.get(mesh_id,[]);owners.append(id);_mesh_roots[mesh_id]=owners
		_cache[id]={"ref":weakref(root),"materials":result,"meshes":checks,"links":links,"applied":Vector3.INF,"shared":false}
		for mat:ShaderMaterial in result:
			var mid:=mat.get_instance_id();var owners:Array=_material_roots.get(mid,[])
			for other_id in owners:
				if _cache.has(other_id):_cache[other_id].shared=true
			if not owners.is_empty():_cache[id].shared=true
			owners.append(id);_material_roots[mid]=owners
	return _cache[id].materials
func _shade(root:Node3D,at:Vector3,refresh:bool,seen:Dictionary,wet:=false,chill:=false):
	if not is_instance_valid(root):return
	var shade:=local_shade(at)
	if wet:shade*=Color("#82aed4")
	elif chill:shade*=Color("#a0d7fd")
	var v:=Vector3(shade.r,shade.g,shade.b)
	var materials:=_materials(root,refresh)
	var entry:Dictionary=_cache[root.get_instance_id()]
	# Physical models own their material instances. At a constant palette
	# (the long daytime/night plateaus), even enumerating these materials
	# every tick is unnecessary. Rare shared resources keep the old
	# per-frame first-owner semantics rather than risking a stale grade.
	if not entry.shared and entry.applied==v:return
	for material:ShaderMaterial in materials:
		if not is_instance_valid(material):continue
		var id:=material.get_instance_id()
		if seen.has(id):continue
		seen[id]=true
		material.set_shader_parameter("daylight_ambient",v)
	entry.applied=v
func present(real_dt:float):
	if not is_instance_valid(world) or not is_instance_valid(world.gameplay) or not is_instance_valid(world.lake):return
	var g:Node=world.gameplay
	var sample:=at_minute(g.world_clock.precise_minute_of_day())
	outside_ambient=sample.ambient
	var cave:bool=world.lake.inside
	ambient=CAVE_AMBIENT if cave else outside_ambient
	night_mix=.82 if cave else sample.night
	warmth=0. if cave else sample.warmth
	_glows=g.alchemy.glow_sources() if is_instance_valid(g.alchemy) else []
	_update_glow_plate()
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
			if not is_instance_valid(_cache[id].ref.get_ref()):_forget(id)
	var seen:Dictionary={}
	_shade(world.girl,world.player.global_position,refresh,seen,world.player.has_meta("alchemy_wet_active"),(world.player.has_meta("alchemy_chill_active") or world.player.has_meta("alchemy_ice_active")))
	# Each clipped transit avatar stands at its own mouth and receives that region’s grade.
	if is_instance_valid(g.portals) and is_instance_valid(g.portals.player_transit):
		for ghost:Node3D in g.portals.player_transit.ghosts:
			if is_instance_valid(ghost) and ghost.visible:_shade(ghost,ghost.global_position,refresh,seen)
	for body in g.foxes.values():
		if is_instance_valid(body):_shade(body.model,body.global_position,refresh,seen,body.has_meta("alchemy_wet_active"),(body.has_meta("alchemy_chill_active") or body.has_meta("alchemy_ice_active")))
	for tree:Node3D in world.maples.values():
		if is_instance_valid(tree):
			_shade(tree.rig,tree.global_position,refresh,seen)
			if is_instance_valid(tree.gait):tree.gait.living_face.set_ambient(local_shade(tree.global_position))
	for body in world.lake.clones.values():
		if is_instance_valid(body):_shade(body.girl,body.global_position,refresh,seen)
	for r:Dictionary in g.inventory.records.values():
		if is_instance_valid(r.model):_shade(r.model,world.player.global_position if r.carried else r.body.global_position,refresh,seen)
	# A deployed dimensional door and capsule launch are independent
	# physical models; do not grade their emissive portal surfaces.
	if is_instance_valid(g.capsule_node):_shade(g.capsule_node,g.capsule_node.global_position,refresh,seen)

func local_shade(at:Vector3)->Color:
	var shade:=CAVE_AMBIENT if at.x>20. else outside_ambient
	var power:=0.
	for row:Dictionary in _glows:
		var point:Vector3=row.point
		if (point.x>20.)!=(at.x>20.):continue
		var delta:=Vector2(point.x-at.x,point.z-at.z).length()/maxf(.001,float(row.radius))
		var falloff:=1.-smoothstep(0.,1.,delta)
		power=maxf(power,falloff*falloff*float(row.power))
	return shade.lerp(Color("#fff6d0"),power)
func _update_glow_plate():
	for cave:bool in [false,true]:
		var eligible:Array[Dictionary]=[]
		for row:Dictionary in _glows:
			if (row.point.x>20.)==cave:eligible.append(row)
		var origin:Vector3=world.player.global_position
		eligible.sort_custom(func(a,b):return a.point.distance_squared_to(origin)<b.point.distance_squared_to(origin))
		var packed:=PackedVector4Array();packed.resize(8)
		var count:=mini(8,eligible.size())
		for i in count:
			var r:Dictionary=eligible[i];var point:Vector3=r.point;var px:=Lake.source_point(point) if cave else Stage.source_point(point)
			packed[i]=Vector4(px.x,px.y,float(r.radius)/Stage.UNIT,float(r.power))
		if cave:world.lake.cave.set_local_glow(packed,count)
		else:world.lake.meadow.set_local_glow(packed,count)
