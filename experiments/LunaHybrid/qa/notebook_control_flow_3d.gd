extends "res://qa/notebook_f6_editor_3d.gd"
const Language=preload("res://mechanics/notebook_language_3d.gd")
func new_doc(source:String):
 click(panel.new_button.get_global_rect().get_center());await frames(3);ed=panel.editor_view
 await ctl("code");ed.editor.text=source;ed.editor.text_changed.emit();await frames(3);assert(not ed.install_button.disabled,source)
 click(ed.install_button.get_global_rect().get_center());await frames(3);await ctl("back")
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_NOTEBOOK_CONTROL_PROOF")
 if OS.get_environment("LUNA_PROFILE_SHELL")=="1":
  var host:Node=Session.instantiate();host.preferences_path="user://luna_qa_notebook_control_%s.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;w=host.world
 else:w=Meadow.instantiate();root.add_child(w);current_scene=w
 await frames(hz/2);g=w.gameplay;panel=g.notebook.panel
 var fox:Node=g.foxes.MEADOWS_FOX;var turtle:Node
 for b in g.foxes.values():
  b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
  if b.species=="turtle":turtle=b
 assert(turtle!=null)
 var available={fox.entity_id:true}
 var original_syntax:=Language.parse('name "Проверка # текста" # комментарий\n bind red="%s"\n on notebook\n when luna . jump\n if red . size >= .5 and red . hp <95\n repeat 2\n red . mass+=.1\n wait 1 sec\n red . speed + .1\n end\n else\n red . mass=1\n end\n end'%fox.entity_id,available)
 assert(original_syntax.ok and original_syntax.name=="Проверка # текста" and original_syntax.rules[0].conditions.size()==2 and original_syntax.rules[0].repeat==2 and Language.parse(Language.encode(original_syntax),available).ok)
 assert(not Language.parse('NAME "No exponent"\nBIND RED = "%s"\nON NOTEBOOK\nWHEN LUNA.JUMP\n RED.SIZE = 1E2\nEND'%fox.entity_id,available).ok)
 var ids:Array=[fox.get_instance_id(),fox.get_rid()];var size0:=float(fox.get_parameter("size"));var mass0:=float(fox.get_parameter("mass"));var speed0:=float(fox.get_parameter("speed"))
 fox.damage(20);await frames(2)
 await select_tool("laptop");tap(KEY_ENTER);await frames(hz*3);click(panel.new_button.get_global_rect().get_center());await frames(3);ed=panel.editor_view
 ed.name_entry.text="Ветвление";ed.name_entry.text_changed.emit(ed.name_entry.text)
 await ctl("tool_JUMP");await ctl("source_LUNA");await ctl("tools_creatures");await ctl("tool_FOX");await ctl("scope_one");click(w.camera.unproject_position(fox.global_position+Vector3.UP*.35));await frames(4)
 await ctl("plus_when");await ctl("guard_hp");popup_value("95",0);await ctl("guard_ok")
 await ctl("plus_when");await ctl("guard_size");popup_value("0.5",3);await ctl("guard_ok")
 assert(Language.guards(ed._r()).size()==2)
 await ctl("tools_parameters");await ctl("tool_size");popup_value("0.1",1);await ctl("action_ok")
 await ctl("tool_mass");popup_value("0.1",1);await ctl("action_ok")
 await ctl("plus_then");await ctl("tool_wait");popup_value("2");await ctl("wait_ok")
 assert(ed._r().actions[1].op=="WAIT" and not ed.install_button.disabled)
 await ctl("then");await ctl("action_1");await ctl("wait_earlier");assert(ed._r().actions[0].op=="WAIT")
 await ctl("then");await ctl("action_0");await ctl("wait_later");assert(ed._r().actions[1].op=="WAIT")
 await ctl("repeat_count");await ctl("repeat_2");await ctl("repeat_count");await shot("02a-original-repeat-grid");await ctl("popup_close")
 await ctl("toggle_branch");assert(ed.else_view)
 await ctl("tools_parameters");await ctl("tool_speed");popup_value("0.2",1);await ctl("action_ok")
 await ctl("tool_mass");popup_value("0.2",1);await ctl("action_ok")
 await ctl("plus_then");await ctl("tool_wait");popup_value("1");await ctl("wait_ok")
 assert(ed._complete(),ed.preview.text);await ctl("plus_when");assert(ed.controls.guard_clear.disabled);await ctl("popup_close");await shot("01-original-else-branch")
 await ctl("toggle_branch");await shot("02-original-repeat-wait-two-guards")
 await ctl("code");var src:String=ed.editor.text;assert(src.contains(" AND ") and src.contains("ELSE") and src.contains("REPEAT 2") and src.contains("WAIT 2 SECONDS") and src.contains("# Лисичка") and src.contains("FOX.MOVE_SPEED + 0.2"));await shot("03-original-control-flow-code")
 await ctl("blocks");assert(ed._complete() and ed._r().repeat==2 and ed._r().otherwise.size()==3 and Language.guards(ed._r()).size()==2)
 click(ed.install_button.get_global_rect().get_center());await frames(3);assert(g.notebook.programs.size()==1 and ed.install_button.disabled)
 var program:Dictionary=g.notebook.programs[1];var prior:=program.duplicate(true)
 for bad in [src.replace("REPEAT 2","REPEAT 11"),src.replace("WAIT 2 SECONDS","WAIT 61 SECONDS"),src.replace("FOX.MASS + 0.1","WAIT 1 SECONDS"),src.replace("ELSE","ELSE\nELSE")]:g.notebook.install(bad);assert(g.notebook.programs[1]==prior)
 tap(KEY_ESCAPE);await frames(3);tap(KEY_SPACE);await frames(hz/2)
 assert(absf(float(fox.get_parameter("size"))-size0-.1)<.01 and is_equal_approx(float(fox.get_parameter("mass")),mass0) and g.notebook.waiting.size()==1 and program.executions==1)
 fox.heal_body(20);var remaining:=float(g.notebook.waiting.values()[0].remaining);assert(g.world_clock.set_pace_scale(.5));await frames(hz);assert(fox.hp==100 and is_equal_approx(float(fox.get_parameter("mass")),mass0) and absf(remaining-float(g.notebook.waiting.values()[0].remaining)-.5)<.10);assert(g.world_clock.set_pace_scale(1.))
 # A second ordinary jump during the pending WAIT cannot duplicate the task.
 tap(KEY_SPACE);await frames(hz+4);assert(g.notebook.waiting.size()==1 and program.executions==1 and absf(float(fox.get_parameter("size"))-size0-.2)<.01 and absf(float(fox.get_parameter("mass"))-mass0-.1)<.01)
 await frames(hz*2);assert(g.notebook.waiting.is_empty() and absf(float(fox.get_parameter("mass"))-mass0-.2)<.01 and is_equal_approx(float(fox.get_parameter("speed")),speed0))
 tap(KEY_SPACE);await frames(hz/2);assert(absf(float(fox.get_parameter("speed"))-speed0-.2)<.01 and g.notebook.waiting.size()==1 and program.executions==2)
 await frames(hz);assert(g.notebook.waiting.is_empty() and absf(float(fox.get_parameter("mass"))-mass0-.4)<.01);await shot("04-real-branch-complete")
 await frames(hz);tap(KEY_SPACE);await frames(hz/4);assert(g.notebook.waiting.size()==1)
 var held_remaining:=float(g.notebook.waiting.values()[0].remaining);tap(KEY_ENTER);await frames(hz*3);assert(panel.library_home and absf(float(g.notebook.waiting.values()[0].remaining)-held_remaining)<.05);click(panel.library_toggles[1].get_global_rect().get_center());await frames(3);assert(g.notebook.waiting.is_empty() and not program.enabled)
 tap(KEY_ESCAPE);await frames(hz*2);assert(absf(float(fox.get_parameter("mass"))-mass0-.4)<.01 and g.notebook.waiting.is_empty())
 # Per-recipient guards on the same global rule choose independently.
 fox.damage(20);await frames(2);var fox_mass:=float(fox.get_parameter("mass"));var turtle_speed:=float(turtle.get_parameter("speed"));var run_before:int=g.notebook.runs
 tap(KEY_ENTER);await frames(hz*3);assert(panel.library_home)
 await new_doc('NAME "Две разные ветви"\nBIND RED = "%s"\nBIND SHELL = "%s"\nON NOTEBOOK\nWHEN LUNA.JUMP\n IF GROUP(RED,SHELL).HEALTH < 95\n  GROUP(RED,SHELL).MASS + 0.1\n ELSE\n  GROUP(RED,SHELL).SPEED + 0.1\n END\nEND'%[fox.entity_id,turtle.entity_id])
 tap(KEY_ESCAPE);await frames(3);tap(KEY_SPACE);await frames(hz);assert(absf(float(fox.get_parameter("mass"))-fox_mass-.1)<.01 and absf(float(turtle.get_parameter("speed"))-turtle_speed-.1)<.01 and g.notebook.runs==run_before+2)
 await frames(hz);tap(KEY_ENTER);await frames(hz*3);click(panel.library_toggles[2].get_global_rect().get_center());await frames(3);assert(not g.notebook.programs[2].enabled)
 # Actual user-created repeat programs overflow the same existing 512 work pool.
 await new_doc('NAME "Независимый таймер"\nON NOTEBOOK\nEVERY 1440 MINUTES\n WORLD(FOX).SPEED + 0.1\nEND')
 for n in 5:
  var d:='NAME "Тяжёлый %d"\nON NOTEBOOK'%n
  for i in 5:d+="\n\nWHEN LUNA.JUMP\n   REPEAT 10\n      WORLD(FOX).SIZE + 0.01\n      WORLD(FOX).MASS + 0.01\n   END\nEND"
  await new_doc(d)
 assert(g.notebook.programs.size()==8);await shot("05-real-overload-programs")
 var size_before:=float(fox.get_parameter("size"));var mass_before:=float(fox.get_parameter("mass"));var serial:int=g.script_recovery.serial
 tap(KEY_ESCAPE);await frames(3);tap(KEY_SPACE);await frames(8)
 assert(g.script_recovery.serial==serial+1 and g.script_recovery.history.back().source=="SCRIPTS" and g.script_recovery.history.back().cost==525 and g.script_recovery.history.back().scripts==5)
 assert(is_equal_approx(float(fox.get_parameter("size")),size_before) and is_equal_approx(float(fox.get_parameter("mass")),mass_before) and g.notebook.programs[3].enabled and not g.notebook.programs[4].enabled and ids==[fox.get_instance_id(),fox.get_rid()]);await shot("06-real-overload-atomic-report")
 print("PASS F6 actual control flow AND ELSE REPEAT WAIT, branch capture, cancellation, real 512 budget and no partial mutations ",hz);quit()
