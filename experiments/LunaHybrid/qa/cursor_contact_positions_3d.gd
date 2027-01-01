extends "res://qa/direct_hack_3d.gd"
var d:Node
var fx:Node
var out:=""
var ix:=0
var pointer:=Vector2(1100,500)
var cursor_image:Image
func motion(point:Vector2,held:=false):
 pointer=point
 super.motion(point,held)
func cap(n:int):
 for i in n:
  if out.is_empty() or DisplayServer.get_name()=="headless":await frames(1);continue
  await RenderingServer.frame_post_draw
  var img:Image=root.get_texture().get_image()
  if cursor_image!=null and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE:
   img.convert(Image.FORMAT_RGBA8)
   img.blend_rect(cursor_image,Rect2i(Vector2i.ZERO,cursor_image.get_size()),Vector2i(pointer.round())-Vector2i(4,4))
  assert(img.save_jpg(out.path_join("%04d.jpg"%ix),.94)==OK)
  ix+=1;await process_frame
func setup_pose():
 w.player.position=Stage.ground_point(Vector2(640.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 face(Vector3.BACK);await frames(3)
func check_position(which:String,first:bool):
 await setup_pose()
 var body:Rect2=g.self_hack.bounds()
 var head:Vector3=w.girl.to_global(w.girl.rig.get_bone_global_pose(w.girl.joints.Head).origin+Vector3.UP*.09+Vector3.BACK*.14)
 var face_at:Vector2=w.camera.unproject_position(head)
 var foot:Vector2=w.camera.unproject_position(w.player.global_position+Vector3.UP*.12)
 var point:Vector2=face_at
 match which:
  "RIGHT_FACE":point=face_at+Vector2(12.,0.)
  "LEFT_FACE":point=face_at-Vector2(12.,0.)
  "ABOVE":point=Vector2(body.get_center().x,body.position.y+.10*body.size.y)
  "CHEST":point=body.get_center()+Vector2(0,body.size.y*.18)
  "FEET":point=foot+Vector2(0,d._screen_reach()*.6)
 var before:Vector3=w.player.global_position
 motion(point);await frames(3)
 assert(d._cursor_near() and d._choose().get("id","")=="PLAYER_CURSOR",str([which,point,body,d._choose()]))
 key(KEY_E,true);await frames(1)
 var duration:float=6. if first else 3.
 assert(d.pending.get("id","")=="PLAYER_CURSOR" and is_equal_approx(d.pending.duration,duration),str([which,d.pending,d.discoveries]))
 await cap(ceili(hz*(duration-.20)))
 assert(not ui.editor.visible,str([which,d.pending,d.last_bonk_failure]))
 await cap(ceili(hz*.35))
 assert(ui.editor.visible and ui.editor.id=="PLAYER_CURSOR",str([which,d.pending,d.last_bonk_failure,d.last_bonk,d.cursor_step_distance]))
 assert(d.last_bonk.get("screen_error",INF)<7.,str([which,d.last_bonk]))
 print("POSITION ",which," moved ",w.player.global_position.distance_to(before)," drive ",d.cursor_step_distance," error ",d.last_bonk.screen_error)
 if which=="CHEST":assert(d.cursor_step_distance>0. and w.player.global_position.distance_to(before)>.025)
 await cap(8);key(KEY_E,false)
 ui.close_hack();await frames(hz)
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 out=OS.get_environment("CURSOR_POS_REEL")
 if not out.is_empty():
  DirAccess.make_dir_recursive_absolute(out)
  cursor_image=Image.load_from_file("res://assets/ui/cursor/prism.png");cursor_image.convert(Image.FORMAT_RGBA8)
 w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;ui=g.hud;p=g.pockets;d=g.direct_hack;fx=d.feedback
 for b:RigidBody3D in g.foxes.values():b.capture()
 var scenario:=OS.get_environment("CURSOR_POS_SCENARIO")
 if scenario!="self":
  var first:=true
  for which:String in (["RIGHT_FACE","ABOVE","CHEST"] if scenario=="face" else ["RIGHT_FACE","LEFT_FACE","ABOVE","CHEST","FEET"]):
   await check_position(which,first);first=false
  if scenario=="face":
   print("PASS native face, hat, chest cursor contact")
   quit();return
  tap(KEY_2);await frames(hz)
  await check_position("CHEST",false)
 # True self-contact: outward forearm and wrist through the entire raised
 # portion, not merely a correct tip endpoint after crossing the skull.
 await setup_pose();motion(Vector2(1100,500));face(Vector3.RIGHT);await frames(3)
 key(KEY_E,true);await frames(1);await cap(ceili(hz*3.1))
 var min_clear:=INF;var poses:=0
 for i in ceili(hz*2.8):
  await cap(1)
  if not d.bonk.pose.has("elbow"):continue
  var r:Dictionary=d.bonk.pose
  var head:Vector3=w.girl.rig.get_bone_global_pose(w.girl.joints.Head).origin
  var elbow:Vector3=w.girl.to_local(r.elbow);var wrist:Vector3=w.girl.to_local(r.wrist)
  for t:float in [.15,.40,.65,.90]:
   var pt:=elbow.lerp(wrist,t);var off:=pt-(head+Vector3.UP*.10)
   if off.y>-.13 and off.y<.34:
    var clearance:=sqrt(pow(off.x/.32,2.)+pow(off.y/.32,2.)+pow(off.z/.26,2.))
    min_clear=minf(min_clear,clearance)
  poses+=1
 await cap(ceili(hz*.35))
 assert(ui.editor.visible and ui.editor.id=="LUNA" and d.last_bonk.error<.12)
 print("SELF clearance ",min_clear," poses ",poses)
 assert(poses>8 and min_clear>.89)
 key(KEY_E,false);await cap(10);ui.close_hack();await frames(3)
 print("PASS actual cursor face/chest/hat/feet in both camera states, shortened timing, safe projected contact and outward self-bonk ",hz)
 quit()
