extends SceneTree
const Meadow=preload("res://meadow.tscn")
const Stage=preload("res://world/hybrid_stage.gd")
var w:Node;var g:Node;var hz:=30;var proof:=""
func _initialize():call_deferred("run")
func frames(n:int):
 for i in n:await physics_frame
 await process_frame
func key(k:Key,down:bool):
 var e:=InputEventKey.new();e.physical_keycode=k;e.keycode=k;e.pressed=down;root.push_input(e,true)
func mouse(p:Vector2):
 var e:=InputEventMouseMotion.new();e.position=p;root.push_input(e,true)
func click(p:Vector2,down:bool):
 var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.position=p;e.pressed=down;e.shift_pressed=true;root.push_input(e,true)
func shot(name:String):
 if proof.is_empty() or DisplayServer.get_name()=="headless":return
 await process_frame;await RenderingServer.frame_post_draw;DirAccess.make_dir_recursive_absolute(proof)
 assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func run():
 hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_FLORA_PROOF")
 w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay
 var b:RigidBody3D
 for body:RigidBody3D in g.foxes.values():
  if body.species=="fox":b=body
  else:body.capture()
 w.player.global_position=Stage.ground_point(Vector2(650,420))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
 b.global_position=w.player.global_position+Vector3.RIGHT*1.35;b.linear_velocity=Vector3.ZERO;b.apply_changes({"ai_enabled":false})
 await frames(ceili(hz*.65))
 assert(b.grounded)
 # Dedicated contact fixture; seven_element_catalog_3d separately proves real physical unlock.
 g.select_tool("wand");g.wands.magic.set_enabled(g.wands.magic.retained,0,false);g.wands.magic.set_enabled(g.wands.magic.retained,15,true);g.select_spell(15);assert(g.spell==15);g.cooldowns.clear();g.mana=100.
 var p:Vector2=w.camera.unproject_position(b.global_position+Vector3.UP*.35)
 assert(not g.hud.is_pointer_over_ui(p));mouse(p);key(KEY_SHIFT,true);await frames(ceili(hz*.22))
 var hp:int=b.hp;var releases:int=g.releases
 click(p,true);click(p,false);key(KEY_SHIFT,false)
 await frames(ceili(hz*.25))
 assert(g.releases==releases+1 and g.mana<100.)
 for i in hz:
  if b.has_meta("flora_rooted"):break
  await physics_frame
 assert(b.has_meta("flora_rooted"),str([g.flora_spell.last_contact,b.global_position,g.tool_aim,g.wand_axis(g.tool_aim)]))
 assert(b.hp==hp and not b.freeze and not b.in_stasis())
 await frames(ceili(hz*.55));await shot("01-short-vines-wrap")
 var orig:Vector3=b.global_position;b.apply_changes({"ai_enabled":true,"behavior_mode":"CHASE"})
 await frames(hz);assert(b.global_position.distance_to(orig)<.25 and b.hp==hp and b.get_parameter("ai_enabled"))
 await frames(hz*3)
 assert(not b.has_meta("flora_rooted") and not g.flora_spell.has_leases())
 # Fresh actual held cast, physically clipped at the selected fauna.
 b.apply_changes({"ai_enabled":false});b.global_position=w.player.global_position+Vector3.RIGHT*1.65;b.linear_velocity=Vector3.ZERO
 await frames(ceili(hz*.3));g.mana=100.;g.cooldowns.clear()
 p=w.camera.unproject_position(b.global_position+Vector3.UP*.35);mouse(p);key(KEY_SHIFT,true);await frames(ceili(hz*.20));click(p,true)
 await frames(ceili(hz*.75))
 assert(g.cast_channel and g.flora_spell.stream_visible and b.has_meta("flora_rooted") and g.flora_spell.stream.mesh.get_aabb().size.length()>.30)
 await shot("02-held-growing-vines");await frames(ceili(hz*.22));await shot("03-held-next-phase")
 click(p,false);key(KEY_SHIFT,false);await frames(2)
 assert(not g.cast_channel and not g.flora_spell.stream_visible and b.has_meta("flora_rooted"))
 assert(g.alchemy._apply(b,[{"id":"CLEAR"}],b.global_position,Vector3.RIGHT));await frames(2)
 assert(not b.has_meta("flora_rooted") and not g.flora_spell.active() and b.hp==hp)
 # Actual contact from a new seed, then independent body captivity invalidates it.
 g.mana=100.;g.cooldowns.clear();mouse(p);key(KEY_SHIFT,true);await frames(ceili(hz*.20));click(p,true);click(p,false);key(KEY_SHIFT,false)
 await frames(ceili(hz*.6));assert(b.has_meta("flora_rooted"))
 b.capture();await frames(2)
 assert(not b.has_meta("flora_rooted") and not g.flora_spell.active())
 print("PASS actual F5 botanical short/held, physical contact, movement restraint, no damage, expiry, clear and capture ",hz)
 quit()
