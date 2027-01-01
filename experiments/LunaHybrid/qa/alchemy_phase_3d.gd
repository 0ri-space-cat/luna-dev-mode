extends "res://qa/alchemy_glow_3d.gd"
func _past(b:Node3D)->Vector3:return g.world_history.echo_position(b,60.)
func _planar(a0:Vector3,b0:Vector3)->float:return Vector2(a0.x-b0.x,a0.z-b0.z).length()
func run():
 hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_PHASE_PROOF");shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh()
 assert(Recipes.effects("ALC-R36")==[{"id":"PHASE_SHIFT"}])
 var home:Vector3=Stage.ground_point(Vector2(650,420))+Vector3.UP*.1
 w.player.position=home;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 var fox:RigidBody3D=g.foxes.MEADOWS_FOX;fox.relocate_local(w.player.global_position+Vector3.RIGHT*1.1);await frames(hz/2)
 var old:Vector3=w.player.global_position;var old_fox:Vector3=fox.global_position;var rid:RID=w.player.get_rid();var frid:RID=fox.get_rid()
 var id:String=await brew(["Cosmo","Limbo","Tempo"]);tap(KEY_E);await frames(ceili(hz*.65))
 assert(p.owns(id) and a.last_shift.is_empty() and not _past(w.player).is_finite(),"insufficient history should not consume self-dose")
 var second:String=await brew(["Cosmo","Limbo","Tempo"])
 # Simulate the canonical minute through real clock and physics ticks.
 var t0:float=g.world_clock.world_seconds
 assert(g.world_clock.set_pace_scale(8.))
 while g.world_clock.world_seconds<t0+48.:await physics_frame
 assert(g.world_clock.set_pace_scale(1.))
 # Move Luna using player input, then place the real fox at a different
 # valid fixture position; the actual one-minute recorder samples both.
 Input.action_press("walk_left");await frames(ceili(hz*.58));Input.action_release("walk_left");await frames(hz/2)
 var after:Vector3=w.player.global_position;assert(_planar(after,old)>.4,str([after,old]))
 fox.relocate_local(after+Vector3.FORWARD*.90);await frames(hz/2)
 assert(_planar(fox.global_position,old_fox)>.4)
 assert(g.world_clock.set_pace_scale(8.))
 while g.world_clock.world_seconds<t0+66.:await physics_frame
 assert(g.world_clock.set_pace_scale(1.));await frames(hz/2)
 var h:Vector3=_past(w.player);var f:Vector3=_past(fox)
 assert(h.is_finite() and f.is_finite() and _planar(h,old)<.05 and _planar(f,old_fox)<.05,str([h,f,old,old_fox]))
 # Existing geometry wins if the old location is no longer clear.
 var block:=StaticBody3D.new();block.collision_layer=8;w.add_child(block);var col:=CollisionShape3D.new();var sh:=BoxShape3D.new();sh.size=Vector3(.32,.70,.32);col.shape=sh;block.add_child(col);block.global_position=h+Vector3.UP*.35
 await frames(3);assert(not a._phase_destination(w.player).is_finite())
 block.free();await frames(3)
 assert(p.select_slot(int(p.records[id].slot)));await frames(3)
 assert(a._phase_destination(w.player).is_finite())
 g.health=81.;fox.hp=84;fox.record.set_parameter("health",84)
 var now:float=g.world_clock.world_seconds
 await shot("00-real-before-minute-shift")
 tap(KEY_E)
 for i in hz:
  await physics_frame
  if a.last_shift.get("target","")=="LUNA":break
 await process_frame
 assert(a.shift_visuals.size()==2,str(a.last_shift))
 assert(not p.owns(id) and a.last_shift.target=="LUNA" and w.player.get_rid()==rid and g.health==81. and _planar(w.player.global_position,old)<.08 and g.world_clock.world_seconds>now)
 await shot("01-real-luna-minute-position")
 await frames(hz/2)
 # Luna is now near the moved creature; use ordinary real flask launch.
 assert(p.select_slot(int(p.records[second].slot)));await frames(3)
 assert(a._phase_destination(fox).is_finite(),str([_past(fox),fox.global_position,w.player.global_position]))
 await shot("02-real-before-fox-minute-shift")
 var screen:Vector2=w.camera.unproject_position(fox.global_position+Vector3.UP*.35);click(screen);await frames(3)
 assert(not p.owns(second) and a.flights.size()==1)
 for i in hz:
  await physics_frame
  if a.flights.is_empty():break
 await process_frame
 assert(a.flights.is_empty() and a.last_launch_hit.get("target")==fox.entity_id and a.last_shift.target==fox.entity_id,str([a.last_launch_hit,a.last_shift]))
 await frames(4)
 assert(fox.get_rid()==frid and fox.hp==84 and _planar(fox.global_position,old_fox)<.10)
 await shot("03-real-fox-minute-position")
 # Real reset invalidates the earlier Luna witness without erasing
 # the same creature's independent history.
 w.reset_player();await frames(hz/2)
 assert(not _past(w.player).is_finite())
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS R36 exact minute position only, geometry, self refusal, original identities and health, independent reset witness ",hz," shell=",shell_mode);quit()
