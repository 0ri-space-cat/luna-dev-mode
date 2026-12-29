extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
const Geometry = preload("res://scripts/meadows/meadow_lake_geometry.gd")
const Lake = preload("res://scripts/meadows/meadow_duplication_lake.gd")
const Pair = preload("res://scripts/skeleton/wand_pair_2d.gd")
const Profile = preload("res://scripts/meadows/meadow_profile.gd")
const Model = preload("res://scripts/meadows/meadow_diary_model.gd")
var m
func _initialize(): call_deferred("_test")
func frames(n:int):
	for i in n: await physics_frame
	await process_frame
func click(p:Vector2):
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.position=p
		e.button_index=MOUSE_BUTTON_LEFT
		e.pressed=down
		root.push_input(e,true)
func key(k:Key):
	var e:=InputEventKey.new()
	e.pressed=true
	e.keycode=k
	e.physical_keycode=k
	root.push_input(e,true)
	e=InputEventKey.new()
	e.keycode=k
	e.physical_keycode=k
	root.push_input(e,true)
func move(b,p:Vector2):
	b.position=p
	b.location_id=m._entity_location(p)
	b.motion.reset_on_surface(p,0)
	b.velocity=Vector2.ZERO
	b._sync_projection()
func mouse(p:Vector2,button:MouseButton,down:bool):
	var e:=InputEventMouseButton.new()
	e.position=p
	e.button_index=button
	e.pressed=down
	root.push_input(e,true)
func screen(p:Vector2)->Vector2:
	return root.get_canvas_transform()*p
func topic_page(diary,topic:String)->Dictionary:
	for page in diary.model.entries("LUNA"):
		if page.topic==topic:return page
	return {}
func _test():
	root.size=Vector2i(1024,640) if "--qa-compact" in OS.get_cmdline_user_args() else Vector2i(1280,800)
	m=Entry.instantiate()
	root.add_child(m)
	await frames(9)
	var diary=m.diary
	assert(diary.model.entries("LUNA").size()==1)
	assert(diary.model.entries("YUKI").is_empty())
	var time: int = m.world_clock.minute_of_day()
	click(m.hud.diary_rect().get_center())
	assert(diary.opened and diary.panel.visible and not m.hud.visible)
	assert(m.pause_world.mode=="editor")
	assert(diary.panel._entries.size()==1)
	await frames(20)
	assert(m.world_clock.minute_of_day()==time)
	key(KEY_ESCAPE)
	assert(not diary.opened and m.hud.visible and m.pause_world.mode.is_empty())
	# The second entry must come from an actual near, visible fox.
	move(m.actor,Vector2(610,444))
	move(m._fox,Vector2(686,463))
	m._fox.set_parameter("behavior_mode","IDLE")
	m.cam.position_smoothing_enabled=false
	m.set_luna_eyes(false)
	await frames(10)
	assert(diary.model.entries("LUNA").size()==1)
	m.set_luna_eyes(true)
	await frames(10)
	assert(diary.model.entries("LUNA").size()==2)
	await frames(12)
	assert(diary.model.entries("LUNA").size()==2)
	click(m.hud.diary_rect().get_center())
	assert(diary.opened and diary.panel._entries.size()==2)
	await process_frame
	for c in diary.panel._copy.get_children():
		if c is Label and c.autowrap_mode != TextServer.AUTOWRAP_OFF:
			assert(c.get_minimum_size().y <= 196.0, "Text cannot occupy sticker area")
	var state:Dictionary=diary.model.snapshot()
	var model=Model.new()
	assert(model.restore(JSON.parse_string(JSON.stringify(state))))
	assert(model.entries("LUNA")==diary.model.entries("LUNA"))
	assert(not model.record("LUNA","MEADOWS_FIRST_FOX",0))
	var bad:=state.duplicate(true)
	bad.entries.append(bad.entries[0])
	assert(not model.restore(bad) and model.snapshot()==state)
	# GUI stays usable on both supported viewports.
	assert(not diary.panel._next.visible and not diary.panel._previous.visible)
	key(KEY_RIGHT)
	assert(diary.panel._spread==0)
	var pages: Array[Dictionary] = diary.model.entries("LUNA")
	pages.append(pages[0].duplicate(true)) # UI-only third-page fixture.
	diary.panel.present(pages)
	assert(diary.panel._spread==1 and diary.panel._previous.visible)
	key(KEY_LEFT)
	assert(diary.panel._spread==0 and diary.panel._next.visible)
	key(KEY_RIGHT)
	assert(diary.panel._spread==1)
	key(KEY_ESCAPE)
	assert(not diary.opened)
	# Knowledge events are observed in the real F6 scene, not seeded from a catalogue.
	var lake: Lake=m.duplication_lake
	var actor: Node=m.actor
	for event in ["LAKE_DISCOVERED","LAKE_FIRST_COPY","LAKE_COPY_ROAMS","LAKE_COPY_IMITATES","LAKE_WAND_DUPLICATED","LAKE_WAND_HACKED","SELF_REFLECTION_HACK"]:
		assert(not diary.model.has("LUNA",event))
	move(actor,Geometry.MEADOW_GATE-Vector2(45,0))
	m.set_luna_eyes(false)
	key(KEY_E)
	await frames(8)
	assert(lake.inside())
	assert(not diary.model.has("LUNA","LAKE_DISCOVERED"))
	m.set_luna_eyes(true)
	await frames(8)
	assert(diary.model.has("LUNA","LAKE_DISCOVERED"))
	assert(diary.model.entries("LUNA").size()==3)
	assert(topic_page(diary,"LAKE").paragraphs.size()==1)
	assert(topic_page(diary,"LAKE").title=="Озеро дубликатов")
	assert(topic_page(diary,"WAND_SECRETS").is_empty())
	var contact:=Geometry.deep_contact(Geometry.ART.position.x+650)
	move(actor,contact+Vector2(0,64))
	await frames(8)
	m.access.set_wand_mode("PLAYFUL")
	assert(m.hud.activate_tool("wand"))
	mouse(m.hud.tool_center(),MOUSE_BUTTON_LEFT,true)
	var motion:=InputEventMouseMotion.new()
	motion.position=screen(contact)
	motion.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion,true)
	for i in 40: await process_frame
	mouse(screen(contact),MOUSE_BUTTON_LEFT,false)
	await frames(4)
	assert(m.wand_pair.duplicate!=null and diary.model.has("LUNA","LAKE_WAND_DUPLICATED"))
	assert(diary.model.entries("LUNA").size()==4)
	assert(topic_page(diary,"WAND_SECRETS").paragraphs.size()==1)
	var second:Vector2=screen(m.wand_pair.duplicate.ground_position-Vector2(0,5))
	_hold_at(second,true)
	m._step_self_hack(1.0)
	_hold_at(second,false)
	assert(not diary.model.has("LUNA","LAKE_WAND_HACKED"))
	_hold_at(second,true)
	m._step_self_hack(3.21)
	_hold_at(second,false)
	assert(lake.modes[Pair.DUPLICATE]=="DEVELOPER" and diary.model.has("LUNA","LAKE_WAND_HACKED"))
	assert(diary.model.entries("LUNA").size()==4)
	assert(topic_page(diary,"WAND_SECRETS").paragraphs.size()==2)
	# Enter water, initially with eyes closed so the birth cannot auto-spoil the diary.
	m.set_luna_eyes(false)
	move(actor,contact)
	await frames(4)
	assert(is_instance_valid(m.entities.get_entity(Lake.LUNA_COPY)))
	assert(not diary.model.has("LUNA","LAKE_FIRST_COPY"))
	move(actor,contact+Vector2(0,64))
	await frames(int(Engine.physics_ticks_per_second*1.5))
	assert(not diary.model.has("LUNA","LAKE_FIRST_COPY"))
	m.set_luna_eyes(true)
	await frames(12)
	assert(diary.model.has("LUNA","LAKE_FIRST_COPY"))
	assert(diary.model.entries("LUNA").size()==4)
	assert(topic_page(diary,"LAKE").paragraphs.size()==2)
	# Autonomous actions, not merely the existence of the other body, qualify.
	for tick in int(Engine.physics_ticks_per_second*9):
		await physics_frame
		if diary.model.has("LUNA","LAKE_COPY_ROAMS"): break
	assert(diary.model.has("LUNA","LAKE_COPY_ROAMS"))
	assert(diary.model.entries("LUNA").size()==4)
	assert(topic_page(diary,"LAKE").paragraphs.size()==3)
	assert(not diary.model.has("LUNA","LAKE_COPY_IMITATES"))
	# Stand in real water until the naturally rare third copy chooses to watch/improvise.
	move(actor,contact)
	for tick in int(Engine.physics_ticks_per_second*20):
		await physics_frame
		if diary.model.has("LUNA","LAKE_COPY_IMITATES"): break
		if lake.clone_serial>=3 and Geometry.wet(actor.position):
			move(actor,contact+Vector2(0,82))
	assert(diary.model.has("LUNA","LAKE_COPY_IMITATES"),"rare visible imitation is recorded only when it actually moves")
	assert(diary.model.entries("LUNA").size()==4)
	assert(topic_page(diary,"LAKE").paragraphs.size()==4)
	assert(topic_page(diary,"LAKE").events==["LAKE_DISCOVERED","LAKE_FIRST_COPY","LAKE_COPY_ROAMS","LAKE_COPY_IMITATES"])
	var checkpoint:Dictionary=diary.model.snapshot()
	var topics_before: Array[Dictionary] = diary.model.entries("LUNA")
	await frames(16)
	assert(diary.model.snapshot()==checkpoint)
	# Exercise the actual full profile serialization path and old format remains valid.
	var profile:Dictionary=Profile.make(m)
	assert(profile.diary==checkpoint)
	assert(m.restore_meadow_profile(JSON.parse_string(JSON.stringify(profile))))
	await frames(5)
	assert(diary.model.snapshot()==checkpoint)
	assert(diary.model.entries("LUNA")==topics_before)
	assert(diary.model.entries("LUNA").size()==4)
	click(m.hud.diary_rect().get_center())
	assert(diary.opened)
	for page in range(ceili(diary.panel._entries.size()/2.0)):
		diary.panel._spread=page
		diary.panel._draw_spread()
		await process_frame
		for c in diary.panel._copy.get_children():
			if c is Label and c.autowrap_mode!=TextServer.AUTOWRAP_OFF:
				assert(c.get_theme_font_size("font_size")>=25,"Preserve readable handwriting")
				assert(c.position.y+c.get_minimum_size().y<=520.0,"Diary writing stays on paper")
				assert(c.size.y>=c.get_minimum_size().y)
				for other in diary.panel._copy.get_children():
					if c==other or not other is Label or other.autowrap_mode==TextServer.AUTOWRAP_OFF:continue
					assert(not Rect2(c.position,c.size).intersects(Rect2(other.position,other.size)),"Paragraphs do not overlap")
		var capture:=OS.get_environment("MEADOWS_DIARY_CAPTURE")
		if not capture.is_empty() and DisplayServer.get_name()!="headless":
			for i in 12: await process_frame
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_png(capture+"-"+str(page+1)+".png")==OK)
	key(KEY_ESCAPE)
	print("LAKE DIARY OK: grouped actual discoveries, 4 topics, 4 lake paragraphs, 2 wand paragraphs, no spoilers, profile roundtrip")
	print("MEADOWS DIARY OK: true arrival + first visible fox, no repeats, isolated author, JSON roundtrip, ESC and world frozen")
	m.queue_free()
	await process_frame
	quit(0)

func _hold_at(point:Vector2,down:bool)->void:
	var move:=InputEventMouseMotion.new()
	move.position=point
	root.push_input(move,true)
	var event:=InputEventKey.new()
	event.keycode=KEY_H
	event.physical_keycode=KEY_H
	event.pressed=down
	root.push_input(event,true)
