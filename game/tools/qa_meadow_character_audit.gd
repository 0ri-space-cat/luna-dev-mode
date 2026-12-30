extends "res://tests/test_meadows_luna_air_cast.gd"
## Real F6 scene, native cels through real motion/input. Keep the fixture isolated.
const Registry=preload("res://scripts/meadows/meadow_named_heroes.gd")
const Controls=preload("res://ui/meadows_slice/meadow_controls.gd")
var dest:String
var captured:Dictionary={}
func proof(name:String):
 await process_frame
 await RenderingServer.frame_post_draw
 var image:=root.get_texture().get_image()
 assert(image!=null and not image.is_empty())
 assert(image.save_png(dest.path_join(name+".png"))==OK)
 captured[name]=true
 print("CAPTURE ",name," ",image.get_size())
# Viewport push_input routes discrete actions but does not update the global
# physical key state used by WASD. Feed Godot's normal Input parser for holds.
func held(code:Key,down:bool):
 var e:=InputEventKey.new()
 e.keycode=code;e.physical_keycode=code;e.pressed=down
 Input.parse_input_event(e)
 Input.flush_buffered_events()
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz
 root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
 dest=OS.get_environment("LUNA_CHARACTER_PROOF")
 assert(not dest.is_empty())
 DirAccess.make_dir_recursive_absolute(dest)
 host=Session.instantiate()
 host.profile_path="user://native_character_audit_%d.json"%OS.get_process_id()
 host.display_path=host.profile_path+".cfg"
 root.add_child(host);current_scene=host
 await frames(.3)
 w=host.world
 w.cam.position_smoothing_enabled=false
 assert(w._fox.set_parameter("behavior_mode","IDLE") and w._fox.set_parameter("ai_enabled",false))
 place(w._fox,Vector2(855,585))
 var base:=Vector2(590,493)
 place(w.actor,base)
 assert(w.hud.activate_tool("wand"))
 await frames(.12)
 await proof("luna-idle")
 # Use ordinary movement keys, including all eight directions. Capture while
 # input is down instead of the release/idle pose.
 var directions:Array=[[KEY_D],[KEY_D,KEY_S],[KEY_S],[KEY_A,KEY_S],[KEY_A],[KEY_A,KEY_W],[KEY_W],[KEY_D,KEY_W]]
 for i in 8:
  place(w.actor,base)
  await frames(.1)
  var before:Vector2=w.actor.position
  for code:Key in directions[i]:held(code,true)
  await frames(.31)
  assert(w.actor.position.distance_to(before)>4. and w.moon.visual_state=="walk",str([i,w.actor.position,w.moon.visual_state]))
  await proof("walk-%d"%i)
  for code:Key in directions[i]:held(code,false)
 await frames(.12)
 tap(Controls.RUN)
 place(w.actor,base)
 await frames(.1)
 held(KEY_D,true);await frames(.3)
 assert(w.moon.visual_state=="run")
 await proof("run-east")
 held(KEY_D,false);tap(Controls.RUN)
 place(w.actor,base);await frames(.1)
 tap(KEY_SPACE);await frames(.16)
 assert(w.actor.motion.quick_jump and w.moon.visual_state=="jump")
 await proof("jump")
 await frames(.55)
 # All independent, real NPC bodies (not mirrored Luna or fox instances).
 place(w.actor,Vector2(590,465));await frames(.12)
 assert(w.spawn_named_hero_trial()==7)
 await frames(.35)
 await proof("heroes-natural")
 # Deliberately align same physical floor line and south-facing cels for
 # size and facial-proportion comparison. No scale overrides.
 var names:Array=Registry.NAMES.keys()
 for i in names.size():
  var b:Node=w.entities.get_entity(Registry.base_id(names[i]))
  var p:=Vector2(370+(i%4)*145,380+floori(i/4.)*210)
  place(b,p)
  b.walk_remaining=4.
  b.walk_heading=Vector2.ZERO
  var v:Node=b.get_meta(&"named_hero_visual")
  v.step(Vector2.ZERO,Vector2.DOWN,true,0.,b.get_parameter("size"),1.)
 place(w.actor,Vector2(805,590))
 await frames(.14)
 await proof("heroes-lineup")
 # Real ordinary talk key and authored dialogue data from the same existing
 # test bank. UI color and portrait are observed, not mocks.
 var yuki:Node=w.entities.get_entity(Registry.base_id("yuki"))
 place(w.actor,Vector2(550,490));place(yuki,Vector2(610,490))
 yuki.walk_heading=Vector2.ZERO;yuki.walk_remaining=5.
 await frames(.1)
 var rows:Array=[]
 for k:String in ["YUKI","LUNA","ONI","ORI","TOFFI","LEIA","MIA"]:
  var tone:String="stern" if k in ["YUKI","MIA"] else "thoughtful" if k in ["LUNA","ONI"] else "concerned"
  rows.append({"speaker":k,"emotion":tone,"text":"Проверим, как всё это выглядит. Теперь можно продолжать."})
 assert(w.dialogue.register_lines(yuki.entity_id,rows))
 var point:Vector2=w._hack_pick_rect(yuki).get_center()
 aim(point);await frames(.06);tap(KEY_E);await frames(.18)
 assert(w.dialogue.active(),str([point,w.dialogue.candidate(point)]))
 for i in rows.size():
  if not w.dialogue.complete_text():tap(KEY_E)
  await frames(.06)
  assert(w.dialogue.line_index==i)
  await proof("dialogue-"+rows[i].speaker.to_lower())
  tap(KEY_E);await frames(.06)
 assert(not w.dialogue.active())
 print("NATIVE CHARACTER AUDIT CAPTURE ",captured.size()," ",root.size)
 quit()
