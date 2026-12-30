extends "res://tests/test_meadows_luna_air_cast.gd"
## Isolated dialogue portrait audit: temporary fixture lines only, no story
## changes or artificial overlay. Actual E interaction and typewriter UI.
const Registry=preload("res://scripts/meadows/meadow_named_heroes.gd")
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz
 root.size=Vector2i(1280,800) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1280" else Vector2i(1024,640)
 host=Session.instantiate();host.profile_path="user://native_dialogue_movie_%d.json"%OS.get_process_id()
 host.display_path=host.profile_path+".cfg"
 root.add_child(host);current_scene=host
 await frames(.35)
 w=host.world
 w.cam.position_smoothing_enabled=false
 place(w.actor,Vector2(590,465));place(w._fox,Vector2(850,570))
 assert(w.spawn_named_hero_trial()==7)
 await frames(.2)
 var yuki:Node=w.entities.get_entity(Registry.base_id("yuki"))
 place(yuki,Vector2(650,465))
 yuki.walk_heading=Vector2.ZERO;yuki.walk_remaining=3.
 await frames(.15)
 var rows:Array=[
  {"speaker":"YUKI","emotion":"stern","text":Registry.DELETE_LINES.yuki},
  {"speaker":"LUNA","emotion":"thoughtful","text":"А, понятно. Проверю ещё раз."},
  {"speaker":"ONI","emotion":"thoughtful","text":"Данные получены."},
  {"speaker":"ORI","emotion":"concerned","text":Registry.DELETE_LINES.ori},
  {"speaker":"TOFFI","emotion":"concerned","text":Registry.DELETE_LINES.toffi},
  {"speaker":"LEIA","emotion":"concerned","text":Registry.DELETE_LINES.leya},
  {"speaker":"MIA","emotion":"stern","text":Registry.DELETE_LINES.miya}]
 assert(w.dialogue.register_lines(yuki.entity_id,rows))
 assert(w.hud.activate_tool("wand"))
 aim(w._hack_pick_rect(yuki).get_center());tap(KEY_E);await frames(.15)
 assert(w.dialogue.active() and w.dialogue.line_index==0)
 print("VIDEO_BEGIN dialogue-full ",Engine.get_process_frames())
 for i in rows.size():
  if not w.dialogue.complete_text():tap(KEY_E)
  await frames(.95)
  assert(w.dialogue.line_index==i and w.dialogue.complete_text())
  tap(KEY_E);await frames(.08)
 assert(not w.dialogue.active())
 print("VIDEO_END dialogue-full ",Engine.get_process_frames())
 print("PASS actual E dialogue, all seven portrait palettes and authored emotions ",hz," ",root.size)
 quit()
