extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Prefs=preload("res://scripts/meadows/meadow_display_preferences.gd")
var host:Node
var w:Node
var hz:=60
func _initialize():call_deferred("_test")
func ticks(n:int):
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
func place(p:Vector2)->bool:return Travel._place(w,w.actor,p,0.,w._entity_location(p))
func art()->String:return w.moon._sprite.texture.resource_path
func open_portrait()->bool:
	var p:Vector2=w.hud.screen(w.hud.anchor_for("PORTRAIT"))
	assert(w.hud.hit(p)=="PORTRAIT")
	motion(p)
	tap(KEY_H)
	return w._target=="PORTRAIT" and w.editor.visible
func align_portrait():
	if w._hud_portrait_reachable():return
	if not w.utility_artifacts.camera_locked:
		var ok:=false
		for point in [Vector2(1120,470),Vector2(1020,460),Vector2(940,460),Vector2(880,450),Vector2(900,520),Vector2(810,490)]:
			if place(point):ok=true;break
		assert(ok)
		await ticks(4)
		assert(w.utility_artifacts.configure_camera("LOCKED",""))
	var desired:Vector2=w.get_viewport().get_canvas_transform().affine_inverse()*(w.hud.screen(w.hud.anchor_for("PORTRAIT"))+Vector2(0,120))
	for dy in [0.,40.,80.,-40.,120.,160.,200.]:
		for dx in [0.,40.,-40.,80.,-80.]:
			if not place(desired+Vector2(dx,dy)):continue
			await ticks(3)
			if w._hud_portrait_reachable():return
	assert(false,str([desired,w.luna_screen(),w.cam.position]))
func choose(key:String):
	assert(open_portrait())
	w.editor.show_tab("Профиль")
	var control:=w.editor.controls.PROFILE as OptionButton
	assert(is_instance_valid(control))
	var idx:=-1
	for i in control.item_count:
		if control.get_item_text(i)==w.PlayerProfile.NAMES[key]:idx=i;break
	assert(idx>=0)
	control.select(idx)
	control.item_selected.emit(idx)
	for b:Node in w.editor.get_children():
		if b is Button and b.tooltip_text=="Сохранить" and not b.disabled:
			b.pressed.emit()
			assert(w._target.is_empty() and not w.editor.visible)
			return
	assert(false,"no save button")
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://qa_skin_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	Prefs.write_mode("WINDOWED",host.display_path)
	root.add_child(host)
	current_scene=host
	await ticks(12)
	w=host.world
	w.cam.position_smoothing_enabled=false
	assert(place(Vector2(540,480)))
	await ticks(3)
	assert(w.hud.activate_tool("wand"))
	assert(not w.qa_profile_enabled and not open_portrait())
	await align_portrait()
	assert(open_portrait() and not w.editor.entries.has("Профиль"))
	assert(not w.commit_target("PORTRAIT",{"PROFILE":"LUNA_CHIBI"}))
	w.close_target()
	# Only the explicit isolated editor fixture opens the candidate art.
	w.qa_profile_enabled=true
	assert(w.access.set_wand_mode("PLAYFUL"))
	assert(not open_portrait())
	assert(w.access.set_wand_mode("DEVELOPER"))
	var identity:Node=w.actor
	var count:int=w.entities.count_live()
	var original_pos:Vector2=identity.position
	var original_size:float=identity.body_size
	var objects:Array=w.backpack.items.duplicate()
	var wand:Dictionary=w.projection.snapshot().duplicate(true)
	var loadout:Array=w.magic.slots.duplicate()
	choose("LUNA_CHIBI")
	assert(w.active_character_key()=="LUNA_CHIBI" and w.actor==identity and w.entities.count_live()==count)
	assert(w.actor.position==original_pos and is_equal_approx(w.actor.body_size,original_size))
	assert(w.backpack.items==objects and w.projection.snapshot()==wand and w.magic.slots==loadout)
	await ticks(2)
	assert(art().contains("/chibi/hold/") and art().ends_with("-idle.webp") and w.moon._sprite.is_visible_in_tree() and not w.moon._luna_sprite.visible,art())
	w._present_equipped_art()
	assert(w.moon.has_hand_grip() and w._equipped_art.visible and w._equipped_art.texture!=null,str([w.moon.has_hand_grip(),w._equipped_art.visible,w.hud.active_tool(),w.fire.clock,w.actor.stowed,w.actor.has_passenger(),w._drag_id,w.moon._profile_visual._last_displayed]))
	var grip:Vector2=w.moon.right_hand_grip()
	assert(grip.is_finite() and grip.y<0.)
	assert(w.hud._portrait.resource_path.ends_with("portrait-chibi-illustrated.png"))
	assert(not w._casting_allowed() and not w.request_cast_at(w.luna_screen()+Vector2(70,0)) and not w._select_spell_slot(1))
	assert(w.hud.hit(w.hud.spell_center(0)).is_empty())
	w.utility_artifacts.configure_camera("FOLLOW","")
	assert(place(Vector2(540,480)))
	await ticks(3)
	var before:Vector2=w.actor.position
	w.set_test_input(Vector2.RIGHT)
	await ticks(ceili(hz*.3))
	assert(w.actor.position.distance_to(before)>4. and art().contains("/chibi/hold/") and art().contains("-walk-") and w.moon.has_hand_grip(),art())
	w.set_test_input(Vector2.ZERO)
	tap(KEY_SPACE)
	var airborne:=false
	for i in hz:
		await physics_frame
		await process_frame
		if not w.actor.motion.grounded:
			assert(art().contains("/chibi/hold/") and art().ends_with("-air.webp") and w.moon.has_hand_grip(),art())
			airborne=true;break
	assert(airborne)
	for i in hz*4:
		await physics_frame
		if w.actor.motion.grounded:break
	await ticks(ceili(hz*.25))
	assert(w.actor.motion.grounded and art().contains("/chibi/hold/") and art().ends_with("-idle.webp"))
	var snapshot:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w),"",true,true))
	assert(snapshot.hero_profile=="LUNA_CHIBI" and w.save_meadow_profile())
	var invalid:=snapshot.duplicate(true)
	invalid.hero_profile="INVENTED"
	assert(not w.restore_meadow_profile(invalid) and w.active_character_key()=="LUNA_CHIBI")
	w.qa_profile_enabled=false
	assert(not w.restore_meadow_profile(snapshot) and w.active_character_key()=="LUNA_CHIBI")
	w.qa_profile_enabled=true
	await align_portrait()
	choose("LUNA")
	assert(w.active_character_key()=="LUNA" and w.moon._sprite==w.moon._luna_sprite and w.moon._sprite.visible)
	assert(w.backpack.items==objects and w.magic.slots==loadout)
	assert(w.restore_meadow_profile(snapshot))
	await ticks(2)
	assert(w.active_character_key()=="LUNA_CHIBI" and art().contains("/chibi/hold/") and art().ends_with("-idle.webp"))
	# A real hosted reload keeps the isolated fixture authorization, not a
	# global flag or a new ordinary save. The visual key persists on disk.
	assert(Profile.load_scene(w,host.profile_path))
	host=current_scene
	w=host.world
	await ticks(3)
	assert(w.qa_profile_enabled and w.active_character_key()=="LUNA_CHIBI" and art().contains("/chibi/hold/") and art().ends_with("-idle.webp"))
	# The shared historical snapshot must carry the profile too. Take a
	# checkpoint with Chibi, then choose Luna and perform the ordinary time
	# button's forward/rewind transaction through genuine input.
	await align_portrait()
	w.world_history.reset()
	await ticks(ceili(hz*.1))
	choose("LUNA")
	assert(w.hud.activate_tool("time-button"))
	w.utility_artifacts.time_direction="FORWARD"
	w.utility_artifacts.time_forward.qa_disable_episodes=true
	assert(w.world_clock.set_pace_scale(4.))
	motion(w.hud.tool_center())
	tap(KEY_E)
	assert(w.utility_artifacts.time_forward.active())
	while w.utility_artifacts.time_forward.active():await physics_frame
	assert(w.utility_artifacts.time_forward.last_result=="COMPLETED")
	assert(w.world_clock.set_pace_scale(1.))
	w.utility_artifacts.time_direction="REWIND"
	tap(KEY_E)
	for i in 12:
		await process_frame
		if host!=current_scene:break
	assert(host!=current_scene)
	host=current_scene
	w=host.world
	assert(w.active_character_key()=="LUNA_CHIBI" and w.qa_profile_enabled)
	var legacy:=snapshot.duplicate(true)
	legacy.erase("hero_profile")
	assert(w.restore_meadow_profile(legacy) and w.active_character_key()=="LUNA")
	print("PASS real protected profile fixture: same traveler/inventory/wand, genuine Chibi rendered locomotion, spells disabled, disk save/legacy/denials/forward/rewind ",hz," ",root.size)
	quit()
