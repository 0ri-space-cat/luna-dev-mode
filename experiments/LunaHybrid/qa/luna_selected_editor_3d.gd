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
 if OS.get_environment("LUNA_PROFILE_SHELL")=="1":
  host=Session.instantiate();host.preferences_path="user://shared_luna_%d.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;await frames(hz/2)
  assert(host.set_display_mode("WINDOWED"));w=host.world;await frames(3)
 else:
  w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay
 for b in g.foxes.values():b.record.set_parameter("ai_enabled",false);b.capture()
 check(w.lake.control_foundation==null,"shipping setup accidentally installs foundation")
 await ground(w.lake.gate_point());key(KEY_E,true);key(KEY_E,false);await frames(hz)
 if not w.lake.inside:print("FAIL actual E gate");quit(1);return
 var x:=610.
 w.player.position=Lake.ground_point(Vector2(x,Lake.shore_y(x)-35.))+Vector3.UP*.06;w.player.velocity=Vector3.ZERO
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
 for p:Vector2 in [Vector2(650,690),Vector2(610,650),Vector2(650,640),Vector2(710,650),Vector2(770,660),Vector2(580,620),Vector2(490,640),Vector2(650,580),Vector2(650,600)]:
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
 var toggle:CheckButton=e.controls.HACK_VIA_CURSOR;click_local(toggle.get_global_rect().get_center());await frames(2)
 click_local(e.global_position+Vector2(226,e.size.y-41));await frames(3)
 assert(g.direct_hack.cursor_enabled() and not e.visible)
 var wand_target:String=g.wands.hack_wand_token()
 var slot:Vector2=g.hud.hud.tool_center()
 motion_local(slot);button_local(slot,true);await frames(ceili(hz*6.3));button_local(slot,false);await frames(2)
 assert(e.visible and e.id==wand_target and g.direct_hack.slot_lease_valid(wand_target))
 var old_spell:int=int(g.wands.magic.loadouts[wand_target].slots[0])
 # Exact authorization is the actual open physical slot editor's batch.
 g.apply_hack(wand_target,{"SPELL_ENABLED_"+str(old_spell):false,"SPELL_ENABLED_11":true})
 assert(not e.visible and g.wands.can_cast_hidden_hack())
 g.select_spell(11);await frames(4)
 var target:Vector2=w.camera.unproject_position(original.global_position+Vector3.UP*.43)
 motion_local(target);key(KEY_SHIFT,true);await frames(ceili(hz*.19));click_local(target);key(KEY_SHIFT,false)
 for j in hz*3:
  await frames(1)
  if e.visible:break
 assert(e.visible and e.id=="LUNA" and g.hidden_hack.lease_valid(original) and not g.hidden_hack.self_lease_valid(),str([g.hidden_hack.last_receiver,e.id,g.hidden_hack.lease]))
 assert(not e.entries.has("Разум") and g.direct_hack.feedback.target==original and w.player==a)
 await shot("04-native-selected-hack-projectile-passive-original")
 var prior_source:String=registry.original_source
 g.apply_hack("LUNA",{"control_source":"PLAYER"})
 assert(e.visible and registry.original_source==prior_source)
 g.hud.close_hack();await frames(ceili(hz*2.5))
 # Native reflected projectile must address the selected copy, never the canonical original.
 var aim:Vector2=w.camera.unproject_position(a.global_position+Vector3.UP*.76+Vector3(-1.9,0,-.25))
 motion_local(aim);key(KEY_SHIFT,true);await frames(ceili(hz*.19));click_local(aim);key(KEY_SHIFT,false)
 for j in hz:
  await frames(1)
  if is_instance_valid(g.hidden_hack.shot):break
 assert(is_instance_valid(g.hidden_hack.shot))
 var impact:Vector3=g.hidden_hack.shot.global_position+g.hidden_hack.heading*.8
 var desired:Vector3=impact.direction_to(a.global_position+Vector3.UP*.43*w.physical_size)
 var normal:Vector3=(g.hidden_hack.heading-desired).normalized()
 var wall:=StaticBody3D.new();wall.collision_layer=1;wall.collision_mask=0;wall.set_meta("reflects_projectiles",true)
 var box:=CollisionShape3D.new();var sh:=BoxShape3D.new();sh.size=Vector3(1.7,1.7,.07);box.shape=sh;wall.add_child(box);w.add_child(wall);wall.global_position=impact;wall.look_at(impact+normal,Vector3.UP)
 for j in hz*3:
  await frames(1)
  if e.visible:break
 assert(e.visible and e.id==a.entity_id and g.hidden_hack.self_lease_valid() and g.hidden_hack.last_reflections==1 and g.hidden_hack.last_receiver==a.entity_id)
 assert(g.direct_hack.feedback.target==a and w.active_luna_state()==a_state and a.get_rid()==rid1 and original.get_rid()==rid0)
 await shot("05-native-selected-reflected-self")
 g.hud.close_hack();wall.queue_free();await frames(3)
 key(KEY_HOME,true);key(KEY_HOME,false);await frames(3)
 assert(w.player==original)
 print("PASS private real advanced E clone mind editor, source choice, native E bind, selected self-hack same actor identity and stable physical body through glitch, own speed only, passive canonical direct editor, actual cursor and wand spell authorization, real selected hidden projectile to passive canonical with physically scoped lease, native reflection selects exact same actor, Home")
 quit(0)
func motion_local(p:Vector2):
 var outer:Vector2=p if not is_instance_valid(host) else host.game_rect().position+p*host.game_rect().size/Vector2(host.game_viewport.size)
 var m:=InputEventMouseMotion.new();m.position=outer;m.global_position=outer;root.push_input(m,true)
func button_local(p:Vector2,pressed:bool):
 var outer:Vector2=p if not is_instance_valid(host) else host.game_rect().position+p*host.game_rect().size/Vector2(host.game_viewport.size)
 var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.position=outer;e.global_position=outer;e.pressed=pressed;root.push_input(e,true)
func click_local(p:Vector2):
 var outer:Vector2=p if not is_instance_valid(host) else host.game_rect().position+p*host.game_rect().size/Vector2(host.game_viewport.size)
 var m:=InputEventMouseMotion.new();m.position=outer;m.global_position=outer;root.push_input(m,true)
 var down:=InputEventMouseButton.new();down.button_index=MOUSE_BUTTON_LEFT;down.position=outer;down.global_position=outer;down.pressed=true;root.push_input(down,true)
 var up:=down.duplicate();up.pressed=false;root.push_input(up,true)
