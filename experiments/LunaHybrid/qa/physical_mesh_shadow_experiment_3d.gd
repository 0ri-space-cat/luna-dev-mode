extends SceneTree
# Real identical level and actual custody/physics entities in both render
# modes. No alternate model/gallery stage or stylized replacement art.
const Meadow=preload("res://meadow.tscn")
const Session=preload("res://shell/session_3d.tscn")
const Stage=preload("res://world/hybrid_stage.gd")
const Lake=preload("res://world/lake_stage.gd")
var w:Node;var g:Node;var host:Node;var hz:=60;var out:=""
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
 await process_frame
func snap(name:String):
 if out.is_empty() or DisplayServer.get_name()=="headless":return
 await process_frame
 await RenderingServer.frame_post_draw
 await process_frame
 await RenderingServer.frame_post_draw
 var image:=root.get_texture().get_image()
 assert(image.get_width()==1280 and image.get_height()==720)
 assert(image.save_png(out.path_join(name+".png"))==OK)
func ground(p:Vector2)->Vector3:
 var at:=Stage.ground_point(p)
 at.y=w.stage.height_at(Vector2(at.x,at.z),-4.)
 return at
func move_fox(body:RigidBody3D,at:Vector3):
 if body.stored:assert(body.release_at(at),str([body.species,at]))
 body.relocate_local(at);await frames(3)
func tap_jump():
 for value in [true,false]:
  var e:=InputEventKey.new();e.physical_keycode=KEY_SPACE;e.keycode=KEY_SPACE;e.pressed=value;root.push_input(e,true)
  await frames(1)
func run():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 out=OS.get_environment("LUNA_PHYSICAL_SHADOW_PROOF")
 if not out.is_empty():DirAccess.make_dir_recursive_absolute(out)
 if OS.get_environment("LUNA_SHADOW_SHELL")=="1":
  host=Session.instantiate();host.meadow_cat_enabled=true
  host.preferences_path="user://shadow_mesh_experiment_%d.cfg"%hz
  DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
  root.add_child(host);current_scene=host;await frames(hz/2)
  assert(host.set_display_mode("WINDOWED"))
  w=host.world
 else:
  w=Meadow.instantiate();w.meadow_cat_enabled=true;root.add_child(w);current_scene=w
 await frames(hz/2)
 g=w.gameplay
 var renderer:Node3D=w.contact_shadow_renderer
 assert(renderer.physical_profile==4 and is_instance_valid(renderer.physical_renderer))
 renderer.set_physical_profile(0);await frames(3)
 assert(renderer.physical_profile==0 and renderer.physical_renderer.current_profile==0)
 for body:RigidBody3D in g.foxes.values():
  body.record.set_parameter("behavior_mode","IDLE");body.record.set_parameter("ai_enabled",false);body.capture()
 var poses:Dictionary={"fox":Vector2(770,490),"turtle":Vector2(515,510),"axolotl":Vector2(475,445),"cat":Vector2(805,425)}
 var rows:Array=[]
 var ids:Array[String]=["hourglass","laptop","camera","bestiary","wand","compass","portal-gun","prism","DONUT","HEALTH_POTION"]
 var points:Array[Vector2]=[Vector2(485,352),Vector2(585,352),Vector2(690,352),Vector2(790,352),Vector2(445,390),Vector2(545,405),Vector2(885,374),Vector2(945,420),Vector2(625,436),Vector2(730,432)]
 for i in ids.size():
  var id:=ids[i];var food:=id in ["DONUT","HEALTH_POTION"]
  var row:Dictionary=g.pockets.records[id] if food else g.inventory.record(id)
  var at:=Vector3.INF
  for delta:Vector2 in [Vector2.ZERO,Vector2(15,0),Vector2(-15,0),Vector2(0,20),Vector2(0,-20)]:
   var desired:=ground(points[i]+delta)
   if not w.stage.is_walkable(desired) or w.stage.in_water(desired):continue
   var beside:=desired+Vector3.BACK*.60
   beside.y=w.stage.height_at(Vector2(beside.x,beside.z),-4.)
   if not w.stage.is_walkable(beside):continue
   w.player.global_position=beside+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
   await frames(4)
   at=g.pockets._floor_anchor(row,desired) if food else g.inventory.floor_anchor(id,desired,1.6)
   if at.is_finite():break
  assert(at.is_finite(),str([id,points[i]]))
  if food:g.pockets._place(row,at)
  else:g.inventory.commit_ground(id,at,true)
  rows.append(row);await frames(4)
 w.player.global_position=ground(Vector2(640,515))+Vector3.UP*.10;w.player.velocity=Vector3.ZERO
 await frames(hz/2)
 for b:RigidBody3D in g.foxes.values():
  if poses.has(b.species):await move_fox(b,ground(poses[b.species]))
  else:assert(false,"Unknown physical creature fixture")
  b.model.rotation.y=.35
 await frames(hz*2)
 # STOP freezes the exact actual game bodies for the four comparable
 # captures without changing artwork or swapping to a gallery scene.
 assert(g.world_clock.set_pace_scale(0.));await frames(5)
 var before:Array=[]
 for row:Dictionary in rows:before.append([row.body.get_rid(),row.body.global_transform])
 assert(renderer.entries.has("luna") and renderer.entries.luna.visible)
 await snap("00-previous-04")
 for profile:int in [1,2,3]:
  renderer.set_physical_profile(profile);await frames(3)
  var r:Node3D=renderer.physical_renderer
  assert(r.current_profile==profile and r.receiver_root.visible and r.rendered_meshes>30 and r.rendered_skinned>0,str([profile,r.rendered_meshes,r.rendered_skinned]))
  assert(r.metrics.has("luna"),str(r.metrics.keys()))
  for body:RigidBody3D in g.foxes.values():assert(r.metrics.has("fauna:"+body.entity_id),str([body.species,r.metrics.keys()]))
  for id:String in w.maples:assert(r.metrics.has("tree:"+id),id)
  for id:String in ids:
   var key:String=("item:" if id in ["DONUT","HEALTH_POTION"] else "tool:")+id
   assert(r.metrics.has(key),str([key,r.metrics.keys()]))
  for i in rows.size():assert(rows[i].body.get_rid()==before[i][0] and rows[i].body.global_transform.is_equal_approx(before[i][1]))
  assert(not w.shadow.visible and renderer.entries.values().all(func(e):return not e.visible))
  print("SHADOW profile ",profile," actual meshes ",r.rendered_meshes," skinned ",r.rendered_skinned," receivers ",r.receiver_nodes.size())
  await snap("0%d-directional"%profile)
  if DisplayServer.get_name()!="headless" and not out.is_empty():
   var mask:Image=r.pass_view.get_texture().get_image()
   assert(mask.get_width()==1536)
   assert(mask.save_png(out.path_join("mask-%d.png"%profile))==OK)
   var opaque:=0
   for y in range(0,mask.get_height(),8):
    for x in range(0,mask.get_width(),8):
     if mask.get_pixel(x,y).a>.5 and mask.get_pixel(x,y).r>.05:opaque+=1
   assert(opaque>10,str([profile,opaque]))
 # Profile selected for the physical jump proof, not for product default.
 renderer.set_physical_profile(2)
 assert(g.world_clock.set_pace_scale(1.));await frames(4)
 var r:Node3D=renderer.physical_renderer
 var luna_rid:RID=w.player.get_rid();var base_y:float=w.player.global_position.y
 await tap_jump()
 var apex:=false;var descent:=false
 for i in ceili(hz*1.6):
  await frames(1)
  if not apex and w.player.velocity.y<=0. and w.player.global_position.y-base_y>.44:
   assert(not r.metrics.has("luna"),str(r.metrics.get("luna",{})))
   apex=true;await snap("04-directional-luna-apex")
  if apex and r.metrics.has("luna") and r.metrics.luna.fade<1. and r.metrics.luna.fade>0.:descent=true
  if apex and descent and w.player.is_on_floor():break
 assert(apex and descent and w.player.get_rid()==luna_rid)
 assert(r.metrics.has("luna"));await snap("05-directional-landing")
 # Same visible real fauna enlarges with the actual model and mask.
 var fox:RigidBody3D=g.foxes["MEADOWS_FOX"];var initial:Vector3=fox.model.global_basis.get_scale()
 # Use the creature's ordinary validated physical property contract
 # rather than invent a hidden wand-ownership lease while the wand is
 # physically lying among the demonstration props.
 assert(fox.can_place(fox.global_position,1.5),str(fox.global_position))
 assert(fox.apply_changes({"size":1.5}));await frames(hz*2)
 assert(fox.model.global_basis.get_scale().length()>initial.length()*1.25)
 assert(r.metrics.has("fauna:"+fox.entity_id));await snap("06-directional-sized-fox")
 # The dry/wet rule belongs to actual supporting collider and the exact
 # authored/collision surface, not a screen overlay or water outline.
 w.lake.arrive_via_portal(w.lake.cave);await frames(4)
 var dry:=Vector3.INF;var wet:=Vector3.INF
 for x in range(220,1080,12):
  for y in range(360,735,12):
   var q:Vector3=Lake.ground_point(Vector2(x,y))
   q.y=w.stage.height_at(Vector2(q.x,q.z),-99.)
   if q.y< -4. or not w.stage.is_walkable(q):continue
   if w.stage.liquid_contact(q) and not wet.is_finite():wet=q
   elif not w.stage.liquid_contact(q) and not dry.is_finite():dry=q
   if wet.is_finite() and dry.is_finite():break
  if wet.is_finite() and dry.is_finite():break
 assert(dry.is_finite() and wet.is_finite())
 w.player.global_position=dry+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz)
 assert(r.metrics.has("luna"))
 await snap("07-directional-lake-bank")
 w.player.global_position=wet+Vector3.UP*.06;w.player.velocity=Vector3.ZERO;await frames(5)
 assert(not r.metrics.has("luna"))
 await snap("08-directional-water-no-shadow")
 w.stage.set_underlayer(true);await frames(3)
 assert(r.current_profile==0 and not r.receiver_root.visible)
 await snap("09-directional-underlayer-unchanged")
 w.stage.set_underlayer(false);await frames(3)
 renderer.set_physical_profile(0);await frames(3)
 assert(r.current_profile==0 and not r.receiver_root.visible)
 print("PASS physical mesh shadows 04 unchanged + true silhouettes, all physical bodies, directional profiles, same RID and pose, jump/wet/underlayer, fps=",hz," shell=",is_instance_valid(host))
 quit()
