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
func motion(p:Vector2):
 var e:=InputEventMouseMotion.new();e.position=p;root.push_input(e,true)
func key(code:Key,down:bool):
 var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=down;root.push_input(e,true)
func tap(code:Key):key(code,true);key(code,false)
func screenshot(name:String):
 if proof.is_empty() or DisplayServer.get_name()=="headless":return
 await process_frame;await RenderingServer.frame_post_draw;DirAccess.make_dir_recursive_absolute(proof)
 assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func spawn(size:float,mass:float,pickable:bool)->RigidBody3D:
 var at:Vector3=w.player.global_position+Vector3.BACK*.305
 at.y=w.stage.height_at(Vector2(at.x,at.z),-4.)
 var b:RigidBody3D=g.spawn_fox(at,{"size":size,"mass":mass,"pickable":pickable,"behavior_mode":"IDLE","ai_enabled":false})
 assert(is_instance_valid(b),str([size,mass,at,w.player.global_position]))
 return b
func aim(b:RigidBody3D)->Vector2:
 for f:float in [.58,.45,.72,.30]:
  var p:Vector2=w.camera.unproject_position(b.global_position+Vector3.UP*b.collider.shape.height*f)
  if g.cursor_ray(p).get("collider")==b and not g.hud.is_pointer_over_ui(p):return p
 return w.camera.unproject_position(b.global_position+Vector3.UP*b.collider.shape.height*.5)
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_CARRY_PROOF")
 w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay
 for b in g.foxes.values():b.capture()
 w.player.global_position=w.start_pos+Vector3.UP*.04;w.player.velocity=Vector3.ZERO
 w.girl.rotation.y=0.;await frames(hz/3)
 var fox:=spawn(.50,.7,false);await frames(hz/3)
 var rid:=fox.get_rid();var model:Node3D=fox.model
 motion(aim(fox));tap(KEY_F);await frames(3);assert(not g.hand_carry.busy(),"Default nonpickable")
 assert(fox.apply_changes({"pickable":true,"mass":4.}));tap(KEY_F);await frames(3);assert(not g.hand_carry.busy(),"Mass cap")
 assert(fox.apply_changes({"mass":.7}));await frames(3)
 # Physical blocking volume at the hand destination; no phantom pickup.
 var wall:=StaticBody3D.new();wall.collision_layer=8;wall.collision_mask=0
 var shape:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(.32,.18,.32);shape.shape=box;wall.add_child(shape);w.add_child(wall)
 wall.global_position=g.hand_carry._target(fox)+Vector3.UP*.1
 await frames(3);motion(aim(fox));tap(KEY_F);await frames(4);assert(not g.hand_carry.busy() and not fox.held and fox.get_rid()==rid)
 wall.queue_free();await frames(3)
 motion(aim(fox));tap(KEY_F);await frames(ceili(hz*.65));assert(g.hand_carry.busy(),str([fox.global_position,w.player.global_position,fox.grounded,fox.get_parameter("pickable"),g.hand_carry._eligible(fox),g.hand_carry._target(fox)]))
 assert(fox.get_rid()==rid and fox.model==model and fox.hand_carried and fox.held and not fox.freeze and fox.collision_mask>0)
 assert(fox.global_position.y-w.player.global_position.y>.35,str([fox.global_position,w.player.global_position]))
 # No hidden tool use or magic preparation while both hands occupied.
 key(KEY_SHIFT,true);await frames(2);assert(not g.magic_held);key(KEY_SHIFT,false)
 tap(KEY_4);await frames(2);assert(g.active_tool=="wand")
 await screenshot("01-real-hand-carry")
 var start:Vector3=w.player.global_position
 Input.action_press("walk_right");await frames(ceili(hz*.45));Input.action_release("walk_right");await frames(ceili(hz*.45))
 assert(w.player.global_position.distance_to(start)>.2 and g.hand_carry.busy(),str([start,w.player.global_position,fox.global_position,g.hand_carry.busy(),g.hand_carry._target(fox),w.last_input]))
 assert(fox.global_position.distance_to(g.hand_carry._target(fox))<.32,str([fox.global_position,g.hand_carry._target(fox)]))
 await screenshot("02-moving-real-carry")
 tap(KEY_E);await frames(ceili(hz*.75));assert(not g.hand_carry.busy() and not fox.held and not fox.hand_carried and fox.get_rid()==rid and fox.model==model and fox.grounded,str([fox.global_position,fox.grounded,g.hand_carry.busy()]))
 await screenshot("03-drop-real-body")
 print("PASS actual F5 real hand carry pickable/mass gate, physical restraint move release same RID ",hz);quit()
