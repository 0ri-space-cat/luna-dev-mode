extends SceneTree
const Meadow=preload("res://meadow.tscn")
const Session=preload("res://shell/session_3d.tscn")
const TOKEN="MEADOWS_AXOLOTL_REGENERATION"
var w:Node
var g:Node
var panel:Control
var hz:=60
var proof:=""
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func tap(k:Key):
	for down in [true,false]:
		var e:=InputEventKey.new();e.keycode=k;e.physical_keycode=k;e.pressed=down;root.push_input(e,true)
func click(at:Vector2):
	var m:=InputEventMouseMotion.new();m.position=at;root.push_input(m,true)
	for down in [true,false]:
		var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.position=at;e.pressed=down;root.push_input(e,true)
func shot(name:String):
	if proof.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame;await RenderingServer.frame_post_draw;DirAccess.make_dir_recursive_absolute(proof)
	assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func select_tool(id:String):
	var h:Control=g.hud.hud
	tap(KEY_TAB);await frames(2);assert(h.wheel_open)
	click(h.screen(h.wheel_center()));await frames(2);assert(h.catalog_open)
	var index:int=h.catalog_tools().find(id);assert(index>=0)
	var size:Vector2=root.get_visible_rect().size
	var p:Vector2=size*.5+(h.catalog_tile(index).get_center()-h.DESIGN*.5)*h.vitals_scale(size)
	click(p);await frames(2);assert(g.active_tool==id and not h.catalog_open)

func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_NOTEBOOK_MULTI_PROOF")
	if OS.get_environment("LUNA_PROFILE_SHELL")=="1":
		var host:Node=Session.instantiate();host.preferences_path="user://luna_qa_notebook_multi_%s.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;w=host.world
	else:w=Meadow.instantiate();root.add_child(w);current_scene=w
	await frames(hz/2)
	g=w.gameplay;panel=g.notebook.panel
	var fox:Node=g.foxes["MEADOWS_FOX"]
	var other:Node
	for b in g.foxes.values():
		b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
		if b!=fox and b.species=="turtle":other=b
	assert(other!=null)
	await select_tool("laptop");tap(KEY_ENTER);await frames(hz*3);assert(panel.visible and paused)
	assert(panel.known.any(func(row):return row.id==fox.entity_id) and panel.known.any(func(row):return row.id==other.entity_id));click(panel.new_button.get_global_rect().get_center());await frames(3)
	var original_fox:=float(fox.get_parameter("size"));var original_other:=float(other.get_parameter("speed"))
	var doc1='NAME "Лисья реакция"\nBIND RED = "%s"\nON NOTEBOOK\n\nWHEN LUNA.JUMP\n    RED.SIZE = 1.4\nEND\n\nWHEN RED.HURT\n    IF RED.HEALTH < 95\n        RED.HEAL(5)\n    END\nEND'%fox.entity_id
	panel.code.text=doc1;click(panel.create_button.get_global_rect().get_center());await process_frame;assert(g.notebook.programs.size()==1)
	await shot("01-first-program")
	click(panel.new_button.get_global_rect().get_center());await process_frame;assert(g.notebook.selected_id==0);panel.code.text='NAME "Черепашья реакция"\nBIND SHELL = "%s"\nON NOTEBOOK\n\nWHEN LUNA.JUMP\n    SHELL.SPEED = 1.4\nEND'%other.entity_id
	click(panel.block_button.get_global_rect().get_center());await frames(8)
	panel.block_event.select(6);panel.block_event.item_selected.emit(6);panel.block_field.select(1);panel.block_op.select(1);panel.block_value.text="3"
	# Timer interval and action number are distinct in real F6; use separate typed input.
	panel.block_timer.text="3";panel.block_value.text="0.1"
	for i in panel.known.size():
		if panel.known[i].id==other.entity_id:panel.block_target.select(i)
	await shot("02-block-editor");click(panel.block_add.get_global_rect().get_center());await frames(8)
	assert(panel.code.text.contains("EVERY 3 SECONDS") and panel.code.text.contains("SHELL.SPEED + 0.1"))
	click(panel.create_button.get_global_rect().get_center());await process_frame;assert(g.notebook.programs.size()==2)
	await shot("02-two-programs")
	var prior:Dictionary=g.notebook.program.duplicate(true)
	g.notebook.install('NAME "Bad"\nBIND LUNA = "%s"\nON NOTEBOOK\nWHEN LUNA.JUMP\nLUNA.SIZE = 2\nEND'%fox.entity_id);assert(g.notebook.program==prior)
	g.notebook.install(doc1.replace("RED.HEAL(5)","OS.EXEC()"));assert(g.notebook.program==prior)
	g.notebook.install(doc1.replace(fox.entity_id,"UNKNOWN_FOX"));assert(g.notebook.program==prior)
	g.notebook.install(doc1.replace("ON NOTEBOOK",'BIND AGAIN = "%s"\nON NOTEBOOK'%fox.entity_id));assert(g.notebook.program==prior)
	assert(float(fox.get_parameter("size"))==original_fox and float(other.get_parameter("speed"))==original_other)
	tap(KEY_ESCAPE);await frames(3);tap(KEY_SPACE);await frames(hz*2)
	assert(absf(float(fox.get_parameter("size"))-1.4)<.01 and absf(float(other.get_parameter("speed"))-1.4)<.01)
	assert(g.notebook.programs[1].executions==1 and g.notebook.programs[2].executions==1)
	await shot("03-two-real-targets")
	fox.damage(20);await frames(4);assert(fox.hp==85 and g.notebook.programs[1].executions==2)
	await frames(hz*2);assert(absf(float(other.get_parameter("speed"))-1.5)<.01 and g.notebook.programs[2].executions==2)
	await shot("04-real-heal-timer")
	tap(KEY_ENTER);await frames(hz*3);click(panel.library_buttons[1].get_global_rect().get_center());await process_frame;click(panel.stop_button.get_global_rect().get_center());await process_frame;assert(not g.notebook.programs[1].enabled and g.notebook.programs[2].enabled)
	await shot("05-one-stopped")
	tap(KEY_ESCAPE);await frames(3);fox.damage(15);await frames(5);assert(fox.hp==70);tap(KEY_SPACE);await frames(hz*2);assert(g.notebook.programs[1].executions==2 and g.notebook.programs[2].executions>=3)
	tap(KEY_ENTER);await frames(hz*3);click(panel.library_buttons[1].get_global_rect().get_center());await process_frame;click(panel.stop_button.get_global_rect().get_center());await process_frame;assert(g.notebook.programs[1].enabled)
	tap(KEY_ESCAPE);await frames(3);fox.damage(10);await frames(5);assert(fox.hp==65 and g.notebook.programs[1].executions==3)
	await shot("06-resumed")
	tap(KEY_ENTER);await frames(hz*3);assert(panel.library_home and panel.library_toggles.has(1) and panel.library_deletes.has(2))
	click(panel.library_toggles[1].get_global_rect().get_center());await frames(3);assert(not g.notebook.programs[1].enabled and g.notebook.programs[2].enabled)
	click(panel.library_deletes[2].get_global_rect().get_center());await frames(3);assert(g.notebook.programs.size()==1 and not g.notebook.programs.has(2))
	click(panel.library_toggles[1].get_global_rect().get_center());await frames(3);assert(g.notebook.programs[1].enabled)
	await shot("07-library-real-toggle-delete")
	print("PASS notebook multi actual native named independent documents, conditions, healing, timer, stop and resume ",hz);quit()
