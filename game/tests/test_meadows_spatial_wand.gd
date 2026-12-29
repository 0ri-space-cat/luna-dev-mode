extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Geometry=preload("res://scripts/meadows/meadow_lake_geometry.gd")
const Pair=preload("res://scripts/skeleton/wand_pair_2d.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
var host:Node
var w:Node
var hz:=60
var left:=false
func _initialize():call_deferred("_test")
func frames(seconds:float):
	for i in ceili(seconds*hz):await physics_frame
	await process_frame
func key(code:Key,down:bool):
	var e:=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=down
	w.get_viewport().push_input(e,true)
func tap(code:Key):
	key(code,true)
	key(code,false)
func mouse(p:Vector2,down:bool):
	left=down
	var e:=InputEventMouseButton.new()
	e.position=p
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=down
	w.get_viewport().push_input(e,true)
func motion(p:Vector2):
	var e:=InputEventMouseMotion.new()
	e.position=p
	e.button_mask=MOUSE_BUTTON_MASK_LEFT if left else 0
	w.get_viewport().push_input(e,true)
func screen(p:Vector2)->Vector2:return w.get_viewport().get_canvas_transform()*p
func place(b:Node,p:Vector2,h:=0.):
	assert(Travel._place(w,b,p,h,w._entity_location(p)),str([b.entity_id,p,h]))
func settle():
	w.cam.position_smoothing_enabled=false
	w._update_camera()
	w.cam.force_update_scroll()
	await frames(.15)
func cast(point:Vector2):
	motion(screen(point))
	key(KEY_SHIFT,true)
	tap(KEY_Q)
	key(KEY_SHIFT,false)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://spatial_wand_%s.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.35)
	w=host.world
	var luna:Node=w.actor
	var fox:Node=w._fox
	var turtle:Node
	assert(w.magic.slots==[0,1,2,3])
	# True physical second wand, normal drag, Z editor and E exchange.
	place(luna,Geometry.MEADOW_GATE-Vector2(45,0))
	tap(KEY_E)
	await frames(.15)
	assert(w.duplication_lake.inside())
	var wet:=Geometry.deep_contact(Geometry.ART.position.x+640)
	place(luna,wet+Vector2(0,68))
	await settle()
	var slot:Vector2=w.hud.tool_center()
	mouse(slot,true)
	motion(screen(wet))
	await frames(.8)
	mouse(screen(wet),false)
	await frames(.2)
	assert(w.wand_pair.duplicate!=null)
	motion(screen(w.wand_pair.other().ground_position-Vector2(0,5)))
	tap(KEY_H)
	assert(w.editor.visible and w._target==Pair.DUPLICATE)
	assert(not w.commit_target(Pair.DUPLICATE,{"SPELL_ENABLED_4":true,"SPELL_POWER_4":180}))
	assert(w.magic.loadouts[Pair.DUPLICATE].slots==[0,1,2,3])
	assert(not w.commit_target(Pair.DUPLICATE,{"SPELL_ENABLED_12":true,"SPELL_ENABLED_0":false}))
	assert(w.commit_target(Pair.DUPLICATE,{"SPELL_ENABLED_4":true,"SPELL_ENABLED_5":true,"SPELL_ENABLED_0":false,"SPELL_ENABLED_1":false,"SPELL_POWER_4":180,"SPELL_POWER_5":180}))
	assert(w.magic.loadouts[Pair.DUPLICATE].slots==[4,5,2,3])
	assert(w.magic.loadouts[Pair.ORIGINAL].slots==[0,1,2,3])
	place(luna,w.wand_pair.other().ground_position+Vector2(24,0))
	await settle()
	tap(KEY_E)
	await frames(.1)
	assert(w.wand_pair.retained==Pair.DUPLICATE)
	# Real default region, two living bodies with stable independent IDs.
	place(luna,Vector2(670,470))
	place(fox,Vector2(540,575))
	assert(w.hud.activate_tool("catalog"))
	var summons=w.utility_artifacts.summons
	assert(summons.begin({"id":"turtle","label":"Черепашка","studied":true,"available":true,"portrait":w.TURTLE_CELS[0]},"original",Vector2(760,470)))
	var rain=summons.pending.get_child(0)
	rain.set_process(false)
	rain.advance(rain.LENGTH+.01)
	await frames(.15)
	var turtle_id:String=summons.live_id
	turtle=w.entities.get_entity(turtle_id)
	assert(is_instance_valid(turtle))
	assert(w.hud.activate_tool("wand"))
	place(luna,Vector2(510,450))
	place(fox,Vector2(660,450))
	place(turtle,Vector2(760,470))
	fox.set_parameter("ai_enabled",false)
	turtle.set_parameter("ai_enabled",false)
	if "--qa-hug-swap" in OS.get_cmdline_user_args():
		await settle()
		tap(KEY_2)
		assert(w.magic.selected==5 and w.wand_pair.retained==Pair.DUPLICATE)
		assert(fox.record.set_component("ABILITY_SET",{"instances":{"QA_HUG_SWAP_TOKEN":{"ability_id":"STRONG_HUG","enabled":true,"protected":false}}}))
		turtle.set_relation_cards({"fox":"HOSTILE","LUNA":"NEUTRAL"})
		place(luna,Vector2(510,450))
		place(fox,Vector2(590,450))
		place(turtle,fox.position+Vector2(fox.foot_radius()+turtle.foot_radius()+8.,0))
		await settle()
		var hug=w.module_runtime.hug
		assert(w.module_runtime.directed.request(fox,"STRONG_HUG",turtle))
		await frames(.15)
		assert(hug.active(fox) and hug.incoming(turtle)==fox)
		var a:Vector2=luna.position
		var b:Vector2=turtle.position
		var witnesses:Array=[]
		hug.released.connect(func(src,dst,reason):witnesses.append([src,dst,reason,luna.position,turtle.position]))
		cast(turtle.position-Vector2(0,turtle.body_height()*.5))
		assert(not hug.active(fox) and witnesses==[[fox.entity_id,turtle_id,"SPATIAL_MAGIC",b,a]],str([witnesses,luna.position,turtle.position,a,b]))
		assert(luna.position.is_equal_approx(b) and turtle.position.is_equal_approx(a) and not turtle.has_meta(&"strong_hug_held") and fox.sleep_remaining<=0.)
		print("PASS STRONG_HUG/SWAP: real second wand Q commits both before releasing the held opponent ",hz," ",root.size)
		host.queue_free()
		await process_frame
		quit()
		return
	if "--qa-grip-swap" in OS.get_cmdline_user_args():
		await settle()
		tap(KEY_2)
		assert(w.magic.selected==5 and w.wand_pair.retained==Pair.DUPLICATE)
		# Release observers must see both already-committed swap positions,
		# never a partial physical exchange.
		assert(fox.record.set_component("ABILITY_SET",{"instances":{"QA_GRIP_SWAP_TOKEN":{"ability_id":"CLAW_GRIP","enabled":true,"protected":false}}}))
		place(luna,Vector2(510,450))
		place(fox,luna.position+Vector2(luna.foot_radius()+fox.foot_radius()+8.,0))
		await settle()
		var grip=w.module_runtime.grip
		assert(w.module_runtime.directed.request(fox,"CLAW_GRIP",luna))
		await frames(.15)
		assert(grip.active(fox) and grip.incoming(luna)==fox)
		var a:Vector2=luna.position
		var b:Vector2=fox.position
		var witnesses:Array=[]
		grip.released.connect(func(src,dst,reason):witnesses.append([src,dst,reason,luna.position,fox.position]))
		cast(fox.position-Vector2(0,fox.body_height()*.5))
		assert(not grip.active(fox) and witnesses==[[fox.entity_id,luna.entity_id,"SPATIAL_MAGIC",b,a]],str([witnesses,luna.position,fox.position,a,b]))
		assert(luna.position.is_equal_approx(b) and fox.position.is_equal_approx(a))
		print("PASS CLAW_GRIP/SWAP: real second wand Q commits both bodies before the release signal ",hz," ",root.size)
		host.queue_free()
		await process_frame
		quit()
		return
	await settle()
	tap(KEY_1)
	assert(w.magic.selected==4)
	var before_mana:float=w.mana
	var origin:Vector2=luna.position
	var goal:=Vector2(585,450)
	cast(goal)
	assert(luna.position.is_equal_approx(goal),str(["blink",luna.position,goal,w.mana]))
	assert(is_equal_approx(w.mana,before_mana-12.) and w.magic.cooldowns[4]>2.9)
	var after_blink:Dictionary=Profile.make(w)
	assert(not after_blink.is_empty())
	var cost:float=w.mana
	cast(origin)
	assert(luna.position.is_equal_approx(goal) and is_equal_approx(w.mana,cost),"cooldown cannot be skipped")
	w.magic.cooldowns[4]=0.
	cast(fox.position)
	assert(luna.position.is_equal_approx(goal) and is_equal_approx(w.mana,cost),"occupied destination rejected")
	cast(Vector2(900,450))
	assert(luna.position.is_equal_approx(goal) and is_equal_approx(w.mana,cost),"range rejected")
	var wall:Dictionary={"bounds":Rect2(620,425,5,55),"height":250.,"layer":1}
	w._walls.append(wall)
	cast(Vector2(640,450))
	assert(luna.position.is_equal_approx(goal) and is_equal_approx(w.mana,cost),"real wall rejects local shift")
	tap(KEY_2)
	var start:Vector2=fox.position
	cast(fox.position-Vector2(0,fox.body_height()*.5))
	assert(luna.position.is_equal_approx(goal) and fox.position.is_equal_approx(start) and is_equal_approx(w.mana,cost),"both sides unchanged by blocked swap")
	w._walls.erase(wall)
	cast(fox.position-Vector2(0,fox.body_height()*.5))
	assert(luna.position.is_equal_approx(start) and fox.position.is_equal_approx(goal),str(["swap",luna.position,fox.position]))
	assert(is_equal_approx(w.mana,cost-16.) and w.magic.cooldowns[5]>3.9)
	assert(luna.motion._safe_position.is_equal_approx(start) and fox.motion._safe_position.is_equal_approx(goal))
	var after_swap:Dictionary=Profile.make(w)
	assert(not after_swap.is_empty())
	assert(Profile.restore(w,after_blink))
	luna=w.actor
	fox=w._fox
	assert(luna.position.is_equal_approx(goal) and fox.position.is_equal_approx(start) and w.magic.slots==[4,5,2,3] and w.magic.cooldowns[4]>2.9)
	assert(Profile.restore(w,after_swap))
	luna=w.actor
	fox=w._fox
	assert(luna.position.is_equal_approx(start) and fox.position.is_equal_approx(goal) and w.magic.cooldowns[5]>3.9)
	turtle=w.entities.get_entity(turtle_id)
	w.magic.cooldowns[5]=0.
	await settle()
	var prior:Vector2=turtle.position
	var from:Vector2=luna.position
	cast(turtle.position-Vector2(0,turtle.body_height()*.5))
	assert(luna.position.is_equal_approx(prior) and turtle.position.is_equal_approx(from),"same law on turtle")
	# The slot remains selected across save/load; never make spare
	# unsupported spell definitions castable by forged profile data.
	var valid:Dictionary=Profile.make(w)
	var invalid:Dictionary=valid.duplicate(true)
	invalid.magic.loadouts[Pair.DUPLICATE].slots[0]=12
	assert(not Profile.restore(w,invalid))
	assert(w.magic.slots==[4,5,2,3])
	# A physical flight-capable target can exchange unequal elevation;
	# the caster must retain her old safe anchor while airborne.
	place(luna,Vector2(510,450))
	place(fox,Vector2(620,450))
	var donor:Node=w.utility_artifacts.reality_stamp.lamp
	var token:="QA_SPATIAL_WAND_FLIGHT"
	assert(donor.record.set_component("ABILITY_SET",{"instances":{token:{"ability_id":"FLY","enabled":true,"protected":false}}}))
	var bank=w.utility_artifacts.module_bank
	assert(bank.move_instance(luna.entity_id,donor.entity_id,token,true) and bank.move_instance(luna.entity_id,fox.entity_id,token,false))
	assert(fox.can_fly())
	fox.motion.elevation=60.
	fox.motion.grounded=false
	fox.motion.vertical_speed=0.
	fox._sync_projection()
	w.magic.cooldowns[5]=0.
	w.mana=100.
	await settle()
	var height:float=fox.motion.elevation
	var anchor:Vector2=luna.motion._safe_position
	assert(height>20.)
	cast(fox.position-Vector2(0,height+fox.body_height()*.5))
	assert(not luna.motion.grounded and is_equal_approx(luna.motion.elevation,height) and luna.position.is_equal_approx(Vector2(620,450)),str(["air swap",luna.position,luna.motion.elevation,height]))
	assert(luna.motion._safe_position==anchor and fox.motion.grounded and fox.position.is_equal_approx(anchor))
	await frames(1.0)
	assert(luna.motion.grounded)
	# Actual saved scene and time-button restore. Wait for a real captured frame
	# with the new wand/loadout and the ground-swapped positions.
	assert(w.save_meadow_profile())
	var path:String=host.profile_path
	assert(Profile.load_scene(host,path))
	host=current_scene
	w=host.world
	await frames(1.3)
	assert(w.magic.slots==[4,5,2,3])
	var mark:Dictionary=w.world_history.selection(.1)
	assert(not mark.is_empty())
	var expected_luna:Vector2=w.actor.position
	var expected_fox:Vector2=w._fox.position
	tap(KEY_1)
	w.mana=100.
	await settle()
	cast(expected_luna+Vector2(0,65))
	assert(not w.actor.position.is_equal_approx(expected_luna))
	assert(w.world_clock.set_pace_scale(4.))
	while w.world_history.now<float(mark.stamp)+60.12:await physics_frame
	assert(w.world_clock.set_pace_scale(1.))
	assert(w.hud.activate_tool("time-button") and w.world_history.selection().stamp==mark.stamp)
	w.utility_artifacts.time_direction="REWIND"
	tap(KEY_E)
	for i in 12:
		await process_frame
		if host!=current_scene:break
	assert(host!=current_scene)
	host=current_scene
	w=host.world
	assert(w.actor.position.is_equal_approx(expected_luna) and w._fox.position.is_equal_approx(expected_fox) and w.magic.slots==[4,5,2,3])
	print("MEADOWS SPATIAL WAND OK: real second wand/4 slots, blink, atomic fox and turtle swap, airborne anchor, blocked/range/cooldown, rejected forged profile, save and real rewind ",hz)
	quit()
