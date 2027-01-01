extends "res://qa/time_forward_core_3d.gd"
func pose_sample(tag:String):
 if proof.is_empty() or DisplayServer.get_name()=="headless":return
 await shot(tag)
func barrier(at:Vector3,size:Vector3)->StaticBody3D:
 var body:=StaticBody3D.new();body.collision_layer=1;body.collision_mask=0
 var c:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=size;c.shape=box;body.add_child(c);w.add_child(body);body.global_position=at
 return body
func run():
 hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_NAP_PROOF");shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1";await _fresh()
 var f:Node=g.time_forward
 var n:RefCounted=g.luna_nap
 await _move_fixture(Stage.ground_point(Vector2(640,455)))
 g.select_tool("time-button");await frames(hz/2);await _quiet()
 var player:CharacterBody3D=w.player
 var rid:RID=player.get_rid()
 var girl:Node3D=w.girl
 var shape:CapsuleShape3D=w.collider.shape
 var height:float=shape.height
 var transform:Transform3D=w.collider.transform
 # Test the natural pose from a known genuinely walkable area before
 # relying on autonomous wandering; actual body and collision remain.
 assert(n.can_begin(),"rest support refused")
 var block:=barrier(player.global_position+Vector3(.51,.2,0),Vector3(.22,.38,.5))
 await frames(2);assert(not n.can_begin(),"nap cannot sweep through a real body")
 block.queue_free();await frames(3);assert(n.can_begin())
 assert(n.begin(3.))
 await frames(ceili(hz*(n.FALL+.20)))
 assert(n.active() and n.asleep() and n.amount>.99 and w.girl.nap_eye_amount>.99 and not g.eye_hold and not g.eyes_open())
 assert(w.collider.shape==shape and shape.height>height and absf(w.collider.rotation.z-PI*.5)<.01)
 assert(w.girl.knockdown_contact_y()>-.05 and w.girl.knockdown_contact_y()<.07,str(w.girl.knockdown_contact_y()))
 assert(g.world_history.restore_core.capture(true).is_empty())
 assert(not w.set_body_size(1.3))
 await pose_sample("01-real-nap")
 var at:Vector3=player.global_position
 var ceiling:=barrier(at+Vector3(0,.68,0),Vector3(.40,.16,.40))
 await frames(3)
 tap(KEY_SPACE);await frames(ceili(hz*.9))
 assert(n.active() and absf(n.amount-1.)<.01 and not n.waking,"must not stand through ceiling")
 ceiling.queue_free();await frames(ceili(hz*(n.RISE+.2)))
 assert(not n.active() and player.get_rid()==rid and girl==w.girl and w.collider.shape==shape and is_equal_approx(shape.height,height) and w.collider.transform.is_equal_approx(transform))
 assert(player.global_position.distance_to(at)<.06 and g.eyes_open() and absf(w.girl.nap_eye_amount)<.01 and not w.jump_queued)
 await pose_sample("02-awake")
 await _quiet()
 # Internal complete autonomous hour, real safe nap at the end.
 f.rng.seed=1234
 var start:float=g.world_clock.world_seconds
 assert(f.begin_with_episodes())
 await _absent_elapsed(f)
 assert(f.result=="COMPLETED" and absf(f.end_seconds-start-60.)<=.035 and player.get_rid()==rid and girl==w.girl)
 print("EPISODE ",f.last_episode," ",n.active()," ",n.remaining," ",player.global_position)
 assert(f.last_episode=="SOLO_NAP" and n.asleep() and n.remaining>2.7 and n.remaining<3.2 and w.girl.nap_eye_amount>.95)
 await pose_sample("03-return-asleep")
 await frames(hz)
 assert(n.asleep())
 tap(KEY_D);await frames(ceili(hz*(n.RISE+.2)));assert(not n.active() and w.collider.transform.is_equal_approx(transform) and g.eyes_open())
 await pose_sample("04-return-awake")
 await _quiet()
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS actual voluntary Luna sleep pose, same RID and real capsule, wake input and autonomous hour SOLO_NAP ",hz," shell=",shell_mode);quit()
