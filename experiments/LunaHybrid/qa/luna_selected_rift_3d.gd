extends SceneTree
## Private actual local active-body and retained-wand proof.
## Group gates, active profile/rewind and final authorization remain excluded.
const Meadow=preload("res://meadow.tscn")
const Session=preload("res://shell/session_3d.tscn")
const Lake=preload("res://world/lake_stage.gd")
const Hud=preload("res://ui/meadows_slice/meadow_hud.gd")
const RiftProfile=preload("res://mechanics/rift_camera_profile_3d.gd")
const Profile=preload("res://shell/profile_checkpoint_3d.gd")
const StageBuilder=preload("res://shell/profile_stage_builder_3d.gd")
const Store=preload("res://shell/profile_store_3d.gd")
const ControlProfile=preload("res://mechanics/luna_control_profile_3d.gd")
const Motion=preload("res://mechanics/temporal_luna_motion_3d.gd")
const Registry=preload("res://mechanics/luna_control_registry_3d.gd")
var w:Node;var g:Node;var host:Node;var hz:=60;var out:=""
var failures:Array[String]=[]
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
 await process_frame
func check(ok:bool,label:String):
 if not ok:failures.append(label)
func key(code:Key,down:bool,shift:=false):
 var e:=InputEventKey.new();e.physical_keycode=code;e.keycode=code;e.pressed=down;e.shift_pressed=shift
 Input.parse_input_event(e);Input.flush_buffered_events()
func point(at:Vector3):
 var local:Vector2=w.camera.unproject_position(at)
 # The actual shell window is smaller/offset. Convert from the world
 # virtual viewport into outer root coordinates using its live frame,
 # exactly inverse to VirtualSession._creature_pointer_local.
 var outer:Vector2=local if not is_instance_valid(host) else host.game_rect().position+local*host.game_rect().size/Vector2(host.game_viewport.size)
 var e:=InputEventMouseMotion.new();e.position=outer;e.global_position=outer
 root.push_input(e,true)
func point_actor(b:CharacterBody3D):
 for offset:Vector3 in [Vector3.UP*.43,Vector3.UP*.28,Vector3.UP*.52,Vector3(.04,.34,0),Vector3(-.04,.34,0)]:
  var at:=b.position+offset;var screen:Vector2=w.camera.unproject_position(at)
  if g.cursor_ray(screen).get("collider")!=b:continue
  point(at)
  return
 check(false,"actual virtual pointer has no projected native target "+str(b.name))
func shot(id:String):
 if out.is_empty() or DisplayServer.get_name()=="headless":return
 await process_frame;await RenderingServer.frame_post_draw
 assert(root.get_texture().get_image().save_png(out.path_join(id+".png"))==OK)
func ground(p:Vector3):
 w.player.global_position=p+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
 await frames(hz/2)
func run():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 out=OS.get_environment("LUNA_SHARED_PROOF");if not out.is_empty():DirAccess.make_dir_recursive_absolute(out)
 if OS.get_environment("LUNA_PROFILE_SHELL")=="1":
  host=Session.instantiate();host.preferences_path="user://shared_luna_%d.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;await frames(hz/2)
  assert(host.set_display_mode("WINDOWED"));w=host.world;await frames(3)
 else:
  w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay
 for b in g.foxes.values():b.record.set_parameter("ai_enabled",false);b.record.set_parameter("behavior_mode","IDLE")
 check(w.lake.control_foundation==null,"shipping setup accidentally installs foundation")
 await ground(w.lake.gate_point());key(KEY_E,true);key(KEY_E,false);await frames(hz)
 if not w.lake.inside:print("FAIL actual E gate");quit(1);return
 var x:=610.
 w.player.position=Lake.ground_point(Vector2(x,Lake.shore_y(x)-35.))+Vector3.UP*.06;w.player.velocity=Vector3.ZERO
 # Real normal Lake births from the physical original water contact.
 for i in range(hz*9):
  await physics_frame
  if w.lake.clones.size()>=2:break
 if w.lake.clones.size()!=2:print("FAIL real two births ",w.lake.clones.keys());quit(1);return
 var a:CharacterBody3D=w.lake.clones["LUNA_LAKE_COPY"]
 var b:CharacterBody3D=w.lake.clones["LUNA_LAKE_COPY_2"]
 await ground(Lake.ground_point(Vector2(525,665)))
 for i in range(hz*14):
  if w.lake.births.is_empty() and a.action!="BIRTH" and b.action!="BIRTH" and a.is_on_floor() and b.is_on_floor():break
  await physics_frame
 if not w.lake.births.is_empty() or a.action=="BIRTH" or b.action=="BIRTH":print("FAIL real clone birth egress ",w.lake.births," ",a.action," ",b.action);quit(1);return
 # Only legal starting positions are fixture setup; no movement is
 # synthesized after the native control assignment.
 a.configure_control(false,"NONE");b.configure_control(false,"NONE")
 for pair in [[a,Vector2(440,650)],[b,Vector2(580,650)]]:
  var p:=Lake.ground_point(pair[1]);check(w.stage.is_walkable(p) and not w.stage.in_water(p),"dry clone start")
  pair[0].global_position=p+Vector3.UP*.1;pair[0].velocity=Vector3.ZERO;pair[0].region="DUPLICATION_LAKE"
 await ground(Lake.ground_point(Vector2(525,650)))
 if g.camera_runtime.mode!="FOLLOW":
  g.select_tool("camera");await frames(3);key(KEY_E,true);key(KEY_E,false);await frames(4);g.select_tool("wand");await frames(3)
 var original:CharacterBody3D=w.player
 var rid0:=original.get_rid();var rid1:=a.get_rid();var rid2:=b.get_rid()
 var models:=[w.girl.get_instance_id(),a.girl.get_instance_id(),b.girl.get_instance_id()]
 var frozen:=a.global_position
 key(KEY_D,true);await frames(ceili(hz*.3));key(KEY_D,false);await frames(3)
 check(a.global_position.distance_to(frozen)<.04 and not a.accepts_player_input(),"default no shared input")
 await ground(Lake.ground_point(Vector2(525,650)))
 var registry:=Registry.new()
 check(registry.setup(w),"registry actual canonical original");w.lake.control_foundation=registry
 check(registry.assign_clone(a.entity_id,false,"PLAYER") and registry.assign_clone(b.entity_id,false,"PLAYER"),"native test authorization of independent bodies")
 registry.selection_enabled=true
 var original_state:RefCounted=w.body_state_for(original);var a_state:RefCounted=w.body_state_for(a)
 original_state.health=91.;a_state.health=62.
 var physical_id:String=g.inventory.physical_id("wand");var wand:Dictionary=g.inventory.record(physical_id)
 var wand_rid:RID=wand.body.get_rid();var wand_model:int=wand.model.get_instance_id()
 # The actual old hand must not lose ownership on an airborne attempt.
 check(g.inventory.carried("wand"),"starts with actual retained wand")
 key(KEY_SPACE,true);await frames(2);key(KEY_SPACE,false)
 check(not original.is_on_floor(),"old body airborne")
 point_actor(a)
 key(KEY_E,true);key(KEY_E,false);await frames(3)
 check(w.player==original and registry.active_id=="LUNA" and g.inventory.carried("wand"),"airborne switch rejected without mutation")
 await frames(hz)
 check(original.is_on_floor(),"old body landed")
 var original_at:Vector3=original.global_position
 var selected_at:Vector3=a.global_position
 point_actor(a)
 await frames(1)
 print("actual pointer ",g.mouse_pos," pick ",registry.candidate(g.mouse_pos)," want ",a.entity_id)
 check(g.cursor_ray(g.mouse_pos).get("collider")==a and registry.candidate(g.mouse_pos)==a.entity_id,"actual routed pointer selects intended native body rather than closer clone")
 key(KEY_E,true);key(KEY_E,false);await frames(3)
 check(w.player==a and w.canonical_luna==original and registry.active_id==a.entity_id and w.girl==a.girl and w.collider==a.collider,"actual E selected body/rig/capsule")
 check(w.active_luna_state()==a_state and g.health==62. and original_state.health==91.,"selected body's actual life backing")
 check(not g.inventory.carried("wand") and wand.body.get_rid()==wand_rid and wand.model.get_instance_id()==wand_model and wand.model.get_parent()==wand.body and wand.body.visible,"actual old retained wand physically dropped no duplicated model")
 check(wand.body.position.distance_to(original_at)<1.2 and a.position.distance_to(selected_at)<.08,"old hand leaves nearby support, no position swap")
 check(g.self_hack.envelopes.all(func(row):return row.mesh.get_parent()==a.girl.rig) and g.self_hack.bounds().size.length()>20.,"self-hack actual selected skin cache")

 await frames(hz*3)
 assert(failures.is_empty(),str(failures))
 var core:RefCounted=g.world_history.restore_core
 var raw:Dictionary=core.capture(true)
 assert(not raw.is_empty(),"actual calm portable core can be captured with active copy")
 assert(raw.player.instance==str(original.get_instance_id()) and raw.player.position!=raw.profile_clones.rows[a.entity_id].position)
 assert(raw.player.health==91. and raw.body_control.active==a.entity_id and raw.body_control.rows[a.entity_id].health==62.)
 assert(raw.body_control.rows.size()==3 and raw.profile_clones.rows.size()==2)
 var motion_a:=Motion.capture(w,a);var motion_o:=Motion.capture(w,original)
 assert(not motion_a.is_empty() and not motion_o.is_empty() and motion_a.identity!=motion_o.identity)
 assert(Motion.identity(w,a)==motion_a.identity and Motion.identity(w,original)==motion_o.identity)
 assert(w.player==a and w.canonical_luna==original and w.collider==a.collider)
 var control:Dictionary=raw.body_control;var instances:Dictionary={a.entity_id:str(a.get_instance_id()),b.entity_id:str(b.get_instance_id())}
 var receipt:=ControlProfile.witness(w)
 assert(ControlProfile.verifies(control,receipt,original,instances))
 var forged:Dictionary=control.duplicate(true);forged.active="foreign"
 assert(not ControlProfile.valid(forged,raw.player,raw.profile_clones,raw.region) and not ControlProfile.verifies(forged,receipt,original,instances))
 forged=control.duplicate(true);forged.rows[a.entity_id].health=0.
 assert(not ControlProfile.valid(forged,raw.player,raw.profile_clones,raw.region))
 assert(ControlProfile.legacy(raw.player,raw.profile_clones).active=="LUNA")
 assert(w.player==a and original.get_rid()==rid0 and a.get_rid()==rid1 and b.get_rid()==rid2)

 await ground(w.lake.gate_point())
 key(KEY_E,true);key(KEY_E,false);await frames(hz*2)
 assert(not w.lake.inside and w.player==a and original.global_position.x>20.)
 var rift:Node=g.rift_camera
 g.select_tool("camera");await frames(3)
 await ground(rift.origin+Vector3(.4,0,.4))
 assert(w.player.global_position.distance_to(rift.origin)<g.inventory.REACH)
 var camera_item:Dictionary=g.inventory.records.camera
 var camera_rid:RID=camera_item.body.get_rid();var camera_model:int=camera_item.model.get_instance_id()
 var history:Node=g.world_history;history.reset();await frames(hz*3)
 var before:=ready(history,a.entity_id,false);assert(not before.is_empty())
 await dip_camera()
 assert(rift.infections==1 and camera_item.body.get_rid()==camera_rid and camera_item.model.get_instance_id()==camera_model and camera_item.model.get_parent()==a.girl.rig)
 for j in hz*7:
  await frames(1)
  if rift.actions>0 and g.camera_runtime.mode=="LOCKED":break
 assert(rift.actions>0 and g.camera_runtime.mode=="LOCKED" and rift.owns_lock())
 await shot("01-actual-selected-copy-camera-infected")
 var locked:Dictionary={}
 for j in hz*6:
  locked=ready(history,a.entity_id,true)
  if not locked.is_empty():break
  await frames(1)
 assert(not locked.is_empty(),"no independent actual selected-body rift checkpoint")
 # Actual held-camera rift and selected body identity are independently
 # witnessed, staged into fresh native objects and restored together.
 var builder:=StageBuilder.new();root.add_child(builder);var store:=Store.new()
 var path:="user://luna_hybrid_profile_qa_selected_rift_%s.json"%hz
 for suffix in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 var staged:Dictionary={}
 builder.staging_restored.connect(func():
  var sw:Node=builder.staging_world;var sg:Node=builder.staging_game
  staged["control"]=ControlProfile.capture(sw);staged["rift"]=sg.rift_camera.snapshot()
  staged["active"]=sw.player==sw.lake.clones[a.entity_id] and sw.player!=sw.canonical_luna
  staged["rid"]=sw.player.get_rid();staged["camera_rid"]=sg.inventory.records.camera.body.get_rid()
  staged["camera_model"]=sg.inventory.records.camera.model.get_instance_id()
  staged["parent"]=sg.inventory.records.camera.model.get_parent()==sw.player.girl.rig
 )
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var disk:Dictionary=store.read(Profile.valid_payload,path)
 assert(not disk.is_empty() and disk.core.has("rift_camera") and staged.active and staged.parent and staged.rid!=rid1 and staged.camera_rid!=camera_rid and staged.camera_model!=camera_model)
 assert(RiftProfile.same(staged.rift,disk.core.rift_camera) and ControlProfile._fingerprint(staged.control)==ControlProfile._fingerprint(disk.core.body_control))
 assert(w.player==a and a.get_rid()==rid1 and original.get_rid()==rid0 and camera_item.body.get_rid()==camera_rid and camera_item.model.get_instance_id()==camera_model)
 # An exact prior active-copy+infected camera restore retains both native
 # identities and the camera lock, before an earlier immutable clean row.
 assert(history.restore_checkpoint(locked),history.last_restore_rejection)
 assert(w.player==a and w.canonical_luna==original and RiftProfile.same(rift.snapshot(),locked.state.core.rift_camera))
 assert(camera_item.body.get_rid()==camera_rid and camera_item.model.get_instance_id()==camera_model and camera_item.model.get_parent()==a.girl.rig)
 await shot("02-actual-selected-copy-camera-rewind-locked")
 await frames(6)
 before.branch=history.branch
 assert(history.restore_checkpoint(before),history.last_restore_rejection)
 assert(rift.state.is_empty() and g.camera_runtime.mode=="FOLLOW" and w.player==a and a.get_rid()==rid1 and original.get_rid()==rid0)
 assert(camera_item.body.get_rid()==camera_rid and camera_item.model.get_instance_id()==camera_model)
 await shot("03-actual-selected-copy-camera-rewind-clean")
 for suffix in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 print("PASS private active clone actual camera rift physical dip, same native held model, both portable witnesses, immutable locked/clean rewind")
 quit(0)
func ready(history:Node,id:String,infected:bool)->Dictionary:
 for i in range(history._records.size()-1,-1,-1):
  var row:Dictionary=history._records[i]
  var state:Variant=JSON.parse_string(row.encoded.get_string_from_utf8())
  if not state is Dictionary or not state.get("core_restore_ready",false) or state.core.get("body_control",{}).get("active","")!=id or state.core.has("rift_camera")!=infected:continue
  if infected and state.core.rift_camera.camera.mode!="LOCKED":continue
  return {"stamp":row.stamp,"branch":history.branch,"state":state}
 return {}
func outer(p:Vector2)->Vector2:
 return p if not is_instance_valid(host) else host.game_rect().position+p*host.game_rect().size/Vector2(host.game_viewport.size)
func mouse_move(p:Vector2,held:=false):
 var e:=InputEventMouseMotion.new();e.position=outer(p);e.global_position=e.position;e.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0;root.push_input(e,true)
func mouse_button(p:Vector2,down:bool):
 var e:=InputEventMouseButton.new();e.position=outer(p);e.global_position=e.position;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;root.push_input(e,true)
func click(p:Vector2):
 mouse_move(p);mouse_button(p,true);mouse_button(p,false)
func dip_camera():
 var ui:Node=g.hud
 key(KEY_TAB,true);key(KEY_TAB,false);await frames(2);assert(ui.hud.wheel_open)
 click(ui.hud.screen(ui.hud.wheel_center()));await frames(2);assert(ui.hud.catalog_open)
 var idx:int=ui.hud.catalog_tools().find("camera");assert(idx>=0)
 var size:Vector2=w.get_viewport().get_visible_rect().size
 var from:Vector2=size*.5+(ui.hud.catalog_tile(idx).get_center()-Hud.DESIGN*.5)*ui.hud.vitals_scale(size)
 var to:Vector2=w.camera.unproject_position(g.rift_camera.origin+Vector3.UP*.68)
 mouse_move(from);mouse_button(from,true);mouse_move(to,true);await frames(3)
 assert(not g.rift_camera.lease.is_empty() and g.rift_camera._contact() and g.rift_camera.lease.body==g.inventory.records.camera.body)
 assert(g.world_history.restore_core.capture(true).is_empty())
 mouse_button(to,false);await frames(3)
 assert(g.rift_camera.lease.is_empty() and g.inventory.carried("camera"))
 for j in 2:
  if ui.hud.catalog_open or ui.hud.wheel_open:key(KEY_ESCAPE,true);key(KEY_ESCAPE,false);await frames(4)
 assert(not ui.hud.catalog_open and not ui.hud.wheel_open)
