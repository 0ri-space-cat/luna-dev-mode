extends RefCounted
## F6 portable save has logical entity/component records, not native handles.
## This is a checksum-bound semantic lifecycle certificate, not a secret-key
## signature. Only actual verified native Delete issues it in a live world.
const Store=preload("res://shell/profile_store_3d.gd")
const TOKEN:="MEADOWS_AXOLOTL_REGENERATION"
const FORMS:=["fox","turtle","axolotl","cat"]
const SCHEMA:="catalog_module_destroyed_1"
static func _integer(v:Variant,lo:int,hi:int)->bool:
 return (v is int or v is float) and is_finite(float(v)) and float(v)==floorf(float(v)) and v>=lo and v<=hi
static func _index(id:String,species:String)->int:
 var prefix:="MEADOWS_"+species.to_upper()+"_"
 if species not in FORMS or not id.begins_with(prefix):return -1
 var tail:=id.trim_prefix(prefix)
 if not tail.is_valid_int():return -1
 var n:=tail.to_int()
 return n if n>0 and n<=2147483647 and str(n)==tail else -1
static func _serial_in(id:String)->int:
 for species:String in FORMS:
  var n:=_index(id,species)
  if n>0:return n
 return -1
static func _fields(id:String,species:String,serial:int,revision:int,stamp_ms:int)->Dictionary:
 return {"schema":SCHEMA,"token":TOKEN,"carrier":id,"species":species,"print_serial":serial,"destruction_revision":revision,"destroyed_at_ms":stamp_ms}
static func make(id:String,species:String,serial:int,revision:int,stamp_ms:int)->Dictionary:
 var result:=_fields(id,species,serial,revision,stamp_ms)
 result.digest=Store._canonical(result).sha256_text()
 return result
static func valid(raw:Dictionary,data:Variant)->bool:
 if not data is Dictionary or data.size()!=8 or not data.has_all(["schema","token","carrier","species","print_serial","destruction_revision","destroyed_at_ms","digest"]) or data.schema!=SCHEMA or data.token!=TOKEN or not data.carrier is String or not data.species is String or not data.digest is String:return false
 if not _integer(data.print_serial,1,2147483647) or not _integer(data.destruction_revision,2,2147483647) or not _integer(data.destroyed_at_ms,0,1000000000000000):return false
 var id:String=data.carrier;var species:String=data.species;var serial:int=int(data.print_serial)
 if _index(id,species)!=serial:return false
 var fields:=_fields(id,species,serial,int(data.destruction_revision),int(data.destroyed_at_ms))
 if data.digest!=Store._canonical(fields).sha256_text():return false
 if not _integer(raw.get("serial"),serial,2147483647) or not raw.get("fauna") is Dictionary or raw.fauna.has(id) or not raw.get("deleted_authored",{}) is Dictionary or raw.get("deleted_authored",{}).has(id):return false
 if not raw.get("clock") is Dictionary or not (raw.clock.get("seconds") is float or raw.clock.get("seconds") is int) or not is_finite(float(raw.clock.seconds)) or raw.clock.seconds<0 or float(data.destroyed_at_ms)>float(raw.clock.seconds)*1000.+1.:return false
 if not raw.get("extensions") is Dictionary or not raw.extensions.get("catalog") is Dictionary or raw.extensions.catalog.get(species)!=true:return false
 # The actual deletion of a real print never reduces the Catalog serial
 # or invalidates learned forms. A later real print may advance last_id.
 var last:Variant=raw.get("catalog_last_id")
 if not last is String:return false
 var last_serial:=_serial_in(last)
 if last_serial<serial or last_serial>int(raw.serial) or last_serial==serial and last!=id:return false
 for live_id in raw.fauna:
  if not live_id is String or _serial_in(live_id)==serial:return false
  var row:Variant=raw.fauna[live_id]
  if not row is Dictionary or not row.get("components") is Dictionary:return false
  for component in ["ABILITY_SET","ABILITY_BANK","STAMP_SLOT"]:
   var collection:Variant=row.components.get(component,{})
   if not collection is Dictionary or not collection.get("instances",{}) is Dictionary or not _without_regeneration(collection.get("instances",{})):return false
 if not raw.get("module_stock") is Dictionary or not _without_regeneration(raw.module_stock) or not raw.get("module_phases") is Dictionary or not raw.module_phases.is_empty():return false
 var stamp:Variant=raw.get("profile_stamp",{"slot":{},"marks":{}})
 return stamp is Dictionary and stamp.get("slot")=={} and stamp.get("marks")=={}

# Only the AXO token was destroyed. The full authored partition is
# independently verified by the bank on import.
static func _without_regeneration(modules:Dictionary)->bool:
 for key in modules:
  if not key is String or not key.begins_with("NINE_LIVES_") or modules[key]!={"ability_id":"NINE_LIVES","enabled":true,"protected":false}:return false
 return true
