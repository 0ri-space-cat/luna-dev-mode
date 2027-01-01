extends "res://qa/world_restore_consumed_pockets_3d.gd"
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);shell=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh()
 var j:=0
 for b:RigidBody3D in g.foxes.values():await move_fox(b,Stage.ground_point(Vector2(400.+j*62.,565.)));j+=1
 await _ground(Stage.ground_point(Vector2(640.,455.)))
 var food:Dictionary=p.records.DONUT;var old:RigidBody3D=food.body;var h:Node=g.world_history
 await _use("DONUT");assert(not p.owns("DONUT") and p.retired.has("DONUT") and is_instance_valid(old))
 var spent_at:float=p.retired.DONUT.stamp
 assert(g.world_clock.set_pace_scale(8.))
 var marker:Dictionary={}
 for i in hz*100:
  await frames(1)
  var elapsed:float=g.world_clock.world_seconds-spent_at
  if elapsed>45. and marker.is_empty():
   marker=h.checkpoint(.1)
   assert(not marker.is_empty() and marker.state.core_restore_ready and marker.state.core.temporal_pockets.retired.has("DONUT"))
  if elapsed>76.:break
 assert(g.world_clock.world_seconds-spent_at>76. and not p.retired.has("DONUT") and not is_instance_valid(old) and not p.owns("DONUT") and p.consumed==1)
 await _quiet()
 # This authentic post-consumption state is still within the one-hour
 # selection window although its tombstone has expired. Absence is
 # all it requests: the expired native body is never reconstructed.
 assert(h.restore_checkpoint(marker),h.last_restore_rejection)
 assert(not p.owns("DONUT") and not p.retired.has("DONUT") and not is_instance_valid(old) and p.consumed==1 and p.last_consumed=="DONUT")
 if shell:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS actual finite food retirement expiry, real 8x world clock, old native body released, later consumed checkpoint restores absence without fabrication ",hz," shell=",shell)
 quit()
