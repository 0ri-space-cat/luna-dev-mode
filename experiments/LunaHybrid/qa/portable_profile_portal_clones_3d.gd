extends "res://qa/portable_profile_clones_3d.gd"
## Real portal gun -> physical split -> X -> native independent double.
## Persist only after the actual route and ballistics finish, never by
## inventing an additional actor at restore time without provenance.
var pair:Node
func _portal_shot(at:Vector3,slot:int):
 var pos:Vector2=w.camera.unproject_position(at);motion(pos)
 button(pos,true,MOUSE_BUTTON_LEFT if slot==0 else MOUSE_BUTTON_RIGHT)
 button(pos,false,MOUSE_BUTTON_LEFT if slot==0 else MOUSE_BUTTON_RIGHT)
 await frames(2)
func _start_split():
 pair=g.portals;g.select_tool("portal-gun");await frames(3)
 var a:=Stage.ground_point(Vector2(640,455));var b:=Stage.ground_point(Vector2(766,455))
 assert(pair.clear_pair());w.player.position=a+Vector3(0.,.04,1.05);w.player.velocity=Vector3.ZERO;w.portal_flight=0.;await frames(5)
 await _portal_shot(a,0);await _portal_shot(b,1);await frames(hz)
 assert(pair.pair_ready(),str([pair.pair_mask(),pair.last_rejection]))
 Input.action_press("walk_forward")
 for i in hz*2:
  await physics_frame
  if pair.player_transit.active():break
 Input.action_release("walk_forward")
 assert(pair.player_transit.active());await frames(ceili(hz*.22))
 assert(pair.player_transit.ghosts[0].visible and pair.player_transit.ghosts[1].visible)
func _make_double()->CharacterBody3D:
 await _start_split();assert(Profile.new().capture(g).is_empty())
 var before:int=w.lake.clones.size();var native_rid:RID=w.player.get_rid()
 tap(KEY_X);assert(pair.pair_mask()==0 and not pair.player_transit.active() and w.lake.clones.size()==before+1 and w.player.get_rid()==native_rid)
 var id:String=pair.player_transit.last_interruption.clone;var b:CharacterBody3D=w.lake.clones[id]
 assert(id.begins_with("LUNA_PORTAL_COPY_") and b.portal_origin and b.get_rid()!=native_rid and b.velocity.y>1. and Profile.new().capture(g).is_empty())
 var rid:RID=b.get_rid();var rose:=false;var fell:=false
 for i in hz*3:
  await physics_frame
  rose=rose or b.velocity.y>1.;fell=fell or b.velocity.y<-.4
  assert(b.get_rid()==rid)
  if b.is_on_floor() and b.portal_flight<=0. and fell:break
 await process_frame;assert(rose and fell and b.is_on_floor() and b.portal_flight<=0.)
 b.ai_enabled=false;b.resize(1.13);g.select_tool("wand");await frames(hz*2)
 assert(CloneProfile.calm(b) and absf(b.body_size-1.13)<.015)
 return b
func _safe_fauna():
 # Existing ordinary bodies only; leave the real two portal apertures free.
 var i:=0
 for b:RigidBody3D in g.foxes.values():
  await move_fox(b,Stage.ground_point(Vector2(415.+i*62.,565.)));i+=1
 await frames(hz)
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_PROFILE_PORTAL_CLONES_PROOF");shell=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh();await _safe_fauna()
 var b:CharacterBody3D=await _make_double();var id:String=b.entity_id;var clone_rid:RID=b.get_rid();var source_rid:RID=w.player.get_rid()
 assert(id=="LUNA_PORTAL_COPY_1" and w.lake.portal_serial==1 and w.lake.serial==0 and b.region=="MEADOWS")
 await _ground(Stage.ground_point(Vector2(580.,410.)));await _wait_quiet()
 await screenshot("01-real-portal-double-after-landing")
 path="user://luna_hybrid_profile_qa_portal_clones_%s_%s.json"%["shell" if shell else "world",hz];_cleanup()
 builder=StageBuilder.new();root.add_child(builder);store=Store.new();builder.staging_restored.connect(_witness)
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var saved:Dictionary=store.read(Profile.valid_payload,path);assert(saved.core.profile_clones.order==[id] and saved.core.profile_clones.portal_serial==1 and saved.core.profile_clones.rows[id].portal_origin and saved.core.lake_serial==0);assert(_assert_witness(saved))
 g.health=74.;await _wait_quiet();assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var newer:Dictionary=store.read(Profile.valid_payload,path);var forged:Dictionary=newer.duplicate(true)
 forged.core.profile_clones.portal_serial=0
 assert(Profile.valid_payload(forged));_write_forged(forged)
 # The saved double remains in Meadows while the actual original goes to Lake.
 await _travel();assert(w.lake.inside)
 var recovered:Dictionary=await builder.validate_disk(g,store,path);assert(store.recovered_backup and Store._canonical(recovered)==Store._canonical(saved));assert(_assert_witness(recovered))
 assert(w.player.get_rid()==source_rid and b.get_rid()==clone_rid and g.health==74. and w.lake.inside and w.lake.portal_serial==1)
 forged=newer.duplicate(true);forged.core.profile_clones.rows[id].portal_origin=false;_write_forged(forged)
 recovered=await builder.validate_disk(g,store,path);assert(store.recovered_backup and Store._canonical(recovered)==Store._canonical(saved));assert(_assert_witness(recovered))
 # Independent actual playable scene, then normal simulation and another
 # genuine interruption. The counter must not recycle a saved identity.
 builder.queue_free()
 if shell:host.queue_free()
 else:w.queue_free()
 current_scene=null;await frames(3);await _fresh();await _safe_fauna()
 g.set_meta(&"profile_import_staging",true);var profile:=Profile.new();assert(profile.restore_staging(g,recovered),profile.last_rejection)
 var restored:CharacterBody3D=w.lake.clones[id];assert(restored.get_rid()!=clone_rid and restored.portal_origin and w.lake.portal_serial==1 and restored.girl!=w.girl)
 await frames(hz/2);assert(restored.is_on_floor() and restored.collision_layer==4 and absf(restored.body_size-1.13)<.015)
 await screenshot("02-real-restored-portal-double")
 # QA relocation of the already reconstructed native body leaves the real
 # portals clear. This is not a new identity or a production code path.
 restored.position=Stage.ground_point(Vector2(535.,570.))+Vector3.UP*.1;restored.velocity=Vector3.ZERO;await frames(hz/2)
 var next:CharacterBody3D=await _make_double()
 assert(next.entity_id=="LUNA_PORTAL_COPY_2" and w.lake.portal_serial==2 and next.get_rid()!=restored.get_rid() and w.lake.clones.has(id))
 await screenshot("03-next-real-portal-double-with-restored-original")
 _cleanup()
 if shell:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS actual interrupted portal landed double profile, provenance/serial, checksum-valid forged provenance fallback, actual fresh restore and next genuine double ",hz," shell=",shell)
 quit()
