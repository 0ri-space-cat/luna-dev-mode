extends SceneTree
const Meadow=preload("res://meadow.tscn")
const Session=preload("res://shell/session_3d.tscn")
const Stage=preload("res://world/hybrid_stage.gd")
const Tools=preload("res://tools3d/held_tools.gd")
var w:Node;var g:Node;var host:Node;var hz:=60;var out:=""
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
 await process_frame
func shot(id:String):
 if out.is_empty() or DisplayServer.get_name()=="headless":return
 await process_frame;await RenderingServer.frame_post_draw
 assert(root.get_texture().get_image().save_png(out.path_join(id+".png"))==OK)
func run():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 out=OS.get_environment("LUNA_REST_PROOF");if not out.is_empty():DirAccess.make_dir_recursive_absolute(out)
 if OS.get_environment("LUNA_REST_SHELL")=="1":
  host=Session.instantiate();host.preferences_path="user://rest_native_%d.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;await frames(hz/2)
  assert(host.set_display_mode("WINDOWED"));w=host.world;await frames(3)
 else:
  w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay
 for b in g.foxes.values():b.record.set_parameter("ai_enabled",false);b.capture()
 var ids:Array[String]=["hourglass","laptop","bestiary","camera","mia-lab","remote","time-button","prism","stamp","catalog","wand","compass","gravity-gun","portal-gun","scanner","flute","tamagotchi-care"]
 var rows:Array=[]
 var px:=0
 for id in ids+["DONUT","HEALTH_POTION"]:
  var item:bool=id in ["DONUT","HEALTH_POTION"]
  var row:Dictionary=g.pockets.records[id] if item else g.inventory.record(id)
  var at:=Vector3.INF
  while px<100 and not at.is_finite():
   var pixel:=Vector2(470+78*(px%7),340+52*(px/7));px+=1
   var point:=Stage.ground_point(pixel);point.y=w.stage.height_at(Vector2(point.x,point.z),-4.)
   if not w.stage.is_walkable(point) or w.stage.in_water(point):continue
   var beside:Vector3=point+Vector3.BACK*.58;beside.y=w.stage.height_at(Vector2(beside.x,beside.z),-4.)
   if not w.stage.is_walkable(beside):continue
   w.player.position=beside+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(4)
   at=g.pockets._floor_anchor(row,point) if item else g.inventory.floor_anchor(id,point,1.6)
  assert(at.is_finite(),str([id,px]))
  if item:g.pockets._place(row,at)
  else:g.inventory.commit_ground(id,at,true)
  rows.append(row);await frames(3)
 w.player.position=Stage.ground_point(Vector2(640,515))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
 await frames(hz*2)
 await shot("01-authored-ground")
 print("PASS baseline original authored floor poses, same actual meadow and camera ",rows.size())
 quit()
