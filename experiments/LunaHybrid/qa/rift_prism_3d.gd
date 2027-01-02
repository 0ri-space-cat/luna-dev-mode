extends "res://qa/rift_hourglass_3d.gd"
const P:="prism"
var optic:Node
var mark:Node2D
func wheel_zoom():
 var e:=InputEventMouseButton.new();e.position=outer(Vector2(640,350));e.button_index=MOUSE_BUTTON_WHEEL_UP;e.pressed=true;e.factor=1.;root.push_input(e,true)
func wait_ground_echo():
 for i in hz*12:
  if mark.rift_active and mark.visible and not optic.glass.visible and not rift.prism_ground_pulse().is_empty():return
  await frames(1)
 assert(false,"actual ground pulse has no authored optical path: "+str([rift.snapshot_all(),mark.point,mark.sight,inv.records[P].body.global_position,inv._grounded(inv.records[P]),optic._line_clear(mark,inv.records[P].body)]))
func observe_stage():
 var sg:Node=builder.staging_game;var p:Dictionary=sg.inventory.records[P]
 staged={"isolated":sg.world.get_world_3d()!=w.get_world_3d(),"identity":native(p),"state":sg.rift_camera.snapshot_all(),"carried":p.carried}
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_PRISM_RIFT_PROOF")
 if OS.get_environment("LUNA_PROFILE_SHELL")=="1":
  host=Session.instantiate();host.preferences_path="user://prism_rift_qa_%d.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;await frames(hz/2)
  assert(host.set_display_mode("WINDOWED"));w=host.world;await frames(3)
 else:w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;inv=g.inventory;ui=g.hud;rift=g.rift_camera;optic=g.prism
 for b:RigidBody3D in g.foxes.values():b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
 assert(rift.ready_geometry and optic.records.size()==1 and optic.records.has("EastLedge"))
 mark=optic.records.EastLedge
 assert(mark.parameter_id=="IS_ALIVE" and mark.surface==w.stage.get_node("NaturalEdgeBarriers") and w.stage.portal_wall_visible(mark.point))
 # Both actual authored colliders have the same physical face, not a bypass.
 var rim:StaticBody3D=w.stage.get_node("right_mesa_Rim")
 assert(optic._east_rim(rim))
 var front:=Stage.billboard_point(Vector2(1078,131),Stage.DISTANCE)
 var rear:=Stage.billboard_point(Vector2(1078,131),-19.)
 var hit_a:=PhysicsRayQueryParameters3D.create(front,rear,8);hit_a.exclude=[rim.get_rid()]
 var hit_b:=PhysicsRayQueryParameters3D.create(front,rear,8);hit_b.exclude=[mark.surface.get_rid()]
 var a_hit:Dictionary=w.get_world_3d().direct_space_state.intersect_ray(hit_a)
 var b_hit:Dictionary=w.get_world_3d().direct_space_state.intersect_ray(hit_b)
 assert(a_hit.collider==mark.surface and b_hit.collider==rim and (a_hit.position as Vector3).distance_to(b_hit.position)<.005 and (a_hit.normal as Vector3).dot(b_hit.normal)>.995)
 print("AUTHORED COINCIDENT SURFACES ",a_hit.position," ",b_hit.position," native IDs ",a_hit.collider_id," ",b_hit.collider_id)

 await select_tool(P)
 await begin_tool_dip(P);assert(rift.lease.is_empty() and not rift.states.has(P));tap(KEY_ESCAPE);button(dip_point(),false);await frames(3);await close_menus()
 Input.action_press("walk_forward");Input.action_press("walk_left")
 for i in hz*5:
  if w.player.global_position.distance_to(rift.origin)<inv.REACH*.70:break
  await frames(1)
 Input.action_release("walk_forward");Input.action_release("walk_left");await frames(6)
 assert(w.player.global_position.distance_to(rift.origin)<inv.REACH and w.player.is_on_floor())
 var r:Dictionary=inv.records[P];var identity:=native(r)
 await begin_tool_dip(P);assert(rift._contact() and rift.lease.body==r.body and rift.lease.model==r.model and rift.states.has(P))
 assert(g.world_history.restore_core.capture(true).is_empty())
 await shot("01-real-prism-dip")
 await end_dip();assert(native(r)==identity and inv.carried(P))
 for i in 2:wheel_zoom()
 await frames(hz/3)
 var manual_zoom:float=optic.target_zoom;var camera_size:float=w.camera.size
 assert(manual_zoom>1.2)
 var last:=count(P)
 await wait_tool(P,last)
 assert(rift.states[P].sequence.step==1 and absf(float(rift.states[P].delay)-.5)<.055)
 var start_time:float=g.physics_clock
 var seen:Dictionary={}
 var captured_twitch:=false
 for i in hz:
  if not rift.states[P].has("sequence") or rift.states[P].sequence.step!=1:break
  var progress:float=rift.prism_progress()
  if progress>=0.:
   var beat:=mini(7,floori(progress*8.))
   var twitch:Vector2=rift.prism_scene_center()
   var uv:Vector2=Vector2(rift.states[P].sequence.uv[0],rift.states[P].sequence.uv[1])
   assert(twitch.is_equal_approx(Spec.PRISM_REST+(uv-Spec.PRISM_REST)*Spec.PRISM_BEATS[beat]))
   seen[beat]=true
   if beat==1 and not captured_twitch:
    await shot("02-held-prism-registration-twitch");captured_twitch=true
  await frames(1)
 assert(seen.size()>=7 and captured_twitch and absf(g.physics_clock-start_time-.5)<.12,str(seen))
 assert(rift.states[P].sequence.step==2 and optic.target_zoom==manual_zoom and is_equal_approx(w.camera.size,camera_size))
 for step in [3,4,5]:
  await wait_tool(P,count(P));assert(rift.states[P].sequence.step==step)
  assert((absf(float(rift.states[P].delay)-.5)<.055) if step%2==1 else (float(rift.states[P].delay)>=.51 and float(rift.states[P].delay)<=.82))
  if step==3:
   # Original pane input remains the player's own; twitch must not edit drag target or lens scale.
   var a:=Vector2(620,425);var b:=Vector2(660,400)
   button(a,true);motion(b,true);await frames(2)
   assert(optic.pane.dragging and optic.glass.material.get_shader_parameter("lens_center")==optic.pane.center)
   button(b,false);await frames(2);assert(not optic.pane.dragging)
  if step==5:await shot("03-third-held-twitch")
 for i in hz*2:
  if not rift.states[P].has("sequence"):break
  await frames(1)
 assert(not rift.states[P].has("sequence") and is_equal_approx(optic.target_zoom,manual_zoom) and is_equal_approx(w.camera.size,camera_size))
 # Authored EastLedge test coordinate matches the existing ordinary Prism QA.
 # Only fixture staging of Luna; the real tool is still the actual infected item.
 await select_tool("remote")
 w.player.global_position=Stage.ground_point(Vector2(1020,255))+Vector3.UP*.08
 for i in hz*2:
  if w.player.is_on_floor() and optic._line_clear(mark):break
  await frames(1)
 assert(w.player.is_on_floor() and optic._line_clear(mark),str([w.player.global_position,w.player.is_on_floor(),optic._line_clear(mark),w.camera.global_position,mark.point,mark.sight]))
 await frames(hz)
 var tile:Vector2=await tool_tile(P)
 motion(tile);button(tile,true);motion(tile+Vector2(80,0),true);await frames(3)
 assert(inv.dragging_id==P)
 var drop:=Vector2.INF
 for radius:float in [.85,1.05,1.25,1.4]:
  for i in 12:
   var a:=TAU*float(i)/12.;var point:Vector3=w.player.global_position+Vector3(cos(a)*radius,0.,sin(a)*radius);point.y=w.stage.height_at(Vector2(point.x,point.z),-4.)
   var screen:Vector2=w.camera.unproject_position(point)
   var at:Vector3=inv._surface(P,screen)
   if not at.is_finite():continue
   var clear:=true
   for delta:Vector3 in [Vector3.ZERO,Vector3(.09,-.03,0.),Vector3(-.09,-.03,0.),Vector3(0.,-.03,.09),Vector3(0.,-.03,-.09)]:
    var query:=PhysicsRayQueryParameters3D.create(at+Vector3.UP*(16.*Stage.UNIT/Stage.C-.10)+delta,mark.sight,1|8);query.exclude=[w.player.get_rid()]
    if not w.get_world_3d().direct_space_state.intersect_ray(query).is_empty():clear=false;break
   if clear:drop=screen;print("PREDICTED ",at," -> ",mark.sight," camera ",w.camera.global_position);break
  if drop.is_finite():break
 assert(drop.is_finite())
 motion(drop,true);button(drop,false);await frames(3);await seconds(1.);await close_menus()
 var actual_ray:=PhysicsRayQueryParameters3D.create(r.body.global_position+Vector3.UP*(16.*Stage.UNIT/Stage.C),mark.sight,1|8);actual_ray.exclude=[w.player.get_rid(),r.body.get_rid()]
 var cam_ray:=PhysicsRayQueryParameters3D.create(w.camera.project_ray_origin(w.camera.unproject_position(mark.point)),mark.point,1|8);cam_ray.exclude=[w.player.get_rid(),r.body.get_rid()]
 print("CAM RAY ",w.get_world_3d().direct_space_state.intersect_ray(cam_ray)," mark ",mark.point," wallvisible ",w.stage.portal_wall_visible(mark.point)," underlayer ",w.stage.underlayer_visible)
 print("ACTUAL ",r.body.global_position," -> ",mark.sight," camera ",w.camera.global_position," hits ",w.get_world_3d().direct_space_state.intersect_ray(actual_ray)," observer ",optic._line_clear(mark))
 assert(not inv.carried(P) and native(r)==identity and inv._grounded(r) and optic._line_clear(mark,r.body),str([inv.carried(P),native(r)==identity,inv._grounded(r),optic._line_clear(mark,r.body),inv.last_rejection,r.body.global_position,r.body.linear_velocity,drop,ui.hud.hit(drop)]))
 await wait_ground_echo()
 assert(mark.rift_sprite.visible and mark.rift_sprite.material.shader==mark.RiftWave and not optic.glass.visible)
 await shot("04-real-ground-prism-rune")
 # Ground source visibility, same actual occluded world object (not Luna ray).
 var wall:=StaticBody3D.new();wall.collision_layer=1;wall.collision_mask=0
 var collider:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(1.,2.,.30);collider.shape=box;wall.add_child(collider);w.add_child(wall)
 var from_point:Vector3=r.body.global_position+Vector3.UP*(16.*Stage.UNIT/Stage.C)
 wall.global_position=from_point.lerp(mark.sight,.50);wall.look_at(mark.sight);await frames(2)
 assert(not optic._line_clear(mark,r.body) and not mark.visible and not optic.glass.visible)
 await shot("05-real-occluder-blocks-ground-rune")
 wall.queue_free();await frames(4)
 await wait_ground_echo();key(KEY_V,true);await frames(2);assert(not mark.visible and not optic.glass.visible);key(KEY_V,false);await frames(2)
 await wait_ground_echo()
 # Actual body lift impulse, never an airborne optical ground source.
 r.body.sleeping=false;r.body.apply_central_impulse(Vector3.UP*4.5*r.body.mass)
 for i in hz/3:
  await frames(1)
  if not inv._grounded(r):break
 await frames(2)
 assert(not inv._grounded(r) and rift.prism_ground_pulse().is_empty() and not mark.visible and not rift._visible_source(P),str([inv._grounded(r),rift.prism_ground_pulse(),mark.visible,rift._visible_source(P),r.body.global_position,r.body.linear_velocity]))
 await seconds(1.2)
 for i in hz*2:
  if inv._grounded(r):break
  await frames(1)
 assert(inv._grounded(r))
 # Actual sampled immutable history, require real active pulse even with 1s sample spacing.
 var active:Dictionary={}
 for i in hz*20:
  var cp:Dictionary=g.world_history.checkpoint(.05)
  if not cp.is_empty() and cp.state.core_restore_ready:
   var row:Dictionary=cp.state.core.get("rift_tools",{}).get("states",{}).get(P,{})
   if row.has("sequence") and int(row.sequence.step)%2==1 and float(row.delay)>.22:active=cp;break
  await frames(1)
 assert(not active.is_empty(),"no genuine quiet ground-pulse history")
 var expect:Dictionary=active.state.core.rift_tools
 var history:Node=g.world_history
 var forged:Dictionary=active.state.core.duplicate(true);forged.rift_tools.states[P].remaining=60.
 assert(not history.restore_core.restore(forged,false,true) and history.restore_core.last_rejection=="rift_camera_witness")
 await quiet_live()
 var current:Dictionary=rift.snapshot_all();var old:RefCounted=history.restore_core;var fault:=FaultCore.new();fault.setup(history);history.restore_core=fault
 assert(not history.restore_checkpoint(active) and history.last_restore_rejection=="postcondition_rollback")
 assert(Shared.same(rift.snapshot_all(),current) and native(r)==identity)
 history.restore_core=old;await frames(4);await quiet_live()
 assert(history.restore_checkpoint(active),history.last_restore_rejection)
 assert(Shared.same(rift.snapshot_all(),expect) and native(r)==identity and not inv.carried(P))
 for i in ceili(hz*.15):
  await frames(1)
  if mark.rift_active and mark.visible:break
 assert(mark.rift_active and mark.visible,str([rift.snapshot(P),inv._grounded(r),optic._line_clear(mark,r.body),rift.prism_ground_pulse()]))
 await shot("06-restored-native-ground-optics")
 # Actual portable staging/reload retains native custody and sampled phase.
 path="user://luna_hybrid_profile_qa_prism_rift_%d_%s.json"%[hz,"shell" if is_instance_valid(host) else "direct"]
 for suffix in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 builder=StageBuilder.new();root.add_child(builder);builder.staging_restored.connect(observe_stage)
 var store:=Store.new()
 await quiet_live()
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 var disk:Dictionary=store.read(Profile.valid_payload,path)
 assert(not disk.is_empty() and Shared.same(staged.state,disk.core.rift_tools) and staged.isolated and staged.identity!=identity and not staged.carried)
 assert(not (await builder.validate_disk(g,store,path)).is_empty(),builder.last_rejection)
 var bad:=disk.duplicate(true);bad.core.rift_tools.states[P].sequence={"step":1,"base":1.,"owned":1.,"uv":[.509,.52]};assert(not Profile.valid_payload(bad))
 bad=disk.duplicate(true);bad.core.rift_tools.states[P].sequence={"step":1,"base":1.,"owned":1.,"uv":[.50-.009*.9,.52]};bad.core.rift_tools.states[P].delay=.8;assert(not Profile.valid_payload(bad))
 bad=disk.duplicate(true);bad.core.artifacts.erase(P);assert(not Profile.valid_payload(bad))
 # STOP respects simulation-time pulse and cannot create extra phase.
 var remain:float=rift.states[P].remaining;var phase:Dictionary=rift.snapshot(P)
 assert(g.world_clock.set_pace_scale(0.));await seconds(.5);assert(absf(float(rift.states[P].remaining)-remain)<.05 and Shared.same({"version":1,"order":[P],"states":{P:phase}},rift.snapshot_all()))
 assert(g.world_clock.set_pace_scale(8.))
 for i in 30000:
  if not rift.states.has(P):break
  await physics_frame
 assert(not rift.states.has(P) and native(r)==identity)
 assert(g.world_clock.set_pace_scale(1.));await frames(hz/2)
 assert(not mark.visible and not mark.rift_active and not optic.glass.visible)
 await shot("07-expired-no-optic-leak")
 for suffix in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 print("PASS original Prism three sim pulses/8 cels, actual pane drag/zoom unchanged, native ground rune and occlusion/airborne/eyes, immutable rollback/portable/expiry ",hz," shell=",is_instance_valid(host));quit()
