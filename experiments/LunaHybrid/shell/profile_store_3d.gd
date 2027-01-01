extends RefCounted
## Independent, versioned F5 prototype namespace. Never read or overwrite
## F6's profile. A validated temp replacement preserves a known-good backup.
const PATH:="user://luna_hybrid_3d_profile.json"
const KIND:="luna_hybrid_3d_profile"
const FORMAT:=1
const MAX_SAVE_BYTES:=4*1024*1024
var last_error:=""
var recovered_backup:=false
# Digests authorized only after the actual staging-scene restore passed.
var _verified:Dictionary={}

static func _legacy_canonical(value:Variant)->String:
 return JSON.stringify(JSON.parse_string(JSON.stringify(value,"",true,true)),"",true,true)

static func _canonical(value:Variant)->String:
 # Godot's full-precision decimal parser can shift a final binary ULP
 # on a serialize/parse cycle (e.g. tiny physical velocities). A single
 # roundtrip is not necessarily a fixed point: authentic staged writes
 # could fail their own checksum. Normalize to the deterministic fixed
 # point, or the least member of a cycle, without lowering precision.
 var current:=JSON.stringify(value,"",true,true)
 var seen:Dictionary={};var sequence:Array[String]=[]
 for i in 32:
  if seen.has(current):
   var cycle:Array=sequence.slice(int(seen[current]));cycle.sort()
   return str(cycle[0]) if not cycle.is_empty() else ""
  seen[current]=sequence.size();sequence.append(current)
  var next:=JSON.stringify(JSON.parse_string(current),"",true,true)
  if next==current:return current
  current=next
 # Unusual nonconvergent data cannot be authorized by a blank digest.
 return ""

func _valid_path(path:String)->bool:
 # No traversal, arbitrary external path or collision with authored F6.
 return path==PATH or (path.begins_with("user://luna_hybrid_profile_qa_") and path.ends_with(".json") and not path.trim_prefix("user://").contains("/") and not path.contains(".."))

func _fail(reason:String)->bool:
 last_error=reason;return false

func _read_at(path:String,validator:Callable)->Dictionary:
 if not FileAccess.file_exists(path):return {}
 var f:=FileAccess.open(path,FileAccess.READ)
 if f==null:return {}
 if f.get_length()<=0 or f.get_length()>MAX_SAVE_BYTES:f.close();return {}
 var text:=f.get_as_text();f.close()
 var j:=JSON.new()
 if j.parse(text)!=OK or not j.data is Dictionary:return {}
 var data:Dictionary=j.data
 if data.get("kind")!=KIND or data.get("format")!=FORMAT or not data.get("payload") is Dictionary or not data.get("sha256") is String:return {}
 var payload:Dictionary=data.payload
 var canonical:=_canonical(payload)
 if canonical.is_empty() or (data.sha256!=canonical.sha256_text() and data.sha256!=_legacy_canonical(payload).sha256_text()) or not validator.is_valid() or not validator.call(payload):return {}
 return payload

func confirm_verified(payload:Dictionary):
 var canonical:=_canonical(payload)
 if not canonical.is_empty():_verified[canonical.sha256_text()]=true

func write(payload:Dictionary,validator:Callable,path:=PATH)->bool:
 last_error="";recovered_backup=false
 if not _valid_path(path):return _fail("profile_path")
 if not validator.is_valid() or not validator.call(payload):return _fail("profile_schema")
 var canonical:=_canonical(payload)
 if canonical.is_empty():return _fail("profile_canonical")
 var digest:=canonical.sha256_text()
 if not _verified.has(digest):return _fail("profile_not_staged")
 var envelope:Dictionary={"kind":KIND,"format":FORMAT,"payload":payload,"sha256":digest}
 var encoded:=JSON.stringify(envelope,"",true,true)
 if encoded.to_utf8_buffer().size()>MAX_SAVE_BYTES:return _fail("profile_size")
 var temp:=path+".tmp"
 var f:=FileAccess.open(temp,FileAccess.WRITE)
 if f==null:return _fail("profile_temp")
 f.store_string(encoded);f.flush();var ok:=f.get_error()==OK;f.close()
 if not ok or _read_at(temp,validator).is_empty():
  DirAccess.remove_absolute(ProjectSettings.globalize_path(temp));return _fail("profile_verify")
 # Invalid old primary may never overwrite the existing good backup.
 var previous:=_read_at(path,validator)
 if not previous.is_empty() and _verified.has(_canonical(previous).sha256_text()):
  if DirAccess.copy_absolute(ProjectSettings.globalize_path(path),ProjectSettings.globalize_path(path+".bak"))!=OK:
   DirAccess.remove_absolute(ProjectSettings.globalize_path(temp));return _fail("profile_backup")
 if DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),ProjectSettings.globalize_path(path))!=OK:
  DirAccess.remove_absolute(ProjectSettings.globalize_path(temp));return _fail("profile_replace")
 return true

func candidates(validator:Callable,path:=PATH)->Array[Dictionary]:
 last_error="";recovered_backup=false
 var result:Array[Dictionary]=[]
 if not _valid_path(path):last_error="profile_path";return result
 for suffix in ["",".bak"]:
  var data:=_read_at(path+suffix,validator)
  if not data.is_empty():result.append({"payload":data,"backup":suffix!="", "path":path+suffix})
 if result.is_empty():last_error="profile_missing_or_corrupt"
 return result

func read(validator:Callable,path:=PATH)->Dictionary:
 var rows:=candidates(validator,path)
 if rows.is_empty():return {}
 recovered_backup=rows[0].backup
 return rows[0].payload
