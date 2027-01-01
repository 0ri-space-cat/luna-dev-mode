extends "res://qa/alchemy_glow_3d.gd"
func open_lab():
 motion(Vector2(640,90)) # ordinary E near a pointed item picks it up first
 await super.open_lab()
func _witness():
 var sg:Node=builder.staging_game;var service:Node=sg.alchemy.item_glow
 var item:Dictionary=sg.inventory.records.catalog;var food:Dictionary=sg.pockets.records.DONUT
 witness={"snapshot":service.snapshot(),"catalog_rid":item.body.get_rid(),"food_rid":food.body.get_rid(),"catalog_parent":service.rows["artifacts:catalog"].light.get_parent()==item.model,"food_parent":service.rows["pockets:DONUT"].light.get_parent()==food.model,"isolated":sg.world.get_world_3d()!=w.get_world_3d()}
func _aim_item(b:RigidBody3D)->Vector2:
 for offset:Vector3 in [Vector3.ZERO,Vector3.UP*.04,Vector3.UP*.08,Vector3.DOWN*.02]:
  var point:Vector2=w.camera.unproject_position(b.global_position+offset)
  var ray:Dictionary=g.cursor_ray(point)
  if not ray.is_empty() and ray.collider==b:return point
 return Vector2.INF
func _throw_item(id:String,b:RigidBody3D,target:String):
 var point:=_aim_item(b)
 assert(point.is_finite(),str([b.global_position,target]))
 assert(p.active_id()==id);click(point);await frames(3);assert(not p.owns(id) and a.flights.size()==1)
 for i in hz*2:
  if a.flights.is_empty():break
  await frames(1)
 assert(a.flights.is_empty() and a.last_launch_hit.target==target,str([a.last_launch_hit,b.global_position,target]))
func run():
 hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_ITEMGLOW_PROOF");shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh()
 w.player.position=Stage.ground_point(Vector2(650,420))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 var at:Vector3=w.player.global_position
 var id:String=await brew(["Limbo","Lumo"]);await drink(id);await frames(4)
 var inv:Node=g.inventory
 var item_at:Vector3=inv.floor_anchor("catalog",at+Vector3.RIGHT*.78,inv.REACH);assert(item_at.is_finite())
 inv.commit_ground("catalog",item_at);await frames(hz)
 var item:RigidBody3D=inv.records.catalog.body;var item_model:Node3D=inv.records.catalog.model;var item_rid:RID=item.get_rid()
 var food_drop:Vector3=p._floor_anchor(p.records.DONUT,at+Vector3.LEFT*.79);assert(food_drop.is_finite());p._place(p.records.DONUT,food_drop);p._sync();await frames(hz)
 var food:RigidBody3D=p.records.DONUT.body;var food_model:Node3D=p.records.DONUT.model;var food_rid:RID=food.get_rid()
 await shot("01-real-night-items")
 id=await brew(["Lumo"]);await _throw_item(id,item,"catalog");await frames(5)
 var service:Node=a.item_glow;var item_row:Dictionary=service.rows["artifacts:catalog"]
 assert(item.has_meta("alchemy_item_glow") and item_row.light is OmniLight3D and item_row.light.get_parent()==item_model and item.get_rid()==item_rid and a.glow_sources().size()==1)
 assert(w.daylight.local_shade(item.global_position).r>w.daylight.outside_ambient.r+.1);await shot("02-real-catalog-glow")
 id=await brew(["Lumo"]);await _throw_item(id,food,"DONUT");await frames(4)
 var food_row:Dictionary=service.rows["pockets:DONUT"]
 assert(food.has_meta("alchemy_item_glow") and food_row.light.get_parent()==food_model and food.get_rid()==food_rid and a.glow_sources().size()==2)
 await shot("03-independent-real-item-lights")
 # Actual E pickup; a stowed light is hidden and preserves duration.
 var point:=_aim_item(item);motion(point);tap(KEY_E);await frames(4)
 assert(inv.carried("catalog") and item.get_rid()==item_rid and item_row.light.get_parent()==item_model and not item.visible)
 g.select_tool("wand");await frames(5);var left:float=item_row.remaining
 await frames(hz);assert(item_row.remaining==left and a.glow_sources().size()==1)
 await shot("04-stowed-catalog-paused")
 # Redrop actual same record in the world through the normal custody API.
 var target:Vector3=at+Vector3.BACK*.9
 target.y=w.stage.height_at(Vector2(target.x,target.z),-4.)
 assert(inv.drop_at_screen("catalog",w.camera.unproject_position(target)))
 await frames(hz);assert(not inv.carried("catalog") and item.get_rid()==item_rid and item_row.light.get_parent()==item_model and item_row.remaining<left and a.glow_sources().size()==2)
 await shot("05-same-catalog-redropped")
 # Explicit stow via the same physical pocket pickup contract.
 assert(p._store(p.records.DONUT,p.first_free_slot()));await frames(hz/2);p.deselect()
 assert(p.records.DONUT.slot>=0 and food.get_rid()==food_rid and not food.visible and a.glow_sources().size()==1)
 await _quiet()
 var core:RefCounted=g.world_history.restore_core;var temporal:Dictionary=core.capture();assert(not temporal.is_empty() and temporal.item_glows.artifacts.has("catalog") and temporal.item_glows.pockets.has("DONUT"))
 var expected:Dictionary=temporal.item_glows.duplicate(true);await frames(hz);assert(service.snapshot().artifacts.catalog<expected.artifacts.catalog and service.snapshot().pockets.DONUT==expected.pockets.DONUT)
 var forged:Dictionary=temporal.duplicate(true);forged.item_glows.artifacts.NONEXISTENT=12.;assert(core._validate(forged).is_empty())
 assert(core.restore(temporal),core.last_rejection);assert(service.snapshot()==expected and item.get_rid()==item_rid and food.get_rid()==food_rid)
 await frames(4);await _quiet()
 var path:="user://luna_hybrid_profile_qa_itemglow_%s_%s.json"%["shell" if shell_mode else "world",hz]
 for suffix:String in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 builder=Builder.new();root.add_child(builder);var store:=Store.new();builder.staging_restored.connect(_witness)
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection);var saved:Dictionary=store.read(Profile3D.valid_payload,path)
 assert(witness.isolated and witness.catalog_parent and witness.food_parent and witness.catalog_rid!=item_rid and witness.food_rid!=food_rid and witness.snapshot==saved.core.item_glows)
 builder.queue_free()
 if shell_mode:host.queue_free()
 else:w.queue_free()
 current_scene=null;await frames(3);await _fresh();g.set_meta(&"profile_import_staging",true);var profile:=Profile3D.new();assert(profile.restore_staging(g,saved),profile.last_rejection)
 service=a.item_glow;inv=g.inventory;item=inv.records.catalog.body;food=p.records.DONUT.body
 assert(item.get_rid()!=item_rid and food.get_rid()!=food_rid and service.snapshot()==saved.core.item_glows and service.rows["artifacts:catalog"].light.get_parent()==inv.records.catalog.model)
 await frames(5);await shot("06-fresh-profile-real-items")
 id=await brew(["Limbo"]);await _throw_item(id,item,"catalog");await frames(5);assert(not item.has_meta("alchemy_item_glow") and food.has_meta("alchemy_item_glow") and a.glow_sources().is_empty())
 await _quiet();await frames(hz)
 var h:Node=g.world_history;var before_consumption:Dictionary=h.checkpoint(.1);assert(not before_consumption.is_empty() and before_consumption.state.core_restore_ready)
 var actual_food_rid:RID=food.get_rid();var actual_food_model:Node3D=p.records.DONUT.model
 var saved_glow:float=before_consumption.state.core.item_glows.pockets.DONUT
 assert(p.select_slot(p.records.DONUT.slot));tap(KEY_E);await frames(hz)
 assert(not p.owns("DONUT") and service.rows.is_empty());await shot("07-cleared-and-consumed-no-orphan")
 await _quiet();assert(h.restore_checkpoint(before_consumption),h.last_restore_rejection)
 assert(p.owns("DONUT") and p.records.DONUT.body==food and food.get_rid()==actual_food_rid and p.records.DONUT.model==actual_food_model and service.rows["pockets:DONUT"].light.get_parent()==actual_food_model and absf(float(service.snapshot().pockets.DONUT)-saved_glow)<.001)
 await frames(4);assert(p.select_slot(p.records.DONUT.slot));tap(KEY_E);await frames(hz)
 assert(not p.owns("DONUT") and service.rows.is_empty())
 for suffix:String in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS R08 actual tool and food item Lumo contact, independent true light and custody pause, same RID history, fresh disk, Clear/consume and same-body glow rewind ",hz," shell=",shell_mode);quit()
