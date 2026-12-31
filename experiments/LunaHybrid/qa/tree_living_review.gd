extends SceneTree
const Playground=preload("res://qa/tree_playground.tscn")
const Stage=preload("res://world/hybrid_stage.gd")
var demo:Node3D
var world:Node3D
var tree:CharacterBody3D
var hz:=60
func _initialize():call_deferred("_review")
func frames(n:int):
 for i in maxi(1,roundi(float(n)*hz/60.)):await physics_frame
 await process_frame
func shot(name:String):
 if DisplayServer.get_name()=="headless":return
 await RenderingServer.frame_post_draw
 root.get_texture().get_image().save_png("/tmp/living-tree-"+name+".png")
func click(p:Vector2):
 var m:=InputEventMouseMotion.new();m.position=p;root.push_input(m,true)
 for down in [true,false]:
  var e:=InputEventMouseButton.new();e.position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;root.push_input(e,true)
 await process_frame
func toggle_by_ui():
 var p:Vector2=world.camera.unproject_position(tree.global_position+Vector3.UP*1.1)
 assert(demo.pick_at(p));await click(p)
 var editor:Control=world.gameplay.hud.editor;assert(editor.visible)
 await frames(4)
 await shot("hack-window")
 var control:Control=editor.controls["is_alive"]
 await click(control.get_global_rect().get_center())
 assert(editor.pending.has("is_alive"))
 for child:Node in editor.get_children():
  if child is Button and child.tooltip_text=="Сохранить":
   await click(child.get_global_rect().get_center());break
 await frames(3)
 assert(not editor.visible)
func _review():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz
 root.size=Vector2i(1280,720)
 demo=Playground.instantiate();root.add_child(demo);current_scene=demo
 world=demo.world;tree=demo.tree
 await frames(30)
 var original_mesh:Mesh=tree.model.mesh;var initial_id:String=tree.entity_id;var body_id:=tree.get_instance_id();var start:Vector3=tree.global_position
 await shot("01-rooted")
 await toggle_by_ui();assert(tree.alive and tree.entity_id==initial_id and tree.get_instance_id()==body_id)
 await frames(16);await shot("02-awakening")
 await frames(45);await shot("03-awake")
 assert(tree.rig_active and tree.gait.skeleton.get_bone_count()==15)
 assert(tree.gait.eyes.visible)
 world.set_process(false);world.set_physics_process(false);world.gameplay.hud.hide()
 world.camera.position=tree.position+Vector3.UP*1.4+world.camera.basis.z*Stage.DISTANCE;world.camera.size=4.3
 var peak:=0.;var low:=1.;var max_speed:=0.;var walk_origin:Vector3=tree.global_position
 for i in 6:
  for sample in maxi(1,roundi(12.*hz/60.)):
   await physics_frame
   for foot:Vector3 in tree.gait.feet:peak=maxf(peak,foot.y);low=minf(low,foot.y)
  await process_frame
  max_speed=maxf(max_speed,absf(tree.velocity.x))
  print("walk ",i," at ",tree.global_position," velocity ",tree.velocity," heading ",tree.heading," floor ",tree.is_on_floor()," collisions ",tree.get_slide_collision_count())
  await shot("04-walk-%02d"%i)
 print("Root feet y range: ",low,"/",peak," travel ",tree.global_position.distance_to(walk_origin))
 assert(max_speed>.65 and peak>.07 and low<.08 and tree.global_position.distance_to(start)>.05 and tree.global_position.distance_to(walk_origin)>.12)
 tree.rotation.y=.65;await frames(8);await shot("05-side")
 tree.rotation.y=0.;tree.set_alive(false);await frames(45)
 assert(not tree.rig_active and tree.model.mesh==original_mesh and tree.entity_id==initial_id)
 assert(not tree.gait.eyes.visible)
 await shot("06-rooted-again")
 demo.set_variant(1);tree=demo.tree
 await frames(8);tree.set_alive(true);await frames(75)
 world.camera.position=tree.position+Vector3.UP*1.4+world.camera.basis.z*Stage.DISTANCE
 await shot("07-tiered-awake")
 assert(tree.gait.skeleton.get_bone_count()==10 and tree.gait.eyes.visible)
 for i in 4:
  await frames(10);await shot("08-tiered-walk-%02d"%i)
 tree.rotation.y=.65;await frames(8);await shot("09-tiered-side")
 print("PASS same tree identity, actual pointer IS_ALIVE toggle, articulated root gait, visible eyes, travel and exact static mesh restored ",hz)
 quit()
