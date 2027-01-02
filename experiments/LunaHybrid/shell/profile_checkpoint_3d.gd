extends RefCounted
const RiftProfile=preload("res://mechanics/rift_camera_profile_3d.gd")
## First portable quiet-core profile contract. Nothing is wired to the
## red close button until the whole 3D world has portable coverage.
## This does not reinterpret elapsed time or preserve process-local RIDs:
## stable authored logical ids are rebound only in a fresh staging scene.
const WandAuthority=preload("res://mechanics/wand_authority_profile_3d.gd")
const NotebookProfile=preload("res://mechanics/notebook_profile_3d.gd")
const ConsoleState=preload("res://mechanics/eternia_console_state_3d.gd")
const ModuleDeath=preload("res://mechanics/profile_module_death_3d.gd")
const Store=preload("res://shell/profile_store_3d.gd")
const CameraProfile=preload("res://shell/profile_camera_3d.gd")
const StampProfile=preload("res://mechanics/profile_stamp_state_3d.gd")
const MapleProfile=preload("res://mechanics/profile_maple_state_3d.gd")
const DoorProfile=preload("res://mechanics/profile_door_state_3d.gd")
const PortalProfile=preload("res://mechanics/profile_portal_state_3d.gd")
const ControlProfile=preload("res://mechanics/luna_control_profile_3d.gd")
const CloneProfile=preload("res://mechanics/profile_clone_state_3d.gd")
const PocketProfile=preload("res://shell/profile_pockets_3d.gd")
const Catalog=preload("res://mechanics/catalog_runtime_3d.gd")
const Tools=preload("res://tools3d/held_tools.gd")
const CONTRACT:="quiet_core_1"
var last_rejection:=""

static func _same(a:Variant,b:Variant)->bool:
 var first:=Store._canonical(a)
 return not first.is_empty() and first==Store._canonical(b)
static func _keys(a:Dictionary,b:Dictionary)->bool:return a.size()==b.size() and a.keys().all(func(k):return b.has(k))
static func _integer(v:Variant)->bool:return (v is int or v is float) and is_finite(float(v)) and float(v)==floorf(float(v))
static func _number(v:Variant)->bool:return (v is int or v is float) and is_finite(float(v))

static func valid_payload(data:Dictionary)->bool:
 if not data.keys().all(func(k):return k in ["contract","core","technical","camera","hack_discoveries","authored_cat","scripts"]) or not data.has_all(["contract","core","technical"]) or data.get("contract")!=CONTRACT or not data.get("core") is Dictionary or not data.get("technical") is Dictionary:return false
 if not data.get("authored_cat",false) is bool:return false
 var discoveries:Variant=data.get("hack_discoveries",{})
 if not discoveries is Dictionary or not discoveries.keys().all(func(k):return k in ["cursor","interface","self","wand_slot","wand_upgrade"] and discoveries[k] is bool):return false
 var raw:Dictionary=data.core
 if raw.get("version")!=1 or not raw.get("player") is Dictionary or not raw.get("fauna") is Dictionary or not raw.get("artifacts") is Dictionary or not raw.get("pockets") is Dictionary or not raw.get("extensions") is Dictionary:return false
 if not CameraProfile.valid(data.get("camera",CameraProfile.default_row()),raw.get("region")):return false
 var rift:Variant=raw.get("rift_camera",{})
 if not RiftProfile.valid(rift,raw) or (not rift.is_empty() and not RiftProfile.same_camera(rift.camera,data.get("camera",CameraProfile.default_row()))):return false
 if raw.player.has("instance") or not raw.pockets.get("items") is Array:return false
 if raw.has("body_control") and not ControlProfile.valid(raw.body_control,raw.player,raw.get("profile_clones",{}),raw.region):return false
 if raw.has("profile_module_death") and not ModuleDeath.valid(raw,raw.profile_module_death):return false
 if not ConsoleState.valid(raw.get("console_state",{}),raw.fauna,raw.get("serial")) or not WandAuthority.valid(raw.get("wand_authority",{}),raw):return false
 for section:Dictionary in [raw.fauna,raw.artifacts]:
  for id in section:
   if not id is String or not section[id] is Dictionary or section[id].has("instance"):return false
 for row in raw.pockets.items:
  if not row is Dictionary or not row.get("id") is String or row.has("instance") or row.has("model"):return false
 var scripts:Variant=data.get("scripts",{})
 if not scripts is Dictionary or raw.get("profile_scripts",false)!=(not scripts.is_empty()) or (raw.has("profile_scripts") and (not raw.profile_scripts is bool or raw.profile_scripts!=true)):return false
 return NotebookProfile.valid(scripts,raw) and not _technical_plan(data.technical).is_empty()

static func _catalog_serial(id:String,species:String)->int:
 if not Catalog.FORMS.has(species):return -1
 var prefix:="MEADOWS_"+species.to_upper()+"_"
 if not id.begins_with(prefix):return -1
 var suffix:=id.trim_prefix(prefix)
 if not suffix.is_valid_int():return -1
 var index:=suffix.to_int()
 return index if index>0 and str(index)==suffix else -1

static func _known_catalog(value:Variant)->bool:
 return value is Dictionary and value.keys().all(func(k):return k is String and Catalog.FORMS.has(k) and value[k] is bool and value[k])

# New logical ids are accepted only from the actual ordinary Catalog/copy
# contract. Base authored identities cannot vanish or be renamed here.
# The native Core performs geometry, parameters and transactional creation.
func _portable_additions(game:Node,raw:Dictionary,fresh:Dictionary)->Dictionary:
 if not _integer(raw.get("serial")) or float(raw.serial)<float(fresh.serial) or float(raw.serial)>2147483647.:return {}
 if raw.fauna.size()>Catalog.LIMIT or not raw.get("module_phases") is Dictionary or not _integer(raw.get("lake_fauna_count")) or float(raw.lake_fauna_count)<0. or int(raw.lake_fauna_count)>game.world.lake.MAX_FAUNA:return {}
 var core:RefCounted=game.world_history.restore_core
 if not core._valid_profile_deletions(raw):return {}
 var removals:Array[String]=[]
 for id:String in fresh.fauna:
  if not raw.fauna.has(id):
   if not raw.get("deleted_authored",{}).has(id) or not game.profile_authored_ordinary.has(id) or not fresh.fauna[id].components.is_empty() or fresh.fauna[id].stored:return {}
   removals.append(id)
  elif raw.fauna[id].get("species")!=fresh.fauna[id].species:return {}
 var known:Variant=raw.extensions.get("catalog",{})
 if not _known_catalog(known):return {}
 var additions:Array[String]=[];var serials:Dictionary={};var lake_ordinals:Dictionary={}
 for id:String in raw.fauna:
  if fresh.fauna.has(id):continue
  var row:Dictionary=raw.fauna[id];var species:Variant=row.get("species")
  if not species is String or not row.get("components") is Dictionary or not row.get("roles") is Array or not row.get("tags") is Array or not row.get("stored") is bool or not row.get("catalog_printed") is bool:return {}
  var index:=_catalog_serial(id,species)
  if index<=int(fresh.serial) or index>int(raw.serial) or serials.has(index) or raw.module_phases.has(id):return {}
  var at:Vector3=core.read_vec(row.get("position"))
  if not at.is_finite():return {}
  var address:String=game.world_history.address(at)
  if row.catalog_printed:
   if not known.has(species) or not core._ordinary_catalog(id,row,address,true):return {}
  elif row.get("spawn_origin","")=="console_spawn":
   if species=="cat" and not game.world.meadow_cat_enabled:return {}
   if not core._ordinary_console(id,row,address,raw.get("console_state",{}),raw.serial,true):return {}
  else:
   if not core._ordinary_copy(id,row,address,true):return {}
   if row.spawn_origin=="lake_copy":
    var ordinal:=int(row.lake_copy_index)
    if ordinal>int(raw.lake_fauna_count) or lake_ordinals.has(ordinal):return {}
    lake_ordinals[ordinal]=true
  serials[index]=id;additions.append(id)
 var last:Variant=raw.get("catalog_last_id","")
 if not last is String:return {}
 if not last.is_empty():
  var last_serial:=-1
  for species:String in Catalog.FORMS:
   if known.has(species):last_serial=maxi(last_serial,_catalog_serial(last,species))
  if last_serial<=int(fresh.serial) or last_serial>int(raw.serial) or (serials.has(last_serial) and (serials[last_serial]!=last or not raw.fauna[last].catalog_printed)):return {}
 return {"additions":additions,"removals":removals,"known":known}

static func _valid_care(row:Variant)->bool:
 if not row is Dictionary or row.size()!=4 or not row.get("care") is Array or row.care.size()!=2 or not row.get("has_care") is bool or not row.get("has_cared") is bool or not row.get("cared") is bool:return false
 if not _number(row.care[0]) or not _number(row.care[1]):return false
 var x:=float(row.care[0]);var y:=float(row.care[1])
 # The actual handheld only advances these bounded meters by its fixed
 # actions. No portable entry may invent negative/over-full or unrelated
 # care. A treat can legitimately set care provenance without a change.
 if not [.55,.70,.85,1.].any(func(v):return absf(x-v)<.0001) or not [.66,.96,1.].any(func(v):return absf(y-v)<.0001):return false
 if not row.has_care:return not row.has_cared and not row.cared and absf(x-.55)<.0001 and absf(y-.66)<.0001
 return row.has_cared and row.cared

func _install_care_staging(game:Node,rows:Dictionary)->bool:
 if not game.get_meta(&"profile_import_staging",false):return false
 for id:String in rows:
  var b:RigidBody3D=game.foxes.get(id);var care:Dictionary=rows[id]
  if not is_instance_valid(b) or not _valid_care(care):return false
  if care.has_care:b.set_meta(&"handheld_care",Vector2(float(care.care[0]),float(care.care[1])))
  elif b.has_meta(&"handheld_care"):b.remove_meta(&"handheld_care")
  if care.has_cared:b.set_meta(&"handheld_cared_pet",care.cared)
  elif b.has_meta(&"handheld_cared_pet"):b.remove_meta(&"handheld_cared_pet")
 return true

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
 var script_contract:=NotebookProfile.capture(game.notebook,raw)
 if script_contract.is_empty():last_rejection="notebook_contract";return {}
 # Disk uses logical ids only; no process-local identity or model handle.
 raw=raw.duplicate(true);raw.player.erase("instance")
 for section:Dictionary in [raw.fauna,raw.artifacts]:
  for id:String in section:section[id].erase("instance")
 for row:Dictionary in raw.pockets.items:row.erase("instance");row.erase("model")
 raw.pockets.progress={"consumed":game.pockets.consumed,"last_consumed":game.pockets.last_consumed}
 # A zero-token save must originate from the actual deletion lifetime
 # or a validated prior logical absence, never silent missing stock.
 if game.module_bank._count(game.module_bank.REGEN_TOKEN)==0:
  var death:Dictionary=game.module_bank.profile_death_certificate()
  if death.is_empty() or not ModuleDeath.valid(raw,death):last_rejection="module_destruction_custody";return {}
  raw.profile_module_death=death
 var result:Dictionary={"contract":CONTRACT,"core":raw,"technical":game.script_recovery.snapshot(),"camera":camera}
 if not script_contract.state.is_empty():result["scripts"]=script_contract.state
 # Optional world variant; old no-cat profiles never need rewriting.
 if game.world.meadow_cat_enabled:result["authored_cat"]=true
 if game.direct_hack.discoveries.values().has(true):result["hack_discoveries"]=game.direct_hack.discoveries.duplicate(true)
 if not valid_payload(result):last_rejection="payload";return {}
 return result

func restore_staging(game:Node,payload:Dictionary)->bool:
 last_rejection=""
 # A failed load is discarded by the loader, never partially applied to
 # a live session. This first adapter is usable only on a fresh scene.
 if not game.has_meta(&"profile_import_staging") or game.get_meta(&"profile_import_staging")!=true:return _fail("not_staging")
 if not valid_payload(payload):return _fail("payload")
 var w:Node=game.world;var core:RefCounted=game.world_history.restore_core
 if w.meadow_cat_enabled!=bool(payload.get("authored_cat",false)):return _fail("authored_cat_variant")
 var fresh:Dictionary=core.capture(true)
 if fresh.is_empty():return _fail("fresh_not_quiet")
 var raw:Dictionary=payload.core.duplicate(true)
 if raw.has("body_control") and not game.get_meta(&"private_luna_control_import",false):return _fail("private_body_control_import_disabled")
 # Match authored base identities, then validate any ordinary additions
 # against the real Catalog provenance, serial and known-form contract.
 if raw.get("region")!=fresh.region:return _fail("portable_roster_or_progression")
 var stamp:Variant=raw.get("profile_stamp",StampProfile.empty_state())
 if not StampProfile.validate(stamp,raw):return _fail("portable_stamp_custody")
 var module_plan:Dictionary=game.module_bank.profile_plan(raw,fresh)
 if module_plan.is_empty():return _fail("portable_module_custody")
 game.module_bank.normalize_profile_creation(raw,module_plan)
 var catalog_plan:=_portable_additions(game,raw,fresh)
 if catalog_plan.is_empty():return _fail("portable_roster_or_progression")
 # Compare everything except the independently validated interface flags,
 # discovered forms and default care metadata of actual ordinary additions.
 var ext:Dictionary=raw.extensions.duplicate(true);var live:Dictionary=fresh.extensions.duplicate(true)
 var want_cursor:Variant=ext.get("cursor",{});ext.erase("cursor");live.erase("cursor")
 var want_frame:Variant=ext.get("game_frame",true);ext.erase("game_frame");live.erase("game_frame")
 ext.erase("catalog");live.erase("catalog")
 var pocket_plan:=PocketProfile.plan(game,raw)
 if pocket_plan.is_empty():return _fail("portable_pockets_or_recipes")
 ext.erase("alchemy");live.erase("alchemy")
 ext.erase("remote_printer");live.erase("remote_printer")
 ext.erase("lake_items");live.erase("lake_items")
 if not ext.get("tama") is Dictionary or not ext.tama.get("pets") is Dictionary or not live.get("tama") is Dictionary or not live.tama.get("pets") is Dictionary or not _keys(ext.tama.pets,raw.fauna):return _fail("portable_extension")
 var new_care_plan:Dictionary={}
 for id:String in catalog_plan.additions:
  var row:Variant=ext.tama.pets.get(id)
  if not _valid_care(row):return _fail("portable_care")
  # The strict native creation core sees only the default authored care
  # register. The separately validated historical care is installed on the
  # genuinely allocated body after structural restore, not on a surrogate.
  new_care_plan[id]=row.duplicate(true)
  var default_meters:=Vector2(.55,.66)
  raw.extensions.tama.pets[id]={"care":[default_meters.x,default_meters.y],"has_care":false,"cared":false,"has_cared":false}
  ext.tama.pets.erase(id)
 for id:String in catalog_plan.removals:
  if not live.tama.pets.get(id) is Dictionary or not core._default_care(live.tama.pets[id]):return _fail("portable_extension")
  live.tama.pets.erase(id)
 var care_plan:Dictionary={}
 for id:String in ext.tama.pets:
  var row:Variant=ext.tama.pets[id]
  if not _valid_care(row) or not live.tama.pets.has(id):return _fail("portable_care")
  care_plan[id]=row.duplicate(true);live.tama.pets[id]=row.duplicate(true)
 if not _same(ext,live) or not want_cursor is Dictionary or not want_frame is bool:return _fail("portable_extension")
 if not want_cursor.is_empty() and (not _keys(want_cursor,game.direct_hack.flags) or not want_cursor.values().all(func(v):return v is bool)):return _fail("cursor_schema")
 if not want_frame and not is_instance_valid(w.shell_host):return _fail("frame_context")
 if not game.wands.restore_profile_staging(raw):return _fail("portable_wand_custody")
 for id:String in raw.artifacts:
  if id not in Tools.IDS and (id!="wand-copy" or not game.wands.duplicate_exists):return _fail("artifact_id")
  if not raw.artifacts[id] is Dictionary:return _fail("artifact_row")
 for id:String in raw.fauna:
  if fresh.fauna.has(id):raw.fauna[id].instance=fresh.fauna[id].instance
  else:
   # Explicit absent native instance sentinel, not a stored or forged RID.
   # The strict construction path allocates a new actual body at commit.
   raw.fauna[id].instance="0"
 raw.player.instance=fresh.player.instance
 # Rebuild legitimate lazy artifact bodies by their authored type, then
 # bind only those actual native instances to the existing strict core.
 for id:String in raw.artifacts:
  var live_record:Dictionary=game.inventory.record(id)
  if live_record.is_empty():return _fail("artifact_materialization")
  var item:Dictionary=raw.artifacts[id]
  if live_record.has("legacy_wand_height") and not item.has("wand_envelope"):
   # Version-one profiles made before the thicker native support have an
   # unmarked .20 envelope. Preserve their visual pose exactly: the model
   # local origin moved down by the added half-depth, so the body centre
   # changes along its saved local up axis. No carried/hidden pose is moved.
   # This changes only the fresh staging plan; the original disk bytes,
   # logical ids, permissions and spell profiles never change here.
   var old_at:Vector3=core.read_vec(item.get("position"));var old_rotation:Vector3=core.read_vec(item.get("rotation"))
   if not old_at.is_finite() or not old_rotation.is_finite() or not item.get("carried") is bool:return _fail("legacy_wand_geometry")
   var new_height:float=live_record.collider.shape.size.y
   var delta:float=(new_height-float(live_record.legacy_wand_height))*.5
   if not item.carried:
    if old_at.x>20.:
     var floor:float=w.lake.cave.height_at(Vector2(old_at.x,old_at.z),-99.)
     if floor> -98. and old_at.y<floor-.045:return _fail("legacy_wand_below_floor")
    item.position=core.vec(old_at+(Basis.from_euler(old_rotation).y)*delta)
   var support:Vector3=core.read_vec(item.get("last_support"))
   if support.is_finite():item.last_support=core.vec(support+Vector3.UP*delta)
   item.wand_envelope=new_height
  item.instance=str(live_record.body.get_instance_id())
 if not game.wands.restore_terminal_authority_staging(raw):return _fail("wand_authority_materialization")
 if not PocketProfile.rebuild_staging(game,pocket_plan):return _fail("pocket_materialization")
 if not _install_care_staging(game,care_plan):return _fail("care_materialization")
 if not game.module_bank.prepare_profile_staging(module_plan):return _fail("portable_module_custody")
 game.catalog.known=catalog_plan.known.duplicate(true)
 game.catalog.discovery_receipts.clear()
 for id:String in game.direct_hack.flags:game.direct_hack.flags[id]=want_cursor.get(id,false)
 if is_instance_valid(w.shell_host):w.shell_host.frame_runtime.solid=want_frame
 # Existing core still performs full schema, geometry, custody, status,
 # identity, and module preflight. It is not weakened for a disk import.
 if not core.restore(raw,true):return _fail("core_"+core.last_rejection)
 if not game.module_bank.finish_profile_staging(module_plan):return _fail("generated_module_materialization")
 if not StampProfile.restore_staging(game,stamp):return _fail("stamp_restore")
 if not _install_care_staging(game,new_care_plan):return _fail("created_care_materialization")
 if not PocketProfile.finish_staging(game,pocket_plan):return _fail("pocket_progress")
 if not CloneProfile.restore_staging(game,raw.get("profile_clones",CloneProfile.empty_state())):return _fail("clone_restore")
 if raw.has("body_control"):
  if not ControlProfile.install_staged(w,raw.body_control):return _fail("body_control_materialization")
  core._apply_statuses(raw.get("temporary_statuses",{}));game.alchemy.configure_clock()
  var status_check:Dictionary=core._status_capture()
  if status_check.is_empty() or not _same(status_check.rows,raw.get("temporary_statuses",{})):return _fail("body_control_status_materialization")
  game.alchemy.puddles.set_stage_heroes([])
  if not _same(game.alchemy.puddles.snapshot(),raw.get("potion_puddles",[])):return _fail("body_control_puddle_materialization")
 if not game.script_recovery.restore(_technical_plan(payload.technical)):return _fail("technical_history")
 if not CameraProfile.restore_staging(game,payload.get("camera",CameraProfile.default_row()),raw.region):return _fail("camera_restore")
 for id:String in game.direct_hack.discoveries:game.direct_hack.discoveries[id]=payload.get("hack_discoveries",{}).get(id,false)
 if not MapleProfile.restore_staging(w,raw.get("profile_maples",MapleProfile.default_state(w))):return _fail("maple_restore")
 if not DoorProfile.restore_staging(game.door_runtime,raw.get("profile_door",DoorProfile.empty_state(raw.region))):return _fail("door_restore")
 if not PortalProfile.restore_staging(game,raw.get("profile_portals",PortalProfile.empty_state())):return _fail("portal_restore")
 if not game.alchemy.ghost.restore_profile(raw.get("profile_ghost",{})):return _fail("ghost_restore")
 if not game.alchemy.sink.restore_profile(raw.get("profile_sink",{}),core):return _fail("sink_restore")
 if not NotebookProfile.restore_staging(game.notebook,payload.get("scripts",{}),raw):return _fail("notebook_restore")
 # A disk logical destruction is not a native retained life. Clear
 # the fresh staging world’s seed-era records, not the source world.
 if not module_plan.death.is_empty():game.world_history.reset()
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
