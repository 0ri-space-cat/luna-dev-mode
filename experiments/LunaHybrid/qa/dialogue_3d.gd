extends SceneTree
const Meadow=preload("res://meadow.tscn")
const Session=preload("res://shell/session_3d.tscn")
const Runtime=preload("res://mechanics/dialogue_runtime_3d.gd")
const View=preload("res://ui/meadows_slice/meadow_dialogue_3d.gd")
const SAMPLE=[
 {"speaker":"LUNA","emotion":"smile","text":"Какой чудесный день! Пожалуй, пора прогуляться по лугам."},
 {"speaker":"LUNA","emotion":"delighted","text":"Ура! Кажется, сегодня нас ждёт целая куча приключений!"},
 {"speaker":"LUNA","emotion":"sad","text":"Ох... Как жаль. Надеюсь, завтра всё будет по-другому."},
 {"speaker":"LUNA","emotion":"shock","text":"А-А-А! Что это только что было?!"},
 {"speaker":"LUNA","emotion":"surprised","text":"Хм? А это что такое? Я раньше такого не видела."},
 {"speaker":"LUNA","emotion":"angry","text":"Эй! Так нельзя. Ну вот, теперь я действительно разозлилась."}
]
var w:Node
var host:Node
var g:Node
var session:Node
var hz:=60
var proof:=""
var end_log:Array=[]
func _initialize():call_deferred("_test")
func tick(n:int):
 for i in n:await process_frame
func frames(n:int):
 for i in n:await physics_frame
 await process_frame
func tap(k:Key):
 for down in [true,false]:
  var e:=InputEventKey.new();e.keycode=k;e.physical_keycode=k;e.pressed=down;root.push_input(e,true)
func click(at:Vector2):
 var p:=at
 if is_instance_valid(host):p=host.game_rect().position+at*host.game_rect().size/Vector2(host.game_viewport.size)
 for down in [true,false]:
  var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.position=p;e.pressed=down;root.push_input(e,true)
func shot(name:String):
 if proof.is_empty() or DisplayServer.get_name()=="headless":return
 await process_frame;await RenderingServer.frame_post_draw;DirAccess.make_dir_recursive_absolute(proof)
 assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
 proof=OS.get_environment("LUNA_DIALOGUE_PROOF")
 if OS.get_environment("LUNA_PROFILE_SHELL")=="1":
  host=Session.instantiate();host.preferences_path="user://luna_qa_dialogue_%d.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;w=host.world
 else:
  w=Meadow.instantiate();root.add_child(w);current_scene=w
 await frames(hz);g=w.gameplay;session=g.dialogue
 session.ended.connect(func(id,completed):end_log.append([id,completed]))
 assert(Runtime.valid_lines(SAMPLE))
 assert(not Runtime.valid_lines([{"speaker":"LUNA","emotion":"mystery","text":"?"}]))
 assert(not Runtime.valid_lines([{"speaker":"ORI","emotion":"smile","text":"?"}]))
 assert(View.palette_for("LUNA")!=View.palette_for("ORI") and View.palette_for("ORI")!=View.palette_for("YUKI"))
 assert(session.view.portrait_style==View.PortraitStyle.WAIST)
 assert(session.register_lines("qa_luna",SAMPLE));assert(session.begin("qa_luna") and g.modal() and paused and not g.hud.hud.visible)
 assert(not session.begin("qa_luna"))
 var initial:Vector3=w.player.global_position;var mana:float=g.mana;var active_tool:String=g.active_tool
 # Native keyboard and off-panel pointer inputs cannot jump/cast/pause.
 tap(KEY_W);tap(KEY_TAB);click(Vector2(640,120));await tick(3)
 assert(session.line_index==0 and w.player.global_position==initial and g.mana==mana and g.active_tool==active_tool and not g.hud.hud.wheel_open)
 for i in SAMPLE.size():
  if not session.view.complete():tap(KEY_E);await tick(2)
  assert(session.view.complete() and session.line_index==i and session.view.portraits[0].visible and not session.view.portraits[1].visible)
  assert(session.view.words.text==SAMPLE[i].text and session.view.portraits[0].texture==View.waist_expression("LUNA",SAMPLE[i].emotion))
  var portrait:Texture2D=session.view.portraits[0].texture
  assert(portrait.resource_path==View.WAIST_DIR+View.WAIST_FILES[SAMPLE[i].emotion] and portrait.get_size()==Vector2(408,668))
  assert(portrait!=View.expression("LUNA",SAMPLE[i].emotion) and session.view.portraits[0].z_index<0)
  # Native art and panel shots, not fabricated HUD replay.
  await shot("waist-%02d-%s"%[i+1,SAMPLE[i].emotion])
  if i%2==0:click(session.view.panel.get_center())
  else:tap(KEY_ENTER)
  await tick(2)
 assert(not session.active() and not paused and g.hud.hud.visible and not g.modal() and end_log==[["qa_luna",true]])
 assert(session.begin("qa_luna"));tap(KEY_ESCAPE);await tick(2)
 assert(end_log.back()==["qa_luna",false] and not session.active() and not paused and not g.hud.pause_menu.visible)
 # Future dialogue supports actual already-authored art but does not instantiate
 # another person. This tests schema/theme independently without showing one.
 assert(Runtime.valid_lines([{"speaker":"ORI","emotion":"smile","text":"?"}],"LUNA","ORI"))
 # Head-only fallback is an internal presentation variant, not user UI.
 session.view.set_portrait_style(View.PortraitStyle.HEAD);assert(session.begin("qa_luna"))
 for i in SAMPLE.size():
  session.view.reveal_all();await tick(3)
  assert(session.view.portraits[0].texture==View.expression("LUNA",SAMPLE[i].emotion) and session.view.portraits[0].z_index>0)
  await shot("head-%02d-%s"%[i+1,SAMPLE[i].emotion])
  tap(KEY_ENTER);await tick(2)
 assert(not session.active() and not paused)
 session.view.set_portrait_style(View.PortraitStyle.WAIST)
 # Actual physical self-hack editor through E. The original source chrome
 # remains unchanged and is captured for a genuine side-by-side comparison.
 for b in g.foxes.values():b.capture()
 g.select_tool("wand");await frames(3)
 w.player.position=preload("res://world/hybrid_stage.gd").ground_point(Vector2(810.,455.))+Vector3.UP*.1
 w.player.velocity=Vector3.ZERO;await frames(hz/2)
 g.mouse_pos=Vector2(1100,550);w.girl.rotation.y=PI*.5
 var held:=InputEventKey.new();held.keycode=KEY_E;held.physical_keycode=KEY_E;held.pressed=true;root.push_input(held,true);await frames(ceili(hz*6.2))
 assert(g.hud.editor.visible and g.hud.editor.id=="LUNA")
 held.pressed=false;root.push_input(held,true);await tick(3);await shot("original-real-luna-hack")
 g.hud.close_hack();await frames(3)
 await frames(hz/2)
 var jump_start:Vector3=w.player.global_position
 tap(KEY_SPACE);await frames(hz/4);assert(w.player.global_position.y>jump_start.y+.05)
 print("PASS native dialogue six expressions, pause ownership, inputs, progression, cancellation, palette and world continuation ",hz);quit()
