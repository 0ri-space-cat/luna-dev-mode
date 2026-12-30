extends "res://tests/test_meadows_audit_hud_contact.gd"
## Ordinary F6, no QA flag, actual contact and editor UI. Every main avatar
## keeps the same physical hero/possessions; Chibi remains an NPC.
const Bank=preload("res://scripts/meadows/meadow_hero_pose_bank.gd")
const Portraits=preload("res://ui/meadows_slice/meadow_dialogue_portraits.gd")
func held(code:Key,down:bool):
	var e:=InputEventKey.new()
	e.pressed=down;e.physical_keycode=code;e.keycode=code
	Input.parse_input_event(e);Input.flush_buffered_events()
func tap(code:Key):
	held(code,true);held(code,false)
func choose_profile(id:String):
	assert(await near("PORTRAIT"),id)
	var portrait:Vector2=w.hud.hack_contact_rect("PORTRAIT").get_center()
	aim(portrait);click(portrait);await frames(.16)
	assert(w._target=="PORTRAIT" and w.editor.visible and w.editor.entries.has("Профиль") and w._profile_contact_lease)
	var tab:Button
	for node:Node in w.editor.get_children():
		if node is Button and node.tooltip_text=="Профиль":tab=node;break
	assert(is_instance_valid(tab) and tab.visible,"actual clickable profile tab")
	click(tab.get_global_rect().get_center());await frames(.1)
	assert(w.editor._active_tab=="Профиль" and w.editor.controls.has("PROFILE"))
	var drop:OptionButton=w.editor.controls.PROFILE
	var names:Array=[]
	var idx:=-1
	for i in drop.item_count:
		names.append(drop.get_item_metadata(i))
		if drop.get_item_metadata(i)==id:idx=i
	assert(names.size()==7 and not names.has("LUNA_CHIBI") and idx>=0,str(names))
	if id=="TOFFI":await snap("01-profile-tab")
	click(drop.get_global_rect().get_center());await frames(.1)
	var popup:=drop.get_popup()
	assert(popup.visible)
	if id=="TOFFI":await snap("02-profile-choices")
	# Real GUI keyboard choice in the open native dropdown.
	for i in range(12):
		if popup.get_focused_item()==idx:break
		tap(KEY_DOWN);await frames(.025)
	tap(KEY_ENTER);await frames(.1)
	assert(not popup.visible and drop.selected==idx and w.editor.pending.get("PROFILE")==id,str([id,drop.selected,idx,w.editor.pending,popup.visible]))
	var save:Button
	for node:Node in w.editor.get_children():
		if node is Button and node.tooltip_text=="Сохранить":save=node;break
	assert(is_instance_valid(save) and not save.disabled)
	click(save.get_global_rect().get_center());await frames(.12)
	assert(w._target.is_empty() and not w.editor.visible and w.active_character_key()==id and not w._profile_contact_lease)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT").begins_with("1024") else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://public_profile_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	await frames(.3);w=host.world
	w.cam.position_smoothing_enabled=false
	assert(not w.qa_profile_enabled and w.profile_hacking_enabled and w.hud.activate_tool("wand"))
	assert(w.access.set_wand_mode("DEVELOPER"))
	await far()
	var actor:Node=w.actor
	var id:String=actor.entity_id
	var count:int=w.entities.count_live()
	var bag:Array=w.backpack.items.duplicate()
	var wand:Dictionary=w.projection.snapshot().duplicate(true)
	var hp:int=actor.get_parameter("health")
	var size:float=actor.body_size
	# Far click does not acquire the editor; a direct gameplay call cannot
	# bypass the actual physical profile lease.
	var portrait:Vector2=w.hud.hack_contact_rect("PORTRAIT").get_center()
	click(portrait);assert(w._target.is_empty() and not w.restore_player_profile_key("TOFFI"))
	assert(await near("PORTRAIT"))
	assert(w.access.set_wand_mode("PLAYFUL"))
	click(portrait);assert(w._target.is_empty())
	assert(w.access.set_wand_mode("DEVELOPER"))
	for key:String in ["TOFFI","MIA","ORI","LEIA","YUKI","ONI","LUNA"]:
		await choose_profile(key)
		assert(w.actor==actor and actor.entity_id==id and actor.body_size==size and actor.get_parameter("health")==hp and w.entities.count_live()==count)
		assert(w.backpack.items==bag and w.projection.snapshot()==wand)
		await far()
		await frames(.18)
		assert(not w._equipped_art.visible)
		if key!="LUNA":
			var hero:String=Bank.PROFILE_HERO[key]
			assert(w.moon._sprite.texture.resource_path.contains("/"+hero+"/idle"),w.moon._sprite.texture.resource_path)
			assert(w.hud._portrait==Portraits.expression(key,"smile") and not w._casting_allowed())
			assert(not w.restore_player_profile_key("LUNA_CHIBI"))
			await snap("avatar-"+hero)
			var before:Vector2=actor.position
			held(KEY_D,true);await frames(.32);held(KEY_D,false)
			assert(actor.position.distance_to(before)>4. and w.moon._sprite.texture.resource_path.contains("/"+hero+"/"),key)
			tap(KEY_SPACE);await frames(.16)
			assert(not actor.motion.grounded and w.moon.visual_state=="jump",key)
			await frames(.65)
			assert(actor.motion.grounded)
			held(KEY_V,true);await frames(.20)
			assert(not w.observer.luna_eyes_open and w.moon.eyes_closed)
			held(KEY_V,false);await frames(.2)
		else:
			assert(w.hud._portrait==w.hud._luna_portrait and w._casting_allowed())
	# Save and replace the actual public F6 session with an ordinary
	# non-Luna profile. No QA flag, no new NPC or extra item.
	await choose_profile("MIA");await far()
	assert(w.moon._sprite.modulate==Color.WHITE and w._luna_tint==Color.WHITE)
	await snap("avatar-miya-before-reload")
	assert(w.save_meadow_profile())
	assert(Profile.load_scene(w,host.profile_path))
	await frames(.35)
	host=current_scene;w=host.world
	assert(not w.qa_profile_enabled and w.profile_hacking_enabled and w.active_character_key()=="MIA")
	assert(w.moon._sprite.modulate==Color.WHITE and w._luna_tint==Color.WHITE)
	assert(w.PlayerProfile.visual_tint(Color("#87bfe8"))==Color("#87bfe8"))
	await snap("avatar-miya-after-reload")
	assert(w.actor.entity_id==id and w.entities.count_live()==count and w.backpack.items==bag and w.projection.snapshot()==wand)
	# A real tool use shows its registered grip, but ordinary idle does not.
	assert(w.hud.activate_tool("camera"))
	aim(w.hud.tool_center());tap(KEY_E);await frames(.12)
	assert(w.utility_artifacts.camera_locked and w.moon.has_hand_grip() and w._equipped_art.visible,str([w.moon.has_hand_grip(),w._equipped_art.visible]))
	await snap("avatar-miya-tool-use")
	tap(KEY_E);await frames(.6)
	assert(w.hud.activate_tool("wand"))
	await frames(.15)
	await choose_profile("LUNA")
	assert(w.actor.entity_id==id and w.active_character_key()=="LUNA")
	print("PASS PUBLIC PROFILE: all seven actual close portrait choices and visible tab, no Chibi, no QA, real movement/eyes/jump, tool-use only, disk reload, ",hz," ",root.size)
	quit()
