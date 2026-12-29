extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Prefs=preload("res://scripts/meadows/meadow_display_preferences.gd")
var host:Node
var w:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func outer(p:Vector2)->Vector2:return host.frame.position+p*host.frame.size/Vector2(host.game_viewport.size)
func motion(p:Vector2):
	var e:=InputEventMouseMotion.new()
	e.position=outer(p)
	root.push_input(e,true)
func tap(code:Key):
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.pressed=down
		e.keycode=code
		e.physical_keycode=code
		root.push_input(e,true)
func click(p:Vector2):
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.position=outer(p)
		e.pressed=down
		e.button_index=MOUSE_BUTTON_LEFT
		root.push_input(e,true)
func center(id:String)->Vector2:return w.hud.map_rect().get_center() if id=="MINIMAP" else w.hud.screen(w.hud.anchor_for(id))
func hack(id:String)->bool:
	var p:=center(id)
	assert(w.hud.hit(p)==id,str([id,p,w.hud.hit(p)]))
	motion(p)
	tap(KEY_H)
	return w._target==id and w.editor.visible
func save_slider(field:String,value:float):
	var slider:=w.editor.controls[field] as HSlider
	assert(is_instance_valid(slider))
	slider.value=value
	for b:Node in w.editor.get_children():
		if b is Button and b.tooltip_text=="Сохранить" and not b.disabled:
			b.pressed.emit()
			assert(w._target.is_empty() and not w.editor.visible)
			return
	assert(false,"no save button")
func place(p:Vector2)->bool:return Travel._place(w,w.actor,p,0.,w._entity_location(p))
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://hud_hack_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	Prefs.write_mode("WINDOWED",host.display_path)
	root.add_child(host)
	current_scene=host
	await frames(12)
	w=host.world
	w.cam.position_smoothing_enabled=false
	assert(place(Vector2(540,480)))
	await frames(3)
	assert(w.hud.activate_tool("wand") and w.window_limit)
	var count:int=w.entities.count_live()
	for id in ["HEALTH","MANA","STAMINA","MINIMAP","PORTRAIT"]:
		assert(not hack(id) and w._target.is_empty())
	# Ordinary clicks keep UI intent even when the advanced cursor is enabled.
	click(center("MINIMAP"))
	assert(w.hud.map_large and w._target.is_empty())
	tap(KEY_ESCAPE)
	assert(not w.hud.map_large)
	motion(w.luna_screen())
	tap(KEY_H)
	assert(w._target=="PLAYER_CURSOR")
	assert(w.commit_target("PLAYER_CURSOR",{"WINDOW_LIMIT":false}))
	assert(not w.window_limit)
	w.actor.take_nonlethal_damage(25)
	assert(hack("HEALTH"))
	assert(not w.commit_target("HEALTH",{"health":150}))
	save_slider("max_health",150)
	assert(w.actor.get_parameter("health")==75 and w.actor.get_parameter("max_health")==150)
	assert(hack("MANA"))
	assert(not w.commit_target("MANA",{"MANA":101}))
	save_slider("MANA",53)
	assert(is_equal_approx(w.mana,53.))
	assert(hack("STAMINA"))
	save_slider("STAMINA",41)
	assert(is_equal_approx(w.stamina,41.))
	var prior:Vector2=w.hud.map_rect().size
	assert(hack("MINIMAP"))
	save_slider("ZOOM",3)
	assert(w.hud.zoom_steps==3 and w.hud.map_rect().size.x>prior.x)
	assert(not hack("PORTRAIT"))
	# Rights are re-evaluated on the physical input path; no target behind
	# UI is accidentally hacked, no HUD entity is spawned.
	assert(w.access.set_wand_mode("PLAYFUL"))
	assert(not hack("HEALTH") and not hack("MINIMAP"))
	assert(w.access.set_wand_mode("DEVELOPER"))
	assert(w.entities.count_live()==count)
	var snapshot:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w),"",true,true))
	assert(hack("MINIMAP"))
	save_slider("ZOOM",1)
	assert(w.restore_meadow_profile(snapshot) and w.hud.zoom_steps==3 and not w.window_limit)
	assert(w.actor.get_parameter("health")==75 and w.actor.get_parameter("max_health")==150)
	assert(is_equal_approx(w.mana,53.) and is_equal_approx(w.stamina,41.))
	# Physically align with the fixed camera frame, using an ordinary grounded
	# body and the actual rendered portrait. The same H gesture must open.
	var anchor_ok:=false
	for point in [Vector2(1120,470),Vector2(1020,460),Vector2(940,460),Vector2(880,450),Vector2(900,520),Vector2(810,490)]:
		if place(point):
			anchor_ok=true
			break
	assert(anchor_ok)
	await frames(4)
	assert(w.utility_artifacts.configure_camera("LOCKED",""))
	var center_hud:Vector2=center("PORTRAIT")
	var desired:Vector2=w.get_viewport().get_canvas_transform().affine_inverse()*(center_hud+Vector2(0,120))
	var reached:=false
	for dy in [0.,40.,80.,-40.,120.,160.,200.]:
		for dx in [0.,40.,-40.,80.,-80.]:
			if not place(desired+Vector2(dx,dy)):continue
			await frames(3)
			if w._hud_portrait_reachable():
				reached=true
				break
		if reached:break
	assert(reached,str([desired,w.luna_screen(),w.cam.position]))
	assert(hack("PORTRAIT"))
	assert(w.editor.entries.has("Физика") and not w.editor.entries["Разум"].any(func(spec):return spec.id=="see_invisible"))
	w.close_target()
	assert(w.entities.count_live()==count)
	print("PASS real protected HUD hack: actual H input, cursor/portrait reach, rights, real health/mana/stamina/map, ordinary clicks, no HUD entity, restore ",hz," ",root.size)
	quit()
