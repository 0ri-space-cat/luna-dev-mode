extends "res://qa/direct_hack_3d.gd"
const Session=preload("res://shell/session_3d.tscn")
var host:Control
func outer(at:Vector2)->Vector2:return host.frame.position+at
func real_click(at:Vector2):click(outer(at))
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 proof=OS.get_environment("LUNA_SHELL_PROOF")
 host=Session.instantiate();host.preferences_path="user://shell_test_%s.cfg"%hz
 DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 root.add_child(host);current_scene=host;await frames(hz/2)
 w=host.world;g=w.gameplay;ui=g.hud;p=g.pockets
 # Repeat-route fixture: knowledge only, never grants cursor authority.
 g.direct_hack.discoveries.cursor=true;g.direct_hack.discoveries.interface=true
 var d:Node=g.direct_hack;var rid:RID=w.player.get_rid();var mode:int=root.mode
 assert(host.frame.size==Vector2(1280,720) and host.game_viewport.size==Vector2i(1280,720),str([host.frame.size,host.game_viewport.size]))
 assert(d.flags.WINDOW_LIMIT and not host.desktop_unlocked() and host.display_mode=="FULLSCREEN")
 for b:RigidBody3D in g.foxes.values():b.capture()
 await screenshot("01-fullscreen")
 # One ordinary real input should open the game menu, not two toggles.
 tap(KEY_ESCAPE);await frames(3);assert(paused and ui.pause_menu.visible)
 var settings:Button=ui.pause_menu._buttons[1];assert(settings.text=="Настройки")
 real_click(settings.get_global_rect().get_center());await frames(3)
 assert(ui.pause_menu._settings)
 var display:Button=ui.pause_menu._buttons[0]
 real_click(display.get_global_rect().get_center());await frames(3)
 assert(host.display_mode=="WINDOWED" and root.mode==mode and paused and ui.pause_menu.visible,str([host.display_mode,root.mode,paused,ui.pause_menu.visible]))
 assert(host.game_viewport.size==Vector2i(host.frame.size) and host.frame.size.x<1280.)
 tap(KEY_ESCAPE);await frames(3);assert(paused and not ui.pause_menu._settings)
 tap(KEY_ESCAPE);await frames(3);assert(not paused and not ui.pause_menu.visible)
 await screenshot("02-windowed-locked")
 var pos:Vector2=Vector2(70,170)
 motion(pos);await frames(3);assert(host.cursor_clipped, str(host.clipped_pointer))
 click(host.desktop.tabs[0].get_global_rect().get_center());await frames(3);assert(not host.desktop.is_menu_open())
 click(host.window_buttons[1].get_global_rect().get_center());await frames(3);assert(not host.minimized)
 motion(host.frame.position+Vector2(410,240));await frames(2)
 assert(not host.cursor_clipped and g.mouse_pos.distance_to(Vector2(410,240))<1.,str(g.mouse_pos))
 # Local real in-world cursor hack; screen geometry is the child's viewport.
 w.player.position=Stage.ground_point(Vector2(810.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 face(Vector3.RIGHT);var o:Vector2=w.camera.unproject_position(w.player.global_position+Vector3.UP*.12)
 motion(outer(o+Vector2(d._screen_reach()*.7,0.)));await frames(3);assert(d._cursor_near(),str([g.mouse_pos,o,d._screen_reach()]))
 key(KEY_E,true);await frames(ceili(hz*3.15));key(KEY_E,false);assert(ui.editor.visible and ui.editor.id=="PLAYER_CURSOR",str([d.pending,ui.editor.id]))
 assert(ui.editor.controls.has("WINDOW_LIMIT") and d.flags.WINDOW_LIMIT)
 var flag:CheckButton=ui.editor.controls["WINDOW_LIMIT"];var scroll:ScrollContainer=ui.editor._scroll
 scroll.scroll_vertical=maxi(0,roundi(flag.get_parent().position.y-scroll.size.y*.42));await process_frame
 await screenshot("03-window-limit-editor")
 real_click(flag.get_global_rect().get_center());await frames(2)
 assert(not flag.button_pressed)
 real_click(ui.editor.global_position+Vector2(226,ui.editor.size.y-41));await frames(4)
 assert(not ui.editor.visible and not d.flags.WINDOW_LIMIT and host.desktop_unlocked())
 motion(Vector2(70,170));await frames(2);assert(not host.cursor_clipped)
 # Real title drag changes virtual window and may impart physical inertia.
 # Resize itself must never impart a new window impulse or change OS mode.
 var start:Vector2=host.title_bar.position+Vector2(200,15);var old:Vector2=host.frame.position;var base:Vector3=w.player.global_position;var jolt_count:int=host.window_inertia.applied_count
 motion(start);button(start,true);motion(start-Vector2(80,25),true);await frames(2);button(start-Vector2(80,25),false);await frames(2)
 assert(host.frame.position.distance_to(old)>30. and w.player.get_rid()==rid and host.window_inertia.applied_count>jolt_count and w.player.global_position.distance_to(base)<1.5,str([old,host.frame.position,base,w.player.global_position]))
 await frames(hz*2);jolt_count=host.window_inertia.applied_count
 var extent:Vector2=host.frame.size;start=host.resize_handle.get_global_rect().get_center()
 motion(start);button(start,true);motion(start-Vector2(100,50),true);await frames(2);button(start-Vector2(100,50),false);await frames(4)
 assert(host.frame.size.x<extent.x-50. and host.game_viewport.size==Vector2i(host.frame.size) and host.window_inertia.applied_count==jolt_count)
 motion(outer(Vector2(320,220)));await frames(2);assert(g.mouse_pos.distance_to(Vector2(320,220))<1.,str(g.mouse_pos))
 await screenshot("04-window-moved-resized")
 # Minimize is real suspension preserving the world and original state.
 click(host.window_buttons[1].get_global_rect().get_center());await frames(3)
 assert(host.minimized and paused and not host.frame.visible)
 var seconds:float=g.world_clock.world_seconds
 await frames(hz/2);assert(is_equal_approx(g.world_clock.world_seconds,seconds))
 await screenshot("05-minimized")
 click(host.desktop.buttons[0].get_global_rect().get_center());await frames(3)
 assert(not host.minimized and not paused and host.frame.visible and w.player.get_rid()==rid)
 click(host.desktop.tabs[1].get_global_rect().get_center());await frames(3);assert(host.desktop.is_menu_open() and paused)
 await screenshot("06-desktop-menu")
 tap(KEY_ESCAPE);await frames(3);assert(not host.desktop.is_menu_open() and not paused)
 click(host.window_buttons[2].get_global_rect().get_center());await frames(3)
 assert(host.display_mode=="FULLSCREEN" and root.mode==mode and host.frame.position==Vector2.ZERO and host.game_viewport.size==Vector2i(1280,720))
 assert(w.player.get_rid()==rid and not d.flags.WINDOW_LIMIT)
 assert(host.set_display_mode("WINDOWED"));await frames(2)
 var token:String=g.wands.hack_wand_token();g.wands.modes[token]="PLAYFUL";await frames(3);assert(not host.desktop_unlocked())
 motion(Vector2(70,170));await frames(2);assert(host.cursor_clipped)
 g.wands.modes[token]="DEVELOPER";await frames(3)
 assert(host.desktop_unlocked())
 assert(preload("res://shell/display_preferences_3d.gd").read_mode(host.preferences_path)=="WINDOWED")
 DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS actual virtual window and real 3D world input, local cursor hack, move resize minimize restore same RID, no system window change ",hz)
 quit()
