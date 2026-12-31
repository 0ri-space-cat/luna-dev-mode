extends "res://qa/supernova_3d.gd"
const Stage=preload("res://world/hybrid_stage.gd")
func wait_real(seconds:float):
 await create_timer(seconds,true).timeout
 await process_frame
func check_plane(report:Node3D):
 var camera:Camera3D=w.camera
 assert(is_instance_valid(report.shadow_mesh) and report.shadow_mesh.visible and absf(-camera.to_local(report.shadow_mesh.global_position).z-(report.PLATE_DEPTH+.025))<.05)
 assert(report.shadow_mesh.material_override==report.shadow_material)
 for row in report.rows:
  for label:Label3D in row:
   assert(not label.no_depth_test and label.alpha_cut==Label3D.ALPHA_CUT_DISCARD)
   assert(absf(-camera.to_local(label.global_position).z-report.PLATE_DEPTH)<.05)
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 proof=OS.get_environment("LUNA_OS_REPORT_PROOF")
 w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;var recovery:Node=g.script_recovery;var report:Node3D=recovery.report
 assert(not report.visible and not recovery.busy())
 # A real fox, positioned with a ray against the real stage solely for
 # occlusion inspection. No invented front sprite or fake report.
 var fox:RigidBody3D=g.foxes["MEADOWS_FOX"]
 fox.record.set_parameter("ai_enabled",false)
 var screen:=Vector2(315.,366.)
 var ray_start:Vector3=w.camera.project_ray_origin(screen)
 var q:=PhysicsRayQueryParameters3D.create(ray_start,ray_start+w.camera.project_ray_normal(screen)*65.,1)
 var hit:Dictionary=w.get_world_3d().direct_space_state.intersect_ray(q)
 assert(not hit.is_empty() and w.stage.is_walkable(hit.position),str(hit))
 fox.relocate_local(hit.position+Vector3.UP*.03);await frames(hz/2)
 assert(not report.visible)
 var pos:Vector3=w.player.global_position;var mana:float=g.mana
 assert(recovery.reserve_supernova() and not report.visible)
 assert(recovery.reserve_batch(224,2) and not recovery.busy() and not report.visible)
 assert(not recovery.reserve_supernova())
 await process_frame
 assert(paused and recovery.active and report.visible and recovery.history.size()==1)
 var event:Dictionary=recovery.history.back()
 assert(event.source=="SUPERNOVA" and event.cost==576 and report.incident_id==event.id)
 assert(report.rows[0][0].modulate==Color.WHITE and report.rows[3][0].modulate==Color("#ffc17a") and report.rows[4][0].modulate==Color("#b8f6d8") and report.rows[5][0].modulate==Color("#ffc17a"))
 assert(report.lines[0]=="ETERNIA OS REPORT "+report.local_date() and report.lines[2]=="WORK QUEUE: 576 / 512" and report.lines[3]=="UNCOMMITTED CAST DISCARDED" and report.lines[5]=="SIMULATION SUSPENDED")
 await wait_real(.12);check_plane(report);await shot("01-report-intro")
 await wait_real(.55);check_plane(report)
 assert(w.player.global_position==pos and g.mana==mana and recovery.remaining>0. and recovery.remaining<10.)
 var bounds:=Rect2(w.camera.unproject_position(fox.global_position+Vector3.UP*.65)-Vector2(50,50),Vector2(100,110))
 print("REPORT OCCLUSION FOX_RECT ",bounds)
 await shot("02-meadow-occlusion")
 if not proof.is_empty() and DisplayServer.get_name()!="headless":
  report.hide();await shot("03-meadow-baseline")
  report.show();fox.model.hide();await shot("04-meadow-uncovered-report")
  report.hide();await shot("05-meadow-uncovered-baseline")
  report.show();fox.model.show()
 # Original ten-second suspension: no second timer or UI ownership.
 await wait_real(recovery.remaining+.15)
 assert(not paused and not recovery.busy() and not report.visible and recovery.reserved_work==0.)
 var data:Dictionary=recovery.snapshot();assert(recovery.restore(data) and recovery.serial==1)
 # Actual travel into duplication lake, same camera depth/layer on its
 # different art plate, also verify the resized viewport.
 w.player.position=w.lake.gate_point()+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
 await frames(hz/2);tap(KEY_E);await frames(hz/2);assert(w.lake.inside)
 root.size=Vector2i(1024,640);await frames(4)
 assert(recovery.reserve_supernova())
 assert(not recovery.reserve_batch(225,2));await process_frame
 assert(paused and recovery.active and report.visible and recovery.history.back().source=="SCRIPTS")
 assert(report.lines[1]=="SCRIPT QUEUE CAPACITY EXCEEDED" and report.lines[2]=="WORK QUEUE: 513 / 512" and report.lines[3]=="UNCOMMITTED BATCH DISCARDED")
 await wait_real(.60);check_plane(report);await shot("06-lake-report")
 await wait_real(recovery.remaining+.15);assert(not paused and not report.visible and recovery.history.size()==2)
 print("PASS actual shared Nova/script pressure, real ten-second pause and recovery, real dated in-world report and camera depth, meadow and lake ",hz," display ",DisplayServer.get_name())
 quit()
