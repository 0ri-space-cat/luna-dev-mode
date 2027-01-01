extends "res://qa/direct_hack_3d.gd"
const Session=preload("res://shell/session_3d.tscn")
const Store=preload("res://shell/profile_store_3d.gd")
const Builder=preload("res://shell/profile_stage_builder_3d.gd")
const Profile=preload("res://shell/profile_checkpoint_3d.gd")
var host:Node
var shell_mode:=false
var builder:Node
var witness:Dictionary={}
var profile_path:=""
func _witness():
 var sg:Node=builder.staging_game;var x:Node3D=sg.world.maples.MEADOWS_MAPLE_ROUND;var y:Node3D=sg.world.maples.MEADOWS_MAPLE_TIERED
 witness={"a":x.get_rid(),"b":y.get_rid(),"a_at":x.global_position,"b_at":y.global_position,"hue_a":x.hue,"hue_b":y.hue,"size_a":x.current_size,"isolated":sg.world.get_world_3d()!=w.get_world_3d()}
func _cleanup():
 for suffix:String in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(profile_path+suffix))
func _forged(data:Dictionary):
 var envelope:Dictionary={"kind":Store.KIND,"format":Store.FORMAT,"payload":data,"sha256":Store._canonical(data).sha256_text()}
 var file:=FileAccess.open(profile_path,FileAccess.WRITE);assert(file!=null);file.store_string(JSON.stringify(envelope,"",true,true));file.close()
func near_tree(b:Node3D):
 w.player.position=b.global_position+Vector3(0.,.10,.79);w.player.velocity=Vector3.ZERO;g.click_goal=Vector3.INF
 await frames(hz/2);face(b.global_position-w.player.global_position);await frames(2)
 assert(g.ordinary_hack_reachable(b))
func edit_tree(b:Node3D):
 await near_tree(b);tap(KEY_E);assert(g.direct_hack.pending.get("id","")==b.entity_id)
 await frames(ceili(hz*1.25));assert(ui.editor.visible and ui.editor.id==b.entity_id and g.direct_hack.pending.is_empty() and g.direct_hack.body_lease_valid(b))
 assert(g.direct_hack.last_bonk.id==b.entity_id and g.direct_hack.last_bonk.error<.12)
 assert(g.direct_hack.outline.active_for(b) and not g.direct_hack.outline.meshes().is_empty())
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_MAIN_MAPLES_PROOF");shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 if shell_mode:
  host=Session.instantiate();host.preferences_path="user://luna_maples_qa_%s.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;await frames(hz/2);w=host.world
 else:
  w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;ui=g.hud;p=g.pockets
 # Repeat-route fixture: knowledge only, never grants cursor authority.
 g.direct_hack.discoveries.cursor=true;g.direct_hack.discoveries.interface=true
 for b:RigidBody3D in g.foxes.values():
  b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
 await frames(hz)
 assert(w.maples.size()==2 and not Profile.new().capture(g).is_empty())
 var a:Node3D=w.maples.MEADOWS_MAPLE_ROUND;var b:Node3D=w.maples.MEADOWS_MAPLE_TIERED
 assert(a.variant==0 and b.variant==1 and a.model.mesh!=b.model.mesh and a.get_rid()!=b.get_rid() and a.unchanged_root() and b.unchanged_root())
 var a_rid:RID=a.get_rid();var b_rid:RID=b.get_rid();var a0:Vector3=a.global_position;var b0:Vector3=b.global_position
 await screenshot("01-real-authored-meadow-maples")
 # Merely moving a pointer does not expose a secret before the cursor hack.
 var crown:Vector2=w.camera.unproject_position(a.global_position+Vector3.UP*2.15)
 motion(crown);await frames(3);assert(g.direct_hack.highlighted==null)
 await edit_tree(a);await screenshot("02-real-round-maple-editor")
 g.apply_hack(a.entity_id,{"size":1.10,"color":.19,"is_alive":true});assert(not ui.editor.visible and a.alive and a.get_rid()==a_rid)
 await frames(ceili(hz*1.7));assert(a.rig_active and a.gait.blend>.9 and a.global_position.distance_to(a0)>.12 and a.hue==.19 and absf(a.current_size-1.10)<.02)
 await screenshot("03-real-round-maple-awake")
 assert(not Profile.new().capture(g).is_empty(),"Grounded moving tree now has an explicit motion profile")
 await edit_tree(a);g.apply_hack(a.entity_id,{"is_alive":false});await frames(hz);assert(not a.rig_active and not a.alive and a.get_rid()==a_rid)
 await edit_tree(b);assert(ui.editor.id==b.entity_id);g.apply_hack(b.entity_id,{"is_alive":true});await frames(ceili(hz*1.8))
 assert(b.rig_active and b.gait.blend>.9 and b.global_position.distance_to(b0)>.08 and b.get_rid()==b_rid)
 await screenshot("04-real-tiered-maple-awake")
 await edit_tree(b);g.apply_hack(b.entity_id,{"is_alive":false});await frames(hz);assert(not b.rig_active)
 # Unlock the cursor via the same hidden local interaction as the player,
 # then click the physical crown remotely rather than the tiny trunk.
 w.player.position=Stage.ground_point(Vector2(810.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2);face(Vector3.RIGHT)
 var d:Node=g.direct_hack;var o:Vector2=w.camera.unproject_position(w.player.global_position+Vector3.UP*.12)
 motion(o+Vector2(d._screen_reach()*.70,0.));await frames(3);assert(d._cursor_near())
 key(KEY_E,true);await frames(ceili(hz*3.15));key(KEY_E,false);assert(ui.editor.visible and ui.editor.id=="PLAYER_CURSOR")
 click(ui.editor.controls.HACK_VIA_CURSOR.get_global_rect().get_center());await save();assert(d.flags.HACK_VIA_CURSOR and not ui.editor.visible)
 var aim:Vector2=w.camera.unproject_position(b.global_position+Vector3.UP*2.05)
 assert(d._pointed_body(aim)==b and not g.ordinary_hack_reachable(b),str([aim,b.global_position,w.player.global_position]))
 motion(aim);await frames(3);assert(d.highlighted==b)
 click(aim);await frames(3);assert(ui.editor.visible and ui.editor.id==b.entity_id and d.body_lease_valid(b))
 await screenshot("05-real-remote-crown-hack")
 g.apply_hack(b.entity_id,{"color":.37});await frames(2);assert(not ui.editor.visible and b.hue==.37 and b.get_rid()==b_rid and a.hue==.19)
 await frames(hz);assert(a.quiet_root() and b.quiet_root() and not Profile.new().capture(g).is_empty() and not g.world_history.restore_core.capture().is_empty())
 profile_path="user://luna_hybrid_profile_qa_maples_%s_%s.json"%["shell" if shell_mode else "world",hz];_cleanup();builder=Builder.new();root.add_child(builder);var store:=Store.new();builder.staging_restored.connect(_witness)
 assert(await builder.validate_and_save(g,store,profile_path),builder.last_rejection)
 var saved:Dictionary=store.read(Profile.valid_payload,profile_path);assert(witness.isolated and witness.a!=a_rid and witness.b!=b_rid and witness.a_at.distance_to(a.global_position)<.002 and witness.b_at.distance_to(b.global_position)<.002 and absf(witness.hue_a-.19)<.001 and absf(witness.hue_b-.37)<.001 and absf(witness.size_a-1.10)<.001)
 motion(aim);click(aim);await frames(3);assert(ui.editor.visible and ui.editor.id==b.entity_id);g.apply_hack(b.entity_id,{"color":.41});await frames(5)
 assert(await builder.validate_and_save(g,store,profile_path),builder.last_rejection);var newer:Dictionary=store.read(Profile.valid_payload,profile_path)
 var forged:Dictionary=newer.duplicate(true);forged.core.profile_maples[b.entity_id].hue=1.8;_forged(forged)
 var recovered:Dictionary=await builder.validate_disk(g,store,profile_path);assert(store.recovered_backup and Store._canonical(recovered)==Store._canonical(saved))
 forged=newer.duplicate(true);forged.core.profile_maples[b.entity_id].position=[0.,-50.,0.];_forged(forged)
 recovered=await builder.validate_disk(g,store,profile_path);assert(store.recovered_backup and Store._canonical(recovered)==Store._canonical(saved) and b.get_rid()==b_rid and b.hue==.41)
 builder.queue_free()
 if shell_mode:host.queue_free()
 else:w.queue_free()
 current_scene=null;await frames(3)
 if shell_mode:
  host=Session.instantiate();host.preferences_path="user://luna_maples_qa_%s.cfg"%hz;root.add_child(host);current_scene=host;await frames(hz/2);w=host.world
 else:
  w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;ui=g.hud;p=g.pockets;await frames(hz/2)
 g.set_meta(&"profile_import_staging",true);var profile:=Profile.new();assert(profile.restore_staging(g,recovered),profile.last_rejection)
 a=w.maples.MEADOWS_MAPLE_ROUND;b=w.maples.MEADOWS_MAPLE_TIERED
 assert(a.get_rid()!=a_rid and b.get_rid()!=b_rid and absf(a.hue-.19)<.001 and absf(b.hue-.37)<.001 and absf(a.current_size-1.10)<.001 and a.global_position.distance_to(Vector3(saved.core.profile_maples[a.entity_id].position[0],saved.core.profile_maples[a.entity_id].position[1],saved.core.profile_maples[a.entity_id].position[2]))<.002)
 await frames(5);await near_tree(a);await screenshot("06-real-fresh-rooted-maple")
 await edit_tree(a);g.apply_hack(a.entity_id,{"is_alive":true});await frames(ceili(hz*1.6));assert(a.rig_active and a.gait.blend>.9 and not Profile.new().capture(g).is_empty())
 await screenshot("07-real-resumed-maple-awake")
 _cleanup()
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS both authored main meadow maples, actual E and remote crown cursor, genuine gait/wake, rooted physical disk restore, forged hue/position fallback, grounded active tree permitted and real renewed wake ",hz," shell=",shell_mode)
 quit()
