extends SceneTree
## Private actual local active-body and retained-wand proof.
## Group gates, active profile/rewind and final authorization remain excluded.
const Meadow=preload("res://meadow.tscn")
const Session=preload("res://shell/session_3d.tscn")
const Lake=preload("res://world/lake_stage.gd")
const Registry=preload("res://mechanics/luna_control_registry_3d.gd")
var w:Node;var g:Node;var host:Node;var hz:=60;var out:=""
var failures:Array[String]=[]
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
 await process_frame
func check(ok:bool,label:String):
 if not ok:failures.append(label)
func key(code:Key,down:bool,shift:=false):
 var e:=InputEventKey.new();e.physical_keycode=code;e.keycode=code;e.pressed=down;e.shift_pressed=shift
 Input.parse_input_event(e);Input.flush_buffered_events()
func point(at:Vector3):
 var local:Vector2=w.camera.unproject_position(at)
 # The actual shell window is smaller/offset. Convert from the world
 # virtual viewport into outer root coordinates using its live frame,
 # exactly inverse to VirtualSession._creature_pointer_local.
 var outer:Vector2=local if not is_instance_valid(host) else host.game_rect().position+local*host.game_rect().size/Vector2(host.game_viewport.size)
 var e:=InputEventMouseMotion.new();e.position=outer;e.global_position=outer
 root.push_input(e,true)
func point_actor(b:CharacterBody3D):
 for offset:Vector3 in [Vector3.UP*.43,Vector3.UP*.28,Vector3.UP*.52,Vector3(.04,.34,0),Vector3(-.04,.34,0)]:
  var at:=b.position+offset;var screen:Vector2=w.camera.unproject_position(at)
  if g.cursor_ray(screen).get("collider")!=b:continue
  point(at)
  return
 check(false,"actual virtual pointer has no projected native target "+str(b.name))
func shot(id:String):
 if out.is_empty() or DisplayServer.get_name()=="headless":return
 await process_frame;await RenderingServer.frame_post_draw
 assert(root.get_texture().get_image().save_png(out.path_join(id+".png"))==OK)
func ground(p:Vector3):
 w.player.global_position=p+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
 await frames(hz/2)
func run():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 out=OS.get_environment("LUNA_SHARED_PROOF");if not out.is_empty():DirAccess.make_dir_recursive_absolute(out)
 if true:
  host=Session.instantiate();host.preferences_path="user://shared_luna_%d.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;await frames(hz/2)
  assert(host.set_display_mode("WINDOWED"));w=host.world;await frames(3)
 else:
  w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay
 for b in g.foxes.values():b.record.set_parameter("ai_enabled",false);b.capture()
 check(w.lake.control_foundation==null,"shipping setup accidentally installs foundation")
 await ground(w.lake.gate_point());key(KEY_E,true);key(KEY_E,false);await frames(hz)
 if not w.lake.inside:print("FAIL actual E gate");quit(1);return
 var lake_x:=610.
 w.player.position=Lake.ground_point(Vector2(lake_x,Lake.shore_y(lake_x)-35.))+Vector3.UP*.06;w.player.velocity=Vector3.ZERO
 # Real normal Lake births from the physical original water contact.
 for i in range(hz*9):
  await physics_frame
  if w.lake.clones.size()>=2:break
 if w.lake.clones.size()!=2:print("FAIL real two births ",w.lake.clones.keys());quit(1);return
 var a:CharacterBody3D=w.lake.clones["LUNA_LAKE_COPY"]
 var b:CharacterBody3D=w.lake.clones["LUNA_LAKE_COPY_2"]
 await ground(Lake.ground_point(Vector2(525,665)))
 for i in range(hz*14):
  if w.lake.births.is_empty() and a.action!="BIRTH" and b.action!="BIRTH" and a.is_on_floor() and b.is_on_floor():break
  await physics_frame
 if not w.lake.births.is_empty() or a.action=="BIRTH" or b.action=="BIRTH":print("FAIL real clone birth egress ",w.lake.births," ",a.action," ",b.action);quit(1);return
 # Only legal starting positions are fixture setup; no movement is
 # synthesized after the native control assignment.
 a.configure_control(false,"NONE");b.configure_control(false,"NONE")
 for pair in [[a,Vector2(440,650)],[b,Vector2(580,650)]]:
  var p:=Lake.ground_point(pair[1]);check(w.stage.is_walkable(p) and not w.stage.in_water(p),"dry clone start")
  pair[0].global_position=p+Vector3.UP*.1;pair[0].velocity=Vector3.ZERO
 await ground(Lake.ground_point(Vector2(525,650)))
 var original:CharacterBody3D=w.player
 var rid0:=original.get_rid();var rid1:=a.get_rid();var rid2:=b.get_rid()
 var models:=[w.girl.get_instance_id(),a.girl.get_instance_id(),b.girl.get_instance_id()]
 var frozen:=a.global_position
 key(KEY_D,true);await frames(ceili(hz*.3));key(KEY_D,false);await frames(3)
 check(a.global_position.distance_to(frozen)<.04 and not a.accepts_player_input(),"default no shared input")
 await ground(Lake.ground_point(Vector2(525,650)))
 var registry:=Registry.new()
 check(registry.setup(w),"registry actual canonical original");w.lake.control_foundation=registry
 registry.selection_enabled=true
 var original_state:RefCounted=w.body_state_for(original);var a_state:RefCounted=w.body_state_for(a)
 assert(g.self_hack.authority() and g.inventory.carried("wand"))
 # A real physical direct E strike opens unauthorized copy, not selection.
 g.apply_hack(a.entity_id,{"control_source":"PLAYER"})
 assert(a.control_source=="NONE")
 key(KEY_A,true);await frames(3);key(KEY_A,false);await frames(2)
 point_actor(a);await frames(1)
 key(KEY_E,true);key(KEY_E,false)
 await frames(hz)
 assert(g.hud.editor.visible and g.hud.editor.id==a.entity_id and w.player==original)
 assert(g.direct_hack.body_lease_valid(a) and w.body_state_for(a)==a_state and a.get_rid()==rid1)
 var e:Control=g.hud.editor
 var mind:Control=e.get_node("WandTab_"+str(e._slot_tabs.find("Разум")))
 click_local(mind.get_global_rect().get_center());await frames(2)
 assert(e.controls.has("control_source") and e.controls.has("ai_enabled"))
 var c:OptionButton=e.controls.control_source
 click_local(c.get_global_rect().get_center());await frames(2)
 var popup:PopupMenu=c.get_popup()
 assert(popup.visible)
 popup.set_focused_item(c.item_count-1)
 key(KEY_ENTER,true);key(KEY_ENTER,false);await frames(2)
 assert(e.pending.get("control_source","")=="PLAYER",str(e.pending))
 await shot("01-native-mind-control-editor")
 click_local(e.global_position+Vector2(226,e.size.y-41));await frames(4)
 assert(not e.visible and a.control_source=="PLAYER" and not a.ai_enabled)
 assert(w.body_state_for(a)==a_state and a.get_rid()==rid1 and a.girl.get_instance_id()==models[1])
 point_actor(a);await frames(1)
 key(KEY_E,true);key(KEY_E,false);await frames(4)
 assert(w.player==a and w.canonical_luna==original and g.health==a_state.health)
 assert(not g.inventory.carried("wand"))
 var r:Dictionary=g.inventory.record(g.inventory.physical_id("wand"));var wand_rid:RID=r.body.get_rid()
 await frames(hz/2)
 await ground(r.body.global_position+Vector3(-.55,0,.2))
 point(r.body.global_position);key(KEY_F,true);key(KEY_F,false);await frames(4)
 print("pickup ",g.inventory.carried("wand")," tool ",g.active_tool," mode ",g.wands.hack_wand_developer()," subject ",a.global_position," item ",r.body.global_position)
 assert(g.inventory.carried("wand") and r.body.get_rid()==wand_rid and g.self_hack.authority())
 var self_found:=false
 for p:Vector2 in [Vector2(350,690),Vector2(390,590),Vector2(490,605),Vector2(610,580),Vector2(760,590),Vector2(700,630)]:
  var at:=Lake.ground_point(p)
  if not w.stage.is_walkable(at) or w.stage.in_water(at):continue
  await ground(at)
  key(KEY_A,true);await frames(3);key(KEY_A,false);await frames(3)
  point(Lake.ground_point(Vector2(920,660)));await frames(1)
  if g.direct_hack._choose().is_empty():self_found=true;break
 assert(self_found,str(g.direct_hack._choose()))
 key(KEY_E,true);await frames(hz*7);key(KEY_E,false);await frames(1)
 assert(e.visible and e.id==a.entity_id and g.direct_hack.self_lease_valid() and w.player==a)
 assert(g.direct_hack.feedback.target==a and w.active_luna_state()==a_state and a.get_rid()==rid1 and a.girl.get_instance_id()==models[1])
 # Exercise every native frame during the approved whole-model glitch.
 for j in hz:
  await frames(1)
  assert(w.active_luna_state()==a_state and w.body_state_for(a)==a_state and w.collider==a.collider)
 await shot("02-native-selected-self-identity-editor")
 var old_speed:float=original_state.speed;var slider:HSlider=e.controls.speed
 click_local(slider.get_global_rect().position+Vector2(slider.size.x*.85,slider.size.y*.5));await frames(2)
 assert(e.pending.has("speed") and absf(float(e.pending.speed)-old_speed)>.01)
 var chosen_speed:float=e.pending.speed
 click_local(e.global_position+Vector2(226,e.size.y-41));await frames(4)
 assert(not e.visible and absf(a_state.speed-chosen_speed)<.011 and original_state.speed==old_speed and w.player==a)
 assert(a.get_rid()==rid1 and a.girl.get_parent()==a and original.get_rid()==rid0)
 # Actual passive canonical body is target, never the active copy alias.
 await ground(original.global_position+Vector3(-.75,0,0))
 key(KEY_D,true);await frames(3);key(KEY_D,false);await frames(2)
 point(original.global_position+Vector3.UP*.43);await frames(1)
 assert(g.direct_hack._choose().get("body")==original,str(g.direct_hack._choose()))
 key(KEY_E,true);key(KEY_E,false);await frames(hz)
 assert(e.visible and e.id=="LUNA" and g.direct_hack.body_lease_valid(original) and not g.direct_hack.self_lease_valid())
 assert(g.direct_hack.feedback.target==original and w.body_state_for(original)==original_state and w.player==a)
 await shot("03-native-passive-canonical-editor")
 var old_clone_speed:float=a_state.speed
 slider=e.controls.speed
 click_local(slider.get_global_rect().position+Vector2(slider.size.x*.85,slider.size.y*.5));await frames(2)
 var chosen_original_speed:float=e.pending.get("speed",old_speed)
 assert(absf(chosen_original_speed-old_speed)>.01)
 click_local(e.global_position+Vector2(226,e.size.y-41));await frames(4)
 assert(not e.visible and absf(original_state.speed-chosen_original_speed)<.03 and a_state.speed==old_clone_speed)
 # Physical cursor and retained wand profile discovery, no injected authority.
 original.global_position=Lake.ground_point(Vector2(930,690))+Vector3.UP*.08;original.velocity=Vector3.ZERO
 var found_cursor:=false
 for p:Vector2 in [Vector2(610,650),Vector2(650,640),Vector2(710,650),Vector2(770,660),Vector2(580,620),Vector2(490,640),Vector2(650,690)]:
  var at:=Lake.ground_point(p)
  if not w.stage.is_walkable(at) or w.stage.in_water(at):continue
  await ground(at)
  key(KEY_D,true);await frames(3);key(KEY_D,false);await frames(3)
  var face:Vector2=w.camera.unproject_position(a.global_position+Vector3.UP*.12)
  motion_local(face+Vector2(g.direct_hack._screen_reach()*.7,0.));await frames(3)
  if g.direct_hack._choose().get("kind")=="cursor":found_cursor=true;break
 assert(found_cursor,str(g.direct_hack._choose()))
 key(KEY_E,true);await frames(ceili(hz*6.2));key(KEY_E,false);await frames(2)
 assert(e.visible and e.id=="PLAYER_CURSOR")
 for flag:String in ["HACK_VIA_CURSOR","DRAG_ENTITIES","DRAG_PLAYER","WINDOW_LIMIT"]:
  var toggle:CheckButton=e.controls[flag];var scroll:ScrollContainer=e._scroll
  scroll.scroll_vertical=maxi(0,roundi(toggle.get_parent().position.y-scroll.size.y*.42));await process_frame
  click_local(toggle.get_global_rect().get_center());await frames(2)
 click_local(e.global_position+Vector2(226,e.size.y-41));await frames(3)
 assert(not e.visible and g.direct_hack.cursor_enabled() and g.direct_hack.flags.DRAG_ENTITIES and g.direct_hack.flags.DRAG_PLAYER and not g.direct_hack.flags.WINDOW_LIMIT)
 var f:RefCounted=host.frame_runtime;var alpha:RefCounted=host.alpha
 assert(host.desktop_unlocked() and alpha.trash.visible and f.solid)
 click_outer(alpha.trash.get_global_rect().get_center());await frames(3);assert(alpha.bin.visible)
 click_outer(alpha.app.get_global_rect().get_center());await frames(6)
 assert(alpha.scene.prepared and alpha.window.visible and not alpha.scene.active)
 # A passive canonical body occupies a real unobscured dry support; no duplicate.
 var native_shape:CapsuleShape3D=original_state.collider_for(original).shape
 var source:=Vector3.INF
 var exclude_original:Array[RID]=[original.get_rid()]
 var view:=w.get_viewport().get_visible_rect()
 for x in range(int(view.size.x*.85),int(view.size.x*.35),-15):
  for y in range(int(view.size.y*.75),int(view.size.y*.45),-10):
   var p:=Vector2(x,y)
   if g.hud.is_pointer_over_ui(p) or host.creature_drag_alpha_blocks(p):continue
   var h:Dictionary=g.cursor_ray(p,1)
   if h.is_empty() or not h.collider is StaticBody3D:continue
   var at:Vector3=h.position+Vector3.UP*.055
   if w.stage.is_walkable(at) and not w.stage.in_water(at) and g.spatial_wand._dry_support(native_shape,at,exclude_original) and g.spatial_wand._space(native_shape,at,exclude_original):source=at;break
  if source.is_finite():break
 assert(source.is_finite())
 original.global_position=source;original.velocity=Vector3.ZERO;await frames(hz/2)
 var from:=Vector2.INF
 for offset in [.43,.3,.52]:
  var p:Vector2=w.camera.unproject_position(original.global_position+Vector3.UP*offset)
  if not host.creature_drag_alpha_blocks(p) and not g.hud.is_pointer_over_ui(p) and g.hack_scene_ray(p).get("collider")==original:from=p;break
 assert(from.is_finite(),"actual native passive canonical pick")
 source=original.global_position
 var active_at:Vector3=a.global_position
 var old_state_health:float=original_state.health;var own_health:float=a_state.health
 var from_outer:Vector2=outer(from)
 motion_outer(from_outer);button_outer(from_outer,true)
 motion_outer(from_outer+Vector2(35.,0),true);await frames(3)
 assert(g.direct_hack.dragging_subject(original) and host.creature_drag_overlay.active())
 assert(original_state.model_for(original).get_instance_id()==models[0] and w.body_state_for(original)==original_state and original.get_rid()==rid0)
 assert(original_state.model_for(original).get_parent()==host.creature_drag_overlay.stage)
 var over:Vector2=alpha.content_rect().get_center()
 motion_outer(over,true);await frames(4)
 assert(g.direct_hack.dragging_subject(original) and original.global_position.distance_to(source)<.05 and a.global_position.distance_to(active_at)<.05)
 await shot("01-passive-canonical-real-foreground-alpha")
 var legal:Vector3=g.direct_hack._last_creature_point();button_outer(over,false);await frames(hz)
 assert(not g.direct_hack.dragging_subject(original) and not host.creature_drag_overlay.active() and original_state.model_for(original).get_parent()==original and w.body_state_for(original)==original_state)
 assert(original.global_position.distance_to(legal if legal.is_finite() else source)<.12 and original.get_rid()==rid0 and w.player==a and original_state.health==old_state_health and a_state.health==own_health and not alpha.scene.active)
 # Actual held frame editor toggles the physical window boundary.
 var edge:=outer(Vector2(w.get_viewport().get_visible_rect().size.x-4.,w.get_viewport().get_visible_rect().size.y*.65))
 motion_outer(edge);button_outer(edge,true);await frames(ceili(hz*6.2));button_outer(edge,false);await frames(2)
 assert(e.visible and e.id=="GAME_FRAME",str([e.id,g.direct_hack.pending]))
 var solid:CheckButton=e.controls.GAME_FRAME;click_local(solid.get_global_rect().get_center());await frames(2)
 click_local(e.global_position+Vector2(226,e.size.y-41));await frames(3)
 assert(not e.visible and not f.solid)
 # Move the actual selected clone to an uncovered native dry point if needed.
 var model:Node3D=a.girl;var state:RefCounted=a_state
 var safe:=Vector3.INF
 for x in range(int(view.size.x*.82),int(view.size.x*.35),-14):
  for y in range(int(view.size.y*.73),int(view.size.y*.48),-10):
   var p:=Vector2(x,y)
   if host.creature_drag_alpha_blocks(p) or g.hud.is_pointer_over_ui(p):continue
   var h:Dictionary=g.cursor_ray(p,1)
   if h.is_empty() or not h.collider is StaticBody3D:continue
   var at:Vector3=h.position+Vector3.UP*.055
   if f._safe(at,w.stage) and not host.creature_drag_alpha_blocks(w.camera.unproject_position(at+Vector3.UP*.45)):safe=at;break
  if safe.is_finite():break
 assert(safe.is_finite());await ground(safe)
 var grab:Vector2=outer(g.self_hack.bounds().get_center())
 assert(not alpha.contains(grab))
 var desktop:=Vector2(90.,650.)
 motion_outer(grab);button_outer(grab,true);motion_outer(grab+Vector2(35.,0.),true);await frames(3)
 assert(g.direct_hack.dragging_player())
 motion_outer(desktop,true);await frames(4)
 assert(f.outside and f.drag_held and w.player==a and w.active_luna_state()==state and w.body_state_for(a)==state and a.get_rid()==rid1 and w.girl==model and model.get_parent()==f.desktop_stage and f.custody_body==a)
 button_outer(desktop,false);await frames(4)
 assert(f.outside and not f.drag_held and not alpha.scene.active)
 await shot("02-selected-native-body-desktop")
 var origin:Vector2=f.outer_point-Vector2(0,40)
 var target:Vector2=alpha.content_rect().position+(alpha.viewport.get_canvas_transform()*alpha.scene.entry_point/Vector2(alpha.viewport.size))*alpha.content_rect().size
 var to:=target-Vector2(0,40)
 motion_outer(origin);button_outer(origin,true);motion_outer(to,true);await frames(3)
 assert(f.drag_held and not alpha.scene.active and model.visible and w.active_luna_state()==state)
 button_outer(to,false);await frames(hz)
 assert(alpha.scene.active and not model.visible and f.outside and w.player==a and w.body_state_for(a)==state and w.active_luna_state()==state and a.get_rid()==rid1 and original.get_rid()==rid0)
 var alpha_start:Vector2=alpha.scene.actor.position
 key(KEY_D,true);await frames(ceili(hz*.40));key(KEY_D,false);await frames(3)
 assert(alpha.scene.actor.position.distance_to(alpha_start)>4.,str([alpha_start,alpha.scene.actor.position]))
 await shot("03-selected-copy-uses-native-2d-alpha")
 alpha.request_exit();await frames(hz)
 assert(not alpha.scene.active and model.visible and f.outside and w.player==a and w.active_luna_state()==state)
 await shot("04-selected-same-model-after-alpha")
 key(KEY_HOME,true);key(KEY_HOME,false);await frames(5)
 assert(not f.outside and not w.player_outside and w.player==a and a.get_rid()==rid1 and w.girl==model and model.get_parent()==a and w.active_luna_state()==state and f.custody_body==null)
 assert(w.canonical_luna==original and original.get_rid()==rid0 and original_state.health==old_state_health and a_state.health==own_health)
 await shot("05-selected-same-body-back")
 print("PASS private real passive canonical overlay reservation and Alpha rejection, active selected native clone frame/desktop/Alpha/return with same actual model/RID, separate native life")
 quit(0)
func models_ref(state:RefCounted,body:CharacterBody3D)->Node3D:return state.model_for(body)
func outer(p:Vector2)->Vector2:return host.game_rect().position+p*host.game_rect().size/Vector2(host.game_viewport.size)
func motion_outer(p:Vector2,held:=false):
 var m:=InputEventMouseMotion.new();m.position=p;m.global_position=p;m.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0;root.push_input(m,true)
func button_outer(p:Vector2,pressed:bool):
 var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.position=p;e.global_position=p;e.pressed=pressed;root.push_input(e,true)
func click_outer(p:Vector2):motion_outer(p);button_outer(p,true);button_outer(p,false)
func motion_local(p:Vector2):motion_outer(outer(p))
func button_local(p:Vector2,pressed:bool):button_outer(outer(p),pressed)
func click_local(p:Vector2):click_outer(outer(p))
