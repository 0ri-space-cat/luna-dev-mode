extends RefCounted
## Same authored bodies, grounded rooted or articulated motion. Native
## model, capsule and picker survive every awake/root transition; the
## original gait resources may be reused, never reconstructed on rewind.
const Profile=preload("res://mechanics/profile_maple_state_3d.gd")
const Maple=preload("res://world/maple_organic.gd")
static func _canon(v:Variant)->String:return JSON.stringify(JSON.parse_string(JSON.stringify(v,"",true,true)),"",true,true)
static func _identity(b:Node3D)->Array:
 if not is_instance_valid(b) or b.is_queued_for_deletion() or not b is Maple:return []
 if not is_instance_valid(b.model) or not is_instance_valid(b.outline) or not is_instance_valid(b.collider) or not is_instance_valid(b.pick) or not is_instance_valid(b.pick_shape):return []
 return [str(b.get_instance_id()),str(b.get_rid().get_id()),str(b.model.get_instance_id()),str((Maple.Shape if b.variant==0 else Maple.TieredShape).get_instance_id()),str(b.outline.get_instance_id()),str(b.rig.get_instance_id()),str(b.collider.get_instance_id()),str(b.collider.shape.get_rid().get_id()),str(b.pick.get_rid().get_id()),str(b.pick_shape.shape.get_rid().get_id()),str(b.variant)]
static func _rig_identity(b:Node3D)->Array:
 if not is_instance_valid(b.gait) or not is_instance_valid(b.gait.skeleton) or not is_instance_valid(b.gait.skin) or not is_instance_valid(b.gait.mesh) or not is_instance_valid(b.gait.eyes):return []
 return [str(b.gait.get_instance_id()),str(b.gait.skeleton.get_instance_id()),str(b.gait.skin.get_instance_id()),str(b.gait.mesh.get_instance_id()),str(b.gait.eyes.get_instance_id())]
static func _row_identity(b:Node3D,motion:bool)->Array:
 var base:=_identity(b)
 if motion:
  var native:=_rig_identity(b)
  if native.is_empty():return []
  base.append_array(native)
 return base
static func _body_ok(b:Node3D)->bool:
 if _identity(b).is_empty() or not (b.quiet_root() or b.portable_motion()) or b.model.get_parent()!=b.rig or b.outline.get_parent()!=b.rig or b.collider.get_parent()!=b or b.pick.get_parent()!=b or b.pick_shape.get_parent()!=b.pick or b.collider.disabled or b.pick_shape.disabled or b.collision_layer!=4 or b.collision_mask!=(1|2|4|8) or b.pick.collision_layer!=16 or b.pick.collision_mask!=0:return false
 if b.rig_active:
  if _rig_identity(b).is_empty() or b.gait.get_parent()!=b.rig or b.gait.skeleton.get_parent()!=b.gait or b.model.mesh!=b.gait.mesh or b.outline.mesh!=b.gait.mesh or b.model.skin!=b.gait.skin or b.outline.skin!=b.gait.skin or b.model.get_node_or_null(b.model.skeleton)!=b.gait.skeleton or b.outline.get_node_or_null(b.outline.skeleton)!=b.gait.skeleton:return false
 else:
  var sculpt:Mesh=Maple.Shape if b.variant==0 else Maple.TieredShape
  if b.model.mesh!=sculpt or b.outline.mesh!=sculpt or b.model.skin!=null or b.outline.skin!=null:return false
 if not b.collider.shape is CapsuleShape3D or not b.pick_shape.shape is ConvexPolygonShape3D:return false
 var factor:float=Maple.BASE_SCALE*b.current_size
 if absf(b.collider.shape.radius-b.stem_radius*factor)>.001 or absf(b.collider.shape.height-1.48*factor)>.001 or not b.collider.position.is_equal_approx(Vector3(.06,.74,0.)*factor) or not b.rig.scale.is_equal_approx(Vector3.ONE*factor) or not b.pick.scale.is_equal_approx(Vector3.ONE*b.current_size):return false
 for material:ShaderMaterial in b.leaf_materials:
  var color:Variant=material.get_shader_parameter("hue_shift")
  if color!=null and not is_equal_approx(float(color),b.hue):return false
  if color==null and not is_zero_approx(b.hue):return false
 return true
static func _supported(world:Node,b:Node3D)->bool:
 var p:Vector3=b.global_position;var stage:Node3D=world.lake.meadow
 if not stage.is_walkable(p) or stage.in_water(p) or absf(stage.height_at(Vector2(p.x,p.z),-99.)-p.y)>.075:return false
 var query:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.15,p-Vector3.UP*.15,1);query.exclude=[b.get_rid()]
 var hit:Dictionary=world.get_world_3d().direct_space_state.intersect_ray(query)
 return not hit.is_empty() and hit.collider is StaticBody3D and not hit.collider.has_meta("temporary_alchemy_support") and hit.normal.y>=.7 and absf(float(hit.position.y)-p.y)<=.075
static func capture(world:Node)->Dictionary:
 var rows:=Profile.capture(world);var ids:Dictionary={}
 if rows.size()!=world.maples.size() or not Profile.valid(world,rows):return {}
 for id:String in world.maples:
  var b:Node3D=world.maples[id]
  if b.entity_id!=id or not _body_ok(b) or not _supported(world,b):return {}
  ids[id]=_row_identity(b,rows[id].has("motion"))
  if ids[id].is_empty():return {}
 return {"state":rows,"instances":ids}
static func witnesses(world:Node)->Dictionary:
 # Re-read actual native state independently from the serialized core.
 var data:=capture(world);var rows:Dictionary={}
 if data.is_empty():return {}
 for id:String in data.state:rows[id]=[data.instances[id],_canon(data.state[id]).sha256_text()]
 return rows
static func verifies(data:Variant,witness:Dictionary)->bool:
 if not data is Dictionary or not data.get("state") is Dictionary or not data.get("instances") is Dictionary or data.state.size()!=witness.size() or data.instances.size()!=witness.size():return false
 for id:String in data.state:
  if not witness.has(id) or not data.instances.has(id) or _canon(witness[id])!=_canon([data.instances[id],_canon(data.state[id]).sha256_text()]):return false
 return true
static func plan(world:Node,data:Variant,historical:bool,witness:Dictionary)->Dictionary:
 var live:=capture(world)
 if live.is_empty():return {}
 # Old version-1 snapshots had no changed-tree state and could capture
 # only the original authored roots. Never infer a different historical tree.
 if data==null:
  for b:Node3D in world.maples.values():
   if not b.unchanged_root():return {}
  data=live
 if not data is Dictionary or data.size()!=2 or not data.get("state") is Dictionary or not data.get("instances") is Dictionary or not Profile.valid(world,data.state):return {}
 if data.instances.size()!=world.maples.size():return {}
 for id:String in data.state:
  var native:=_row_identity(world.maples[id],data.state[id].has("motion"))
  if native.is_empty() or not data.instances.has(id) or _canon(data.instances[id])!=_canon(native):return {}
 # A boolean historical flag itself never authorizes mutations: only
 # the selector's independently sampled immutable witness does.
 if (_canon(data.state)!=_canon(live.state) or _canon(data.instances)!=_canon(live.instances)) and (not historical or not verifies(data,witness)):return {}
 return data.duplicate(true)
static func apply(world:Node,data:Dictionary):
 var current:=Profile.capture(world)
 for id:String in data.state:
  if current.has(id) and _canon(current[id])==_canon(data.state[id]):continue
  var b:Node3D=world.maples[id];var r:Dictionary=data.state[id]
  b.global_position=Profile._pt(r.position);b.velocity=Vector3.ZERO;b.requested_size=float(r.goal);b.current_size=float(r.size);b.spring_speed=float(r.spring)
  if b.hue!=float(r.hue):b.set_tree_hue(float(r.hue))
  b._apply_size()
  if r.has("motion"):
   # Already witnessed the exact rig, so these existing nodes are reused.
   b.restore_motion_staging(r.motion)
  elif b.rig_active:
   b.alive=false;b.gait.blend=0.;b.gait.update_gait(0.,false,0.,b.gait.direction)
   b.gait.restore(b.model);b.gait.restore(b.outline);b.rig_active=false
  PhysicsServer3D.body_set_state(b.get_rid(),PhysicsServer3D.BODY_STATE_TRANSFORM,b.global_transform)
  b.reset_physics_interpolation()
static func matches(world:Node,data:Dictionary)->bool:
 var actual:=capture(world)
 return not actual.is_empty() and _canon(actual)==_canon(data)
# Exact committed presentation on failure includes explicit/default shader
# values, not just the logically equivalent floating hue.
static func _face_nodes(node:Node3D,rows:Array):
 rows.append([node,node.transform,node.visible])
 for child in node.get_children():
  if child is Node3D:_face_nodes(child,rows)
static func presentation(world:Node)->Dictionary:
 var rows:Dictionary={}
 for id:String in world.maples:
  var b:Node3D=world.maples[id];var uniforms:Array=[];var bones:Array=[];var nodes:Array=[];var gait:Dictionary={}
  for i in b.model.mesh.get_surface_count():
   var mat:ShaderMaterial=b.model.get_surface_override_material(i)
   uniforms.append([mat,mat.get_shader_parameter("hue_shift"),mat.get_shader_parameter("frozen_rest_pattern")])
  if is_instance_valid(b.gait):
   var f:RefCounted=b.gait.living_face
   for i in b.gait.skeleton.get_bone_count():bones.append([b.gait.skeleton.get_bone_pose_position(i),b.gait.skeleton.get_bone_pose_rotation(i),b.gait.skeleton.get_bone_pose_scale(i)])
   _face_nodes(b.gait.eyes,nodes)
   gait={"phase":b.gait.phase,"blend":b.gait.blend,"direction":b.gait.direction,"walking":b.gait.walking,"lift":b.gait.lift,"feet":b.gait.feet.duplicate(),"targets":b.gait.foot_targets.duplicate(),"face":[f.gaze,f.clock,f.awake_clock,f.next_blink,f.blink_start,f.alive_before,f.blink],"bones":bones,"nodes":nodes}
  rows[id]={"uniforms":uniforms,"gait":gait,"motion":[b.anchor,b.heading,b.alive_time,b.reorient_timer,b.gait_speed,b.alive,b.rig_active],"mesh":[b.model.mesh,b.model.skin,b.model.skeleton,b.outline.mesh,b.outline.skin,b.outline.skeleton]}
 return rows
static func restore_presentation(world:Node,data:Dictionary):
 for id:String in data:
  var b:Node3D=world.maples[id];var r:Dictionary=data[id]
  b.anchor=r.motion[0];b.heading=r.motion[1];b.alive_time=r.motion[2];b.reorient_timer=r.motion[3];b.gait_speed=r.motion[4];b.alive=r.motion[5];b.rig_active=r.motion[6]
  b.model.mesh=r.mesh[0];b.model.skin=r.mesh[1];b.model.skeleton=r.mesh[2];b.outline.mesh=r.mesh[3];b.outline.skin=r.mesh[4];b.outline.skeleton=r.mesh[5]
  for uniform:Array in r.uniforms:
   uniform[0].set_shader_parameter("hue_shift",uniform[1]);uniform[0].set_shader_parameter("frozen_rest_pattern",uniform[2])
  if r.gait.is_empty():continue
  var q:Dictionary=r.gait;var f:RefCounted=b.gait.living_face
  b.gait.phase=q.phase;b.gait.blend=q.blend;b.gait.direction=q.direction;b.gait.walking=q.walking;b.gait.lift=q.lift;b.gait.feet.assign(q.feet);b.gait.foot_targets.assign(q.targets)
  f.gaze=q.face[0];f.clock=q.face[1];f.awake_clock=q.face[2];f.next_blink=q.face[3];f.blink_start=q.face[4];f.alive_before=q.face[5];f.blink=q.face[6]
  for i in q.bones.size():
   var bone:Array=q.bones[i];b.gait.skeleton.set_bone_pose_position(i,bone[0]);b.gait.skeleton.set_bone_pose_rotation(i,bone[1]);b.gait.skeleton.set_bone_pose_scale(i,bone[2])
  for row:Array in q.nodes:row[0].transform=row[1];row[0].visible=row[2]
