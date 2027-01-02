extends "res://qa/luna_selected_local_3d.gd"
const Stage=preload("res://world/hybrid_stage.gd")
func tap(k:Key):key(k,true);key(k,false)
func outer(at:Vector3)->Vector2:
 var local:Vector2=w.camera.unproject_position(at)
 return local if not is_instance_valid(host) else host.game_rect().position+local*host.game_rect().size/Vector2(host.game_viewport.size)
func fire_blue(at:Vector3):
 point(at)
 for pressed in [true,false]:
  var event:=InputEventMouseButton.new();event.button_index=MOUSE_BUTTON_LEFT;event.pressed=pressed;event.position=outer(at);event.global_position=event.position
  root.push_input(event,true)
 await frames(hz*2);assert(g.portals.portal_ready(0))
func run():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 out=OS.get_environment("LUNA_SHARED_PROOF");if not out.is_empty():DirAccess.make_dir_recursive_absolute(out)
 if OS.get_environment("LUNA_PROFILE_SHELL")=="1":
  host=Session.instantiate();host.preferences_path="user://portal_luna_%d.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;await frames(hz/2)
  assert(host.set_display_mode("WINDOWED"));w=host.world;await frames(3)
 else:
  w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay
 for body:RigidBody3D in g.foxes.values():body.record.set_parameter("behavior_mode","IDLE");body.record.set_parameter("ai_enabled",false);body.capture()
 var original:CharacterBody3D=w.canonical_luna;var rid0:=original.get_rid()
 await ground(Stage.ground_point(Vector2(620,515)))
 g.select_tool("portal-gun");await frames(3)
 var blue:=Stage.ground_point(Vector2(638,455));blue.y=w.stage.height_at(Vector2(blue.x,blue.z),-4.)
 await fire_blue(blue)
 g.select_tool("wand");await frames(3);await ground(w.lake.gate_point());tap(KEY_E);await frames(hz)
 assert(w.lake.inside and g.portals.pair_mask()==1)
 await ground(Lake.ground_point(Vector2(525,665)))
 if g.camera_runtime.mode!="FOLLOW":
  g.select_tool("camera");await frames(3);tap(KEY_E);await frames(4)
 assert(g.camera_runtime.mode=="FOLLOW")
 g.select_tool("portal-gun");await frames(3)
 var orange:=Lake.ground_point(Vector2(310,585));orange.y=w.stage.height_at(Vector2(orange.x,orange.z),-4.)
 point(orange);await frames(2);assert(g.portal_e_context(g.mouse_pos).get("kind")=="ORANGE")
 tap(KEY_E);await frames(hz*2);assert(g.portals.pair_ready() and g.portals.mouths[1].stage==w.lake.cave)
 g.select_tool("wand");await frames(3)
 var x:=610.
 w.player.position=Lake.ground_point(Vector2(x,Lake.shore_y(x)-35.))+Vector3.UP*.06;w.player.velocity=Vector3.ZERO
 for i in range(hz*12):
  await physics_frame
  if w.lake.clones.size()>=2:break
 assert(w.lake.clones.size()==2)
 var a:CharacterBody3D=w.lake.clones["LUNA_LAKE_COPY"];var b:CharacterBody3D=w.lake.clones["LUNA_LAKE_COPY_2"]
 var rid1:=a.get_rid();var rid2:=b.get_rid()
 await ground(Lake.ground_point(Vector2(525,665)))
 for i in range(hz*16):
  if w.lake.births.is_empty() and a.action!="BIRTH" and b.action!="BIRTH" and a.is_on_floor() and b.is_on_floor():break
  await physics_frame
 assert(w.lake.births.is_empty() and a.action!="BIRTH" and b.action!="BIRTH")
 assert(a.configure_control(false,"NONE") and b.configure_control(false,"NONE"))
 a.global_position=Lake.ground_point(Vector2(440,650))+Vector3.UP*.1;a.velocity=Vector3.ZERO
 b.global_position=Lake.ground_point(Vector2(580,650))+Vector3.UP*.1;b.velocity=Vector3.ZERO
 await ground(Lake.ground_point(Vector2(525,650)))
 var registry:=Registry.new();assert(registry.setup(w));w.lake.control_foundation=registry
 assert(registry.assign_clone(a.entity_id,false,"PLAYER"));registry.selection_enabled=true
 point_actor(a);await frames(1);assert(registry.candidate(g.mouse_pos)==a.entity_id)
 tap(KEY_E);await frames(3);assert(w.player==a and not g.inventory.carried("wand") and g.portals.pair_ready())
 var expected:float=w.lake.item_birth.density()
 var real_heroes:Array=[original]+w.lake.clones.values()
 for hero:CharacterBody3D in real_heroes:
  if hero.position.x>20. and hero.visible:expected+=w.lake._density_cost(w.body_state_for(hero).physical_size)
 for animal:RigidBody3D in g.foxes.values():
  if animal.position.x>20. and not animal.stored and not animal.portal_pending():expected+=w.lake._density_cost(animal.size_current)
 print("actual native density ",w.lake._density()," expected ",expected," heroes ",real_heroes.map(func(h):return [h.name,h.position,h.visible]))
 assert(is_equal_approx(w.lake._density(),expected),"actual selected clone counted once with canonical original")
 # The selected COPY is the actual active caster/traveller. The old
 # canonical body is not substituted or moved by its cross-screen route.
 var old:=original.position
 await ground(orange+Vector3.BACK*.95)
 var before:int=g.portals.traversal_count;var saw:=false
 Input.action_press("walk_forward")
 for i in hz*8:
  await physics_frame
  if g.portals.player_transit.active():saw=true;assert(w.player==a and a.get_rid()==rid1)
  if g.portals.traversal_count>before:break
 Input.action_release("walk_forward");await process_frame
 assert(saw and g.portals.traversal_count==before+1 and w.player==a and a.get_rid()==rid1 and a.region=="MEADOWS" and not w.lake.inside)
 assert(original.get_rid()==rid0 and Vector2(original.position.x-old.x,original.position.z-old.z).length()<.07)
 await shot("01-selected-native-cross-region")
 # Home recovers the original from a different screen without moving
 # either real body or discarding the pair. Old active flight continues.
 var home_before:=original.position
 tap(KEY_HOME);await frames(2)
 assert(w.player==original and w.lake.inside and original.get_rid()==rid0 and original.position.distance_to(home_before)<.06 and g.portals.pair_ready())
 await shot("02-home-original-other-screen")
 # Retain original membership and select the other physically nearby
 # body. Then actually move the passive original through the same mouths.
 b.global_position=Lake.ground_point(Vector2(470,640))+Vector3.UP*.1;b.velocity=Vector3.ZERO
 await ground(Lake.ground_point(Vector2(525,665)));assert(registry.assign_clone(b.entity_id,false,"PLAYER"))
 point_actor(b);await frames(1)
 key(KEY_SHIFT,true,true);key(KEY_E,true,true);key(KEY_E,false,true);key(KEY_SHIFT,false);await frames(3)
 assert(w.player==b and registry.original_source=="PLAYER" and b.get_rid()==rid2)
 original.global_position=orange+Vector3.BACK*.95+Vector3.UP*.1;original.velocity=Vector3.ZERO
 await ground(Lake.ground_point(Vector2(690,665)))
 assert(original.is_on_floor() and b.is_on_floor())
 before=g.portals.traversal_count
 Input.action_press("walk_forward")
 for i in hz*3:
  await physics_frame
  if g.portals.other_routes.has(original.get_instance_id()):break
 Input.action_release("walk_forward")
 assert(g.portals.other_routes.has(original.get_instance_id()) and w.canonical_luna_state.passive_portal_in_transit and original.collision_layer==0 and not original.visible and w.player==b and w.lake.inside)
 await shot("03-passive-original-actual-route")
 for i in hz*7:
  await physics_frame
  if not w.canonical_luna_state.passive_portal_in_transit:break
 assert(not w.canonical_luna_state.passive_portal_in_transit and original.visible and original.get_rid()==rid0 and original.position.x<20. and w.player==b and w.lake.inside and g.portals.traversal_count>=before+1)
 await shot("04-passive-original-native-exit")
 tap(KEY_HOME);await frames(2)
 assert(w.player==original and not w.lake.inside and original.get_rid()==rid0 and a.get_rid()==rid1 and b.get_rid()==rid2 and g.portals.pair_ready())
 print("PASS private actual selected clone cross-screen portal, passive canonical original native route and cross-region Home, persistent actual pair and all body RIDs ",hz," shell ",is_instance_valid(host))
 quit()
