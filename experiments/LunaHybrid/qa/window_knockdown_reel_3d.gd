extends "res://qa/direct_hack_3d.gd"
## Native frame-by-frame audit of the actual title drag and same rig.
## Not a rendered animation stand-in. The game state proceeds through
## its own physical ticks, collision and input.
const Session=preload("res://shell/session_3d.tscn")
var host:Control
func outer(at:Vector2)->Vector2:return host.frame.position+at
func real_click(at:Vector2):click(outer(at))
func test():
 hz=30;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 var reel:=OS.get_environment("LUNA_KNOCKDOWN_REEL")
 if reel.is_empty() or DisplayServer.get_name()=="headless":quit(1);return
 DirAccess.make_dir_recursive_absolute(reel)
 host=Session.instantiate();host.preferences_path="user://window_down_reel.cfg";DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 root.add_child(host);current_scene=host;await frames(hz/2)
 w=host.world;g=w.gameplay;ui=g.hud;p=g.pockets
 # Repeat-route fixture: knowledge only, never grants cursor authority.
 g.direct_hack.discoveries.cursor=true;g.direct_hack.discoveries.interface=true
 for b:RigidBody3D in g.foxes.values():b.capture()
 g.spatial_wand._move_player(Stage.ground_point(Vector2(640,455))+Vector3.UP*.04);await frames(hz/2)
 assert(host.set_display_mode("WINDOWED"));await frames(3)
 var d:Node=g.direct_hack;face(Vector3.RIGHT);var o:Vector2=w.camera.unproject_position(w.player.global_position+Vector3.UP*.12)
 motion(outer(o+Vector2(d._screen_reach()*.7,0.)));await frames(2);key(KEY_E,true);await frames(ceili(hz*3.15));key(KEY_E,false)
 assert(ui.editor.visible and ui.editor.id=="PLAYER_CURSOR")
 real_click(ui.editor.controls.WINDOW_LIMIT.get_global_rect().get_center());await frames(2)
 real_click(ui.editor.global_position+Vector2(226,ui.editor.size.y-41));await frames(3)
 assert(host.desktop_unlocked())
 g.spatial_wand._move_player(Stage.ground_point(Vector2(640,455))+Vector3.UP*.04);tap(KEY_2);await frames(hz)
 var state=w.window_slide.knockdown;var saw_ground:=false;var saw_rise:=false
 var start:Vector2=host.title_bar.global_position+Vector2(210,15);motion(start)
 for i in 45:
  if i==2:button(start,true);motion(start-Vector2(125,0),true)
  if i==3:button(start-Vector2(125,0),false)
  await frames(1)
  await RenderingServer.frame_post_draw
  if state.active() and state.pose_weights().x>.95:saw_ground=true
  if state.active() and state.remaining<state.RISE:saw_rise=true
  assert(root.get_texture().get_image().save_png(reel.path_join("%04d.png"%i))==OK)
 assert(saw_ground and saw_rise and not state.active(),str([saw_ground,saw_rise,state.remaining]))
 DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS 45 actual native consecutive samples of physical knockdown, ground and recovery")
 quit()
