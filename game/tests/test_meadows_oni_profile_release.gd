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
func key(code:Key,down:bool):
	var e:=InputEventKey.new()
	e.pressed=down
	e.keycode=code
	e.physical_keycode=code
	root.push_input(e,true)
func tap(code:Key):
	for down in [true,false]:key(code,down)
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
const Bank=preload("res://scripts/meadows/meadow_hero_pose_bank.gd")
const Portraits=preload("res://ui/meadows_slice/meadow_dialogue_portraits.gd")
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	assert(Bank.ready_profile("ONI") and Bank.missing_profile_banks("ONI").is_empty())
	assert("ONI" in preload("res://scripts/meadows/meadow_player_profile.gd").available(true))
	host=Session.instantiate()
	# Isolated proof of the old explicit bank gate, not the public entry.
	host.profile_hacking_enabled=false
	host.profile_path="user://qa_oni_release_%d.json"%OS.get_process_id()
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
	assert(w.PlayerProfile.available(false)==["LUNA"] and not w.restore_player_profile_key("ORI") and not w.restore_player_profile_key("TOFFI") and not w.restore_player_profile_key("ONI") and not w.restore_player_profile_key("LUNA_CHIBI"))
	await align_portrait()
	assert(open_portrait() and not w.editor.entries.has("Профиль"))
	w.close_target()
	w.qa_profile_enabled=true
	assert("ORI" in w.PlayerProfile.available(true) and "TOFFI" in w.PlayerProfile.available(true) and "LEIA" in w.PlayerProfile.available(true) and "MIA" in w.PlayerProfile.available(true) and "YUKI" in w.PlayerProfile.available(true) and "ONI" in w.PlayerProfile.available(true) and "LUNA_CHIBI" not in w.PlayerProfile.available(true))
	var identity:Node=w.actor
	var count:int=w.entities.count_live()
	var original_pos:Vector2=w.actor.position
	var original_size:float=w.actor.body_size
	var objects:Array=w.backpack.items.duplicate()
	var wand:Dictionary=w.projection.snapshot().duplicate(true)
	var loadout:Array=w.magic.slots.duplicate()
	assert(open_portrait() and w.editor.entries.has("Профиль"))
	assert(not w.commit_target("PORTRAIT",{"PROFILE":"LUNA_CHIBI"}))
	w.close_target()
	choose("ONI")
	assert(w.active_character_key()=="ONI" and w.actor==identity and w.entities.count_live()==count)
	assert(w.actor.position==original_pos and is_equal_approx(w.actor.body_size,original_size))
	assert(w.backpack.items==objects and w.projection.snapshot()==wand and w.magic.slots==loadout)
	await ticks(3)
	assert(art().contains("/oni/hold/") and w.moon.has_hand_grip() and not w.moon._luna_sprite.visible,art())
	assert(w.hud._portrait==Portraits.expression("ONI","smile") and w.hud._portrait!=w.hud._luna_portrait)
	assert(not w._casting_allowed() and not w.request_cast_at(w.luna_screen()+Vector2(70,0)) and not w._select_spell_slot(1))
	assert(w.hud.hit(w.hud.spell_center(0)).is_empty())
	assert(w.hud.activate_tool("remote"))
	await ticks(3)
	w._present_equipped_art()
	assert(w.moon.has_hand_grip() and w._equipped_art.visible and w._equipped_art.position.distance_to(w.moon.right_hand_grip())<30.)
	key(KEY_V,true)
	await ticks(3)
	assert(w.moon.eyes_closed and w._eye_filter.visible)
	key(KEY_V,false)
	assert(w.hud.activate_tool("wand"))
	await ticks(3)
	assert(w.save_meadow_profile())
	assert(Profile.load_scene(w,host.profile_path))
	host=current_scene
	w=host.world
	await ticks(6)
	assert(w.qa_profile_enabled and w.active_character_key()=="ONI")
	assert(w.backpack.items==objects and w.magic.slots==loadout and w.projection.carried)
	assert(w.hud._portrait==Portraits.expression("ONI","smile") and not w._casting_allowed())
	await align_portrait()
	var restored_actor:Node=w.actor
	# All six ready avatars must swap in the same actual editor without a
	# foreign portrait, lens atlas, held tool or duplicated physical actor.
	choose("ORI")
	await ticks(3)
	assert(w.actor==restored_actor and w.active_character_key()=="ORI" and art().contains("/ori/hold/") and w.hud._portrait==Portraits.expression("ORI","smile"))
	assert(w.backpack.items==objects and w.magic.slots==loadout and not w._casting_allowed())
	choose("TOFFI")
	await ticks(3)
	assert(w.actor==restored_actor and w.active_character_key()=="TOFFI" and art().contains("/toffi/hold/") and w.hud._portrait==Portraits.expression("TOFFI","smile"))
	assert(w.backpack.items==objects and w.magic.slots==loadout and not w._casting_allowed())
	choose("LEIA")
	await ticks(3)
	assert(w.actor==restored_actor and w.active_character_key()=="LEIA" and art().contains("/leya/hold/") and w.hud._portrait==Portraits.expression("LEIA","smile"))
	assert(w.backpack.items==objects and w.magic.slots==loadout and not w._casting_allowed())
	choose("MIA")
	await ticks(3)
	assert(w.actor==restored_actor and w.active_character_key()=="MIA" and art().contains("/miya/hold/") and w.hud._portrait==Portraits.expression("MIA","smile"))
	assert(w.backpack.items==objects and w.magic.slots==loadout and not w._casting_allowed())
	choose("YUKI")
	await ticks(3)
	assert(w.actor==restored_actor and w.active_character_key()=="YUKI" and art().contains("/yuki/hold/") and w.hud._portrait==Portraits.expression("YUKI","smile"))
	assert(w.backpack.items==objects and w.magic.slots==loadout and not w._casting_allowed())
	choose("ONI")
	await ticks(3)
	assert(w.actor==restored_actor and w.active_character_key()=="ONI" and art().contains("/oni/hold/") and w.hud._portrait==Portraits.expression("ONI","smile"))
	assert(w.backpack.items==objects and w.magic.slots==loadout and not w._casting_allowed())
	choose("LUNA")
	await ticks(3)
	assert(w.actor==restored_actor and w.active_character_key()=="LUNA" and w.moon._sprite==w.moon._luna_sprite and w.hud._portrait==w.hud._luna_portrait)
	assert(w.backpack.items==objects and w.magic.slots==loadout and w.projection.carried)
	assert(w._casting_allowed())
	assert(not w.restore_player_profile_key("LUNA_CHIBI"))
	w.qa_profile_enabled=false
	assert(not w.restore_player_profile_key("ONI"))
	print("PASS Oni real QA avatar UI, unchanged identity, own portrait/grip, spell isolation, disk save/load, Luna restoration, ordinary and Chibi denied ",hz," ",root.size)
	quit()
