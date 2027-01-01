extends RefCounted
## F6 terminal defaults and logical plain-birth provenance. Portable data
## never contains a process-local RID, host handle or executable command.
const Dial=preload("res://scripts/meadows/meadow_arcade_dial.gd")
const Params=preload("res://scripts/skeleton/entity_parameters_2d.gd")
const SPECIES:=["fox","turtle"]
const FIELDS:=["size","speed","mass","gravity_scale","bounciness","luna_relation"]
const BIRTH_SPECIES:=["fox","turtle","cat"]
static func number(v:Variant)->bool:return (v is int or v is float) and is_finite(float(v))
static func serial(id:String,species:String)->int:
 var prefix:="MEADOWS_"+species.to_upper()+"_"
 if not id.begins_with(prefix):return -1
 var suffix:=id.trim_prefix(prefix);if not suffix.is_valid_int():return -1
 var n:=suffix.to_int();return n if n>1 and str(n)==suffix else -1
static func actual(species:String,key:String,raw:Variant)->Variant:
 if species not in SPECIES or key not in FIELDS:return null
 var p:=Params.new()
 if key=="luna_relation":
  var valid:Dictionary=p.normalize(species,key,raw);return valid.value if valid.get("ok",false) else null
 if not number(raw):return null
 var policy:=Dial.rule(p.get_spec(species,key))
 if policy.is_empty() or float(raw)<policy.lo or float(raw)>Dial.RESPONSE_END:return null
 var n:Dictionary=p.normalize(species,key,Dial.response(float(raw),policy));return n.value if n.get("ok",false) else null
static func valid_dial(species:String,key:String,row:Variant,parameters:Dictionary)->bool:
 if species not in SPECIES or key not in FIELDS or key=="luna_relation" or not row is Dictionary or row.size()!=2 or not row.get("dial") is String or not number(row.get("actual")) or not number(parameters.get(key)):return false
 if RegEx.create_from_string("^[0-9]+(?:\\.[0-9]{1,4})?$").search(row.dial)==null:return false
 var raw:=float(row.dial);var calculated:Variant=actual(species,key,raw)
 return calculated!=null and absf(float(calculated)-float(row.actual))<.0001 and absf(float(row.actual)-float(parameters[key]))<.0001
static func valid_birth(id:String,row:Variant,witness:Variant,max_serial:Variant)->bool:
 if not row is Dictionary or not witness is Dictionary or witness.size()!=2 or not witness.get("species") is String or witness.species not in BIRTH_SPECIES or not number(witness.get("serial")) or not number(max_serial):return false
 var n:=serial(id,witness.species)
 return n>1 and int(witness.serial)==n and float(witness.serial)==float(n) and n<=int(max_serial) and row.get("species")==witness.species and row.get("spawn_origin")=="console_spawn" and row.get("spawn_parent","")=="" and row.get("lake_copy_index",0)==0 and row.get("catalog_printed",true)==false
static func valid(state:Variant,fauna:Dictionary,max_serial:Variant)->bool:
 if not state is Dictionary or not number(max_serial):return false
 if state.is_empty():return not fauna.values().any(func(row):return row is Dictionary and row.get("spawn_origin","")=="console_spawn")
 if float(max_serial)!=floorf(float(max_serial)) or float(max_serial)<0. or float(max_serial)>2147483647.:return false
 if state.size()!=3 or not state.get("defaults") is Dictionary or not state.get("dials") is Dictionary or not state.get("births") is Dictionary:return false
 if state.defaults.is_empty() and state.dials.is_empty() and state.births.is_empty():return false
 for species in state.defaults:
  if species not in SPECIES or not state.defaults[species] is Dictionary or state.defaults[species].is_empty():return false
  for key in state.defaults[species]:
   if actual(species,key,state.defaults[species][key])==null:return false
 for id in state.dials:
  if not id is String or not fauna.get(id) is Dictionary or not state.dials[id] is Dictionary or state.dials[id].is_empty():return false
  var row:Dictionary=fauna[id];var species:Variant=row.get("species")
  if not species is String or not row.get("parameters") is Dictionary:return false
  for key in state.dials[id]:
   if not state.defaults.get(species,{}) is Dictionary or not state.defaults.get(species,{}).has(key) or not valid_dial(species,key,state.dials[id][key],row.parameters):return false
 for id in state.births:
  if not id is String or not valid_birth(id,fauna.get(id),state.births[id],max_serial):return false
 for id in fauna:
  if not fauna[id] is Dictionary:return false
  if (fauna[id].get("spawn_origin","")=="console_spawn")!=state.births.has(id):return false
 return true
