extends "res://qa/portable_profile_clones_3d.gd"
## Real successful editor Copy and real Lake ordinary fauna birth are
## distinct physical provenance, never disguised as Catalog printing.
var witnessed_fauna:Dictionary={}
func _witness_fauna():
 var sw:Node=builder.staging_world;var sg:Node=builder.staging_game;var rows:Dictionary={}
 for id:String in sg.foxes:
  var b:RigidBody3D=sg.foxes[id]
  rows[id]={"row":sg.world_history.restore_core._fauna_snapshot(b),"rid":b.get_rid(),"model":b.model.get_instance_id(),"native":b.collider.shape is CapsuleShape3D and b.get_parent()==sg and b.collision_layer==4 and b.model.visible}
 witnessed_fauna={"rows":rows,"order":sg.foxes.keys(),"serial":sg.serial,"lake_count":sw.lake.fauna_count,"region":sg.camera_runtime.region(),"isolated":sw.get_world_3d()!=w.get_world_3d()}
func _assert_fauna(payload:Dictionary)->bool:
 var raw:Dictionary=payload.core
 assert(witnessed_fauna.isolated and witnessed_fauna.region==raw.region and witnessed_fauna.serial==int(raw.serial) and witnessed_fauna.lake_count==int(raw.lake_fauna_count) and witnessed_fauna.order==raw.fauna_order)
 for id:String in raw.fauna_order:
  var r:Dictionary=witnessed_fauna.rows[id];var b:RigidBody3D=g.foxes[id];var want:Dictionary=raw.fauna[id];var row:Dictionary=r.row
  assert(r.rid!=b.get_rid() and r.model!=b.model.get_instance_id() and r.native)
  assert(row.spawn_origin==want.spawn_origin and row.spawn_parent==want.spawn_parent and row.lake_copy_index==want.lake_copy_index and row.catalog_printed==want.catalog_printed and row.species==want.species and row.hp==want.hp and row.color==want.color and row.rng==want.rng and absf(float(row.hue)-float(want.hue))<.001)
  assert(g.world_history.restore_core.read_vec(row.position).distance_to(g.world_history.restore_core.read_vec(want.position))<.004 and absf(float(row.size)-float(want.size))<.001 and Store._canonical(row.parameters)==Store._canonical(want.parameters))
 return true
func _editor_copy(b:RigidBody3D)->RigidBody3D:
 g.select_tool("wand");await frames(3)
 if not g.ordinary_hack_reachable(b):
  for dir:Vector3 in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
   var near:Vector3=g.floor_point(b.global_position+dir*.87)
   if not near.is_finite() or not w.stage.is_walkable(near) or w.stage.in_water(near):continue
   await _ground(near)
   if g.ordinary_hack_reachable(b):break
 assert(g.ordinary_hack_reachable(b))
 face(b.global_position-w.player.global_position);motion(target(b));await frames(3)
 tap(KEY_E);await frames(ceili(hz*2.7));assert(ui.editor.visible and ui.editor.id==b.entity_id)
 var copy_button:Button
 for child:Node in ui.editor.get_children():
  if child is Button and child.tooltip_text=="Копировать":copy_button=child;break
 assert(is_instance_valid(copy_button) and not copy_button.disabled)
 var before:Array=g.foxes.keys().duplicate();click(copy_button.get_global_rect().get_center());await frames(3)
 assert(g.foxes.size()==before.size()+1 and not ui.editor.visible)
 for id:String in g.foxes:
  if not before.has(id):return g.foxes[id]
 assert(false,"Real editor did not create an independent body");return null
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_PROFILE_FAUNA_COPIES_PROOF");shell=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh()
 var original:RigidBody3D=g.foxes.MEADOWS_FOX;var source_rid:RID=original.get_rid();var player_rid:RID=w.player.get_rid()
 # Existing ordinary physical source, actual HP and paint. Both copying
 # mechanisms preserve the values rather than creating a stock fox.
 original.damage(17);original.begin_recolor(Color("#74d8aa"),.43);await frames(hz*2)
 assert(original.hp==83 and absf(original.remote_hue-.43)<.001 and original.color_progress>=1.)
 var copy:RigidBody3D=await _editor_copy(original);var copy_id:String=copy.entity_id;var copy_rid:RID=copy.get_rid()
 assert(copy_rid!=source_rid and copy.hp==83 and copy.paint_color==original.paint_color and copy.get_meta(&"profile_spawn_origin")=="hack_copy" and copy.get_meta(&"profile_spawn_parent")==original.entity_id and not copy.get_meta(&"catalog_printed",false))
 await frames(hz);await screenshot("01-actual-hack-copy")
 await _travel();assert(w.lake.inside)
 # Test fixture transfers the actual original using capture/release,
 # then Lake's genuine depth collision creates the independent newborn.
 original.capture();await frames(3)
 var deep:=Lake.ground_point(Vector2(900.,Lake.shore_y(900.)-42.))
 assert(original.release_at(deep));await _ground(Lake.ground_point(Vector2(520.,665.)))
 for i in hz*4:
  if w.lake.fauna_count>0:break
  await frames(1)
 assert(w.lake.fauna_count==1 and w.lake.clones.is_empty())
 var born:RigidBody3D
 for body:RigidBody3D in g.foxes.values():
  if body.get_meta(&"profile_spawn_origin","")=="lake_copy":born=body;break
 assert(is_instance_valid(born));var lake_id:String=born.entity_id;var lake_rid:RID=born.get_rid()
 assert(born.get_meta(&"profile_spawn_parent")==original.entity_id and int(born.get_meta(&"profile_lake_copy_index"))==1 and born.hp==83 and born.paint_color==original.paint_color and not born.get_meta(&"catalog_printed",false))
 var birth_start:Vector3=born.position
 await screenshot("02a-real-birth-deep-water")
 # Move the source *existing* body to dry support to stop further births.
 # Wait the newborn's real birth trajectory, do not manufacture a settled clone.
 original.capture();await frames(3);assert(original.release_at(Lake.ground_point(Vector2(800.,665.))))
 await frames(hz);await screenshot("02b-real-physical-birth-drive")
 for i in hz*10:
  if not w.lake.births.has(lake_id):break
  await frames(1)
 assert(w.lake.births.is_empty() and not w.stage.in_water(born.position) and w.lake.fauna_count==1,str([w.lake.births,born.position,born.linear_velocity,w.stage.in_water(born.position),w.lake.fauna_count]))
 assert(born.get_rid()==lake_rid and born.position.distance_to(birth_start)>.3 and not born.has_meta(&"lake_birth_active"))
 await frames(hz);await screenshot("02c-actual-lake-fauna-birth-settled")
 assert(copy.global_position.x<20. and born.global_position.x>20. and original.global_position.x>20.)
 await _wait_quiet()
 path="user://luna_hybrid_profile_qa_fauna_copies_%s_%s.json"%["shell" if shell else "world",hz];_cleanup()
 builder=StageBuilder.new();root.add_child(builder);store=Store.new();builder.staging_restored.connect(_witness_fauna)
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var saved:Dictionary=store.read(Profile.valid_payload,path);assert(saved.core.lake_fauna_count==1 and saved.core.fauna[copy_id].spawn_origin=="hack_copy" and saved.core.fauna[lake_id].spawn_origin=="lake_copy" and saved.core.fauna[lake_id].lake_copy_index==1)
 assert(_assert_fauna(saved))
 g.health=71.;await _wait_quiet();assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var newer:Dictionary=store.read(Profile.valid_payload,path);var forged:Dictionary=newer.duplicate(true)
 forged.core.fauna[lake_id].lake_copy_index=2;assert(Profile.valid_payload(forged));_write_forged(forged)
 await _travel();assert(not w.lake.inside)
 var recovered:Dictionary=await builder.validate_disk(g,store,path);assert(store.recovered_backup and Store._canonical(recovered)==Store._canonical(saved));assert(_assert_fauna(recovered))
 assert(w.player.get_rid()==player_rid and original.get_rid()==source_rid and born.get_rid()==lake_rid and copy.get_rid()==copy_rid and g.health==71.)
 forged=newer.duplicate(true);forged.core.fauna[copy_id].spawn_parent="MEADOWS_TURTLE_2";_write_forged(forged)
 recovered=await builder.validate_disk(g,store,path);assert(store.recovered_backup and Store._canonical(recovered)==Store._canonical(saved));assert(_assert_fauna(recovered))
 # Temporal roster creation is still restricted to actual Catalog provenance.
 var core:RefCounted=g.world_history.restore_core
 assert(not core._ordinary_catalog(copy_id,saved.core.fauna[copy_id],"MEADOWS") and not core._ordinary_catalog(lake_id,saved.core.fauna[lake_id],"DUPLICATION_LAKE"))
 # A new actual playable scene restores both real bodies with original logical IDs.
 builder.queue_free()
 if shell:host.queue_free()
 else:w.queue_free()
 current_scene=null;await frames(3);await _fresh();await _travel()
 g.set_meta(&"profile_import_staging",true);var profile:=Profile.new();assert(profile.restore_staging(g,recovered),profile.last_rejection)
 var recovered_lake:RigidBody3D=g.foxes[lake_id];var recovered_hack:RigidBody3D=g.foxes[copy_id]
 assert(recovered_lake.get_rid()!=lake_rid and recovered_hack.get_rid()!=copy_rid and recovered_lake.hp==83 and recovered_hack.hp==83 and recovered_lake.paint_color==Color("#74d8aa") and recovered_hack.paint_color==Color("#74d8aa") and recovered_lake.get_meta(&"profile_spawn_origin")=="lake_copy" and recovered_hack.get_meta(&"profile_spawn_origin")=="hack_copy")
 await frames(hz/2);await screenshot("03-restored-real-lake-fauna")
 await _travel();assert(not w.lake.inside)
 await _ground(Stage.ground_point(Vector2(640.,455.)));await screenshot("04-restored-real-meadow-hack-copy")
 # Subsequent actual editor Copy keeps the restored serial and parent identity.
 var serial:int=g.serial;var next:RigidBody3D=await _editor_copy(recovered_hack)
 assert(g.serial>=serial+1 and next.entity_id not in [copy_id,lake_id] and next.get_meta(&"profile_spawn_parent")==copy_id and next.get_meta(&"profile_spawn_origin")=="hack_copy")
 await screenshot("05-next-real-copy-of-restored-copy")
 _cleanup()
 if shell:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS distinct real Hack Copy and Lake fauna origin, native independent physical re-creation in both regions, parent/ordinal/serial/HP/paint, invalid checksum-valid provenance fallback, actual next copy ",hz," shell=",shell)
 quit()
