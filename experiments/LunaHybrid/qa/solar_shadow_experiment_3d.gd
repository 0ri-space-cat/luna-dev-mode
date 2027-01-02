extends SceneTree
# Real identical level and actual custody/physics entities in both render
# modes. No alternate model/gallery stage or stylized replacement art.
const Meadow=preload("res://meadow.tscn")
const Session=preload("res://shell/session_3d.tscn")
const Stage=preload("res://world/hybrid_stage.gd")
const Lake=preload("res://world/lake_stage.gd")
const Solar=preload("res://rendering/solar_shadow_cycle_3d.gd")
var w:Node;var g:Node;var host:Node;var hz:=60;var out:=""
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
 await process_frame
func snap(name:String):
 if out.is_empty() or DisplayServer.get_name()=="headless":return
 RenderingServer.render_loop_enabled=true
 await process_frame
 await RenderingServer.frame_post_draw
 await process_frame
 await RenderingServer.frame_post_draw
 var image:=root.get_texture().get_image()
 assert(image.get_width()==1280 and image.get_height()==720)
 assert(image.save_png(out.path_join(name+".png"))==OK)
 if OS.get_environment("LUNA_SOLAR_EXPLICIT_DRAW")=="1":RenderingServer.render_loop_enabled=false
 print("NATIVE SNAP ",name)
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
 out=OS.get_environment("LUNA_SOLAR_SHADOW_PROOF")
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
 assert(renderer.physical_profile==4 and is_instance_valid(renderer.physical_renderer) and renderer.physical_renderer.current_profile==4)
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
 # The chosen midpoint is the product-default dynamic profile.
 assert(renderer.physical_profile==4);await frames(4)
 var r:Node3D=renderer.physical_renderer
 assert(r.current_profile==4 and r.metrics.has("luna") and r.rendered_meshes>30 and r.rendered_skinned>0)
 for body:RigidBody3D in g.foxes.values():assert(r.metrics.has("fauna:"+body.entity_id),str([body.species,r.metrics.keys()]))
 for id:String in w.maples:assert(r.metrics.has("tree:"+id),id)
 for id:String in ids:
  var key:String=("item:" if id in ["DONUT","HEALTH_POTION"] else "tool:")+id
  assert(r.metrics.has(key),str([key,r.metrics.keys()]))
 var names:Array[String]=["01-dawn-0600","02-noon-1200","03-sunset-1900","04-night-2300"]
 var minute_values:Array[float]=[360.,720.,1140.,1380.]
 var samples:Array[Dictionary]=[]
 for i in names.size():
  assert(g.world_clock.set_time_of_day(minute_values[i]));await frames(4)
  assert(r.sampled_minute==minute_values[i] and r.light_sample==Solar.at_minute(minute_values[i]))
  assert(r.metrics.has("luna") and r.rendered_meshes>30 and r.rendered_skinned>0)
  samples.append(r.light_sample.duplicate())
  for j in rows.size():assert(rows[j].body.get_rid()==before[j][0] and rows[j].body.global_transform.is_equal_approx(before[j][1]))
  await snap(names[i]);print("SOLAR ",names[i]," ",r.light_sample," meshes=",r.rendered_meshes)
  if is_instance_valid(w.stage.curtain):
   if i==1:assert(w.stage.curtain.material_override==w.stage.curtain_material)
   else:assert(w.stage.curtain.material_override==w.stage.curtain_grade)
   if i==3:
    # Exact pre-fix original ungraded occluder, same paused camera/pose.
    w.stage.curtain.material_override=w.stage.curtain_material
    await snap("04b-old-ungraded-curtain-night")
    w.stage.curtain.material_override=w.stage.curtain_grade
 assert(samples[0].light.x<-.8 and samples[2].light.x>.8 and samples[1].light.y>.93)
 assert(samples[1].dark==.34 and samples[3].dark<samples[1].dark*.40)
 # Every minute, incl midnight and twilight, is continuous and bounded.
 var prev:Dictionary=Solar.at_minute(1439.);var max_angle:=0.
 for i in range(1440):
  var cur:Dictionary=Solar.at_minute(float(i));max_angle=maxf(max_angle,prev.light.angle_to(cur.light))
  assert(cur.light.y>.44 and absf(cur.light.length()-1.)<.0001 and absf(cur.dark-prev.dark)<.015)
  prev=cur
 assert(max_angle<.05)
 var stopped_minute:float=g.world_clock.day_minute;var stopped_light:Dictionary=r.light_sample.duplicate()
 await frames(hz/2);assert(g.world_clock.day_minute==stopped_minute and r.light_sample==stopped_light)
 # The actual pause menu also freezes the same authoritative minute.
 g.hud.open_pause();await process_frame;assert(paused and g.hud.pause_menu.visible)
 for j in range(8):await process_frame
 assert(g.world_clock.day_minute==stopped_minute and r.light_sample==stopped_light)
 g.hud.resume_game();await frames(3);assert(not paused)
 # Native transactional world history restores the AUTHORITATIVE minute.
 var core:RefCounted=g.world_history.restore_core
 var saved:Dictionary=core.capture()
 assert(not saved.is_empty() and not core._validate(saved,false).is_empty(),core.last_rejection)
 assert(g.world_clock.set_time_of_day(600.));await frames(4)
 assert(r.light_sample!=stopped_light)
 assert(core.restore(saved),core.last_rejection);await frames(4)
 assert(g.world_clock.day_minute==stopped_minute and r.light_sample==stopped_light)
 # Ordinary acceleration uses the genuine world clock, not a local timer.
 assert(g.world_clock.set_pace_scale(2.));await frames(hz)
 assert(g.world_clock.day_minute>stopped_minute and r.sampled_minute==g.world_clock.day_minute)
 assert(g.world_clock.set_time_of_day(280.));g.world_clock.affects_luna=false;g.world_clock.enter_superposition();await frames(4)
 var start_time:float=g.world_clock.world_seconds;var start_minute:float=g.world_clock.day_minute
 var reel:=OS.get_environment("LUNA_SOLAR_SHADOW_REEL")
 if not reel.is_empty() and DisplayServer.get_name()!="headless":
  DirAccess.make_dir_recursive_absolute(reel)
  # The existing Superposition accelerates calendar time by 300 min/sec.
  # Record actual rendering frames, not a post-production shadow overlay.
  RenderingServer.render_loop_enabled=true
  for k in range(150):
   await process_frame;await RenderingServer.frame_post_draw
   var img:=root.get_texture().get_image();assert(img.get_size()==Vector2i(1280,720))
   assert(img.save_png(reel.path_join("frame-%05d.png"%k))==OK)
  if OS.get_environment("LUNA_SOLAR_EXPLICIT_DRAW")=="1":RenderingServer.render_loop_enabled=false
 else:await frames(hz/2)
 assert(g.world_clock.superposition_active() and g.world_clock.world_seconds>start_time and g.world_clock.day_minute!=start_minute)
 assert(r.sampled_minute==g.world_clock.day_minute and r.light_sample==Solar.at_minute(r.sampled_minute))
 await snap("05-superposition-authoritative-clock")
 # Real White Void freezes the old calendar and has no outdoor sun.
 var temporal:Node3D=w.temporal_realm;var realm:Node3D=temporal.realm
 g.world_clock.affects_luna=true
 Input.action_press("walk_right")
 for i in range(20):
  if temporal.escaping():break
  await physics_frame
 Input.action_release("walk_right");assert(temporal.escaping())
 for i in range(300):
  if realm.active and not temporal.escaping():break
  await physics_frame
 assert(realm.active and not temporal.escaping());await frames(5)
 var frozen:float=g.world_clock.precise_minute_of_day();var frozen_world:float=g.world_clock.world_seconds
 assert(r.sampled_region=="void" and r.light_sample==Solar.VOID and r.metrics.has("luna"),str([r.sampled_region,r.metrics.keys()]))
 assert(r.metrics.size()==1)
 await frames(hz/2);assert(g.world_clock.precise_minute_of_day()==frozen and g.world_clock.world_seconds==frozen_world and r.light_sample==Solar.VOID)
 await snap("06-white-void-neutral-frozen")
 var home_event:=InputEventKey.new();home_event.physical_keycode=KEY_HOME;home_event.keycode=KEY_HOME;home_event.pressed=true;root.push_input(home_event,true)
 await frames(4);assert(not realm.active)
 assert(r.sampled_region=="meadow" and r.light_sample==Solar.at_minute(g.world_clock.precise_minute_of_day()))
 # Lake is an interior, with one authored low cool light for actual geometry;
 # it cannot inherit either outdoor sunset or a new independent clock.
 w.lake.arrive_via_portal(w.lake.cave);await frames(4)
 var dry:=Vector3.INF
 for x in range(220,1080,12):
  for y in range(360,735,12):
   var q:Vector3=Lake.ground_point(Vector2(x,y))
   q.y=w.stage.height_at(Vector2(q.x,q.z),-99.)
   if q.y>=-4. and w.stage.is_walkable(q) and not w.stage.liquid_contact(q):dry=q;break
  if dry.is_finite():break
 assert(dry.is_finite())
 w.player.global_position=dry+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz)
 assert(r.sampled_region=="lake" and r.light_sample==Solar.INTERIOR and r.metrics.has("luna"))
 await snap("07-lake-interior-neutral")
 w.stage.set_underlayer(true);await frames(3);assert(r.current_profile==0 and not r.receiver_root.visible)
 renderer.set_physical_profile(0);assert(not r.receiver_root.visible)
 w.stage.set_underlayer(false);await frames(3);assert(renderer.physical_profile==0 and w.shadow.visible)
 renderer.set_physical_profile(4);await frames(3);assert(r.current_profile==4 and r.receiver_root.visible and not w.shadow.visible)
 print("PASS solar mesh shadows: default .34, exact time keys and continuity, real menu pause, STOP, native history restore, 2x and Superposition, frozen White Void, fixed lake, underlayer, fps=",hz," shell=",is_instance_valid(host));quit()
