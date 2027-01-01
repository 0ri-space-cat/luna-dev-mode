extends RefCounted
## Separate explicit F6 terminal authority. Natural Lake contact modes and
## their physical upgrade witness are never synthesized by a command.
const Pair=preload("res://scripts/skeleton/wand_pair_2d.gd")
const LEVELS=["ORDINARY","PLAYFUL","DEVELOPER"]
static func body_id(id:String)->String:return "wand-copy" if id==Pair.DUPLICATE else "wand"
static func valid(value:Variant,raw:Dictionary)->bool:
 if value is Dictionary and value.is_empty():return true
 if not value is Dictionary or value.size()>2 or not raw.get("wand_modes") is Dictionary or not raw.get("wand_duplicate") is bool or not raw.get("artifacts") is Dictionary:return false
 for id in value:
  if id not in [Pair.ORIGINAL,Pair.DUPLICATE] or not raw.wand_modes.has(id) or (id==Pair.DUPLICATE and not raw.wand_duplicate):return false
  var row:Variant=value[id];var body:Variant=raw.artifacts.get(body_id(id))
  if not body is Dictionary or not body.get("carried") is bool or not row is Dictionary or row.size()!=3 or not row.has_all(["level","origin","source"]) or not row.level is String or row.level not in LEVELS or not row.origin is String or not row.source is String:return false
  match row.origin:
   "TERMINAL":if row.source!=id:return false
   "LAKE_COPY":if id!=Pair.DUPLICATE or row.source!=Pair.ORIGINAL or not raw.wand_duplicate:return false
   "CONTACT":if not raw.wand_duplicate or row.level!="DEVELOPER" or row.source not in [Pair.ORIGINAL,Pair.DUPLICATE] or row.source==id:return false
   _:return false
 return true
