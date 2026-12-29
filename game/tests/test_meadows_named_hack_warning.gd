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
func check_card(key:String)->bool:
	var card:Panel=w.editor._detached_reaction
	if not is_instance_valid(card) or not card.is_visible_in_tree() or card.get_parent()==w.editor or card.mouse_filter!=Control.MOUSE_FILTER_IGNORE:return false
	var labels:Array[String]=[]
	var hd:=false
	var wanted:="yuki/03-stern.webp" if key=="yuki" else "oni/02-stern.webp"
	for child:Node in card.get_children():
		if child is Label:labels.append(child.text)
		if child is TextureRect and child.texture!=null and child.texture.resource_path.ends_with(wanted):hd=true
	var palette:Array=preload("res://ui/meadows_slice/meadow_dialogue_portraits.gd").COLORS[key.to_upper()]
	if card.get_theme_stylebox("panel").bg_color!=Color(palette[0]) or card.get_theme_stylebox("panel").border_color!=Color(palette[1]) or not hd:return false
	return Registry.NAMES[key].to_upper() in labels and Registry.DELETE_LINES[key] in labels and w.get_viewport_rect().encloses(card.get_global_rect())
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://named_warning_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.25)
	w=host.world
	assert(place(w.actor,Vector2(280,440)) and place(w._fox,Vector2(540,575)))
	assert(w._fox.set_parameter("ai_enabled",false) and w.hud.activate_tool("wand"))
	var y:Node=w.spawn_named_hero("yuki",Vector2(395,440),0.,Registry.base_id("yuki"))
	var o:Node=w.spawn_named_hero("oni",Vector2(780,435),0.,Registry.base_id("oni"))
	assert(is_instance_valid(y) and is_instance_valid(o))
	for b:Node in [y,o]:
		b.walk_remaining=3.
		b.walk_heading=Vector2.ZERO
	await frames(.15)
	var count:int=w.entities.count_live()
	assert(open_editor(y))
	w.editor.show_tab("Физика")
	# A staged change is not committed when the target dismisses the window.
	w.editor.pending["size"]="2.7"
	await frames(.1)
	assert(footer("Удалить"))
	assert(not w.editor.visible and w._target.is_empty() and w.pause_world.mode.is_empty() and w.entities.count_live()==count)
	assert(check_card("yuki") and y.hack_warning_remaining>0. and is_equal_approx(y.body_size,1.))
	await frames(.12)
	var ya:Node=y.get_meta(&"named_hero_visual")
	assert(ya._sprite.texture.resource_path.ends_with("/yuki/warning/east.webp") and ya._sprite.flip_h and ya.registered_foot().distance_to(Vector2(0,-y.motion.elevation))<.01)
	assert(w.world_clock.set_pace_scale(0.))
	var stop:float=y.hack_warning_remaining
	await frames(.3)
	assert(is_equal_approx(y.hack_warning_remaining,stop))
	var saved:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w),"",true,true))
	assert(w.restore_meadow_profile(saved) and not is_instance_valid(w.editor._detached_reaction))
	y=w.entities.get_entity(Registry.base_id("yuki"))
	o=w.entities.get_entity(Registry.base_id("oni"))
	assert(is_equal_approx(y.hack_warning_remaining,stop))
	assert(w.world_clock.set_pace_scale(1.))
	await frames(.08)
	assert(y.get_meta(&"named_hero_visual")._sprite.texture.resource_path.ends_with("/yuki/warning/east.webp"))
	await frames(2.)
	assert(y.hack_warning_remaining<=0. and not y.get_meta(&"named_hero_visual")._sprite.texture.resource_path.contains("/warning/"))
	assert(place(w.actor,Vector2(650,530)) and place(o,Vector2(650,420)))
	o.walk_remaining=3.
	o.walk_heading=Vector2.ZERO
	await frames(.1)
	assert(open_editor(o))
	assert(not is_instance_valid(w.editor._detached_reaction))
	assert(footer("Удалить") and not w.editor.visible and check_card("oni"))
	await frames(.14)
	var oa:Node=o.get_meta(&"named_hero_visual")
	assert(oa._sprite.texture.resource_path.ends_with("/oni/warning/south.webp") and not oa._sprite.flip_h and oa.registered_foot().distance_to(Vector2(0,-o.motion.elevation))<.01)
	assert(w.entities.count_live()==count and o.get_parameter("alive") and o.get_parameter("ai_enabled"))
	await frames(3.2)
	assert(not is_instance_valid(w.editor._detached_reaction) and o.hack_warning_remaining<=0.)
	assert(open_editor(o))
	assert(w.commit_target(o.entity_id,{"size":1.1}) and is_equal_approx(o.body_size,1.1))
	print("PASS Oni/Yuki actual warning interruption: protected real entities, still-readable HUD line, registered stern poses, STOP/save restore, expiry and ordinary safe edit ",hz," ",root.size)
	quit()
