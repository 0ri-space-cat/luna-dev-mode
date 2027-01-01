extends "res://qa/direct_hack_3d.gd"
const Session=preload("res://shell/session_3d.tscn")
const Fall=preload("res://alpha2d/scripts/meadows/meadow_knockdown.gd")
var host:Control
var native:=false
func save_frame(folder:String,index:int):
 if not native:return
 await RenderingServer.frame_post_draw
 DirAccess.make_dir_recursive_absolute(proof.path_join(folder))
 assert(root.get_texture().get_image().save_png(proof.path_join(folder).path_join("%04d.png"%index))==OK)
func drag_smooth(start:Vector2,sign_value:float):
 motion(start);button(start,true)
 for i in range(1,13):
  motion(start+Vector2(sign_value*float(i),0.),true);await frames(1)
 button(start+Vector2(sign_value*12.,0.),false);await frames(hz/2)
func set_luna(px:Vector2):
 var at:=Stage.ground_point(px);at.y=w.stage.height_at(Vector2(at.x,at.z),-4.);g.spatial_wand._move_player(at+Vector3.UP*.04)
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_SHAKE_BOTH_PROOF");native=not proof.is_empty() and DisplayServer.get_name()!="headless"
 host=Session.instantiate();host.meadow_cat_enabled=true;host.preferences_path="user://window_shake_both_%d.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;await frames(hz/2)
 w=host.world;g=w.gameplay;ui=g.hud;p=g.pockets
 assert(host.set_display_mode("WINDOWED"));g.direct_hack.flags.WINDOW_LIMIT=false;g.direct_hack.flags.DRAG_PLAYER=true;await frames(4)
 assert(host.desktop_unlocked())
 var fox:RigidBody3D
 for b:RigidBody3D in g.foxes.values():
  b.capture()
  if b.species=="fox":fox=b
 set_luna(Vector2(640,455));await frames(hz/3)
 await move_fox(fox,Stage.ground_point(Vector2(745,435)))
 fox.record.set_parameter("ai_enabled",false);fox.record.set_parameter("behavior_mode","IDLE");await frames(hz)
 var luna_id:RID=w.player.get_rid();var fox_id:RID=fox.get_rid();var pos:Vector3=w.player.global_position;var fp:Vector3=fox.global_position;var window_before:Vector2=host.frame.position
 var start:Vector2=host.title_bar.global_position+Vector2(210,15)
 await drag_smooth(start,-1.)
 assert(host.frame.position.distance_to(window_before)>8. and w.player.global_position.distance_to(pos)<.02 and fox.global_position.distance_to(fp)<.025 and not w.window_slide.knockdown.active() and not fox.window_knockdown.active(),str([host.frame.position,window_before,w.player.global_position,pos,fox.global_position,fp]))
 await screenshot("01-3d-ordinary-safe")
 start=host.title_bar.global_position+Vector2(210,15);motion(start)
 var knocked_luna:=false;var knocked_fox:=false;var fx_luna:=false;var fx_fox:=false
 for i in ceili(hz*1.65):
  if i==1:button(start,true);motion(start-Vector2(125,0),true)
  if i==2:motion(start+Vector2(30,0),true)
  if i==3:motion(start-Vector2(115,0),true)
  if i==4:button(start-Vector2(115,0),false)
  await frames(1)
  if w.window_slide.knockdown.active():knocked_luna=true
  if fox.window_knockdown.active():knocked_fox=true
  var dizzy:Node3D=host.window_inertia.dizzy
  if is_instance_valid(dizzy):
   if dizzy.rows.has("luna") and dizzy.rows.luna.root.visible:fx_luna=true
   if dizzy.rows.has(fox.entity_id) and dizzy.rows[fox.entity_id].root.visible:fx_fox=true
  if hz==30:await save_frame("reel-3d",i)
  if i==ceili(hz*.47):await screenshot("02-3d-strong-shake")
 assert(knocked_luna and knocked_fox and fx_luna and fx_fox,str([knocked_luna,knocked_fox,fx_luna,fx_fox,w.window_slide.knockdown.balance,fox.window_knockdown.balance]))
 await frames(hz)
 assert(not w.window_slide.knockdown.active() and not fox.window_knockdown.active() and w.player.get_rid()==luna_id and fox.get_rid()==fox_id)
 # Open the actual Alpha via its real desktop and original latent actor.
 var a:RefCounted=host.alpha;click(a.trash.get_global_rect().get_center());await frames(3);click(a.app.get_global_rect().get_center());await frames(6);assert(a.scene.prepared and a.window.visible)
 var f:RefCounted=host.frame_runtime;f.solid=false
 assert(f.depart(Vector2(90,650),w.player.global_position,"TEST"))
 assert(a.begin_entry("WALK",a.content_rect().get_center()))
 await frames(hz);assert(a.scene.active and not a.scene.external_hold)
 var s:Node=a.scene;var af:Node=s._fox;af.set_parameter("behavior_mode","IDLE");af.set_parameter("ai_enabled",true)
 af.position=s.actor.position+Vector2(85.,0);assert(af.motion.start_on_safe_support(af.position,0.,s._surfaces));await frames(hz/2)
 var ap:Vector2=s.actor.position;var afp:Vector2=af.position;var apos:Vector2=a.window.position
 start=a.window.position+Vector2(210.,15.);await drag_smooth(start,1.)
 assert(a.window.position.distance_to(apos)>8. and s.actor.position.distance_to(ap)<.25 and af.position.distance_to(afp)<.25 and not Fall.active(s.actor) and not Fall.active(af),str([a.window.position,apos,s.actor.position,ap,af.position,afp]))
 await screenshot("03-alpha-ordinary-safe")
 start=a.window.position+Vector2(210.,15.);motion(start)
 var alpha_luna:=false;var alpha_fox:=false;var luna_cel:=false;var fox_cel:=false
 for i in ceili(hz*1.65):
  if i==1:button(start,true);motion(start+Vector2(125,0),true)
  if i==2:motion(start-Vector2(10,0),true)
  if i==3:motion(start+Vector2(115,0),true)
  if i==4:button(start+Vector2(115,0),false)
  await frames(1)
  if Fall.active(s.actor):alpha_luna=true
  if Fall.active(af):alpha_fox=true
  if s.moon.visual_state=="knockdown":luna_cel=true
  var visual:Node=s._visual_for_target(af.entity_id,af)
  if is_instance_valid(visual) and visual.pose=="knockdown":fox_cel=true
  if hz==30:await save_frame("reel-alpha",i)
  if i==ceili(hz*.47):await screenshot("04-alpha-strong-original-f6-cels")
 assert(alpha_luna and alpha_fox and luna_cel and fox_cel,str([alpha_luna,alpha_fox,luna_cel,fox_cel,a.window_shake.applied_count,s.actor.get_meta("window_balance",0),af.get_meta("window_balance",0)]))
 await frames(hz);assert(not Fall.active(s.actor) and not Fall.active(af) and s.active and s.entities.get_entity(af.entity_id)==af)
 await screenshot("05-alpha-recovered")
 print("PASS BOTH WINDOWS: ordinary drag no living displacement, strong shake actual F6 balance, 3D same body stars/spiral, authentic Alpha knockdown cels and recovery, fps=",hz)
 quit()
