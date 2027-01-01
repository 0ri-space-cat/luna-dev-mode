extends SceneTree
## Ordinary movement only: no vortex, no alternate terrain, no solver
## instrumentation changing bodies. Legal spawn fixtures set start points.
const Meadow=preload("res://meadow.tscn")
const Session=preload("res://shell/session_3d.tscn")
const Stage=preload("res://world/hybrid_stage.gd")
var w:Node;var g:Node;var host:Node;var hz:=60;var out:=""
var failures:Array[String]=[]
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
 await process_frame
func check(ok:bool,label:String):
 if not ok:failures.append(label)
func key(code:Key,down:bool):
 var e:=InputEventKey.new();e.physical_keycode=code;e.keycode=code;e.pressed=down
 Input.parse_input_event(e);Input.flush_buffered_events()
func shot(id:String):
 if out.is_empty() or DisplayServer.get_name()=="headless":return
 await process_frame;await RenderingServer.frame_post_draw
 assert(root.get_texture().get_image().save_png(out.path_join(id+".png"))==OK)
func land(x:float,z:float):
 var p:=Vector3(x,0.,z);p.y=w.stage.height_at(Vector2(x,z),-4.)
 check(w.stage.is_walkable(p) and not w.stage.in_water(p),"fixture dry support")
 w.player.global_position=p+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
 await frames(hz/2)
func run():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 out=OS.get_environment("LUNA_SEAM_PROOF");if not out.is_empty():DirAccess.make_dir_recursive_absolute(out)
 if OS.get_environment("LUNA_PROFILE_SHELL")=="1":
  host=Session.instantiate();host.preferences_path="user://seam_native_%d.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;await frames(hz/2)
  assert(host.set_display_mode("WINDOWED"));w=host.world;await frames(3)
 else:
  w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay
 for b in g.foxes.values():b.record.set_parameter("ai_enabled",false);b.capture()
 var seam_z:=Stage.ground_point(Vector2(710,405)).z
 print("ENGINE ",PhysicsServer3D.get_class()," ",ProjectSettings.get_setting("physics/3d/physics_engine","unspecified"))
 # Actual keyboard-driven Luna walks through the suspect seam from both sides.
 await land(1.75,seam_z)
 await shot("01-luna-right")
 key(KEY_A,true);await frames(ceili(hz*.9));key(KEY_A,false);await frames(3)
 var left:float=w.player.global_position.x
 print("LUNA L ",left," grounded ",w.player.is_on_floor())
 check(left<.95 and w.player.is_on_floor(),"Luna left seam")
 await shot("02-luna-left")
 key(KEY_D,true);await frames(ceili(hz*.9));key(KEY_D,false);await frames(3)
 var right:float=w.player.global_position.x
 print("LUNA R ",right," grounded ",w.player.is_on_floor())
 check(right>1.3 and w.player.is_on_floor(),"Luna right seam")
 # Real ordinary FOLLOW AI and authentic collision/body drive; both
 # normal and small sizes from an exact legal ground spawn.
 for scale_value in [.5,1.]:
  for side in [-1,1]:
   await land(1.13-side*1.55,seam_z)
   var start:=Vector3(1.13+side*.8,0.,seam_z)
   var b:RigidBody3D=g.spawn_fox(start,{"size":scale_value,"ai_enabled":true,"behavior_mode":"FOLLOW","luna_relation":"FRIEND"})
   if not is_instance_valid(b):check(false,"native fox spawn");continue
   var rid:RID=b.get_rid()
   await frames(hz*3)
   var crossed:bool=(b.global_position.x-1.13)*side<-.12
   print("FOX ",scale_value," side ",side," from ",start," to ",b.global_position," v ",b.linear_velocity," grounded ",b.grounded," sameRID ",rid==b.get_rid()," bodies ",b.get_colliding_bodies().map(func(o):return o.name))
   check(crossed and b.grounded and b.get_rid()==rid,"Fox FOLLOW size %s side %s"%[scale_value,side])
   await shot("fox-%d-%d"%[int(scale_value*10),side+1])
   b.capture();await frames(3)
 print("ORDINARY SEAM RESULTS ",failures)
 if not failures.is_empty():quit(1);return
 print("PASS ordinary gameplay seam native ",hz," shell ",is_instance_valid(host))
 quit()
