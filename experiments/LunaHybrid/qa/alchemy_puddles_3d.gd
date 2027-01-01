extends "res://qa/alchemy_glow_3d.gd"
## Native finite bottle, contact, dry geometry and history/portable regression.
func _real_throw(id:String,screen:Vector2):
 assert(p.active_id()==id)
 a.last_launch_hit.clear()
 click(screen)
 # The genuine terminal event may precede the next displayed frame on a
 # slower renderer. Observe real finite custody and actual terminal receipt,
 # not the transient number of in-flight models on an arbitrary frame.
 for i in hz*3:
  if not p.owns(id) and a.flights.is_empty() and not a.last_launch_hit.is_empty():return
  await physics_frame
 assert(false,"real bottle never reached surface "+str([p.owns(id),a.flights.size(),a.last_launch_hit]))
func _ground_throw(id:String,at:Vector3):
 await _real_throw(id,w.camera.unproject_position(at))
func _place_luna(at:Vector3):
 w.player.global_position=at+Vector3.UP*.075;w.player.velocity=Vector3.ZERO;w.player.reset_physics_interpolation()
 for i in hz:
  await physics_frame
  if w.player.is_on_floor() and w.player.global_position.distance_to(at)<.07:return
 assert(false,"actual Luna footing not established "+str([at,w.player.global_position,w.player.is_on_floor()]))
func _actual_contact(row:Dictionary)->bool:
 if not w.player.is_on_floor() or absf(w.player.global_position.y-row.at.y)>.065:return false
 var rel:=Vector2(w.player.global_position.x-row.at.x,w.player.global_position.z-row.at.z)
 var gain:=maxf(.10,smoothstep(0.,.25,8.5-float(row.remaining)))
 var local:=rel/gain;var outline:PackedVector2Array=row.poly
 if Geometry2D.is_point_in_polygon(local,outline):return true
 for i in outline.size():
  if local.distance_to(Geometry2D.get_closest_point_to_segment(local,outline[i],outline[(i+1)%outline.size()]))*gain<=w.collider.shape.radius*.7:return true
 return false
func _pool_witness():
 var sg:Node=builder.staging_game
 witness={"rows":sg.alchemy.puddles.snapshot(),"isolated":sg.world.get_world_3d()!=w.get_world_3d()}
func run():
 hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_PUDDLE_PROOF");shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh()
 var spill:Node=a.puddles;var heal:Array=Recipes.effects("ALC-R12")
 assert(spill.supported_effects(heal) and not spill.supported_effects(Recipes.effects("ALC-R03")))
 w.player.global_position=Stage.ground_point(Vector2(650,420))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(ceili(hz*.4))
 var fox:RigidBody3D=await target_fox();fox.relocate_local(w.player.global_position+Vector3.RIGHT*.90);await frames(ceili(hz*.3));fox.hp=30;fox.record.set_parameter("health",30);var rid:RID=fox.get_rid()
 var id:String=await brew(["Eterna"]);await _real_throw(id,w.camera.unproject_position(fox.global_position+Vector3.UP*.35));assert(a.last_launch_hit.get("target")==fox.entity_id,str(a.last_launch_hit))
 assert(spill.rows.size()==1,"direct potion didn't spill "+str(a.last_launch_hit))
 var r:Dictionary=spill.rows[0];assert(not r.has("fall_speed") and fox.entity_id in r.hit and fox.hp>=55 and fox.hp<=57,str([r,fox.hp]))
 await shot("01-direct-heal-native-pink-liquid")
 # Native actual body grounding, eligible player crosses the same physical liquid.
 g.health=30.;var point:Vector3=r.at
 fox.relocate_local(point+Vector3.RIGHT*1.8);await frames(ceili(hz*.2));assert(fox.global_position.distance_to(point)>.9)
 # Walk through the actual liquid with the same gameplay input as a player.
 var in_action:="walk_right" if point.x>w.player.global_position.x else "walk_left"
 var out_action:="walk_left" if in_action=="walk_right" else "walk_right"
 Input.action_press(in_action)
 for i in hz*2:
  if "@LUNA" in r.hit:break
  await physics_frame
 Input.action_release(in_action);await frames(2)
 assert("@LUNA" in r.hit and g.health>=55. and g.health<=57. and fox.hp>=55 and fox.hp<=60 and fox.get_rid()==rid,str([r.hit,g.health,fox.hp,w.player.global_position,w.player.is_on_floor(),point,r.remaining,fox.global_position]))
 await shot("02-luna-crosses-same-liquid")
 Input.action_press(out_action)
 for i in hz*3:
  if not _actual_contact(r) and w.player.global_position.distance_to(point)>.95:break
  await physics_frame
 Input.action_release(out_action);await frames(2)
 assert(not _actual_contact(r) and w.player.global_position.distance_to(point)>.85,str(["exit",w.player.global_position,point,r.remaining]))
 var hp_before:float=g.health;var regen_before:float=a.state[w.player.get_instance_id()].regen
 Input.action_press(in_action)
 for i in hz*3:
  if _actual_contact(r) and w.player.global_position.distance_to(point)<.38:break
  await physics_frame
 Input.action_release(in_action);await frames(2)
 var regen_after:float=a.state[w.player.get_instance_id()].regen
 var earned_regen:=ceili(regen_before)-ceili(regen_after)
 assert(_actual_contact(r) and r.hit.count("@LUNA")==1 and g.health-hp_before<=float(earned_regen)+.001,str(["reentry",w.player.global_position,point,g.health,hp_before,regen_before,regen_after,r.hit,r.remaining]))
 await _quiet();var core:RefCounted=g.world_history.restore_core;var temporal:Dictionary=core.capture()
 assert(not temporal.is_empty() and temporal.potion_puddles.size()==1)
 var left:float=temporal.potion_puddles[0].remaining;await frames(hz/2)
 assert(spill.rows[0].remaining<left and core.restore(temporal),core.last_rejection)
 assert(spill.snapshot()==temporal.potion_puddles and fox.get_rid()==rid)
 var invalid:Dictionary=temporal.duplicate(true);invalid.potion_puddles[0].hit.append("FAKE_RECEIVER")
 assert(core._validate(invalid).is_empty() and spill.snapshot()==temporal.potion_puddles)
 await frames(2);await _quiet()
 var path:="user://luna_hybrid_profile_qa_puddle_%s_%s.json"%["shell" if shell_mode else "world",hz]
 for suffix:String in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 builder=Builder.new();root.add_child(builder);var store:=Store.new();builder.staging_restored.connect(_pool_witness)
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var saved:Dictionary=store.read(Profile3D.valid_payload,path);assert(witness.isolated and core._canon(witness.rows)==core._canon(saved.core.potion_puddles) and not witness.rows.is_empty(),str([witness,saved.core.potion_puddles]))
 builder.queue_free();await frames(2)
 # Restore fixture: clear this one pool before checking unrelated terminal geometry.
 spill.restore([])
 var ground:=Vector3.INF;var wet:=Vector3.INF
 for x in range(140,1130,10):
  for y in range(120,640,10):
   var q:=Stage.ground_point(Vector2(x,y))
   if w.lake.meadow.in_water(q):wet=q
   elif ground==Vector3.INF and q.distance_to(w.player.global_position)>.85 and q.distance_to(w.player.global_position)<1.9 and q.distance_to(fox.global_position)>.8 and spill._support(q) and spill._fit("PUDDLE_THROW_TEST",q,spill.RADIUS).size()==60:ground=q
  if wet.is_finite() and ground.is_finite():break
 assert(ground.is_finite() and wet.is_finite())
 fox.relocate_local(point+Vector3.RIGHT*1.8)
 id=await brew(["Eterna"]);await _ground_throw(id,ground);await frames(3)
 assert(spill.rows.size()==1 and spill.rows[0].hit.is_empty(),str([a.last_launch_hit,spill.snapshot()]))
 await shot("03-ground-throw-real-puddle")
 spill.restore([]);spill.spill_throw("wet-fixture",heal,wet)
 assert(spill.rows.is_empty())
 spill.spill_throw("falling-fixture",heal,ground+Vector3.UP*.8)
 assert(spill.rows.size()==1 and spill.rows[0].has("fall_speed"))
 await shot("04-falling-droplets")
 await frames(ceili(hz*.5));assert(spill.rows.size()==1 and not spill.rows[0].has("fall_speed") and spill.rows[0].at.distance_to(ground)<.05)
 # During the original 0.25s growth, do not dose a receiver outside visible liquid.
 spill.restore([])
 var hero_foot:Vector3=w.player.global_position
 var expansion_center:=hero_foot+Vector3.RIGHT*.48
 expansion_center.y=0.
 if not spill._support(expansion_center):expansion_center=hero_foot+Vector3.LEFT*.48;expansion_center.y=0.
 assert(spill._support(expansion_center))
 spill.spill_throw("growth-fixture",heal,expansion_center)
 assert(spill.rows.size()==1)
 var growth_row:Dictionary=spill.rows[0]
 spill._contact(growth_row,w.player);assert(not "@LUNA" in growth_row.hit)
 await frames(ceili(hz*.30));assert("@LUNA" in growth_row.hit)
 # Verify both settled and reserved incoming quotas; do not spend a physical pocket at cap.
 spill.restore([])
 for i in 12:spill.spill_throw("cap-fixture-%d"%i,heal,ground)
 assert(spill.rows.size()==12 and not spill.can_reserve([]))
 id=await brew(["Eterna"]);click(w.camera.unproject_position(ground));await frames(3);assert(p.owns(id) and a.flights.is_empty())
 spill.restore([])
 var reservations:Array=[]
 for i in 12:reservations.append({"puddle":true})
 assert(not spill.can_reserve(reservations) and spill.can_reserve(reservations.slice(0,11)))
 spill.spill_throw("expiry",heal,ground);assert(spill.rows.size()==1)
 # Both authored regions use their own actual mesh, not screen-space decor.
 var lake:Node3D=w.lake.cave;var lake_dry:=Vector3.INF;var lake_wet:=Vector3.INF
 for x in range(195,1090,16):
  for y in range(310,720,16):
   var q:Vector3=lake.ground_point(Vector2(x,y))
   if lake.in_water(q):lake_wet=q
   elif not lake_dry.is_finite() and spill._support(q) and spill._fit("PUDDLE_THROW_TEST",q,spill.RADIUS).size()==60:lake_dry=q
  if lake_dry.is_finite() and lake_wet.is_finite():break
 assert(lake_dry.is_finite() and lake_wet.is_finite())
 spill.spill_throw("lake-dry",heal,lake_dry);spill.spill_throw("lake-wet",heal,lake_wet)
 assert(spill.rows.size()==2 and spill.stage_at(spill.rows[1].at)==lake and not spill.rows[1].has("fall_speed"))
 var bad:Vector3=lake_wet
 assert(not spill._segment(lake_dry,bad,spill.rows[1].tris))
 spill.restore([spill.snapshot()[0]])
 var remain:float=spill.rows[0].remaining
 assert(g.world_clock.set_pace_scale(0.));await frames(hz);assert(is_equal_approx(spill.rows[0].remaining,remain))
 assert(g.world_clock.set_pace_scale(1.));await frames(ceili(hz*8.6));assert(spill.rows.is_empty())
 await _wall_probe(heal)
 print("PASS native lab Eterna real throw/contact one logical dose, no re-entry heal, dry/wet/falling, exact history and portable staging, finite cap reservation, STOP and expiry ",hz," shell=",shell_mode)
 quit()

func _wall_probe(heal:Array):
 var spill:Node=a.puddles
 var stage:Node3D=w.lake.meadow;var inside:=Vector3.INF;var beyond:=Vector3.INF;var wall:Dictionary={}
 for i in stage.walk_poly.size():
  var x:Vector2=stage.walk_poly[i];var y:Vector2=stage.walk_poly[(i+1)%stage.walk_poly.size()]
  for fraction in [.25,.5,.75]:
   var middle:Vector2=x.lerp(y,fraction);var n:=Vector2(-(y-x).y,(y-x).x).normalized()
   for direction in [-1.,1.]:
    var p:=Stage.ground_point(middle+n*direction*16.);var q:=Stage.ground_point(middle-n*direction*24.)
    if not spill._support(p) or stage.is_walkable(q):continue
    var h:Dictionary=spill._ray(p+Vector3.UP*.028,q+Vector3.UP*.028)
    if h.is_empty() or h.collider.get_meta("structure_role","")!="wall":continue
    var poly:PackedVector2Array=spill._fit("PUDDLE_THROW_TEST",p,spill.RADIUS)
    if poly.size()!=60:continue
    inside=p;beyond=q;wall=h;break
   if inside.is_finite():break
  if inside.is_finite():break
 assert(inside.is_finite(),"No valid actual wall-edge sample")
 spill.spill_throw("actual-wall-edge",heal,inside)
 assert(spill.rows.size()==1)
 var r:Dictionary=spill.rows[0]
 assert(not spill._segment(inside,beyond,r.tris))
 for v:Vector2 in r.poly:
  var end:=inside+Vector3(v.x,0.,v.y)
  assert(spill._ray(inside+Vector3.UP*.028,end+Vector3.UP*.028).is_empty() and stage.is_walkable(end))
 # Wall impact at height; same xz column falls onto local dry floor, never teleports.
 var camera_at:=inside+(inside-beyond).normalized()*.9
 if spill._support(camera_at):
  await _place_luna(camera_at);await frames(ceili(hz*.4))
 await shot("05-actual-wall-clipped-liquid")
 spill.restore([])
 var column:Vector3=wall.position+Vector3(wall.normal)*.07;column.y=.65
 spill.spill_throw("actual-wall-contact",heal,column)
 assert(spill.rows.size()==1 and spill.rows[0].has("fall_speed"))
 await frames(hz);assert(spill.rows.size()==1 and not spill.rows[0].has("fall_speed") and Vector2(spill.rows[0].at.x,spill.rows[0].at.z).distance_to(Vector2(column.x,column.z))<.001)
 print("PASS actual authored wall ray, pool clipping, no cross-wall contact, falling impact column preserved: ",wall.collider.name," ",inside)
