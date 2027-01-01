extends "res://qa/direct_hack_3d.gd"
const Session=preload("res://shell/session_3d.tscn")
var host:Control
func outer(at:Vector2)->Vector2:return host.frame.position+at
func real_click(at:Vector2):click(outer(at))
func title_point()->Vector2:return host.title_bar.global_position+Vector2(210,15)
func set_luna(px:Vector2):
 var at:=Stage.ground_point(px);at.y=w.stage.height_at(Vector2(at.x,at.z),-4.)
 assert(w.stage.is_walkable(at) and not w.stage.in_water(at));g.spatial_wand._move_player(at+Vector3.UP*.04)
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_FAUNA_DOWN_PROOF")
 host=Session.instantiate();host.preferences_path="user://fauna_down_reel_%s.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 root.add_child(host);current_scene=host;await frames(hz/2)
 w=host.world;g=w.gameplay;ui=g.hud;p=g.pockets
 # Repeat-route fixture: knowledge only, never grants cursor authority.
 g.direct_hack.discoveries.cursor=true;g.direct_hack.discoveries.interface=true
 for b:RigidBody3D in g.foxes.values():b.capture()
 set_luna(Vector2(640,475));assert(host.set_display_mode("WINDOWED"));await frames(hz/2)
 face(Vector3.RIGHT);var o:Vector2=w.camera.unproject_position(w.player.global_position+Vector3.UP*.12)
 motion(outer(o+Vector2(g.direct_hack._screen_reach()*.7,0.)));await frames(3);key(KEY_E,true);await frames(ceili(hz*3.15));key(KEY_E,false);assert(ui.editor.visible and ui.editor.id=="PLAYER_CURSOR")
 real_click(ui.editor.controls.WINDOW_LIMIT.get_global_rect().get_center());await frames(2)
 real_click(ui.editor.global_position+Vector2(226,ui.editor.size.y-41));await frames(3);assert(host.desktop_unlocked())
 var creatures:Array[RigidBody3D]=[];var rids:Array[RID]=[];var healths:Array[int]=[]
 var positions:Dictionary={"fox":Vector2(535.,435.),"turtle":Vector2(680.,425.),"axolotl":Vector2(785.,490.)}
 for b:RigidBody3D in g.foxes.values():
  var at:=Stage.ground_point(positions[b.species]);at.y=w.stage.height_at(Vector2(at.x,at.z),-4.)
  assert(w.stage.is_walkable(at) and not w.stage.in_water(at) and b.release_at(at),str([b.species,at]))
  assert(b.apply_changes({"ai_enabled":false,"mass":.65}))
  creatures.append(b);rids.append(b.get_rid());healths.append(b.hp)
 tap(KEY_2);await frames(hz)
 var reel:=OS.get_environment("LUNA_FAUNA_DOWN_REEL")
 if reel.is_empty() or DisplayServer.get_name()=="headless":quit(1);return
 DirAccess.make_dir_recursive_absolute(reel)
 var start:=title_point();motion(start)
 var fallen:=false;var risen:=false
 for i in 45:
  if i==2:button(start,true);motion(start-Vector2(120,0),true)
  if i==3:button(start-Vector2(120,0),false)
  await frames(1);await RenderingServer.frame_post_draw
  if creatures.all(func(b):return b.window_knockdown.active() and b.window_knockdown.pose_weights().x>.95):fallen=true
  if fallen and creatures.all(func(b):return not b.window_knockdown.active()):risen=true
  assert(root.get_texture().get_image().save_png(reel.path_join("%04d.png"%i))==OK)
 assert(fallen and risen)
 DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS 45 actual native consecutive samples of three physical fauna falls and recovery");quit()
