extends "res://qa/notebook_control_flow_3d.gd"
const Profile=preload("res://shell/profile_checkpoint_3d.gd")
const Store=preload("res://shell/profile_store_3d.gd")
const StageBuilder=preload("res://shell/profile_stage_builder_3d.gd")
var host:Node
var ui:Node
var p:Node
var shell_mode:bool
var witness:Dictionary={}
var builder:Node
var path:=""
var fox:RigidBody3D
var turtle:RigidBody3D
func motion(point:Vector2,held:=false):
 var e:=InputEventMouseMotion.new();e.position=point;e.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0;root.push_input(e,true)
func button(point:Vector2,down:bool,which:=MOUSE_BUTTON_LEFT):
 var e:=InputEventMouseButton.new();e.button_index=which;e.position=point;e.pressed=down;root.push_input(e,true)
func drag(start:Vector2,end:Vector2):
 motion(start);button(start,true);motion(end,true);await frames(1)
 assert(not p.drag.is_empty() and not ui.hud.dragged_item.is_empty(),str([p.candidate,p.drag,start,end,ui.hud.hit(start)]))
 button(end,false);await frames(3)
 assert(p.drag.is_empty() and ui.hud.dragged_item.is_empty())
func safe_drop(r:Dictionary)->Vector2:
 for radius:float in [.85,1.05,1.25,1.4]:
  for i in 12:
   var a:=TAU*float(i)/12.
   var at:Vector3=w.player.global_position+Vector3(cos(a)*radius,0.,sin(a)*radius)
   at.y=w.stage.height_at(Vector2(at.x,at.z),-4.)
   var screen:Vector2=w.camera.unproject_position(at)
   if p._surface(r,screen).is_finite():return screen
 assert(false,"No actual valid drop point")
 return Vector2.INF
func aim(id:String)->Vector2:
 var b:RigidBody3D=p.records[id].body
 for d:Vector3 in [Vector3.ZERO,Vector3.UP*.03,Vector3.DOWN*.02,Vector3.RIGHT*.02]:
  var point:Vector2=w.camera.unproject_position(b.global_position+d)
  if p.pointed(point)==id:return point
 assert(false,str([id,b.global_position,b.visible,b.freeze]))
 return Vector2.INF
func fresh():
 if shell_mode:
  host=Session.instantiate();host.preferences_path="user://luna_qa_notebook_portable_%s.cfg"%hz
  DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;w=host.world
 else:w=Meadow.instantiate();root.add_child(w);current_scene=w
 await frames(hz/2);g=w.gameplay;ui=g.hud;p=g.pockets;panel=g.notebook.panel
 fox=g.foxes.MEADOWS_FOX
 for b:RigidBody3D in g.foxes.values():
  b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
  if b.species=="turtle":turtle=b
 assert(turtle!=null)
 await frames(hz/2)
func dispose_scene():
 if shell_mode:host.queue_free()
 else:w.queue_free()
 current_scene=null;await frames(3)
func observe_staging():
 var sg:Node=builder.staging_game;var n:Node=sg.notebook;var f:RigidBody3D=sg.foxes[fox.entity_id];var d:RigidBody3D=sg.pockets.records.DONUT.body
 witness={"count":n.programs.size(),"waiting":n.waiting.size(),"fox":f.get_rid(),"donut":d.get_rid(),"isolated":sg.world.get_world_3d()!=w.get_world_3d(),"fox_uid":n.programs[1].subjects.RED.uid,"actual_fox_uid":f.get_instance_id(),"item_uid":n.programs[4].subjects.DONUT.uid,"actual_item_uid":d.get_instance_id()}
func wait_quiet(profile:RefCounted)->Dictionary:
 for i in 180:
  var state:Dictionary=profile.capture(g)
  if not state.is_empty():return state
  await frames(1)
 assert(false,"portable notebook not quiet: "+profile.last_rejection);return {}
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_NOTEBOOK_PROFILE_PROOF");shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 path="user://luna_hybrid_profile_qa_notebook_%s_%s.json"%["shell" if shell_mode else "world",hz]
 for suffix in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 await fresh();var old_fox:=fox.get_rid();var old_donut:RID=p.records.DONUT.body.get_rid();var profile:=Profile.new();var store:=Store.new()
 fox.damage(20);await frames(3)
 await select_tool("laptop");tap(KEY_ENTER);await frames(hz*3)
 var bindings:='BIND RED = "%s"\nBIND SHELL = "%s"\nON NOTEBOOK\n'%[fox.entity_id,turtle.entity_id]
 await new_doc('NAME "Сохранённая ветка"\n'+bindings+'WHEN LUNA.JUMP\n IF GROUP(RED,SHELL).HEALTH < 95\n WAIT 8 SECONDS\n GROUP(RED,SHELL).MASS + 0.1\n ELSE\n WAIT 8 SECONDS\n GROUP(RED,SHELL).MOVE_SPEED + 0.2\n END\nEND')
 await new_doc('NAME "Уже учтено"\n'+bindings+'WHEN LUNA.JUMP\n GROUP(RED,SHELL).MASS + 0.1\n WAIT 8 SECONDS\n GROUP(RED,SHELL).MOVE_SPEED + 0.1\nEND')
 await new_doc('NAME "Таймер мира"\n'+bindings+'EVERY 5 SECONDS\n SHELL.MASS + 0.2\nEND')
 click(panel.library_buttons.preset.get_global_rect().get_center());await frames(3);ed=panel.editor_view
 await ctl("code");ed.editor.text='NAME "Пончик"\nBIND DONUT = "DONUT"\nBIND RED = "%s"\nON DONUT\nWHEN DONUT.PICKUP\n RED.SLEEP()\nEND'%fox.entity_id;ed.editor.text_changed.emit();await frames(3);assert(not ed.install_button.disabled)
 click(ed.install_button.get_global_rect().get_center());await frames(3);await ctl("back");assert("preset" in panel.used_references)
 await new_doc('NAME "Выключено"\n'+bindings+'WHEN LUNA.LAND\n RED.MASS + 1\nEND')
 var toggle:Control=panel.library_toggles[5];var scroll:Node=toggle.get_parent()
 while is_instance_valid(scroll) and not scroll is ScrollContainer:scroll=scroll.get_parent()
 assert(scroll is ScrollContainer);scroll.ensure_control_visible(toggle);await frames(3)
 click(toggle.get_global_rect().get_center());await frames(3);assert(not g.notebook.programs[5].enabled)
 await new_doc('NAME "Настоящее приземление"\n'+bindings+'WHEN LUNA.LAND\n SHELL.MOVE_SPEED + 0.1\nEND')
 # Two distinct programs on one physical host deliberately compete. Their
 # original install order must survive JSON lexical keys 1,10,2,... .
 var carrier_bind:='BIND DONUT = "DONUT"\nBIND RED = "%s"\nON DONUT\nWHEN DONUT.PICKUP\n'%fox.entity_id
 await new_doc('NAME "Первый отклик"\n'+carrier_bind+' RED.MOVE_SPEED = 0.8\nEND')
 await new_doc('NAME "Дальний таймер A"\n'+bindings+'EVERY 1440 MINUTES\n SHELL.MASS + 0.01\nEND')
 await new_doc('NAME "Дальний таймер B"\n'+bindings+'EVERY 1440 MINUTES\n RED.MASS + 0.01\nEND')
 await new_doc('NAME "Последний отклик"\n'+carrier_bind+' RED.MOVE_SPEED = 1.2\nEND')
 assert(g.notebook.programs.size()==10);await shot("01-original-ten-live-programs")
 tap(KEY_ESCAPE);await frames(4);tap(KEY_SPACE);await frames(hz/4)
 assert(g.notebook.waiting.size()==4 and g.notebook.programs[1].executions==0 and g.notebook.programs[2].executions==1 and g.notebook.runs==2)
 fox.heal_body(20);await frames(hz*2)
 var draft:Dictionary=await wait_quiet(profile)
 assert(draft.scripts.waiting.size()==4 and draft.scripts.installed["1"].executions==0 and draft.scripts.installed["2"].executions==1 and not draft.scripts.installed["5"].enabled and draft.scripts.installed["6"].executions==1)
 assert(draft.scripts.installed["3"].elapsed[0]>0. and draft.scripts.installed["3"].elapsed[0]<5.)
 assert(g.world_history.restore_core.capture().is_empty())
 await shot("02-real-wait-checkpoint-before-save")
 builder=StageBuilder.new();root.add_child(builder);builder.staging_restored.connect(observe_staging)
 assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
 assert(witness.isolated and witness.count==10 and witness.waiting==4 and witness.fox!=old_fox and witness.donut!=old_donut and witness.fox_uid==witness.actual_fox_uid and witness.item_uid==witness.actual_item_uid)
 assert(fox.get_rid()==old_fox and p.records.DONUT.body.get_rid()==old_donut and g.notebook.programs.size()==10)
 var disk:Dictionary=store.read(Profile.valid_payload,path);assert(not disk.is_empty() and not store.recovered_backup)
 var bad:=disk.duplicate(true);bad.erase("scripts");assert(not Profile.valid_payload(bad))
 bad=disk.duplicate(true);bad.scripts.waiting.append(bad.scripts.waiting[0].duplicate(true));assert(not Profile.valid_payload(bad))
 bad=disk.duplicate(true);bad.scripts.waiting[0].next=99;assert(not Profile.valid_payload(bad))
 bad=disk.duplicate(true);bad.scripts.waiting[0].remaining=9.;assert(not Profile.valid_payload(bad))
 bad=disk.duplicate(true);bad.scripts.waiting[0].id="UNKNOWN";assert(not Profile.valid_payload(bad))
 bad=disk.duplicate(true);bad.scripts.waiting[0].dispatch=bad.scripts.waiting[2].dispatch;assert(not Profile.valid_payload(bad))
 bad=disk.duplicate(true);bad.scripts.installed["3"].elapsed=[6.];assert(not Profile.valid_payload(bad))
 bad=disk.duplicate(true);bad.scripts.installed["4"].host="MEADOWS_FOX";assert(not Profile.valid_payload(bad))
 bad=disk.duplicate(true);bad.scripts.installed["1"].source=bad.scripts.installed["1"].source.replace(fox.entity_id,"UNKNOWN");assert(not Profile.valid_payload(bad))
 bad=disk.duplicate(true);bad.scripts.waiting[0].source="TIMER";assert(not Profile.valid_payload(bad))
 # A checksum-valid but impossible absolute value passes the language shape,
 # then refuses on real native bounds before any notebook is installed.
 bad=disk.duplicate(true);bad.scripts.installed["5"].source=bad.scripts.installed["5"].source.replace("MASS + 1","MASS = 99999")
 assert(Profile.valid_payload(bad));await dispose_scene();await fresh();g.set_meta(&"profile_import_staging",true)
 assert(not profile.restore_staging(g,bad) and profile.last_rejection=="notebook_restore" and g.notebook.programs.is_empty() and g.notebook.waiting.is_empty())
 await dispose_scene();await fresh();assert(fox.get_rid()!=old_fox and p.records.DONUT.body.get_rid()!=old_donut)
 g.set_meta(&"profile_import_staging",true);assert(profile.restore_staging(g,disk),profile.last_rejection)
 var n:Node=g.notebook;assert(n.programs.keys()==range(1,11));var donut:RigidBody3D=p.records.DONUT.body;var new_ids:Array=[fox.get_rid(),turtle.get_rid(),donut.get_rid()]
 assert(n.programs.size()==10 and n.waiting.size()==4 and "preset" in panel.used_references and not "preset" in disk.scripts.unbound and n.programs[4].subjects.DONUT.uid==donut.get_instance_id() and not n.programs[5].enabled and n.runs==disk.scripts.runs)
 var tickets:Dictionary={};var max_wait:=0.
 for state in n.waiting.values():
  assert(state.body==g.foxes[state.body.entity_id] and state.source=="LUNA" and state.next in [1,2])
  if tickets.has(state.id):assert(is_same(tickets[state.id],state.ticket))
  else:tickets[state.id]=state.ticket
  max_wait=maxf(max_wait,state.remaining)
 assert(tickets.size()==2 and not tickets[1].counted and tickets[2].counted)
 var base_mass:=float(fox.get_parameter("mass"));var base_speed:=float(fox.get_parameter("speed"));var turtle_mass:=float(turtle.get_parameter("mass"));var turtle_speed:=float(turtle.get_parameter("speed"));var land_count:int=n.programs[6].executions
 var elapsed:=float(n.programs[3].timers[0]);var tcount:int=n.programs[3].executions;var runs:int=n.runs
 await frames(hz/4);assert(n.programs[6].executions==land_count and n.programs[4].executions==0 and n.programs[1].executions==0 and n.programs[2].executions==1)
 await shot("03-real-fresh-load-no-extra-events")
 await frames(ceili(max_wait*hz)+3)
 assert(n.waiting.is_empty() and n.programs[1].executions==1 and n.programs[2].executions==1 and n.programs[6].executions==land_count and n.programs[4].executions==0)
 assert(absf(float(fox.get_parameter("mass"))-base_mass-.1)<.01 and absf(float(fox.get_parameter("speed"))-base_speed-.1)<.01 and absf(float(turtle.get_parameter("speed"))-turtle_speed-.3)<.01)
 var timer_count:int=n.programs[3].executions-tcount
 assert(timer_count>=1 and absf(float(turtle.get_parameter("mass"))-turtle_mass-.2*timer_count)<.01 and n.runs==runs+2+timer_count)
 assert(absf(float(n.programs[3].timers[0])-fmod(elapsed+float(ceili(max_wait*hz)+3+hz/4)/hz,5.))<.2)
 await shot("04-real-resumed-wait-branches")
 # Persisted physical item carrier acts only on a real pocket release and F.
 tap(KEY_I);await frames(2);var row:Dictionary=p.records.DONUT;await drag(ui.hud.slot_visual_rect(row.slot).get_center(),safe_drop(row));await frames(hz*2);assert(row.slot<0 and p._reachable(row) and n.programs[4].executions==0)
 if ui.hud.bag_open:tap(KEY_I);await frames(2)
 motion(aim("DONUT"));tap(KEY_F);await frames(hz/2);assert(row.slot>=0 and n.programs[4].executions==1 and n.programs[7].executions==1 and n.programs[10].executions==1 and absf(float(fox.get_parameter("speed"))-1.2)<.01 and fox.get_parameter("asleep"))
 assert(new_ids==[fox.get_rid(),turtle.get_rid(),donut.get_rid()]);await shot("05-real-restored-donut-host")
 # The saved original UI shows every restored independent document.
 await select_tool("laptop");tap(KEY_ENTER);await frames(hz*3);assert(panel.library_home and not panel.library_buttons.has("preset") and panel.library_toggles.has(5) and panel.library_toggles[5].text=="Выкл.")
 await shot("06-original-restored-program-library");tap(KEY_ESCAPE);await frames(3);assert(n.programs[5].executions==0)
 for suffix in ["",".tmp",".bak"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(path+suffix))
 print("PASS F6 portable real notebook documents, disabled and timer state, shared WAIT branch tickets, actual staged disk and fresh body rebind, real carrier event and no duplicate observer/forged state ",hz);quit()
