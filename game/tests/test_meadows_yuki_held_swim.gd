extends SceneTree
# Imported illustrated swimming in the real F6 deep basin. Fixture
# uses the isolated artwork adapter; public profile stays gated.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Route=preload("res://scripts/meadows/meadow_autonomous_route.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Bank=preload("res://scripts/meadows/meadow_hero_pose_bank.gd")
const Fixture="res://tests/fixtures/meadow_basin_catalog.json"
const Third="QA_SPATIAL_TEMPLATE"
const Basin:=Rect2(5190,420,260,180)
var hz:=60
var host:Node
var w:Node
func _initialize():call_deferred("_test")
func frames(t:float):
	for i in ceili(t*hz):await physics_frame
	await process_frame
func key(code:Key,down:bool):
	var e:=InputEventKey.new()
	e.keycode=code;e.physical_keycode=code;e.pressed=down
	root.push_input(e,true)
func mouse(point:Vector2,button:MouseButton,down:bool):
	var e:=InputEventMouseButton.new()
	e.position=point;e.button_index=button;e.pressed=down
	root.push_input(e,true)
func place(body:Body,p:Vector2):
	assert(Travel._place(w,body,p,0.,Third))
	body.direction=Vector2.ZERO;body.velocity=Vector2.ZERO;body._impulse_velocity=Vector2.ZERO
func grant(token:String,body:Body=null):
	var donor:Body=w.utility_artifacts.reality_stamp.lamp
	assert(donor.record.set_component("ABILITY_SET",{"instances":{token:{"ability_id":"SWIM","enabled":true,"protected":false}}}))
	var bank=w.utility_artifacts.module_bank
	assert(bank.move_instance(w.actor.entity_id,donor.entity_id,token,true))
	if body!=null:
		assert(bank.move_instance(w.actor.entity_id,body.entity_id,token,false))
		assert(body.can_swim())
func art()->String:return w.moon._sprite.texture.resource_path
func in_swim(body:Body)->bool:return body.can_swim() and not body.motion.grounded and body._current_water()!=null and body._current_water().deep_basin
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate();host.location_catalog_path=Fixture
	host.profile_path="user://yuki_held_swim_%d.json"%OS.get_process_id();host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	await frames(.3)
	w=host.world
	var actor:Body=w.actor
	for identity in ["LEVEL_SWIM_FOX","LEVEL_SWIM_TURTLE"]:
		w.entities.get_entity(identity).set_parameter("ai_enabled",false)
	w._fox.set_parameter("ai_enabled",false)
	assert(Travel.move_to_address(w,actor,Third,"entry"))
	grant("QA_YUKI_HELD_SWIM")
	var stamp=w.utility_artifacts.reality_stamp
	assert(stamp.load_template("QA_YUKI_HELD_SWIM") and w.hud.activate_tool("stamp"))
	place(actor,Vector2(5145,505))
	w.cam.position_smoothing_enabled=false
	await frames(.25)
	var point:Vector2=w._hack_pick_rect(actor).get_center()
	w._aim_pointer=point
	assert(w._start_self_hold(point))
	w._step_self_hack(3.21)
	assert(actor.can_swim())
	assert(not w.restore_player_profile_key("YUKI") and not w.restore_player_profile_key("LUNA_CHIBI"))
	assert(w.moon.configure_profile("LUNA_CHIBI"))
	var visual:Node=w.moon._profile_visual
	assert(visual.configure("yuki"))
	w.player_profile.active="YUKI" # isolated test, never persisted
	assert(w.hud.activate_tool("remote"))
	await frames(.2)
	assert(art().contains("/yuki/hold/"))
	# Actual entry via ordinary keys to the deep floor.
	key(KEY_SHIFT,true)
	w.set_test_input(Vector2.RIGHT)
	var wet_frames:=0
	var entry_latency:=0
	var seen:Dictionary={}
	for i in hz*7:
		await physics_frame
		await process_frame
		if in_swim(actor):
			if w.moon.visual_state!="swim":
				entry_latency+=1
				assert(entry_latency<=2,str([art(),actor.motion.elevation]))
			else:
				assert(art().contains("/yuki/hold/") and art().contains("swim-"),str([art(),actor.motion.elevation]))
				assert(w.moon.has_hand_grip() and w._equipped_art.visible)
				wet_frames+=1;seen[visual.active_cel]=true
		else:entry_latency=0
		if actor.position.x>5305. and actor.motion.grounded and actor.motion.elevation<-30.:break
	w.set_test_input(Vector2.ZERO);key(KEY_SHIFT,false)
	await frames(.2)
	assert(Basin.has_point(actor.position) and actor.motion.elevation<-25. and wet_frames>0)
	# Vertical-only resurfacing: actual positive depth delta with held Space
	# drives the registered stroke even though planar input is zero.
	var depth0:float=actor.motion.elevation
	var seen_vertical:Dictionary={}
	var old_gait:float=-1.
	key(KEY_SPACE,true)
	for i in hz*4:
		await physics_frame
		await process_frame
		if in_swim(actor) and w.moon.visual_state=="swim":
			assert(art().contains("swim-") and visual._state_is_swim)
			seen_vertical[visual.active_cel]=true
			if old_gait<0.:old_gait=visual.gait_distance
		if actor.motion.elevation>depth0+35.:break
	key(KEY_SPACE,false)
	assert(actor.motion.elevation>depth0+20. and seen_vertical.size()>=2,str([actor.motion.elevation,depth0,seen_vertical,old_gait]))
	# Keep swimming while advancing in the real basin and verify STOP.
	w.set_test_input(Vector2.RIGHT)
	key(KEY_V,true)
	await frames(.25)
	assert(in_swim(actor) and w.moon.visual_state=="swim","V must be exercised during the real swim")
	assert(not w.observer.luna_eyes_open and not visual._last_displayed.has("lens_patch"))
	assert(w.moon.has_hand_grip() and w._equipped_art.visible)
	key(KEY_V,false)
	await frames(.05)
	assert(w.observer.luna_eyes_open)
	if in_swim(actor):
		var frozen:=art();var gait:float=visual.gait_distance
		assert(w.world_clock.set_pace_scale(0.))
		await frames(.2)
		assert(art()==frozen and is_equal_approx(visual.gait_distance,gait))
		assert(w.world_clock.set_pace_scale(1.))
	w.set_test_input(Vector2.ZERO)
	# An independent named body uses empty-hand strokes in the same water.
	var npc:Body=w.spawn_named_hero("yuki",Vector2(5150,455),0.,"")
	assert(is_instance_valid(npc))
	place(npc,Vector2(5150,455))
	grant("QA_NPC_YUKI_HELD_SWIM",npc)
	npc.set_parameter("ai_enabled",false)
	assert(npc.apply_impulse(Vector2(170,0)*npc._total_mass()))
	var npc_art:Node=npc.get_meta(&"named_hero_visual")
	var npc_wet:=false
	for i in hz*3:
		await physics_frame
		await process_frame
		if in_swim(npc) and npc_art._state_is_swim:
			npc_wet=true
			assert(npc_art._sprite.texture.resource_path.contains("/yuki/swim/") and not npc_art.registered_grip().is_finite())
			break
	assert(npc_wet,str(Route.at(npc)))
	# No active isolated profile is saved. The normal player key and
	# actual named aquatic state roundtrip through the ordinary profile.
	w.player_profile.active="LUNA";assert(w.moon.configure_profile("LUNA"))
	var npcid:String=npc.entity_id
	var before:=Route.at(npc)
	var snap:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w),"",true,true))
	assert(w.restore_meadow_profile(snap))
	npc=w.entities.get_entity(npcid)
	assert(is_instance_valid(npc) and npc.can_swim() and Route.at(npc).distance_to(before)<.12)
	assert(w.active_character_key()=="LUNA" and not w.restore_player_profile_key("YUKI"))
	print("PASS Yuki real deep-basin swim, vertical-only stroke, actual held remote and independent NPC save; ",hz," ",root.size)
	quit()
