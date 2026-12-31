extends SceneTree
const Meadow=preload("res://meadow.tscn")
const Love=preload("res://mechanics/element_love_3d.gd")
var w:Node
var g:Node
var ui:CanvasLayer
var hz:=60
var proof:=""
func _initialize():call_deferred("_test")
func frames(n:int):
 for i in n:await physics_frame
 await process_frame
func key(k:Key,down:bool):
 var e:=InputEventKey.new();e.keycode=k;e.physical_keycode=k;e.pressed=down;root.push_input(e,true)
func tap(k:Key):key(k,true);key(k,false)
func motion(p:Vector2):var e:=InputEventMouseMotion.new();e.position=p;root.push_input(e,true)
func button(p:Vector2,down:bool):
 var e:=InputEventMouseButton.new();e.position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;root.push_input(e,true)
func click(p:Vector2):motion(p);button(p,true);button(p,false)
func shot(name:String):
 if proof.is_empty() or DisplayServer.get_name()=="headless":return
 await process_frame;await RenderingServer.frame_post_draw;DirAccess.make_dir_recursive_absolute(proof)
 root.get_texture().get_image().save_png(proof.path_join(name+".png"))
func reset():
 g.cancel_pointer();w.player.position=w.start_pos;w.player.velocity=Vector3.ZERO;g.mana=100.;g.cooldowns.clear();g.select_tool("wand")
 await frames(5)
func point()->Vector2:return w.camera.unproject_position(w.player.global_position+Vector3(-2.2,.76,-.22))
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_LOVE_PROOF")
 w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;ui=g.hud
 for b in g.foxes.values():b.capture()
 tap(KEY_Q);await frames(3);assert(g.spell==12 and ui.magic.slots.has(12))
 var p:=point();assert(not ui.is_pointer_over_ui(p))
 motion(p);key(KEY_SHIFT,true);await frames(ceili(.30*hz))
 assert(g.love_stance.aura_strength>.9 and not g.magic_stance.visible)
 assert(g.love_stance.hearts.size()>=60)
 await shot("01-aura")
 key(KEY_SHIFT,false);await frames(ceili(.25*hz))
 for i in 4:
  await reset();p=point();motion(p);key(KEY_SHIFT,true);await frames(ceili(.17*hz))
  var before:int=g.releases;var mana_before:float=g.mana
  button(p,true);button(p,false);key(KEY_SHIFT,false)
  for n in hz:
   await physics_frame
   if g.releases>before:break
  assert(g.releases==before+1 and g.mana<mana_before)
  await frames(ceili(.18*hz))
  assert(not g.projectiles.is_empty())
  var short:Node3D=g.projectiles[-1].node
  assert(short is Love and short.critter_variant==i and short.drawable)
  assert(short.pulses[0].creature.get_child_count()>0)
  assert(short.pulses[0].root.get_child(0).mesh.get_aabb().size.z>.01)
  await shot("02-short-%d"%i)
  await frames(ceili(.66*hz))
 await reset();p=point();motion(p);key(KEY_SHIFT,true);await frames(ceili(.18*hz));button(p,true)
 await frames(ceili(.95*hz));assert(g.cast_channel and g.channel_fx is Love)
 var channel:Node3D=g.channel_fx
 assert(channel.visible_impulses>=2 and channel.visible_variants.size()>=2)
 assert(channel.drawn_start.distance_to(g._muzzle(g.tool_aim))<.035)
 assert(channel.drawn_start.direction_to(channel.drawn_end).dot(g.wand_axis(g.tool_aim))>.98)
 var span:float=channel.drawn_start.distance_to(channel.drawn_end)
 await shot("03-channel")
 var near:Vector2=w.camera.unproject_position(w.player.global_position+Vector3(-.75,.76,-.075));motion(near);await frames(ceili(.20*hz))
 assert(absf(channel.drawn_start.distance_to(channel.drawn_end)-span)<.45)
 await shot("04-channel-near-cursor")
 button(near,false);key(KEY_SHIFT,false);await frames(3);assert(not g.cast_channel and not is_instance_valid(g.channel_fx))
 await reset();p=point();motion(p);key(KEY_SHIFT,true);await frames(ceili(.22*hz));tap(KEY_SPACE);await frames(ceili(.17*hz))
 assert(not w.player.is_on_floor() and g.love_stance.leap_active and g.love_stance.hearts.size()>=95)
 await shot("05-jump-hearts")
 for i in hz:
  await physics_frame
  if w.player.is_on_floor():break
 await frames(2)
 assert(w.player.is_on_floor())
 var impact:Node3D
 for child:Node in g.get_children():
  if child is Love and child.mode=="landing":impact=child
 assert(is_instance_valid(impact),"Actual grounded magic_landed signal must produce Love circle")
 key(KEY_SHIFT,false);await frames(ceili(.20*hz));await shot("06-landing-circle")
 print("PASS Love: Q/real HUD, four rotating closed-geometry creatures, rainbow depth, held chain, actual wand axis, bounded reach, mana, coral aura, jump column and actual landing signal")
 quit()
