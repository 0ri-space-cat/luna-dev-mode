extends SceneTree
# Isolated visual fixture using the real player body. No game/profile
# availability override has been added; incomplete profiles stay denied.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Fall=preload("res://scripts/meadows/meadow_knockdown.gd")
const Bank=preload("res://scripts/meadows/meadow_hero_pose_bank.gd")
var host:Node
var w:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(seconds:float):
	for i in ceili(seconds*hz):await physics_frame
	await process_frame
func place(p:Vector2)->bool:return Travel._place(w,w.actor,p,0.,w._entity_location(p))
func art()->String:return w.moon._sprite.texture.resource_path
func key(code:Key,down:bool):
	var e:=InputEventKey.new()
	e.pressed=down;e.keycode=code;e.physical_keycode=code
	root.push_input(e,true)
func tap(code:Key):
	key(code,true);key(code,false)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://toffi_art_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	await frames(.3)
	w=host.world
	w.cam.position_smoothing_enabled=false
	for group:String in Bank.SPECIAL_COUNTS:
		var cells:=Bank.special_frames("toffi",group,true)
		assert(cells.size()==Bank.SPECIAL_COUNTS[group],group)
		for cel:Dictionary in cells:
			var texture:Texture2D=load(Bank.ROOT+cel.file)
			var im:Image=texture.get_image()
			for k:String in ["grip","head","neck","palm"]:
				if cel.has(k):assert(im.get_pixel(int(cel[k][0]),int(cel[k][1])).a>.25,str([group,k,cel.file]))
	var body:Node=w.actor
	assert(not w.restore_player_profile_key("TOFFI") and not w.restore_player_profile_key("LUNA_CHIBI"))
	assert(w.moon.configure_profile("LUNA_CHIBI"))
	assert(w.moon._profile_visual.configure("toffi"))
	w.player_profile.active="TOFFI" # internal test only, never persisted
	assert(w.hud.activate_tool("remote") and place(Vector2(540,480)))
	await frames(.2)
	w._present_equipped_art()
	assert(w._equipped_art.visible and w.moon.has_hand_grip() and art().contains("/toffi/hold/"),str([art(),w._equipped_art.visible,w.moon.profile_holding,w.hud.active_tool(),w.moon.visual_state]))
	assert(w._equipped_art.position.distance_to(w.moon.right_hand_grip())<30.)
	var start:Vector2=body.position
	w.set_test_input(Vector2.RIGHT,true)
	var seen:Dictionary={}
	for i in hz*2:
		await physics_frame
		await process_frame
		if art().contains("/toffi/hold/") and art().contains("-run-"):
			assert(w.moon.has_hand_grip() and w._equipped_art.visible)
			seen[w.moon._profile_visual.active_cel]=true
		if seen.size()==4:break
	assert(seen.size()==4 and body.position.distance_to(start)>10.)
	assert(w.world_clock.set_pace_scale(0.))
	var still:=art()
	await frames(.15)
	assert(art()==still and w._equipped_art.visible)
	assert(w.world_clock.set_pace_scale(1.))
	w.set_test_input(Vector2.ZERO)
	assert(place(Vector2(540,480)) and w.hud.activate_tool("wand"))
	await frames(.1)
	assert(not w._casting_allowed() and w._equipped_art.visible)
	tap(KEY_SPACE)
	var air:=false
	for i in hz:
		await physics_frame
		await process_frame
		if not body.motion.grounded:
			air=true
			assert(art().ends_with("-air.webp") and art().contains("/toffi/hold/") and w._equipped_art.visible)
			break
	assert(air)
	var landed:=false
	for i in hz*5:
		await physics_frame
		await process_frame
		if body.motion.grounded:
			landed=true
			await physics_frame
			await process_frame
			assert(art().ends_with("-crouch.webp") and w._equipped_art.visible,str([art(),w._equipped_art.visible,w.moon.visual_state,w.moon._profile_visual._landing_remaining]))
			break
	assert(landed)
	await frames(.25)
	assert(w.hud.activate_tool("wand"))
	# Actual R ride uses the registered contact on the fox.
	assert(w._fox.set_parameter("ai_enabled",false) and w._fox.set_parameter("rideable",true) and w._fox.set_parameter("mass",3.))
	assert(place(Vector2(458,443)) and Travel._place(w,w._fox,Vector2(485,443),0.,w._entity_location(Vector2(485,443))))
	w.moon.direction=&"east"
	await frames(.1)
	tap(KEY_R)
	assert(body.is_riding() and body._carrier==w._fox)
	await frames(.05)
	assert(art().contains("/toffi/ride/"))
	await frames(.9)
	assert(art().ends_with("/toffi/ride/settled.webp"))
	assert(w.moon._profile_visual.registered_foot().distance_to(w._visual_for_target(w._fox.entity_id).saddle_contact())<.05)
	assert(w.moon._sprite.z_index==3 and not w.moon.has_hand_grip())
	tap(KEY_R)
	await frames(.15)
	assert(not body.is_riding() and not art().contains("/toffi/ride/"))
	# Knockdown actual physical event and all four own drawn phases.
	assert(place(Vector2(540,480)))
	await frames(.1)
	assert(Fall.start(body,1.))
	var falls:Dictionary={}
	for i in hz*3:
		await physics_frame
		await process_frame
		if not Fall.active(body):break
		if art().contains("/toffi/knockdown/"):
			falls[w.moon._profile_visual.active_cel]=true
			assert(not w.moon.has_hand_grip())
			assert(w.moon._profile_visual.registered_foot().distance_to(Vector2(0.,-body.motion.elevation))<.035)
	assert(falls.size()==4,str(falls))
	await frames(.15)
	assert(not Fall.active(body))
	# Actual external desktop tear uses both independent weightless frames.
	assert(place(Vector2(540,480)))
	await frames(.1)
	var before:Vector2=body.position
	w.window_limit=false;host.refresh_cursor_limit()
	assert(host._begin_outside(Vector2(host.game_rect().position.x-65.,host.game_rect().get_center().y+50.),before,body.motion.elevation))
	var float_cels:Dictionary={}
	for returning:bool in [false,true]:
		host._begin_tear_fall(returning)
		for i in ceili(hz*1.2):
			if host._tear_fall<0.:break
			host._step_tear_fall(1./hz)
			if art().contains("/toffi/weightless/"):float_cels[w.moon._profile_visual.active_cel]=true
		assert(host.in_meta_test_space!=returning and host._tear_fall<0.)
	assert(float_cels.size()==2,str(float_cels))
	tap(KEY_HOME)
	await frames(.15)
	assert(not host.outside and body.position.distance_to(before)<2.)
	w.window_limit=true;host.refresh_cursor_limit()
	# F attaches the real miniature fox to the newly illustrated open palm.
	assert(w._fox.set_parameter("pickable",true) and w._fox.set_parameter("mass",1.) and w._fox.set_parameter("size",.6))
	assert(place(Vector2(458,443)) and Travel._place(w,w._fox,Vector2(485,443),0.,w._entity_location(Vector2(485,443))))
	w.moon.direction=&"east"
	await frames(.1)
	tap(KEY_F)
	assert(w._fox.is_carried_by(body))
	await frames(.4)
	assert(art().ends_with("/toffi/carry/0.webp") and w.moon.has_hand_grip())
	var carried_slots:Dictionary={0:true}
	w.set_test_input(Vector2.RIGHT)
	for i in hz*2:
		await physics_frame
		await process_frame
		assert(w._fox.is_carried_by(body) and art().contains("/toffi/carry/"))
		var row:Dictionary=w.carry_interaction.tracks[body.entity_id]
		assert(w._fox.to_global(row.palm).distance_to(w.moon.to_global(w.moon.right_hand_grip()))<.05)
		carried_slots[w.moon._profile_visual.active_cel]=true
		if carried_slots.size()==5:break
	assert(carried_slots.size()==5,str(carried_slots))
	w.set_test_input(Vector2.ZERO)
	tap(KEY_F)
	await frames(.15)
	assert(not w._fox.is_carried_by(body) and not art().contains("/toffi/carry/"))
	assert(place(Vector2(540,480)))
	await frames(.15)
	# Actual flute controller selects an illustrated two-handed state.
	assert(w.hud.activate_tool("flute"))
	key(KEY_E,true)
	assert(w.flute.playing)
	var played:Dictionary={}
	for i in hz*2:
		await physics_frame
		await process_frame
		if art().contains("/toffi/flute/"):
			played[w.moon._profile_visual.active_cel]=true
			assert(not w._equipped_art.visible and not w.moon.has_hand_grip())
		if played.size()==2:break
	assert(played.size()==2)
	key(KEY_E,false)
	await frames(.1)
	assert(not w.flute.playing and not art().contains("/toffi/flute/"))
	w.player_profile.active="LUNA"
	assert(w.moon.configure_profile("LUNA"))
	assert(w.actor==body and not w.restore_player_profile_key("TOFFI"))
	print("PASS Toffi actual art fixture: remote sprint, wand air/land, real R saddle, four knockdown, tear, open palm carry and flute; ",hz," ",root.size)
	quit()
