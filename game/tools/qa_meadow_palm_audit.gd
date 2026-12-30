extends "res://tests/test_meadows_luna_air_cast.gd"
var dest:String
func proof(label:String):
 if dest.is_empty():return
 await process_frame
 await RenderingServer.frame_post_draw
 assert(root.get_texture().get_image().save_png(dest.path_join(label+".png"))==OK)
 print("CAPTURE ",label)
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz
 root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
 dest=OS.get_environment("LUNA_PALM_PROOF")
 if not dest.is_empty():DirAccess.make_dir_recursive_absolute(dest)
 host=Session.instantiate();host.profile_path="user://palm_%d.json"%OS.get_process_id()
 host.display_path=host.profile_path+".cfg"
 root.add_child(host);current_scene=host
 await frames(.3)
 w=host.world
 w.cam.position_smoothing_enabled=false
 place(w.actor,Vector2(590,493))
 place(w._fox,Vector2(820,570))
 for tool:String in ["prism","camera","compass","remote"]:
  assert(w.hud.activate_tool(tool))
  for face:Vector2 in [Vector2.DOWN,Vector2(1,1)]:
   place(w.actor,Vector2(590,493))
   # Real key parser: moving first then releasing arrives at idle naturally.
   var keys:Array=[KEY_S] if face.x==0. else [KEY_S,KEY_D]
   for code:Key in keys:held(code,true)
   await frames(.16)
   for code:Key in keys:held(code,false)
   await frames(.22)
   assert(w.moon.handheld_on_palm() and w._equipped_art.visible,str([tool,w.moon.visual_state,w.moon.direction]))
   assert(w._equipped_art.position.distance_to(w.moon.right_hand_grip())<.05)
   assert(w._equipped_art.offset.y<0.)
   await proof(tool+"-"+str(face.x))
   # Standing artwork does not leak into the authored airborne pose.
   tap(KEY_SPACE);await frames(.12)
   assert(w.moon.visual_state=="jump" and not w.moon.handheld_on_palm())
   # process_frame is emitted before node _process; inspect the rendered
   # presentation after it has consumed the latest physical pose.
   if DisplayServer.get_name()=="headless":w._present_equipped_art()
   else:await RenderingServer.frame_post_draw
   assert(w._equipped_art.visible and w._equipped_art.position.distance_to(w.moon.right_hand_grip())<.05,str([tool,w.moon.direction,w.moon.jump_frame,w.moon.has_hand_grip(),w._equipped_art.visible,w._equipped_art.position,w.moon.right_hand_grip()]))
   await frames(.62)
 print("PASS actual prism/camera/compass/remote palm idle and airborne grip ",hz," ",root.size)
 quit()
func held(code:Key,down:bool):
 var e:=InputEventKey.new()
 e.keycode=code;e.physical_keycode=code;e.pressed=down
 Input.parse_input_event(e);Input.flush_buffered_events()
