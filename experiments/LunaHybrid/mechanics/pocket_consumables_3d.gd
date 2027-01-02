extends Node3D
const RestBody=preload("res://mechanics/item_rest_body_3d.gd")
const StopMotion=preload("res://mechanics/hourglass_stop_motion_3d.gd")
## Six initially visible F6 pockets; each contains one persistent rigid body or is
## empty. The approved HUD projects IDs, never creates inventory objects.
const Models=preload("res://mechanics/consumable_models_3d.gd")
const DropPuff=preload("res://mechanics/physical_drop_puff_3d.gd")
const ItemBank=preload("res://items3d/item_bank_3d.gd")
const ItemIcons=preload("res://items3d/item_icon_bank.gd")
const Tools=preload("res://tools3d/held_tools.gd")
const Profile=preload("res://scripts/runtime2d/consumable_profile_2d.gd")
const Stage=preload("res://world/hybrid_stage.gd")
const DRAG_SLOP:=12.
const REACH:=1.6
const BITE_TIME:=.26
const END_TIME:=.49
const FOOD_SIZE_MIN:=.5
const FOOD_SIZE_MAX:=2.
var world:Node3D
var gameplay:Node
var ui:Node
var slots:Array[String]=["","","","","",""]
var capacity:=6
var records:Dictionary={}
# Consumed native bodies are inaccessible, but retained for the bounded
# in-process history window. Disk profiles never serialize these nodes.
const RETIRED_SECONDS:=75.
const RETIRED_LIMIT:=96
var retired:Dictionary={}
var pointer:=Vector2.INF
var candidate:Dictionary={}
var drag:Dictionary={}
var offer_press:Dictionary={}
var throw_press:Dictionary={}
var switch_press:=false
var eating:Dictionary={}
var pickup_flight:Dictionary={}
var consumed:=0
var last_consumed:=""
var last_rejection:=""

func setup(owner:Node3D,g:Node):
 world=owner;gameplay=g;ui=g.hud;name="PhysicalPocketConsumables"
 # The ordinary F6 donut carries no effects until deliberately edited.
 create_consumable("DONUT","food",[],1)
 _sync()

func owns(id:String)->bool:return records.has(id)
func first_free_slot()->int:
 for i:int in capacity:
  if slots[i].is_empty():return i
 return -1
# A bag is a visible prefix of its persistent storage. Hiding a slot
# neither deletes a body nor frees it for a new pickup. Expansion restores
# the same slot and identity, just as in the original F6 inventory.
func set_capacity(value:int)->bool:
 if value<0 or value>ui.hud.BAG_MAX or busy() or not drag.is_empty() or not candidate.is_empty() or not pickup_flight.is_empty():return false
 if value>slots.size():
  while slots.size()<value:slots.append("")
 capacity=value
 _sync()
 return true
func active_id()->String:
 var i:int=ui.hud.slot_selected
 return slots[i] if i>=0 and i<capacity and owns(slots[i]) and records[slots[i]].slot==i else ""
func selected()->bool:return not active_id().is_empty()
func active_record()->Dictionary:return records.get(active_id(),{})
func busy()->bool:return not eating.is_empty()
func portions(id:String)->int:return int(records[id].portions) if owns(id) else 0
func _alchemy()->Node:
 return gameplay.get("alchemy") if "alchemy" in gameplay else null
func _supports(kind:String,effects:Array)->bool:
 if kind=="food":
  return Profile.valid_effects(effects,true) and effects.all(func(e):return e.id=="HEAL")
 var a:=_alchemy()
 return kind=="drink" and Profile.valid_effects(effects,false) and is_instance_valid(a) and a.has_method("supports_dose") and a.supports_dose(effects)
func _dose_color(effects:Array)->Color:
 var a:=_alchemy()
 var color:=Color("#e83667")
 if is_instance_valid(a) and a.has_method("dose_color"):color=a.dose_color(effects)
 return ItemBank.visual_tint(effects,color)
func make_dose_model(effects:Array)->Node3D:return Models.vial(_dose_color(effects),effects)
func _sync():
 ui.hud.items.assign(slots.slice(0,capacity))
 for id:String in records:
  var r:Dictionary=records[id]
  ui.hud.instance_item_art[id]=ItemBank.food_variant(id) if r.kind=="food" else ItemIcons.dose_key(ItemBank.family(r.effects),_dose_color(r.effects))
 if not selected():ui.hud.slot_selected=-1
 ui.hud.queue_redraw()

func create_consumable(id:String,kind:String,effects:Array,slot:int=-1,position:Vector3=Vector3.INF,portions_value:int=1,lake_birth:Dictionary={})->bool:
 if not id.is_valid_identifier() or owns(id) or retired.has(id) or id=="LUNA" or gameplay.foxes.has(id) or (is_instance_valid(world.lake) and world.lake.owns_clone(id)) or gameplay.wands.is_identity(id) or id.length()>96 or not _supports(kind,effects) or portions_value<1 or portions_value>16:return false
 if slot>=capacity or slot< -1 or (slot>=0 and not slots[slot].is_empty()):return false
 if not lake_birth.is_empty() and not world.lake.item_birth.permits_factory(id,kind,effects,slot,position,lake_birth):return false
 var model:=Models.food(id) if kind=="food" else make_dose_model(effects)
 var body:=RestBody.new();body.name="Pocket_"+id;body.set_meta("pocket_id",id)
 body.freeze=true;body.collision_layer=0;body.collision_mask=0;body.continuous_cd=true
 body.contact_monitor=true;body.max_contacts_reported=6;body.linear_damp=.6;body.angular_damp=1.5
 var mat:=PhysicsMaterial.new();mat.friction=.82;mat.bounce=.55 if kind=="food" else .24;body.physics_material_override=mat
 add_child(body);body.add_child(model);body.global_position=world.player.global_position;body.hide()
 var orientation:=Basis.IDENTITY
 var placed:=Transform3D(orientation,Vector3.ZERO)*Tools.bounds(model)
 var shape:=BoxShape3D.new();shape.size=placed.size.max(Vector3(.10,.18,.10))
 var c:=CollisionShape3D.new();c.shape=shape;body.add_child(c)
 body.mass=.78 if kind=="food" else 1.55
 var transform:=Transform3D(orientation,-placed.get_center()+Vector3.DOWN*(shape.size.y-placed.size.y)*.5)
 model.transform=transform
 var row:Dictionary={"id":id,"kind":kind,"effects":effects.duplicate(true),"edible":true,"portions":portions_value,"spent_count":0,"portion_revision":0,"slot":slot,"body":body,"model":model,"collider":c,"ground_transform":transform,"base_ground_transform":transform,"base_box":shape.size,"size":1.,"size_current":1.,"size_velocity":0.,"pace":1.,"last_support":Vector3.INF}
 records[id]=row
 if slot>=0:slots[slot]=id
 else:
  var anchor:=_floor_anchor(row,position) if lake_birth.is_empty() else position
  if not lake_birth.is_empty():
   row.edible=lake_birth.edible;row.portions=int(lake_birth.portions)
   if kind=="food":install_food_size(row,float(lake_birth.size))
   if not world.lake.item_birth.clear_anchor(row,anchor):
    records.erase(id);body.queue_free();return false
  if not anchor.is_finite():records.erase(id);body.queue_free();return false
  _place(row,anchor)
 _sync()
 return true

# Physical food scale is the same bounded F6 parameter (not a visual skin
# or a new consumable). All poses and transactions use this base geometry.
func valid_food_size(value:Variant)->bool:
 return (value is float or value is int) and is_finite(float(value)) and float(value)>=FOOD_SIZE_MIN and float(value)<=FOOD_SIZE_MAX
func size_busy(r:Dictionary)->bool:
 return r.kind=="food" and (absf(float(r.size_current)-float(r.size))>.001 or absf(float(r.size_velocity))>.005)
func food_box(r:Dictionary,value:float)->Vector3:return Vector3(r.base_box)*value
func _shape_for(r:Dictionary,value:float)->BoxShape3D:
 var shape:=BoxShape3D.new();shape.size=food_box(r,value);return shape

# A grounded resize keeps the actual lowest point above its supporting
# surface, checking the volume and every footprint sample rather than
# merely changing the model scale or pushing neighbouring bodies away.
# Same conservative envelopes as the full rewind transaction. Leave a
# small cushion so a settling rotated food cannot become impossible to
# serialize simply because a neighbouring capsule grazes its box corner.
func _occupied_growth_envelope(r:Dictionary,bounds:AABB)->bool:
 var participants:Array[Node3D]=[world.player]
 participants.append_array(gameplay.foxes.values())
 participants.append_array(world.lake.clones.values())
 participants.append_array(world.maples.values())
 for record:Dictionary in gameplay.inventory.records.values():
  if not record.carried and is_instance_valid(record.body):participants.append(record.body)
 for record:Dictionary in records.values():
  if record.id!=r.id and record.slot<0 and is_instance_valid(record.body):participants.append(record.body)
 for actor:Node3D in participants:
  if not is_instance_valid(actor) or not actor.is_visible_in_tree() or not actor is CollisionObject3D or actor.collision_layer==0:continue
  for c:CollisionShape3D in actor.find_children("*","CollisionShape3D",true,false):
   if c.disabled or c.shape==null:continue
   var size:=Vector3.ZERO
   if c.shape is CapsuleShape3D:size=Vector3(c.shape.radius*2.,c.shape.height,c.shape.radius*2.)
   elif c.shape is BoxShape3D:size=c.shape.size
   elif c.shape is SphereShape3D:size=Vector3.ONE*c.shape.radius*2.
   elif c.shape is CylinderShape3D:size=Vector3(c.shape.radius*2.,c.shape.height,c.shape.radius*2.)
   if size.is_zero_approx():continue
   var other:=c.global_transform*AABB(-size*.5,size)
   if bounds.grow(.08).intersects(other):return true
 return false
func _resize_pose(r:Dictionary,value:float,require_support:bool)->Transform3D:
 if r.is_empty() or r.kind!="food" or not valid_food_size(value) or not is_instance_valid(r.body):return Transform3D(Basis.IDENTITY,Vector3.INF)
 var b:RigidBody3D=r.body
 if int(r.slot)>=0:return b.global_transform if b.freeze and not b.visible and r.model.get_parent()==b else Transform3D(Basis.IDENTITY,Vector3.INF)
 if b.freeze or not b.visible or b.has_meta("alchemy_rooted") or r.model.get_parent()!=b or not _same_region(b.global_position):return Transform3D(Basis.IDENTITY,Vector3.INF)
 var basis:=b.global_basis.orthonormalized()
 var old_size:Vector3=r.collider.shape.size
 var new_size:=food_box(r,value)
 var old_bounds:=Transform3D(basis,b.global_position)*AABB(-old_size*.5,old_size)
 var next_bounds:=Transform3D(basis,b.global_position)*AABB(-new_size*.5,new_size)
 var stage:=_stage_for(b.global_position)
 var at:=b.global_position
 var space:=world.get_world_3d().direct_space_state
 var q:=PhysicsRayQueryParameters3D.create(Vector3(at.x,old_bounds.position.y+.16,at.z),Vector3(at.x,old_bounds.position.y-.15,at.z),1)
 q.exclude=[b.get_rid()]
 var hit:=space.intersect_ray(q)
 var supported:bool=not hit.is_empty() and hit.collider is StaticBody3D and not hit.collider.has_meta("temporary_alchemy_support") and hit.normal.y>.65 and absf(float(hit.position.y)-old_bounds.position.y)<.13 and not stage.in_water(hit.position)
 if require_support and not supported:return Transform3D(Basis.IDENTITY,Vector3.INF)
 if supported:
  at.y+=old_bounds.position.y-next_bounds.position.y
  var floor_y:float=hit.position.y
  if next_bounds.position.y+at.y-b.global_position.y<floor_y+.008:at.y+=floor_y+.008-(next_bounds.position.y+at.y-b.global_position.y)
  var footprint:=Transform3D(basis,at)*AABB(-new_size*.5,new_size)
  var extent:=Vector2(footprint.size.x,footprint.size.z)*.42
  for x:float in [-extent.x,0.,extent.x]:
   for z:float in [-extent.y,0.,extent.y]:
    var p:=Vector3(at.x+x,floor_y,at.z+z)
    if not stage.is_walkable(p) or stage.in_water(p):return Transform3D(Basis.IDENTITY,Vector3.INF)
    var ray:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.13,p-Vector3.UP*.14,1)
    ray.exclude=[b.get_rid()]
    var h:=space.intersect_ray(ray)
    if h.is_empty() or not h.collider is StaticBody3D or h.normal.y<.65 or absf(float(h.position.y)-floor_y)>.10:return Transform3D(Basis.IDENTITY,Vector3.INF)
 if value>float(r.size_current)+.001:
  var bounds:=Transform3D(basis,at)*AABB(-new_size*.5,new_size)
  if _occupied_growth_envelope(r,bounds):return Transform3D(Basis.IDENTITY,Vector3.INF)
 var box:=_shape_for(r,value);box.size=(box.size-Vector3.ONE*.012).max(Vector3.ONE*.025)
 var check:=PhysicsShapeQueryParameters3D.new();check.shape=box;check.transform=Transform3D(basis,at);check.collision_mask=1|2|4|8;check.exclude=[b.get_rid()];check.margin=.001
 if not space.intersect_shape(check,1).is_empty():return Transform3D(Basis.IDENTITY,Vector3.INF)
 return Transform3D(basis,at)
func can_resize_food(r:Dictionary,value:float)->bool:
 return not r.is_empty() and r.kind=="food" and not size_busy(r) and _resize_pose(r,value,true).origin.is_finite()
func _write_food_size(r:Dictionary,value:float,pose:Transform3D):
 var b:RigidBody3D=r.body
 var base:Transform3D=r.base_ground_transform
 r.collider.shape=_shape_for(r,value)
 r.ground_transform=Transform3D(base.basis.scaled(Vector3.ONE*value),base.origin*value)
 r.size_current=value
 if r.model.get_parent()==b:r.model.transform=r.ground_transform
 if r.slot<0:
  var dy:=pose.origin.y-b.global_position.y
  b.global_transform=pose
  if r.last_support.is_finite():r.last_support+=Vector3.UP*dy
  b.sleeping=false
# The true restore transaction has already checked all final geometry.
# Never use this for ordinary play or an episode.
func install_food_size(r:Dictionary,value:float)->bool:
 if r.kind!="food" or not valid_food_size(value):return false
 var b:RigidBody3D=r.body
 _write_food_size(r,value,b.global_transform)
 r.size=value;r.size_velocity=0.
 return true
# Shared authorized mutation: both the actual editor and absent Luna have
# the same physical wand, same food, reach, support and target geometry.
func request_food_size(r:Dictionary,value:float)->bool:
 if r.is_empty() or records.get(r.id,{})!=r or not gameplay.wands.hack_wand_basic() or selected() or busy() or not gameplay.eyes_open() or not valid_food_size(value) or r.slot<0 and not _reachable(r):return false
 var ordinary:bool=ui.editor.visible and (ui.editor.id==r.id and food_editor_valid(r.id) or ui.editor.id=="ITEM_"+r.id and gameplay.direct_hack.system_lease_valid(ui.editor.id) and r.slot>=0)
 var absent:bool=is_instance_valid(gameplay.time_forward) and gameplay.time_forward.active() and gameplay.time_forward.subject==world.player and gameplay.active_tool=="time-button"
 if not ordinary and not absent:return false
 if is_equal_approx(value,float(r.size)) and not size_busy(r):return true
 if not can_resize_food(r,value):return false
 r.size=value;r.size_velocity=0.
 return true
func _tick_food_size(r:Dictionary,dt:float):
 if not size_busy(r):
  if not is_equal_approx(float(r.size_current),float(r.size)):
   var final_pose:=_resize_pose(r,float(r.size),false)
   if final_pose.origin.is_finite():_write_food_size(r,float(r.size),final_pose)
   else:r.size=r.size_current
  r.size_velocity=0.;return
 var current:float=r.size_current;var goal_size:float=r.size
 r.size_velocity=(float(r.size_velocity)+(goal_size-current)*175.*dt)*exp(-15.*dt)
 var next:=clampf(current+float(r.size_velocity)*dt,FOOD_SIZE_MIN,FOOD_SIZE_MAX)
 var pose:=_resize_pose(r,next,false)
 if pose.origin.is_finite():_write_food_size(r,next,pose)
 else:
  r.size_velocity=0.
  var final_pose:=_resize_pose(r,goal_size,false)
  if final_pose.origin.is_finite():_write_food_size(r,goal_size,final_pose)
  else:r.size=r.size_current

func _stage_for(point:Vector3)->Node3D:return world.lake.cave if point.x>20. else world.lake.meadow
func _same_region(p:Vector3)->bool:return (p.x>20.)==(world.player.global_position.x>20.)
func _clear_line(to:Vector3,body:RigidBody3D)->bool:
 var q:=PhysicsRayQueryParameters3D.create(world.player.global_position+Vector3.UP*.43,to,1|4|8);q.exclude=[world.player.get_rid(),body.get_rid()]
 return world.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
func _reachable(r:Dictionary)->bool:
 var b:RigidBody3D=r.body
 if not is_instance_valid(b):return false
 var stopped:bool=gameplay.world_clock.simulation_scale()<=0. and StopMotion.owns(b)
 # Positive-rate reach keeps the exact former native speed threshold.
 var velocity:Vector3=StopMotion.linear(b,float(r.pace)) if stopped else b.linear_velocity
 return r.slot<0 and not b.has_meta("alchemy_rooted") and (not b.freeze or stopped) and b.visible and _same_region(b.global_position) and b.global_position.distance_to(world.player.global_position)<=REACH and absf(velocity.y)<.8 and Vector2(velocity.x,velocity.z).length()<.7 and _clear_line(b.global_position,b)
func pointed(screen:Vector2)->String:
 if not screen.is_finite():return ""
 var h:Dictionary=gameplay.cursor_ray(screen)
 if h.is_empty() or not h.collider.has_meta("pocket_id"):return ""
 var id:String=h.collider.get_meta("pocket_id")
 return id if owns(id) and records[id].body==h.collider else ""
func _floor_anchor(r:Dictionary,p:Vector3)->Vector3:
 return print_floor_anchor(r.collider.shape,p,r.body.get_rid())
# Identical real placement transaction for a printer preview and existing
# native body; a preview has no RID, cannot create a physics placeholder.
func print_floor_anchor(shape:BoxShape3D,p:Vector3,ignored:=RID())->Vector3:
 if not p.is_finite() or not _same_region(p) or p.distance_to(world.player.global_position)>REACH or not world.stage.is_walkable(p) or world.stage.in_water(p):return Vector3.INF
 var excluded:Array[RID]=[]
 if ignored.is_valid():excluded.append(ignored)
 var ray_excluded:Array[RID]=excluded.duplicate();ray_excluded.append(world.player.get_rid())
 var sight:=PhysicsRayQueryParameters3D.create(world.player.global_position+Vector3.UP*.43,p+Vector3.UP*.14,1|4|8);sight.exclude=ray_excluded
 var space:=world.get_world_3d().direct_space_state
 if not space.intersect_ray(sight).is_empty():return Vector3.INF
 var q:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.20,p-Vector3.UP*.15,1);q.exclude=excluded
 var h:=space.intersect_ray(q)
 if h.is_empty() or not h.collider is StaticBody3D or h.collider.has_meta("temporary_alchemy_support") or h.normal.y<.65 or absf(h.position.y-p.y)>.12:return Vector3.INF
 var at:Vector3=h.position+Vector3.UP*(shape.size.y*.5+.075)
 var check:=PhysicsShapeQueryParameters3D.new();check.shape=shape;check.transform=Transform3D(Basis.IDENTITY,at);check.collision_mask=1|2|4|8;check.exclude=excluded
 if not space.intersect_shape(check,1).is_empty():return Vector3.INF
 return at
func _surface(r:Dictionary,screen:Vector2)->Vector3:
 if not get_viewport().get_visible_rect().has_point(screen) or not ui.hud.hit(screen).is_empty():return Vector3.INF
 var p:Vector3=world.camera.project_ray_origin(screen)
 var q:=PhysicsRayQueryParameters3D.create(p,p+world.camera.project_ray_normal(screen)*70.,1|4);q.exclude=[world.player.get_rid(),r.body.get_rid()]
 var h:=world.get_world_3d().direct_space_state.intersect_ray(q)
 return _floor_anchor(r,h.position) if not h.is_empty() and h.collider is StaticBody3D and h.normal.y>=.65 else Vector3.INF
func _park(r:Dictionary):
 var m:Node3D=r.model;var b:RigidBody3D=r.body
 if m.get_parent()!=b:m.reparent(b,false)
 m.transform=r.ground_transform;m.show()
func _release_clear(r:Dictionary,p:Vector3)->bool:
 var sweep:=PhysicsShapeQueryParameters3D.new();sweep.shape=r.collider.shape;sweep.transform=Transform3D(Basis.IDENTITY,p);sweep.collision_mask=1|2|4|8;sweep.exclude=[r.body.get_rid()]
 sweep.motion=Vector3.UP*(13. if r.kind=="food" else 10.)*Stage.UNIT
 var space:=world.get_world_3d().direct_space_state
 var clear:=space.cast_motion(sweep)
 if clear.size()!=2 or clear[0]<.997:return false
 sweep.transform.origin+=sweep.motion;sweep.motion=Vector3.ZERO
 return space.intersect_shape(sweep,1).is_empty()
func _place(r:Dictionary,p:Vector3):
 _finish_pickup()
 var b:RigidBody3D=r.body
 if r.slot>=0:slots[r.slot]=""
 r.slot=-1;r.last_support=p
 b.reset_rest()
 StopMotion.discard(b)
 _park(r)
 b.freeze=true;b.global_transform=Transform3D(Basis.IDENTITY,p+Vector3.UP*(13. if r.kind=="food" else 10.)*Stage.UNIT)
 b.collision_layer=4;b.collision_mask=1|2|4|8;b.show();b.freeze=false;b.sleeping=false
 b.linear_velocity=Vector3.DOWN*8.*Stage.UNIT;b.angular_velocity=Vector3.ZERO
 if gameplay.world_clock.simulation_scale()<=0.:
  StopMotion.hold(b,1.);r.pace=0.
 if ui.hud.slot_selected>=0 and not selected():ui.hud.slot_selected=-1
func _store(r:Dictionary,slot:int)->bool:
 if slot<0 or slot>=capacity or not slots[slot].is_empty() or not _reachable(r) or size_busy(r):return false
 _finish_pickup()
 var b:RigidBody3D=r.body;var m:Node3D=r.model
 var origin:Transform3D=m.global_transform
 b.reset_rest()
 StopMotion.discard(b)
 b.freeze=true;b.collision_layer=0;b.collision_mask=0;b.linear_velocity=Vector3.ZERO;b.angular_velocity=Vector3.ZERO
 m.reparent(self,true);m.global_transform=origin;m.show();b.hide()
 r.slot=slot;slots[slot]=r.id;pickup_flight={"id":r.id,"origin":origin,"age":0.}
 _select(slot);_sync()
 if is_instance_valid(gameplay.notebook):gameplay.notebook.on_player_item_pickup(r.id,b)
 return true
func _finish_pickup():
 if pickup_flight.is_empty():return
 var r:Dictionary=records.get(pickup_flight.id,{})
 if not r.is_empty():_park(r)
 pickup_flight={}
func pick_pointed(screen:Vector2)->bool:
 var id:=pointed(screen)
 if id.is_empty():return false
 if _available() and not busy():_store(records[id],first_free_slot())
 return true # a rejected deliberate item action never becomes a tool action
func _select(slot:int):
 gameplay.cancel_pointer();gameplay.tool_show=0.;gameplay.tool_blend=0.
 if is_instance_valid(gameplay.held_mesh):gameplay.held_mesh.hide()
 gameplay.grip.restore(world.girl,true)
 ui.hud.slot_selected=slot;ui._cancel_compass_drag();ui._cancel_hourglass_drag(true);ui.hud.queue_redraw()
func select_slot(slot:int)->bool:
 if slot<0 or slot>=capacity or not owns(slots[slot]):return false
 _select(slot);return true
func deselect():
 ui.hud.slot_selected=-1;ui.hud.queue_redraw()
func _available()->bool:
 return (not world.player.has_meta("alchemy_ice_active") or (busy() and eating.get("bitten",false))) and gameplay.eyes_open() and not gameplay.modal() and (not is_instance_valid(gameplay.camera_runtime) or not gameplay.camera_runtime.released_luna) and not gameplay.magic_held and not Input.is_key_pressed(KEY_SHIFT) and not gameplay.portals.player_transit.active() and not gameplay.door_runtime.busy() and not gameplay.phantom_wand.active() and not gameplay.slap.busy() and gameplay.inventory.dragging_id.is_empty() and gameplay.health>0. and not ui.hud.wheel_open and not ui.hud.catalog_open and not ui.hud.map_large
func _valid_dose(r:Dictionary)->bool:
 return not r.is_empty() and not size_busy(r) and bool(r.edible) and int(r.portions)>0 and _supports(r.kind,r.effects) and (r.slot>=0 and slots[r.slot]==r.id and active_id()==r.id or _reachable(r))
func consume_active()->bool:return _begin_consume(active_id())
func _begin_consume(id:String)->bool:
 var r:Dictionary=records.get(id,{})
 if busy() or not _available() or (selected() and active_id()!=id) or not _valid_dose(r):return false
 _finish_pickup();gameplay.cancel_pointer();gameplay.click_goal=Vector3.INF;gameplay.click_run=false
 gameplay.tool_show=0.;gameplay.tool_blend=0.
 if is_instance_valid(gameplay.held_mesh):gameplay.held_mesh.hide()
 gameplay.grip.restore(world.girl,true)
 var b:RigidBody3D=r.body;var m:Node3D=r.model
 eating={"id":id,"kind":r.kind,"slot":r.slot,"age":0.,"bitten":false,"was_ground":r.slot<0,"origin":b.global_transform}
 if r.slot<0:b.freeze=true;b.collision_layer=0;b.collision_mask=0
 m.reparent(world.girl.rig,false);m.show();b.hide()
 ui._consume_offer={}
 return true
func _still_valid(r:Dictionary)->bool:
 if r.is_empty() or not bool(r.edible) or r.portions<=0 or not _supports(r.kind,r.effects):return false
 if eating.was_ground:return r.slot<0 and _same_region(r.body.global_position) and r.body.global_position.distance_to(world.player.global_position)<=REACH and _clear_line(r.body.global_position,r.body)
 return r.slot==eating.slot and active_id()==r.id
func _apply(r:Dictionary)->bool:
 if r.kind=="drink":
  var a:=_alchemy()
  return is_instance_valid(a) and a.apply_dose(r.effects)
 for e:Dictionary in r.effects:
  if e.id=="HEAL":gameplay.health=minf(gameplay.max_health,gameplay.health+float(e.value))
 return true
func retire_native(r:Dictionary,stamp:float):
 if r.slot>=0 and slots[r.slot]==r.id:slots[r.slot]=""
 records.erase(r.id);ui.hud.instance_item_art.erase(r.id)
 r.slot=-1;r.portions=0
 _park(r);var b:RigidBody3D=r.body
 b.freeze=true;b.collision_layer=0;b.collision_mask=0;b.linear_velocity=Vector3.ZERO;b.angular_velocity=Vector3.ZERO;b.hide();r.model.hide()
 retired[r.id]={"row":r,"stamp":stamp}
func _trim_retired():
 var now:float=gameplay.world_clock.world_seconds
 for id:String in retired.keys():
  if now-float(retired[id].stamp)<=RETIRED_SECONDS and retired.size()<=RETIRED_LIMIT:continue
  var r:Dictionary=retired[id].row
  if is_instance_valid(r.body):r.body.queue_free()
  retired.erase(id)
func _spend(r:Dictionary):
 r.portions-=1;r.spent_count+=1;consumed+=1;last_consumed=r.id
 if r.portions==0:
  if is_instance_valid(gameplay.alchemy) and is_instance_valid(gameplay.alchemy.item_glow):gameplay.alchemy.item_glow.clear_body(r.body)
  retire_native(r,gameplay.world_clock.world_seconds);_trim_retired()
 _sync()
func _end_use():
 if eating.is_empty():return
 var r:Dictionary=records.get(eating.id,{})
 if not r.is_empty():
  _park(r)
  var b:RigidBody3D=r.body
  if eating.was_ground:
   b.global_transform=eating.origin;b.collision_layer=4;b.collision_mask=1|2|4|8;b.freeze=false;b.show();b.sleeping=false
  else:b.hide()
 eating={};gameplay.grip.restore(world.girl,true)
func _cancel_gestures():
 if is_instance_valid(ui) and is_instance_valid(ui.physical_drag):ui.physical_drag.finish("pocket")
 candidate={};drag={};offer_press={};throw_press={};switch_press=false
 if is_instance_valid(ui) and is_instance_valid(ui.hud):ui.hud.dragged_item="";ui.hud.drag_world_blend=0.;ui.hud.queue_redraw()

func tick_pose(dt:float)->bool:
 if not busy():return false
 var r:Dictionary=records.get(eating.id,{})
 if not _available() or (not eating.bitten and not _still_valid(r)):_end_use();return false
 var before:float=eating.age;eating.age+=gameplay.world_clock.luna_delta(dt)
 if before<BITE_TIME and eating.age>=BITE_TIME and not eating.bitten:
  if not _apply(r):_end_use();return false
  eating.bitten=true;_spend(r)
  if not owns(r.id):r={} # Final native tombstone must stay parked, not follow wrist.
 if eating.age>=END_TIME:_end_use();return false
 if is_instance_valid(gameplay.held_mesh):gameplay.held_mesh.hide()
 gameplay.grip.restore(world.girl,true)
 var girl:Node3D=world.girl;var rig:Skeleton3D=girl.rig
 var u:=smoothstep(0.,.20,float(eating.age))*(1.-smoothstep(.31,END_TIME,float(eating.age)))
 var head:Transform3D=rig.get_bone_global_pose(girl.joints.Head)
 var mouth:=head*Vector3(.015,.07,.29)
 var goal:=Vector3(.22,1.08,.24).lerp(mouth-Vector3(.10,.055,-.035),u)
 girl.rot("Head",-.15+.13*u,.035*u)
 gameplay.grip._arm(girl,"R",goal,u*.85+.15)
 rig.force_update_all_bone_transforms()
 var wrist_i:int=girl.joints.WristR
 var wrist:Vector3=rig.get_bone_global_pose(wrist_i).origin
 var dir:Vector3=(mouth-wrist).normalized()
 var eb:=rig.get_bone_global_pose(girl.joints.ElbowR).basis
 rig.set_bone_pose_rotation(wrist_i,(eb.inverse()*Basis(Quaternion(Vector3.DOWN,dir))).orthonormalized().get_rotation_quaternion())
 rig.force_update_all_bone_transforms()
 if not r.is_empty() and is_instance_valid(r.model):
  var m:Node3D=r.model
  var basis:=Basis(Vector3.RIGHT,lerpf(.25,1.25,u)) if eating.kind=="food" else Basis(Vector3.RIGHT,lerpf(.06,-.88,u))
  m.basis=basis.scaled(Vector3.ONE*float(r.size_current)/maxf(.25,girl.scale.x));m.position=wrist+dir*.095
 return true

func sync_field(dt:float):
 if dt>0.:_trim_retired()
 if not pickup_flight.is_empty():
  var r:Dictionary=records.get(pickup_flight.id,{})
  if r.is_empty():pickup_flight={}
  else:
   pickup_flight.age+=dt
   var u:=smoothstep(0.,.24,float(pickup_flight.age))
   var target:Vector3=world.player.global_position+Vector3.UP*.65*world.physical_size
   var m:Node3D=r.model;var origin:Transform3D=pickup_flight.origin
   m.global_transform=Transform3D(origin.basis.scaled(Vector3.ONE*maxf(.05,1.-u*.85)),origin.origin.lerp(target,u)+Vector3.UP*.20*sin(PI*u))
   if u>=1.:_finish_pickup()
 for r:Dictionary in records.values():
  if gameplay.world_clock.simulation_scale()>0. and r.kind=="food" and not (busy() and r.id==eating.id):_tick_food_size(r,minf(.035,dt*gameplay.world_clock.simulation_scale()))
  if r.slot>=0 or (busy() and r.id==eating.id):continue
  var b:RigidBody3D=r.body
  var pace:float=gameplay.world_clock.simulation_scale()
  b.rest_pace=pace
  b.rest_suspended=gameplay.pull_target==b or gameplay.direct_hack.dragging_subject(b)
  if pace<=0.:
   b.reset_rest()
   StopMotion.hold(b,float(r.pace));r.pace=0.;b.gravity_scale=0.;continue
  if float(r.pace)<=0.:
   StopMotion.resume(b,pace);r.pace=pace
  elif not is_equal_approx(pace,float(r.pace)):
   b.linear_velocity*=pace/float(r.pace);b.angular_velocity*=pace/float(r.pace);r.pace=pace
  b.gravity_scale=gameplay.gravity_for("AFFECTS_OBJECTS")*pace*pace
  b.linear_damp=.6*pace
  if b.global_position.y< -3. and r.last_support.is_finite():
   b.global_position=r.last_support;b.linear_velocity=Vector3.ZERO;b.angular_velocity=Vector3.ZERO

func _slot_at(point:Vector2)->int:
 if not ui.hud.bag_open:return -1
 for i in capacity:
  if ui.hud.slot_visual_rect(i).has_point(point):return i
 return -1
func update_offer():
 if not _available() or busy() or not drag.is_empty():
  ui._consume_offer={};return
 var id:=active_id();var r:Dictionary=records.get(id,{})
 var bounds:=Rect2()
 if not id.is_empty():
  if not ui.hud.bag_open:ui._consume_offer={};return
  if _valid_dose(r):
   bounds=ui.hud.slot_visual_rect(r.slot)
   for i in range(r.slot%ui.hud.BAG_COLUMNS,capacity,ui.hud.BAG_COLUMNS):bounds=bounds.merge(ui.hud.slot_visual_rect(i))
 else:
  var former:Dictionary=records.get(str(ui._consume_offer.get("id","")),{})
  if not former.is_empty() and former.slot<0 and _valid_dose(former) and (ui._consume_offer.get("hover",Rect2()) as Rect2).has_point(pointer):r=former
  else:r=records.get(pointed(pointer),{}) if ui.hud.hit(pointer).is_empty() else {}
  if not r.is_empty() and r.slot<0 and _valid_dose(r):
   var p:Vector2=world.camera.unproject_position(r.body.global_position)
   bounds=Rect2(p-Vector2(23.,30.),Vector2(46.,50.))
 if r.is_empty() or not _valid_dose(r) or not bounds.has_area():
  ui._consume_offer={};return
 var k:float=ui.hud.vitals_scale(get_viewport().get_visible_rect().size)
 var label:String="Съесть" if r.kind=="food" else "Выпить"
 var title_width:float=ui.hud.PIXEL.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,maxi(12,roundi(15.*k))).x
 var size:=Vector2(maxf(86.*k,title_width+18.*k),28.*k)
 var point:=Vector2(bounds.get_center().x-size.x*.5,bounds.position.y-size.y-6.*k)
 point=point.clamp(Vector2.ONE*4.,get_viewport().get_visible_rect().size-size-Vector2.ONE*4.)
 var rect:=Rect2(point,size)
 ui._consume_offer={"id":r.id,"slot":r.slot,"rect":rect,"hover":rect.merge(bounds).grow(5.*k),"label":label}

func _start_drag():
 if candidate.is_empty():return
 drag=candidate.duplicate();candidate={}
 gameplay.cancel_pointer();gameplay.click_goal=Vector3.INF;gameplay.click_run=false
 ui._consume_offer={};ui._owns_click=false
 ui.hud.dragged_item=drag.id;ui.hud.drag_screen=pointer;ui.hud.drag_world_blend=0.;ui.hud.queue_redraw()
 var r:Dictionary=records.get(drag.id,{})
 if not r.is_empty():
  if r.slot>=0:
   var edge:float=38.*ui.hud.vitals_scale(get_viewport().get_visible_rect().size)*ui.hud.inventory_layout_scale()
   ui.physical_drag.begin_flat("pocket",pointer,drag.start,edge)
  else:
   var pose:Basis=r.ground_transform.basis
   ui.physical_drag.begin("pocket",r.model,pointer,drag.start,world.camera,pose,true)
func _finish_drag(screen:Vector2):
 var r:Dictionary=records.get(drag.get("id",""),{})
 if r.is_empty() or not _available() or size_busy(r):return
 _finish_pickup()
 var to:=_slot_at(screen)
 var from:int=drag.slot
 if to>=0:
  if to==from:return
  if from>=0 and r.slot==from and slots[from]==r.id:
   var other:String=slots[to]
   slots[to]=r.id;slots[from]=other;r.slot=to
   if owns(other):records[other].slot=from
   _select(to)
  elif from<0 and slots[to].is_empty():_store(r,to)
 else:
  if not ((from>=0 and r.slot==from and slots[from]==r.id) or (from<0 and _reachable(r))):return
  if world.lake.item_birth.dip(r,screen):
   _sync();return
  var p:=_surface(r,screen)
  if p.is_finite() and (from<0 or _release_clear(r,p)):
   _place(r,p)
   if from>=0:
    DropPuff.new().emit_for(world,r.body,r.collider.shape.size.length())
    if is_instance_valid(gameplay.notebook):gameplay.notebook.on_player_item_drop(r.id,r.body)
  elif from>=0:ui.physical_drag.return_flat("pocket",r.id,ui.hud.slot_visual_rect(from).get_center())
 _sync()
func _launch_selected(screen:Vector2,expected:String)->bool:
 if not _available() or active_id()!=expected:return false
 var r:=active_record()
 if r.is_empty() or r.kind!="drink" or not _valid_dose(r):return false
 var a:=_alchemy()
 if not is_instance_valid(a) or not a.has_method("launch_dose"):return false
 var sink_hit:Dictionary=gameplay.cursor_ray(screen,world.hero_pick_mask(gameplay.PICK_MASK|32))
 var aim:Vector3=sink_hit.position if not sink_hit.is_empty() else gameplay.aim_point(screen)
 if not a.launch_dose(r.effects,aim,r.id):return false
 _spend(r);return true

func route(event:InputEvent)->bool:
 if event is InputEventMouse: pointer=event.position
 if event is InputEventKey and event.pressed and not event.echo:
  if not candidate.is_empty() or not drag.is_empty() or not throw_press.is_empty() or not offer_press.is_empty():_cancel_gestures()
  if busy() and event.keycode in [KEY_ESCAPE,KEY_TAB,KEY_I,KEY_M,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7]:_end_use()
  return false
 if event is InputEventMouseMotion:
  if not (event.button_mask&MOUSE_BUTTON_MASK_LEFT):
   if not drag.is_empty() or not candidate.is_empty() or not offer_press.is_empty() or not throw_press.is_empty():_cancel_gestures()
  elif not candidate.is_empty() and event.position.distance_to(candidate.start)>=DRAG_SLOP:_start_drag()
  if not drag.is_empty():
   ui.hud.drag_screen=pointer;ui.physical_drag.retarget("pocket",pointer);ui.hud.queue_redraw();return true
  return false
 if not event is InputEventMouseButton or event.button_index!=MOUSE_BUTTON_LEFT:return false
 if not event.pressed:
  if switch_press:switch_press=false;return true
  if not drag.is_empty():
   if not event.canceled:_finish_drag(event.position)
   _cancel_gestures();return true
  if not candidate.is_empty():
   if not event.canceled and event.position.distance_to(candidate.start)>=DRAG_SLOP:
    _start_drag();_finish_drag(event.position)
   _cancel_gestures();return true
  if not offer_press.is_empty():
   var id:String=offer_press.id;offer_press={}
   update_offer()
   if not event.canceled and id==ui._consume_offer.get("id","") and (ui._consume_offer.get("rect",Rect2()) as Rect2).has_point(pointer):_begin_consume(id)
   return true
  if not throw_press.is_empty():
   var id:String=throw_press.id;throw_press={}
   if not event.canceled and not event.shift_pressed and not event.ctrl_pressed and not event.alt_pressed and not event.meta_pressed and get_viewport().get_visible_rect().has_point(pointer) and not ui.is_pointer_over_ui(pointer):_launch_selected(pointer,id)
   return true
  return false
 if busy():
  if ui.hud.hit(pointer) in ["BACKPACK","WAND_SLOT"] or _slot_at(pointer)>=0:_end_use()
  else:return true
 if not _available():return false
 update_offer()
 if (ui._consume_offer.get("rect",Rect2()) as Rect2).has_point(pointer):
  offer_press={"id":ui._consume_offer.id};return true
 if selected() and ui.hud.hit(pointer)=="WAND_SLOT":
  deselect();switch_press=true;return true
 var slot:=_slot_at(pointer)
 if slot>=0 and owns(slots[slot]):
  _select(slot);candidate={"id":slots[slot],"slot":slot,"start":pointer};return true
 if selected() and active_record().kind=="drink" and ui.hud.hit(pointer).is_empty():
  if not event.shift_pressed and not event.ctrl_pressed and not event.alt_pressed and not event.meta_pressed:throw_press={"id":active_id()}
  return true
 if ui.hud.bag_open and ui.hud.hit(pointer).is_empty():
  var id:=pointed(pointer)
  if owns(id) and _reachable(records[id]):
   candidate={"id":id,"slot":-1,"start":pointer};return true
 return false

# Real HUD item identity, not a second consumable or an inventory icon
# that can be hacked while its physical record is hidden or on the floor.
func hud_edit_record(target:String)->Dictionary:
 if not target.begins_with("ITEM_") or not ui.hud.bag_open:return {}
 var id:=target.trim_prefix("ITEM_")
 var r:Dictionary=records.get(id,{})
 if r.is_empty() or int(r.slot)<0 or int(r.slot)>=capacity or slots[r.slot]!=id or not is_instance_valid(r.body) or not r.body.freeze or r.body.visible:return {}
 return r
func hud_hack_ids()->Array[String]:
 var out:Array[String]=[]
 if ui.hud.bag_open:
  for i:int in capacity:
   var id:="ITEM_"+slots[i]
   if not slots[i].is_empty() and not hud_edit_record(id).is_empty():out.append(id)
 return out
func hud_hack_spec(target:String)->Dictionary:
 var r:=hud_edit_record(target)
 if r.is_empty():return {}
 var title:String=ItemBank.FOOD_NAMES[ItemBank.food_variant(r.id)] if r.kind=="food" else "Зелье лечения" if r.id=="HEALTH_POTION" else "Зелье"
 var field:Dictionary={"id":"portions","label":"PORTIONS","kind":"int","min":0,"max":16,"step":1,"value":r.portions,"strict_integer":true}
 var fields:Array[Dictionary]=[field]
 if r.kind=="food":fields.append({"id":"size","label":"SCALE","kind":"float","min":FOOD_SIZE_MIN,"max":FOOD_SIZE_MAX,"step":.02,"value":r.size})
 return {"title":title,"portrait":ui.hud.pocket_art(r.id),"tabs":{"Расходник":fields},"omit_empty_tabs":true,"can_copy":false,"can_delete":false,"hide_identity_actions":true}
func commit_hud_item(target:String,values:Dictionary)->bool:
 if not gameplay.direct_hack.system_lease_valid(target):return false
 var r:=hud_edit_record(target)
 if r.is_empty():return false
 if values.is_empty():ui.close_hack();return true
 var portions_value:int=r.portions
 var next_size:float=r.size
 for k:String in values:
  if k=="portions" and Profile.whole_in_range(values[k],0,16):portions_value=int(values[k])
  elif k=="size" and r.kind=="food" and valid_food_size(values[k]):next_size=float(values[k])
  else:ui.editor.reject_value(k,"Недопустимое значение.");return false
 # The HUD item is still the actual stored body. It is not selected when
 # the genuine HUD hack editor is opened.
 if r.kind=="food" and not is_equal_approx(next_size,float(r.size)) and not request_food_size(r,next_size):ui.editor.reject_value("size","Предмет сейчас нельзя изменить.");return false
 r.portions=portions_value;ui.close_hack();_sync();return true
# Transfer an undecided cursor-held HUD action into the existing physical
# slot gesture. No synthetic second mouse event and no duplicate item.
func deferred_slot_pointer(target:String,instance:int,origin:Vector2,at:Vector2,dragging:bool,release:bool)->bool:
 var r:=hud_edit_record(target)
 if r.is_empty() or r.body.get_instance_id()!=instance or not _available() or busy() or selected():return false
 var slot:int=r.slot
 _select(slot)
 if not dragging:return true
 pointer=at;candidate={"id":r.id,"slot":slot,"start":origin}
 _start_drag()
 if release:
  _finish_drag(at);_cancel_gestures()
 return true

var food_editor_lease:Dictionary={}
func food_editor_valid(id:String)->bool:
 var r:Dictionary=records.get(id,{})
 return not food_editor_lease.is_empty() and food_editor_lease.id==id and not r.is_empty() and r.kind=="food" and r.body.get_instance_id()==food_editor_lease.instance and gameplay.wands.hack_wand_token()==food_editor_lease.token and world.reset_count==food_editor_lease.reset and gameplay.direct_hack.authority() and gameplay.eyes_open() and _reachable(r) and not selected() and ui.editor.visible and ui.editor.id==id
func open_editor(screen:Vector2)->bool:
 var id:=pointed(screen)
 if not owns(id):return false
 var r:Dictionary=records[id]
 if r.kind!="food" or not _reachable(r) or selected() or not gameplay.wands.hack_wand_basic() or gameplay.active_tool!="wand" or not gameplay.eyes_open():return true
 var fields:Array[Dictionary]=[{"id":"size","label":"SCALE","caption_ru":"Размер","kind":"float","min":FOOD_SIZE_MIN,"max":FOOD_SIZE_MAX,"step":.02,"value":r.size},{"id":"edible","label":"EDIBLE","caption_ru":"Съедобность","kind":"bool","value":r.edible},{"id":"portions","label":"PORTIONS","caption_ru":"Количество","kind":"int","min":0,"max":16,"step":1,"value":r.portions}]
 var has_heal:bool=not r.effects.is_empty()
 var dose:int=int(r.effects[0].value) if has_heal else 1
 fields.append({"id":"FOOD_EFFECTS","label":"Эффекты","kind":"group"})
 fields.append({"id":"HEAL_ENABLED","label":"HEAL","kind":"bool","value":has_heal})
 fields.append({"id":"HEAL_AMOUNT","label":"HEAL · AMOUNT","kind":"int","min":1,"max":100,"step":1,"value":dose})
 gameplay.cancel_pointer();gameplay.click_goal=Vector3.INF;gameplay.show_tool(r.body.global_position)
 food_editor_lease={"id":id,"instance":r.body.get_instance_id(),"token":gameplay.wands.hack_wand_token(),"reset":world.reset_count}
 ui.show_hack(id,{"title":ItemBank.FOOD_NAMES[ItemBank.food_variant(id)],"portrait":ItemIcons.food_texture(ItemBank.food_variant(id)),"tabs":{"Общее":fields},"omit_empty_tabs":true,"can_copy":false,"can_delete":false,"hide_identity_actions":true,"compact":true},screen)
 return true
func commit(id:String,values:Dictionary)->bool:
 var r:Dictionary=records.get(id,{})
 if not food_editor_valid(id):return false
 var edible:bool=r.edible;var n:int=r.portions;var next_size:float=r.size
 var enabled:bool=not r.effects.is_empty()
 var value:int=int(r.effects[0].value) if enabled else 1
 for k:String in values:
  match k:
   "size":
    if not valid_food_size(values[k]):return false
    next_size=float(values[k])
   "edible":
    if not values[k] is bool:return false
    edible=values[k]
   "portions":
    if not Profile.whole_in_range(values[k],0,16):return false
    n=int(values[k])
   "HEAL_ENABLED":
    if not values[k] is bool:return false
    enabled=values[k]
   "HEAL_AMOUNT":
    if not Profile.whole_in_range(values[k],1,100):return false
    value=int(values[k])
   _:return false
 var effects:Array=[{"id":"HEAL","value":value}] if enabled else []
 if not _supports("food",effects):return false
 if not is_equal_approx(next_size,float(r.size)) and not request_food_size(r,next_size):ui.editor.reject_value("size","Недостаточно места для этого размера.");return false
 if r.edible!=edible or r.portions!=n or r.effects!=effects:r.portion_revision+=1
 r.edible=edible;r.portions=n;r.effects=effects;ui.close_hack();_sync();return true

func snapshot_row(r:Dictionary)->Dictionary:
 var b:RigidBody3D=r.body
 var p:Vector3=b.global_position;var rot:Vector3=b.rotation;var v:Vector3=StopMotion.linear(b,float(r.pace));var av:Vector3=StopMotion.angular(b,float(r.pace))
 return {"size":r.size,"id":r.id,"instance":str(b.get_instance_id()),"kind":r.kind,"effects":r.effects.duplicate(true),"edible":r.edible,"portions":r.portions,"slot":r.slot,"position":[p.x,p.y,p.z],"rotation":[rot.x,rot.y,rot.z],"velocity":[v.x,v.y,v.z],"angular_velocity":[av.x,av.y,av.z],"model":str(r.model.get_instance_id()),"last_support":[r.last_support.x,r.last_support.y,r.last_support.z] if r.last_support.is_finite() else null}
func snapshot()->Dictionary:
 var items:Array=[];var resizing:=false
 for r:Dictionary in records.values():
  resizing=resizing or size_busy(r);items.append(snapshot_row(r))
 return {"slots":slots.duplicate(),"capacity":capacity,"items":items,"busy":resizing or busy() or not candidate.is_empty() or not drag.is_empty() or not pickup_flight.is_empty() or not throw_press.is_empty() or not offer_press.is_empty() or switch_press}

func _notification(what:int):
 if what==NOTIFICATION_WM_WINDOW_FOCUS_OUT and is_instance_valid(ui):
  _cancel_gestures();_end_use()
