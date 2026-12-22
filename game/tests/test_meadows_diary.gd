extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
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
	b.motion.reset_on_surface(p,0)
func _test():
	root.size=Vector2i(1280,800)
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
	print("MEADOWS DIARY OK: true arrival + first visible fox, no repeats, isolated author, JSON roundtrip, ESC and world frozen")
	m.queue_free()
	await process_frame
	quit(0)
