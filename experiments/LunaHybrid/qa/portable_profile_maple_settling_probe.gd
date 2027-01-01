extends "res://qa/authored_maples_3d.gd"
var active_witness:Dictionary={}
func _active_witness():
 var sg:Node=builder.staging_game;var t:Node3D=sg.world.maples.MEADOWS_MAPLE_ROUND
 active_witness={"rid":t.get_rid(),"model":t.model.get_instance_id(),"skin":t.model.skin!=null,"phase":t.gait.phase,"blend":t.gait.blend,"direction":t.gait.direction,"speed":t.gait_speed,"age":t.alive_time,"heading":t.heading,"anchor":t.anchor,"position":t.global_position,"velocity":t.velocity,"clock":t.gait.living_face.clock,"gaze":t.gait.living_face.gaze,"blink":t.gait.living_face.blink,"lift":t.gait.lift,"feet":t.gait.feet.duplicate(),"alive":t.alive,"isolated":sg.world.get_world_3d()!=w.get_world_3d()}
func near_tree(b:Node3D):
 var lead:float=b.heading*.45 if b.alive else 0.
 w.player.position=b.global_position+Vector3(lead,.10,.68);w.player.velocity=Vector3.ZERO;g.click_goal=Vector3.INF
 await frames(hz/4);face(b.global_position-w.player.global_position);await frames(2)
 assert(g.ordinary_hack_reachable(b))
func _fresh():
 if shell_mode:
  host=Session.instantiate();host.preferences_path="user://luna_maples_motion_qa_%s.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;await frames(hz/2);w=host.world
 else:
  w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;ui=g.hud;p=g.pockets
 for b:RigidBody3D in g.foxes.values():
  b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
 await frames(hz)
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_ACTIVE_MAPLES_PROOF");shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh()
 var a:Node3D=w.maples.MEADOWS_MAPLE_ROUND;var rid:RID=a.get_rid();var model_id:int=a.model.get_instance_id()
 await edit_tree(a);g.apply_hack(a.entity_id,{"is_alive":true,"color":.13});await frames(ceili(hz*1.9))
 assert(a.alive and a.portable_motion() and a.gait.walking and a.gait.living_face.face.visible)
 await screenshot("01-real-living-maple-before-save")
 profile_path="user://luna_hybrid_profile_qa_maples_motion_%s_%s.json"%["shell" if shell_mode else "world",hz];_cleanup();builder=Builder.new();root.add_child(builder);var store:=Store.new();builder.staging_restored.connect(_active_witness)
 assert(await builder.validate_and_save(g,store,profile_path),builder.last_rejection)
 var saved:Dictionary=store.read(Profile.valid_payload,profile_path);var motion:Dictionary=saved.core.profile_maples[a.entity_id].motion
 assert(active_witness.alive and active_witness.skin and active_witness.isolated and active_witness.rid!=rid and active_witness.model!=model_id and absf(active_witness.phase-float(motion.phase))<.00001 and absf(active_witness.clock-float(motion.face.clock))<.00001 and absf(active_witness.age-float(motion.age))<.00001 and active_witness.velocity.distance_to(Vector3(motion.velocity[0],motion.velocity[1],motion.velocity[2]))<.001)
 var original_witness:Dictionary=active_witness.duplicate(true)
 await frames(ceili(hz*.65));assert(await builder.validate_and_save(g,store,profile_path),builder.last_rejection)
 var newer:Dictionary=store.read(Profile.valid_payload,profile_path);var forged:Dictionary=newer.duplicate(true);forged.core.profile_maples[a.entity_id].motion.phase=2.;_forged(forged)
 var recovered:Dictionary=await builder.validate_disk(g,store,profile_path);assert(store.recovered_backup and Store._canonical(recovered)==Store._canonical(saved))
 forged=newer.duplicate(true);forged.core.profile_maples[a.entity_id].motion.velocity=[80.,0.,0.];_forged(forged)
 recovered=await builder.validate_disk(g,store,profile_path);assert(store.recovered_backup and Store._canonical(recovered)==Store._canonical(saved) and a.get_rid()==rid and a.alive)
 builder.queue_free()
 if shell_mode:host.queue_free()
 else:w.queue_free()
 current_scene=null;await frames(3);await _fresh()
 g.set_meta(&"profile_import_staging",true);var profile:=Profile.new();assert(profile.restore_staging(g,saved),profile.last_rejection)
 a=w.maples.MEADOWS_MAPLE_ROUND
 assert(a.get_rid()!=rid and a.alive and a.rig_active and a.model.skin!=null and a.global_position.distance_to(original_witness.position)<.001 and is_equal_approx(a.gait.phase,original_witness.phase) and is_equal_approx(a.gait.lift,original_witness.lift) and is_equal_approx(a.gait.living_face.blink,original_witness.blink))
 for i in a.gait.feet.size():assert(a.gait.feet[i].distance_to(original_witness.feet[i])<.001)
 var at:Vector3=a.global_position;var age:float=a.alive_time;await frames(4);await screenshot("02-real-fresh-living-maple")
 await frames(ceili(hz*.5));assert(a.alive and a.portable_motion() and a.alive_time>age+.5 and a.global_position.distance_to(at)>.05)
 await screenshot("03-real-resumed-tree-walk")
 await edit_tree(a);g.apply_hack(a.entity_id,{"is_alive":false});await frames(4)
 assert(a.rig_active and not a.alive and a.portable_motion() and a.gait.blend>0.)
 var settling:Dictionary=Profile.new().capture(g);assert(not settling.is_empty() and not settling.core.profile_maples[a.entity_id].motion.alive)
 builder=Builder.new();root.add_child(builder);store=Store.new();assert(await builder.validate_and_save(g,store,profile_path),builder.last_rejection)
 var settle_saved:Dictionary=store.read(Profile.valid_payload,profile_path);assert(not settle_saved.core.profile_maples[a.entity_id].motion.alive)
 builder.queue_free()
 if shell_mode:host.queue_free()
 else:w.queue_free()
 current_scene=null;await frames(3);await _fresh();g.set_meta(&"profile_import_staging",true);profile=Profile.new();assert(profile.restore_staging(g,settle_saved),profile.last_rejection)
 a=w.maples.MEADOWS_MAPLE_ROUND;assert(a.rig_active and not a.alive and absf(a.gait.blend-float(settle_saved.core.profile_maples[a.entity_id].motion.blend))<.00001)
 await frames(hz);assert(a.quiet_root() and not a.rig_active)
 await screenshot("04-real-resumed-tree-roots")
 _cleanup()
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS actual grounded living maple disk stage preserves gait/face phase, native mesh and independent identities, invalid phase/velocity fallback, resumed physical running and mid-rooting stage ",hz," shell=",shell_mode);quit()
