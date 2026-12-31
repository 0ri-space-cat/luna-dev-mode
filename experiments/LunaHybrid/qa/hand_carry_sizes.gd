extends SceneTree
const Meadow=preload("res://meadow.tscn")
var w:Node
var g:Node
var hz:=60
var proof:=""
func _initialize():call_deferred("test")
func frames(n:int):
 for i in n:await physics_frame
 await process_frame
func move_cursor(p:Vector2):
 var e:=InputEventMouseMotion.new();e.position=p;root.push_input(e,true)
func tap(code:Key):
 for press in [true,false]:
  var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=press;root.push_input(e,true)
func screenshot(name:String):
 if proof.is_empty() or DisplayServer.get_name()=="headless":return
 await process_frame;await RenderingServer.frame_post_draw;DirAccess.make_dir_recursive_absolute(proof)
 assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func spawn(size:float,pickable:=true)->RigidBody3D:
 var distance:float=w.collider.shape.radius+.245*size+.09
 var at:Vector3=w.player.global_position+Vector3.BACK*distance
 at.y=w.stage.height_at(Vector2(at.x,at.z),-4.)
 var f:RigidBody3D=g.spawn_fox(at,{"size":size,"mass":1.2,"pickable":pickable,"behavior_mode":"IDLE","ai_enabled":false})
 assert(is_instance_valid(f),str([size,at,w.player.global_position]))
 return f
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_CARRY_SIZE_PROOF")
 w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2);g=w.gameplay
 for b in g.foxes.values():b.capture()
 for size:float in [.50,1.,1.35,2.0]:
  w.player.global_position=w.start_pos+Vector3.UP*.04;w.player.velocity=Vector3.ZERO;w.girl.rotation.y=0.;await frames(hz/3)
  var f:=spawn(size);await frames(hz/3)
  var rid:=f.get_rid();var model:Node3D=f.model
  if size==1.35:
   # Actual overhead obstacle, above Luna's normal body but in the lifted
   # creature's target shell. The same F input must refuse without pickup.
   var ceiling:=StaticBody3D.new();ceiling.collision_layer=8;ceiling.collision_mask=0;w.add_child(ceiling)
   var col:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(.8,.16,.8);col.shape=box;ceiling.add_child(col)
   ceiling.global_position=w.player.global_position+Vector3.UP*1.72;await frames(2)
   move_cursor(w.camera.unproject_position(f.global_position+Vector3.UP*f.collider.shape.height*.52));tap(KEY_F);await frames(3)
   assert(not g.hand_carry.busy() and not f.held and f.get_rid()==rid)
   ceiling.queue_free();await frames(3)
  move_cursor(w.camera.unproject_position(f.global_position+Vector3.UP*f.collider.shape.height*.52));tap(KEY_F);await frames(ceili(hz*(1.20 if size==1.35 else .65)))
  if size>=2.:
   assert(not g.hand_carry.busy() and not f.held and f.get_rid()==rid);await screenshot("04-too-large-refused");f.capture();continue
  assert(g.hand_carry.busy() and f.hand_carried and f.get_rid()==rid and f.model==model and not f.freeze,str([size,f.global_position,w.player.global_position,g.hand_carry._eligible(f),g.hand_carry._target(f)]))
  assert(f.global_position.y-w.player.global_position.y>.08)
  if size==1.35:
   assert(g.hand_carry._overhead(f))
   assert(f.global_position.y-w.player.global_position.y>1.10 and Vector2(f.global_position.x-w.player.global_position.x,f.global_position.z-w.player.global_position.z).length()<.24)
   var head:Vector3=w.girl.rig.to_global(w.girl.rig.get_bone_global_pose(w.girl.joints.Head).origin)
   var hat:Vector3=w.girl.rig.to_global(w.girl.rig.get_bone_global_pose(w.girl.joints.HatCurl).origin)
   assert(f.global_position.y>=head.y and f.global_position.y<hat.y+.05)
   for side in ["L","R"]:
    var joint:int=w.girl.joints["Shoulder"+side];var elbow:int=w.girl.joints["Elbow"+side];var wrist:int=w.girl.joints["Wrist"+side]
    var shoulder:Vector3=w.girl.rig.get_bone_global_pose(joint).origin;var e:Vector3=w.girl.rig.get_bone_global_pose(elbow).origin;var hand:Vector3=w.girl.rig.get_bone_global_pose(wrist).origin
    assert(absf(shoulder.distance_to(e)-w.girl.rig.get_bone_rest(elbow).origin.length())<.005)
    assert(absf(e.distance_to(hand)-w.girl.rig.get_bone_rest(wrist).origin.length())<.005)
    print("OVERHEAD wrist ",side," ",hand," belly ",w.girl.rig.to_local(f.global_position))
  else:assert(not g.hand_carry._overhead(f) and f.global_position.y-w.player.global_position.y<.85)
  await screenshot("%02d-front-%.2f"%[int(size*10),size])
  var action:="walk_left" if size>=1. else "walk_right"
  var start:Vector3=w.player.global_position
  Input.action_press(action);await frames(ceili(hz*.45));Input.action_release(action);await frames(ceili(hz*.45))
  assert(w.player.global_position.distance_to(start)>.12,str([size,start,w.player.global_position]))
  assert(g.hand_carry.busy() and f.global_position.distance_to(g.hand_carry._target(f))<.32)
  await screenshot("%02d-side-%.2f"%[int(size*10),size])
  tap(KEY_E);await frames(ceili(hz*1.1));assert(not g.hand_carry.busy() and f.get_rid()==rid and f.grounded,str([size,f.global_position,g.hand_carry.busy(),f.grounded,g.hand_carry.release_goal]))
  f.capture()
 print("PASS actual F5 three carry sizes .50,1.0,1.35, reject 2.0, original physical identity and safe release ",hz);quit()
