extends "res://qa/portable_profile_clones_3d.gd"
const PortalProfile=preload("res://mechanics/profile_portal_state_3d.gd")
var pair:Node
var portal_witness:Dictionary={}
func _mouth(at:Vector3,slot:int):
 var pos:Vector2=w.camera.unproject_position(at)
 assert(not ui.is_pointer_over_ui(pos))
 var probe:Dictionary=pair.candidate(pos);assert(not probe.is_empty() and probe.valid,str(probe))
 motion(pos);button(pos,true,MOUSE_BUTTON_LEFT if slot==0 else MOUSE_BUTTON_RIGHT);button(pos,false,MOUSE_BUTTON_LEFT if slot==0 else MOUSE_BUTTON_RIGHT)
 await frames(hz);assert(pair.portal_ready(slot))
func _witness_portals():
 var sw:Node=builder.staging_world;var sp:Node=builder.staging_game.portals;var surfaces:Array=[]
 for m:Dictionary in sp.mouths:surfaces.append(RID() if m.is_empty() else m.surface)
 portal_witness={"profile":PortalProfile.capture(sp),"surface_rids":surfaces,"player":sw.player.get_rid(),"isolated":sw.get_world_3d()!=w.get_world_3d(),"region":builder.staging_game.camera_runtime.region(),"ready":sp.pair_ready(),"mask":sp.pair_mask()}
func _assert_portals(saved:Dictionary)->bool:
 var data:Dictionary=saved.core.profile_portals;var got:Dictionary=portal_witness.profile
 assert(portal_witness.isolated and portal_witness.player!=w.player.get_rid() and portal_witness.region==saved.core.region and got.shot_serial==data.shot_serial and got.traversals==data.traversals and absf(float(got.aim_scale)-float(data.aim_scale))<.0001 and absf(float(got.clock)-float(data.clock))<.0002)
 for i in 2:
  var a:Dictionary=data.mouths[i];var b:Dictionary=got.mouths[i]
  if a.is_empty():assert(b.is_empty() and not portal_witness.surface_rids[i].is_valid());continue
  assert(not b.is_empty() and b.region==a.region and b.shot==a.shot and absf(float(b.size)-float(a.size))<.0001 and PortalProfile._vec(b.center).distance_to(PortalProfile._vec(a.center))<.003 and PortalProfile._vec(b.normal).distance_to(PortalProfile._vec(a.normal))<.001)
  assert(portal_witness.surface_rids[i].is_valid())
  if not pair.mouths[i].is_empty():assert(portal_witness.surface_rids[i]!=pair.mouths[i].surface)
 return true
func _camera_view(slot:int,label:String):
 if proof.is_empty() or DisplayServer.get_name()=="headless":return
 await process_frame;await RenderingServer.frame_post_draw
 var im:Image=pair.viewports[slot].get_texture().get_image();assert(im!=null and not im.is_empty())
 var distinct:Dictionary={}
 for y in range(0,im.get_height(),12):
  for x in range(0,im.get_width(),12):distinct[im.get_pixel(x,y).to_html()]=true
 assert(distinct.size()>30,"Must be an actual live other-region camera view")
 assert(im.save_png(proof.path_join(label+".png"))==OK)
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_PROFILE_APERTURES_PROOF");shell=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh();pair=g.portals
 # Existing authored bodies kept on real dry ground away from aperture footprints.
 var i:=0
 for b:RigidBody3D in g.foxes.values():
  await move_fox(b,Stage.ground_point(Vector2(415.+i*62.,565.)));i+=1
 await _ground(Stage.ground_point(Vector2(620.,515.)));g.select_tool("portal-gun");await frames(3)
 var a:=Stage.ground_point(Vector2(638.,455.));await _mouth(a,0)
 assert(pair.pair_mask()==1)
 g.select_tool("wand");await frames(hz);await _wait_quiet()
 assert(not g.world_history.restore_core.capture().is_empty())
 path="user://luna_hybrid_profile_qa_apertures_%s_%s.json"%["shell" if shell else "world",hz];_cleanup()
 builder=StageBuilder.new();root.add_child(builder);store=Store.new();builder.staging_restored.connect(_witness_portals)
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var single:Dictionary=store.read(Profile.valid_payload,path);assert(single.core.profile_portals.mouths[1].is_empty());assert(_assert_portals(single))
 await screenshot("01-real-single-meadow-aperture")
 # Actual gate switch keeps the first mouth seated in Meadows. Real second
 # shot in Lake makes the linked pair with the original optical system.
 await _travel();assert(w.lake.inside and pair.pair_mask()==1)
 g.select_tool("portal-gun");await frames(3)
 var r:Rect2=ui.hud.portal_size_rect();click(r.position+Vector2(r.size.x*.13,r.size.y*.5));await frames(3);assert(pair.aim_scale<1.)
 var lake_exit:=Lake.ground_point(Vector2(310.,585.));await _mouth(lake_exit,1)
 assert(pair.pair_ready() and pair.mouths[0].stage==w.lake.meadow and pair.mouths[1].stage==w.lake.cave)
 g.select_tool("wand");await frames(hz);await _wait_quiet();await screenshot("02-real-cross-region-linked-pair");await _camera_view(1,"02a-real-view-meadow-from-lake")
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var linked:Dictionary=store.read(Profile.valid_payload,path);assert(_assert_portals(linked) and portal_witness.ready)
 var source_rid:RID=w.player.get_rid();var old_blue:RID=pair.mouths[0].surface;var old_orange:RID=pair.mouths[1].surface
 # Correct checksum does not make an off-stage surface a portal.
 var forged:Dictionary=linked.duplicate(true);forged.core.profile_portals.mouths[1].center=[999.,0.,999.];assert(Profile.valid_payload(forged));_write_forged(forged)
 var recovered:Dictionary=await builder.validate_disk(g,store,path);assert(store.recovered_backup and Store._canonical(recovered)==Store._canonical(single));assert(_assert_portals(recovered))
 assert(w.player.get_rid()==source_rid and w.lake.inside and pair.pair_ready() and pair.mouths[0].surface==old_blue and pair.mouths[1].surface==old_orange)
 forged=linked.duplicate(true);forged.core.profile_portals.mouths[1].shot=forged.core.profile_portals.mouths[0].shot;_write_forged(forged)
 recovered=await builder.validate_disk(g,store,path);assert(store.recovered_backup and Store._canonical(recovered)==Store._canonical(single));assert(_assert_portals(recovered))
 # Fresh playable root scene actually restores both real mouth planes and
 # linked view cameras; walking through them still uses the real portal law.
 builder.queue_free()
 if shell:host.queue_free()
 else:w.queue_free()
 current_scene=null;await frames(3);await _fresh();await _travel();pair=g.portals
 g.set_meta(&"profile_import_staging",true);var profile:=Profile.new();assert(profile.restore_staging(g,linked),profile.last_rejection)
 assert(pair.pair_ready() and pair.mouths[0].surface!=old_blue and pair.mouths[1].surface!=old_orange and pair.mouths[0].stage==w.lake.meadow and pair.mouths[1].stage==w.lake.cave)
 await frames(hz/2);await screenshot("03-fresh-real-restored-pair");await _camera_view(1,"03a-restored-live-other-region-view")
 var new_rid:RID=w.player.get_rid();w.player.position=lake_exit+Vector3(0.,.04,.95);w.player.velocity=Vector3.ZERO;await frames(8)
 var before:int=pair.traversal_count;Input.action_press("walk_forward")
 for j in hz*7:
  await physics_frame
  if pair.traversal_count>before:break
 Input.action_release("walk_forward");await process_frame
 assert(pair.traversal_count==before+1 and not w.lake.inside and w.player.get_rid()==new_rid and w.player.global_position.distance_to(a)<.8)
 assert(Profile.new().capture(g).is_empty());await screenshot("04-real-traversal-after-restore")
 # Visible wall mouth uses actual collision and authored surface bounds.
 g.select_tool("portal-gun");await frames(3);tap(KEY_X);await frames(hz);assert(pair.pair_mask()==0)
 w.reset_player();assert(w.set_body_size(.55));await frames(hz)
 await _ground(Stage.ground_point(Vector2(438.,248.)));tap(KEY_2);await frames(hz*2)
 pair.aim_scale=.55;var wall:=Stage.ground_point(Vector2(436.5,188.5))+Vector3.UP*.65
 await _mouth(wall,0);assert(pair.mouths[0].normal.y<.2)
 g.select_tool("wand");await frames(hz);await _wait_quiet()
 builder=StageBuilder.new();root.add_child(builder);store=Store.new();builder.staging_restored.connect(_witness_portals)
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var wall_saved:Dictionary=store.read(Profile.valid_payload,path);assert(_assert_portals(wall_saved) and wall_saved.core.profile_portals.mouths[0].normal[1]<.2)
 await screenshot("05-actual-visible-wall-mouth-verified")
 _cleanup()
 if shell:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS actual settled single/cross-region live pair, new physical plane RIDs, wall surface, invalid plane/serial backup, actual restored traversal and settled temporal support ",hz," shell=",shell)
 builder.queue_free();quit()
