extends RefCounted
## First portable quiet-core profile contract. Nothing is wired to the
## red close button until the whole 3D world has portable coverage.
## This does not reinterpret elapsed time or preserve process-local RIDs:
## stable authored logical ids are rebound only in a fresh staging scene.
const Store=preload("res://shell/profile_store_3d.gd")
const CameraProfile=preload("res://shell/profile_camera_3d.gd")
const Tools=preload("res://tools3d/held_tools.gd")
const CONTRACT:="quiet_core_1"
var last_rejection:=""

static func _same(a:Variant,b:Variant)->bool:return Store._canonical(a)==Store._canonical(b)
static func _keys(a:Dictionary,b:Dictionary)->bool:return a.size()==b.size() and a.keys().all(func(k):return b.has(k))
static func _integer(v:Variant)->bool:return (v is int or v is float) and is_finite(float(v)) and float(v)==floorf(float(v))
static func _number(v:Variant)->bool:return (v is int or v is float) and is_finite(float(v))

static func valid_payload(data:Dictionary)->bool:
 if data.keys().size() not in [3,4] or (data.size()==4 and not data.has("camera")) or data.get("contract")!=CONTRACT or not data.get("core") is Dictionary or not data.get("technical") is Dictionary:return false
 var raw:Dictionary=data.core
 if raw.get("version")!=1 or not raw.get("player") is Dictionary or not raw.get("fauna") is Dictionary or not raw.get("artifacts") is Dictionary or not raw.get("pockets") is Dictionary or not raw.get("extensions") is Dictionary:return false
 if not CameraProfile.valid(data.get("camera",CameraProfile.default_row()),raw.get("region")):return false
 if raw.player.has("instance") or not raw.pockets.get("items") is Array:return false
 for section:Dictionary in [raw.fauna,raw.artifacts]:
  for id in section:
   if not id is String or not section[id] is Dictionary or section[id].has("instance"):return false
 for row in raw.pockets.items:
  if not row is Dictionary or not row.get("id") is String or row.has("instance") or row.has("model"):return false
 return not _technical_plan(data.technical).is_empty()

static func _technical_plan(raw:Dictionary)->Dictionary:
 # Values pass the original reserve/history validator after JSON's numeric
 # representation is normalized; never forgive debt or invent incidents.
 if raw.keys().size()!=4 or not raw.has_all(["serial","active_seconds","reserved_work","history"]) or not _integer(raw.serial) or not _number(raw.active_seconds) or not _number(raw.reserved_work) or not raw.history is Array:return {}
 var serial:=int(raw.serial);var time:=float(raw.active_seconds);var work:=float(raw.reserved_work)
 if not is_finite(time) or time<0. or work<0. or work>512. or serial<0 or raw.history.size()!=mini(serial,64):return {}
 var history:Array=[];var previous:=0.;var expected:int=serial-raw.history.size()
 for row in raw.history:
  expected+=1
  if not row is Dictionary or row.keys().size()!=5 or not row.has_all(["id","time","cost","scripts","source"]) or not _integer(row.id) or not _integer(row.cost) or not _integer(row.scripts) or not _number(row.time) or not row.source is String:return {}
  if int(row.id)!=expected or float(row.time)<previous or float(row.time)>time or row.source not in ["SUPERNOVA","SCRIPTS","POPULATION"] or int(row.cost)<=(48 if row.source=="POPULATION" else 512) or (int(row.scripts)!=0 if row.source in ["SUPERNOVA","POPULATION"] else int(row.scripts)<1 or int(row.scripts)>16):return {}
  previous=float(row.time)
  history.append({"id":int(row.id),"time":float(row.time),"cost":int(row.cost),"scripts":int(row.scripts),"source":row.source})
 return {"serial":serial,"active_seconds":time,"reserved_work":work,"history":history}

func _fail(reason:String)->bool:
 last_rejection=reason;return false

func capture(game:Node)->Dictionary:
 last_rejection=""
 var core:RefCounted=game.world_history.restore_core
 var camera:=CameraProfile.capture(game)
 if camera.is_empty():last_rejection="camera_contract";return {}
 var raw:Dictionary=core.capture(true)
 if raw.is_empty() or core._validate(raw,true).is_empty():
  last_rejection="core_"+core.last_rejection;return {}
 # Disk uses logical ids only; no process-local identity or model handle.
 raw=raw.duplicate(true);raw.player.erase("instance")
 for section:Dictionary in [raw.fauna,raw.artifacts]:
  for id:String in section:section[id].erase("instance")
 for row:Dictionary in raw.pockets.items:row.erase("instance");row.erase("model")
 var result:Dictionary={"contract":CONTRACT,"core":raw,"technical":game.script_recovery.snapshot(),"camera":camera}
 if not valid_payload(result):last_rejection="payload";return {}
 return result

func restore_staging(game:Node,payload:Dictionary)->bool:
 last_rejection=""
 # A failed load is discarded by the loader, never partially applied to
 # a live session. This first adapter is usable only on a fresh scene.
 if not game.has_meta(&"profile_import_staging") or game.get_meta(&"profile_import_staging")!=true:return _fail("not_staging")
 if not valid_payload(payload):return _fail("payload")
 var w:Node=game.world;var core:RefCounted=game.world_history.restore_core
 var fresh:Dictionary=core.capture(true)
 if fresh.is_empty():return _fail("fresh_not_quiet")
 var raw:Dictionary=payload.core.duplicate(true)
 # This first slice covers the actual authored base roster and physical
 # item custody. Other region/clone/portal/roster extensions remain
 # refused until their portable reconstruction has its own validator.
 if raw.get("region")!=fresh.region or raw.get("wand_duplicate")!=fresh.wand_duplicate or not _same(raw.get("wand_modes"),fresh.wand_modes) or not _same(raw.get("module_stock"),fresh.module_stock) or not _keys(raw.fauna,fresh.fauna):return _fail("portable_roster_or_progression")
 # Compare everything except the independently validated interface flags.
 var ext:Dictionary=raw.extensions.duplicate(true);var live:Dictionary=fresh.extensions.duplicate(true)
 var want_cursor:Variant=ext.get("cursor",{});ext.erase("cursor");live.erase("cursor")
 var want_frame:Variant=ext.get("game_frame",true);ext.erase("game_frame");live.erase("game_frame")
 if not _same(ext,live) or not want_cursor is Dictionary or not want_frame is bool:return _fail("portable_extension")
 if not want_cursor.is_empty() and (not _keys(want_cursor,game.direct_hack.flags) or not want_cursor.values().all(func(v):return v is bool)):return _fail("cursor_schema")
 if not want_frame and not is_instance_valid(w.shell_host):return _fail("frame_context")
 if not raw.pockets.items.size()==fresh.pockets.items.size():return _fail("portable_pockets")
 var actual_ids:Dictionary={}
 for row:Dictionary in fresh.pockets.items:actual_ids[row.id]=row
 var seen:Dictionary={}
 for row:Dictionary in raw.pockets.items:
  if seen.has(row.id) or not actual_ids.has(row.id):return _fail("pocket_id")
  seen[row.id]=true
  var r:Dictionary=actual_ids[row.id]
  if row.get("kind")!=r.kind or row.get("portions")!=r.portions or row.get("edible")!=r.edible or not _same(row.get("effects"),r.effects):return _fail("pocket_contents")
  row.instance=r.instance;row.model=r.model
 for id:String in raw.artifacts:
  if id not in Tools.IDS and (id!="wand-copy" or not game.wands.duplicate_exists):return _fail("artifact_id")
  if not raw.artifacts[id] is Dictionary:return _fail("artifact_row")
 for id:String in raw.fauna:
  if raw.fauna[id].get("species")!=fresh.fauna[id].species:return _fail("fauna_species")
  raw.fauna[id].instance=fresh.fauna[id].instance
 raw.player.instance=fresh.player.instance
 # Rebuild legitimate lazy artifact bodies by their authored type, then
 # bind only those actual native instances to the existing strict core.
 for id:String in raw.artifacts:
  var live_record:Dictionary=game.inventory.record(id)
  if live_record.is_empty():return _fail("artifact_materialization")
  raw.artifacts[id].instance=str(live_record.body.get_instance_id())
 for id:String in game.direct_hack.flags:game.direct_hack.flags[id]=want_cursor.get(id,false)
 if is_instance_valid(w.shell_host):w.shell_host.frame_runtime.solid=want_frame
 # Existing core still performs full schema, geometry, custody, status,
 # identity, and module preflight. It is not weakened for a disk import.
 if not core.restore(raw,true):return _fail("core_"+core.last_rejection)
 if not game.script_recovery.restore(_technical_plan(payload.technical)):return _fail("technical_history")
 if not CameraProfile.restore_staging(game,payload.get("camera",CameraProfile.default_row()),raw.region):return _fail("camera_restore")
 game.remove_meta(&"profile_import_staging")
 return true

# Only a fully restored fresh scene may authorize a primary write. This
# also keeps an invalid but checksum-valid old primary from replacing a
# known-good backup. A future host can discard staging on any failure.
func verify_and_write(staging_game:Node,payload:Dictionary,store:RefCounted,path:=Store.PATH)->bool:
 if not restore_staging(staging_game,payload):return false
 store.confirm_verified(payload)
 if not store.write(payload,valid_payload,path):return _fail(store.last_error)
 return true
