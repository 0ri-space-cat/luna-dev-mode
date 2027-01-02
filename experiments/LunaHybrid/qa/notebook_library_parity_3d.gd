extends "res://qa/notebook_control_flow_3d.gd"
const Summary=preload("res://ui/meadows_slice/meadow_yuki_library_summary_3d.gd")
func has_text(n:Node,value:String)->bool:
 if n is Label and n.text==value:return true
 for child in n.get_children():
  if has_text(child,value):return true
 return false
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_NOTEBOOK_LIBRARY_PROOF")
 if OS.get_environment("LUNA_PROFILE_SHELL")=="1":
  var host:Node=Session.instantiate();host.preferences_path="user://luna_qa_notebook_library_%s.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;w=host.world
 else:w=Meadow.instantiate();root.add_child(w);current_scene=w
 await frames(hz/2);g=w.gameplay;panel=g.notebook.panel
 var fox:Node=g.foxes.MEADOWS_FOX
 for b in g.foxes.values():b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
 await frames(hz/2);await select_tool("laptop");tap(KEY_ENTER);await frames(hz*3);await shot("00-real-original-empty-library")
 var binding:='BIND FOX = "%s"\nON NOTEBOOK\n'%fox.entity_id
 await new_doc('NAME "Таймер лисички"\n'+binding+'EVERY 5 MINUTES\n FOX.MASS = 2\nEND')
 await new_doc('NAME "Пауза"\nON NOTEBOOK\nEVERY 5 MINUTES\n IF WORLD(FOX).MASS < 2\n WORLD(FOX).MASS = 3\n WAIT 2 SECONDS\n WORLD(FOX).MOVE_SPEED = 1.5\n ELSE\n WORLD(FOX).MASS = 1\n WAIT 2 SECONDS\n WORLD(FOX).MOVE_SPEED = 2\n END\nEND')
 await shot("01-real-original-library")
 var row1:Dictionary=Summary.row(g.notebook.programs[1],g.notebook)
 var row2:Dictionary=Summary.row(g.notebook.programs[2],g.notebook)
 assert(row1.detail=="Интервал: 5 мин · Лисичка · Вес  2,0",row1.detail)
 assert(row1.thumbnail==Summary.FOX and row1.candy==Color("#c1ead6"))
 assert(row2.detail.begins_with("Интервал: 5 мин · Все лисички в Этернии · Вес  3,0, Подождать 2 с, ") and row2.detail.contains(" · Иначе: Вес  1,0, Подождать 2 с, "),row2.detail)
 assert(has_text(panel.library_buttons[1],row1.detail) and has_text(panel.library_buttons[2],row2.detail))
 print("LIBRARY FIRST: "+row1.detail);print("LIBRARY SECOND: "+row2.detail)
 await new_doc('NAME "Два правила"\n'+binding+'WHEN LUNA.JUMP\n REPEAT 2\n FOX.MASS + 0.1\n WAIT 2 SECONDS\n FOX.MOVE_SPEED + 0.2\n END\nEND\nEVERY 5 MINUTES\n FOX.MASS = 1\nEND')
 var row3:Dictionary=Summary.row(g.notebook.programs[3],g.notebook)
 assert(row3.detail.begins_with("Прыжок · Лисичка · Вес + 0,1, Подождать 2 с, ") and row3.detail.ends_with(" ×2 · +1"),row3.detail)
 assert(row3.candy==Color("#bdeffc"));assert(panel.library_deletes[3].custom_minimum_size==Vector2(30,30) and panel.library_toggles[3].custom_minimum_size==Vector2(75,36));assert(panel.library_toggles[3].get_theme_color("font_color")==Color("#48283c"))
 var scroll:Node=panel.library_toggles[3].get_parent()
 while is_instance_valid(scroll) and not scroll is ScrollContainer:scroll=scroll.get_parent()
 assert(scroll is ScrollContainer)
 var style:StyleBoxFlat=scroll.get_v_scroll_bar().get_theme_stylebox("grabber")
 assert(style.bg_color==Color("#d190b2") and style.corner_radius_top_left==4)
 scroll.ensure_control_visible(panel.library_buttons[3]);await frames(3);await shot("02-real-scrolled-library")
 click(panel.library_toggles[3].get_global_rect().get_center());await frames(3);assert(not g.notebook.programs[3].enabled)
 assert(has_text(panel.library_buttons[3],row3.detail));scroll=panel.library_deletes[3].get_parent()
 while is_instance_valid(scroll) and not scroll is ScrollContainer:scroll=scroll.get_parent()
 scroll.ensure_control_visible(panel.library_deletes[3]);await frames(3);click(panel.library_deletes[3].get_global_rect().get_center());await frames(3);assert(not g.notebook.programs.has(3))
 print("PASS original F6 script list labels, real target icons and scroll, live toggle and delete ",hz);quit()
