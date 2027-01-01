extends Node
## A genuinely independent dry-run 3D scene, never the active world.
## It receives no user input, applies no global solver frequency updates and
## cannot write display preferences or suspend the active game. Its only
## current public work is to verify disk writes; promotion/close awaits
## complete profile coverage. Unsupported data simply refuses and disposes.
const Meadow=preload("res://meadow.tscn")
const Session=preload("res://shell/session_3d.tscn")
const Profile=preload("res://shell/profile_checkpoint_3d.gd")
const Store=preload("res://shell/profile_store_3d.gd")
var busy:=false
var last_rejection:=""
var sandbox:SubViewport
var staging_world:Node3D
var staging_game:Node
signal staging_started
signal staging_validated

func _fail(reason:String)->bool:
 last_rejection=reason;_dispose();busy=false;return false

func _dispose():
 # Remove from the tree synchronously before freeing. Never remove the
 # source world, never restore its solver settings from another owner.
 if is_instance_valid(sandbox):
  if sandbox.get_parent()==self:remove_child(sandbox)
  sandbox.queue_free()
 sandbox=null;staging_world=null;staging_game=null

func _construct(source:Node)->bool:
 if not is_instance_valid(source) or not is_instance_valid(source.world) or source.world.profile_staging:return false
 sandbox=SubViewport.new();sandbox.name="IsolatedProfileStaging"
 sandbox.size=Vector2i(1280,720);sandbox.world_3d=World3D.new();sandbox.world_2d=World2D.new()
 sandbox.render_target_update_mode=SubViewport.UPDATE_DISABLED
 sandbox.physics_object_picking=false
 sandbox.gui_disable_input=true
 add_child(sandbox)
 if is_instance_valid(source.world.shell_host):
  var session:Control=Session.instantiate();session.profile_staging=true
  sandbox.add_child(session);staging_world=session.world
 else:
  staging_world=Meadow.instantiate();staging_world.profile_staging=true
  sandbox.add_child(staging_world)
 staging_game=staging_world.gameplay
 if not is_instance_valid(staging_game) or staging_game==source:return false
 if staging_world.get_world_3d()==source.world.get_world_3d():return false
 staging_game.set_meta(&"profile_import_staging",true)
 return true

func _try_validate(source:Node,payload:Dictionary)->bool:
 last_rejection=""
 var profile:=Profile.new()
 if not _construct(source):last_rejection="staging_construction";_dispose();return false
 staging_started.emit()
 # Actual mechanics establish support in the new physics space, never
 # teleport or fake ground contact. The live world keeps its own inputs.
 var ready:=false
 for i in 180:
  await get_tree().physics_frame
  await get_tree().process_frame
  if not is_instance_valid(source) or get_tree().paused or not is_instance_valid(staging_game):
   last_rejection="staging_interrupted";_dispose();return false
  if i<2:continue
  var core:RefCounted=staging_game.world_history.restore_core
  var fresh:Dictionary=core.capture()
  if not fresh.is_empty() and not core._validate(fresh).is_empty():ready=true;break
 if not ready:last_rejection="staging_ground";_dispose();return false
 staging_validated.emit()
 var ok:bool=profile.restore_staging(staging_game,payload)
 last_rejection=profile.last_rejection
 _dispose()
 return ok

func validate_and_save(source:Node,store:RefCounted,path:=Store.PATH)->bool:
 if busy or not is_inside_tree() or get_tree().paused:return false
 busy=true;last_rejection=""
 var profile:=Profile.new()
 var payload:Dictionary=profile.capture(source) if is_instance_valid(source) and not source.world.profile_staging else {}
 if payload.is_empty():return _fail("capture_"+profile.last_rejection)
 if not await _try_validate(source,payload):return _fail(last_rejection)
 store.confirm_verified(payload)
 if not store.write(payload,Profile.valid_payload,path):return _fail(store.last_error)
 busy=false
 return true

# Check both disk candidates against an actual staging world, not just
# a syntactically valid JSON/checksum. Return the verified portable data
# without touching/promoting a live scene. Never rotate a rejected primary.
func validate_disk(source:Node,store:RefCounted,path:=Store.PATH)->Dictionary:
 if busy or not is_inside_tree() or get_tree().paused or not is_instance_valid(source):return {}
 busy=true;last_rejection=""
 var candidates:Array=store.candidates(Profile.valid_payload,path)
 if candidates.is_empty():_fail(store.last_error);return {}
 for row:Dictionary in candidates:
  if await _try_validate(source,row.payload):
   store.confirm_verified(row.payload);store.recovered_backup=row.backup
   busy=false;return row.payload
  if last_rejection=="staging_interrupted":break
 _fail(last_rejection)
 return {}

func _exit_tree():_dispose();busy=false
