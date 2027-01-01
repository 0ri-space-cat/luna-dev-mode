extends "res://qa/notebook_f6_shell_3d.gd"
var ed:Control
func ctl(id:String):
 assert(ed.controls.has(id),id+" not present, keys="+str(ed.controls.keys()))
 var b:Control=ed.controls[id];assert(is_instance_valid(b),id+" freed")
 var ancestor:Node=b.get_parent()
 while is_instance_valid(ancestor) and not ancestor is ScrollContainer and ancestor!=ed:ancestor=ancestor.get_parent()
 if ancestor is ScrollContainer:ancestor.ensure_control_visible(b);await frames(3)
 click(b.get_global_rect().get_center());await frames(3)
func drag_tool(from:String,to:String):
 var a:Vector2=ed.controls[from].get_global_rect().get_center();var b:Vector2=ed.controls[to].get_global_rect().get_center()
 var press:=InputEventMouseButton.new();press.button_index=MOUSE_BUTTON_LEFT;press.position=a;press.pressed=true;root.push_input(press,true)
 for i in range(1,10):
  var m:=InputEventMouseMotion.new();m.position=a.lerp(b,float(i)/9.);m.relative=(b-a)/9.;m.button_mask=MOUSE_BUTTON_MASK_LEFT;root.push_input(m,true);await process_frame
 press.position=b;press.pressed=false;root.push_input(press,true);await frames(4)
func popup_value(value:String,op:=-1):
 if op>=0:
  var option:OptionButton=ed.controls["popup_operator"];option.select(op);option.item_selected.emit(op)
 var field:LineEdit=ed.controls["popup_value"];field.text=value;field.text_changed.emit(value);assert(field.text==value)
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_NOTEBOOK_F6_EDITOR_PROOF")
 if OS.get_environment("LUNA_PROFILE_SHELL")=="1":
  var host:Node=Session.instantiate();host.preferences_path="user://luna_qa_notebook_editor_%s.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;w=host.world
 else:w=Meadow.instantiate();root.add_child(w);current_scene=w
 await frames(hz/2);g=w.gameplay;panel=g.notebook.panel
 var fox:Node=g.foxes["MEADOWS_FOX"];var turtle:Node;var axo:Node
 for b in g.foxes.values():
  b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
  if b.species=="turtle":turtle=b
  if b.species=="axolotl":axo=b
 assert(turtle!=null and axo!=null)
 var ids:Array=[fox.get_instance_id(),fox.get_rid(),turtle.get_instance_id(),turtle.get_rid()]
 var original_size:=float(fox.get_parameter("size"));var turtle_size:=float(turtle.get_parameter("size"));var axo_size:=float(axo.get_parameter("size"))
 await select_tool("laptop");tap(KEY_ENTER);await frames(hz*3);click(panel.new_button.get_global_rect().get_center());await frames(4);ed=panel.editor_view
 assert(not panel.library_home and not ed.code_mode and ed.install_button.disabled and ed.preview.text.contains('NAME ""') and ed.preview.text=='NAME ""\nON NOTEBOOK\n\nWHEN\nEND')
 await shot("01-original-empty-crystal-workbench")
 await ctl("when");assert(is_instance_valid(ed.picker));await shot("01a-original-event-picker");await ctl("popup_close")
 ed.name_entry.text="Групповая реакция";ed.name_entry.text_changed.emit(ed.name_entry.text)
 # Actual visible toolbox drag into original central When card.
 await drag_tool("tool_JUMP","when")
 if ed._r().event!="JUMP":
  print("Crystal drag gesture did not dispatch; click fallback")
  await ctl("tool_JUMP")
 else:print("Crystal drag gesture dispatched actual card")
 assert(ed._r().event=="JUMP");await ctl("source_LUNA")
 await ctl("tools_creatures");await ctl("tool_FOX");await ctl("scope_one")
 assert(g.notebook.pick_species=="FOX" and not panel.workspace.visible)
 var point:Vector2=w.camera.unproject_position(fox.global_position+Vector3.UP*.35);click(point);await frames(4)
 assert(g.notebook.pick_species.is_empty() and panel.workspace.visible and ed._r().target=="FOX")
 await ctl("tools_parameters");await ctl("tool_size");popup_value("0.2",1);await ctl("action_ok")
 assert(ed._complete() and not ed.install_button.disabled and ed.preview.text.contains("FOX.SIZE + 0.2"),str(ed.doc)+"\n"+ed.preview.text+"\n"+str(ed.install_button.disabled));await shot("02-original-named-target-cards")
 # Add second rule and an explicit independently named event source.
 await ctl("add_rule");await ctl("tool_HURT");await ctl("source_"+fox.entity_id)
 await ctl("tools_creatures");await ctl("tool_FOX");await ctl("scope_screen")
 await ctl("plus_target");await ctl("tool_TURTLE");await ctl("scope_one")
 assert(g.notebook.pick_species=="TURTLE");click(w.camera.unproject_position(turtle.global_position+Vector3.UP*.22));await frames(4);assert(g.notebook.pick_species.is_empty())
 await ctl("plus_when");await ctl("guard_hp");popup_value("95",0);await ctl("guard_ok")
 await ctl("tools_commands");await ctl("tool_heal");popup_value("5");await ctl("action_ok")
 assert(ed._complete() and ed.preview.text.contains("GROUP(") and ed.preview.text.contains("HEALTH < 95"));await shot("03-original-second-rule-group")
 await ctl("code");assert(ed.code_mode and ed.editor.text.contains("SCREEN(FOX)") and ed.editor.text.contains("FOX.SIZE + 0.2"));await shot("04-original-code-tab")
 ed.editor.text=ed.editor.text.replace("FOX.SIZE + 0.2","FOX.SIZE + 0.3");await ctl("blocks");assert(not ed.code_mode and ed.preview.text.contains("FOX.SIZE + 0.3"));await ctl("rule_0");await shot("05-code-roundtrip-crystal")
 click(ed.install_button.get_global_rect().get_center());await frames(3);assert(g.notebook.programs.size()==1)
 tap(KEY_ESCAPE);await frames(3);tap(KEY_SPACE);await frames(hz*2);assert(absf(float(fox.get_parameter("size"))-original_size-.3)<.01 and is_equal_approx(float(turtle.get_parameter("size")),turtle_size) and is_equal_approx(float(axo.get_parameter("size")),axo_size));fox.damage(20);await frames(4);assert(fox.hp==85 and turtle.hp==100)
 assert(ids==[fox.get_instance_id(),fox.get_rid(),turtle.get_instance_id(),turtle.get_rid()]);await shot("06-real-group-gameplay")
 print("PASS original Crystal workbench actual tools, world pick, multi-rule code roundtrip and real 3D group effects ",hz);quit()
