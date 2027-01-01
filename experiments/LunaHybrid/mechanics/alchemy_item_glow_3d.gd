extends Node
## A Lumo lease belongs to the actual physical item identity, not to the
## selected slot, a UI sprite or a copied tool. Hidden stow freezes the
## lease; a visible equipped real model carries the same local light.
const Stage=preload("res://world/hybrid_stage.gd")
const Tools=preload("res://tools3d/held_tools.gd")
const Profile=preload("res://scripts/runtime2d/consumable_profile_2d.gd")
var g:Node
var rows:Dictionary={}
func setup(game:Node):g=game;name="AlchemyItemLumo"
static func empty_state()->Dictionary:return {"artifacts":{},"pockets":{}}
func record_for(section:String,id:String)->Dictionary:
 if section=="artifacts":
  # Deployed threshold has its own ownership/geometry transaction, not
  # an ordinary pickable body. Do not light a hidden duplicate door.
  if id=="luna-door":return {}
  return g.inventory.records.get(id,{})
 if section=="pockets":return g.pockets.records.get(id,{})
 return {}
func _identity(b:Node3D)->Dictionary:
 if not is_instance_valid(b):return {}
 for pair:Array in [["artifact_id","artifacts"],["pocket_id","pockets"]]:
  if not b.has_meta(pair[0]):continue
  var id:String=b.get_meta(pair[0]);var r:=record_for(pair[1],id)
  if not r.is_empty() and r.body==b:return {"section":pair[1],"id":id}
 return {}
func _valid_record(r:Dictionary)->bool:
 return not r.is_empty() and is_instance_valid(r.body) and is_instance_valid(r.model) and not r.body.is_queued_for_deletion() and not r.model.is_queued_for_deletion()
func _ground(section:String,r:Dictionary)->bool:return (not r.carried if section=="artifacts" else r.slot<0) and r.body.is_visible_in_tree() and not r.body.freeze
func _key(section:String,id:String)->String:return section+":"+id
func _bind(section:String,id:String,seconds:float):
 var r:=record_for(section,id);var key:=_key(section,id);var m:Node3D=r.model
 if rows.has(key):
  rows[key].remaining=maxf(float(rows[key].remaining),seconds)
  return
 var light:=OmniLight3D.new();light.name="LumoItemLocalLight";light.light_color=Color("#ffe7aa");light.light_energy=.9;light.omni_attenuation=1.6;light.shadow_enabled=false;m.add_child(light);light.top_level=true
 var bounds:=Tools.bounds(m)
 light.global_transform=Transform3D(Basis.IDENTITY,m.to_global(bounds.get_center()))
 light.omni_range=100.*Stage.UNIT
 rows[key]={"section":section,"id":id,"body":r.body,"model":m,"light":light,"center":bounds.get_center(),"remaining":seconds}
 r.body.set_meta("alchemy_item_glow",true)
func start_ground(b:Node3D,seconds:float)->bool:
 var info:=_identity(b)
 if info.is_empty() or not is_finite(seconds) or seconds<=0. or seconds>Profile.GLOW_LIMIT:return false
 var r:=record_for(info.section,info.id)
 if not _valid_record(r) or not _ground(info.section,r):return false
 _bind(info.section,info.id,seconds);return true
func _live(row:Dictionary)->bool:
 var r:=record_for(row.section,row.id)
 return _valid_record(r) and r.body==row.body and r.model==row.model and is_instance_valid(row.light) and row.light.get_parent()==row.model and row.body.has_meta("alchemy_item_glow")
func _visible(row:Dictionary)->bool:
 if not _live(row):return false
 var r:=record_for(row.section,row.id)
 if row.section=="artifacts" and r.carried:return row.model==g.held_mesh and row.model.is_visible_in_tree() and not g.world.player_outside
 if row.section=="pockets" and r.slot>=0:return false
 return _ground(row.section,r) and row.model.is_visible_in_tree()
func _clear(key:String):
 var row:Dictionary=rows[key]
 if is_instance_valid(row.body):row.body.remove_meta("alchemy_item_glow")
 if is_instance_valid(row.light):row.light.hide();row.light.queue_free()
 rows.erase(key)
func clear_body(b:Node3D)->bool:
 var identity:=_identity(b)
 if identity.is_empty():return false
 var key:=_key(identity.section,identity.id)
 if not rows.has(key):return false
 _clear(key);return true
func tick(dt:float):
 if dt<=0.:return
 for key:String in rows.keys():
  var row:Dictionary=rows[key]
  if not _live(row):_clear(key);continue
  var active:=_visible(row)
  row.light.visible=active
  if not active:continue
  row.remaining=maxf(0.,float(row.remaining)-g.world_clock.sim_delta(dt))
  if row.remaining<=.00001:_clear(key)
func sources()->Array[Dictionary]:
 var out:Array[Dictionary]=[]
 for row:Dictionary in rows.values():
  if not _visible(row):continue
  var power:=smoothstep(0.,.30,float(row.remaining))*.9
  row.light.visible=true;row.light.light_energy=power
  var point:Vector3=row.model.to_global(row.center);var radius:=100.*Stage.UNIT
  # Preserve true parent ownership, without inheriting the equipped
  # model scale in the emitted light radius.
  row.light.global_transform=Transform3D(Basis.IDENTITY,point)
  row.light.omni_range=radius
  out.append({"point":point,"radius":radius,"power":power})
 return out
func snapshot()->Dictionary:
 var result:=empty_state()
 for key:String in rows:
  var row:Dictionary=rows[key]
  if not _live(row) or key!=_key(row.section,row.id) or not is_finite(float(row.remaining)) or row.remaining<=0. or row.remaining>Profile.GLOW_LIMIT:return {}
  result[row.section][row.id]=row.remaining
 # Detect orphan state rather than silently save an incomplete light map.
 for section:String in ["artifacts","pockets"]:
  var source:Dictionary=g.inventory.records if section=="artifacts" else g.pockets.records
  for id:String in source:
   if not is_instance_valid(source[id].body):return {}
   if source[id].body.has_meta("alchemy_item_glow")!=result[section].has(id):return {}
 return result
func valid_snapshot(raw:Variant,artifacts:Dictionary,pockets:Dictionary)->bool:
 if not raw is Dictionary or raw.size()!=2 or not raw.get("artifacts") is Dictionary or not raw.get("pockets") is Dictionary:return false
 for section:String in ["artifacts","pockets"]:
  var expected:Dictionary=artifacts if section=="artifacts" else pockets
  for id in raw[section]:
   if not id is String or not expected.has(id):return false
   var native:=record_for(section,id)
   # A confirmed historical pocket plan may resurrect this exact retained
   # body before the existing light restore; never recreate a missing item.
   if native.is_empty() and section=="pockets" and g.pockets.retired.has(id):native=g.pockets.retired[id].row
   if not _valid_record(native):return false
   var value:Variant=raw[section][id]
   if not (value is float or value is int) or not is_finite(float(value)) or float(value)<=0. or float(value)>Profile.GLOW_LIMIT:return false
 return true
func restore(raw:Dictionary):
 for key:String in rows.keys():_clear(key)
 for section:String in ["artifacts","pockets"]:
  for id:String in raw[section]:_bind(section,id,float(raw[section][id]))
