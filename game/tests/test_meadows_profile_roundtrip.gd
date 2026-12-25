extends "res://tests/test_meadows_notebook.gd"
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Store=preload("res://scripts/runtime2d/save_store_2d.gd")
const Door=preload("res://scripts/meadows/meadow_luna_door.gd")
const GIANT=preload("res://scripts/meadows/meadow_parameters.gd").GIANT_SIZE
var path: String="user://meadows_full_test_%d.json"%OS.get_process_id()

func _move(body:Node,p:Vector2):
	body.position=p
	body.motion.reset_on_surface(p,0)
	body._sync_projection()

func _frames(n:int):
	for i in n: await physics_frame
	await process_frame

func _menu_button(w:Node,label:String):
	var hits: Array=w._pause_menu._buttons.filter(func(b):return b.text==label)
	assert(hits.size()==1)
	hits[0].pressed.emit()
	await process_frame
	if label=="Загрузить" and w._pause_menu._confirm_load:
		w._pause_menu._buttons[1].pressed.emit()
		await process_frame

func _test():
	root.size=Vector2i(1280,800)
	var w=Entry.instantiate()
	w.profile_path=path
	root.add_child(w)
	current_scene=w
	await _frames(4)
	var u=w.utility_artifacts
	var f=w._fox
	var luna=w.actor
	_move(f,Vector2(550,390))
	_move(luna,Vector2(793,395))
	assert(f.set_parameter("behavior_mode","IDLE") and f.set_parameter("ai_enabled",false))
	assert(f.set_parameter("size",GIANT))
	assert(f.set_parameter("max_health",135))
	assert(f.record.set_parameter("health",71))
	assert(w._fox_cel.set_coat_palette(&"glacier"))
	f.set_meta("meadow_arcade_dials",{"size":{"dial":"10000000000000000000000000","actual":GIANT}})
	var book=w.notebook
	assert(w.hud.activate_tool("laptop"))
	_key(w,KEY_ENTER)
	await _button(book,"new")
	await _button(book,"code")
	book._code.text="NAME \"Возвращение\"\nBIND FOX = %s\nON NOTEBOOK\nWHEN LUNA.JUMP\n    FOX.MOVE_SPEED = 1.3\nEND\n"%JSON.stringify(f.entity_id)
	await _button(book,"done")
	assert(book.mode=="edit")
	await _button(book,"install")
	_key(w,KEY_ESCAPE)
	assert(book.installed.size()==1)
	# Exercise the real finite transfer into stamp slot. It remains reserved
	# while the creature is stored, never recreated as permanent glow.
	var lamp=u.reality_stamp.lamp
	assert(u.module_bank.move_instance(luna.entity_id,lamp.entity_id,"MEADOWS_LAMP_GLOW",true))
	assert(u.reality_stamp.load_template("MEADOWS_LAMP_GLOW"))
	assert(w.hud.activate_tool("stamp"))
	_move(luna,Vector2(760,395))
	# Stamp uses reach to center and is tested separately; use normal reach
	# with the giant's near edge before capture if the body size permits.
	if not u.reality_stamp.apply(f):
		assert(f.set_parameter("size",2.0))
		_move(luna,Vector2(680,395))
		assert(u.reality_stamp.apply(f))
		_move(luna,Vector2(793,395))
		assert(f.set_parameter("size",GIANT))
	f.set_meta(u.TAMA_CARE,Vector2(.92,.31))
	assert(w.hud.activate_tool("tamagotchi"))
	w.cam.position_smoothing_enabled=false
	w._update_camera()
	w.cam.force_update_scroll()
	await _frames(4)
	assert(u.capsule.use(root.get_canvas_transform()*f.global_position))
	await _frames(100)
	assert(u.capsule.occupied() and u.capsule.body==f)
	assert(w.create_meadow_consumable("BREWED_VIAL_1","ALC-R12",luna.position,0,2)!=null)
	u.brewing.learned["ALC-R12"]=true
	u.brewing._serial=1
	w.remote.created=2
	w.remote._seen_props["DONUT"]=true
	assert(w._place_showcase_tool("compass",Vector2(710,450),0))
	await _frames(45)
	assert(w.diary.model.record("LUNA","MEADOWS_FIRST_FOX",900) or w.diary.model.has("LUNA","MEADOWS_FIRST_FOX"))
	w.world_clock.set_time_of_day(1111)
	w.world_clock.set_mode("SLOW")
	w.mana=47.0
	w._pause_meadows()
	assert(paused)
	await _menu_button(w,"Сохранить")
	assert(w._pause_menu._status=="Сохранено")
	var first:=Store.new().read_snapshot(path)
	assert(first.capsule==f.entity_id and first.marks.size()==1 and first.scripts.installed.size()==1)
	# Two writes create an independent backup; damage the primary with a
	# duplicate module and require the backup to win without duplicating.
	w.mana=12.0
	await _menu_button(w,"Сохранить")
	var corrupt:=Store.new().read_snapshot(path)
	for row in corrupt.world.entities:
		if row.id==lamp.entity_id:
			row.components={"ABILITY_SET":{"instances":{"MEADOWS_LAMP_GLOW":{"ability_id":"GLOW","enabled":true,"protected":false}}}}
	var file:=FileAccess.open(path,FileAccess.WRITE)
	file.store_string(JSON.stringify(corrupt))
	file.close()
	await _menu_button(w,"Загрузить")
	w=current_scene
	assert(not paused and absf(w.mana-47.0)<1.0, "Restored mana %s" % w.mana)
	u=w.utility_artifacts
	f=w._fox
	luna=w.actor
	assert(u.capsule.occupied() and u.capsule.body==f and f.stowed and f.body_size==GIANT)
	assert(f.get_parameter("health")==71 and f.get_parameter("max_health")==135)
	assert(w._fox_cel.coat_palette==&"glacier")
	assert(f.get_meta(u.TAMA_CARE).is_equal_approx(Vector2(.92,.31)))
	assert(f.get_meta("meadow_arcade_dials").size.dial=="10000000000000000000000000")
	assert(u.reality_stamp.current().id=="MEADOWS_LAMP_GLOW" and u.reality_stamp.marks.has(f.entity_id))
	assert(not u.reality_stamp.lamp.has_active_ability("GLOW") and f.temporary_ability=="GLOW")
	assert(w.notebook.installed.size()==1 and u.brewing._serial==1 and w.remote.created==2)
	assert(w._inventory_bodies["BREWED_VIAL_1"].food_effects.size()==2)
	assert(not w.tool_is_carried("compass") and w.diary.model.has("LUNA","MEADOWS_FIRST_FOX"))
	assert(Store.new().read_snapshot(path).mana==47.0)
	# Release the exact saved body, not a reconstruction from a species preset.
	assert(w.hud.activate_tool("tamagotchi"))
	w.cam.position_smoothing_enabled=false
	w._update_camera()
	w.cam.force_update_scroll()
	await _frames(3)
	var foot:=Vector2(550,390)
	assert(u.capsule.use(root.get_canvas_transform()*foot))
	await _frames(100)
	assert(not u.capsule.occupied() and w._fox==f and not f.stowed)
	luna.jump()
	await _frames(2)
	assert(is_equal_approx(f.get_parameter("speed"),1.3))
	await _frames(90)
	assert(f.set_parameter("size",1.0))
	_move(f,Vector2(850,440))
	_move(luna,Vector2(591,444))
	assert(w.hud.activate_tool(Door.ID))
	assert(w._place_showcase_tool(Door.ID,Vector2(668,455),0))
	# The persisted SLOW clock also slows the physical door emergence.
	var threshold = w._showcase_ground[Door.ID]["appearance"]
	assert(not threshold.ready_to_use())
	for i in 180:
		if threshold.ready_to_use(): break
		await physics_frame
	assert(threshold.ready_to_use(), "A door in slow time must still complete its physical emergence")
	assert(w.luna_door.enter())
	await _frames(40)
	assert(w.luna_door.in_room)
	var room_pos:Vector2=luna.position+Vector2(35,0)
	_move(luna,room_pos)
	luna.jump()
	await _frames(3)
	var room_height:float=luna.motion.elevation
	assert(room_height>0)
	w._pause_meadows()
	await _menu_button(w,"Сохранить")
	assert(w._pause_menu._status=="Сохранено")
	await _menu_button(w,"Загрузить")
	w=current_scene
	assert(w.luna_door.in_room and w.actor.position.distance_to(room_pos)<1)
	assert(not w.actor.motion.grounded and w.actor.motion.elevation>=room_height-1)
	assert(w.luna_door.leave(true))
	await _frames(40)
	assert(not w.luna_door.running() and w.actor.position.distance_to(Vector2(591,444))<2)
	assert(not w.tool_is_carried(Door.ID))
	# Return through the real title's Continue button, using a private test
	# path rather than touching the player's actual profile.
	w._pause_meadows()
	await _menu_button(w,"Сохранить")
	assert(w._pause_menu._status=="Сохранено")
	w._resume_meadows()
	var title=load("res://scenes/meadows/alpha_title.tscn").instantiate()
	title.profile_path=path
	root.add_child(title)
	current_scene=title
	w.queue_free()
	await process_frame
	var menu=title.get_child(0)
	assert(menu.has_profile and menu._buttons[0].text=="Продолжить")
	menu._buttons[0].pressed.emit()
	await process_frame
	var session := current_scene
	assert(session!=title and session.scene_file_path=="res://scenes/meadows/meadow_session.tscn")
	w=session.world
	assert(not w.luna_door.running() and w.actor.position.distance_to(Vector2(591,444))<2)
	var reserve:=Store.new()._read_file(path+".bak")
	var malformed:=Store.new().read_snapshot(path)
	malformed.version=123
	var damaged:=FileAccess.open(path,FileAccess.WRITE)
	damaged.store_string(JSON.stringify(malformed))
	damaged.close()
	w._pause_meadows()
	await _menu_button(w,"Сохранить")
	assert(w._pause_menu._status=="Сохранено")
	assert(Store.new()._read_file(path+".bak")==reserve)
	w._resume_meadows()
	# No viable profile: never discard the active game.
	var active=current_scene
	for name in [path,path+".bak"]:
		var broken:=FileAccess.open(name,FileAccess.WRITE)
		broken.store_string("{")
		broken.close()
	w._pause_meadows()
	await _menu_button(w,"Загрузить")
	assert(paused and current_scene==active and w._pause_menu.visible)
	w._resume_meadows()
	active.queue_free()
	await process_frame
	for name in [path,path+".bak"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(name))
	print("MEADOWS PROFILE FULL: menu save/backup/load, giant pet, stamp, notebook, recipes, tools, room and failed load")
	quit()
