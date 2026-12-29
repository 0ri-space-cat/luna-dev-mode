extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Reg=preload("res://scripts/meadows/meadow_named_heroes.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
var w:Node
var hz:=60
var origin_id:=Reg.base_id("chibi")
var copy_id:=Reg.copy_id("chibi",1)
func _initialize():call_deferred("_test")
func frames(seconds:float):
	for i in ceili(seconds*hz):await physics_frame
	await process_frame
func body(id:String)->Node:return w.entities.get_entity(id)
func spawn(id:String,p:Vector2)->Node:
	var b:Node=w.spawn_named_hero("chibi",p,0.,id)
	assert(is_instance_valid(b),str([id,p]))
	assert(Travel._place(w,b,p,0.,w._entity_location(p)))
	b.walk_remaining=4.
	b.walk_heading=Vector2.ZERO
	return b
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	var host:=Session.instantiate()
	host.profile_path="user://custody_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	await frames(.3)
	w=host.world
	var p:=Vector2(470.,420.)
	assert(Travel._place(w,w.actor,p,0.,w._entity_location(p)))
	var source:=spawn(origin_id,p+Vector2(40,0))
	spawn(copy_id,p+Vector2(40,150))
	await frames(.1)
	var before:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w),"",true,true))
	assert(not w.wand_custody.claim(w,copy_id))
	assert(w.wand_custody.claim(w,origin_id),str([w.actor.position,source.position,w._profile_quiet(),w._can_use_scene_controls()]))
	await frames(.1)
	var original=w.projection
	assert(w.wand_pair.original==original and not w.projection.carried and not w.tool_is_carried("wand"))
	assert(not w._ground_wand.visible and not w.loose_tools.physical(w).has("wand") and not w._take_ground_wand() and not w.duplication_lake.exchange_nearby())
	var visual:Node=source.get_meta(&"named_hero_visual")
	assert(is_instance_valid(visual._custody_art) and visual._custody_art.visible and visual.registered_grip().is_finite())
	assert(not body(copy_id).has_meta(&"meadow_real_wand_holder"))
	assert(w.delayed_echo.start(w,origin_id,{copy_id:.5}))
	var born:String=w.wand_custody.create_echo(w,origin_id,1.2)
	assert(not born.is_empty() and born!=copy_id and born!=origin_id)
	var born_body:=body(born)
	assert(is_instance_valid(born_body) and born_body.position.distance_to(source.position)>source.foot_radius()+born_body.foot_radius())
	assert(is_equal_approx(w.delayed_echo.groups[origin_id].followers[born].delay,1.2))
	assert(w.wand_custody.create_echo(w,copy_id).is_empty())
	assert(w.wand_custody.create_echo(w,origin_id,4.).is_empty())
	assert(w.world_clock.set_pace_scale(0.))
	assert(w.wand_custody.create_echo(w,origin_id).is_empty())
	assert(w.world_clock.set_pace_scale(1.))
	await frames(.1)
	# Visually identical wand props prevent an obvious tell. Only one
	# physical wand identity exists and only the real holder can return it.
	assert(born_body.has_meta(&"meadow_echo_wand_pose") and not born_body.has_meta(&"meadow_real_wand_holder"))
	assert(born_body.get_meta(&"named_hero_visual")._custody_art.visible)
	assert(w.wand_pair.duplicate==null and not w.loose_tools.physical(w).has("wand"))
	source.walk_heading=Vector2.RIGHT
	source.walk_remaining=4.
	await frames(.65)
	assert(w.projection.ground_position.distance_to(source.position)<6.1 and source.position.x>p.x+41.,str([w.projection.ground_position,source.position,source.walk_heading,w.wand_custody.holder_id]))
	assert(body(copy_id).echo_active and not body(copy_id).has_meta(&"meadow_real_wand_holder") and body(copy_id).has_meta(&"meadow_echo_wand_pose"))
	assert(not w.wand_custody.reclaim(w,copy_id))
	source.walk_heading=Vector2.ZERO
	source.walk_remaining=4.
	await frames(.1)
	var held:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w),"",true,true))
	assert(held.wand_custody.holder==origin_id)
	var bad:=held.duplicate(true)
	bad.wand_custody.holder=copy_id
	assert(not w.restore_meadow_profile(bad) and w.wand_custody.holder_id==origin_id)
	bad=held.duplicate(true)
	bad.wand_custody.safe=[99000.,99000.,0.]
	assert(not w.restore_meadow_profile(bad) and w.wand_custody.holder_id==origin_id)
	assert(w.restore_meadow_profile(held),"held restore")
	await frames(.1)
	# Full world rewind, unlike the retired local motion-only rewind,
	# restores the one real wand's holder and the real echo group.
	w.world_history.reset()
	await frames(.1)
	assert(w.hud.activate_tool("time-button"))
	w.utility_artifacts.time_direction="FORWARD"
	w.utility_artifacts.time_forward.qa_disable_episodes=true
	assert(w.world_clock.set_pace_scale(4.))
	var motion:=InputEventMouseMotion.new()
	motion.position=host.frame.position+w.hud.tool_center()*host.frame.size/Vector2(host.game_viewport.size)
	root.push_input(motion,true)
	for pressed:bool in [true,false]:
		var e:=InputEventKey.new()
		e.pressed=pressed
		e.keycode=KEY_E
		e.physical_keycode=KEY_E
		root.push_input(e,true)
	assert(w.utility_artifacts.time_forward.active())
	while w.utility_artifacts.time_forward.active():await physics_frame
	assert(w.utility_artifacts.time_forward.last_result=="COMPLETED")
	assert(w.world_clock.set_pace_scale(1.))
	assert(w.wand_custody.holder_id==origin_id)
	w.utility_artifacts.time_direction="REWIND"
	for pressed:bool in [true,false]:
		var e:=InputEventKey.new()
		e.pressed=pressed
		e.keycode=KEY_E
		e.physical_keycode=KEY_E
		root.push_input(e,true)
	for i in 12:
		await process_frame
		if host!=current_scene:break
	assert(host!=current_scene)
	host=current_scene
	w=host.world
	await frames(.1)
	assert(w.wand_custody.holder_id==origin_id and not w._ground_wand.visible)
	source=body(origin_id)
	assert(source.has_meta(&"meadow_real_wand_holder") and source.get_meta(&"named_hero_visual")._custody_art.visible)
	assert(Travel._place(w,w.actor,source.position+Vector2(-40,0),0.,source.location_id))
	assert(w.wand_custody.reclaim(w,origin_id))
	await frames(.1)
	assert(w.projection.carried and w.wand_pair.held==w.WandPair.ORIGINAL and not source.has_meta(&"meadow_real_wand_holder") and not source.get_meta(&"named_hero_visual")._custody_art.visible)
	assert(not body(copy_id).has_meta(&"meadow_echo_wand_pose") and not body(copy_id).get_meta(&"named_hero_visual")._custody_art.visible)
	assert(w.wand_custody.claim(w,origin_id))
	assert(w.wand_custody.drop(w,origin_id))
	await frames(.1)
	assert(w._ground_wand.visible and not w.wand_custody.active() and w.loose_tools.physical(w).has("wand"))
	assert(w._take_ground_wand())
	assert(w.restore_meadow_profile(before))
	assert(w.projection.carried and not w.wand_custody.active())
	assert(w.restore_meadow_profile(held))
	await frames(.1)
	source=body(origin_id)
	# If the real holder disappears the same wand recovers on support.
	source.set_stowed(true)
	await frames(.2)
	assert(not w.wand_custody.active() and w._ground_wand.visible and w.loose_tools.physical(w).has("wand"))
	print("WAND CUSTODY PASS ",hz," ",root.size)
	quit()
