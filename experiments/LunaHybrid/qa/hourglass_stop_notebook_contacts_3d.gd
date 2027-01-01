extends "res://qa/pocket_consumables.gd"
const StopMotion=preload("res://mechanics/hourglass_stop_motion_3d.gd")
const Session=preload("res://shell/session_3d.tscn")
var panel:Control
var ed:Control
func select_tool(id:String):
 var h:Control=g.hud.hud
 if p.selected():click(h.tool_center());await frames(2)
 if h.bag_open:tap(KEY_I);await frames(2)
 tap(KEY_TAB);await frames(2);assert(h.wheel_open)
 click(h.screen(h.wheel_center()));await frames(2);assert(h.catalog_open)
 var index:int=h.catalog_tools().find(id);assert(index>=0)
 var sz:Vector2=root.get_visible_rect().size
 var point:Vector2=sz*.5+(h.catalog_tile(index).get_center()-h.DESIGN*.5)*h.vitals_scale(sz)
 click(point);await frames(2);assert(g.active_tool==id and not h.catalog_open)
func ctl(id:String):
 assert(ed.controls.has(id),id+" "+str(ed.controls.keys()))
 var b:Control=ed.controls[id];var ancestor:Node=b.get_parent()
 while is_instance_valid(ancestor) and not ancestor is ScrollContainer and ancestor!=ed:ancestor=ancestor.get_parent()
 if ancestor is ScrollContainer:ancestor.ensure_control_visible(b);await frames(3)
 click(b.get_global_rect().get_center());await frames(3)
func drop_laptop():
 var h:Control=ui.hud;tap(KEY_TAB);await frames(2);assert(h.wheel_open);click(h.screen(h.wheel_center()));await frames(2);assert(h.catalog_open)
 var index:int=h.catalog_tools().find("laptop");assert(index>=0);var sz:Vector2=root.get_visible_rect().size;var start:Vector2=sz*.5+(h.catalog_tile(index).get_center()-h.DESIGN*.5)*h.vitals_scale(sz)
 var end:=Vector2.INF
 for radius:float in [.85,1.05,1.25,1.4]:
  for i in 12:
   var a:=TAU*float(i)/12.;var at:Vector3=w.player.global_position+Vector3(cos(a)*radius,0.,sin(a)*radius);at.y=w.stage.height_at(Vector2(at.x,at.z),-4.);var point:Vector2=w.camera.unproject_position(at)
   if g.inventory._surface("laptop",point).is_finite():end=point;break
  if end.is_finite():break
 assert(end.is_finite());motion(start);button(start,true);motion(end,true);await frames(2);assert(g.inventory.dragging_id=="laptop");button(end,false);await frames(hz);assert(not g.inventory.carried("laptop"))
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_NOTEBOOK_ITEM_PROOF")
 if OS.get_environment("LUNA_PROFILE_SHELL")=="1":
  var host:Node=Session.instantiate();host.preferences_path="user://luna_qa_notebook_item_%s.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;w=host.world
 else:w=Meadow.instantiate();root.add_child(w);current_scene=w
 await frames(hz/2);g=w.gameplay;ui=g.hud;p=g.pockets;panel=g.notebook.panel
 var fox:Node=g.foxes.MEADOWS_FOX
 for b in g.foxes.values():b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
 var r:Dictionary=p.records.DONUT;var rid:RID=r.body.get_rid();var model:Node3D=r.model;var uid:int=r.body.get_instance_id();var fox_uid:int=fox.get_instance_id()
 tap(KEY_I);await frames(2);await drag(ui.hud.slot_visual_rect(r.slot).get_center(),safe_drop(r));await frames(hz*2);assert(r.slot<0 and p._reachable(r))
 await select_tool("laptop");tap(KEY_ENTER);await frames(hz*3);assert(not panel.library_buttons.preset.disabled);click(panel.library_buttons.preset.get_global_rect().get_center());await frames(3);ed=panel.editor_view
 assert(ed.doc.name=="Сонная лисичка" and ed._r().event=="DROP" and ed._r().actions[0].field=="asleep" and ed.install_button.disabled)
 await ctl("when");await ctl("event_DROP");assert(g.notebook.pick_species=="ITEM" and not panel.workspace.visible)
 click(aim("DONUT"));await frames(4);assert(g.notebook.pick_species.is_empty() and ed.doc.carrier=="DONUT" and ed._r().source=="DONUT")
 await ctl("tools_creatures");await ctl("tool_FOX");await ctl("scope_one");click(w.camera.unproject_position(fox.global_position+Vector3.UP*.35));await frames(4);assert(ed._r().target=="FOX")
 ed.name_entry.text="Сонный пончик";ed.name_entry.text_changed.emit(ed.name_entry.text);await frames(3);assert(ed._complete(),ed.preview.text)
 await screenshot("01-real-donut-host")
 await ctl("code");ed.editor.text+= "\n\nWHEN DONUT.PICKUP\n   FOX.SIZE + 0.1\nEND\n\nWHEN DONUT.LAND\n   FOX.MASS + 0.1\nEND\n\nWHEN DONUT.THROW\n   FOX.SPEED + 0.1\nEND";ed.editor.text_changed.emit();await frames(3);assert(not ed.install_button.disabled,ed.editor.text)
 await ctl("blocks");assert(ed.doc.rules.size()==4 and ed.doc.carrier=="DONUT");await screenshot("02-host-four-rules");click(ed.install_button.get_global_rect().get_center());await frames(3);assert(g.notebook.programs.size()==1 and "preset" in panel.used_references)
 var program:Dictionary=g.notebook.programs[1];assert(program.subjects.DONUT.uid==uid and program.subjects.FOX.uid==fox_uid)
 var prior:Dictionary=program.duplicate(true);g.notebook.install(program.source.replace("ON DONUT","ON FOX"));assert(g.notebook.programs[1]==prior)
 var size_before:=float(fox.get_parameter("size"));var mass_before:=float(fox.get_parameter("mass"));var speed_before:=float(fox.get_parameter("speed"))
 tap(KEY_ESCAPE);await frames(3);await drop_laptop();motion(aim("DONUT"));tap(KEY_F);await frames(hz);assert(r.slot>=0 and program.executions==1 and absf(float(fox.get_parameter("size"))-size_before-.1)<.01)
 await select_tool("hourglass")
 var h:Control=ui.hud;var edge:Vector2=h.hourglass_arc_point(.1);var beyond:Vector2=h.hourglass_secret_point(-1)
 motion(edge);button(edge,true);motion(beyond,true);button(beyond,false);await frames(3);assert(g.world_clock.scale()==0.)
 var frozen_clock:float=g.world_clock.world_seconds
 tap(KEY_I);await frames(2);var drop_point:=safe_drop(r);var from:Vector2=ui.hud.slot_visual_rect(r.slot).get_center();motion(from);button(from,true);motion(drop_point,true);await frames(1);assert(p.drag.id=="DONUT");button(drop_point,false)
 assert(r.slot<0 and g.notebook.item_events==[[uid,"THROW"]] and g.notebook.item_landings.has(uid) and program.executions==1 and not fox.get_parameter("asleep"))

 await frames(hz*2)
 assert(program.executions==2 and g.notebook.item_landings.has(uid) and StopMotion.owns(r.body) and r.body.freeze and not fox.get_parameter("asleep") and absf(float(fox.get_parameter("mass"))-mass_before)<.01 and g.world_clock.world_seconds==frozen_clock)
 var frozen_pos:Vector3=r.body.global_position;await screenshot("03-stopped-native-item-no-false-contact")
 if ui.hud.bag_open:tap(KEY_I);await frames(2)
 await select_tool("hourglass");click(h.hourglass_arc_point(1.));await frames(3);assert(g.world_clock.scale()==1.)
 await frames(hz*2);assert(not r.body.freeze and r.body.global_position.y<frozen_pos.y-.02 and program.executions==4 and absf(float(fox.get_parameter("speed"))-speed_before-.1)<.01 and fox.get_parameter("asleep") and absf(float(fox.get_parameter("mass"))-mass_before-.1)<.01,str([program.executions,fox.get_parameter("asleep"),fox.get_parameter("mass")]))
 assert(r.body.get_instance_id()==uid and r.body.get_rid()==rid and r.model==model and fox.get_instance_id()==fox_uid);await screenshot("03-real-donut-landing-sleep")
 if ui.hud.bag_open:tap(KEY_I);await frames(2)
 motion(aim("DONUT"));tap(KEY_F);await frames(hz);assert(program.executions==5 and r.slot>=0)
 tap(KEY_I);await frames(2);click(ui.hud.slot_visual_rect(r.slot).get_center());await frames(3);tap(KEY_E);await frames(hz);assert(not p.owns("DONUT") and not g.notebook.programs.has(1) and p.retired.has("DONUT") and r.body.get_rid()==rid)
 await screenshot("04-consumed-carrier-removed-program")
 print("PASS STOP ordinary real F6 item program THROW once, no DROP/LAND until resumed real contact, same body/model RID, no forged carrier ",hz);quit()
