extends "res://tests/test_meadows_oni_profile_release.gd"
## Isolated avatar-selector QA in the real F6 session. Nothing in ordinary
## game saves or unlock policy is changed; Chibi remains an NPC.
func held(code:Key,down:bool):
 var e:=InputEventKey.new()
 e.keycode=code;e.physical_keycode=code;e.pressed=down
 Input.parse_input_event(e);Input.flush_buffered_events()
func mark(label:String,start:bool):
 print("VIDEO_",("BEGIN" if start else "END")," avatar-",label," ",Engine.get_process_frames())
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz
 root.size=Vector2i(1280,800) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1280" else Vector2i(1024,640)
 host=Session.instantiate()
 host.profile_path="user://native_avatar_movie_%d.json"%OS.get_process_id()
 host.display_path=host.profile_path+".cfg"
 root.add_child(host);current_scene=host
 await ticks(12)
 w=host.world
 w.cam.position_smoothing_enabled=false
 assert(w._fox.set_parameter("behavior_mode","IDLE") and w._fox.set_parameter("ai_enabled",false))
 assert(w.PlayerProfile.available(false)==["LUNA"] and not w.restore_player_profile_key("LUNA_CHIBI"))
 w.qa_profile_enabled=true
 var names:Array=["ORI","TOFFI","LEIA","MIA","YUKI","ONI"]
 var identity:Node=w.actor
 var count:int=w.entities.count_live()
 var items:Array=w.backpack.items.duplicate()
 for name:String in names:
  assert(w.hud.activate_tool("wand"))
  await align_portrait()
  choose(name)
  assert(w.active_character_key()==name and w.actor==identity and w.entities.count_live()==count and w.backpack.items==items)
  assert(not w._casting_allowed())
  w.utility_artifacts.return_camera()
  assert(place(Vector2(590,493)))
  await ticks(5)
  assert(w.hud.activate_tool("remote"))
  await ticks(3)
  assert(w.moon.has_hand_grip() and w._equipped_art.visible)
  var start:Vector2=w.actor.position
  mark(name.to_lower(),true)
  await ticks(5)
  held(KEY_D,true);await ticks(ceili(.43*hz))
  assert(w.actor.position.distance_to(start)>6. and w.moon.visual_state=="walk" and art().contains("/hold/"),str([name,art(),w.moon.visual_state]))
  tap(KEY_Z);await ticks(ceili(.33*hz))
  assert(w.moon.visual_state=="run" and art().contains("-run-"),str([name,art(),w.moon.visual_state]))
  tap(KEY_SPACE);await ticks(ceili(.16*hz))
  assert(w.actor.motion.quick_jump and art().ends_with("-air.webp"),str([name,art()]))
  await ticks(ceili(.5*hz));held(KEY_D,false);tap(KEY_Z)
  await ticks(ceili(.3*hz))
  assert(w.actor.motion.grounded)
  mark(name.to_lower(),false)
 # Restore in the same actual editor; even isolated QA cannot choose Chibi.
 assert(w.hud.activate_tool("wand"))
 await align_portrait()
 choose("LUNA")
 assert(w.actor==identity and w.active_character_key()=="LUNA" and w.backpack.items==items)
 print("PASS six avatar presentations through actual portrait editor, physical WASD, sprint, air, identity and tool inventory unchanged ",hz," ",root.size)
 quit()
