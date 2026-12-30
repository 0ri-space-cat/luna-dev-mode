extends Node
func click(p:Vector2):
	for pressed in [true,false]:
		var event=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_LEFT
		event.position=p
		event.pressed=pressed
		get_viewport().push_input(event,true)
func shot(name:String):
	await RenderingServer.frame_post_draw
	var image=get_viewport().get_texture().get_image()
	var capture_dir = OS.get_environment("LUNA_UI_QA_CAPTURE_DIR")
	if not capture_dir.is_empty(): image.save_png(capture_dir.path_join("luna-ui-"+name+".png"))
func _ready():
	var background=ColorRect.new();background.color=Color("#658577");add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var ui=preload("res://ui/hybrid_hud.gd").new()
	ui.name="UI";add_child(ui)
	ui.set_status([92,78,100],[100,100,100])
	ui.set_spell_slots([0,1,2,12])
	var selections:Array[int]=[]
	ui.spell_selected.connect(func(id:int): selections.append(id))
	await get_tree().process_frame
	await get_tree().process_frame
	await shot("hud")
	click(ui.hud.spell_center(3));await get_tree().process_frame
	assert(ui.magic.selected==12 and selections==[12])
	ui.show_hack("FOX",{"title":"Лиса","portrait":preload("res://assets/meadows_slice/ui/minimap/stickers_02/fox.svg"),"tabs":{"Физика":[{"id":"SIZE","value":1.0,"kind":"float","min":0.3,"max":3.0,"step":0.1},{"id":"MOVE_SPEED","value":100,"kind":"int","min":0,"max":300,"step":1}]},"omit_empty_tabs":true,"can_copy":true,"can_delete":true},Vector2(500,350))
	await get_tree().process_frame
	await shot("hack")
	assert(ui.editor.visible)
	assert(ui.editor.controls.has("SIZE") and ui.editor.controls.has("MOVE_SPEED"))
	var committed:Array=[]
	ui.hack_commit.connect(func(id,changes): committed.append([id,changes]))
	ui.editor.controls["SIZE"].value=1.5
	await get_tree().process_frame
	ui.editor.submitted.emit("FOX",ui.editor.pending.duplicate())
	assert(committed.size()==1 and is_equal_approx(committed[0][1]["SIZE"],1.5))
	ui.close_hack()
	click(ui.hud.tool_center());await get_tree().process_frame
	assert(ui.hud.wheel_open)
	await shot("wheel")
	var target=ui.hud.screen(ui.hud.wheel_slot(ui.hud.wheel_center(),3))
	click(target);await get_tree().process_frame
	assert(ui.hud.active_tool()=="compass")
	await shot("compass")
	ui.show_remote("FOX","Перекраска лисы",null,null,-1)
	await get_tree().process_frame
	await shot("remote")
	assert(ui.remote.visible)
	ui.remote._change_hue(.66)
	var actions:Array=[]
	ui.remote_action.connect(func(action,payload): actions.append([action,payload]))
	ui.remote.submit.pressed.emit()
	assert(actions.size()==1 and actions[0][0]=="appearance_applied" and not ui.remote.visible)
	ui.show_remote_spawner([{"id":"fox","label":"Лиса","category":"Существа","art":preload("res://assets/meadows_slice/ui/minimap/stickers_02/fox.svg"),"description":""}])
	await get_tree().process_frame
	await shot("spawner")
	ui.remote.submit.pressed.emit()
	assert(actions.size()==2 and actions[1][1].id=="fox" and not ui.remote.visible)
	ui.set_spell(11)
	assert(ui.magic.selected==11)
	print("QA UI READY spell/wheel/hack/compass/remote/spawner")
	get_tree().quit()
