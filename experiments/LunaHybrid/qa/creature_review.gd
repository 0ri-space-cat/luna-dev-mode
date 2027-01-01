extends SceneTree
const Meadow=preload("res://meadow.tscn")
var w:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(n:int):
 for i in n:await physics_frame
 await process_frame
func shot(name:String):
 if DisplayServer.get_name()=="headless":return
 await RenderingServer.frame_post_draw
 var dir:=OS.get_environment("LUNA_FAUNA_PROOF")
 if not dir.is_empty():
  DirAccess.make_dir_recursive_absolute(dir)
  root.get_texture().get_image().save_png(dir.path_join(name+".png"))
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz
 root.size=Vector2i(1280,720)
 w=Meadow.instantiate();root.add_child(w);current_scene=w
 await frames(hz/2)
 var g:Node=w.gameplay
 var species:Dictionary={}
 for b in g.foxes.values():
  species[b.species]=b
  b.apply_changes({"behavior_mode":"IDLE","ai_enabled":false})
  b.model.rotation.y=.36
 print("SPECIES ",species.keys())
 assert(species.size()==3)
 var t:RigidBody3D=species.turtle
 var a:RigidBody3D=species.axolotl
 assert(t!=a and t.get_rid()!=a.get_rid() and t.grounded and a.grounded)
 await shot("01-world")
 for b in [t,a]:
  assert(b.record.category==b.species and b.target_schema().title==b.species_label)
  var p:Vector2=w.camera.unproject_position(b.global_position+Vector3.UP*.33)
  assert(g.target_fox(p)==b,str([b.species,p,g.cursor_ray(p)]))
  assert(b.apply_changes({"size":1.22,"mass":1.8,"gravity_scale":.8,"speed":.9}))
 var peak:=1.0
 for i in hz:
  await physics_frame
  peak=maxf(peak,t.size_current)
  assert(is_equal_approx(t.collider.shape.radius,.32*t.size_current))
 assert(peak>1.225 and peak<1.31,str(peak))
 for b in [t,a]:
  assert(absf(b.size_current-1.22)<.015 and is_equal_approx(b.mass,1.8))
  b.begin_recolor(Color("79dc99") if b==a else Color("92a6e9"),.4)
 await frames(hz*2)
 await shot("02-sized-recolored")
 for b in [t,a]:
  assert(b.color_progress>=1. and b.remote_hue==.4)
  var previous:Vector3=b.global_position
  assert(b.apply_changes({"behavior_mode":"FLEE","ai_enabled":true}))
  await frames(hz)
  print("TRAVEL ",b.species," ",b.global_position.distance_to(previous)," grounded ",b.grounded," relation ",b.get_parameter("behavior_mode"));assert(b.global_position.distance_to(previous)>.025)
  b.apply_changes({"behavior_mode":"IDLE","ai_enabled":false})
  var at:Vector3=b.global_position
  b.capture();assert(b.stored and b.collision_layer==0 and not b.visible)
  assert(b.release_at(at) and not b.stored and b.collision_layer==4)
 await frames(hz/2)
 # This old review predates the author-approved adjacent E law. Reach the
 # real axolotl before invoking the same Copy action; do not relax runtime.
 if not g.ordinary_hack_reachable(a):
  for dir:Vector3 in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
   var near:Vector3=g.floor_point(a.global_position+dir*1.05)
   if not near.is_finite() or not w.stage.is_walkable(near) or w.stage.in_water(near):continue
   w.player.position=near+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
   if g.ordinary_hack_reachable(a):break
 assert(g.ordinary_hack_reachable(a))
 g.copy_entity(a.entity_id)
 await frames(4)
 assert(g.foxes.values().filter(func(b):return b.species=="axolotl").size()==2)
 await shot("03-clone")
 print("PASS fauna real body, true ray, size/mass, color wave, motion, capsule, same-species clone ",hz)
 quit()
