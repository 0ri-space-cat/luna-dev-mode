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
 var fox:RigidBody3D
 for b in g.foxes.values():
  if b.species=="fox":fox=b
  b.capture()
 tap(KEY_Q);await frames(3);assert(g.spell==12 and ui.magic.slots.has(12))
 var p:=point();assert(not ui.is_pointer_over_ui(p))
 motion(p);key(KEY_SHIFT,true);await frames(ceili(.30*hz))
 assert(g.love_stance.aura_strength>.9 and not g.magic_stance.visible)
 assert(g.love_stance.hearts.size()>=60)
 await shot("01-aura")
 key(KEY_SHIFT,false);await frames(ceili(.25*hz))
 for i in 3:
  await reset();p=point();motion(p);key(KEY_SHIFT,true);await frames(ceili(.17*hz))
  var before:int=g.releases;var mana_before:float=g.mana
  button(p,true);button(p,false);key(KEY_SHIFT,false)
  for n in hz:
   await physics_frame
   if g.releases>before:break
  assert(g.releases==before+1 and g.mana<mana_before)
  if i==0:
   await frames(2);await shot("02-puff")
  await frames(ceili(.28*hz))
  assert(not g.projectiles.is_empty())
  var short:Node3D=g.projectiles[-1].node
  assert(short is Love and short.critter_variant==i and short.drawable)
  assert(short.pulses[0].creature.get_child_count()>0)
  assert(short.pulses[0].creature.get_child(0).mesh.get_aabb().size.z>.01 and short.pulses[0].arch==null)
  assert(short.short_travel_age<.65 and short.short_travel<1.35,str([i,short.short_travel_age,short.short_travel]))
  await shot("02-short-%d"%i)
  var start:Vector3=short.global_position
  var t:float=short.short_travel_age
  await frames(ceili(.50*hz))
  assert(is_instance_valid(short) and short.mode=="projectile")
  assert(absf(short.short_travel_age-t-.50)<.10)
  assert(Vector2(short.global_position.x-start.x,short.global_position.z-start.z).length()>.9 and Vector2(short.global_position.x-start.x,short.global_position.z-start.z).length()<1.25)
  await shot("02-hop-repeat-%d"%i)
  for n in ceili(2.2*hz):
   await physics_frame
   if not is_instance_valid(short) or short.mode=="vanish":break
  assert(is_instance_valid(short) and short.mode=="vanish" and not g.projectiles.any(func(v):return v.node==short),str(["A real hit/expiry owns a visible demise node",is_instance_valid(short),short.mode if is_instance_valid(short) else "freed",g.projectiles]))
  await frames(ceili(.10*hz))
  assert(is_instance_valid(short) and short.pulses[0].puff.visible)
  if i==0:await shot("02-comic-vanish")
  await frames(ceili(.52*hz));assert(not is_instance_valid(short))
 await reset();p=point();motion(p);key(KEY_SHIFT,true);await frames(ceili(.18*hz));button(p,true)
 await frames(ceili(.36*hz));assert(g.cast_channel and g.channel_fx is Love)
 var channel:Node3D=g.channel_fx
 assert(channel.visible_impulses==1 and channel.visible_variants.is_empty() and channel.pulses.is_empty())
 var ribbon:MeshInstance3D=channel.ribbon
 assert(is_instance_valid(ribbon) and ribbon.mesh!=null and ribbon.front<ribbon.allowed_span and ribbon.tail<.02 and ribbon.section_count>1)
 assert(ribbon.centerline[0].distance_to(g._muzzle(g.tool_aim))<.055)
 await shot("03-ribbon-born-at-wand")
 var early:float=ribbon.front
 await frames(ceili(.55*hz))
 assert(ribbon.front>early+.5 and ribbon.tail>0. and ribbon.centerline[0].distance_to(g._muzzle(g.tool_aim))>.06)
 assert(ribbon.mesh.get_aabb().size.y>.15 and ribbon.mesh.get_aabb().size.z>.01)
 assert(channel.drawn_start.distance_to(g._muzzle(g.tool_aim))<.035)
 assert(channel.drawn_start.direction_to(channel.drawn_end).dot(g.wand_axis(g.tool_aim))>.98)
 var span:float=channel.drawn_start.distance_to(channel.drawn_end)
 await shot("03-channel")
 var old_tail:float=ribbon.tail
 await frames(ceili(.16*hz));assert(ribbon.tail>old_tail);await shot("03-channel-next")
 var near:Vector2=w.camera.unproject_position(w.player.global_position+Vector3(-.75,.76,-.075));motion(near);await frames(ceili(.20*hz))
 assert(absf(channel.drawn_start.distance_to(channel.drawn_end)-span)<.45)
 await shot("04-channel-near-cursor")
 button(near,false);key(KEY_SHIFT,false);await frames(3);assert(not g.cast_channel and not is_instance_valid(g.channel_fx))
 assert(is_instance_valid(channel) and channel.ribbon.draining)
 await frames(ceili(2.0*hz));assert(not is_instance_valid(channel))
 # Love retains actual swept collision but never invents damage/status.
 await reset();assert(fox.release_at(w.player.global_position+Vector3(-1.72,0.,-.20)))
 fox.record.set_parameter("behavior_mode","IDLE");fox.record.set_parameter("ai_enabled",false)
 await frames(ceili(.26*hz));var target:Vector2=w.camera.unproject_position(fox.global_position+Vector3.UP*.38)
 var hp:int=fox.hp;var m:float=fox.mass
 motion(target);key(KEY_SHIFT,true);await frames(ceili(.17*hz));button(target,true);button(target,false);key(KEY_SHIFT,false)
 for i in hz:
  await physics_frame
  if g.last_spell_contact==fox.entity_id:break
 assert(g.last_spell_contact==fox.entity_id and hp==fox.hp and m==fox.mass and fox.burned==0. and fox.frozen==0.)
 await frames(ceili(.25*hz))
 assert(is_instance_valid(fox.joy_fx) and fox.joy_fx.hearts.size()>=2 and fox.model.joy_face.visible and not fox.model.face_bank.visible)
 await frames(ceili(1.55*hz))
 assert(not is_instance_valid(fox.joy_fx) and fox.model.face_bank.visible and is_equal_approx(fox.model.position.y,.021))
 for body in g.foxes.values():
  if body.species=="fox":continue
  await frames(2)
  assert(body.release_at(w.player.global_position+Vector3(-.72,0.,-.75)),str([body.species,body.stored]))
  body.spell_contact(12,Vector3.RIGHT)
  await frames(ceili(.25*hz))
  assert(is_instance_valid(body.joy_fx) and body.joy_fx.hearts.size()>=2)
  body.capture()
  assert(not is_instance_valid(body.joy_fx))
 fox.capture()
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
 print("PASS Love: Q/real HUD, three half-second hopping creatures, actual comic birth/death, single continuously growing/tapering ribbon, actual wand axis, bounded reach, mana, coral aura, jump column and actual landing signal")
 quit()
