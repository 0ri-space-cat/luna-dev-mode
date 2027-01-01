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
func release_at_px(b:RigidBody3D,px:Vector2):
 var at:=Stage.ground_point(px);at.y=w.stage.height_at(Vector2(at.x,at.z),-4.)
 assert(w.stage.is_walkable(at) and not w.stage.in_water(at) and b.release_at(at),str([b.species,px,at]))
 assert(b.apply_changes({"ai_enabled":false}))
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 proof=OS.get_environment("LUNA_WINDOW_INERTIA_PROOF")
 host=Session.instantiate();host.preferences_path="user://window_inertia_qa_%s.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 root.add_child(host);current_scene=host;await frames(hz/2)
 w=host.world;g=w.gameplay;ui=g.hud;p=g.pockets
 # Repeat-route fixture: knowledge only, never grants cursor authority.
 g.direct_hack.discoveries.cursor=true;g.direct_hack.discoveries.interface=true
 var d:Node=g.direct_hack;var inertia=host.window_inertia
 var luna_rid:RID=w.player.get_rid();var luna_model:Node3D=w.girl;var hp:float=g.health
 var system_mode:int=root.mode
 var fox:RigidBody3D
 var turtle:RigidBody3D
 var axo:RigidBody3D
 for b:RigidBody3D in g.foxes.values():
  b.capture()
  match b.species:
   "fox":fox=b
   "turtle":turtle=b
   "axolotl":axo=b
 assert(is_instance_valid(fox) and is_instance_valid(turtle) and is_instance_valid(axo))
 var fox_rid:RID=fox.get_rid();var turtle_rid:RID=turtle.get_rid();var axo_rid:RID=axo.get_rid()
 var stored_donut:RigidBody3D=p.records.DONUT.body;var stored_rid:RID=stored_donut.get_rid();var stored_at:Vector3=stored_donut.global_position
 set_luna(Vector2(640,455));await frames(hz/2)
 assert(host.set_display_mode("WINDOWED"));await frames(3)
 var start:=title_point();var window_before:Vector2=host.frame.position
 motion(start);button(start,true);motion(start-Vector2(90,0),true);await frames(2);button(start-Vector2(90,0),false);await frames(2)
 assert(d.flags.WINDOW_LIMIT and host.frame.position==window_before and inertia.applied_count==0)
 # Actual local cursor editor and its independent original WINDOW_LIMIT flag.
 face(Vector3.RIGHT);var o:Vector2=w.camera.unproject_position(w.player.global_position+Vector3.UP*.12)
 motion(outer(o+Vector2(d._screen_reach()*.7,0.)));await frames(3);key(KEY_E,true);await frames(ceili(hz*3.15));key(KEY_E,false)
 assert(ui.editor.visible and ui.editor.id=="PLAYER_CURSOR")
 real_click(ui.editor.controls.WINDOW_LIMIT.get_global_rect().get_center());await frames(2)
 real_click(ui.editor.global_position+Vector2(226,ui.editor.size.y-41));await frames(3)
 assert(host.desktop_unlocked() and not d.flags.WINDOW_LIMIT and not d.flags.HACK_VIA_CURSOR)
 # Actual recoverable bodies; same model and physical identity, distinct
 # real masses and one anchored-by-custody creature.
 release_at_px(fox,Vector2(560,435))
 release_at_px(turtle,Vector2(720,435))
 assert(fox.apply_changes({"mass":.65}) and turtle.apply_changes({"mass":4.}))
 assert(w.stage.is_walkable(w.player.global_position))
 var food_at:Vector3=w.player.global_position+Vector3(.6,0.,.65);food_at.y=w.stage.height_at(Vector2(food_at.x,food_at.z),-4.)
 assert(p.create_consumable("QA_LOOSE_WINDOW_DONUT","food",[],-1,food_at,3))
 var loose:RigidBody3D=p.records.QA_LOOSE_WINDOW_DONUT.body
 var loose_rid:RID=loose.get_rid()
 var tool_at:Vector3=w.player.global_position+Vector3(-.6,0.,.65);tool_at.y=w.stage.height_at(Vector2(tool_at.x,tool_at.z),-4.)
 assert(g.inventory.drop_at_screen("remote",w.camera.unproject_position(tool_at)))
 var remote:RigidBody3D=g.inventory.records.remote.body;var remote_rid:RID=remote.get_rid()
 await frames(hz*2)
 var origin:Vector3=w.player.global_position;var fox_at:Vector3=fox.global_position;var turtle_at:Vector3=turtle.global_position
 var fox_hp:int=fox.hp;var turtle_hp:int=turtle.hp
 assert(w.player.is_on_floor() and fox.grounded and turtle.grounded and fox.sim_velocity().length()<.12 and turtle.sim_velocity().length()<.12)
 assert(inertia.applied_count==0)
 await screenshot("01-pre-jolt-real-bodies")
 # Move left one real step. World velocity must point the opposite way,
 # while the original camera remains entirely driven by actual world bodies.
 start=title_point()
 motion(start);button(start,true);motion(start-Vector2(90.,0.),true)
 await frames(1)
 assert(inertia.applied_count>0 and inertia.last_world_jolt.x>.08 and absf(inertia.last_world_jolt.z)<.025,str([inertia.last_world_jolt,inertia.applied_count]))
 assert(w.window_slide.active() and w.player.velocity.x>.05,str([w.window_slide.velocity,w.player.velocity]))
 assert(fox.window_brace.x>turtle.window_brace.x and turtle.window_brace.x>0.,str([fox.window_brace,turtle.window_brace]))
 # The rigid solver applies queued impulses on the next integration.
 # Continue the same physical drag (not a synthetic force) for that tick.
 motion(start-Vector2(140.,0.),true);await frames(1)
 assert(fox.sim_velocity().x>0. and turtle.sim_velocity().x>0. and remote.linear_velocity.x>0. and loose.linear_velocity.x>0.,str([fox.sim_velocity(),turtle.sim_velocity(),loose.linear_velocity,remote.linear_velocity]))
 assert(w.player.global_position.x>=origin.x and not g.world_history.restore_core._quiet())
 assert(axo.stored and axo.freeze and axo.linear_velocity.is_zero_approx() and stored_donut.freeze and stored_donut.global_position==stored_at)
 await screenshot("02-active-jolt-real-rigs")
 # A rapid reversal is a genuine counter impulse, not a frame animation.
 motion(start-Vector2(8.,0.),true);await frames(1)
 assert(inertia.last_world_jolt.x<-.08,str(inertia.last_world_jolt))
 await screenshot("03-reverse-jolt")
 button(start-Vector2(8.,0.),false);await frames(hz*2)
 assert(not w.window_slide.active() and not inertia.active())
 assert(w.player.get_rid()==luna_rid and w.girl==luna_model and fox.get_rid()==fox_rid and turtle.get_rid()==turtle_rid and axo.get_rid()==axo_rid and loose.get_rid()==loose_rid and remote.get_rid()==remote_rid and stored_donut.get_rid()==stored_rid)
 assert(g.health==hp and fox.hp==fox_hp and turtle.hp==turtle_hp and p.portions("QA_LOOSE_WINDOW_DONUT")==3 and p.records.QA_LOOSE_WINDOW_DONUT.slot==-1 and not g.inventory.carried("remote"))
 assert(fox.global_position.distance_to(fox_at)>.005 and turtle.global_position.distance_to(turtle_at)>.005)
 await screenshot("04-recovered-same-bodies")
 # A real wall clips the external velocity in the ordinary sweep.
 # It must not be possible to enter it or store a hidden push.
 set_luna(Vector2(640,455));await frames(hz/2)
 origin=w.player.global_position
 var wall:=StaticBody3D.new();wall.collision_layer=8;wall.collision_mask=0;w.add_child(wall)
 var box:=BoxShape3D.new();box.size=Vector3(.12,1.2,1.5)
 var cs:=CollisionShape3D.new();cs.shape=box;wall.add_child(cs)
 var radius:float=w.collider.shape.radius
 wall.global_position=origin+Vector3(radius+.12,.6,0.)
 await frames(3)
 start=title_point();motion(start);button(start,true);motion(start-Vector2(90,0),true);await frames(1)
 motion(start-Vector2(140,0),true);await frames(2)
 assert(w.player.global_position.x<=wall.global_position.x-box.size.x*.5-radius+.09,str([w.player.global_position,wall.global_position,radius]))
 button(start-Vector2(140,0),false);await frames(hz*2)
 assert(not w.window_slide.active() and w.player.get_rid()==luna_rid)
 wall.queue_free();await frames(3)
 origin=w.player.global_position;Input.action_press("walk_right");await frames(ceili(hz*.25));Input.action_release("walk_right");await frames(hz/2)
 assert(w.player.global_position.x>origin.x+.08)
 # Resize + programmatic window arrangements have no jolt or hidden debt.
 var count:int=inertia.applied_count;start=host.resize_handle.get_global_rect().get_center()
 motion(start);button(start,true);motion(start-Vector2(100,50),true);await frames(3);button(start-Vector2(100,50),false);await frames(5)
 assert(inertia.applied_count==count and not w.window_slide.active() and root.mode==system_mode)
 assert(host.set_display_mode("FULLSCREEN"));await frames(3);assert(host.set_display_mode("WINDOWED"));await frames(3)
 assert(inertia.applied_count==count)
 # A pending title move is discarded on real focus-loss, rather than
 # replaying an impulse later when authority/focus returns.
 start=title_point();motion(start);button(start,true);motion(start-Vector2(70.,0.),true)
 host.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
 await frames(3);button(start-Vector2(70,0),false);await frames(3)
 assert(inertia.applied_count==count and not inertia.active())
 # Physical gate into the lake, spawn a real clone from deep water, move
 # it to the dry bank through its actual CharacterBody fixture and jolt.
 g.select_tool("compass");w.player.position=w.lake.gate_point()+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 tap(KEY_E);await frames(hz/2);assert(w.lake.inside)
 g.select_tool("wand");await frames(3)
 var x:=620.
 g.spatial_wand._move_player(LakeStage.ground_point(Vector2(x,LakeStage.shore_y(x)-38.))+Vector3.UP*.03)
 await frames(hz)
 assert(not w.lake.clones.is_empty())
 var clone:CharacterBody3D=w.lake.clones.values()[0];var clone_rid:RID=clone.get_rid()
 g.spatial_wand._move_player(LakeStage.ground_point(Vector2(640.,650.))+Vector3.UP*.04)
 clone.global_position=LakeStage.ground_point(Vector2(780.,650.))+Vector3.UP*.05;clone.velocity=Vector3.ZERO;clone.action="ROAM";clone.ai_enabled=false;clone.girl.reset_motion()
 await frames(hz/2)
 assert(clone.is_on_floor() and w.player.is_on_floor())
 var clone_at:Vector3=clone.global_position;var meadow_fox_pos:Vector3=fox.global_position
 start=title_point();motion(start);button(start,true);motion(start+Vector2(80.,0.),true);await frames(1)
 assert(clone.window_slide.active() and clone.velocity.x<0. and w.window_slide.active(),str([clone.window_slide.velocity,clone.velocity,w.window_slide.velocity]))
 assert(fox.global_position.distance_to(meadow_fox_pos)<.015 and fox.window_brace.is_zero_approx())
 await screenshot("05-lake-same-clone-and-luna")
 button(start+Vector2(80,0),false);await frames(hz*2)
 assert(w.lake.clones.has(clone.entity_id) and clone.get_rid()==clone_rid and w.player.get_rid()==luna_rid and clone.global_position.distance_to(clone_at)>.005)
 DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS actual window momentum, real 3D ground-plane impulse, mass, living/loose/custody, reverse and recovery, focus/resize guards, lake clone same RID and no HP damage ",hz)
 quit()
