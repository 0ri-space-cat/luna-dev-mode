extends "res://tests/test_meadows_comic_nudge_art.gd"
## Native viewport proof (not a separate sprite demonstration).
## Set LUNA_NUDGE_PROOF to a writable folder and LUNA_MODULE_VIEWPORT=1024/1280.
var dest:String
func capture_trial(direction:String,mode:String,closed:=false):
 var point:=Vector2(650,493)
 var side:=Vector2.from_angle(float(w.moon.DIRECTIONS.find(StringName(direction)))*PI/4.)
 place(w.actor,point)
 place(w._fox,point+side*42.)
 await frames(3)
 swat(w._hack_pick_rect(w._fox).get_center())
 assert(w.comic_nudge.busy())
 var captured:=false
 for i in hz:
  await physics_frame
  await process_frame
  if w.moon.visual_state=="nudge" and w.moon.nudge_frame==1:
   await RenderingServer.frame_post_draw
   var pic:=root.get_texture().get_image()
   assert(pic!=null and not pic.is_empty())
   assert(pic.save_png(dest.path_join("%s-%s-%s.png"%[direction,mode,"closed" if closed else "open"]))==OK)
   print("CAPTURE ",direction," ",mode," ",closed," ",pic.get_size())
   captured=true
   break
 assert(captured,str([direction,mode,closed]))
 await frames(ceili(.35*hz))
func _test():
 hz=60
 Engine.physics_ticks_per_second=hz
 root.size=Vector2i(1280,800) if OS.get_environment("LUNA_MODULE_VIEWPORT")!="1024" else Vector2i(1024,640)
 dest=OS.get_environment("LUNA_NUDGE_PROOF")
 DirAccess.make_dir_recursive_absolute(dest)
 host=Session.instantiate()
 host.profile_path="user://nudge_native_%d.json"%OS.get_process_id()
 host.display_path=host.profile_path+".cfg"
 root.add_child(host);current_scene=host
 await frames(12)
 w=host.world
 w.cam.position_smoothing_enabled=false
 assert(w._fox.set_parameter("behavior_mode","IDLE"))
 assert(w.hud.activate_tool("remote"))
 for closed:bool in [false,true]:
  await hold_eyes(closed)
  for n in ["north_west","north","south_east","south_west"]:
   await capture_trial(n,"tool",closed)
 await hold_eyes(false)
 print("NATIVE NUDGE LAYER RETEST OK")
 quit()
