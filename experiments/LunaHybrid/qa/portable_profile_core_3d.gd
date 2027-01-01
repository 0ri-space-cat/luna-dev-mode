extends "res://qa/direct_hack_3d.gd"
const Store=preload("res://shell/profile_store_3d.gd")
const Profile=preload("res://shell/profile_checkpoint_3d.gd")
const Session=preload("res://shell/session_3d.tscn")
var host:Control
var shell_mode:bool=false
func fresh_scene():
 if shell_mode:
  host=Session.instantiate();host.preferences_path="user://luna_hybrid_profile_qa_shell_%s.cfg"%hz
  DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
  root.add_child(host);current_scene=host;await frames(hz/2);w=host.world
 else:
  w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;ui=g.hud;p=g.pockets
 w.player.position=Stage.ground_point(Vector2(640.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
 var i:=0
 for b:RigidBody3D in g.foxes.values():
  b.record.set_parameter("ai_enabled",false);b.capture()
 for b:RigidBody3D in g.foxes.values():
  await move_fox(b,w.player.global_position+Vector3(cos(i*TAU/3.),0,sin(i*TAU/3.))*1.25)
  i+=1
 await frames(hz)
func remove_scene():
 if shell_mode:host.queue_free()
 else:w.queue_free()
 current_scene=null;await frames(3)
func remote_drop():
 g.select_tool("remote");await frames(3)
 var pos:=Vector2.INF
 for radius:float in [.7,1.,1.3,1.6]:
  for j in 16:
   var ground:Vector3=w.player.position+Vector3(cos(j*TAU/16.),0.,sin(j*TAU/16.))*radius
   ground.y=w.stage.height_at(Vector2(ground.x,ground.z),-4.)
   var candidate:Vector2=w.camera.unproject_position(ground)
   if g.inventory._surface("remote",candidate).is_finite():pos=candidate;break
  if pos.is_finite():break
 assert(pos.is_finite())
 tap(KEY_TAB);await frames(1)
 assert(ui.hud.wheel_open)
 var slot:int=ui.hud.favorites.find("remote");assert(slot>=0)
 var hub:Vector2=ui.hud.wheel_center()
 var start:Vector2=ui.hud.screen(hub)+(ui.hud.wheel_slot(hub,slot)-hub)*ui.hud.vitals_scale(root.size)
 motion(start);button(start,true);motion(pos,true);await frames(1)
 assert(g.inventory.dragging_id=="remote")
 button(pos,false);await frames(3)
 assert(not g.inventory.physical_carried("remote"),g.inventory.last_rejection)
 g.select_tool("wand");await frames(hz)
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 var path:="user://luna_hybrid_profile_qa_%s_%s.json"%["shell" if shell_mode else "world",hz]
 var phase:=OS.get_environment("LUNA_PROFILE_PHASE")
 var store:=Store.new();var profile:=Profile.new()
 if phase=="reader":
  var disk:Dictionary=store.read(Profile.valid_payload,path)
  assert(not disk.is_empty() and not store.recovered_backup and disk.core.player.health==128.)
  await fresh_scene()
  g.set_meta(&"profile_import_staging",true)
  assert(profile.restore_staging(g,disk),profile.last_rejection)
  assert(g.health==128. and g.max_health==150. and g.foxes.MEADOWS_FOX.hp==87 and g.direct_hack.flags.HACK_VIA_CURSOR and not g.inventory.records.remote.carried)
  assert(g.script_recovery.serial==1 and g.script_recovery.history.back().source=="SUPERNOVA")
  if shell_mode:assert(not g.direct_hack.flags.WINDOW_LIMIT and not host.frame_runtime.solid)
  for suffix in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
  print("PASS independent Godot process reads authored portable profile, actual native world state and incident identity ",hz)
  quit();return
 for suffix in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 await fresh_scene()
 var b:RigidBody3D=g.foxes["MEADOWS_FOX"];var old_id:int=b.get_instance_id();var old_rid:RID=b.get_rid()
 # Physical state changes from actual actor/artifact systems.
 g.max_health=150.;g.health=128.;g.hud.hud.zoom_steps=2
 b.damage(13);assert(b.apply_changes({"mass":2.,"speed":.8,"size":.85}))
 b.begin_recolor(Color("#72cc9a"),.43)
 await frames(hz*2)
 await remote_drop()
 g.direct_hack.flags.HACK_VIA_CURSOR=true
 g.direct_hack.discoveries.cursor=true;g.direct_hack.discoveries.interface=true;g.direct_hack.discoveries.self=true;g.direct_hack.discoveries.wand_slot=true
 if shell_mode:
  g.direct_hack.flags.WINDOW_LIMIT=false
  host.frame_runtime.solid=false
 # Real pressure incident persists on disk, unlike an in-world rewind.
 assert(g.script_recovery.reserve_supernova() and g.script_recovery.reserve_batch(224,2))
 assert(not g.script_recovery.reserve_supernova())
 await process_frame;assert(paused and g.script_recovery.active and profile.capture(g).is_empty())
 await create_timer(g.script_recovery.remaining+.15,true).timeout
 await frames(3);assert(not paused and g.script_recovery.serial==1)
 assert(g.script_recovery.reserve_supernova())
 var payload:Dictionary=profile.capture(g)
 assert(not payload.is_empty(),str([profile.last_rejection,g.world_history.restore_core._quiet()]))
 assert(payload.hack_discoveries.cursor and payload.hack_discoveries.interface and payload.hack_discoveries.self and payload.hack_discoveries.wand_slot)
 var forged:Dictionary=payload.duplicate(true);forged.hack_discoveries.fake=true;assert(not Profile.valid_payload(forged))
 assert(payload.core.player.health==128. and payload.core.fauna.MEADOWS_FOX.hp==87 and not payload.core.artifacts.remote.carried)
 assert(not payload.core.player.has("instance") and not payload.core.fauna.MEADOWS_FOX.has("instance") and not payload.core.artifacts.remote.has("instance") and payload.core.pockets.items.all(func(row):return not row.has("instance") and not row.has("model")))
 assert(not store.write(payload,Profile.valid_payload,path) and store.last_error=="profile_not_staged")
 # Capture both live payloads, then independently stage and verify each before
 # authorizing disk replacement. A corrupted primary must retain the former.
 g.health=110.
 var newer:Dictionary=profile.capture(g);assert(not newer.is_empty())
 await remove_scene();await fresh_scene()
 g.set_meta(&"profile_import_staging",true)
 assert(profile.verify_and_write(g,payload,store,path),profile.last_rejection)
 if phase=="writer":
  print("PASS independent Godot process writes actual validated portable checkpoint ",hz)
  quit();return
 var loaded:Dictionary=store.read(Profile.valid_payload,path)
 assert(not loaded.is_empty() and not store.recovered_backup and Store._canonical(payload)==Store._canonical(loaded))
 await remove_scene();await fresh_scene()
 g.set_meta(&"profile_import_staging",true)
 assert(profile.verify_and_write(g,newer,store,path),profile.last_rejection)
 var file:=FileAccess.open(path,FileAccess.WRITE);assert(file!=null);file.store_string("{corrupted");file.close()
 var backup:Dictionary=store.read(Profile.valid_payload,path)
 assert(store.recovered_backup and Store._canonical(backup)==Store._canonical(payload))
 assert(not store.write(payload,Profile.valid_payload,"user://luna_meadows_prototype.json"))
 # Fresh real scene: new native instances and RIDs, original logical IDs.
 await remove_scene();await fresh_scene()
 assert(g.foxes.MEADOWS_FOX.get_instance_id()!=old_id and g.foxes.MEADOWS_FOX.get_rid()!=old_rid)
 assert(not profile.restore_staging(g,backup) and profile.last_rejection=="not_staging")
 g.set_meta(&"profile_import_staging",true)
 assert(profile.restore_staging(g,backup),str([profile.last_rejection,g.world_history.restore_core.last_rejection]))
 assert(g.direct_hack.discoveries==backup.hack_discoveries and not g.direct_hack.flags.get("DRAG_ENTITIES",false) and not g.direct_hack.flags.get("DRAG_PLAYER",false))
 var new_fox:RigidBody3D=g.foxes.MEADOWS_FOX
 assert(new_fox.entity_id=="MEADOWS_FOX" and new_fox.hp==87 and absf(new_fox.mass-2.)<.01 and is_equal_approx(new_fox.remote_hue,.43) and new_fox.paint_color.to_html()==payload.core.fauna.MEADOWS_FOX.color)
 assert(g.health==128. and g.max_health==150. and g.hud.hud.zoom_steps==2 and g.direct_hack.flags.HACK_VIA_CURSOR and g.active_tool=="wand")
 if shell_mode:assert(not g.direct_hack.flags.WINDOW_LIMIT and not host.frame_runtime.solid)

 var tool:RigidBody3D=g.inventory.records.remote.body
 assert(not g.inventory.records.remote.carried and tool.visible and tool.collision_layer==4 and not tool.freeze)
 assert(tool.global_position.distance_to(g.world_history.restore_core.read_vec(payload.core.artifacts.remote.position))<.003)
 assert(is_equal_approx(g.script_recovery.reserved_work,float(payload.technical.reserved_work)) and g.script_recovery.serial==1 and g.script_recovery.history.back().source=="SUPERNOVA")
 # Bad logical roster is refused before arbitrary native construction and
 # never installed into a running scene.
 var bad:Dictionary=backup.duplicate(true);bad.core.fauna["UNKNOWN"]=bad.core.fauna.MEADOWS_FOX
 assert(not profile.restore_staging(g,bad) and profile.last_rejection=="not_staging")
 # Invalid-but-envelope-shaped data never rotates the good backup; a fresh
 # staged scene is discarded rather than partially restoring the live actor.
 await remove_scene();await fresh_scene()
 g.set_meta(&"profile_import_staging",true)
 assert(not profile.verify_and_write(g,bad,store,path) and profile.last_rejection=="portable_roster_or_progression")
 var preserved:=store.read(Profile.valid_payload,path);assert(store.recovered_backup and Store._canonical(backup)==Store._canonical(preserved))
 for suffix in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 print("PASS real portable quiet-core disk checkpoint, atomic backup recovery, fresh scene logical identities/rebound current native RIDs, actual fauna/health/pigment/tool custody/flags/technical budget ",hz)
 quit()
