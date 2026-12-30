extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Prefs=preload("res://scripts/meadows/meadow_display_preferences.gd")
const Hero=preload("res://scripts/meadows/meadow_hero_locomotion.gd")
const Fall=preload("res://scripts/meadows/meadow_knockdown.gd")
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
func check_chibi_grip(v:Node,face:StringName,phase:String,elevation:float,size:float)->void:
	var canonical:StringName=Hero.ALIASES.get(face,face)
	var path:String=String(canonical)+"-"+phase+".webp"
	assert(art().ends_with("/chibi/hold/"+path),art())
	assert(v._sprite.flip_h==Hero.ALIASES.has(face))
	assert(v.registered_foot().distance_to(Vector2(0.,-elevation))<.02)
	assert(v.registered_grip().is_finite())
	var frame:Dictionary=v._hold_bank[String(canonical)+"/"+phase]
	var local:=Vector2(frame.grip[0],frame.grip[1])
	if v._sprite.flip_h:local.x=float(frame.rect[2])-local.x
	assert(v.registered_grip().distance_to(v._sprite.transform*local)<.02)
	assert(is_equal_approx(v._last_displayed.unit,float(frame.unit)*size))
func check_eye_patch(v:Node,face:StringName)->void:
	var old_texture:Texture2D=v._sprite.texture
	var old_rect:Rect2=v._sprite.region_rect
	var old_grip:Vector2=v.registered_grip()
	var old_foot:Vector2=v.registered_foot()
	v.set_profile_eyes(true)
	var expected:bool=face!=&"north"
	assert(v._last_displayed.has("lens_patch")==expected,str([face,art()]))
	assert(v._native_material.get_shader_parameter("profile_lens_closed")==expected)
	if expected:
		assert(v._lens_texture!=null)
		var bounds:Rect2=v._last_displayed.lens_patch
		assert(Rect2(Vector2.ZERO,old_rect.size).encloses(bounds))
	# Closed eyes only touch the illustrated lens interior; no changed cel,
	# physical stance, feature, or grip regardless of body direction.
	assert(v._sprite.texture==old_texture and v._sprite.region_rect==old_rect)
	assert(old_foot==v.registered_foot() and old_grip==v.registered_grip())
	v.set_profile_eyes(false)
	assert(not v._last_displayed.has("lens_patch") and not v._native_material.get_shader_parameter("profile_lens_closed"))
func check_all_hold_cels()->void:
	var v:Node=w.moon._profile_visual
	for face:StringName in Hero.FACES:
		var dir:=Vector2.from_angle(Hero.FACES.find(face)*PI/4.)
		v.reset_air_pose(true)
		assert(v.step(Vector2.ZERO,dir,true,0.,1.2,1.,1./hz,false,true))
		check_chibi_grip(v,face,"idle",0.,1.2)
		check_eye_patch(v,face)
		for running:bool in [false,true]:
			var seen:Dictionary={}
			for n in 40:
				assert(v.step(dir*4.,dir,true,0.,1.2,1.,1./hz,running,true))
				check_chibi_grip(v,face,("run-" if running else "walk-")+str(v.active_cel),0.,1.2)
				if not seen.has(v.active_cel):check_eye_patch(v,face)
				seen[v.active_cel]=true
			assert(seen.size()==4,str(seen))
			var old:=art()
			assert(v.step(Vector2.ZERO,Vector2.ZERO,true,0.,1.2,1.,0.,false,true))
			if running:assert(art()==old)
		assert(v.step(Vector2.ZERO,dir,false,32.,1.2,1.,1./hz,false,true))
		check_chibi_grip(v,face,"air",32.,1.2)
		check_eye_patch(v,face)
		assert(v.step(Vector2.ZERO,Vector2.ZERO,true,0.,1.2,1.,1./hz,false,true))
		check_chibi_grip(v,face,"crouch",0.,1.2)
		check_eye_patch(v,face)
		var remaining:float=v._landing_remaining
		assert(v.step(Vector2.ZERO,Vector2.ZERO,true,0.,1.2,1.,0.,false,true))
		assert(is_equal_approx(v._landing_remaining,remaining))
		v.reset_air_pose(true)
		assert(v.step(Vector2.ZERO,dir,true,0.,1.2,1.,1./hz,false,false))
		assert(not v.registered_grip().is_finite())
		check_eye_patch(v,face)
		# Also validate every empty-hand motion, not only the held bank.
		for running:bool in [false,true]:
			var seen:Dictionary={}
			for n in 40:
				assert(v.step(dir*4.,dir,true,0.,1.2,1.,1./hz,running,false))
				if not seen.has(v.active_cel):check_eye_patch(v,face)
				seen[v.active_cel]=true
			assert(seen.size()==4)
		assert(v.step(Vector2.ZERO,dir,false,32.,1.2,1.,1./hz))
		check_eye_patch(v,face)
		assert(v.step(Vector2.ZERO,Vector2.ZERO,true,0.,1.2,1.,1./hz))
		check_eye_patch(v,face)
		v.reset_air_pose(true)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_hacking_enabled=false # isolated legacy Chibi art gate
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
	# The explicit editor fixture must no longer expose the retired Chibi profile.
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
	assert(open_portrait() and w.editor.entries.has("Профиль"))
	assert(not w.commit_target("PORTRAIT",{"PROFILE":"LUNA_CHIBI"}))
	assert(not w.restore_player_profile_key("LUNA_CHIBI"))
	w.close_target()
	assert("LUNA_CHIBI" not in w.PlayerProfile.available(true))
	# Test-only visual injection to verify the NPC-owned artwork in the
	# authentic world, without a public player profile or unlock.
	assert(w.moon.configure_profile("LUNA_CHIBI"))
	w.player_profile.active="LUNA_CHIBI"
	assert(w.active_character_key()=="LUNA_CHIBI" and w.actor==identity and w.entities.count_live()==count)
	assert(w.actor.position==original_pos and is_equal_approx(w.actor.body_size,original_size))
	assert(w.backpack.items==objects and w.projection.snapshot()==wand and w.magic.slots==loadout)
	await ticks(2)
	assert(art().contains("/chibi/hold/") and art().ends_with("-idle.webp") and w.moon._sprite.is_visible_in_tree() and not w.moon._luna_sprite.visible,art())
	w._present_equipped_art()
	assert(w.moon.has_hand_grip() and w._equipped_art.visible and w._equipped_art.texture!=null,str([w.moon.has_hand_grip(),w._equipped_art.visible,w.hud.active_tool(),w.fire.clock,w.actor.stowed,w.actor.has_passenger(),w._drag_id,w.moon._profile_visual._last_displayed]))
	var grip:Vector2=w.moon.right_hand_grip()
	assert(grip.is_finite() and grip.y<0.)
	assert(w.hud._portrait==w.hud._luna_portrait)
	assert(not w._casting_allowed() and not w.request_cast_at(w.luna_screen()+Vector2(70,0)) and not w._select_spell_slot(1))
	assert(w.hud.hit(w.hud.spell_center(0)).is_empty())
	check_all_hold_cels()
	await ticks(2)
	# A different carried tool must use the same actual animated hand.
	assert(w.hud.activate_tool("remote"))
	await ticks(2)
	w._present_equipped_art()
	assert(w.moon.has_hand_grip() and w._equipped_art.visible and w._equipped_art.texture!=null)
	assert(w._equipped_art.position.distance_to(w.moon.right_hand_grip())<30.)
	assert(w.hud.activate_tool("wand"))
	await ticks(2)
	w.utility_artifacts.configure_camera("FOLLOW","")
	assert(place(Vector2(540,480)))
	await ticks(3)
	var before:Vector2=w.actor.position
	w.set_test_input(Vector2.RIGHT)
	await ticks(ceili(hz*.3))
	assert(w.actor.position.distance_to(before)>4. and art().contains("/chibi/hold/") and art().contains("-walk-") and w.moon.has_hand_grip(),art())
	key(KEY_V,true)
	await ticks(ceili(hz*.3))
	assert(not w.observer.luna_eyes_open and w.moon.eyes_closed and w._eye_filter.visible)
	assert(w.moon._profile_visual._last_displayed.has("lens_patch") and w.moon.has_hand_grip())
	key(KEY_V,false)
	assert(w.observer.luna_eyes_open and not w.moon._profile_visual._last_displayed.has("lens_patch"))

	w.set_test_input(Vector2.ZERO)
	assert(place(Vector2(540,480)))
	await ticks(2)
	w.set_test_input(Vector2.RIGHT,true)
	var sprint_cels:Dictionary={}
	for i in hz*2:
		await physics_frame
		await process_frame
		if art().contains("-run-"):
			assert(w.moon.has_hand_grip(),art())
			sprint_cels[w.moon._profile_visual.active_cel]=true
		if sprint_cels.size()==4:break
	assert(sprint_cels.size()==4,str(sprint_cels))
	assert(w.world_clock.set_pace_scale(0.))
	var frozen:=art()
	await ticks(ceili(hz*.15))
	assert(art()==frozen and w.moon.has_hand_grip())
	assert(w.world_clock.set_pace_scale(1.))
	w.set_test_input(Vector2.ZERO)
	assert(place(Vector2(540,480)))
	await ticks(4)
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
		if w.actor.motion.grounded:
			await process_frame
			assert(art().ends_with("-crouch.webp") and w.moon.has_hand_grip(),art())
			break
	await ticks(ceili(hz*.25))
	assert(w.actor.motion.grounded and art().contains("/chibi/hold/") and art().ends_with("-idle.webp"))
	# Dropping this same physical wand hides its hand overlay. Picking it
	# back up must not clone the item or teleport the player's body.
	var ground_point:=Vector2.INF
	for angle in 16:
		var candidate:Vector2=w.actor.position+Vector2.from_angle(angle*TAU/16.)*56.
		if w._tool_floor_clear("wand",candidate,w.actor.motion.elevation):ground_point=candidate;break
	assert(ground_point.is_finite())
	assert(w.projection.drop_at(ground_point,w._entity_location(ground_point)))
	w._restore_ground_wand(ground_point,w.actor.motion.elevation)
	await ticks(3)
	w._present_equipped_art()
	assert(not w.moon.has_hand_grip() and not w._equipped_art.visible and not w.projection.carried)
	assert(w._take_ground_wand())
	await ticks(3)
	w._present_equipped_art()
	assert(w.moon.has_hand_grip() and w._equipped_art.visible and w.projection.carried)
	# Native mounted body uses registered Chibi knees at the same real saddle
	# as Luna rather than a standing sprite floating above the mount.
	assert(w._fox.set_parameter("ai_enabled",false) and w._fox.set_parameter("rideable",true) and w._fox.set_parameter("mass",3.))
	assert(place(Vector2(458,443)))
	assert(Travel._place(w,w._fox,Vector2(485,443),0.,w._entity_location(Vector2(485,443))))
	w.moon.direction=&"east"
	await ticks(3)
	tap(KEY_R)
	assert(w.actor.is_riding() and w.actor._carrier==w._fox)
	await ticks(2)
	assert(art().contains("/chibi/ride/"))
	await ticks(ceili(hz*.9))
	assert(art().ends_with("/chibi/ride/settled.webp"),art())
	var mount_art:Node=w._visual_for_target(w._fox.entity_id)
	assert(w._attachment_progress>=.99 and w.moon._profile_visual.registered_foot().distance_to(mount_art.saddle_contact())<.05)
	assert(w.moon._sprite.z_index==3 and not w.moon.has_hand_grip())
	key(KEY_V,true)
	await ticks(3)
	assert(w.moon._profile_visual._last_displayed.has("lens_patch") and not w.observer.luna_eyes_open)
	key(KEY_V,false)
	assert(not w.moon._profile_visual._last_displayed.has("lens_patch"))
	w.set_test_input(Vector2.LEFT)
	await ticks(ceili(hz*.25))
	assert(w.actor.is_riding() and w.moon._sprite.flip_h==mount_art.flip_h)
	w.set_test_input(Vector2.ZERO)
	tap(KEY_R)
	await ticks(4)
	assert(not w.actor.is_riding() and not art().contains("/chibi/ride/") and w.moon._sprite.z_index==0 and not w.moon._hide_contact,art())
	assert(place(Vector2(540,480)))
	await ticks(ceili(hz*.3))
	assert(w.actor.motion.grounded and art().ends_with("-idle.webp"),art())
	# A real physical knockdown advances its four independent illustrated
	# Chibi cels in the actor's own time, not a rescaled standing pose.
	key(KEY_V,true)
	assert(Fall.start(w.actor,1.))
	var seen_fall:Dictionary={}
	for i in hz*2:
		await physics_frame
		await process_frame
		if not Fall.active(w.actor):break
		if art().contains("/chibi/knockdown/"):
			var slot:int=w.moon._profile_visual.active_cel
			seen_fall[slot]=true
			assert(w.moon.visual_state=="knockdown" and not w.moon.has_hand_grip() and not w.moon._sprite.flip_h)
			assert(w.moon._profile_visual.registered_foot().distance_to(Vector2(0.,-w.actor.motion.elevation))<.03)
			assert(w.moon._profile_visual._last_displayed.has("lens_patch")== (slot!=2))
			if slot==2 and not seen_fall.has("stopped"):
				assert(w.world_clock.set_pace_scale(0.))
				var old:=art()
				await ticks(ceili(hz*.15))
				assert(art()==old and Fall.active(w.actor))
				assert(w.world_clock.set_pace_scale(1.))
				seen_fall["stopped"]=true
	assert(seen_fall.size()==5,str(seen_fall))
	key(KEY_V,false)
	await ticks(4)
	assert(not Fall.active(w.actor) and art().ends_with("-idle.webp") and w.moon.has_hand_grip())
	assert(Fall.start(w.actor,-1.))
	await ticks(2)
	assert(art().contains("/chibi/knockdown/") and w.moon._sprite.flip_h)
	Fall.clear(w.actor)
	await ticks(4)
	# The same actual visual is reparented to the desktop while the actor
	# remains parked. It must still walk, not retain the last meadow pose.
	assert(place(Vector2(540,480)))
	await ticks(5)
	var before_desktop:Vector2=w.actor.position
	var canvas_scale:Vector2=w.moon.get_global_transform_with_canvas().get_scale()
	w.window_limit=false
	host.refresh_cursor_limit()
	var outside_at:=Vector2(host.game_rect().position.x-65.,host.game_rect().get_center().y+50.)
	assert(host._begin_outside(outside_at,before_desktop,w.actor.motion.elevation))
	assert(host.outside and w.actor.stowed and w.moon.get_parent()==host._outside_layer)
	var old_outside:Vector2=host._outside_pos
	w.set_test_input(Vector2.DOWN)
	for i in ceili(hz*.25):host._step_outside(1./hz)
	assert(host._outside_pos.distance_to(old_outside)>5. and art().contains("/chibi/walk-"),str([host._outside_pos,art()]))
	assert(w.actor.position==before_desktop and w.moon.get_global_transform_with_canvas().get_scale().is_equal_approx(canvas_scale))
	assert(not w.moon.has_hand_grip())
	w.set_test_input(Vector2.ZERO)
	# Exercise the actual desktop tear presentation and its return, including
	# both illustrated weightless poses and one unchanged physical traveler.
	var float_cels:Dictionary={}
	for returning:bool in [false,true]:
		host._begin_tear_fall(returning)
		for i in ceili(hz*1.2):
			if host._tear_fall<0.:break
			host._step_tear_fall(1./hz)
			if art().contains("/chibi/weightless/"):
				float_cels[w.moon._profile_visual.active_cel]=true
				assert(not w.moon.has_hand_grip())
		assert(host.in_meta_test_space!=returning and host._tear_fall<0.)
	assert(float_cels.size()==2,str(float_cels))
	assert(w.actor.position==before_desktop and w.moon.get_global_transform_with_canvas().get_scale().is_equal_approx(canvas_scale))
	tap(KEY_HOME)
	await ticks(4)
	assert(not host.outside and not w.actor.stowed and w.actor.position.distance_to(before_desktop)<2.)
	assert(w.moon.get_parent()==w.actor and w.moon._sprite.is_visible_in_tree() and w.moon.has_hand_grip())
	w.window_limit=true
	host.refresh_cursor_limit()
	# F attaches the real small fox to the newly illustrated palm, following
	# five authored carry cels and the same physical passenger graph.
	assert(w._fox.set_parameter("pickable",true) and w._fox.set_parameter("mass",1.) and w._fox.set_parameter("size",.6))
	assert(place(Vector2(458,443)))
	assert(Travel._place(w,w._fox,Vector2(485,443),0.,w._entity_location(Vector2(485,443))))
	w.moon.direction=&"east"
	await ticks(3)
	tap(KEY_F)
	assert(w._fox.is_carried_by(w.actor))
	await ticks(ceili(hz*.4))
	assert(art().ends_with("/chibi/carry/0.webp") and w.moon.has_hand_grip())
	var carried_slots:Dictionary={0:true}
	var carry_start:Vector2=w.actor.position
	w.set_test_input(Vector2.RIGHT)
	for i in hz*2:
		await physics_frame
		await process_frame
		assert(w._fox.is_carried_by(w.actor) and art().contains("/chibi/carry/"))
		var row:Dictionary=w.carry_interaction.tracks[w.actor.entity_id]
		assert(w._fox.to_global(row.palm).distance_to(w.moon.to_global(w.moon.right_hand_grip()))<.05)
		assert((w._fox_cel.position+w._fox_cel.carry_contact()).distance_to(w._fox_cel._palm)<.1)
		carried_slots[w.moon._profile_visual.active_cel]=true
		if carried_slots.size()==5:break
	assert(carried_slots.size()==5 and w.actor.position.distance_to(carry_start)>10.,str(carried_slots))
	w.set_test_input(Vector2.ZERO)
	key(KEY_V,true)
	await ticks(3)
	assert(w.moon._profile_visual._last_displayed.has("lens_patch") and w._fox.is_carried_by(w.actor))
	key(KEY_V,false)
	tap(KEY_F)
	await ticks(5)
	assert(not w._fox.is_carried_by(w.actor) and not art().contains("/chibi/carry/"))
	assert(place(Vector2(540,480)))
	await ticks(ceili(hz*.3))
	assert(art().ends_with("-idle.webp"))
	# The flute plays through the ordinary input and uses the actual
	# two-handed Chibi pose. No duplicate floating held-tool image.
	assert(w.hud.activate_tool("flute"))
	var flute_start:Vector2=w.actor.position
	key(KEY_E,true)
	assert(w.flute.playing)
	key(KEY_UP,true)
	key(KEY_UP,false)
	assert(w.flute.music.phrase=="U")
	var playing_cels:Dictionary={}
	for i in hz*2:
		await physics_frame
		await process_frame
		if art().contains("/chibi/flute/"):
			playing_cels[w.moon._profile_visual.active_cel]=true
			w._present_equipped_art()
			assert(not w._equipped_art.visible and not w.moon.has_hand_grip() and w.moon.visual_state=="flute")
		if playing_cels.size()==2:break
	assert(playing_cels.size()==2 and w.actor.position.distance_to(flute_start)<2.,str(playing_cels))
	key(KEY_E,false)
	await ticks(3)
	assert(not w.flute.playing and not art().contains("/chibi/flute/"))
	assert(w.hud.activate_tool("wand"))
	await ticks(3)
	assert(w.moon.has_hand_grip() and art().ends_with("-idle.webp"))
	# Old unpublished fixture snapshots must migrate to ordinary Luna without
	# changing ownership, while direct avatar selection stays denied.
	var snapshot:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w),"",true,true))
	assert(snapshot.hero_profile=="LUNA")
	var old:=snapshot.duplicate(true)
	old.hero_profile="LUNA_CHIBI"
	var invalid:=snapshot.duplicate(true)
	invalid.hero_profile="INVENTED"
	assert(not w.restore_meadow_profile(invalid) and w.active_character_key()=="LUNA_CHIBI")
	assert(w.restore_meadow_profile(old) and w.active_character_key()=="LUNA")
	await ticks(3)
	assert(w.moon._sprite==w.moon._luna_sprite and w.moon._sprite.visible)
	assert(w.backpack.items==objects and w.magic.slots==loadout and w.projection.carried)
	assert(w.save_meadow_profile())
	assert(Profile.load_scene(w,host.profile_path))
	host=current_scene
	w=host.world
	await ticks(3)
	assert(w.active_character_key()=="LUNA")
	await align_portrait()
	assert(open_portrait() and w.editor.entries.has("Профиль"))
	assert(not w.commit_target("PORTRAIT",{"PROFILE":"LUNA_CHIBI"}))
	w.close_target()
	w.world_history.reset()
	await ticks(ceili(hz*.1))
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
	assert(w.active_character_key()=="LUNA" and w.qa_profile_enabled)
	var legacy:=snapshot.duplicate(true)
	legacy.erase("hero_profile")
	assert(w.restore_meadow_profile(legacy) and w.active_character_key()=="LUNA")
	print("PASS NPC art fixture (no Chibi avatar): same traveler/inventory/wand, 55 held cels, 102 registered eye patches, 8 directions, real walk/sprint/air/landing/eye hold/mount/dismount/knockdown/desktop/tear/carry/flute, STOP, spells disabled, disk save/legacy/denials/forward/rewind ",hz," ",root.size)
	quit()
