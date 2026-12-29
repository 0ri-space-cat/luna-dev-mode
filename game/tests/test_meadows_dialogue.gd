extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Reg=preload("res://scripts/meadows/meadow_named_heroes.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Portraits=preload("res://ui/meadows_slice/meadow_dialogue_portraits.gd")
var w:Node
var host:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(seconds:float):
	for i in ceili(seconds*hz):await physics_frame
	await process_frame
func key(code:Key)->void:
	for pressed:bool in [true,false]:
		var e:=InputEventKey.new()
		e.pressed=pressed
		e.keycode=code
		e.physical_keycode=code
		root.push_input(e,true)
func screen_point(point:Vector2)->Vector2:return host.frame.position+point*host.frame.size/Vector2(host.game_viewport.size)
func aim(point:Vector2)->void:
	var e:=InputEventMouseMotion.new()
	e.position=screen_point(point)
	root.push_input(e,true)
func click(point:Vector2)->void:
	for pressed:bool in [true,false]:
		var e:=InputEventMouseButton.new()
		e.position=screen_point(point)
		e.pressed=pressed
		e.button_index=MOUSE_BUTTON_LEFT
		root.push_input(e,true)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://dialogue_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	await frames(.3)
	w=host.world
	var p:=Vector2(470.,420.)
	assert(Travel._place(w,w.actor,p,0.,w._entity_location(p)))
	var id:=Reg.base_id("yuki")
	var b:Node=w.spawn_named_hero("yuki",p+Vector2(50.,0.),0.,id)
	assert(is_instance_valid(b))
	b.walk_remaining=4.
	b.walk_heading=Vector2.ZERO
	await frames(.15)
	var d:Node=w.dialogue
	# Existing authored line bank, plus an explicitly isolated regression
	# script (not placed in an ordinary campaign or shown as a default).
	var rows:Array=[
		{"speaker":"YUKI","emotion":"stern","text":Reg.DELETE_LINES.yuki},
		{"speaker":"LUNA","emotion":"thoughtful","text":"А, понятно. Проверю ещё раз."},
		{"speaker":"YUKI","emotion":"delighted","text":"Хи-хи!"},
		{"speaker":"ONI","emotion":"thoughtful","text":"Данные получены."},
		{"speaker":"ORI","emotion":"concerned","text":Reg.DELETE_LINES.ori},
		{"speaker":"TOFFI","emotion":"concerned","text":Reg.DELETE_LINES.toffi},
		{"speaker":"LEIA","emotion":"concerned","text":Reg.DELETE_LINES.leya},
		{"speaker":"MIA","emotion":"stern","text":Reg.DELETE_LINES.miya}]
	assert(not d.register_lines(id,[{"speaker":"YUKI","emotion":"unsupported","text":"X"}]))
	assert(not d.register_lines(id,[{"speaker":"MIA","emotion":"unsupported","text":"X"}]))
	assert(d.register_lines(id,rows))
	assert(w.hud.activate_tool("wand"))
	var target:Vector2=w._hack_pick_rect(b).get_center()
	aim(target)
	await frames(.06)
	assert(d.candidate(target)==id,str([target,w.actor.position,b.position,w.hud.hit(target)]))
	key(KEY_E)
	await frames(.18)
	assert(d.active() and w.pause_world.mode==w.Pause.DIALOGUE and d.line_index==0)
	assert(d._face.texture.resource_path.ends_with("yuki/03-stern.webp") and d._speaker.text=="Юки")
	assert(d._words.visible_characters>0 and not d.complete_text())
	var panel:Rect2=d._panel
	assert(w.get_viewport_rect().encloses(panel) and panel.encloses(Rect2(d._face.position,d._face.size)) and panel.encloses(Rect2(d._words.position,d._words.size)))
	var at:Vector2=w.actor.position
	var npc_at:Vector2=b.position
	var time:float=w.world_clock.precise_minute_of_day()
	var edge:int=d.edge_frame
	key(KEY_W)
	click(Vector2(50,40))
	var changed:=false
	for i in ceili(hz*.28):
		await physics_frame
		if d.edge_frame!=edge:changed=true
	await process_frame
	assert(d.active() and w.actor.position==at and b.position==npc_at and w.world_clock.precise_minute_of_day()==time and not w.click_walk.active and changed,str([d.active(),w.actor.position,at,b.position,npc_at,w.world_clock.precise_minute_of_day(),time,w.click_walk.active,edge,d.edge_frame,changed]))
	assert(d._panel==panel and not w.save_meadow_profile())
	# Click completes text without jumping over the current emotion.
	click(panel.get_center())
	assert(d.complete_text() and d.line_index==0)
	key(KEY_E)
	await frames(.06)
	assert(d.line_index==1 and d._face.texture.resource_path.ends_with("luna/03-thoughtful.webp") and d._speaker.text=="Луна")
	assert(d._back==Color(Portraits.COLORS.LUNA[0]))
	key(KEY_ENTER)
	key(KEY_ENTER)
	await frames(.04)
	assert(d.line_index==2 and d._face.texture.resource_path.ends_with("yuki/02-delighted.webp"))
	if not d.complete_text():key(KEY_ENTER)
	key(KEY_ENTER)
	await frames(.04)
	assert(d.line_index==3 and d._face.texture.resource_path.ends_with("oni/03-thoughtful.webp") and d._back==Color(Portraits.COLORS.ONI[0]))
	if not d.complete_text():key(KEY_ENTER)
	key(KEY_ENTER)
	await frames(.04)
	assert(d.line_index==4 and d._face.texture.resource_path.ends_with("ori/03-concerned.webp") and d._back==Color(Portraits.COLORS.ORI[0]))
	if not d.complete_text():key(KEY_ENTER)
	key(KEY_ENTER)
	await frames(.04)
	assert(d.line_index==5 and d._face.texture.resource_path.ends_with("toffi/03-concerned.webp") and d._speaker.text=="Тоффи" and d._back==Color(Portraits.COLORS.TOFFI[0]))
	for emotion:String in ["smile","delighted","concerned","thoughtful"]:
		var texture:=Portraits.expression("TOFFI",emotion)
		assert(texture!=null and texture.get_size()==Vector2(512,512))
	if not d.complete_text():key(KEY_ENTER)
	key(KEY_ENTER)
	await frames(.04)
	assert(d.line_index==6 and d._face.texture.resource_path.ends_with("leya/03-concerned.webp") and d._speaker.text=="Лея" and d._back==Color(Portraits.COLORS.LEIA[0]))
	for emotion:String in ["smile","delighted","concerned","thoughtful"]:
		var texture:=Portraits.expression("LEIA",emotion)
		assert(texture!=null and texture.get_size()==Vector2(512,512))
	if not d.complete_text():key(KEY_ENTER)
	key(KEY_ENTER)
	await frames(.04)
	assert(d.line_index==7 and d._face.texture.resource_path.ends_with("miya/03-stern.webp") and d._speaker.text=="Мия" and d._back==Color(Portraits.COLORS.MIA[0]))
	for emotion:String in ["smile","delighted","stern","thoughtful"]:
		var texture:=Portraits.expression("MIA",emotion)
		assert(texture!=null and texture.get_size()==Vector2(512,512))
	key(KEY_ESCAPE)
	await frames(.07)
	assert(not d.active() and w.pause_world.mode.is_empty())
	# Reopen, finish every line, and restore ordinary world controls.
	key(KEY_E)
	await frames(.06)
	assert(d.active())
	for i in 16:key(KEY_E)
	assert(not d.active() and w.pause_world.mode.is_empty())
	await frames(.1)
	assert(w.world_clock.precise_minute_of_day()>time)
	# Longer localized lines must still fit without portrait or name
	# movement, on both ordinary and compact game layouts.
	var long_text:String="Первое предложение должно читаться свободно. Второе проверяет перенос длинного русского текста. Третье нужно для того, чтобы вся реплика оставалась видимой на небольшом экране без обрезания."
	assert(d.register_lines(id,[{"speaker":"YUKI","emotion":"surprised","text":long_text}]))
	assert(d.begin(id))
	d.advance()
	await frames(.08)
	assert(d._panel.encloses(Rect2(d._words.position,d._words.size)) and d._panel.encloses(Rect2(d._face.position,d._face.size)))
	assert(d._words.get_line_count()*d._words.get_line_height()<=d._words.size.y+2.,str([d._words.get_line_count(),d._words.get_line_height(),d._words.size]))
	var outline:PackedVector2Array=d._contour(d._panel,0)
	var alt:PackedVector2Array=d._contour(d._panel,1)
	assert(outline.size()==alt.size() and outline!=alt)
	for i in outline.size():assert(outline[i].distance_to(alt[i])<3. and d._panel.grow(4.).has_point(alt[i]))
	key(KEY_ESCAPE)
	# Out-of-reach dialogue is not offered or opened.
	assert(Travel._place(w,w.actor,p+Vector2(-250,0),0.,w._entity_location(p+Vector2(-250,0))))
	assert(not d.begin(id))
	print("DIALOGUE PASS: real E routing and pause, typewriter, independent edges, seven illustrated banks, mouse/keyboard, safe exit ",hz," ",root.size)
	quit()
