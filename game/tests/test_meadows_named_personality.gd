extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Registry=preload("res://scripts/meadows/meadow_named_heroes.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
var host:Node
var w:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(seconds:float):
	for i in ceili(seconds*hz):await physics_frame
	await process_frame
func place(b:Node,p:Vector2)->bool:
	return Travel._place(w,b,p,0.,w._entity_location(p))
func open_editor(b:Node)->bool:
	var rect:Rect2=w._hack_pick_rect(b)
	var p:=Vector2.INF
	for v:Vector2 in [Vector2(.5,.5),Vector2(.5,.7),Vector2(.5,.85),Vector2(.4,.55),Vector2(.6,.55)]:
		var candidate:=rect.position+rect.size*v
		if w._pick_ordinary_item(candidate)==b:
			p=candidate
			break
	if not p.is_finite():return false
	for down in [true,false]:
		var click:=InputEventMouseButton.new()
		click.position=p
		click.button_index=MOUSE_BUTTON_LEFT
		click.pressed=down
		root.push_input(click,true)
	return w.editor.visible and w._target==b.entity_id
func footer(label:String)->bool:
	for node:Node in w.editor.get_children():
		if node is Button and node.tooltip_text==label and not node.disabled:
			node.pressed.emit()
			return true
	return false
func dial(key:String,value:String):
	var slider:=w.editor.controls[key] as HSlider
	var field:=slider.get_parent().get_node("ValueInput") as LineEdit
	field.text=value
	field.text_changed.emit(value)
func art(b:Node)->Node:return b.get_meta(&"named_hero_visual")
func file(b:Node)->String:return art(b)._sprite.texture.resource_path
func settle(b:Node):
	b.walk_remaining=3.
	b.walk_heading=Vector2.ZERO
func exercise(id:String,body:Node,face:String,mirror:bool):
	var before:float=body.body_size
	assert(open_editor(body))
	w.editor.show_tab("Физика")
	dial("size","1.1")
	await frames(.08)
	assert(body.hack_warning_remaining<=0. and is_equal_approx(body.body_size,before))
	w.close_target()
	await frames(.8)
	assert(body.hack_warning_remaining<=0. and is_equal_approx(body.body_size,before))
	assert(open_editor(body))
	w.editor.show_tab("Физика")
	dial("size","1.1")
	await frames(.08)
	assert(footer("Сохранить") and not w.editor.visible and is_equal_approx(body.body_size,1.1))
	assert(body.hack_warning_remaining>0.)
	await frames(.08)
	var seen:Dictionary={}
	assert(w.world_clock.set_pace_scale(0.))
	var stop:float=body.hack_warning_remaining
	await frames(.2)
	assert(is_equal_approx(body.hack_warning_remaining,stop))
	assert(file(body).contains("/reaction/") and art(body)._sprite.flip_h==mirror)
	var saved:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w),"",true,true))
	var forged:=saved.duplicate(true)
	for row:Dictionary in forged.world.entities:
		if row.id==id:row.hero_walk.warning.remaining=1.5
	assert(not w.restore_meadow_profile(forged))
	assert(w.restore_meadow_profile(saved))
	body=w.entities.get_entity(id)
	assert(is_equal_approx(body.hack_warning_remaining,stop) and w.world_clock.set_pace_scale(1.))
	for i in hz*2:
		await physics_frame
		await process_frame
		if body.hack_warning_remaining<=0.:break
		var path:=file(body)
		assert(path.contains("/reaction/") and art(body).registered_foot().distance_to(Vector2(0,-body.motion.elevation))<.015)
		seen[path.get_file()]=true
	assert(seen.has(face+".webp") and seen.has(face+"_b.webp"),str(seen))
	assert(body.hack_warning_remaining<=0. and not file(body).contains("/reaction/") and is_equal_approx(body.body_size,1.1))
	# Saving the identical value is not a new character event.
	assert(open_editor(body))
	assert(w.commit_target(body.entity_id,{"size":1.1}))
	assert(body.hack_warning_remaining<=0.)
func tap(code:Key):
	for pressed:bool in [true,false]:
		var e:=InputEventKey.new()
		e.pressed=pressed
		e.keycode=code
		e.physical_keycode=code
		root.push_input(e,true)

func second_pose(id:String,position:Vector2,luna_position:Vector2,face:String,parameter:String,value:float):
	var body:Node=w.entities.get_entity(id)
	assert(place(body,position) and place(w.actor,luna_position))
	settle(body)
	await frames(.1)
	assert(open_editor(body) and w.commit_target(id,{parameter:value}))
	assert(body.hack_warning_remaining>0.)
	var found:Dictionary={}
	for i in hz*2:
		await physics_frame
		await process_frame
		if body.hack_warning_remaining<=0.:break
		assert(file(body).contains("/reaction/"))
		found[file(body).get_file()]=true
	assert(found.has(face+".webp") and found.has(face+"_b.webp"),str(found))

func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://named_personality_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.25)
	w=host.world
	assert(place(w.actor,Vector2(280,440)) and place(w._fox,Vector2(540,575)))
	assert(w._fox.set_parameter("ai_enabled",false) and w.hud.activate_tool("wand"))
	var ori:Node=w.spawn_named_hero("ori",Vector2(395,440),0.,Registry.base_id("ori"))
	var toffi:Node=w.spawn_named_hero("toffi",Vector2(680,440),0.,Registry.base_id("toffi"))
	var leya:Node=w.spawn_named_hero("leya",Vector2(890,425),0.,Registry.base_id("leya"))
	assert(is_instance_valid(ori) and is_instance_valid(toffi) and is_instance_valid(leya))
	for b:Node in [ori,toffi,leya]:settle(b)
	await frames(.1)
	var count:int=w.entities.count_live()
	assert(open_editor(ori) and footer("Удалить"))
	assert(w.editor.visible and w._target==ori.entity_id and w.editor._comment_line.text==Registry.DELETE_LINES.ori)
	assert(w.editor._comment_face.texture.resource_path.ends_with("ori/03-concerned.webp") and w.editor._comment_panel.get_theme_stylebox("panel").bg_color==Color("#304c5d"))
	assert(ori.hack_warning_remaining>0. and file(ori).ends_with("/ori/warning/east.webp") and art(ori)._sprite.flip_h)
	assert(w.commit_target(ori.entity_id,{"size":1.1}) and ori.hack_warning_remaining<=0.)
	assert(w.entities.count_live()==count and is_equal_approx(ori.body_size,1.1))
	await frames(.85)
	assert(place(w.actor,Vector2(550,440)) and place(toffi,Vector2(670,440)))
	settle(toffi)
	await frames(.1)
	await exercise(Registry.base_id("toffi"),toffi,"east",true)
	leya=w.entities.get_entity(Registry.base_id("leya"))
	assert(place(leya,Vector2(800,390)) and place(w.actor,Vector2(800,490)))
	settle(leya)
	await frames(.1)
	await exercise(Registry.base_id("leya"),leya,"south",false)
	assert(w.entities.count_live()==count)
	ori=w.entities.get_entity(Registry.base_id("ori"))
	assert(place(ori,Vector2(340,400)) and place(w.actor,Vector2(340,510)))
	settle(ori)
	await frames(.1)
	assert(open_editor(ori) and footer("Удалить") and w.editor.visible)
	assert(file(ori).ends_with("/ori/warning/south.webp") and not art(ori)._sprite.flip_h)
	w.close_target()
	await frames(1.8)
	await second_pose(Registry.base_id("toffi"),Vector2(620,395),Vector2(620,510),"south","mass",1.5)
	await second_pose(Registry.base_id("leya"),Vector2(870,425),Vector2(750,425),"east","speed",.8)
	# A real temporal jump uses the same profile stage, not UI-only timing.
	leya=w.entities.get_entity(Registry.base_id("leya"))
	assert(open_editor(leya) and w.commit_target(leya.entity_id,{"speed":1.1}))
	assert(leya.hack_warning_remaining>0.)
	w.world_history.reset()
	await frames(.1)
	assert(w.hud.activate_tool("time-button"))
	w.utility_artifacts.time_direction="FORWARD"
	w.utility_artifacts.time_forward.qa_disable_episodes=true
	assert(w.world_clock.set_pace_scale(4.))
	var e:=InputEventMouseMotion.new()
	e.position=w.hud.tool_center()
	root.push_input(e,true)
	tap(KEY_E)
	assert(w.utility_artifacts.time_forward.active())
	while w.utility_artifacts.time_forward.active():await physics_frame
	assert(w.utility_artifacts.time_forward.last_result=="COMPLETED" and leya.hack_warning_remaining<=0.)
	assert(w.world_clock.set_pace_scale(1.))
	w.utility_artifacts.time_direction="REWIND"
	tap(KEY_E)
	for i in 12:
		await process_frame
		if host!=current_scene:break
	assert(host!=current_scene)
	host=current_scene
	w=host.world
	leya=w.entities.get_entity(Registry.base_id("leya"))
	assert(leya.hack_warning_remaining>0. and w.entities.count_live()==count)
	print("PASS Ori distinct warning and Toffi/Leia safe physical reactions: no draft/no-op events, actual cels, anchored edited size, STOP, validated save and return ",hz," ",root.size)
	quit()
