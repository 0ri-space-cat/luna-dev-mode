extends "res://tests/test_meadows_luna_air_cast.gd"
## Continuous native playthrough of the current production scene. Real input
## goes through Godot; camera/fixture resets only between marked video cuts.
const Registry=preload("res://scripts/meadows/meadow_named_heroes.gd")
const Controls=preload("res://ui/meadows_slice/meadow_controls.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
var notes:Array=[]
var video_frame:=0
func marker(label:String,open:bool):
 print("VIDEO_",("BEGIN" if open else "END")," ",label," ",Engine.get_process_frames())
func held(code:Key,down:bool):
 var e:=InputEventKey.new()
 e.keycode=code;e.physical_keycode=code;e.pressed=down
 Input.parse_input_event(e);Input.flush_buffered_events()
func walk(keys:Array,t:float):
 for code:Key in keys:held(code,true)
 await frames(t)
 for code:Key in keys:held(code,false)
 await frames(.12)
func actual_screen(point:Vector2)->Vector2:
 return w.get_viewport().get_canvas_transform()*point
func pointer(point:Vector2,button:=MOUSE_BUTTON_LEFT,double:=false):
 aim(point)
 for down in [true,false]:
  var e:=InputEventMouseButton.new()
  e.button_index=button;e.position=point;e.pressed=down;e.double_click=double and down
  root.push_input(e,true)
func reset_pair(a:Vector2,b:Vector2):
 place(w.actor,a);place(w._fox,b)
 await frames(.25)
func wait_cast_finished():
 for j in hz*4:
  if w.fire.clock<0. and not w.fire.channel_active() and not is_instance_valid(w.fire.shot):break
  await physics_frame
 await process_frame
func spell(slot:int,long:bool,air:=false,closed:=false):
 await wait_cast_finished()
 tap(KEY_1+slot)
 assert(w.magic.selected==slot,str([slot,w.magic.selected]))
 assert(w.hud.activate_tool("wand"))
 var p:=actual_screen(w.actor.position+Vector2(235,-82))
 if air:p=actual_screen(w.actor.position+Vector2(200,45))
 aim(p)
 if closed:key(KEY_V,true);await frames(.16)
 if air:tap(KEY_SPACE);await frames(.09)
 key(KEY_SHIFT,true);await frames(.08)
 var old:int=w.fire.releases
 click(p,true)
 if long:
  await frames(.45 if air else .95)
  assert(w.fire.channel_active(),str([slot,w.fire.clock,w.mana]))
  if air:assert(w.moon.source_key.begins_with("interactions/air_cast/"),w.moon.source_key)
  if closed:assert(w.moon.eyes_closed and not w.observer.luna_eyes_open)
  click(p,false);key(KEY_SHIFT,false)
  assert(not w.fire.channel_active())
 else:
  click(p,false);key(KEY_SHIFT,false)
  await frames(.42)
  assert(w.fire.releases>old,str([slot,w.fire.releases,old,w.mana]))
 if closed:key(KEY_V,false)
 await frames(.65)
func select_physics_fox():
 assert(w.hud.activate_tool("wand"))
 pointer(w._hack_pick_rect(w._fox).get_center())
 await frames(.2)
 assert(w.editor.visible and w._target==w._fox.entity_id)
 w.editor.show_tab("Физика")
 await frames(.25)
 assert(w.editor.controls.has("size") and w.editor.controls.has("speed"))
func save_button(name:String):
 var list:Array=w._pause_menu._buttons.filter(func(b):return b.text==name)
 assert(list.size()==1,name)
 list[0].pressed.emit()
 await process_frame
func footer_action(label:String):
 for node:Node in w.editor.get_children():
  if node is Button and node.tooltip_text==label:
   assert(not node.disabled)
   node.pressed.emit()
   await process_frame
   return
 assert(false,label)
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz
 root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
 host=Session.instantiate()
 host.profile_path="user://native_playthrough_%d.json"%OS.get_process_id()
 host.display_path=host.profile_path+".cfg"
 root.add_child(host);current_scene=host
 await frames(.4)
 w=host.world
 w.cam.position_smoothing_enabled=true
 assert(w._fox.set_parameter("behavior_mode","IDLE") and w._fox.set_parameter("ai_enabled",false))
 var id:String=w.actor.entity_id
 var fox_id:String=w._fox.entity_id
 await reset_pair(Vector2(590,493),Vector2(850,570))
 assert(w.hud.activate_tool("wand"))
 await frames(.6)
 marker("movement",true)
 var start:Vector2=w.actor.position
 await walk([KEY_D],.58)
 assert(w.actor.position.x>start.x+15.)
 await walk([KEY_A,KEY_W],.52)
 tap(Controls.RUN)
 held(KEY_D,true);await frames(.45)
 assert(w.actor.sprinting and w.moon.visual_state=="run")
 tap(KEY_SPACE);await frames(.15)
 assert(w.actor.motion.quick_jump and w.moon.visual_state=="jump")
 await frames(.54);held(KEY_D,false);tap(Controls.RUN)
 await frames(.22)
 # Real single/double click route, keyboard immediately takes over.
 var goal:=actual_screen(w.actor.position+Vector2(-125,0))
 pointer(goal);assert(w.click_walk.active)
 pointer(goal,MOUSE_BUTTON_LEFT,true);assert(w.click_walk.running)
 await frames(.3)
 held(KEY_S,true);assert(not w.click_walk.active)
 await frames(.26);held(KEY_S,false)
 await frames(.65)
 marker("movement",false)
 # Staged safe setup between cuts, never part of delivered footage.
 await reset_pair(Vector2(590,493),Vector2(850,570))
 w.mana=100.
 await frames(.4)
 marker("magic",true)
 for slot in 4:
  await spell(slot,false)
 await spell(0,true)
 await spell(3,true)
 await wait_cast_finished()
 marker("magic",false)
 w.mana=100.
 await frames(.2)
 marker("air-eyes",true)
 await spell(1,true,true)
 await wait_cast_finished()
 key(KEY_V,true);await frames(.8)
 await walk([KEY_A],.28)
 key(KEY_V,false);await frames(.7)
 marker("air-eyes",false)
 # Ordinary hack: update one live parameter with real editor, then close.
 await reset_pair(Vector2(590,493),Vector2(680,493))
 marker("hack",true)
 await select_physics_fox()
 var old_speed:float=w._fox.get_parameter("speed")
 w.editor.controls["speed"].value=old_speed*2.
 await frames(.3)
 assert(w.commit_target(fox_id,{"speed":old_speed*2.}))
 w.close_target();await frames(.65)
 assert(is_equal_approx(float(w._fox.get_parameter("speed")),old_speed*2.))
 marker("hack",false)
 await reset_pair(Vector2(590,493),Vector2(632,493))
 marker("nudge",true)
 var hp:int=w._fox.get_parameter("health")
 pointer(w._hack_pick_rect(w._fox).get_center(),MOUSE_BUTTON_RIGHT)
 assert(w.comic_nudge.busy())
 await frames(.62)
 assert(w._fox.get_parameter("health")==hp-1)
 await frames(.45)
 marker("nudge",false)
 # Demonstrate the same contact with a genuinely smaller body in another
 # isolated setup. Reset size before ordinary riding; no duplicate entities.
 await reset_pair(Vector2(590,493),Vector2(780,450))
 assert(w._fox.set_parameter("size",.50))
 assert(w._fox.can_apply_size_potion("SHRINK"))
 w._fox.apply_size_potion("SHRINK",.8)
 await frames(.5)
 var gap:float=maxf(27.,w.actor.foot_radius()+w._fox.foot_radius()+2.)
 place(w._fox,w.actor.position+Vector2(gap,0.))
 await frames(.10)
 marker("nudge-tiny",true)
 var contacts:int=w.comic_nudge.contacts
 pointer(w._hack_pick_rect(w._fox).get_center(),MOUSE_BUTTON_RIGHT)
 for i in ceili(.24*hz):
  await physics_frame
  if w.comic_nudge.contacts>contacts:break
 assert(w.comic_nudge.contacts==contacts+1)
 await frames(.8)
 marker("nudge-tiny",false)
 # Ride on the real fox, move with normal WASD, dismount. Save the exact
 # changed body and inventory via the standard pause menu, then move away
 # and load. Reacquire nodes from loaded Session, not stale pointers.
 place(w._fox,Vector2(790,480))
 await frames(.15)
 assert(w._fox.set_parameter("size",1.),str([w._fox.position,w._fox.body_size,w._fox.get_parameter("size")]))
 await frames(.5)
 await reset_pair(Vector2(588,524),Vector2(614,524))
 marker("ride",true)
 tap(KEY_R)
 assert(w.actor.is_riding())
 await frames(.45)
 var mount_start:Vector2=w._fox.position
 await walk([KEY_D],.65)
 await walk([KEY_W,KEY_A],.42)
 assert(w._fox.position.distance_to(mount_start)>8.)
 tap(KEY_R);await frames(.45)
 assert(not w.actor.is_riding())
 marker("ride",false)
 assert(w.actor.entity_id==id and w._fox.entity_id==fox_id)
 await frames(.3)
 assert(w._profile_quiet())
 marker("save",true)
 tap(KEY_ESCAPE);await process_frame
 assert(paused and w._pause_menu.visible)
 await save_button("Сохранить")
 assert(w._pause_menu._status=="Сохранено")
 for i in hz/2:await process_frame
 var saved=Profile.make(w)
 var at_save:Vector2=w.actor.position
 var saved_hp:int=w._fox.get_parameter("health")
 var saved_speed:float=w._fox.get_parameter("speed")
 tap(KEY_ESCAPE);await frames(.2)
 assert(not paused)
 await walk([KEY_A],.4)
 assert(w.actor.position.distance_to(at_save)>8.)
 tap(KEY_ESCAPE);await process_frame
 await save_button("Загрузить")
 if is_instance_valid(w) and w._pause_menu._confirm_load:
  w._pause_menu._buttons[1].pressed.emit()
  await process_frame
 for i in 12:await process_frame
 host=current_scene
 w=host.world
 assert(not paused and w.actor.entity_id==id and w._fox.entity_id==fox_id)
 assert(w.actor.position.distance_to(at_save)<2. and w._fox.get_parameter("health")==saved_hp and is_equal_approx(float(w._fox.get_parameter("speed")),saved_speed))
 assert(Profile.valid_envelope(saved))
 await frames(.6)
 marker("save",false)
 # All seven NPCs in the real scene; art, independently moving bodies,
 # and a protected deletion reaction with the actual portrait.
 await reset_pair(Vector2(590,465),Vector2(850,570))
 assert(w.spawn_named_hero_trial()==7)
 await frames(.3)
 marker("heroes",true)
 await frames(2.5)
 marker("heroes",false)
 var miya:Node=w.entities.get_entity(Registry.base_id("miya"))
 place(w.actor,Vector2(590,465));place(miya,Vector2(660,465))
 miya.walk_remaining=4.;miya.walk_heading=Vector2.ZERO
 await frames(.4)
 marker("dialogue",true)
 pointer(w._hack_pick_rect(miya).get_center())
 await frames(.18)
 assert(w.editor.visible and w._target==miya.entity_id)
 await footer_action("Удалить")
 await frames(.8)
 assert(w.entities.get_entity(miya.entity_id)==miya and not w.editor.visible)
 assert(is_instance_valid(w.editor._detached_reaction))
 await frames(.9)
 marker("dialogue",false)
 print("PASS coherent native-ready F6 playthrough: WASD, click sprint and override, 4 spells, channels, air and eyes, live edit, swat, mount, save and reload, seven independent NPCs, protected reaction ",hz," ",root.size)
 quit()
