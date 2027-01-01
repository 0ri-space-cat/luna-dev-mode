extends "res://qa/hourglass_superposition_3d.gd"
## Silent real native footage. The frame capture is not a scripted replica;
## original input/controller, physics, HUD, actual same-world bodies run.
var reel:=""
var frame_index:=0
func record(n:int):
 for i in n:
  await process_frame;await RenderingServer.frame_post_draw
  var img:Image=root.get_texture().get_image()
  assert(img.save_png(reel.path_join("frame-%05d.png"%frame_index))==OK)
  frame_index+=1
func _test():
 hz=30;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);reel=OS.get_environment("LUNA_SUPERPOSITION_REEL")
 assert(not reel.is_empty() and DisplayServer.get_name()!="headless");DirAccess.make_dir_recursive_absolute(reel)
 w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2);g=w.gameplay;ui=g.hud;fox=g.foxes.MEADOWS_FOX
 for b:RigidBody3D in g.foxes.values():b.capture()
 g.select_tool("hourglass");await frames(3);await open_affects(false);await place_roster()
 var temporal:Node3D=w.temporal_realm;temporal.rng.seed=34187;temporal.realm.rng.seed=1742
 await record(12)
 await right_secret();await record(60)
 Input.action_press("walk_right");await record(17);Input.action_release("walk_right");await record(9)
 assert(g.world_clock.superposition_active() and not temporal.busy())
 await rate(1.)
 for b:RigidBody3D in g.foxes.values():b.capture()
 await open_affects(true);await place_roster();await right_secret();await record(12)
 Input.action_press("walk_forward");await record(5);Input.action_release("walk_forward");await record(30)
 assert(temporal.realm.active and not temporal.escaping())
 Input.action_press("walk_right");await record(18);Input.action_release("walk_right");tap(KEY_SPACE);await record(23)
 tap(KEY_HOME);await record(14)
 assert(not temporal.realm.active)
 print("PASS native silent superposition escape/White Void reel ",frame_index," frames");quit()
