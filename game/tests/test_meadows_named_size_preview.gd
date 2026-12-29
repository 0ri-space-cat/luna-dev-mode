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
func set_dial(value:String):
	var slider:=w.editor.controls["size"] as HSlider
	var field:=slider.get_parent().get_node("ValueInput") as LineEdit
	field.text=value
	field.text_changed.emit(value)
func footer(label:String)->bool:
	for node:Node in w.editor.get_children():
		if node is Button and node.tooltip_text==label and not node.disabled:
			node.pressed.emit()
			return true
	return false
func projection_ok(b:Node,art:Node)->bool:
	var shown:float=w._shown_body_size(b)
	var unit:float=art._last_displayed.base_unit*shown
	return is_equal_approx(art._sprite.scale.x,unit) and is_equal_approx(art._shadow.scale.x,art._shadow_base.x*shown) and art.registered_foot().distance_to(Vector2(0,-b.motion.elevation))<.015
func exercise(b:Node,growing:bool):
	var art:Node=b.get_meta(&"named_hero_visual")
	var before:float=b.body_size
	var radius:float=b.foot_radius()
	assert(open_editor(b))
	w.editor.show_tab("Физика")
	await frames(.15)
	var tex:Texture2D=art._sprite.texture
	var rect:Rect2=art._sprite.region_rect
	set_dial("2.7" if growing else "0.66")
	await frames(.07)
	assert(w._size_springs.has(b),str(w.editor.pending))
	var state:Dictionary=w._size_springs[b]
	var goal:float=state.spring.goal
	assert((goal>before)==growing and absf(float(state.shown)-before)>.005 and absf(float(state.shown)-goal)>.005)
	for i in ceili(.35*hz):
		await physics_frame
		await process_frame
		assert(is_equal_approx(b.body_size,before) and is_equal_approx(b.foot_radius(),radius))
		assert(art._sprite.texture==tex and art._sprite.region_rect==rect and projection_ok(b,art),str([state.shown,art._sprite.scale,art.registered_foot()]))
		assert(w._edit_size_outline.get_parent()==art._sprite and w._edit_size_outline.visible)
	# Cancelling a preview restores the true original dimension. No new
	# physical state, no original atlas change.
	w.close_target()
	await frames(.9)
	assert(not w._size_springs.has(b) and is_equal_approx(b.body_size,before) and projection_ok(b,art) and art._display_size<0.)
	assert(open_editor(b))
	w.editor.show_tab("Физика")
	set_dial("2.7" if growing else "0.66")
	await frames(.09)
	assert(w._size_springs.has(b))
	var target:float=w._size_springs[b].spring.goal
	var pre_commit:float=w._shown_body_size(b)
	assert(footer("Сохранить"))
	assert(not w.editor.visible and is_equal_approx(b.body_size,target) and not is_equal_approx(b.foot_radius(),radius))
	assert(absf(w._shown_body_size(b)-pre_commit)<.05)
	if growing:
		# An ordinary temporary size effect can arrive while a committed
		# spring is still settling, without changing its baseline.
		assert(b.can_apply_size_potion("SHRINK"))
		b.apply_size_potion("SHRINK",.35)
		await frames(.1)
		assert(b.body_size<target and is_equal_approx(float(b.get_parameter("size")),target) and projection_ok(b,art))
	await frames(.85)
	assert(not w._size_springs.has(b) and is_equal_approx(w._shown_body_size(b),target) and projection_ok(b,art) and art._display_size<0.)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://named_size_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.25)
	w=host.world
	assert(place(w.actor,Vector2(280,440)) and place(w._fox,Vector2(540,575)))
	assert(w._fox.set_parameter("ai_enabled",false))
	assert(w.hud.activate_tool("wand"))
	var miya:Node=w.spawn_named_hero("miya",Vector2(395,440),0.,Registry.base_id("miya"))
	var oni:Node=w.spawn_named_hero("oni",Vector2(780,435),0.,Registry.base_id("oni"))
	assert(is_instance_valid(miya) and is_instance_valid(oni))
	miya.walk_remaining=3.
	miya.walk_heading=Vector2.ZERO
	oni.walk_remaining=3.
	oni.walk_heading=Vector2.ZERO
	await frames(.15)
	await exercise(miya,true)
	assert(place(w.actor,Vector2(650,435)) and place(oni,Vector2(780,435)))
	oni.walk_remaining=3.
	oni.walk_heading=Vector2.ZERO
	await frames(.12)
	await exercise(oni,false)
	# Save immediately after a new commit, while the cosmetic spring is
	# still alive. The profile restores the authoritative size, not a stale
	# visual draft or a reference to the removed body.
	assert(open_editor(oni))
	w.editor.show_tab("Физика")
	set_dial("1.1")
	await frames(.08)
	assert(footer("Сохранить") and w._size_springs.has(oni))
	var miya_size:float=miya.body_size
	var oni_size:float=oni.body_size
	var saved:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w),"",true,true))
	assert(w.restore_meadow_profile(saved))
	miya=w.entities.get_entity(Registry.base_id("miya"))
	oni=w.entities.get_entity(Registry.base_id("oni"))
	await frames(.1)
	assert(is_equal_approx(miya.body_size,miya_size) and is_equal_approx(oni.body_size,oni_size))
	assert(projection_ok(miya,miya.get_meta(&"named_hero_visual")) and projection_ok(oni,oni.get_meta(&"named_hero_visual")) and w._size_springs.is_empty())
	print("PASS named hero size preview: real Miya and Oni editor, same illustrated cel and outline, grounded foot and shadow, visual-only draft, cancel, physical commit, smooth continuation, temporary size effect and profile ",hz," ",root.size)
	quit()
