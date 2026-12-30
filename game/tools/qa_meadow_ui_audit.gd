extends "res://tests/test_meadows_luna_air_cast.gd"
## Capture ordinary interface gestures in the production session.
var dest:String
var captured:Dictionary={}
func proof(name:String):
 await process_frame
 await RenderingServer.frame_post_draw
 var image:=root.get_texture().get_image()
 assert(image!=null and not image.is_empty())
 assert(image.save_png(dest.path_join(name+".png"))==OK)
 captured[name]=true
 print("CAPTURE ",name," ",image.get_size())
func render_wait(n:int=3):
 for i in n:await process_frame
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz
 root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
 dest=OS.get_environment("LUNA_UI_PROOF")
 assert(not dest.is_empty())
 DirAccess.make_dir_recursive_absolute(dest)
 host=Session.instantiate()
 host.profile_path="user://native_ui_audit_%d.json"%OS.get_process_id()
 host.display_path=host.profile_path+".cfg"
 root.add_child(host);current_scene=host
 await frames(.3)
 w=host.world
 w.cam.position_smoothing_enabled=false
 var a:Node=w.actor
 var fox:Node=w._fox
 var u:Node=w.utility_artifacts
 assert(fox.set_parameter("behavior_mode","IDLE") and fox.set_parameter("ai_enabled",false))
 place(a,Vector2(590,493));place(fox,Vector2(670,510))
 await frames(.15)
 tap(KEY_ESCAPE);await render_wait()
 assert(w._pause_menu.visible and paused)
 await proof("escape")
 tap(KEY_ESCAPE);await render_wait()
 assert(not paused and not w._pause_menu.visible)
 tap(KEY_I);await frames(.14)
 assert(w.hud.bag_open)
 await proof("inventory")
 tap(KEY_I);await frames(.1)
 assert(not w.hud.bag_open)
 tap(KEY_M);await frames(.14)
 assert(w.hud.map_large)
 await proof("map")
 tap(KEY_M);await frames(.12)
 assert(not w.hud.map_large)
 tap(KEY_TAB);await frames(.14)
 assert(w.hud.wheel_open)
 await proof("wheel")
 tap(KEY_TAB);await frames(.12)
 assert(not w.hud.wheel_open)
 assert(w.hud.activate_tool("wand"))
 var point:Vector2=w._hack_pick_rect(fox).get_center()
 aim(point);click(point,true);click(point,false)
 await frames(.15)
 assert(w.editor.visible and w._target==fox.entity_id,str([w._target,point]))
 await proof("fox-editor")
 w.editor.show_tab("Физика");await frames(.1)
 await proof("fox-physics")
 tap(KEY_ESCAPE);await frames(.16)
 assert(not w.editor.visible)
 # Open ordinary tool windows via the actual key, rather than calling
 # their internal preview/show methods. The F6 sandbox contains the tools.
 for tool:String in ["mia-lab","catalog","tamagotchi-care","stamp","bestiary","hourglass"]:
  assert(w.hud.activate_tool(tool),tool)
  tap(KEY_ENTER);await frames(.18)
  var visible:bool=u.has_window() or w.hud.hourglass_arc_visible()
  assert(visible,tool)
  await proof(tool)
  # Hourglass has a persistent contextual arc, not a window. Escape
  # really opens pause here; just switch tool as a player would.
  if tool!="hourglass":
   tap(KEY_ESCAPE);await frames(.16)
   assert(not u.has_window() and not paused,tool)
 assert(w.hud.activate_tool("compass") and not paused)
 aim(w.get_viewport().get_canvas_transform()*Vector2(780,480))
 var previous:int=u.gravity_index
 tap(KEY_E);await frames(.13)
 assert(previous!=u.gravity_index and not paused)
 await proof("compass")
 for i in 3:tap(KEY_E);await frames(.08)
 assert(w.hud.activate_tool("camera"))
 tap(KEY_E);await frames(.08)
 assert(u.camera_locked and not paused)
 await proof("camera-flash")
 await frames(.45)
 await proof("camera-locked")
 tap(KEY_E);await frames(.15)
 assert(not u.camera_locked)
 # The remote and scanner are directed tools: E with the actual FOX as
 # cursor target, not a direct preview shortcut.
 for tool:String in ["remote","scanner"]:
  assert(w.hud.activate_tool(tool))
  place(a,Vector2(590,493));place(fox,Vector2(670,510))
  await frames(.12)
  point=w._hack_pick_rect(fox).get_center()
  aim(point);tap(KEY_E);await frames(.16)
  assert((w.remote.has_focus_mode() if tool=="remote" else u.has_window()) and not paused,tool)
  await proof(tool)
  tap(KEY_ESCAPE);await frames(.15)
  assert(not w.remote.has_focus_mode() and not u.has_window() and not paused)
 assert(captured.size()==17,str(captured.keys()))
 print("NATIVE UI AUDIT CAPTURE ",captured.size()," ",root.size)
 quit()
