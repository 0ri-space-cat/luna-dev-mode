extends RefCounted
## Original F6 single-line game terminal; there is no interpreter or access
## to host files, processes, network, OS settings or arbitrary game nodes.
const WandAuthority=preload("res://mechanics/wand_authority_profile_3d.gd")
const StopMotion=preload("res://mechanics/hourglass_stop_motion_3d.gd")
const State=preload("res://mechanics/eternia_console_state_3d.gd")
const Fox=preload("res://mechanics/fox_body.gd")
const Dial=preload("res://scripts/meadows/meadow_arcade_dial.gd")
const Params=preload("res://scripts/skeleton/entity_parameters_2d.gd")
const Clock=preload("res://mechanics/world_clock_3d.gd")
const Stage=preload("res://world/hybrid_stage.gd")
const Lake=preload("res://world/lake_stage.gd")
const PHASES:={"MORNING":360,"DAY":720,"EVENING":1080,"NIGHT":0}
const ALIASES:={"TIME":"WORLD_TIME","TIMESPEED":"TIME_SPEED","WAND_MODE":"WAND_LEVEL"}
const FIELD_ALIASES:={"BODY_SIZE":"SIZE","SCALE":"SIZE","SPEED":"MOVE_SPEED"}
const TYPES:={"ENTITY.FOX":"fox","ENTITY.TURTLE":"turtle"}
const FIELDS:={"SIZE":"size","MOVE_SPEED":"speed","MASS":"mass","GRAVITY_SCALE":"gravity_scale","BOUNCINESS":"bounciness","LUNA_RELATION":"luna_relation"}
const SYSTEM:={"WORLD_TIME":"clock","TIME_SPEED":"pace","WAND_LEVEL":"wand","DISPLAY_MODE":"display"}
const SCALES:={"SLOW":.5,"NORMAL":1.,"FAST":2.}
# F6 authored public addresses, mapped only to the actual loaded 3D terrain.
const MEADOW_ADDRESS:="ET_MEADOWS_ART_TEST"
const LAKE_ADDRESS:="ET_DUPLICATION_LAKE_TEST"
var _number:=RegEx.create_from_string("^[0-9]+(?:\\.[0-9]{1,4})?$")
var _spawn:=RegEx.create_from_string("^SPAWN (FOX|TURTLE|CAT)(?: ([0-9]{1,2})|\\(([0-9]{1,2})\\))?$")
var runtime:Node
var params:=Params.new()
var _moves:Dictionary={}
var defaults:Dictionary={}
var _birth_witnesses:Dictionary={}
func setup(owner:Node):runtime=owner
func end_session():_moves.clear()
func field_name(value:String)->String:return FIELD_ALIASES.get(value,value)
# Preserve the original F6 grammar, including the canonical unavailable
# progression/structural verbs: they never acquire authority through parsing.
func parse(line:String)->Dictionary:
 if line.length()>128 or "\n" in line or "\r" in line:return {}
 var tokens:=line.to_upper().replace("\t"," ").split(" ",false)
 if tokens.size()==2 and tokens[0] in ["TELEPORT","TP"]:return {"kind":"ADDRESS","destination":tokens[1]}
 if tokens.size()==3 and tokens[0] in ["TELEPORT","TP"]:return {"kind":"TELEPORT","source":tokens[1],"destination":tokens[2]}
 var anchor:=""
 if tokens.size() in [4,5] and tokens[0]=="SPAWN" and tokens[-2]=="AT":anchor=tokens[-1];tokens.resize(tokens.size()-2)
 var spawn:=_spawn.search(" ".join(tokens))
 if spawn:
  var raw:=spawn.get_string(2)+spawn.get_string(3);var count:=1 if raw.is_empty() else int(raw)
  if count<1 or count>20:return {}
  return {"kind":"SPAWN","species":spawn.get_string(1),"count":count,"anchor":anchor}
 if tokens.size()==3 and tokens[0]=="GET":
  var field:=field_name(tokens[1]);if not TYPES.has(tokens[2]) or not FIELDS.has(field):return {}
  return {"kind":"GET","field":field,"species":TYPES[tokens[2]]}
 if tokens.size()==4 and tokens[0]=="SET":
  if tokens[1]=="ACCESS_LEVEL" and tokens[2]=="WAND":return {"kind":"wand","value":tokens[3]} if tokens[3] in WandAuthority.LEVELS else {}
  var field:=field_name(tokens[1]);if not TYPES.has(tokens[2]) or not FIELDS.has(field):return {}
  if field=="LUNA_RELATION":
   if not params.normalize(TYPES[tokens[2]],FIELDS[field],tokens[3]).get("ok",false):return {}
   return {"kind":"SET","field":field,"species":TYPES[tokens[2]],"value":tokens[3],"literal":tokens[3]}
  if not _number.search(tokens[3]):return {}
  var value:=float(tokens[3]);if not is_finite(value) or value>Dial.RESPONSE_END:return {}
  return {"kind":"SET","field":field,"species":TYPES[tokens[2]],"value":value,"literal":tokens[3]}
 if tokens.size()==3 and tokens[0]=="SET":tokens.remove_at(0)
 elif tokens.size()!=2 or tokens[0] not in ["TIME","WORLD_TIME","TIMESPEED"]:return {}
 var field:String=ALIASES.get(tokens[0],tokens[0]);if not SYSTEM.has(field):return {}
 var value:Variant=tokens[1]
 match SYSTEM[field]:
  "clock":
   var minute:int=PHASES.get(value,Clock.exact_time(value));if minute<0:return {}
   value="%02d:%02d"%[minute/60,minute%60]
  "pace":
   if SCALES.has(value):value=SCALES[value]
   elif _number.search(value):value=float(value)
   else:return {}
   if value<=0. or value>Clock.MAX_PACE_SCALE:return {}
  "wand":
   if value not in WandAuthority.LEVELS:return {}
  "display":
   if value not in ["WINDOWED","FULLSCREEN"]:return {}
 return {"kind":SYSTEM[field],"value":value}
func execute(line:String,console:Control)->String:
 if not is_instance_valid(runtime) or not is_instance_valid(console) or not runtime.console_eligible(console) or runtime.terminal!=self:return ""
 var op:=parse(line);if op.is_empty():return ""
 var game:Node=runtime.game;var world:Node=game.world
 match op.kind:
  "clock":
   var minute:=Clock.exact_time(op.value)
   if game.world_clock.set_time_of_day(minute):game.hud.set_time(minute);world.daylight.present(0.);return "WORLD_TIME = "+op.value
  "pace":
   if not game.world_clock.superposition_active() and game.world_clock.set_pace_scale(op.value):return "TIME_SPEED = "+String.num(game.world_clock.scale(),4)
  "wand":
   if game.wands.set_terminal_mode(op.value,self,console):return "WAND_LEVEL = "+game.wands.effective_mode(game.wands.hack_wand_token())
  "display":
   if is_instance_valid(world.shell_host) and world.shell_host.set_display_mode(op.value):return "DISPLAY_MODE = "+world.shell_host.display_mode
  "GET":return _read(op)
  "SET":
   if _set_species(op):return "%s = %s"%[op.field,op.literal]
  "SPAWN":
   var count:=_spawn_plain(op)
   if count>0:return "SPAWN %s × %d"%[op.species,count]
  "ADDRESS":
   if _to_address(world.player,op.destination):return "TELEPORT"
  "TELEPORT":
   var source:=_resolve(op.source);if source==null:return ""
   if op.destination in [MEADOW_ADDRESS,LAKE_ADDRESS]:
    if _to_address(source,op.destination):return "TELEPORT"
   else:
    var target:=_resolve(op.destination)
    if target!=null and _near_body(source,target):return "TELEPORT"
 # WAND_LEVEL remains a canonical separately gated progression secret.
 return ""
# F6 global dial commits all presently live, non-stowed species bodies.
# Preflight the native parameter shape and prospective group footprints;
# publish defaults and exact dial labels only after the whole group succeeds.
func _set_species(op:Dictionary)->bool:
 var g:Node=runtime.game;var key:String=FIELDS[op.field];var actual:Variant=State.actual(op.species,key,op.value)
 if actual==null:return false
 var pending:Array[Dictionary]=[]
 for b:Node in g.foxes.values():
  if not is_instance_valid(b) or b.is_queued_for_deletion() or b.stored or b.species!=op.species:continue
  if not _mutable(b) or b.has_meta("alchemy_size_active") or b.has_meta("alchemy_glow_active") or b.earth_encased:return false
  if key=="size" and not b.can_place(b.global_position,float(actual)):return false
  pending.append({"body":b,"before":b.record.parameters.duplicate(true),"goal":b.size_goal,"spring":b.size_velocity,"nap":b.voluntary_nap_remaining,"value":actual})
 if pending.is_empty():return false
 if key=="size":
  for i in pending.size():
   var a:Node=pending[i].body;var sa:CapsuleShape3D=a.shape_at(float(actual))
   for j in range(i+1,pending.size()):
    var b:Node=pending[j].body;var sb:CapsuleShape3D=b.shape_at(float(actual));var delta:Vector3=a.global_position-b.global_position
    if Vector2(delta.x,delta.z).length()<sa.radius+sb.radius+.012 and a.global_position.y<b.global_position.y+sb.height and b.global_position.y<a.global_position.y+sa.height:return false
 var committed:Array[Dictionary]=[]
 for change in pending:
  if not change.body.apply_changes({key:actual}):
   for prior in committed:
    prior.body.record.parameters=prior.before;prior.body.size_goal=prior.goal;prior.body.size_velocity=prior.spring;prior.body.voluntary_nap_remaining=prior.nap;prior.body._sync_physics()
   return false
  committed.append(change)
 for change in committed:
  if key=="luna_relation":continue
  var dials:Dictionary=change.body.get_meta(&"meadow_arcade_dials",{}).duplicate(true);dials[key]={"dial":op.literal,"actual":change.body.get_parameter(key)};change.body.set_meta(&"meadow_arcade_dials",dials)
 if not defaults.has(op.species):defaults[op.species]={}
 defaults[op.species][key]=op.value
 return true
func _mutable(b:Node)->bool:
 var g:Node=runtime.game
 if not is_instance_valid(b) or b.is_queued_for_deletion() or g.foxes.get(b.entity_id)!=b or b.stored or b.held or b.hand_carried or b.mounted or b.earth_encased or b.portal_in_transit or not b._portal_pending.is_empty() or not b._world_restore_pending.is_empty() or b.in_stasis() or b.has_meta("temporal_discrete") or b.has_meta("antimemetic_fixed") or b.has_meta("alchemy_sink_active") or b.freeze and not StopMotion.owns(b):return false
 if b._local_pending.is_finite() and _moves.get(b.get_instance_id(),Vector3.INF)!=b._local_pending:return false
 return true
func _spawn_plain(op:Dictionary)->int:
 var g:Node=runtime.game;var w:Node=g.world;var kind:String=op.species.to_lower()
 if kind not in State.BIRTH_SPECIES or not _available(w.player) or (kind=="cat" and not w.meadow_cat_enabled):return 0
 var anchor:Node3D=w.player if str(op.anchor).is_empty() else _resolve(op.anchor)
 if anchor==null or not _available(anchor) or _body_stage(anchor)!=w.stage:return 0
 # Original F6 plain summons have their own defaults, not Catalog prints.
 var values:Dictionary={"size":.8 if kind=="turtle" else 1.,"speed":{"fox":.9,"turtle":.4,"cat":2.}[kind]}
 for key in defaults.get(kind,{}):
  var actual:Variant=State.actual(kind,key,defaults[kind][key]);if actual==null:return 0
  values[key]=actual
 _prune_births()
 var created:=0
 for i in int(op.count):
  if g.foxes.size()>=g.catalog.LIMIT:break
  var at:=_summon_support(anchor,kind,float(values.size));if not at.is_finite():break
  var serial_before:int=g.serial
  var body:RigidBody3D=g.spawn_fox(at,values,Fox.COLOR_ORIGINAL,-1.,kind)
  if body==null:
   # No native identity was admitted. No other world work can run while
   # the desktop owns pause; avoid leaking a failed speculative serial.
   if g.serial==serial_before+1:g.serial=serial_before
   break
  body.set_meta(&"profile_spawn_origin","console_spawn")
  body.relocate_local(at);body.grounded=true;_moves[body.get_instance_id()]=at
  _birth_witnesses[body.entity_id]={"body":weakref(body),"instance":body.get_instance_id(),"rid":body.get_rid()}
  var dials:Dictionary={}
  for key in defaults.get(kind,{}):
   if key!="luna_relation":dials[key]={"dial":String.num(float(defaults[kind][key]),4),"actual":body.get_parameter(key)}
  if not dials.is_empty():body.set_meta(&"meadow_arcade_dials",dials)
  created+=1
 return created
func _summon_support(anchor:Node3D,kind:String,size:float)->Vector3:
 var g:Node=runtime.game;var w:Node=g.world;var stage:=_body_stage(anchor)
 var sh:=CapsuleShape3D.new();sh.radius=Fox.radius_for(kind)*size;sh.height=Fox.height_for(kind)*size
 for r:float in [1.32,1.65,2.1,2.55,3.0,3.55,4.1]:
  for i in 16:
   var angle:=TAU*float(i)/16.;var at:Vector3=anchor.global_position+Vector3(cos(angle),0,sin(angle))*r
   at=_support(stage,at,[]);if not at.is_finite():continue
   if not w.get_viewport().get_visible_rect().grow(-30.).has_point(w.camera.unproject_position(at+Vector3.UP*sh.height*.5)):continue
   var q:=PhysicsShapeQueryParameters3D.new();q.shape=sh;q.transform=Transform3D(Basis.IDENTITY,at+Vector3.UP*(sh.height*.5+.055));q.collision_mask=1|2|4|8;q.margin=.008
   if not w.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty():continue
   var ray:=PhysicsRayQueryParameters3D.create(anchor.global_position+Vector3.UP*.32,at+Vector3.UP*.32,1|8);ray.exclude=[anchor.get_rid()]
   if w.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():return at
 return Vector3.INF
func _prune_births():
 for id in _birth_witnesses.keys():
  if not runtime.game.foxes.has(id):_birth_witnesses.erase(id)
func snapshot()->Dictionary:
 _prune_births()
 var dials:Dictionary={};var births:Dictionary={}
 for id:String in runtime.game.foxes:
  var b:Node=runtime.game.foxes[id]
  if not is_instance_valid(b) or b.is_queued_for_deletion():return {"invalid":true}
  if b.get_meta(&"profile_spawn_origin","")=="console_spawn":
   var witness:Dictionary=_birth_witnesses.get(id,{})
   if witness.is_empty() or witness.body.get_ref()!=b or witness.instance!=b.get_instance_id() or witness.rid!=b.get_rid():return {"invalid":true}
   births[id]={"species":b.species,"serial":State.serial(id,b.species)}
  var raw:Dictionary=b.get_meta(&"meadow_arcade_dials",{})
  var actual:Dictionary={}
  for key in raw:
   if State.valid_dial(b.species,key,raw[key],b.record.parameters):actual[key]=raw[key].duplicate(true)
  if not actual.is_empty():dials[id]=actual
 if defaults.is_empty() and births.is_empty() and dials.is_empty():return {}
 return {"defaults":defaults.duplicate(true),"dials":dials,"births":births}
# Only the already validated transactional world restore calls this after
# native roster/parameter commit. Never rebuild a body from a command string.
func apply_snapshot(state:Dictionary):
 defaults=state.get("defaults",{}).duplicate(true);_birth_witnesses.clear()
 for id:String in runtime.game.foxes:
  var b:Node=runtime.game.foxes[id]
  if b.has_meta(&"meadow_arcade_dials"):b.remove_meta(&"meadow_arcade_dials")
  if state.get("dials",{}).has(id):b.set_meta(&"meadow_arcade_dials",state.dials[id].duplicate(true))
  if state.get("births",{}).has(id):_birth_witnesses[id]={"body":weakref(b),"instance":b.get_instance_id(),"rid":b.get_rid()}
func _read(op:Dictionary)->String:
 var key:String=FIELDS[op.field];var policy:=Dial.rule(params.get_spec(op.species,key))
 var labels:Array[String]=[];var readings:PackedFloat64Array=[]
 for b:Node in runtime.game.foxes.values():
  if not is_instance_valid(b) or b.is_queued_for_deletion() or b.stored or b.species!=op.species:continue
  var actual:Variant=b.get_parameter(key)
  if key=="luna_relation":
   if not actual is String:return ""
   if actual not in labels:labels.append(actual)
  else:
   if policy.is_empty() or not (actual is float or actual is int) or not is_finite(float(actual)):return ""
   var saved:Dictionary=b.get_meta(&"meadow_arcade_dials",{}).get(key,{})
   readings.append(Dial.numeric(saved.dial) if is_equal_approx(saved.get("actual",-1.),actual) else Dial.reading(actual,policy))
 if key=="luna_relation":labels.sort();return op.field+" = "+" / ".join(labels) if not labels.is_empty() else ""
 if readings.is_empty():return ""
 readings.sort();var value:=String.num(readings[0],4)
 if not is_equal_approx(readings[0],readings[-1]):value+=" … "+String.num(readings[-1],4)
 return op.field+" = "+value
func _body_stage(body:Node3D)->Node3D:
 var w:Node=runtime.game.world
 return w.lake.cave if body.global_position.x>20. else w.lake.meadow
func _available(body:Node3D)->bool:
 var g:Node=runtime.game;var w:Node=g.world
 if not is_instance_valid(body) or body.is_queued_for_deletion() or not body.is_visible_in_tree() or g.world_clock.scale()<=0. or body.has_meta("alchemy_ice_active") or body.has_meta("alchemy_sink_active") or body.has_meta("alchemy_ghost_active") or body.has_meta("temporal_discrete") or body.has_meta("antimemetic_fixed"):return false
 if body==w.player:return w.player.is_on_floor() and not w.player_outside and g.health>0. and not g.hand_carry.busy() and not g.ride.busy()
 if g.foxes.get(body.entity_id)!=body or body.species not in ["fox","turtle"] or body.stored or body.held or body.hand_carried or body.mounted or body.earth_encased or body.in_stasis() or body.freeze or body.portal_in_transit or not body._portal_pending.is_empty() or not body._world_restore_pending.is_empty() or not body.grounded or not body.get_parameter("alive"):return false
 if body._local_pending.is_finite() and _moves.get(body.get_instance_id(),Vector3.INF)!=body._local_pending:return false
 return not body.window_knockdown.active() and body.window_brace.is_zero_approx()
func _resolve(token:String)->Node3D:
 var w:Node=runtime.game.world;var result:Node3D
 if token=="LUNA":return w.player if _available(w.player) else null
 for b:Node in runtime.game.foxes.values():
  if not is_instance_valid(b) or b.is_queued_for_deletion() or b.species not in ["fox","turtle"]:continue
  if token!=b.entity_id.to_upper() and token!=b.species.to_upper():continue
  if result!=null:return null
  result=b
 return result if _available(result) else null
func _support(stage:Node3D,point:Vector3,excluded:Array[RID])->Vector3:
 if not is_instance_valid(stage) or not point.is_finite():return Vector3.INF
 var g:Node=runtime.game
 point.y=stage.height_at(Vector2(point.x,point.z),-4.)
 if point.y< -3. or not stage.is_walkable(point) or stage.in_water(point):return Vector3.INF
 var ray:=PhysicsRayQueryParameters3D.create(point+Vector3.UP*.20,point-Vector3.UP*.20,1|8);ray.exclude=excluded
 var hit:Dictionary=g.world.get_world_3d().direct_space_state.intersect_ray(ray)
 if hit.is_empty() or not hit.collider is StaticBody3D or hit.collider.has_meta("temporary_alchemy_support") or (hit.normal as Vector3).y<.65 or absf(float(hit.position.y)-point.y)>.09:return Vector3.INF
 point.y=float(hit.position.y)+.018;return point
func _safe(body:Node3D,stage:Node3D,point:Vector3)->Vector3:
 var g:Node=runtime.game;var collider:CollisionShape3D=g.portals._shape(body)
 if collider==null or not collider.shape is CapsuleShape3D:return Vector3.INF
 point=_support(stage,point,[body.get_rid()]);if not point.is_finite():return Vector3.INF
 return point if g.portals._clear_position(point,stage,collider.shape,body) else Vector3.INF
func _to_address(body:Node3D,address:String)->bool:
 if not _available(body):return false
 var w:Node=runtime.game.world
 var stage:Node3D;var point:Vector3
 match address:
  MEADOW_ADDRESS:stage=w.lake.meadow;point=Stage.ground_point(w.START_PIXEL)
  LAKE_ADDRESS:stage=w.lake.cave;point=Lake.ground_point(Lake.ENTRY)
  _:return false
 var safe:=_safe(body,stage,point);if not safe.is_finite():return false
 return _place(body,stage,safe)
func _near_body(body:Node3D,target:Node3D)->bool:
 if body==target or not _available(body) or not _available(target):return false
 var g:Node=runtime.game;var stage:=_body_stage(target)
 var a:CapsuleShape3D=g.portals._shape(body).shape;var b:CapsuleShape3D=g.portals._shape(target).shape
 for margin:float in [.30,.50,.78,1.08]:
  for i in 16:
   var theta:=TAU*float(i)/16.;var at:Vector3=target.global_position+Vector3(cos(theta),0,sin(theta))*(a.radius+b.radius+margin)
   var safe:=_safe(body,stage,at);if not safe.is_finite():continue
   var q:=PhysicsRayQueryParameters3D.create(target.global_position+Vector3.UP*.32,safe+Vector3.UP*.32,1|8);q.exclude=[body.get_rid(),target.get_rid()]
   if not g.world.get_world_3d().direct_space_state.intersect_ray(q).is_empty():continue
   return _place(body,stage,safe)
 return false
func _place(body:Node3D,stage:Node3D,point:Vector3)->bool:
 if not _available(body) or not point.is_finite():return false
 var g:Node=runtime.game;var w:Node=g.world
 g.portals.locks.erase(body.get_instance_id());g.portals.reservations.erase(body.get_instance_id())
 if body==w.player:
  g.cancel_pointer();g.click_goal=Vector3.INF;g.click_run=false
  w.player.global_position=point;w.player.velocity=Vector3.ZERO;w.player.reset_physics_interpolation();w.history_contact_pending=-1;w.jump_queued=false;w.last_input=Vector2.ZERO;w.portal_flight=0.;w.reset_count+=1;w.reset_visual_motion()
  w.lake.arrive_via_portal(stage);runtime.stage_id=stage.get_instance_id();runtime.panel.known=runtime.rows()
 else:
  body.local_history_epoch+=1;body.relocate_local(point);_moves[body.get_instance_id()]=point
  body.pursuit.clear();body.music_goal=Vector3.INF;body.illusion_goal=Vector3.INF
 return true
