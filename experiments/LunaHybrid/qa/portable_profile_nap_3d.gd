extends "res://qa/portable_profile_core_3d.gd"
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await fresh_scene()
 var b:RigidBody3D=g.foxes.MEADOWS_FOX
 assert(b.apply_changes({"behavior_mode":"IDLE","ai_enabled":true,"luna_relation":"FRIEND"}))
 assert(b.can_voluntary_nap())
 assert(b.try_voluntary_nap(8.))
 await frames(3)
 var old:RID=b.get_rid();var timer:float=b.voluntary_nap_remaining
 var profile:=Profile.new()
 var payload:Dictionary=profile.capture(g)
 assert(not payload.is_empty(),profile.last_rejection)
 assert(is_equal_approx(payload.core.temporary_statuses.MEADOWS_FOX.nap,timer))
 assert(payload.core.temporary_statuses.MEADOWS_FOX.music==0. and payload.core.temporary_statuses.MEADOWS_FOX.sleep==0.)
 # No disappearing sleep or extra fox on reconstruction.
 var path:="user://luna_hybrid_profile_qa_nap_%s_%s.json"%[hz,shell_mode]
 var store:=Store.new()
 for suffix in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 await remove_scene();await fresh_scene()
 g.set_meta(&"profile_import_staging",true)
 assert(profile.verify_and_write(g,payload,store,path),profile.last_rejection)
 var loaded:Dictionary=store.read(Profile.valid_payload,path)
 assert(not loaded.is_empty() and is_equal_approx(loaded.core.temporary_statuses.MEADOWS_FOX.nap,timer))
 await remove_scene();await fresh_scene()
 g.set_meta(&"profile_import_staging",true)
 assert(profile.restore_staging(g,loaded),profile.last_rejection)
 b=g.foxes.MEADOWS_FOX
 assert(b.get_rid()!=old and b.get_parameter("asleep") and is_equal_approx(b.voluntary_nap_remaining,timer) and not b.record.get_parameter("asleep"))
 g.remove_meta(&"profile_import_staging")
 await frames(hz)
 assert(b.get_parameter("asleep") and b.voluntary_nap_remaining<timer and b.voluntary_nap_remaining>timer-1.3,str(b.voluntary_nap_remaining))
 b.damage(1);assert(not b.get_parameter("asleep") and b.voluntary_nap_remaining==0.)
 for suffix in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 print("PASS independent portable profile retains actual temporary fox nap timer and wakes on damage ",hz," shell=",shell_mode);quit()
