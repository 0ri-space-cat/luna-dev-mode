extends SceneTree
# Imported illustrated swimming in the real F6 deep basin. Fixture
# injects an incomplete artwork adapter only; public profile stays gated.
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
	host.profile_path="user://toffi_swim_%d.json"%OS.get_process_id();host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	await frames(.3)
	w=host.world
	var actor:Body=w.actor
	for identity in ["LEVEL_SWIM_FOX","LEVEL_SWIM_TURTLE"]:
		w.entities.get_entity(identity).set_parameter("ai_enabled",false)
	w._fox.set_parameter("ai_enabled",false)
	assert(Travel.move_to_address(w,actor,Third,"entry"))
	assert(Bank.motion_group("toffi",Bank.motion_document("toffi"),"swim",true).size()==20)
	# An independent named body uses empty-hand strokes in the same water.
	var npc:Body=w.spawn_named_hero("toffi",Vector2(5150,455),0.,"")
	assert(is_instance_valid(npc))
	place(npc,Vector2(5150,455))
	grant("QA_NPC_TOFFI_SWIM",npc)
	npc.set_parameter("ai_enabled",false)
	assert(npc.apply_impulse(Vector2(170,0)*npc._total_mass()))
	var npc_art:Node=npc.get_meta(&"named_hero_visual")
	var npc_wet:=false
	for i in hz*3:
		await physics_frame
		await process_frame
		if in_swim(npc) and npc_art._state_is_swim:
			npc_wet=true
			assert(npc_art._sprite.texture.resource_path.contains("/toffi/swim/") and not npc_art.registered_grip().is_finite())
			break
	assert(npc_wet,str(Route.at(npc)))
	# No active incomplete profile is saved. The normal player key and
	# actual named aquatic state roundtrip through the ordinary profile.
	var npcid:String=npc.entity_id
	var before:=Route.at(npc)
	var snap:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w),"",true,true))
	assert(w.restore_meadow_profile(snap))
	npc=w.entities.get_entity(npcid)
	assert(is_instance_valid(npc) and npc.can_swim() and Route.at(npc).distance_to(before)<.12)
	assert(w.active_character_key()=="LUNA" and not w.restore_player_profile_key("TOFFI"))
	print("PASS Toffi independent real deep-basin swim, own empty-hand sprites and save; ",hz," ",root.size)
	quit()
