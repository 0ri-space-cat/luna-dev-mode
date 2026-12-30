extends SceneTree

const Controls = preload("res://ui/meadows_slice/meadow_controls.gd")
const TITLE := "res://scenes/meadows/alpha_title.tscn"
const MEADOWS := "res://scenes/meadows/meadow_session.tscn"

func _initialize() -> void:
	_run.call_deferred()

func _frames(count: int) -> void:
	for i in count:
		await process_frame

func _key(k: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = k
	event.keycode = k
	event.pressed = true
	Input.parse_input_event(event)
	await process_frame
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	await process_frame

func _run() -> void:
	if OS.get_environment("LUNA_MODULE_VIEWPORT") in ["1024","1280"]:
		root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	if OS.get_environment("LUNA_MODULE_FPS")=="30":Engine.physics_ticks_per_second=30
	var guide := Controls.guide()
	var by_key:Dictionary={}
	for row in guide:by_key[row[0]]=row[1]
	assert(by_key["ЛКМ"]=="Идти / взлом / действие" and by_key[Controls.MOVE_GUIDE]=="Ходьба (+ стрелки)" and by_key["⇧ + ЛКМ"]=="Короткий / долгий каст")
	assert(by_key["2×ЛКМ"]=="Бежать к точке" and by_key["Tab"]=="Круг инструментов")
	assert(by_key["E"]=="Действие / взять / ехать")
	assert(by_key["ЛКМ/E"]=="Синий / оранжевый портал" and by_key["E·иконка"]=="Окно / действие прибора")
	for row in guide:
		assert(ThemeDB.fallback_font.get_string_size(row[1],HORIZONTAL_ALIGNMENT_LEFT,-1,16).x < 260.0,row)
	assert(change_scene_to_file(TITLE) == OK)
	await _frames(3)
	var menu: Control = current_scene.get_child(0)
	assert(menu.title_mode and menu._buttons.size()==3 + int(menu.has_profile))
	assert(menu._buttons[0].has_focus())
	await _key(KEY_DOWN)
	if menu.has_profile: await _key(KEY_DOWN)
	assert(menu._buttons[1+int(menu.has_profile)].has_focus())
	await _key(KEY_ENTER)
	assert(menu._settings and current_scene.scene_file_path == TITLE)
	await _key(KEY_ESCAPE)
	assert(not menu._settings)
	if menu.has_profile: await _key(KEY_DOWN)
	await _key(KEY_ENTER)
	await _frames(5)
	var session := current_scene
	assert(session.scene_file_path == MEADOWS, "Start enters the virtual display host")
	var meadow: Node = session.world
	var clock = meadow.world_clock
	var position: Vector2 = meadow.actor.position
	await _key(KEY_ESCAPE)
	assert(paused and meadow._pause_menu.visible)
	var time: int = clock.minute_of_day()
	await _key(KEY_TAB)
	await _key(KEY_Q)
	await _frames(6)
	assert(meadow.actor.position == position and meadow.actor.motion.grounded)
	assert(meadow._target.is_empty() and not meadow.hud.surveying)
	assert(clock.minute_of_day() == time)
	assert(meadow._pause_menu._buttons.map(func(b):return b.text) == ["Продолжить","Сохранить","Загрузить","Настройки","Выход"])
	var pause: Control = meadow._pause_menu
	var actions: Array[Button] = pause._buttons
	for i in actions.size():
		assert(not Rect2(actions[i].position,actions[i].size).intersects(pause.PAUSE_GUIDE_RECT))
		if i:
			assert(actions[i].position.x > actions[i-1].position.x)
			assert(actions[i].position.y > actions[i-1].position.y)
	var guide_font := ThemeDB.fallback_font
	var panel:Rect2=pause.PAUSE_GUIDE_RECT
	assert(Rect2(Vector2.ZERO,Vector2(1280,720)).encloses(panel) and panel.size.y>=560.)
	var cards:Array[Rect2]=[]
	for i in pause.GUIDE_GROUPS.size():
		var card:Rect2=pause.pause_card_rect(i)
		cards.append(card)
		assert(panel.grow(-14.).encloses(card),str(card))
		var first:Vector2=pause.pause_row_anchor(i,0)
		assert(first.y-16.-card.position.y-34.>=10.)
		var last:int=pause.GUIDE_GROUPS[i][2].size()-1
		assert(card.end.y-(pause.pause_row_anchor(i,last).y+13.)>=14.)
		for j in range(1,last+1):
			assert(pause.pause_row_anchor(i,j).y-16.-(pause.pause_row_anchor(i,j-1).y+13.)>=5.)
		for binding in pause.GUIDE_GROUPS[i][2]:
			var key:String=binding if binding is String else Controls.key_name(binding)
			var text_width:=guide_font.get_string_size(by_key[key],HORIZONTAL_ALIGNMENT_LEFT,-1,pause.PAUSE_GUIDE_FONT_SIZE).x
			assert(card.size.x-(pause.PAUSE_ROW_ORIGIN.x+pause.PAUSE_KEY_WIDTH+13+text_width)>=12.,str([key,text_width]))
	assert(cards[1].position.x-cards[0].end.x>=18.)
	assert(cards[2].position.y-cards[0].end.y>=16.)
	# Verify the actual scale/translation fit of the pause stage at the
	# viewport used by this real session, not a separately drawn mockup.
	var stage:Control=pause._stage
	var scaled:=Rect2(stage.position+panel.position*stage.scale,panel.size*stage.scale)
	assert(Rect2(Vector2.ZERO,pause.size).encloses(scaled),str([pause.size,scaled]))
	for entry in guide:
		assert(guide_font.get_string_size(entry[0],HORIZONTAL_ALIGNMENT_LEFT,-1,pause.PAUSE_GUIDE_FONT_SIZE).x < pause.PAUSE_KEY_WIDTH,str(entry))
		assert(guide_font.get_string_size(entry[1],HORIZONTAL_ALIGNMENT_LEFT,-1,pause.PAUSE_GUIDE_FONT_SIZE).x < pause.PAUSE_COLUMN_WIDTH-pause.PAUSE_KEY_WIDTH-11)
	meadow._pause_menu._buttons.front().grab_focus()

	for i in 4: await _key(KEY_DOWN)
	await _key(KEY_ENTER)
	assert(paused and meadow._pause_menu._confirm_exit)
	await _key(KEY_ESCAPE)
	assert(paused and not meadow._pause_menu._confirm_exit)
	await _key(KEY_ESCAPE)
	assert(not paused and not meadow._pause_menu.visible)
	await _key(KEY_M)
	assert(meadow.hud.map_large)
	await _key(KEY_ESCAPE)
	assert(not meadow.hud.map_large and not paused)
	await _key(KEY_ESCAPE)
	for i in 4: await _key(KEY_DOWN)
	await _key(KEY_ENTER)
	await _key(KEY_DOWN)
	await _key(KEY_ENTER)
	await _frames(3)
	assert(not paused and current_scene.scene_file_path == TITLE)
	print("PASS title, pause card air, actual stage fit, keyboard focus, pause isolation, map, resume and exit ",root.size)
	quit()
