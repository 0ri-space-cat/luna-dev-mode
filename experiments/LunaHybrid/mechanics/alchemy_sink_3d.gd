extends Node
## ALC-R16: the actual body is trapped 16 original pixels below its
## checked dry support, not moved merely in the character's artwork.
## A separate potion-only query layer keeps the real body targetable
## by Limbo without creating a physical obstacle through the floor.
const Profile=preload("res://scripts/runtime2d/consumable_profile_2d.gd")
const Stage=preload("res://world/hybrid_stage.gd")
const Tools=preload("res://tools3d/held_tools.gd")
const DEPTH:=16.*Stage.UNIT
const QUERY_LAYER:=32
var g:Node
var w:Node
var rows:Dictionary={}
var variants:Dictionary={}
func setup(game:Node):g=game;w=g.world;name="AlchemySink"
func active()->bool:return not rows.is_empty()
func _shape(b:Node3D)->CapsuleShape3D:return w.collider.shape if b==w.player else b.collider.shape
func _support(b:Node3D,at:Vector3)->Dictionary:
 var excluded:Array[RID]=[b.get_rid()]
 var q:=PhysicsRayQueryParameters3D.create(at+Vector3.UP*.13,at-Vector3.UP*.17,1|2|8);q.exclude=excluded
 var hit:Dictionary=w.get_world_3d().direct_space_state.intersect_ray(q)
 if hit.is_empty() or not hit.collider is StaticBody3D or hit.collider.has_meta("temporary_alchemy_support") or hit.normal.y<.85:return {}
 if not g.spatial_wand._dry_support(_shape(b),hit.position,excluded):return {}
 return hit
func _space(b:Node3D,point:Vector3)->bool:
 var excluded:Array[RID]=[b.get_rid()]
 return g.spatial_wand._space(_shape(b),point+Vector3.UP*.025,excluded)
func eligible(b:Node3D)->bool:
 if not g.alchemy._alive(b) or b.has_meta("alchemy_ghost_active") or b.has_meta("alchemy_rooted") or b.has_meta("alchemy_ice_active") or b.has_meta("alchemy_size_active") or b.has_meta("alchemy_glide_active") or b.has_meta("alchemy_jet_active"):return false
 if rows.has(b.get_instance_id()):return float(rows[b.get_instance_id()].remaining)>0.
 if (b.global_position.x>20.)!=w.lake.inside:return false
 if b==w.player:
  if not b.is_on_floor() or w.window_slide.active() or w.magnetic_slide.active() or g.hand_carry.busy() or g.ride.busy() or g.portals.player_transit.active() or g.door_runtime.busy() or g.camera_runtime.released_luna or g.direct_hack.busy() or absf(w.physical_size-w.size_goal)>.001:return false
 else:
  if g.foxes.get(b.entity_id)!=b or not b.grounded or b.held or b.hand_carried or b.mounted or b.freeze or b.earth_encased or b.frozen>0. or b.has_meta("flora_rooted") or b.has_meta("water_bubble") or absf(b.size_current-b.size_goal)>.001:return false
 var hit:=_support(b,b.global_position)
 return not hit.is_empty() and _space(b,hit.position)
func _variant(original:Shader)->Shader:
 var path:=original.resource_path
 if variants.has(path):return variants[path]
 var sh:=Shader.new();var code:=original.code
 code=code.replace("void vertex()", "uniform float sink_surface;\nvarying float sink_height;\nvoid vertex()").replace("void vertex() {","void vertex() {\n sink_height=(MODEL_MATRIX*vec4(VERTEX,1.)).y;").replace("void vertex(){","void vertex(){\n sink_height=(MODEL_MATRIX*vec4(VERTEX,1.)).y;")
 code=code.replace("void fragment() {","void fragment() {\n if(sink_height<sink_surface)discard;").replace("void fragment(){","void fragment(){\n if(sink_height<sink_surface)discard;")
 sh.code=code;variants[path]=sh;return sh
func _paint(b:Node3D,y:float)->Array[Dictionary]:
 var model:Node3D=w.girl if b==w.player else b.model
 var stack:Array[Node]=[model];var seen:Dictionary={};var out:Array[Dictionary]=[]
 while not stack.is_empty():
  var n:Node=stack.pop_back()
  for c:Node in n.get_children():stack.append(c)
  if not n is MeshInstance3D:continue
  var candidates:Array=[n.material_override]
  if n.mesh!=null:
   for i in n.mesh.get_surface_count():candidates.append(n.get_surface_override_material(i))
  for material in candidates:
   var mat:Material=material
   while mat is ShaderMaterial:
    if is_instance_valid(mat.shader) and mat.shader.resource_path in g.alchemy.ghost.PAINTS and not seen.has(mat.get_instance_id()):
     seen[mat.get_instance_id()]=true;var orig:Shader=mat.shader;out.append({"mat":mat,"shader":orig});g.alchemy.ghost._swap(mat,_variant(orig));mat.set_shader_parameter("sink_surface",y)
    mat=mat.next_pass
 return out
func _pose(b:Node3D,at:Vector3):
 b.global_position=at;b.reset_physics_interpolation()
 if b==w.player:b.velocity=Vector3.ZERO
 else:
  b.linear_velocity=Vector3.ZERO;b.angular_velocity=Vector3.ZERO;b.previous=at
  PhysicsServer3D.body_set_state(b.get_rid(),PhysicsServer3D.BODY_STATE_TRANSFORM,b.global_transform)
  PhysicsServer3D.body_set_state(b.get_rid(),PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY,Vector3.ZERO)
  PhysicsServer3D.body_set_state(b.get_rid(),PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY,Vector3.ZERO)
func start(b:Node3D,seconds:float)->bool:
 if not eligible(b) or not is_finite(seconds) or seconds<=0. or seconds>Profile.SINK_LIMIT:return false
 var key:=b.get_instance_id()
 if rows.has(key):rows[key].remaining=maxf(float(rows[key].remaining),seconds);return true
 var hit:=_support(b,b.global_position)
 if hit.is_empty():return false
 var point:Vector3=hit.position;var materials:=_paint(b,point.y+.008)
 if materials.is_empty():return false
 var ring:=Node3D.new();w.add_child(ring);ring.global_position=point+Vector3.UP*.014
 Tools._ring(ring,Vector3.ZERO,_shape(b).radius*1.22,.012,Basis.IDENTITY,"a1ae7f",0.)
 rows[key]={"body":b,"remaining":seconds,"point":point,"layer":b.collision_layer,"mask":b.collision_mask,"materials":materials,"ring":ring,"age":0.}
 b.set_meta("alchemy_sink_active",true);b.collision_layer=QUERY_LAYER;b.collision_mask=0
 if b==w.player:
  g.cancel_pointer();g.magic_held=false;g.click_goal=Vector3.INF;g.click_run=false;w.jump_queued=false;w.magic_jump_kind=-1;w.last_input=Vector2.ZERO;w.amount=0.;w.sprint=0.;w.girl.reset_motion()
 else:
  b.freeze=true;b.grounded=false;b.pursuit.clear();b.music_goal=Vector3.INF;b.illusion_goal=Vector3.INF;b.model.reset_motion()
 _pose(b,point)
 return true
func _finish(key:int,force:=false)->bool:
 var row:Dictionary=rows[key];var b:Variant=row.body
 if is_instance_valid(b) and not force and (not _space(b,row.point) or _support(b,row.point).is_empty()):return false
 if is_instance_valid(b):
  for r:Dictionary in row.materials:
   if is_instance_valid(r.mat):g.alchemy.ghost._swap(r.mat,r.shader)
  b.collision_layer=int(row.layer);b.collision_mask=int(row.mask);b.remove_meta("alchemy_sink_active")
  if b!=w.player:b.freeze=false;b.sleeping=false
  if not force:_pose(b,row.point+Vector3.UP*.035)
 if is_instance_valid(row.ring):row.ring.queue_free()
 rows.erase(key);return true
func clear_body(b:Node3D,force:=false):
 if not is_instance_valid(b) or not rows.has(b.get_instance_id()):return
 var key:=b.get_instance_id();rows[key].remaining=0.;_finish(key,force)
func tick(real_dt:float):
 for key in rows.keys():
  var row:Dictionary=rows[key];var b:Variant=row.body
  if not is_instance_valid(b):_finish(key,true);continue
  var dt:float=g.world_clock.luna_delta(real_dt) if b==w.player else real_dt*b.time_pace
  row.remaining=maxf(0.,float(row.remaining)-dt)
  if not g.alchemy._alive(b):row.remaining=0.
  if row.remaining<=0. and _finish(key):continue
  row.age=minf(.16,float(row.age)+dt)
  var progress:float=smoothstep(0.,.16,row.age)
  _pose(b,row.point-Vector3.UP*DEPTH*progress)
