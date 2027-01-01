extends "res://qa/time_forward_nap_3d.gd"
func run():
 hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_FOX_NAP_PROOF");shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1";await _fresh()
 var f:Node=g.time_forward
 var center:Vector3=Stage.ground_point(Vector2(640,455))
 await _move_fixture(center)
 g.select_tool("time-button")
 var first:RigidBody3D=g.foxes.MEADOWS_FOX
 first.capture();assert(first.release_at(center+Vector3(0,0,.9)))
 first.apply_changes({"behavior_mode":"IDLE","ai_enabled":true,"luna_relation":"FRIEND"})
 var second:RigidBody3D=g.spawn_fox(center+Vector3(0.,0.,-.9),{"behavior_mode":"IDLE","ai_enabled":true,"luna_relation":"NEUTRAL"})
 assert(is_instance_valid(second))
 # QA-created real second fox is registered as ordinary authored for the
 # independent profile fixture; the episode code never creates it.
 g.profile_authored_fauna[second.entity_id]="fox";g.profile_authored_ordinary[second.entity_id]=true
 await frames(hz);await _quiet()
 var count:int=g.foxes.size();var p:CharacterBody3D=w.player
 var rid:RID=p.get_rid();var a:RID=first.get_rid();var b:RID=second.get_rid()
 assert(f.nap_episodes._foxes(center,125.).size()>=2,str([first.global_position,second.global_position]))
 f.rng.seed=1234
 assert(f.begin_with_episodes());await _absent_elapsed(f)
 print("PACK ",f.last_episode," ",first.voluntary_nap_remaining," ",second.voluntary_nap_remaining," ",p.global_position)
 assert(f.result=="COMPLETED" and f.last_episode=="FOX_NAP" and g.luna_nap.asleep())
 assert(first.get_parameter("asleep") and second.get_parameter("asleep") and first.voluntary_nap_remaining>5.5 and second.voluntary_nap_remaining>5.5)
 assert(g.foxes.size()==count and p.get_rid()==rid and first.get_rid()==a and second.get_rid()==b)
 assert(not first.record.get_parameter("asleep") and not second.record.get_parameter("asleep"))
 await pose_sample("01-return-real-fox-pack")
 tap(KEY_SPACE);await frames(ceili(hz*(g.luna_nap.RISE+.2)))
 assert(not g.luna_nap.active() and first.get_parameter("asleep") and second.get_parameter("asleep"))
 # New optional timed status is serialized separately from Music and alchemy,
 # and applies to the actual same registered identities only.
 var core:RefCounted=g.world_history.restore_core
 var row:Dictionary=core._status_capture().rows
 assert(row[first.entity_id].nap>4. and row[second.entity_id].nap>4. and row[first.entity_id].music==0. and row[first.entity_id].sleep==0.)
 assert(not core._valid_status({"music":0.,"sleep":0.,"social":"","social_remaining":0.,"shove_cooldown":0.,"nap":31.}))
 assert(not core._valid_status(row[first.entity_id],true))
 var snap:Dictionary=core.capture(true)
 assert(not snap.is_empty() and not core._validate(snap,true).is_empty(),core.last_rejection)
 assert(first.apply_changes({"asleep":false}) and not first.get_parameter("asleep"))
 first.try_voluntary_nap(1.0)
 core._apply_statuses(row)
 assert(is_equal_approx(first.voluntary_nap_remaining,row[first.entity_id].nap) and is_equal_approx(second.voluntary_nap_remaining,row[second.entity_id].nap))
 await frames(3);assert(first.get_parameter("asleep") and second.get_parameter("asleep"))
 # Real shock/damage and manual wake can disturb the voluntary lease.
 first.damage(1);assert(not first.get_parameter("asleep"))
 assert(second.apply_changes({"asleep":false}) and not second.get_parameter("asleep"))
 assert(p.get_rid()==rid and first.get_rid()==a and second.get_rid()==b)
 await pose_sample("02-pack-awake")
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS actual autonomous fox pack nap, same real bodies, timers, status validation/restore and interruption ",hz," shell=",shell_mode);quit()
