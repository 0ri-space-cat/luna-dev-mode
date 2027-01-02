extends SceneTree
## Private actual local active-body and retained-wand proof.
## Group gates, active profile/rewind and final authorization remain excluded.
const Meadow=preload("res://meadow.tscn")
const Session=preload("res://shell/session_3d.tscn")
const Lake=preload("res://world/lake_stage.gd")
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
 check(registry.assign_clone(a.entity_id,false,"NONE") and registry.assign_clone(b.entity_id,false,"NONE"),"native test authorization of independent bodies")
 registry.selection_enabled=true
 var original_state:RefCounted=w.body_state_for(original);var a_state:RefCounted=w.body_state_for(a)
 original_state.health=91.;a_state.health=62.
 var physical_id:String=g.inventory.physical_id("wand");var wand:Dictionary=g.inventory.record(physical_id)
 var wand_rid:RID=wand.body.get_rid();var wand_model:int=wand.model.get_instance_id()

 original_state.health=40.;a_state.health=62.
 # Actual lab E, rune clicks, brew, carried dose and E drinking on the
 # canonical body. All status visuals belong to that native rig.
 var id:String=await brew_real(["Eterna"]);await drink_real(id)
 id=await brew_real(["Pyro"]);await drink_real(id)
 id=await brew_real(["Tempo"]);await drink_real(id)
 var alchemy:Node=g.alchemy
 var old_factor:float=alchemy.local_scale(original)
 assert(old_factor in [alchemy.LOCAL_SLOW,alchemy.LOCAL_FAST] and original.has_meta("alchemy_burn_active"))
 assert(alchemy.burn_visual_for(original,false).get_parent()==original and w.player==original)
 assert(alchemy.state[original.get_instance_id()].regen>0.)
 assert(registry.assign_clone(a.entity_id,false,"PLAYER") and registry.assign_clone(b.entity_id,false,"PLAYER"))
 g.select_tool("wand");await frames(3);assert(g.inventory.carried("wand"))
 point_actor(a);await frames(1);key(KEY_E,true);key(KEY_E,false);await frames(3)
 assert(w.player==a and original.get_rid()==rid0 and a.get_rid()==rid1 and g.health==62.)
 assert(is_equal_approx(g.world_clock.luna_scale(),1.) and is_equal_approx(alchemy.local_scale(original),old_factor))
 assert(original.has_meta("alchemy_burn_active") and not a.has_meta("alchemy_burn_active") and alchemy.burn_visual_for(original,false).get_parent()==original)
 var old:float=original_state.health;var original_left:float=alchemy.state[original.get_instance_id()].burn_remaining;var original_regen:float=alchemy.state[original.get_instance_id()].regen
 await frames(hz)
 var new_burn:float=alchemy.state[original.get_instance_id()].burn_remaining;var new_regen:float=alchemy.state[original.get_instance_id()].regen
 assert(new_burn<original_left and new_regen<original_regen and a_state.health==62.)
 assert(original_state.health==old+ceili(original_regen)-ceili(new_regen)-2*(ceili(original_left-.00001)-ceili(new_burn-.00001)))
 # A second real dose affects just the actual selected clone.
 id=await brew_real(["Eterna"]);await drink_real(id)
 assert(a_state.health>62. and alchemy.state[a.get_instance_id()].regen>0. and alchemy.state[original.get_instance_id()].regen>0.)
 g.select_tool("wand");await frames(hz);await shot("01-actual-hero-local-burn-and-heal")
 var core:RefCounted=g.world_history.restore_core
 var raw:Dictionary=core.capture(true)
 assert(not raw.is_empty() and raw.temporary_statuses.has("@LUNA") and raw.temporary_statuses.has("@"+a.entity_id))
 assert(raw.temporary_statuses["@LUNA"].has("burn") and raw.temporary_statuses["@LUNA"].has("tempo") and not raw.temporary_statuses["@"+a.entity_id].has("burn"))
 var history:Node=g.world_history
 var chosen:Dictionary={}
 for j in hz*4:
  chosen=ready_status(history,a.entity_id)
  if not chosen.is_empty():break
  await frames(1)
 assert(not chosen.is_empty(),"no real body-local immutable snapshot")
 var builder:=StageBuilder.new();root.add_child(builder);var store:=Store.new()
 var path:="user://luna_hybrid_profile_qa_hero_status_%d.json"%hz
 for suffix in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 var staged:Dictionary={}
 builder.staging_restored.connect(func():
  var sw:Node=builder.staging_world;var sg:Node=builder.staging_game;var sc:RefCounted=sg.world_history.restore_core
  staged["status"]=sc._status_capture().rows
  staged["old_rid"]=sw.canonical_luna.get_rid();staged["active_rid"]=sw.player.get_rid()
  staged["active"]=sw.lake.clones[a.entity_id]==sw.player
  staged["smoke"]=sg.alchemy.burn_visual_for(sw.canonical_luna,false).get_parent()==sw.canonical_luna
  staged["no_transfer"]=sw.canonical_luna.has_meta("alchemy_burn_active") and not sw.player.has_meta("alchemy_burn_active")
 )
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var saved:Dictionary=store.read(Profile.valid_payload,path)
 assert(not saved.is_empty() and staged.active and staged.smoke and staged.no_transfer and staged.old_rid!=rid0 and staged.active_rid!=rid1)
 assert(core._canon(staged.status)==core._canon(saved.core.temporary_statuses))
 # Home restores original control, not the clone's health or its lease.
 key(KEY_HOME,true);key(KEY_HOME,false);await frames(3)
 assert(w.player==original and w.canonical_luna.get_rid()==rid0 and is_equal_approx(g.world_clock.luna_scale(),alchemy.local_scale(original)))
 assert(history.restore_checkpoint(chosen),history.last_restore_rejection)
 assert(w.player==a and w.canonical_luna==original and a.get_rid()==rid1 and original.get_rid()==rid0)
 assert(core._canon(core._status_capture().rows)==core._canon(chosen.state.core.temporary_statuses))
 assert(g.health==chosen.state.core.body_control.rows[a.entity_id].health and original_state.health==chosen.state.core.player.health)
 assert(original.has_meta("alchemy_burn_active") and not a.has_meta("alchemy_burn_active") and alchemy.burn_visual_for(original,false).get_parent()==original)
 await shot("02-actual-body-status-rewind")
 await frames(hz)
 assert(alchemy.state[original.get_instance_id()].regen<chosen.state.core.temporary_statuses["@LUNA"].regen and alchemy.state[a.get_instance_id()].regen<chosen.state.core.temporary_statuses["@"+a.entity_id].regen)
 for suffix in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 print("PASS private real brewed original/selected hero Eterna, Pyro, Tempo exact body-local tick, native burn attached original, portable and immutable distinct leases")
 quit(0)
func ready_status(history:Node,id:String)->Dictionary:
 for i in range(history._records.size()-1,-1,-1):
  var row:Dictionary=history._records[i]
  var state:Variant=JSON.parse_string(row.encoded.get_string_from_utf8())
  if not state is Dictionary or not state.get("core_restore_ready",false) or state.core.get("body_control",{}).get("active","")!=id:continue
  var rows:Dictionary=state.core.get("temporary_statuses",{})
  if rows.has("@LUNA") and rows["@LUNA"].has("burn") and rows.has("@"+id):return {"stamp":row.stamp,"branch":history.branch,"state":state}
 return {}
func outer(p:Vector2)->Vector2:
 return p if not is_instance_valid(host) else host.game_rect().position+p*host.game_rect().size/Vector2(host.game_viewport.size)
func click(p:Vector2):
 var position:=outer(p)
 var motion:=InputEventMouseMotion.new();motion.position=position;motion.global_position=position;root.push_input(motion,true)
 for down in [true,false]:
  var event:=InputEventMouseButton.new();event.button_index=MOUSE_BUTTON_LEFT;event.position=position;event.global_position=position;event.pressed=down;root.push_input(event,true)
func brew_real(ids:Array[String])->String:
 var alchemy:Node=g.alchemy;var pockets:Node=g.pockets
 g.select_tool("mia-lab");await frames(2);key(KEY_E,true);key(KEY_E,false);await process_frame
 assert(alchemy.active() and paused and alchemy.panel._runes.size()==15)
 for id:String in ids:
  var rune:Node
  for candidate:Node in alchemy.panel._runes:
   if candidate.rune_id==id:rune=candidate;break
  assert(is_instance_valid(rune));click(rune.get_global_rect().get_center());await process_frame
 assert(not alchemy.panel._brew.disabled and alchemy.panel._picks==ids)
 var old:int=pockets.records.size();click(alchemy.panel._brew.get_global_rect().get_center());await process_frame
 assert(alchemy.panel._mixing);await create_timer(.76,true).timeout;await process_frame
 assert(not alchemy.active() and not paused and pockets.records.size()==old+1 and pockets.selected())
 return pockets.active_id()
func drink_real(id:String):
 assert(g.pockets.active_id()==id);key(KEY_E,true);key(KEY_E,false);await frames(ceili(hz*.65))
 assert(not g.pockets.owns(id) and g.pockets.last_consumed==id)
