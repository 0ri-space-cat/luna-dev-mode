extends Node
## A phase lease for the actual physics body. Only real body obstacles
## and explicitly authored ghost_permeable walls are excepted. Ground
## and world boundaries stay solid; after expiry no forced teleport.
const Profile=preload("res://scripts/runtime2d/consumable_profile_2d.gd")
const PAINTS:=["res://luna/cel.gdshader","res://luna/line.gdshader","res://fox/paint.gdshader","res://fox/line.gdshader","res://cat/sdf_cat.gdshader","res://cat/sdf_cat_line.gdshader"]
var game:Node
var w:Node
var rows:Dictionary={}
var pairs:Dictionary={}
var variants:Dictionary={}
var watched:Dictionary={}
func setup(g:Node):game=g;w=g.world;name="AlchemyGhost"
func active()->bool:return not rows.is_empty()
func eligible(b:Node3D)->bool:
 if not game.alchemy._alive(b) or b.has_meta("alchemy_sink_active") or not b.visible:return false
 if b==w.player:
  return not w.player_outside and not game.ride.busy() and not game.hand_carry.busy() and not game.portals.player_transit.active() and not game.door_runtime.busy() and not game.camera_runtime.released_luna and not b.has_meta("alchemy_rooted") and not b.has_meta("alchemy_ice_active")
 return game.foxes.get(b.entity_id)==b and not b.held and not b.hand_carried and not b.mounted and not b.freeze and not b.earth_encased and b.frozen<=0. and not b.has_meta("flora_rooted") and not b.has_meta("alchemy_rooted") and not b.has_meta("water_bubble")
func _params(mat:ShaderMaterial)->Dictionary:
 var result:Dictionary={}
 for row:Dictionary in mat.shader.get_shader_uniform_list():
  var k:String=row.name;var v:Variant=mat.get_shader_parameter(k)
  if v!=null:result[k]=v
 return result
func _swap(mat:ShaderMaterial,shader:Shader):
 var params:=_params(mat);mat.shader=shader
 for k:String in params:mat.set_shader_parameter(k,params[k])
func _variant(original:Shader)->Shader:
 var path:=original.resource_path
 if variants.has(path):return variants[path]
 var sh:=Shader.new();var code:=original.code
 code=code.replace("render_mode ","render_mode depth_draw_always, ")
 var ending:=code.rfind("}")
 code=code.insert(ending,"\n ALBEDO=mix(ALBEDO,vec3(.76,.91,1.),.20);\n ALPHA=.46;\n")
 sh.code=code;variants[path]=sh;return sh
func _paint(b:Node3D)->Array[Dictionary]:
 var model:Node3D=w.girl if b==w.player else b.model
 var stack:Array[Node]=[model];var found:Dictionary={};var result:Array[Dictionary]=[]
 while not stack.is_empty():
  var node:Node=stack.pop_back()
  for c:Node in node.get_children():stack.append(c)
  if not node is MeshInstance3D:continue
  var candidates:Array=[node.material_override]
  if node.mesh!=null:
   for i in node.mesh.get_surface_count():candidates.append(node.get_surface_override_material(i))
  for material in candidates:
   var mat:Material=material
   while mat is ShaderMaterial:
    if is_instance_valid(mat.shader) and mat.shader.resource_path in PAINTS and not found.has(mat.get_instance_id()):
     found[mat.get_instance_id()]=true;var original:Shader=mat.shader
     result.append({"mat":mat,"shader":original});mat.set_meta("alchemy_ghost_original",original.resource_path);_swap(mat,_variant(original))
    mat=mat.next_pass
 return result
func _unpaint(row:Dictionary):
 for r:Dictionary in row.materials:
  if is_instance_valid(r.mat):_swap(r.mat,r.shader);r.mat.remove_meta("alchemy_ghost_original")
func start(b:Node3D,seconds:float)->bool:
 if not eligible(b) or not is_finite(seconds) or seconds<=0. or seconds>Profile.GHOST_LIMIT:return false
 var key:=b.get_instance_id();var fresh:=not rows.has(key)
 if fresh:rows[key]={"body":b,"remaining":seconds,"materials":_paint(b)}
 else:rows[key].remaining=maxf(float(rows[key].remaining),seconds)
 b.set_meta("alchemy_ghost_active",true);b.set_meta("alchemy_ghost_flight",true)
 if b!=w.player:b._sync_physics()
 if fresh and game.alchemy._glide_dry(b):
  if b==w.player and b.is_on_floor():b.set_meta("alchemy_glide_lift",true)
  elif b!=w.player and b.grounded:b.sim_impulse(Vector3.UP*b.mass*w.JUMP*(90./295.))
 _sync_pairs();return true
func _targets()->Array[PhysicsBody3D]:
 var bodies:Array[PhysicsBody3D]=[w.player]
 for registry:Dictionary in [game.foxes,w.maples,w.lake.clones]:
  for b in registry.values():
   if b is PhysicsBody3D and is_instance_valid(b) and b.visible and b.collision_layer!=0:bodies.append(b)
 for id:String in game.inventory.records:
  var r:Dictionary=game.inventory.records[id]
  if id!="luna-door" and not r.carried and is_instance_valid(r.body) and r.body.visible and r.body.collision_layer==4:bodies.append(r.body)
 for r:Dictionary in game.pockets.records.values():
  if r.slot<0 and is_instance_valid(r.body) and r.body.visible and r.body.collision_layer==4:bodies.append(r.body)
 for b in get_tree().get_nodes_in_group("ghost_permeable"):
  if b is PhysicsBody3D and is_instance_valid(b) and b.has_meta("ghost_permeable") and b.get_meta("ghost_permeable")==true:bodies.append(b)
 return bodies
func _pair_key(a:PhysicsBody3D,b:PhysicsBody3D)->String:
 var i:=a.get_instance_id();var j:=b.get_instance_id()
 return "%s:%s"%[mini(i,j),maxi(i,j)]
func _release_pair(row:Dictionary):
 var a:Variant=row.a;var b:Variant=row.b
 if not is_instance_valid(a) or not is_instance_valid(b):return
 if row.add_a:a.remove_collision_exception_with(b)
 if row.add_b:b.remove_collision_exception_with(a)
func _watch(b:PhysicsBody3D):
 var id:=b.get_instance_id()
 if watched.has(id):return
 watched[id]=true;b.tree_exiting.connect(_body_exiting.bind(id),CONNECT_ONE_SHOT)
func _body_exiting(id:int):
 # Remove server exceptions while both RIDs still exist. A deleted
 # creature or authored wall can never leave a stale physical exception.
 for key in pairs.keys():
  var row:Dictionary=pairs[key]
  if row.a_id==id or row.b_id==id:_release_pair(row);pairs.erase(key)
 if rows.has(id):_finish(id)
 watched.erase(id)
func _sync_pairs():
 if rows.is_empty():
  for old:Dictionary in pairs.values():_release_pair(old)
  pairs.clear();return
 var needed:Dictionary={};var targets:=_targets()
 for row:Dictionary in rows.values():
  var a:Variant=row.body
  if not is_instance_valid(a):continue
  for b:PhysicsBody3D in targets:
   if a==b or (a.global_position.x>20.)!=(b.global_position.x>20.):continue
   var key:=_pair_key(a,b);needed[key]=true
   if pairs.has(key):continue
   var add_a:bool=not a.get_collision_exceptions().has(b);var add_b:=not b.get_collision_exceptions().has(a)
   if add_a:a.add_collision_exception_with(b)
   if add_b:b.add_collision_exception_with(a)
   _watch(a);_watch(b)
   pairs[key]={"a":a,"b":b,"a_id":a.get_instance_id(),"b_id":b.get_instance_id(),"add_a":add_a,"add_b":add_b}
 for key in pairs.keys():
  if not needed.has(key):_release_pair(pairs[key]);pairs.erase(key)
func _solid_clear(b:Node3D)->bool:
 if not is_instance_valid(b):return true
 var orig:CapsuleShape3D=w.collider.shape if b==w.player else b.collider.shape
 var shape:=CapsuleShape3D.new();shape.radius=maxf(.01,orig.radius-.015);shape.height=maxf(shape.radius*2.,orig.height-.03)
 var q:=PhysicsShapeQueryParameters3D.new();q.shape=shape;q.transform=Transform3D(Basis.IDENTITY,b.global_position+Vector3.UP*(orig.height*.5+.021));q.collision_mask=1|2|4|8;q.margin=.001
 var excluded:Array[RID]=[b.get_rid()]
 for row:Dictionary in rows.values():
  if is_instance_valid(row.body) and row.body!=b:excluded.append(row.body.get_rid())
 q.exclude=excluded
 return w.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty()
func _stop_flight(b:Node3D):
 if not is_instance_valid(b):return
 if b.has_meta("alchemy_ghost_flight"):
  b.remove_meta("alchemy_ghost_flight")
  if b!=w.player:b._sync_physics()
func clear_body(b:Node3D):
 if not is_instance_valid(b) or not rows.has(b.get_instance_id()):return
 rows[b.get_instance_id()].remaining=0.;_stop_flight(b)
 if _solid_clear(b):_finish(b.get_instance_id())
 _sync_pairs()
func _finish(key:int):
 var row:Dictionary=rows[key];var b:Variant=row.body
 _unpaint(row);rows.erase(key)
 if is_instance_valid(b):
  if b.has_meta("alchemy_ghost_active"):b.remove_meta("alchemy_ghost_active")
  _stop_flight(b)
func tick(real_dt:float):
 for key in rows.keys():
  var row:Dictionary=rows[key];var b:Variant=row.body
  if not is_instance_valid(b):_finish(key);continue
  var dt:float=game.world_clock.luna_delta(real_dt) if b==w.player else real_dt*b.time_pace
  if not game.alchemy._alive(b):row.remaining=0.
  else:row.remaining=maxf(0.,float(row.remaining)-dt)
  if row.remaining<=0.:
   _stop_flight(b)
   if _solid_clear(b):_finish(key)
 _sync_pairs()

# Portable profile records only stable logical bodies and remaining personal
# time. Physical exceptions are rebuilt from the newly instantiated scene,
# never persisted as process-local IDs, and no initial fly-up is replayed.
func _profile_id(b:Node3D)->String:
 return "@LUNA" if b==w.player else str(b.get("entity_id"))
func profile_snapshot()->Dictionary:
 var result:Dictionary={}
 for row:Dictionary in rows.values():
  var b:Variant=row.body
  if not is_instance_valid(b) or not eligible(b) or not b.has_meta("alchemy_ghost_active") or not b.has_meta("alchemy_ghost_flight") or b.has_meta("alchemy_glide_lift") or not is_finite(float(row.remaining)) or row.remaining<=0. or row.remaining>Profile.GHOST_LIMIT or row.materials.is_empty():return {}
  for r:Dictionary in row.materials:
   if not is_instance_valid(r.mat) or not is_instance_valid(r.shader) or r.mat.shader!=_variant(r.shader):return {}
  result[_profile_id(b)]=float(row.remaining)
 return result
func profile_quiet()->bool:
 if rows.is_empty():return pairs.is_empty()
 var saved:=profile_snapshot()
 if saved.size()!=rows.size():return false
 for row:Dictionary in rows.values():
  if not _solid_clear(row.body):return false
 return true
func valid_profile(saved:Variant,raw:Dictionary)->bool:
 if not saved is Dictionary:return false
 for id in saved:
  var seconds:Variant=saved[id]
  if not id is String or not (seconds is float or seconds is int) or not is_finite(float(seconds)) or seconds<=0. or seconds>Profile.GHOST_LIMIT:return false
  if id=="@LUNA":
   if not (raw.player.get("health") is float or raw.player.get("health") is int) or raw.player.health<=0.:return false
  else:
   var state:Variant=raw.fauna.get(id)
   if not state is Dictionary or state.get("stored",true) or not state.get("parameters") is Dictionary or state.parameters.get("alive")!=true or not (state.get("hp") is int or state.get("hp") is float) or state.hp<=0.:return false
 return true
func restore_profile(saved:Dictionary)->bool:
 if not game.get_meta(&"profile_import_staging",false) or not rows.is_empty() or not pairs.is_empty():return false
 for id:String in saved:
  var b:Node3D=w.player if id=="@LUNA" else game.foxes.get(id)
  if not is_instance_valid(b) or not eligible(b):return false
  var materials:=_paint(b)
  if materials.is_empty():return false
  rows[b.get_instance_id()]={"body":b,"remaining":float(saved[id]),"materials":materials}
  b.set_meta("alchemy_ghost_active",true);b.set_meta("alchemy_ghost_flight",true)
  if b!=w.player:b._sync_physics()
 _sync_pairs()
 return profile_snapshot()==saved
