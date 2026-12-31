extends SceneTree
# F5 real mouse gestures, real body identity and active tool ownership.
const Meadow=preload("res://meadow.tscn")
const Slap=preload("res://mechanics/meadow_slap_3d.gd")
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
func button(p:Vector2,down:bool,which:=MOUSE_BUTTON_RIGHT):
 var e:=InputEventMouseButton.new();e.button_index=which;e.position=p;e.pressed=down;root.push_input(e,true)
func click(p:Vector2,which:=MOUSE_BUTTON_RIGHT):
 motion(p);button(p,true,which);button(p,false,which)
func key(code:Key,down:bool):
 var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=down;root.push_input(e,true)
func tap(code:Key):key(code,true);key(code,false)
func screenshot(name:String):
 if proof.is_empty() or DisplayServer.get_name()=="headless":return
 await process_frame;await RenderingServer.frame_post_draw;DirAccess.make_dir_recursive_absolute(proof)
 assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func reset_position():
 w.player.global_position=w.start_pos+Vector3.UP*.04;w.player.velocity=Vector3.ZERO
 g.click_goal=Vector3.INF;g.click_run=false
 await frames(5)
func spawn(size:float,mass:float,distance:float)->RigidBody3D:
 var at:Vector3=w.player.global_position+Vector3.LEFT*distance
 at.y=w.stage.height_at(Vector2(at.x,at.z),-4.)
 var b:RigidBody3D=g.spawn_fox(at,{"size":size,"mass":mass,"behavior_mode":"IDLE","ai_enabled":false})
 assert(is_instance_valid(b),str([size,distance,at,w.player.global_position]))
 return b
func aim(b:RigidBody3D)->Vector2:
 for f:float in [.58,.45,.72,.30]:
  var p:Vector2=w.camera.unproject_position(b.global_position+Vector3.UP*b.collider.shape.height*f)
  if g.cursor_ray(p).get("collider")==b and not g.hud.is_pointer_over_ui(p):return p
 assert(false,"Actual physical target ray missing")
 return Vector2.INF
func hit(b:RigidBody3D,name:String)->Vector3:
 var count:int=g.slap.contacts;var hp:int=b.hp;var rid:RID=b.get_rid()
 var p:=aim(b);var prior:Vector3=b.global_position
 click(p)
 assert(g.slap.busy())
 assert(g.slap.contacts==count and b.hp==hp,"No damage on mouse down")
 for i in ceili(hz*.20):
  await physics_frame
  if g.slap.contacts>count:break
 assert(g.slap.contacts==count+1 and g.slap.last_target==b.entity_id and b.hp==maxi(1,hp-1),str([name,g.slap.contacts,count,b.hp,hp,g.slap.last_pose,prior,b.global_position,g.slap.heading,g.slap.low_contact]))
 assert(b.get_rid()==rid and bool(b.get_parameter("alive")))
 var kick:Vector3=g.slap.last_impulse/b.mass
 await screenshot(name)
 click(p);await frames(ceili(hz*.30));assert(g.slap.contacts==count+1 and b.hp==maxi(1,hp-1))
 return kick
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_SLAP_PROOF")
 w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay
 for b in g.foxes.values():b.capture()
 await reset_position()
 var normal:=spawn(1.,1.,.63);await frames(ceili(hz*.35))
 var v0:=await hit(normal,"01-wand-slap-normal")
 assert(v0.length()>.8 and v0.length()<1.2)
 normal.capture();await reset_position()
 var small:=spawn(.50,.20,.54);await frames(ceili(hz*.25))
 var begin:Vector3=small.global_position
 var v1:=await hit(small,"02-wand-slap-small")
 assert(v1.length()>v0.length()*5. and v1.y>.45,str([v0,v1,small.size_current,small.size_goal,small.mass]))
 assert(small.global_position.distance_to(begin)>.45)
 small.capture();await reset_position()
 var big:=spawn(2.0,2.4,.95);await frames(ceili(hz*.35))
 var v2:=await hit(big,"03-wand-slap-large")
 assert(v2.length()<v0.length()*.35 and absf(v2.y)<.01)
 big.capture();await reset_position()
 var far:=spawn(1.,1.,1.65);await frames(ceili(hz*.3))
 var count:int=g.slap.contacts
 click(aim(far));await frames(ceili(hz*.35))
 assert(g.slap.contacts==count and far.hp==100)
 far.capture();await reset_position()
 # A non-visible physical wall blocks even a genuine reachable body.
 var blocked:=spawn(1.,1.,.65);await frames(ceili(hz*.3))
 var wall:=StaticBody3D.new();wall.collision_layer=8;wall.collision_mask=0;var cs:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(.06,1.25,1.2);cs.shape=box;wall.add_child(cs);w.add_child(wall)
 wall.global_position=w.player.global_position+Vector3(-.32,.62,0.)
 await frames(2);click(aim(blocked));await frames(ceili(hz*.35));assert(g.slap.contacts==count and blocked.hp==100)
 wall.queue_free();await frames(2)
 # UI and held magic mode are not a physical swat.
 click(g.hud.hud.tool_center());await frames(4);assert(g.slap.contacts==count and not g.slap.busy())
 motion(aim(blocked));key(KEY_SHIFT,true);click(aim(blocked));key(KEY_SHIFT,false);await frames(ceili(hz*.35));assert(g.slap.contacts==count)
 # Existing real no-wand inventory state: drag the actual wand away.
 blocked.capture();await reset_position()
 var drop:=Vector2.INF
 for radius:float in [.85,1.05,1.25,1.40]:
  if drop.is_finite():break
  for i in 12:
   var a:=TAU*float(i)/12.
   var ground:Vector3=w.player.global_position+Vector3(cos(a)*radius,0.,sin(a)*radius);ground.y=w.stage.height_at(Vector2(ground.x,ground.z),-4.)
   var p:Vector2=w.camera.unproject_position(ground)
   if g.inventory._surface("wand",p).is_finite():drop=p;break
 assert(drop.is_finite())
 var start:Vector2=g.hud.hud.tool_center()
 motion(start);button(start,true,MOUSE_BUTTON_LEFT);var e:=InputEventMouseMotion.new();e.position=drop;e.button_mask=MOUSE_BUTTON_MASK_LEFT;root.push_input(e,true);await frames(1)
 assert(g.inventory.dragging_id=="wand",str([g.inventory.candidate_id,g.hud.hud.wheel_open,g.hud.hud.bag_open,g.hud.hud.hit(start)]))
 button(drop,false,MOUSE_BUTTON_LEFT);await frames(5)
 assert(not g.inventory.carried("wand") and g.held_mesh==null,str([g.inventory.last_rejection,g.inventory.dragging_id,g.held_mesh]))
 var palm:=spawn(1.,1.,.46);palm.hp=1;await frames(ceili(hz*.3))
 await hit(palm,"04-palm-nonlethal");assert(palm.hp==1 and bool(palm.get_parameter("alive")) and g.held_mesh==null)
 palm.capture();await reset_position()
 tap(KEY_4);await frames(3);assert(g.active_tool=="remote")
 var remote:=spawn(1.,1.,.55);await frames(ceili(hz*.3))
 await hit(remote,"05-remote-tool-slap")
 assert(g.held_mesh==g.inventory.records["remote"].model)
 remote.capture();await reset_position()
 tap(KEY_5);await frames(3);assert(g.active_tool=="gravity-gun")
 var grav:=spawn(1.,1.,.63);await frames(ceili(hz*.3))
 await hit(grav,"06-gravity-tool-slap")
 var hp:int=grav.hp
 motion(aim(grav));tap(KEY_E);await frames(3)
 assert(grav.hp==hp,"E gravity repel remains non-damaging, not a second slap")
 count=g.slap.contacts
 g.select_tool("portal-gun");await frames(3)
 click(aim(grav));await frames(5)
 assert(g.slap.contacts==count and not g.slap.busy())
 print("PASS actual F5 RMB slap, nonlethal 1HP only after strike, normal/small/large physical mass-size impulse, wall and misses, palm empty custody, remote/grav tool and portal priority ",hz)
 quit()
