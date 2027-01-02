extends "res://qa/rift_camera_3d.gd"
const Shared=preload("res://mechanics/rift_tool_profile_3d.gd")
const Spec=preload("res://mechanics/rift_tool_spec_3d.gd")
const H:="hourglass"
func tool_tile(id:String)->Vector2:
 if not ui.hud.catalog_open:
  if not ui.hud.wheel_open:await open_ring()
  click(ui.hud.screen(ui.hud.wheel_center()));await frames(2)
 assert(ui.hud.catalog_open)
 var idx:int=ui.hud.catalog_tools().find(id);assert(idx>=0)
 var size:Vector2=w.get_viewport().get_visible_rect().size
 return size*.5+(ui.hud.catalog_tile(idx).get_center()-Hud.DESIGN*.5)*ui.hud.vitals_scale(size)
func begin_tool_dip(id:String):
 var from:Vector2=await tool_tile(id)
 motion(from);button(from,true);motion(dip_point(),true);await frames(3)
func infect(id:String):
 await begin_tool_dip(id)
 assert(rift._contact() and rift.lease.id==id and rift.states.has(id))
 var r:Dictionary=inv.records[id]
 assert(rift.lease.body==r.body and rift.lease.model==r.model and r.carried and r.body.freeze)
 await end_dip()
func count(id:String)->int:return int(rift.action_counts.get(id,0))
func wait_tool(id:String,after:int,limit:=15.):
 var deadline:float=g.physics_clock+limit
 for i in 30000:
  if count(id)>after:return
  if g.physics_clock>deadline:break
  await physics_frame
 assert(false,"actual rift phase did not fire: "+id+" "+str(rift.states))
func quiet_live():
 var core:RefCounted=g.world_history.restore_core
 for i in 3000:
  var raw:Dictionary=core.capture()
  if not raw.is_empty() and not core._validate(raw).is_empty():return
  await physics_frame
 assert(false,"actual live rollback sweep not quiet: "+core.last_rejection)
func seconds(t:float):
 var deadline:float=g.physics_clock+t
 for i in 30000:
  if g.physics_clock>=deadline:return
  await physics_frame
 assert(false,"real physics clock did not advance")
func observe_stage():
 var sg:Node=builder.staging_game;var c:Dictionary=sg.inventory.records.camera;var h:Dictionary=sg.inventory.records.hourglass
 staged={"isolated":sg.world.get_world_3d()!=w.get_world_3d(),"ids":[native(c),native(h)],"state":sg.rift_camera.snapshot_all(),"clock":[sg.world_clock.scale(),sg.world_clock.affects_luna,sg.world_clock.day_minute,sg.world_clock.world_seconds]}
func drop_visible(id:String):
 var drop:=Vector2.INF
 for radius:float in [.85,1.05,1.25,1.4]:
  for i in 12:
   var a:=TAU*float(i)/12.;var point:Vector3=w.player.global_position+Vector3(cos(a)*radius,0.,sin(a)*radius);point.y=w.stage.height_at(Vector2(point.x,point.z),-4.)
   var screen:Vector2=w.camera.unproject_position(point)
   if inv._surface(id,screen).is_finite() and not rift._near(rift._ray_to_plane(screen)):drop=screen;break
  if drop.is_finite():break
 assert(drop.is_finite())
 await drag(await tool_tile(id),drop);await seconds(1.);await close_menus()
 assert(not inv.carried(id) and rift._scene_available(id))
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_HOURGLASS_RIFT_PROOF")
 if OS.get_environment("LUNA_PROFILE_SHELL")=="1":
  host=Session.instantiate();host.preferences_path="user://hourglass_rift_qa_%d.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;await frames(hz/2)
  assert(host.set_display_mode("WINDOWED"));w=host.world;await frames(3)
 else:w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;inv=g.inventory;ui=g.hud;rift=g.rift_camera
 for b:RigidBody3D in g.foxes.values():b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
 assert(rift.ready_geometry)
 await select_tool(H)
 await begin_tool_dip(H);assert(rift.lease.is_empty() and rift.states.is_empty());tap(KEY_ESCAPE);button(dip_point(),false);await frames(3);await close_menus()
 Input.action_press("walk_forward");Input.action_press("walk_left")
 for i in hz*5:
  if w.player.global_position.distance_to(rift.origin)<inv.REACH*.70:break
  await frames(1)
 Input.action_release("walk_forward");Input.action_release("walk_left");await frames(6)
 assert(w.player.global_position.distance_to(rift.origin)<inv.REACH and w.player.is_on_floor())
 await select_tool("camera")
 var before:=await checkpoint()
 var c:Dictionary=inv.records.camera;var h:Dictionary=inv.records.hourglass
 var ids:=[native(c),native(h)]
 await infect("camera")
 # Legacy portable camera-only row can be parsed and reloaded through the same actual staging path.
 var profile:=Profile.new();var legacy:Dictionary=profile.capture(g)
 assert(not legacy.is_empty() and legacy.core.rift_tools.states.has("camera"))
 var old_row:Dictionary=legacy.core.rift_tools.states.camera;legacy.core.erase("rift_tools");legacy.core.rift_camera=old_row
 assert(Profile.valid_payload(legacy))
 var dual:=legacy.duplicate(true);dual.core.rift_tools={"version":1,"order":["camera"],"states":{"camera":old_row}};assert(not Profile.valid_payload(dual))
 var legacy_builder:=StageBuilder.new();root.add_child(legacy_builder)
 assert(await legacy_builder._try_validate(g,legacy),legacy_builder.last_rejection)
 var legacy_store:=Store.new();legacy_store.confirm_verified(legacy)
 var legacy_path:="user://luna_hybrid_profile_qa_legacy_rift_%d.json"%hz
 assert(legacy_store.write(legacy,Profile.valid_payload,legacy_path),legacy_store.last_error)
 assert(not (await legacy_builder.validate_disk(g,legacy_store,legacy_path)).is_empty(),legacy_builder.last_rejection)
 for suffix in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(legacy_path+suffix))
 legacy_builder.queue_free()
 # Existing ordinary camera source is real visible ground; ongoing loose emitter can act with wheel/bag open.
 await drop_visible("camera")
 await wait_tool("camera",count("camera"));await open_ring()
 assert(rift._scene_available("camera") and rift._visible_source("camera"));var ca:=count("camera")
 await wait_tool("camera",ca);await close_menus()
 tap(KEY_I);await frames(3);assert(ui.hud.bag_open and rift._visible_source("camera"));ca=count("camera");await wait_tool("camera",ca);tap(KEY_I);await frames(3)
 await select_tool(H);g.world_clock.affects_luna=false;await frames(3)
 await wait_tool("camera",count("camera"));var loose_phase:int=rift.states.camera.sequence.step
 await begin_tool_dip(H)
 assert(rift._contact() and rift.lease.id==H and rift.states.has(H))
 assert(rift._scene_available("camera") and not rift._visible_source("camera") and int(rift.states.camera.sequence.step)==loose_phase)
 var loose_pulse:int=rift.states.camera.pulse;var loose_seed:int=rift.states.camera.seed;var loose_count:int=count("camera");var loose_mode:String=g.camera_runtime.mode
 for i in 30000:
  if int(rift.states.camera.pulse)>loose_pulse:break
  await physics_frame
 assert(count("camera")==loose_count and g.camera_runtime.mode==loose_mode and int(rift.states.camera.sequence.step)==loose_phase and int(rift.states.camera.seed)==(loose_seed*48271)%2147483647 and absf(float(rift.states.camera.delay)-Spec.RETRY)<.055)
 await end_dip()
 assert(rift.order==["camera",H] and native(c)==ids[0] and native(h)==ids[1] and rift.states.size()==2)
 await shot("01-independent-two-real-infected-tools")
 var init_remaining:float=rift.states[H].remaining
 await infect(H);assert(int(rift.infection_counts[H])==1 and float(rift.states[H].remaining)<init_remaining)
 var base_seconds:float=g.world_clock.world_seconds;var base_minute:float=g.world_clock.day_minute
 var action:=count(H);await wait_tool(H,action)
 assert(g.world_clock.scale()==.18 and g.world_clock.affects_luna and rift.states[H].sequence.step==1)
 await shot("02-original-real-slow-motion")
 # Busy actual dial: one deterministic pacing draw and .22 retry instead of executing phase2.
 var p:Vector2=ui.hud.hourglass_arc_point(.18)
 motion(p);button(p,true);await frames(2);assert(ui.utility_artifacts.hourglass_dragging)
 var pulse:int=rift.states[H].pulse;var seed:int=rift.states[H].seed;var phase:int=rift.states[H].sequence.step;var acts:int=count(H)
 for i in 30000:
  if int(rift.states[H].pulse)>pulse:break
  await physics_frame
 assert(count(H)==acts and int(rift.states[H].sequence.step)==phase and int(rift.states[H].seed)==(seed*48271)%2147483647 and absf(float(rift.states[H].delay)-.22)<.055)
 button(p,false);await frames(2);assert(not ui.utility_artifacts.hourglass_dragging)
 await wait_tool(H,acts)
 assert(g.world_clock.scale()==7. and rift.states[H].sequence.step==2 and g.world_clock.day_minute>=400. and g.world_clock.day_minute<426.)
 await shot("03-actual-dawn-accelerated")
 # Capture immutable active independent rows and their true clock state.
 var active:=await checkpoint();assert(active.state.core.rift_tools.states.has(H) and active.state.core.rift_tools.states.has("camera"))
 var expect:Dictionary=active.state.core.rift_tools;var active_clock:Dictionary=active.state.core.clock
 var h_before:float=rift.states[H].remaining
 # Complete real six phase sequence with actual calendar, exact remaining timing.
 while rift.states.has(H) and rift.states[H].has("sequence") and int(rift.states[H].sequence.step)<6:
  var old_action:=count(H);var predicted:float=rift.states[H].delay;var start:float=g.physics_clock
  await wait_tool(H,old_action)
  var step:int=rift.states[H].sequence.step
  assert(absf(g.physics_clock-start-predicted)<.13,str([step,g.physics_clock-start,predicted]))
  var spec:Dictionary=Spec.HOURGLASS_PHASES[step-1]
  assert(is_equal_approx(g.world_clock.scale(),float(spec.rate)))
  if float(spec.minute)>=0.:assert(g.world_clock.day_minute>=float(spec.minute) and g.world_clock.day_minute<float(spec.minute)+26.)
  if step==4 or step==5:await shot("04-real-calendar-phase-%d"%step)
 assert(rift.states.has(H) and float(rift.states[H].remaining)<h_before)
 for i in 30000:
  if not rift.states[H].has("sequence"):break
  await physics_frame
 assert(g.world_clock.scale()==1. and not g.world_clock.affects_luna and not rift.states[H].has("sequence"))
 assert(g.world_clock.world_seconds>base_seconds and g.world_clock.day_minute>=60. and g.world_clock.day_minute<95. and not is_equal_approx(g.world_clock.day_minute,base_minute))
 await shot("05-owned-pace-restored-not-calendar")
 # Real native deliberate overpull enters Superposition; infected tool cannot overwrite it.
 var edge:Vector2=ui.hud.hourglass_arc_point(8.);var beyond:Vector2=ui.hud.hourglass_secret_point(1)
 button(edge,true);motion(beyond,true);button(beyond,false);await frames(3)
 assert(g.world_clock.superposition_active() and g.world_clock.scale()==8.)
 var blocked_pulse:int=rift.states[H].pulse;var blocked_count:int=count(H)
 for i in 30000:
  if int(rift.states[H].pulse)>blocked_pulse:break
  await physics_frame
 assert(g.world_clock.superposition_active() and count(H)==blocked_count and not rift.states[H].has("sequence"))
 click(ui.hud.hourglass_arc_point(1.));await frames(3);assert(not g.world_clock.superposition_active() and absf(g.world_clock.scale()-1.)<.03)
 # A valid private immutable combined record restores actual source IDs and world clock.
 var history:Node=g.world_history
 var forged:Dictionary=active.state.core.duplicate(true);forged.rift_tools.states[H].remaining=60.
 assert(not history.restore_core.restore(forged,false,true) and history.restore_core.last_rejection=="rift_camera_witness")
 forged=active.state.core.duplicate(true);forged.rift_tools.order.reverse()
 assert(not history.restore_core.restore(forged,false,true) and history.restore_core.last_rejection=="rift_camera_witness")
 await checkpoint();await quiet_live()
 var current:Dictionary=rift.snapshot_all();var current_clock:=[g.world_clock.scale(),g.world_clock.affects_luna,g.world_clock.day_minute,g.world_clock.world_seconds];var old:RefCounted=history.restore_core;var fault:=FaultCore.new();fault.setup(history);history.restore_core=fault
 assert(not history.restore_checkpoint(active) and history.last_restore_rejection=="postcondition_rollback")
 assert(Shared.same(rift.snapshot_all(),current) and native(c)==ids[0] and native(h)==ids[1])
 assert(is_equal_approx(g.world_clock.scale(),float(current_clock[0])) and g.world_clock.affects_luna==current_clock[1] and is_equal_approx(g.world_clock.day_minute,float(current_clock[2])) and is_equal_approx(g.world_clock.world_seconds,float(current_clock[3])))
 history.restore_core=old;await frames(4);await checkpoint()
 var live_preflight:Dictionary=old.capture()
 if live_preflight.is_empty() or old._validate(live_preflight).is_empty():
  var refused_state:Dictionary=rift.snapshot_all();var refused_clock:=[g.world_clock.scale(),g.world_clock.affects_luna,g.world_clock.day_minute,g.world_clock.world_seconds]
  assert(not history.restore_checkpoint(active))
  assert(Shared.same(rift.snapshot_all(),refused_state) and native(c)==ids[0] and native(h)==ids[1] and [g.world_clock.scale(),g.world_clock.affects_luna,g.world_clock.day_minute,g.world_clock.world_seconds]==refused_clock)
 await quiet_live()
 assert(history.restore_checkpoint(active),history.last_restore_rejection)
 assert(Shared.same(rift.snapshot_all(),expect) and native(c)==ids[0] and native(h)==ids[1] and is_equal_approx(g.world_clock.scale(),float(active_clock.rate)) and is_equal_approx(g.world_clock.day_minute,float(active_clock.minute)))
 await shot("06-real-two-tool-history-restored")
 # Actual portable staging/reload retains both logical rows and clock, fresh native bodies.
 path="user://luna_hybrid_profile_qa_hourglass_rift_%d_%s.json"%[hz,"shell" if is_instance_valid(host) else "direct"]
 for suffix in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 builder=StageBuilder.new();root.add_child(builder);builder.staging_restored.connect(observe_stage)
 var store:=Store.new()
 for i in 3000:
  if not profile.capture(g).is_empty():break
  await physics_frame
 assert(not profile.capture(g).is_empty(),str([profile.last_rejection,w.player.is_on_floor(),g.world_history.restore_core._quiet(true),g.camera_runtime.mode,rift.snapshot_all()]))
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var disk:Dictionary=store.read(Profile.valid_payload,path);assert(not disk.is_empty() and Shared.same(staged.state,disk.core.rift_tools) and staged.isolated and staged.ids[0]!=ids[0] and staged.ids[1]!=ids[1])
 assert(is_equal_approx(float(staged.clock[0]),float(disk.core.clock.rate)) and staged.clock[1]==disk.core.clock.affects_luna and is_equal_approx(float(staged.clock[2]),float(disk.core.clock.minute)))
 var reread:Dictionary=await builder.validate_disk(g,store,path);assert(not reread.is_empty(),builder.last_rejection)
 var bad:=disk.duplicate(true);bad.core.rift_tools.order.append(H);assert(not Profile.valid_payload(bad))
 bad=disk.duplicate(true);bad.core.rift_tools.states[H].sequence={"step":2,"base":1.,"owned":.18,"luna":true};assert(not Profile.valid_payload(bad))
 bad=disk.duplicate(true);bad.core.artifacts.erase(H);assert(not Profile.valid_payload(bad))
 # Existing manual change no longer owned, deselection must not restore old pace.
 await select_tool(H);await wait_tool(H,count(H));assert(rift.states[H].has("sequence"))
 var manual:Vector2=ui.hud.hourglass_arc_point(2.);click(manual);await frames(3)
 assert(absf(g.world_clock.scale()-2.)<.03)
 var manual_rate:float=g.world_clock.scale();await select_tool("remote");await frames(4)
 assert(not rift.states[H].has("sequence") and is_equal_approx(g.world_clock.scale(),manual_rate) and not g.world_clock.affects_luna)
 # STOP is a real clock policy, not expiry in wall time.
 var rem:float=rift.states[H].remaining;assert(g.world_clock.set_pace_scale(0.));await seconds(.5);assert(absf(float(rift.states[H].remaining)-rem)<.05)
 assert(g.world_clock.set_pace_scale(8.))
 for i in 30000:
  if not rift.states.has(H):break
  await physics_frame
 assert(not rift.states.has(H) and native(h)==ids[1]);assert(g.world_clock.set_pace_scale(1.));await frames(hz/2)
 await shot("07-expired-native-hourglass")
 # A later real dip is a genuine new lease. Test manual affects-Luna=false
 # when original captured value was true, through the actual clock field.
 await select_tool(H);g.world_clock.affects_luna=true;await frames(3);await infect(H)
 var restarted:=count(H);await wait_tool(H,restarted)
 assert(rift.states[H].sequence.luna and g.world_clock.affects_luna)
 g.world_clock.affects_luna=false;await select_tool("remote");await frames(4)
 assert(not rift.states[H].has("sequence") and not g.world_clock.affects_luna and is_equal_approx(g.world_clock.scale(),1.))
 # Reciprocal real source test: loose hourglass stays the clock lease while
 # the actual unrelated camera is dragged into the rift, only pulse is busy.
 await select_tool("remote");await pickup("camera");assert(native(c)==ids[0] and inv.carried("camera"))
 await drop_visible(H)
 await wait_tool(H,count(H));assert(rift.states[H].has("sequence") and not inv.carried(H))
 var loose_hour_phase:int=rift.states[H].sequence.step;var loose_hour_rate:float=g.world_clock.scale()
 await begin_tool_dip("camera");assert(rift._contact() and rift.lease.id=="camera" and native(h)==ids[1])
 assert(rift._scene_available(H) and not rift._visible_source(H) and int(rift.states[H].sequence.step)==loose_hour_phase and is_equal_approx(g.world_clock.scale(),loose_hour_rate))
 var hp:int=rift.states[H].pulse;var hs:int=rift.states[H].seed;var ha:int=count(H)
 for i in 30000:
  if int(rift.states[H].pulse)>hp:break
  await physics_frame
 assert(count(H)==ha and int(rift.states[H].sequence.step)==loose_hour_phase and int(rift.states[H].seed)==(hs*48271)%2147483647 and absf(float(rift.states[H].delay)-Spec.RETRY)<.055 and is_equal_approx(g.world_clock.scale(),loose_hour_rate))
 await end_dip();await wait_tool(H,ha);await shot("08-independent-loose-hourglass-after-camera-dip")
 for suffix in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 print("PASS shared actual camera and hourglass independent source, six real phases, busy retry, calendar, owned cleanup, STOP, combined portable/history/rollback ",hz," shell=",is_instance_valid(host));quit()
