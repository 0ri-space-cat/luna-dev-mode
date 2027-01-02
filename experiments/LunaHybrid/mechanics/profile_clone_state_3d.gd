extends RefCounted
## Portable landed doubles, deliberately separate from temporal rewind.
## New native CharacterBody3D instances are constructed only in staging,
## after a combined world geometry plan has accepted every actual capsule.
const Clone=preload("res://mechanics/luna_clone.gd")
const Params=preload("res://scripts/skeleton/entity_parameters_2d.gd")
const Stage=preload("res://world/hybrid_stage.gd")
const Lake=preload("res://world/lake_stage.gd")
const MAX_SERIAL:=2147483647
const ACTIONS:=["SURPRISE","WATCH","IMITATE","ROAM","FLEE","PORTAL_SURPRISE","PORTAL_FLEE"]
static func empty_state()->Dictionary:return {"portal_serial":0,"rows":{},"order":[]}
static func _num(v:Variant)->bool:return (v is int or v is float) and is_finite(float(v))
static func _bound(v:Variant,lo:float,hi:float)->bool:return _num(v) and float(v)>=lo and float(v)<=hi
static func _whole(v:Variant,lo:int,hi:int)->bool:return _bound(v,lo,hi) and float(v)==floorf(float(v))
static func _v(p:Vector3)->Variant:return [p.x,p.y,p.z] if p.is_finite() else null
static func vec(v:Variant)->Vector3:
 if not v is Array or v.size()!=3 or not v.all(_num):return Vector3.INF
 return Vector3(float(v[0]),float(v[1]),float(v[2]))
static func _serial(id:String,prefix:String)->int:
 if not id.begins_with(prefix):return -1
 var suffix:=id.trim_prefix(prefix)
 if not suffix.is_valid_int():return -1
 var n:=suffix.to_int()
 return n if n>0 and n<=MAX_SERIAL and str(n)==suffix else -1
static func _address(at:Vector3)->String:return "DUPLICATION_LAKE" if at.x>20. else "MEADOWS"
static func _point_in_region(at:Vector3,region:String)->bool:
 if not at.is_finite() or _address(at)!=region or absf(at.y)>20.:return false
 var source:Vector2=Lake.source_point(at) if region=="DUPLICATION_LAKE" else Stage.source_point(at)
 var plate:=Rect2(Vector2.ZERO,Lake.VIEW) if region=="DUPLICATION_LAKE" else Stage.ART_BOUNDS
 return plate.grow(1.).has_point(source)
static func calm(body:Node3D)->bool:
 return is_instance_valid(body) and not body.is_queued_for_deletion() and body.is_on_floor() and body.action in ACTIONS and not body.portal_in_transit and not body.in_stasis() and body.portal_flight<=0. and not body.window_slide.transient_active() and body.visible and body.collision_layer==4 and body.collision_mask==15
static func _row(b:Node3D)->Dictionary:
 return {"position":_v(b.global_position),"velocity":_v(b.velocity),"yaw":b.girl.rotation.y,"size":b.body_size,"goal":b.size_goal,"spring":b.size_velocity,"speed":b.speed,"gravity":b.gravity_scale_value,"ai":b.ai_enabled,"age":b.age,"phase":b.phase,"amount":b.amount,"birth_exit":_v(b.birth_exit),"roaming_goal":_v(b.roaming_goal),"first":b.first,"curious":b.curious,"linger":b.linger,"region":b.region,"rng":str(b.rng.state),"turn_time":b.turn_time,"action":b.action,"portal_origin":b.portal_origin,"portal_flee_goal":_v(b.portal_flee_goal),"color":b.visual_color.to_html(),"strength":b.color_strength,"epoch":b.local_history_epoch}
static func capture(w:Node)->Dictionary:
 if not w.lake.births.is_empty():return {}
 var rows:Dictionary={};var order:Array=[]
 for id:String in w.lake.clones:
  var b:Node3D=w.lake.clones[id]
  if not calm(b) or b.entity_id!=id or b.get_parent()!=w:return {}
  rows[id]=_row(b);order.append(id)
 return {"portal_serial":w.lake.portal_serial,"rows":rows,"order":order}
static func validate(data:Variant,lake_serial:Variant,max_luna:int)->bool:
 if not data is Dictionary or data.size()!=3 or not _whole(data.get("portal_serial"),0,MAX_SERIAL) or not _whole(lake_serial,0,MAX_SERIAL) or not data.get("rows") is Dictionary or not data.get("order") is Array or data.rows.size()>max_luna or data.order.size()!=data.rows.size():return false
 var ids:Dictionary={};var params:=Params.new();var speed:Dictionary=params.get_spec("player","speed");var gravity:Dictionary=params.get_spec("player","gravity_scale")
 for id in data.order:
  if not id is String or ids.has(id) or not data.rows.has(id):return false
  ids[id]=true
  var r:Variant=data.rows[id]
  if not r is Dictionary or r.size()!=26 or not r.has_all(["position","velocity","yaw","size","goal","spring","speed","gravity","ai","age","phase","amount","birth_exit","roaming_goal","first","curious","linger","region","rng","turn_time","action","portal_origin","portal_flee_goal","color","strength","epoch"]):return false
  var portal:bool=String(id).begins_with("LUNA_PORTAL_COPY_");var index:=_serial(id,"LUNA_PORTAL_COPY_" if portal else "LUNA_LAKE_COPY_")
  # The actual interrupted portal has its own persistent serial. The
  # ordinary Lake counter cannot authorize a portal copy or vice versa.
  if portal:
   if index<=0 or index>int(data.portal_serial):return false
  elif id=="LUNA_LAKE_COPY":
   if int(lake_serial)<1:return false
  elif index<2 or index>int(lake_serial):return false
  if not r.portal_origin is bool or not r.first is bool or not r.curious is bool or r.portal_origin!=portal or r.first!=(id=="LUNA_LAKE_COPY") or r.curious!=(not bool(r.first) and id.get_slice("_",3).to_int()%5==3):return false
  if not r.ai is bool or not r.region is String or r.region not in ["MEADOWS","DUPLICATION_LAKE"] or not r.action is String or r.action not in ACTIONS or (r.action.begins_with("PORTAL_") and not portal):return false
  var expected_rng:=RandomNumberGenerator.new();expected_rng.seed=absi(id.hash())
  var linger:=1.25 if r.first else expected_rng.randf_range(40.,54.)
  if not _num(r.linger) or absf(float(r.linger)-linger)>.001:return false
  if not _bound(r.size,.55,1.55) or not _bound(r.goal,.55,1.55) or not _bound(r.spring,-100.,100.) or not _bound(r.speed,float(speed.min),float(speed.max)) or not _bound(r.gravity,float(gravity.min),float(gravity.max)) or not _bound(r.age,0.,1.e9) or not _bound(r.phase,0.,1.) or not _bound(r.amount,0.,1.) or not _bound(r.turn_time,-1.e9,1.e9) or not _bound(r.yaw,-TAU*8.,TAU*8.):return false
  if not _whole(r.epoch,0,MAX_SERIAL) or not r.rng is String or not r.rng.is_valid_int() or str(r.rng.to_int())!=r.rng or not r.color is String or not Color.html_is_valid(r.color) or not _bound(r.strength,0.,1.):return false
  var at:=vec(r.position);var vel:=vec(r.velocity);var birth:=vec(r.birth_exit)
  if not _point_in_region(at,r.region) or not vel.is_finite() or vel.length()>64. or not birth.is_finite() or not _point_in_region(birth,_address(birth)) or (not portal and _address(birth)!="DUPLICATION_LAKE"):return false
  if r.roaming_goal!=null and not _point_in_region(vec(r.roaming_goal),r.region):return false
  if r.portal_flee_goal!=null:
   var flee:=vec(r.portal_flee_goal)
   if not portal or not _point_in_region(flee,_address(flee)):return false
 return true
static func geometry(core:RefCounted,data:Dictionary,planned:Array[Dictionary],excluded:Array[RID])->bool:
 for id:String in data.order:
  var r:Dictionary=data.rows[id];var factor:=.70/1.05*float(r.size)
  if not core._capsule_geometry(planned,vec(r.position),.21*factor,1.42*factor,excluded):return false
 return true
static func _matches(b:Node3D,want:Dictionary)->bool:
 var actual:=_row(b)
 for k in ["position","velocity","birth_exit","roaming_goal","portal_flee_goal"]:
  if want[k]==null:
   if actual[k]!=null:return false
  elif vec(actual[k]).distance_to(vec(want[k]))>.003:return false
 for k in ["yaw","size","goal","spring","speed","gravity","age","phase","amount","linger","turn_time","strength"]:
  if not is_equal_approx(float(actual[k]),float(want[k])) and absf(float(actual[k])-float(want[k]))>.0001:return false
 for k in ["ai","first","curious","region","rng","action","portal_origin","color","epoch"]:
  if actual[k]!=want[k]:return false
 var mat:ShaderMaterial=b.girl.rig.get_node("body").material_override
 return b.collision_layer==4 and b.collision_mask==15 and b.collider.shape is CapsuleShape3D and absf(b.collider.shape.radius-.21*.70/1.05*float(want.size))<.001 and absf(b.collider.shape.height-1.42*.70/1.05*float(want.size))<.001 and b.girl!=null and (mat.get_shader_parameter("fabric_tint") as Color).to_html()==want.color and is_equal_approx(float(mat.get_shader_parameter("recolor_strength")),float(want.strength))
static func restore_staging(game:Node,data:Dictionary)->bool:
 if not game.get_meta(&"profile_import_staging",false):return false
 var w:Node=game.world;var lake:Node=w.lake
 if not lake.clones.is_empty() or not lake.births.is_empty() or not validate(data,lake.serial,lake.MAX_LUNA):return false
 for id:String in data.order:
  if is_instance_valid(w.get_node_or_null(NodePath(id))):return false
  var r:Dictionary=data.rows[id];var b:=Clone.new()
  b.setup(id,vec(r.position),vec(r.birth_exit),float(r.size),{"speed":float(r.speed),"gravity":float(r.gravity),"color":Color.html(r.color),"strength":float(r.strength)})
  w.add_child(b);lake.clones[id]=b
  apply_row(b,r)
  if b.entity_id!=id or not _matches(b,r):return false
 lake.portal_serial=int(data.portal_serial)
 return lake.clones.keys()==data.order

# Shared complete native row application; neither creates nor authorizes
# a subject. Portable staging and immutable timeline validate separately.
static func apply_row(b:Node3D,r:Dictionary):
 b.global_position=vec(r.position);b.velocity=vec(r.velocity);b._write_size(float(r.size))
 b.size_goal=float(r.goal);b.size_velocity=float(r.spring);b.girl.rotation.y=float(r.yaw);b.phase=float(r.phase);b.amount=float(r.amount);b.age=float(r.age);b.first=r.first;b.curious=r.curious;b.linger=float(r.linger);b.ai_enabled=r.ai;b.region=r.region;b.rng.state=r.rng.to_int();b.turn_time=float(r.turn_time);b.action=r.action;b.portal_origin=r.portal_origin;b.portal_flee_goal=vec(r.portal_flee_goal);b.roaming_goal=vec(r.roaming_goal);b.local_history_epoch=int(r.epoch)
 b.speed=float(r.speed);b.gravity_scale_value=float(r.gravity);b.birth_exit=vec(r.birth_exit);b.visual_color=Color.html(r.color);b.color_strength=float(r.strength)
 var mat:ShaderMaterial=b.girl.rig.get_node("body").material_override
 mat.set_shader_parameter("fabric_tint",b.visual_color);mat.set_shader_parameter("recolor_strength",b.color_strength)
 b.girl.reset_motion();b.reset_physics_interpolation()
