extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Sockets=preload("res://scripts/meadows/meadow_ability_sockets.gd")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Fixture="res://tests/fixtures/meadow_basin_catalog.json"
const Third="QA_SPATIAL_TEMPLATE"
var w:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(t:float):
	for i in ceili(t*hz):await physics_frame
	await process_frame
func tap(code:Key):
	for pressed:bool in [true,false]:
		var e:=InputEventKey.new()
		e.pressed=pressed
		e.keycode=code
		e.physical_keycode=code
		w._input(e)
func aim(point:Vector2):
	var e:=InputEventMouseMotion.new()
	e.position=point
	root.push_input(e,true)
func place(body:Body,point:Vector2,location:String):
	assert(not body.is_attached() and not body.has_passenger())
	assert(Travel._place(w,body,point,0.,location),str([body.entity_id,point]))
func prepare(body:Body,size:=.6,mass:=1.):
	assert(body.set_parameter("ai_enabled",false) and body.set_parameter("behavior_mode","IDLE") and body.set_parameter("pickable",true) and body.set_parameter("size",size) and body.set_parameter("mass",mass))
func drag(source:Vector2,target:Vector2):
	var press:=InputEventMouseButton.new()
	press.position=source
	press.button_index=MOUSE_BUTTON_LEFT
	press.pressed=true
	root.push_input(press,true)
	var travel:=InputEventMouseMotion.new()
	travel.position=target
	travel.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(travel,true)
	var release:=InputEventMouseButton.new()
	release.position=target
	release.button_index=MOUSE_BUTTON_LEFT
	root.push_input(release,true)
func screen(point:Vector2)->Vector2:
	return root.get_canvas_transform()*point
func grip(body:Body,expected_scale:Vector2,fauna:bool):
	var a:Body=w.actor
	assert(body.is_carried_by(a) and body.position.is_equal_approx(a.position) and not body.motion.grounded)
	assert(is_equal_approx(body.motion.elevation,a.motion.elevation+a._attachment_height(true)))
	var art:Sprite2D=w._visual_for_target(body.entity_id)
	var row:Dictionary=w.carry_interaction.tracks[a.entity_id]
	assert(row.body==body and row.progress>=.999 and art.z_index==4)
	assert(w.moon.visual_state=="carry" and art.scale.is_equal_approx(expected_scale),str([art.scale,expected_scale]))
	assert(Sockets.art_pin(art,"carry",Vector2(.5,.94)).distance_to(body.to_global(row.palm))<2., "existing art must be pinned in the actual palm")
	if fauna:assert(art.pose=="held" and not art.ground_contact.visible)
	else:assert(not body.get_meta(&"loose_contact").visible)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	var host:=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://universal_carry.json"
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	var a:Body=w.actor
	var fox:Body=w._fox
	var turtle:Body=w.entities.get_entity("LEVEL_SWIM_TURTLE")
	prepare(fox)
	prepare(turtle)
	place(a,Vector2(390,440),w.LevelID)
	place(fox,Vector2(490,510),w.LevelID)
	place(turtle,Vector2(413,440),w.LevelID)
	w.moon.direction=&"east"
	await frames(.15)
	# Negative cases: dead natural fauna, physically too heavy, not
	# pickable, wrong facing. Ordinary inanimate food remains eligible.
	assert(turtle.set_parameter("alive",false))
	tap(KEY_F)
	assert(not a.has_passenger(),"dead fauna is not an ordinary inanimate object")
	assert(turtle.set_parameter("alive",true))
	assert(turtle.set_parameter("mass",4.))
	tap(KEY_F)
	assert(not a.has_passenger())
	assert(turtle.set_parameter("mass",1.) and turtle.set_parameter("pickable",false))
	tap(KEY_F)
	assert(not a.has_passenger())
	assert(turtle.set_parameter("pickable",true))
	w.moon.direction=&"west"
	tap(KEY_F)
	assert(not a.has_passenger())
	w.moon.direction=&"east"
	# A physically occupied hand volume above the carrier refuses pickup.
	var blocker:Body=w.entities.get_entity("LEVEL_SWIM_FOX")
	prepare(blocker)
	place(blocker,a.position,w.LevelID)
	blocker.motion.elevation=a.body_height()+5.
	blocker.motion.grounded=false
	blocker._sync_projection()
	tap(KEY_F)
	assert(not a.has_passenger())
	place(blocker,Vector2(5105,535),Third)
	# The closer but incompatible fox must not steal F from the valid turtle.
	assert(fox.set_parameter("mass",4.))
	place(fox,Vector2(411,430),w.LevelID)
	place(turtle,Vector2(415,450),w.LevelID)
	await frames(.12)
	var original_art:Sprite2D=w._visual_for_target(turtle.entity_id)
	var original_scale:=original_art.scale
	var turtle_size:float=turtle.body_size
	var identities:Array=w.entities.list_ids()
	var bag:Array=w.backpack.items.duplicate()
	assert(turtle.record.set_component("ABILITY_SET",{"instances":{"HAND_GLOW":{"ability_id":"GLOW","enabled":true,"protected":false}}}))
	var token:Dictionary=turtle.record.get_components()
	tap(KEY_F)
	assert(turtle.is_carried_by(a),"F must choose the actual compatible turtle instead of hard-coding the meadow fox")
	await frames(.4)
	grip(turtle,original_scale,true)
	# R is not a second drop key; opening the bag is neither release nor stow.
	tap(KEY_R)
	assert(turtle.is_carried_by(a))
	tap(KEY_I)
	assert(w.hud.bag_open and turtle.is_carried_by(a) and w.backpack.items==bag)
	tap(KEY_I)
	assert(not w.hud.bag_open)
	w.set_test_input(Vector2(-.3,0))
	await frames(.18)
	w.set_test_input(Vector2.ZERO)
	await frames(.1)
	grip(turtle,original_scale,true)
	# STOP can exempt Luna but freeze the passenger's own animation clock.
	# Its existing visual still follows the moving carrier's actual grip.
	w.world_clock.affects_luna=false
	assert(w.world_clock.set_pace_scale(0.))
	var stop_start:=a.position
	w.set_test_input(Vector2(-.35,0))
	await frames(.15)
	w.set_test_input(Vector2.ZERO)
	await frames(.06)
	assert(a.position.distance_to(stop_start)>.2 and turtle.world_motion_scale==0.)
	grip(turtle,original_scale,true)
	tap(KEY_F)
	await frames(.08)
	assert(not turtle.is_attached() and not turtle.motion.grounded and turtle.world_motion_scale==0.)
	var frozen_art:Sprite2D=w._visual_for_target(turtle.entity_id)
	assert(frozen_art.z_index==0 and frozen_art.position.is_equal_approx(Vector2(0,-turtle.motion.elevation)) and frozen_art.ground_contact.visible,"frozen released art must leave the hand immediately")
	assert(w.world_clock.set_pace_scale(1.))
	for i in hz*3:
		if turtle.motion.grounded:break
		await physics_frame
	assert(turtle.motion.grounded)
	place(fox,Vector2(480,490),w.LevelID)
	place(a,turtle.position-Vector2(23,0),w.LevelID)
	w.moon.direction=&"east"
	await frames(.12)
	tap(KEY_F)
	await frames(.35)
	grip(turtle,original_scale,true)
	# The actual authored gate and save/load retain this non-fox pair.
	place(fox,Vector2(480,490),w.LevelID)
	tap(KEY_E)
	await frames(.35)
	assert(a.location_id==Third and turtle.location_id==Third)
	grip(turtle,original_scale,true)
	assert(w.save_meadow_profile())
	assert(Profile.load_scene(host,host.profile_path))
	host=current_scene
	w=host.world
	a=w.actor
	turtle=w.entities.get_entity("LEVEL_SWIM_TURTLE")
	fox=w._fox
	await frames(.35)
	grip(turtle,original_scale,true)
	assert(turtle.record.get_components()==token and turtle.body_size==turtle_size and w.entities.list_ids()==identities and w.backpack.items==bag)
	assert(w.hud.activate_tool("time-button"))
	# Explicit E over the held tool, rather than accidentally taking the
	# adjacent gate. The same key has a distinct physical context.
	aim(w.hud.tool_center())
	assert(w._interaction_context(w._pointer_for_action())=="TIME")
	tap(KEY_E)
	assert(not w.utility_artifacts.time_forward.active() and a.location_id==Third,"existing FORWARD restriction for attachments remains")
	await frames(1.2)
	var mark:Dictionary=w.world_history._records.back()
	var saved:Dictionary=JSON.parse_string(mark.encoded.get_string_from_utf8())
	assert(saved.world.entities.any(func(row):return row.id==turtle.entity_id and row.attachment.carrier_id==a.entity_id and row.attachment.carried))
	aim(root.size*.5)
	assert(w._interaction_context(w._pointer_for_action())=="GATE")
	tap(KEY_E)
	await frames(.32)
	assert(a.location_id==w.LevelID and turtle.location_id==w.LevelID)
	tap(KEY_F)
	await frames(.4)
	assert(not a.has_passenger() and not turtle.is_attached() and turtle.motion.grounded)
	var released:Sprite2D=w._visual_for_target(turtle.entity_id)
	assert(released.z_index==0 and released.ground_contact.visible and released.pose!="held" and released.scale.is_equal_approx(original_scale))
	# Ordinary world clock records a preceding mounted/carry state; use
	# actual E over the time-button rather than node-level snapshot tricks.
	assert(w.world_clock.set_pace_scale(4.))
	while w.world_history.now<float(mark.stamp)+60.12:await physics_frame
	assert(w.world_clock.set_pace_scale(1.))
	assert(w.hud.activate_tool("time-button"))
	assert(w.world_history.selection().stamp==mark.stamp)
	w.utility_artifacts.time_direction="REWIND"
	aim(w.hud.tool_center())
	assert(w._interaction_context(w._pointer_for_action())=="TIME")
	tap(KEY_E)
	for i in 12:
		await process_frame
		if current_scene!=host:break
	assert(current_scene!=host)
	host=current_scene
	w=host.world
	a=w.actor
	turtle=w.entities.get_entity("LEVEL_SWIM_TURTLE")
	await frames(.35)
	assert(a.location_id==Third and turtle.location_id==Third)
	grip(turtle,original_scale,true)
	assert(turtle.record.get_components()==token and w.backpack.items==bag and w.entities.list_ids()==identities)
	# Real F release and an ordinary food item exposed by the real bag drag:
	# while held it cannot also be stored, consumed, or duplicated in a slot.
	tap(KEY_F)
	await frames(.4)
	assert(turtle.motion.grounded and not turtle.is_attached())
	assert(w.hud.activate_tool("wand"))
	aim(root.size*.5)
	assert(w._interaction_context(w._pointer_for_action())=="GATE")
	tap(KEY_E)
	await frames(.2)
	assert(a.location_id==w.LevelID)
	place(a,Vector2(580,445),w.LevelID)
	place(w._fox,Vector2(800,490),w.LevelID)
	w.cam.position_smoothing_enabled=false
	await frames(.15)
	var donut:Body=w.entities.get_entity("DONUT")
	assert(donut.stowed)
	var slot:int=w.backpack.items.find("DONUT")
	tap(KEY_I)
	await frames(.1)
	drag(w.hud.slot_visual_rect(slot).get_center(),screen(Vector2(607,445)))
	await frames(.7)
	assert(not donut.stowed and donut.motion.grounded and w.backpack.items.count("DONUT")==0)
	tap(KEY_I)
	place(a,donut.position-Vector2(23,0),w.LevelID)
	w.moon.direction=&"east"
	await frames(.12)
	var donut_art:Sprite2D=w._visual_for_target("DONUT")
	var food_scale:=donut_art.scale
	tap(KEY_F)
	await frames(.4)
	grip(donut,food_scale,false)
	assert(not donut.stowed and not w._bag_body_reachable(donut) and w.backpack.items.count("DONUT")==0)
	tap(KEY_I)
	await frames(.08)
	drag(donut_art.get_global_transform_with_canvas().origin,w.hud.slot_visual_rect(slot).get_center())
	assert(donut.is_carried_by(a) and not donut.stowed and w.backpack.items.count("DONUT")==0)
	tap(KEY_I)
	tap(KEY_F)
	for i in 120:
		if donut.motion.grounded:break
		await physics_frame
	await process_frame
	assert(not donut.is_attached() and donut.motion.grounded and donut_art.z_index==0 and donut.get_meta(&"loose_contact").visible,str([donut.is_attached(),donut.motion.grounded,donut.motion.elevation,donut.motion.vertical_speed,donut_art.z_index,donut.get_meta(&"loose_contact").visible,a.position,donut.position,w._drag_id,w.hud.bag_open]))
	tap(KEY_I)
	await frames(.08)
	drag(donut_art.get_global_transform_with_canvas().origin,w.hud.slot_visual_rect(slot).get_center())
	assert(donut.stowed and w.backpack.items.count("DONUT")==1 and w.entities.get_entity("DONUT")==donut)
	assert(w.entities.list_ids()==identities)
	tap(KEY_I)
	# An invisible species remains governed by perception, even if its
	# actual pickup parameter is enabled. Its own native art is reusable.
	var emot:Body=w.entities.get_entity(w.utility_artifacts.antimemetic.EMOT)
	prepare(emot)
	place(a,Vector2(580,445),w.LevelID)
	place(emot,Vector2(603,445),w.LevelID)
	w.moon.direction=&"east"
	assert(a.set_parameter("see_invisible",false))
	w.utility_artifacts.antimemetic.present(0.)
	assert(not emot.visible)
	tap(KEY_F)
	assert(not a.has_passenger(),"an unseen body is not a visible F candidate")
	assert(w.utility_artifacts.antimemetic.awaken_sight_from_toffi())
	await frames(.12)
	assert(emot.visible)
	tap(KEY_F)
	await frames(.4)
	assert(emot.is_carried_by(a) and w.moon.visual_state=="carry" and not emot.get_meta(&"meadow_ground_contact").visible)
	var emot_art:Sprite2D=w._visual_for_target(emot.entity_id)
	var emot_row:Dictionary=w.carry_interaction.tracks[a.entity_id]
	assert(Sockets.art_pin(emot_art,"carry",Vector2(.5,.94)).distance_to(emot.to_global(emot_row.palm))<2.)
	w.set_luna_eyes(false)
	await frames(.12)
	assert(not emot.visible and emot.is_carried_by(a),"carry must not reveal a hidden creature")
	tap(KEY_F)
	for i in 120:
		if emot.motion.grounded:break
		await physics_frame
	assert(not emot.is_attached() and emot.motion.grounded and not emot.visible and emot_art.z_index==0)
	w.set_luna_eyes(true)
	await frames(.12)
	assert(emot.visible and emot.get_meta(&"meadow_ground_contact").visible and w.entities.list_ids()==identities)
	print("PASS F6 UNIVERSAL CARRY: weight/facing/upper obstruction, turtle grip + STOP + group gate/save/rewind, food grip + real bag identity, Emot sight ",hz," ",root.size)
	current_scene.queue_free()
	await process_frame
	quit()
