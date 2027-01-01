extends RefCounted
## F6 Remote printer knowledge and cumulative finite print ledger. World
## history binds this state to native pocket witnesses; disk staging carries
## logical IDs only, never RID or a hidden native body.
const MAX_CREATED:=18
const DONUT:="DONUT"
const VIAL:="ALC-R12"
const Recipes=preload("res://mechanics/alchemy_recipes_3d.gd")
const Stable=preload("res://mechanics/temporal_luna_motion_3d.gd")
static func valid(value:Variant,learned:Dictionary)->bool:
 if not value is Dictionary:return false
 if value.is_empty():return true
 if value.size()!=2 or not value.get("seen") is bool or not value.get("prints") is Array or value.prints.size()>MAX_CREATED:return false
 for kind:Variant in value.prints:
  if kind!=DONUT and kind!=VIAL:return false
  if kind==DONUT and not value.seen:return false
  if kind==VIAL and learned.get(VIAL,false)!=true:return false
 return value.seen or not value.prints.is_empty()
static func id_for(kind:String,serial:int)->String:
 return "REMOTE_%s_%d"%["DONUT" if kind==DONUT else "VIAL",serial]
static func kind_for(id:String,value:Dictionary)->String:
 var ledger:Array=value.get("prints",[])
 for i:int in ledger.size():
  if id==id_for(str(ledger[i]),i+1):return str(ledger[i])
 return ""
static func effects(kind:String)->Array:return [] if kind==DONUT else Recipes.effects(VIAL)
static func row_valid(kind:String,row:Dictionary)->bool:
 return kind in [DONUT,VIAL] and row.get("kind")==("food" if kind==DONUT else "drink") and row.get("edible")==true and Stable._canon(row.get("effects"))==Stable._canon(effects(kind))
static func ancestor(before:Dictionary,after:Dictionary)->bool:
 if before.get("seen",false) and not after.get("seen",false):return false
 var a:Array=before.get("prints",[]);var b:Array=after.get("prints",[])
 return a.size()<=b.size() and a==b.slice(0,a.size())
