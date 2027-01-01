extends RefCounted
## A finite reserved Stamp token plus its temporary projections. No local
## weakrefs, material handles, icon nodes or hold-progress are serialized.
const TOKEN:="MEADOWS_AXOLOTL_REGENERATION"
const ABILITY:="REGENERATION"
const DURATION:=90.
static func empty_state()->Dictionary:return {"slot":{},"marks":{}}
static func capture(game:Node)->Dictionary:
 var st:Node=game.stamp_runtime
 if st.owns_pause or st.hold_elapsed>=0.:return {}
 var rows:Dictionary={}
 for id:String in st.marks:
  var mark:Dictionary=st.marks[id];var b:Node=mark.body.get_ref()
  if not is_instance_valid(b) or (b!=game.world.player if id=="LUNA" else game.foxes.get(id)!=b):return {}
  rows[id]={"token":mark.token,"ability":mark.ability,"remaining":mark.remaining}
 return {"slot":game.module_bank.stamp_slot(),"marks":rows}
static func number(v:Variant)->bool:return (v is int or v is float) and is_finite(float(v))
static func validate(data:Variant,raw:Dictionary)->bool:
 if not data is Dictionary or data.size()!=2 or not data.get("slot") is Dictionary or not data.get("marks") is Dictionary:return false
 var canonical:Dictionary={TOKEN:{"ability_id":ABILITY,"enabled":true,"protected":false}}
 if not data.slot.is_empty() and data.slot!=canonical:return false
 if not data.marks.is_empty() and data.slot.is_empty():return false
 for id in data.marks:
  var row:Variant=data.marks[id]
  if not id is String or not row is Dictionary or row.size()!=3 or row.get("token")!=TOKEN or row.get("ability")!=ABILITY or not number(row.get("remaining")) or float(row.remaining)<=0. or float(row.remaining)>DURATION:return false
  if id=="LUNA":
   if not number(raw.player.get("health")) or float(raw.player.health)<=0.:return false
  else:
   var state:Variant=raw.fauna.get(id)
   if not state is Dictionary or not state.get("parameters") is Dictionary or state.parameters.get("alive")!=true or not number(state.get("hp")) or float(state.hp)<=0.:return false
   # A temporary projection cannot coexist with an innate/permanent copy of
   # the same ability. The module bank separately proves unique ownership.
   var components:Variant=state.get("components")
   if not components is Dictionary:return false
   var ability:Variant=components.get("ABILITY_SET",{})
   if not ability is Dictionary or not ability.get("ids",[]) is Array or ability.get("ids",[]).has(ABILITY) or not ability.get("instances",{}) is Dictionary:return false
   for token in ability.get("instances",{}):
    var instance:Variant=ability.instances[token]
    if not instance is Dictionary or instance.get("ability_id")==ABILITY:return false
 return true
static func restore_staging(game:Node,data:Dictionary)->bool:
 if not game.get_meta(&"profile_import_staging",false) or not game.stamp_runtime.marks.is_empty() or game.module_bank.stamp_slot()!=data.slot:return false
 var st:Node=game.stamp_runtime
 for id:String in data.marks:
  var b:Node=game.world.player if id=="LUNA" else game.foxes.get(id)
  if not is_instance_valid(b) or not st._mark(b,id,st.current()):return false
  st.marks[id].remaining=float(data.marks[id].remaining)
 return true
