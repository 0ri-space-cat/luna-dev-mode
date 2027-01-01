extends "res://qa/portable_profile_generated_module_3d.gd"
var stamp_witness:Dictionary={}
var marked_id:=""
func _select_tool(id:String):
 if g.active_tool==id:return
 var h:Control=g.hud.hud
 tap(KEY_TAB);await frames(2);assert(h.wheel_open)
 click(h.screen(h.wheel_center()));await frames(2);assert(h.catalog_open)
 var index:int=h.catalog_tools().find(id);assert(index>=0)
 var size:Vector2=root.get_visible_rect().size
 var point:Vector2=size*.5+(h.catalog_tile(index).get_center()-h.DESIGN*.5)*h.vitals_scale(size)
 click(point);await frames(3);assert(g.active_tool==id and not h.catalog_open)
func _stamp_witness():
 var sg:Node=builder.staging_game;var sb:RefCounted=sg.module_bank;var st:Node=sg.stamp_runtime;var f:RigidBody3D=sg.foxes[fox_id]
 stamp_witness={"count":sb._count(TOKEN),"slot":sb.stamp_slot(),"stock":sb.stock(),"marks":{},"phase":sb.phases.duplicate(true),"hero_hp":sg.health,"fox_hp":f.hp,"stored":f.stored,"capsule":sg.capsule==f,"fox_rid":f.get_rid(),"hero_rid":sg.world.player.get_rid(),"isolated":sg.world.get_world_3d()!=w.get_world_3d()}
 for id:String in st.marks:
  var m:Dictionary=st.marks[id];stamp_witness.marks[id]={"left":m.remaining,"body":m.body.get_ref()==(sg.world.player if id=="LUNA" else sg.foxes[id])}
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_PROFILE_STAMP_PROOF");shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh()
 var donor:RigidBody3D=g.foxes[donor_id];var fox:RigidBody3D=await _editor_copy(g.foxes[fox_id]);marked_id=fox.entity_id;fox_id=marked_id;assert(fox.get_meta(&"profile_spawn_origin")=="hack_copy");var f_rid:=fox.get_rid();var h_rid:RID=w.player.get_rid()
 await open_body(donor);await drag(tile(0),panel._bank_rows.get_child(0).get_global_rect().get_center());assert(bank.stock().has(TOKEN));await close_panel()
 await _select_tool("stamp");tap(KEY_ENTER);await frames(3);var st:Node=g.stamp_runtime;var picker:Control=st.panel
 assert(picker.visible and paused and st.current().is_empty());await drag(picker._grid.get_child(0),picker._slot.get_global_rect().get_center());assert(st.current().id==TOKEN and bank._count(TOKEN)==1 and bank.stock().is_empty())
 await shot("01-real-reserved-stamp")
 tap(KEY_ESCAPE);await frames(3);await _quiet()
 path="user://luna_hybrid_profile_qa_stamp_generated_%s_%s.json"%["shell" if shell_mode else "world",hz];_cleanup();builder=StageBuilder.new();root.add_child(builder);store=Store.new();builder.staging_restored.connect(_stamp_witness)
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var idle:Dictionary=store.read(Profile.valid_payload,path);assert(stamp_witness.isolated and stamp_witness.count==1 and stamp_witness.slot.has(TOKEN) and stamp_witness.marks.is_empty() and stamp_witness.stock.is_empty())
 var fp:=Vector2.INF
 for dir:Vector3 in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
  var at:Vector3=g.floor_point(fox.global_position+dir*.85)
  if not at.is_finite() or not w.stage.is_walkable(at):continue
  w.player.position=at+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/3)
  var candidate:Vector2=w.camera.unproject_position(fox.global_position+Vector3.UP*.33*fox.size_current)
  if g.target_fox(candidate)==fox and not st.self_target(candidate):fp=candidate;break
 assert(fp.is_finite())
 assert(g.target_fox(fp)==fox,str([fp,fox.global_position,w.player.global_position]));motion(fp,fp);tap(KEY_E);await frames(3);assert(st.temp_active(fox.entity_id,ABILITY),str([g.active_tool,st._custody(),st._controls(),st.self_target(fp),st.current(),g.target_fox(fp),fox.position,w.player.position,g.modal()]))
 var self_at:Vector2=w.camera.unproject_position(w.player.global_position+Vector3.UP*.55*w.physical_size)
 assert(st.self_target(self_at));motion(self_at,self_at);key(KEY_E,true);await frames(ceili(3.35*hz));key(KEY_E,false);await frames(2)
 assert(st.temp_active("LUNA",ABILITY) and st.marks.size()==2 and bank.instances(fox).is_empty())
 fox.damage(18);g.health=84.;await frames(ceili(hz*.65));await shot("02-real-active-both-stamp-marks")
 tap(KEY_7);await frames(3);await _near_scanner_body(fox);var capture_at:Vector2=w.camera.unproject_position(fox.global_position+Vector3.UP*.38*fox.size_current);assert(g.target_fox(capture_at)==fox);click(capture_at);await frames(ceili(hz*1.3));assert(fox.stored and g.capsule==fox and st.temp_active(fox_id,ABILITY))
 await _quiet();assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var active:Dictionary=store.read(Profile.valid_payload,path);var f_phase:float=active.core.module_phases[fox_id];var h_phase:float=active.core.module_phases.LUNA
 assert(stamp_witness.isolated and stamp_witness.count==1 and stamp_witness.marks.size()==2 and stamp_witness.marks[fox_id].body and stamp_witness.marks.LUNA.body and stamp_witness.fox_rid!=f_rid and stamp_witness.hero_rid!=h_rid and stamp_witness.stored and stamp_witness.capsule and absf(stamp_witness.marks.LUNA.left-active.core.profile_stamp.marks.LUNA.remaining)<.00001 and absf(stamp_witness.marks[fox_id].left-active.core.profile_stamp.marks[fox_id].remaining)<.00001 and is_equal_approx(stamp_witness.phase.LUNA,h_phase) and is_equal_approx(stamp_witness.phase[fox_id],f_phase))
 var forged:Dictionary=active.duplicate(true);forged.core.module_stock=active.core.profile_stamp.slot.duplicate(true);_forged(forged)
 var recovered:Dictionary=await builder.validate_disk(g,store,path);assert(store.recovered_backup and Store._canonical(recovered)==Store._canonical(idle))
 forged=active.duplicate(true);forged.core.profile_stamp.marks.LUNA.remaining=91.;_forged(forged)
 recovered=await builder.validate_disk(g,store,path);assert(store.recovered_backup and Store._canonical(recovered)==Store._canonical(idle))
 forged=active.duplicate(true);forged.core.profile_stamp.marks.NONEXISTENT=forged.core.profile_stamp.marks.LUNA.duplicate(true);_forged(forged)
 recovered=await builder.validate_disk(g,store,path);assert(store.recovered_backup and Store._canonical(recovered)==Store._canonical(idle) and bank._count(TOKEN)==1 and st.marks.size()==2 and fox.get_rid()==f_rid)
 builder.queue_free()
 if shell_mode:host.queue_free()
 else:w.queue_free()
 current_scene=null;await frames(3);await _fresh();fox_id=marked_id;g.set_meta(&"profile_import_staging",true);var profile:=Profile.new();assert(profile.restore_staging(g,active),profile.last_rejection)
 fox=g.foxes[fox_id];st=g.stamp_runtime;picker=st.panel;assert(fox.get_rid()!=f_rid and st.marks.size()==2 and st.marks[fox_id].body.get_ref()==fox and st.marks.LUNA.body.get_ref()==w.player and bank._count(TOKEN)==1 and bank.instances(fox).is_empty() and fox.stored and g.capsule==fox and is_equal_approx(bank.phases.LUNA,h_phase) and is_equal_approx(bank.phases[fox_id],f_phase))
 await frames(4);await shot("03-real-fresh-both-stamp-marks")
 var hp:int=fox.hp;var hero_hp:float=g.health
 await frames(ceili(hz*2.15));assert(fox.hp==hp and g.health>=hero_hp+1.)
 tap(KEY_7);await frames(2);var release_point:=Vector2.INF
 for radius:float in [1.05,1.35,1.70,2.1]:
  if release_point.is_finite():break
  for i in 16:
   var angle:=TAU*float(i)/16.;var at:Vector3=g.floor_point(w.player.global_position+Vector3(cos(angle),0.,sin(angle))*radius)
   if not at.is_finite() or not fox.can_place(at,fox.size_current):continue
   var screen:Vector2=w.camera.unproject_position(at);var hit:Dictionary=g.cursor_ray(screen)
   if not g.hud.is_pointer_over_ui(screen) and not hit.is_empty() and hit.collider is StaticBody3D:release_point=screen;break
 assert(release_point.is_finite());click(release_point);await frames(ceili(hz*1.4));assert(not fox.stored and g.capsule==null and st.temp_active(fox_id,ABILITY))
 await frames(ceili(hz*2.15));assert(fox.hp>=hp+1)
 await _select_tool("stamp");tap(KEY_ENTER);await frames(3);assert(picker.visible and paused and not picker._can_return and not bank.stamp_transfer(TOKEN,false))
 await shot("04-real-restored-template-locked");tap(KEY_ESCAPE);await frames(3);await _select_tool("wand")
 assert(g.world_clock.set_pace_scale(8.));var until:float=g.world_clock.world_seconds+95.
 while not st.marks.is_empty() and g.world_clock.world_seconds<until:await physics_frame
 assert(st.marks.is_empty() and bank._count(TOKEN)==1 and bank.instances(fox).is_empty() and bank.stamp_slot().has(TOKEN));assert(g.world_clock.set_pace_scale(1.));await frames(4)
 await _select_tool("stamp");tap(KEY_ENTER);await frames(3);assert(picker.visible and picker._can_return)
 await drag(picker._slot,picker._grid.get_child(0).get_global_rect().get_center());assert(bank._count(TOKEN)==1 and bank.stock().has(TOKEN) and bank.stamp_slot().is_empty())
 await shot("05-real-restored-template-returned");tap(KEY_ESCAPE);await frames(3)
 _cleanup()
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS actual reserved stamp and temporary generated captured pet, native fresh weakrefs, finite timers/partial healing, forged custody/target/expiry fallback, real expiry and single return ",hz," shell=",shell_mode);quit()
