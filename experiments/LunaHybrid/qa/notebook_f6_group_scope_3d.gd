extends "res://qa/notebook_multi_3d.gd"
var ed:Control
func install_real(doc:String):
 click(panel.new_button.get_global_rect().get_center());await frames(3);ed=panel.editor_view
 click(ed.controls.code.get_global_rect().get_center());await frames(3);ed.editor.text=doc;ed.editor.text_changed.emit();await frames(3);assert(not ed.install_button.disabled)
 click(ed.install_button.get_global_rect().get_center());await frames(3)
 click(ed.controls.back.get_global_rect().get_center());await frames(3)
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_NOTEBOOK_SCOPE_PROOF")
 if OS.get_environment("LUNA_PROFILE_SHELL")=="1":
  var host:Node=Session.instantiate();host.preferences_path="user://luna_qa_notebook_scope_%s.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;w=host.world
 else:w=Meadow.instantiate();root.add_child(w);current_scene=w
 await frames(hz/2);g=w.gameplay;panel=g.notebook.panel
 var fox:Node=g.foxes["MEADOWS_FOX"];var turtle:Node
 for b in g.foxes.values():
  b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
  if b.species=="turtle":turtle=b
 assert(turtle!=null)
 var ids:Array=[fox.get_instance_id(),fox.get_rid(),turtle.get_instance_id(),turtle.get_rid()]
 await select_tool("laptop");tap(KEY_ENTER);await frames(hz*3)
 var bind:='BIND FOX = "%s"\nBIND TURTLE = "%s"\n'%[fox.entity_id,turtle.entity_id]
 await install_real('NAME "Локальная скорость"\n'+bind+'ON NOTEBOOK\nEVERY 2 SECONDS\n GROUP(FOX, SCREEN(FOX)).SPEED + 0.1\nEND')
 await install_real('NAME "Вся Этерния"\nON NOTEBOOK\nEVERY 2 SECONDS\n WORLD(FOX).SIZE + 0.1\nEND')
 await install_real('NAME "На месте события"\n'+bind+'ON NOTEBOOK\nWHEN FOX.HURT\n GROUP(FOX, SCREEN(FOX), TURTLE).MASS + 0.1\nEND')
 assert(g.notebook.programs.size()==3)
 await shot("01-three-real-programs")
 tap(KEY_ESCAPE);await frames(3);tap(KEY_3);await frames(2);w.player.position=w.lake.gate_point()+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2);assert(w.lake.near_gate());tap(KEY_E);await frames(hz/2);assert(w.lake.inside)
 var screen_count:int=g.notebook.programs[1].executions;var world_count:int=g.notebook.programs[2].executions;var speed_before:=float(fox.get_parameter("speed"));var size_before:=float(fox.get_parameter("size"));var mass_before:=float(fox.get_parameter("mass"));var turtle_mass:=float(turtle.get_parameter("mass"))
 await frames(hz*3)
 assert(g.notebook.programs[1].executions==screen_count and g.notebook.programs[2].executions>world_count)
 assert(is_equal_approx(float(fox.get_parameter("speed")),speed_before) and float(fox.get_parameter("size"))>size_before)
 fox.damage(20);await frames(4);assert(g.notebook.programs[3].executions==1 and absf(float(fox.get_parameter("mass"))-mass_before-.1)<.01 and absf(float(turtle.get_parameter("mass"))-turtle_mass-.1)<.01)
 assert(ids==[fox.get_instance_id(),fox.get_rid(),turtle.get_instance_id(),turtle.get_rid()]);await shot("02-real-event-origin-lake")
 w.player.position=w.lake.gate_point()+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2);tap(KEY_E);await frames(hz/2);assert(not w.lake.inside)
 await frames(hz*2);assert(g.notebook.programs[1].executions>screen_count);await shot("03-return-real-screen-scope")
 print("PASS F6 exact event origin named/SCREEN locality and WORLD cross-region scope, real bodies ",hz);quit()
