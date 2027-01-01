extends SceneTree
const Meadow=preload("res://meadow.tscn")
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
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_NOTEBOOK_PROOF")
	w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
	g=w.gameplay;panel=g.notebook.panel
	var fox:Node=g.foxes["MEADOWS_FOX"]
	for b in g.foxes.values():
		b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
	assert(not g.notebook.open())
	await select_tool("laptop");tap(KEY_ENTER);await frames(hz*3);assert(panel.visible and paused and not g.hud.hud.visible)
	assert(not panel.known.is_empty());click(panel.new_button.get_global_rect().get_center());await frames(3)
	var ed:Control=panel.editor_view
	click(ed.controls.code.get_global_rect().get_center());await frames(3)
	ed.editor.text='NAME "Лисья реакция"\nBIND FOX = "%s"\nON NOTEBOOK\n\nWHEN LUNA.JUMP\n   FOX.SIZE = 1.4\nEND'%fox.entity_id
	ed.editor.text_changed.emit();await frames(3);assert(not ed.install_button.disabled)
	await shot("01-notebook-code")
	click(ed.install_button.get_global_rect().get_center());await process_frame
	assert(g.notebook.program.id==fox.entity_id)
	var previous:Dictionary=g.notebook.program.duplicate()
	g.notebook.install("SET WAND_LEVEL DEVELOPER");assert(g.notebook.program==previous)
	tap(KEY_ESCAPE);await frames(2);assert(not paused and not panel.visible)
	await shot("02-held-model")
	tap(KEY_SPACE);await frames(hz*2);assert(g.notebook.executions==1 and absf(float(fox.get_parameter("size"))-1.4)<.01)
	await shot("03-real-fox-changed")
	tap(KEY_ENTER);await frames(hz*3);assert(panel.visible and panel.count==1);click(panel.library_buttons[1].get_global_rect().get_center());await frames(3)
	await shot("04-executed")
	click(panel.editor_view.controls.back.get_global_rect().get_center());await frames(3);click(panel.library_toggles[1].get_global_rect().get_center());await process_frame;tap(KEY_ESCAPE);await frames(3);tap(KEY_SPACE);await frames(hz);assert(g.notebook.executions==1)
	print("PASS F5 notebook real named binding, validated V2 reaction, actual jump/size, rejection, stop and input pause ",hz);quit()
