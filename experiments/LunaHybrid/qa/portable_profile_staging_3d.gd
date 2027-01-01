extends "res://qa/direct_hack_3d.gd"
const Session=preload("res://shell/session_3d.tscn")
const StageBuilder=preload("res://shell/profile_stage_builder_3d.gd")
const Store=preload("res://shell/profile_store_3d.gd")
const Profile=preload("res://shell/profile_checkpoint_3d.gd")
var shell:bool=false
var host:Node
var staged_pos:=Vector3.INF
var saw_isolated:=false
var no_staging_walk:=false
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_PROFILE_STAGING_PROOF")
 shell=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 if shell:
  host=Session.instantiate();host.preferences_path="user://luna_hybrid_profile_qa_stage_%s.cfg"%hz
  DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
  root.add_child(host);current_scene=host;await frames(hz/2);w=host.world
 else:
  w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;ui=g.hud;p=g.pockets
 w.player.position=Stage.ground_point(Vector2(640.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
 var i:=0
 for b:RigidBody3D in g.foxes.values():b.record.set_parameter("ai_enabled",false);b.capture()
 for b:RigidBody3D in g.foxes.values():
  await move_fox(b,w.player.global_position+Vector3(cos(i*TAU/3.),0,sin(i*TAU/3.))*1.25)
  i+=1
 if shell:g.direct_hack.flags.WINDOW_LIMIT=false;g.direct_hack.flags.HACK_VIA_CURSOR=true;host.frame_runtime.solid=false
 g.health=88.
 assert(g.world_clock.set_pace_scale(4.))
 await frames(hz)
 var source_ticks:int=Engine.physics_ticks_per_second
 var source_steps:int=Engine.max_physics_steps_per_frame
 assert(source_ticks>=120)
 var source_rid:RID=w.player.get_rid();var source_world:World3D=w.get_world_3d()
 var source_pos:Vector3=w.player.global_position;var source_time:float=g.world_clock.world_seconds
 var path:="user://luna_hybrid_profile_qa_stage_%s_%s.json"%["shell" if shell else "world",hz]
 for suffix in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 var builder:=StageBuilder.new();root.add_child(builder)
 var store:=Store.new()
 await screenshot("01-live-before-save")
 builder.staging_started.connect(func():
  saw_isolated=builder.staging_world.get_world_3d()!=source_world and builder.staging_game!=g and builder.staging_world.profile_staging
  staged_pos=builder.staging_world.player.global_position
  # The source player continues to receive real movement, staging doesn't.
  Input.action_press("walk_right")
 ,CONNECT_ONE_SHOT)
 builder.staging_validated.connect(func():
  var current:Vector3=builder.staging_world.player.global_position
  no_staging_walk=Vector2(current.x-staged_pos.x,current.z-staged_pos.z).length()<.025
 ,CONNECT_ONE_SHOT)
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 Input.action_release("walk_right")
 assert(saw_isolated and no_staging_walk and not builder.busy and not is_instance_valid(builder.sandbox) and not paused)
 assert(w.get_world_3d()==source_world and w.player.get_rid()==source_rid and w.player.global_position.distance_to(source_pos)>.01 and g.world_clock.world_seconds>source_time)
 assert(Engine.physics_ticks_per_second==source_ticks and Engine.max_physics_steps_per_frame==source_steps,str([source_ticks,Engine.physics_ticks_per_second,source_steps,Engine.max_physics_steps_per_frame]))
 await screenshot("02-live-after-save")
 var payload:Dictionary=store.read(Profile.valid_payload,path)
 assert(not payload.is_empty() and payload.core.player.health==88. and absf(float(payload.core.clock.rate)-4.)<.01)
 assert(g.world_history.restore_core.read_vec(payload.core.player.position).distance_to(source_pos)<.01)
 # No input leaked into the staged player's save, no live world was replaced.
 if shell:assert(payload.core.extensions.game_frame==false and payload.core.extensions.cursor.WINDOW_LIMIT==false)
 # Commit another real staged verification, preserving the previous primary.
 g.health=71.;await frames(hz/2)
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var newer:Dictionary=store.read(Profile.valid_payload,path)
 assert(newer.core.player.health==71.)
 # Syntactically valid file and valid checksum are insufficient: stage an
 # impossible logical roster primary, discard it, and actually validate the backup.
 newer.core.fauna["UNKNOWN"]=newer.core.fauna.MEADOWS_FOX.duplicate(true)
 var envelope:Dictionary={"kind":Store.KIND,"format":Store.FORMAT,"payload":newer,"sha256":Store._canonical(newer).sha256_text()}
 var f:=FileAccess.open(path,FileAccess.WRITE);assert(f!=null);f.store_string(JSON.stringify(envelope,"",true,true));f.close()
 var restored:Dictionary=await builder.validate_disk(g,store,path)
 assert(store.recovered_backup and Store._canonical(restored)==Store._canonical(payload))
 assert(g.health==71. and w.player.get_rid()==source_rid and w.get_world_3d()==source_world and not paused)
 assert(Engine.physics_ticks_per_second==source_ticks and Engine.max_physics_steps_per_frame==source_steps)
 await screenshot("03-live-after-fallback")
 for suffix in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 print("PASS isolated real staging verification while live input and 4x clock keep running, no global solver ownership leak ",hz," shell=",shell)
 builder.queue_free();quit()
