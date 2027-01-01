extends "res://qa/direct_hack_3d.gd"
const Session=preload("res://shell/session_3d.tscn")
const LakeStage=preload("res://world/lake_stage.gd")
var host:Control
func outer(at:Vector2)->Vector2:return host.frame.position+at
func real_click(at:Vector2):click(outer(at))
func title_point()->Vector2:return host.title_bar.global_position+Vector2(210,15)
func set_luna(px:Vector2):
 var at:=Stage.ground_point(px);at.y=w.stage.height_at(Vector2(at.x,at.z),-4.)
 assert(w.stage.is_walkable(at) and not w.stage.in_water(at))
 g.spatial_wand._move_player(at+Vector3.UP*.04)
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 proof=OS.get_environment("LUNA_KNOCKDOWN_PROOF")
 host=Session.instantiate();host.preferences_path="user://window_down_qa_%s.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 root.add_child(host);current_scene=host;await frames(hz/2)
 w=host.world;g=w.gameplay;ui=g.hud;p=g.pockets
 # Repeat-route fixture: knowledge only, never grants cursor authority.
 g.direct_hack.discoveries.cursor=true;g.direct_hack.discoveries.interface=true
 for b:RigidBody3D in g.foxes.values():b.capture()
 var rid:RID=w.player.get_rid();var model:Node3D=w.girl;var hp:float=g.health
 set_luna(Vector2(640,455));await frames(hz/2)
 assert(host.set_display_mode("WINDOWED"));await frames(3)
 var d:Node=g.direct_hack;face(Vector3.RIGHT);var o:Vector2=w.camera.unproject_position(w.player.global_position+Vector3.UP*.12)
 motion(outer(o+Vector2(d._screen_reach()*.7,0.)));await frames(2);key(KEY_E,true);await frames(ceili(hz*3.15));key(KEY_E,false)
 assert(ui.editor.visible and ui.editor.id=="PLAYER_CURSOR")
 real_click(ui.editor.controls.WINDOW_LIMIT.get_global_rect().get_center());await frames(2)
 real_click(ui.editor.global_position+Vector2(226,ui.editor.size.y-41));await frames(3)
 assert(host.desktop_unlocked())
 set_luna(Vector2(640,455));tap(KEY_2);await frames(hz)
 var state=w.window_slide.knockdown
 var original_height:float=w.collider.shape.height
 await screenshot("01-standing")
 # Actual title drag and abrupt stop; strong physical shear should initiate
 # authored F6-length fall rather than a static rotation of the model.
 var start:=title_point();motion(start);button(start,true);motion(start-Vector2(125,0),true);await frames(1)
 assert(state.active() and state.balance>86.,str([state.active(),state.balance,w.window_slide.velocity,host.window_inertia.last_world_jolt]))
 var side:float=state.side;var yaw:float=state.yaw
 button(start-Vector2(125,0),false)
 await frames(ceili(hz*.14));assert(state.active() and state.age>.1)
 await screenshot("02-articulated-fall")
 await frames(ceili(hz*.22))
 assert(state.active() and state.pose_weights().x>.95 and absf(w.girl.rotation.z)<.001 and absf(w.girl.rotation.x)<.001)
 var pelvis_id:int=w.girl.joints.Pelvis
 var rot:Quaternion=w.girl.rig.get_bone_pose_rotation(pelvis_id)
 var floor_y:float=w.girl.knockdown_contact_y()
 assert((rot*Vector3.UP).y<.25 and floor_y>=-.025 and floor_y<.065,str([rot.get_euler(),floor_y,w.girl.rig.get_bone_pose_position(pelvis_id)]))
 var pelvis_world:Vector3=w.girl.rig.to_global(w.girl.rig.get_bone_global_pose(pelvis_id).origin)
 var head_world:Vector3=w.girl.rig.to_global(w.girl.rig.get_bone_global_pose(w.girl.joints.Head).origin)
 var projected:Vector2=w.camera.unproject_position(head_world)-w.camera.unproject_position(pelvis_world)
 assert(absf(projected.x)>12. and absf(projected.x)>absf(projected.y)*1.3,str(projected))
 assert(w.player.get_rid()==rid and w.girl==model and is_equal_approx(w.collider.shape.height,original_height) and g.health==hp and not g.world_history.restore_core._quiet())
 await screenshot("03-grounded-side-pose")
 # While prone, ordinary movement and jump/cast commands cannot make a
 # second action. Existing physical momentum remains valid and decays.
 var previous:Vector3=w.player.global_position;var vel:Vector3=w.window_slide.velocity
 Input.action_press("walk_right");tap(KEY_SPACE);await frames(ceili(hz*.16));Input.action_release("walk_right")
 assert(state.active() and w.player.is_on_floor() and w.player.velocity.y<=.1 and g.health==hp and w.player.global_position.distance_to(previous)<vel.length()*.20+.055,str([previous,w.player.global_position,vel]))
 # A sharp reverse while rising prolongs the same direction of fall.
 for i in hz*2:
  if state.active() and state.remaining<.25:break
  await frames(1)
 assert(state.active() and state.remaining<.25 and state.remaining>0.)
 await screenshot("04-getting-up")
 start=title_point();motion(start);button(start,true);motion(start+Vector2(115,0),true);await frames(1)
 assert(state.active() and state.remaining>=.65 and state.side==side and state.yaw==yaw,str([state.remaining,state.side,side]))
 button(start+Vector2(115,0),false);await frames(hz*2)
 assert(not state.active() and not w.window_slide.active() and absf(w.girl.rig.get_bone_pose_rotation(pelvis_id).get_euler().z)<.01 and w.player.get_rid()==rid and g.health==hp)
 await screenshot("05-recovered-upright")
 var recovered:Vector3=w.player.global_position
 Input.action_press("walk_right");await frames(ceili(hz*.24));Input.action_release("walk_right");await frames(hz/2)
 assert(w.player.global_position.x>recovered.x+.08)
 # Same real clone, same animation state driven by the very same law.
 g.select_tool("compass");w.player.position=w.lake.gate_point()+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 tap(KEY_E);await frames(hz/2);assert(w.lake.inside)
 g.select_tool("wand");await frames(3)
 g.spatial_wand._move_player(LakeStage.ground_point(Vector2(620,LakeStage.shore_y(620)-38.))+Vector3.UP*.03);await frames(hz)
 assert(not w.lake.clones.is_empty())
 var clone:CharacterBody3D=w.lake.clones.values()[0];var clone_rid:RID=clone.get_rid()
 g.spatial_wand._move_player(LakeStage.ground_point(Vector2(620.,655.))+Vector3.UP*.04)
 clone.global_position=LakeStage.ground_point(Vector2(820.,655.))+Vector3.UP*.05;clone.velocity=Vector3.ZERO;clone.action="ROAM";clone.ai_enabled=false;clone.girl.reset_motion()
 await frames(hz/2)
 start=title_point();motion(start);button(start,true);motion(start-Vector2(100,0),true);await frames(1);button(start-Vector2(100,0),false)
 assert(state.active() and clone.window_slide.knockdown.active(),str([state.active(),clone.window_slide.knockdown.active()]))
 await frames(ceili(hz*.4))
 assert(state.active() and clone.window_slide.knockdown.active() and clone.girl.knockdown_contact_y()>=-.025 and clone.get_rid()==clone_rid)
 await screenshot("06-clone-and-luna-fallen")
 await frames(hz*2);assert(not state.active() and not clone.window_slide.knockdown.active() and clone.get_rid()==clone_rid and w.player.get_rid()==rid)
 DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS actual strong window shear, original F6 fall/ground/recovery timing, articulated original rig, no ground clipping, controls guarded, reversals, same real Luna and clone RID ",hz)
 quit()
