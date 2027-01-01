extends "res://qa/direct_hack_3d.gd"
const Profile=preload("res://shell/profile_checkpoint_3d.gd")
var reel:=""
var ix:=0
func cap(n:int):
 for i in n:
  if reel.is_empty() or DisplayServer.get_name()=="headless":await frames(1);continue
  await RenderingServer.frame_post_draw
  assert(root.get_texture().get_image().save_jpg(reel.path_join("%04d.jpg"%ix),.94)==OK)
  ix+=1;await process_frame
func open_donut(r:Dictionary):
 face(r.body.global_position-w.player.global_position);motion(aim("DONUT"));await frames(3)
 tap(KEY_E);await frames(ceili(hz*1.2))
 assert(ui.editor.visible and ui.editor.id=="DONUT" and ui.editor.controls.has("size"),str([g.direct_hack.pending,g.direct_hack.last_bonk_failure,ui.editor.id]))
func check_size(r:Dictionary,size:float,rid:RID,model:Node3D):
 assert(r.body.get_rid()==rid and r.model==model and is_equal_approx(float(r.size),size))
 assert(absf(float(r.size_current)-size)<.002 and not p.size_busy(r))
 assert(r.collider.shape.size.distance_to(r.base_box*size)<.003)
 assert(r.ground_transform.basis.get_scale().distance_to(Vector3.ONE*size)<.003)
 assert(r.model.transform.is_equal_approx(r.ground_transform))
func fresh():
 w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;ui=g.hud;p=g.pockets
 w.player.position=Stage.ground_point(Vector2(640.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
 var i:=0
 for b:RigidBody3D in g.foxes.values():
  b.record.set_parameter("ai_enabled",false);b.capture()
  await frames(2)
  var at:Vector3=w.player.position+Vector3(cos(i*TAU/3.),0,sin(i*TAU/3.))*1.65
  at.y=w.stage.height_at(Vector2(at.x,at.z),-4.);assert(b.release_at(at));i+=1
 await frames(hz)
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 reel=OS.get_environment("FOOD_SIZE_REEL");if not reel.is_empty():DirAccess.make_dir_recursive_absolute(reel)
 await fresh()
 var r:Dictionary=p.records.DONUT;var rid:RID=r.body.get_rid();var model:Node3D=r.model
 assert(not p.request_food_size(r,2.) and not p.valid_food_size(2.01))
 check_size(r,1.,rid,model)
 tap(KEY_I);await frames(2);await drag(ui.hud.slot_visual_rect(r.slot).get_center(),safe_drop(r));await frames(ceili(hz*1.1))
 if ui.hud.bag_open:tap(KEY_I);await frames(2)
 assert(r.slot<0 and p._reachable(r))
 var position:Vector3=r.body.global_position
 var far:Vector3=(position-w.player.global_position);far.y=0.;far=far.normalized()
 var wall:=StaticBody3D.new();wall.collision_layer=8;w.add_child(wall)
 var c:=CollisionShape3D.new();var shape:=BoxShape3D.new();shape.size=Vector3(.09,.30,.09);c.shape=shape;wall.add_child(c)
 wall.global_position=position+far*.28+Vector3.UP*.10
 await frames(3)
 await open_donut(r)
 g.apply_hack("DONUT",{"size":2.,"portions":4});assert(ui.editor.visible and r.portions==1 and r.size==1.)
 ui.close_hack();wall.queue_free();await frames(hz)
 var core:RefCounted=g.world_history.restore_core
 var before:Dictionary=core.capture()
 assert(not before.is_empty() and not core._validate(before).is_empty(),core.last_rejection)
 await open_donut(r);await cap(8)
 ui.editor.controls.size.value=2.;await save()
 assert(not ui.editor.visible and r.size==2. and p.size_busy(r))
 assert(core.capture(true).is_empty(),"mixed physical size cannot become a quiet checkpoint")
 var changed:=false
 for i in hz*2:
  if p.size_busy(r):
   assert(r.collider.shape.size.distance_to(r.base_box*float(r.size_current))<.003)
   assert(r.ground_transform.basis.get_scale().distance_to(Vector3.ONE*float(r.size_current))<.003)
   if r.size_current>1.1 and r.size_current<1.95:changed=true
  await cap(1)
 assert(changed)
 check_size(r,2.,rid,model)
 assert(r.body.global_position.distance_to(position)<.35 and p._reachable(r))
 var after:Dictionary=core.capture()
 assert(not after.is_empty() and not core._validate(after).is_empty(),core.last_rejection)
 await screenshot("food-size-giant")
 # Same real actor can undo the scale using the full atomic history:
 # the planned shape is the saved size, not the current big collider.
 assert(core.restore(before),core.last_rejection);check_size(r,1.,rid,model)
 await frames(hz)
 assert(core.restore(after),core.last_rejection);check_size(r,2.,rid,model)
 await frames(hz)
 var payload:Dictionary=Profile.new().capture(g)
 assert(not payload.is_empty())
 var size_rows:Array=payload.core.pockets.items.filter(func(row):return row.id=="DONUT")
 assert(size_rows.size()==1 and is_equal_approx(float(size_rows[0].size),2.))
 root.remove_child(w);w.queue_free();await process_frame;await fresh()
 g.set_meta("profile_import_staging",true)
 var profile:=Profile.new()
 assert(profile.restore_staging(g,payload),profile.last_rejection)
 r=p.records.DONUT;assert(r.body.get_rid()!=rid and r.model!=model)
 check_size(r,2.,r.body.get_rid(),r.model)
 assert(r.slot<0 and r.body.visible and not r.body.freeze)
 g.remove_meta("profile_import_staging")
 await frames(hz)
 # A stored editor modifies the same physical food, not the HUD art.
 var restored_rid:RID=r.body.get_rid();var restored_model:Node3D=r.model
 motion(aim("DONUT"));tap(KEY_F);await frames(ceili(hz*.65))
 assert(r.slot>=0 and r.body.freeze and r.body.get_rid()==restored_rid)
 if not ui.hud.bag_open:tap(KEY_I);await frames(2)
 if p.selected():click(ui.hud.tool_center());await frames(3)
 assert(not p.selected())
 # Knowledge fixture only; real authority and all hold/input paths were
 # separately exercised by direct_hack_3d and discovery_group_3d.
 g.direct_hack.flags.HACK_VIA_CURSOR=true
 g.direct_hack.discoveries.interface=true
 var item_point:Vector2=ui.hud.slot_visual_rect(r.slot).get_center()
 motion(item_point);button(item_point,true);await frames(ceili(hz*3.15));button(item_point,false)
 assert(ui.editor.visible and ui.editor.id=="ITEM_DONUT" and ui.editor.controls.has("size"),str([ui.editor.id,g.direct_hack.pending]))
 ui.editor.controls.size.value=.72;await save();await frames(hz*2)
 assert(not ui.editor.visible and r.slot>=0 and r.body.freeze)
 check_size(r,.72,restored_rid,restored_model)
 await drag(ui.hud.slot_visual_rect(r.slot).get_center(),safe_drop(r));await frames(ceili(hz*1.1))
 assert(r.slot<0 and r.body.visible and not r.body.freeze)
 check_size(r,.72,restored_rid,restored_model)
 print("PASS real food size through actual E editor, blocked atomic growth, same model/RID, validated spring, rewind and independent portable profile ",hz)
 quit()
