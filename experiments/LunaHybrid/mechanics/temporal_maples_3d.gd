extends RefCounted
## Only the same already-rooted authored bodies. Native model, capsule and
## picker identities survive even a wake/run/re-root between checkpoints.
## Active gait and unsettled size remain outside the history contract.
const Profile=preload("res://mechanics/profile_maple_state_3d.gd")
const Maple=preload("res://world/maple_organic.gd")
static func _canon(v:Variant)->String:return JSON.stringify(JSON.parse_string(JSON.stringify(v,"",true,true)),"",true,true)
static func _identity(b:Node3D)->Array:
 if not is_instance_valid(b) or b.is_queued_for_deletion() or not b is Maple:return []
 if not is_instance_valid(b.model) or not is_instance_valid(b.outline) or not is_instance_valid(b.collider) or not is_instance_valid(b.pick) or not is_instance_valid(b.pick_shape):return []
 return [str(b.get_instance_id()),str(b.get_rid().get_id()),str(b.model.get_instance_id()),str(b.model.mesh.get_instance_id()),str(b.outline.get_instance_id()),str(b.rig.get_instance_id()),str(b.collider.get_instance_id()),str(b.collider.shape.get_rid().get_id()),str(b.pick.get_rid().get_id()),str(b.pick_shape.shape.get_rid().get_id()),str(b.variant)]
static func _body_ok(b:Node3D)->bool:
 if _identity(b).is_empty() or not b.quiet_root() or b.model.skin!=null or b.outline.skin!=null or b.model.get_parent()!=b.rig or b.outline.get_parent()!=b.rig or b.collider.get_parent()!=b or b.pick.get_parent()!=b or b.pick_shape.get_parent()!=b.pick or b.collider.disabled or b.pick_shape.disabled or b.collision_layer!=4 or b.collision_mask!=(1|2|4|8) or b.pick.collision_layer!=16 or b.pick.collision_mask!=0:return false
 if not b.collider.shape is CapsuleShape3D or not b.pick_shape.shape is ConvexPolygonShape3D:return false
 var factor:float=Maple.BASE_SCALE*b.current_size
 if absf(b.collider.shape.radius-b.stem_radius*factor)>.001 or absf(b.collider.shape.height-1.48*factor)>.001 or not b.collider.position.is_equal_approx(Vector3(.06,.74,0.)*factor) or not b.rig.scale.is_equal_approx(Vector3.ONE*factor) or not b.pick.scale.is_equal_approx(Vector3.ONE*b.current_size):return false
 for material:ShaderMaterial in b.leaf_materials:
  var color:Variant=material.get_shader_parameter("hue_shift")
  if color!=null and not is_equal_approx(float(color),b.hue):return false
  if color==null and not is_zero_approx(b.hue):return false
 return true
static func capture(world:Node)->Dictionary:
 var rows:=Profile.capture(world);var ids:Dictionary={}
 if rows.size()!=world.maples.size() or not Profile.valid(world,rows):return {}
 for id:String in world.maples:
  var b:Node3D=world.maples[id]
  if b.entity_id!=id or not _body_ok(b) or rows[id].has("motion"):return {}
  ids[id]=_identity(b)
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
 if _canon(data.instances)!=_canon(live.instances):return {}
 for r:Dictionary in data.state.values():
  if r.has("motion"):return {}
 # A boolean historical flag itself never authorizes mutations: only
 # the selector's independently sampled immutable witness does.
 if _canon(data.state)!=_canon(live.state) and (not historical or not verifies(data,witness)):return {}
 return data.duplicate(true)
static func apply(world:Node,data:Dictionary):
 var current:=Profile.capture(world)
 for id:String in data.state:
  if current.has(id) and _canon(current[id])==_canon(data.state[id]):continue
  var b:Node3D=world.maples[id];var r:Dictionary=data.state[id]
  b.global_position=Profile._pt(r.position);b.velocity=Vector3.ZERO;b.requested_size=float(r.goal);b.current_size=float(r.size);b.spring_speed=float(r.spring)
  if b.hue!=float(r.hue):b.set_tree_hue(float(r.hue))
  b._apply_size()
  PhysicsServer3D.body_set_state(b.get_rid(),PhysicsServer3D.BODY_STATE_TRANSFORM,b.global_transform)
  b.reset_physics_interpolation()
static func matches(world:Node,data:Dictionary)->bool:
 var actual:=capture(world)
 return not actual.is_empty() and _canon(actual)==_canon(data)
# Exact committed presentation on failure includes explicit/default shader
# values, not just the logically equivalent floating hue.
static func presentation(world:Node)->Dictionary:
 var rows:Dictionary={}
 for id:String in world.maples:
  var uniforms:Array=[]
  for mat:ShaderMaterial in world.maples[id].leaf_materials:uniforms.append(mat.get_shader_parameter("hue_shift"))
  rows[id]=uniforms
 return rows
static func restore_presentation(world:Node,data:Dictionary):
 for id:String in data:
  var mats:Array=world.maples[id].leaf_materials
  for i in mats.size():mats[i].set_shader_parameter("hue_shift",data[id][i])
