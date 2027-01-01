extends "res://qa/virtual_session_3d.gd"
func dry_at(screen:Vector2)->Vector3:
 var ground:Variant=Plane(Vector3.UP,0.).intersects_ray(w.camera.project_ray_origin(screen),w.camera.project_ray_normal(screen))
 if not ground is Vector3:return Vector3.INF
 var at:Vector3=ground
 at.y=w.stage.height_at(Vector2(at.x,at.z),-4.)
 return at
func path_for_edge()->Dictionary:
 var size:Vector2=host.frame.size
 var runtime:RefCounted=host.frame_runtime
 for y in range(int(size.y*.45),int(size.y*.82),10):
  for right:bool in [false,true]:
   var start:=dry_at(Vector2(size.x-72. if right else 72.,y))
   var finish:=dry_at(Vector2(size.x+22. if right else -22.,y))
   if not start.is_finite() or not finish.is_finite():continue
   var good:=true
   if start.distance_to(w.lake.gate_point())<1.6 or finish.distance_to(w.lake.gate_point())<1.6:continue
   for i in 12:
    var at:=start.lerp(finish,float(i)/11.)
    at.y=w.stage.height_at(Vector2(at.x,at.z),-4.)
    if not runtime._safe(at,w.stage):good=false;break
   if good:return {"start":start,"end":finish,"right":right}
 return {}
func reel(n:int,folder:String):
 if proof.is_empty() or DisplayServer.get_name()=="headless":await frames(n);return
 var location:=proof.path_join(folder)
 DirAccess.make_dir_recursive_absolute(location)
 for i in n:
  await physics_frame;await RenderingServer.frame_post_draw
  assert(root.get_texture().get_image().save_png(location.path_join("%04d.png"%i))==OK)
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 proof=OS.get_environment("LUNA_DESKTOP_TEAR_PROOF")
 host=Session.instantiate();host.preferences_path="user://tear_test_%s.cfg"%hz
 DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 root.add_child(host);current_scene=host;await frames(hz/2)
 w=host.world;g=w.gameplay;ui=g.hud;p=g.pockets
 # Repeat-route fixture: knowledge only, never grants cursor authority.
 g.direct_hack.discoveries.cursor=true;g.direct_hack.discoveries.interface=true
 var runtime:RefCounted=host.frame_runtime;var d:Node=g.direct_hack
 var rid:RID=w.player.get_rid();var model:Node3D=w.girl
 assert(not runtime.available() and not runtime.local_contact().is_finite())
 for b:RigidBody3D in g.foxes.values():b.capture()
 assert(host.set_display_mode("WINDOWED"))
 w.player.position=Stage.ground_point(Vector2(650.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
 tap(KEY_2);await frames(ceili(hz*1.3))
 g.select_tool("camera");await frames(3);tap(KEY_E);await frames(3)
 assert(g.camera_runtime.mode=="LOCKED")
 g.select_tool("wand");await frames(6)
 var path:=path_for_edge()
 print("candidate ",path," camera ",w.camera.size," pos ",w.player.global_position," size ",host.frame.size)
 assert(not path.is_empty(),"No safe frame approach")
 var heading:=Vector3.RIGHT if path.right else Vector3.LEFT
 var action:="walk_right" if path.right else "walk_left"
 g.spatial_wand._move_player(path.start+Vector3.UP*.055);await frames(hz/2)
 print("at ",w.player.global_position," floor ",w.player.is_on_floor()," reset ",w.reset_count," cam ",g.camera_runtime.mode)
 face(heading);await frames(2)
 assert(runtime.local_contact().is_finite(),str([runtime.local_contact(),w.camera.unproject_position(w.player.global_position)]))
 Input.action_press(action);await frames(hz);Input.action_release(action);await frames(6)
 assert(not runtime.outside and runtime.solid and w.player.get_rid()==rid)
 assert(runtime.frame_rect().grow(-41.).has_point(w.camera.unproject_position(w.player.global_position)),str(w.camera.unproject_position(w.player.global_position)))
 face(heading);await frames(2)
 key(KEY_E,true);await frames(ceili(hz*3.15));key(KEY_E,false)
 assert(ui.editor.visible and ui.editor.id=="GAME_FRAME",str([d.pending,ui.editor.id,runtime.local_contact()]))
 await screenshot("01-frame-editor")
 var toggle:CheckButton=ui.editor.controls["GAME_FRAME"]
 real_click(toggle.get_global_rect().get_center());await frames(2)
 real_click(ui.editor.global_position+Vector2(226,ui.editor.size.y-41));await frames(4)
 assert(not ui.editor.visible and not runtime.solid and not runtime.outside,str([runtime.solid,ui.editor.id]))
 await screenshot("02-open-frame")
 Input.action_press(action);await frames(ceili(hz*.9));Input.action_release(action);await frames(2)
 assert(runtime.outside and w.player_outside and not w.player.visible and w.player.collision_layer==0 and w.player.collision_mask==0 and not ui.visible,str([runtime.outside,w.player.global_position,w.camera.unproject_position(w.player.global_position), runtime._quiet_departure()]))
 assert(w.player.get_rid()==rid and w.girl==model and model.get_parent()==runtime.desktop_stage)
 assert(runtime.desktop_camera.unproject_position(model.global_position).distance_to(runtime.outer_point)<1.,str([runtime.desktop_camera.unproject_position(model.global_position),runtime.outer_point]))
 assert(not host.set_display_mode("FULLSCREEN") and runtime.outside)
 # The original clamp exception matters for giant hacked silhouettes:
 # desktop bounds must never snap a real outside foot inside the frame.
 var old_margins:Vector4=runtime.margins
 runtime.margins=Vector4(500.,250.,500.,80.)
 var narrow_edge:Vector2=host.game_rect().end-Vector2(-2.,host.frame.size.y*.5)
 assert(not host.game_rect().has_point(runtime._clamp_outside(narrow_edge)))
 runtime.margins=old_margins
 var clock:float=g.world_clock.world_seconds;await frames(hz/2)
 assert(g.world_clock.world_seconds>clock)
 await screenshot("03-luna-outside")
 var old:Vector2=runtime.outer_point
 Input.action_press("walk_forward");await reel(ceili(hz*.55),"desktop-walk");Input.action_release("walk_forward");await frames(3)
 assert(runtime.outside and runtime.outer_point.distance_to(old)>12.)
 await screenshot("04-desktop-walk")
 # A deliberate reverse physical step also returns, not just HOME.
 var reverse_action:="walk_left" if path.right else "walk_right"
 Input.action_press(reverse_action);await frames(ceili(hz*.6));Input.action_release(reverse_action);await frames(4)
 assert(not runtime.outside and runtime.last_return=="WALK" and w.girl==model and w.player.get_rid()==rid)
 # Re-cross with the same model then use explicit recovery key.
 Input.action_press(action);await frames(ceili(hz*.9));Input.action_release(action);await frames(2)
 assert(runtime.outside)
 tap(KEY_HOME);await frames(5)
 assert(not runtime.outside and not w.player_outside and w.player.get_rid()==rid and w.girl==model and model.get_parent()==w.player and w.player.visible and ui.visible and w.player.collision_layer!=0)
 await screenshot("05-same-body-back")
 # Learn the cursor permissions through the actual editor, not flags injection.
 g.spatial_wand._move_player(Stage.ground_point(Vector2(650.,455.))+Vector3.UP*.055);await frames(hz/2)
 face(Vector3.RIGHT)
 var luna_origin:Vector2=w.camera.unproject_position(w.player.global_position+Vector3.UP*.12)
 motion(outer(luna_origin+Vector2(d._screen_reach()*.7,0.)));await frames(3)
 assert(d._cursor_near())
 key(KEY_E,true);await frames(ceili(hz*3.15));key(KEY_E,false);assert(ui.editor.visible and ui.editor.id=="PLAYER_CURSOR",str(ui.editor.id))
 for flag_id:String in ["HACK_VIA_CURSOR","DRAG_PLAYER","WINDOW_LIMIT"]:
  var flag:CheckButton=ui.editor.controls[flag_id];var scroll:ScrollContainer=ui.editor._scroll
  scroll.scroll_vertical=maxi(0,roundi(flag.get_parent().position.y-scroll.size.y*.42));await process_frame
  real_click(flag.get_global_rect().get_center());await frames(2)
 real_click(ui.editor.global_position+Vector2(226,ui.editor.size.y-41));await frames(4)
 assert(not ui.editor.visible and d.flags.HACK_VIA_CURSOR and d.flags.DRAG_PLAYER and not d.flags.WINDOW_LIMIT)
 # Click frame is not an accidental disclosure; a held three seconds is.
 var edge:=outer(Vector2(4.,host.frame.size.y*.55))
 click(edge);await frames(3);assert(not ui.editor.visible)
 motion(edge);button(edge,true);await frames(ceili(hz*2.8));assert(not ui.editor.visible)
 await frames(ceili(hz*.3));assert(ui.editor.visible and ui.editor.id=="GAME_FRAME")
 button(edge,false);await frames(2);ui.close_hack();await frames(3)
 # The only real Luna can be pulled beyond the frame and back.
 var from:=outer(g.self_hack.bounds().get_center());var to:=Vector2(100.,390.)
 motion(from);button(from,true);motion(from-Vector2(60.,0.),true);await frames(3)
 assert(d.dragging_player())
 motion(to,true);await frames(3)
 assert(runtime.drag_held and runtime.outside and w.player.get_rid()==rid and model==w.girl and model.get_parent()==runtime.desktop_stage)
 button(to,false);await frames(3)
 assert(runtime.outside and not runtime.drag_held and not d.dragging_player())
 await screenshot("06-cursor-outside")
 # Actual E near the fictional yellow title button minimizes the scene.
 var pickup_top:Vector2=runtime.outer_point-Vector2(0.,maxf(10.,runtime.margins.y*.45))
 var target_foot:Vector2=Vector2(host.frame.position.x-6.,host.window_buttons[1].get_global_rect().get_center().y+38.)
 var target_mouse:Vector2=target_foot-(runtime.outer_point-pickup_top)
 motion(pickup_top);button(pickup_top,true);motion(target_mouse,true);await frames(2);button(target_mouse,false);await frames(3)
 assert(runtime.outside and not host.minimized and runtime._desktop_hit_distance(host.window_buttons[1].get_global_rect().get_center())<=32.,str([runtime.outside,runtime.outer_point,runtime.margins,host.window_buttons[1].get_global_rect(),runtime._desktop_hit_distance(host.window_buttons[1].get_global_rect().get_center())]))
 tap(KEY_E);await frames(4);assert(host.minimized and paused and runtime.outside)
 var frozen:float=g.world_clock.world_seconds
 await frames(hz/2);assert(is_equal_approx(g.world_clock.world_seconds,frozen))
 await screenshot("06b-minimized-outside")
 # The animated tear is the original ellipse on the wallpaper, not a
 # button or a hidden screen change. Only physical footsteps enter.
 var tear_center:Vector2=host.desktop.tear_rect().get_center()
 var near_tear:Vector2=tear_center-Vector2(105.,0.)
 var pick:Vector2=runtime.outer_point-Vector2(0.,maxf(10.,runtime.margins.y*.45))
 var drag_to:Vector2=near_tear-(runtime.outer_point-pick)
 motion(pick);button(pick,true);motion(drag_to,true);await frames(2);button(drag_to,false);await frames(3)
 assert(runtime.outside and runtime.tear_fall<0. and not runtime.in_meta_test_space and not host.desktop.tear_contains(runtime.outer_point))
 Input.action_press("walk_right");await frames(ceili(hz*.3));Input.action_release("walk_right")
 assert(runtime.tear_fall>=0. and not runtime.in_meta_test_space and runtime.void_layer.visible)
 await reel(ceili(hz*1.1),"tear-entry")
 assert(runtime.tear_fall<0. and runtime.in_meta_test_space and runtime.void_layer.visible and model.get_parent()==runtime.desktop_stage and model.scale.is_equal_approx(runtime.captured_scale))
 assert(w.player.get_rid()==rid and not w.player.visible and is_equal_approx(g.world_clock.world_seconds,frozen))
 await screenshot("06c-void")
 # The white simulation test space cannot leak clicks onto hidden desktop.
 click(host.desktop.buttons[0].get_global_rect().get_center());tap(KEY_E);await frames(3);assert(host.minimized and runtime.in_meta_test_space)
 Input.action_press("walk_left");await frames(ceili(hz*.65));Input.action_release("walk_left")
 assert(runtime.tear_fall>=0. and runtime.tear_returning)
 await reel(ceili(hz*1.1),"tear-return")
 assert(runtime.tear_fall<0. and not runtime.in_meta_test_space and not runtime.void_layer.visible and runtime.outside and model.scale.is_equal_approx(runtime.captured_scale))
 await screenshot("06d-return-from-void")
 # The game world's pause does not pause Luna on the desktop.
 var pickup_icon:Vector2=runtime.outer_point-Vector2(0.,maxf(10.,runtime.margins.y*.45))
 var icon_foot:Vector2=host.desktop.buttons[0].get_global_rect().get_center()+Vector2(0.,20.)
 var icon_mouse:Vector2=icon_foot-(runtime.outer_point-pickup_icon)
 motion(pickup_icon);button(pickup_icon,true);motion(icon_mouse,true);await frames(2);button(icon_mouse,false);await frames(3)
 assert(runtime.outside and host.minimized and runtime._desktop_hit_distance(host.desktop.buttons[0].get_global_rect().get_center())<=32.)
 tap(KEY_E);await frames(4);assert(not host.minimized and not paused and runtime.outside)
 var pickup:Vector2=runtime.outer_point-Vector2(0.,maxf(10.,runtime.margins.y*.45))
 var inside_point:Vector2=host.game_rect().get_center()-Vector2(0.,35.)
 motion(pickup);button(pickup,true);motion(inside_point,true);await frames(3);assert(runtime.drag_held and runtime.outside)
 button(inside_point,false);await frames(4)
 assert(not runtime.drag_held and not runtime.outside and w.girl==model and w.player.get_rid()==rid and runtime.last_return=="DRAG")
 await screenshot("07-cursor-back")
 # A canceled pointer release must restore the one actor without a clone.
 from=outer(g.self_hack.bounds().get_center());motion(from);button(from,true);motion(to,true);await frames(3)
 assert(runtime.drag_held and runtime.outside)
 var canceled:=InputEventMouseButton.new();canceled.position=to;canceled.button_index=MOUSE_BUTTON_LEFT;canceled.pressed=false;canceled.canceled=true;root.push_input(canceled,true);await frames(4)
 assert(not runtime.outside and runtime.last_return=="DRAG_CANCEL" and w.girl==model and w.player.get_rid()==rid)
 DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS actual original desktop tear entry, white meta test space and reverse tear return with same original actor ",hz)
 quit()
