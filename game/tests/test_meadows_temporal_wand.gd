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
	host.profile_path="user://temporal_wand_%s.json"%OS.get_process_id()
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
	assert(not w.commit_target(Pair.DUPLICATE,{"SPELL_ENABLED_6":true,"SPELL_POWER_6":2}))
	assert(w.magic.loadouts[Pair.DUPLICATE].slots==[0,1,2,3])
	assert(not w.commit_target(Pair.DUPLICATE,{"SPELL_ENABLED_12":true,"SPELL_ENABLED_0":false}))
	assert(w.commit_target(Pair.DUPLICATE,{"SPELL_ENABLED_6":true,"SPELL_ENABLED_7":true,"SPELL_ENABLED_0":false,"SPELL_ENABLED_1":false,"SPELL_POWER_6":2,"SPELL_POWER_7":3}))
	assert(w.magic.loadouts[Pair.DUPLICATE].slots==[6,7,2,3])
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
	place(fox,Vector2(600,450))
	place(turtle,Vector2(760,470))
	fox.set_parameter("ai_enabled",false)
	turtle.set_parameter("ai_enabled",false)
	var hug_test:bool="--qa-hug-stasis" in OS.get_cmdline_user_args()
	if hug_test or "--qa-grip-stasis" in OS.get_cmdline_user_args():
		var ability:="STRONG_HUG" if hug_test else "CLAW_GRIP"
		await settle()
		tap(KEY_2)
		assert(w.magic.selected==7 and w.wand_pair.retained==Pair.DUPLICATE)
		# The actual contact exists before the regular Q cast. Stasis must
		# release it at the committed spell, not drag the frozen victim.
		assert(fox.record.set_component("ABILITY_SET",{"instances":{"QA_GRIP_STASIS_TOKEN":{"ability_id":ability,"enabled":true,"protected":false}}}))
		place(luna,Vector2(510,450))
		place(fox,Vector2(590,450))
		place(turtle,fox.position+Vector2(fox.foot_radius()+turtle.foot_radius()+8.,0))
		await settle()
		var grip=w.module_runtime.hug if hug_test else w.module_runtime.grip
		if hug_test:turtle.set_relation_cards({"fox":"HOSTILE","LUNA":"NEUTRAL"})
		assert(w.module_runtime.directed.request(fox,ability,turtle))
		await frames(.25)
		assert(grip.active(fox) and grip.incoming(turtle)==fox)
		var hp:int=turtle.get_parameter("health")
		var at:Vector2=turtle.position
		var why:Array=[]
		grip.released.connect(func(a,b,r):why.append([a,b,r]))
		cast(turtle.position-Vector2(0,turtle.body_height()*.5))
		assert(turtle.magic_stasis_remaining==3. and not grip.active(fox) and why==[[fox.entity_id,turtle_id,"STASIS"]],str(why))
		await frames(.5)
		assert(turtle.position==at and turtle.get_parameter("health")==hp and not grip.active(fox))
		assert(w.save_meadow_profile())
		var grip_path:String=host.profile_path
		assert(Profile.load_scene(host,grip_path))
		host=current_scene
		w=host.world
		turtle=w.entities.get_entity(turtle_id)
		fox=w._fox
		grip=w.module_runtime.hug if hug_test else w.module_runtime.grip
		assert(turtle.magic_stasis_remaining>2.3 and not grip.active(fox))
		assert(float(grip.states[fox.entity_id].get("recovery" if hug_test else "cooldown",0.))>0.)
		if hug_test:assert(fox.sleep_remaining<=0. and not turtle.has_meta(&"strong_hug_held"))
		print("PASS ",ability,"/STASIS: real second wand Q releases actual contact before freezing, saves timer and recovery ",hz," ",root.size)
		host.queue_free()
		await process_frame
		for file in [grip_path,grip_path+".bak",grip_path+".cfg"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
		quit()
		return
	await settle()
	tap(KEY_1)
	assert(w.magic.selected==6)
	# A fresh checkpoint is intentionally insufficient.
	var mana:float=w.mana
	cast(fox.position-Vector2(0,fox.body_height()*.5))
	assert(is_equal_approx(w.mana,mana) and w.magic.cooldowns[6]==0.)
	var past:Vector2=fox.position
	await frames(2.6)
	assert(fox.apply_impulse(Vector2(130.,0.),0.))
	await frames(.5)
	var live:Vector2=fox.position
	assert(live.distance_to(past)>25. and live.distance_to(luna.position)<155.,str([live,past]))
	assert(w.world_history.echo_position(fox.entity_id,fox.get_instance_id()+1,fox.location_id,2.,fox.local_history_epoch)==Vector3.INF)
	# Past position is not a license to overwrite a currently occupied space.
	place(turtle,past)
	await settle()
	mana=w.mana
	cast(fox.position-Vector2(0,fox.body_height()*.5))
	assert(is_equal_approx(w.mana,mana) and w.magic.cooldowns[6]==0.)
	place(turtle,Vector2(765,470))
	fox._impulse_velocity=Vector2.ZERO
	var wall:Dictionary={"bounds":Rect2((past.x+fox.position.x)*.5,425.,5.,55.),"height":250.,"layer":1}
	w._walls.append(wall)
	cast(fox.position-Vector2(0,fox.body_height()*.5))
	assert(is_equal_approx(w.mana,mana) and w.magic.cooldowns[6]==0.,"wall prevents local return")
	w._walls.erase(wall)
	assert(fox.set_parameter("max_health",160))
	assert(fox.record.set_parameter("health",71))
	var state_before:Dictionary=fox.life_snapshot()
	var luna_position:Vector2=luna.position
	var time_before:float=w.world_clock._day_minute
	var lap:float=w.world_history.now
	cast(fox.position-Vector2(0,fox.body_height()*.5))
	assert(fox.position.is_equal_approx(past),str(["echo",fox.position,past,w.mana]))
	assert(fox.life_snapshot()==state_before and luna.position==luna_position and w.world_history.now==lap and w.world_clock._day_minute==time_before)
	assert(is_equal_approx(w.mana,mana-18.) and w.magic.cooldowns[6]>=4.9)
	# No world-clock rewind or restoration of other body state on echo.
	var before_lock:Dictionary=Profile.make(w)
	assert(not before_lock.is_empty())
	tap(KEY_2)
	assert(w.magic.selected==7 and fox.apply_impulse(Vector2(65.,0.),160.))
	await frames(.1)
	var height:float=fox.motion.elevation
	var freeze_at:Vector2=fox.position
	var impulse:Vector2=fox._impulse_velocity
	var vertical:float=fox.motion.vertical_speed
	assert(height>0. and not fox.motion.grounded and impulse.length()>0.)
	cast(fox.position-Vector2(0,height+fox.body_height()*.5))
	assert(fox.magic_stasis_remaining==3. and w.magic.cooldowns[7]>5.9,str(["stasis",fox.magic_stasis_remaining,w.magic.selected]))
	assert(fox._impulse_velocity==impulse and fox.motion.vertical_speed==vertical)
	var frozen_pose:float=w._fox_cel.phase
	assert(w.world_clock.set_pace_scale(.5))
	var neighbor_position:Vector2=turtle.position
	assert(turtle.apply_impulse(Vector2(0.,-50.),0.))
	await frames(.8)
	assert(turtle.position.distance_to(neighbor_position)>1.,"only the actual target freezes")
	assert(absf(fox.magic_stasis_remaining-2.6)<.12 and fox.position==freeze_at and fox.motion.elevation==height,str(["slow",fox.magic_stasis_remaining,fox.position,fox.motion.elevation]))
	assert(w._fox_cel.phase==frozen_pose)
	# Exactly one live stasis, even with a refreshed cooldown.
	place(turtle,Vector2(560,550))
	w.magic.cooldowns[7]=0.
	mana=w.mana
	cast(turtle.position-Vector2(0,turtle.body_height()*.5))
	assert(turtle.magic_stasis_remaining==0. and is_equal_approx(w.mana,mana))
	assert(not fox.apply_impulse(Vector2(100,0),30.))
	var stopped:Dictionary=Profile.make(w)
	assert(not stopped.is_empty())
	var forged:Dictionary=stopped.duplicate(true)
	for row:Dictionary in forged.world.entities:
		if row.id==turtle_id:row.magic_stasis=2.
	assert(not Profile.restore(w,forged),"two simultaneous frozen bodies cannot be forged into a profile")
	assert(fox.magic_stasis_remaining>2.4 and turtle.magic_stasis_remaining==0.)
	# Save the true body in flight, then restore with the native impulse.
	assert(w.save_meadow_profile())
	var path:String=host.profile_path
	assert(Profile.load_scene(host,path))
	host=current_scene
	w=host.world
	fox=w._fox
	luna=w.actor
	turtle=w.entities.get_entity(turtle_id)
	assert(fox.magic_stasis_remaining>2.4 and fox._impulse_velocity.is_equal_approx(impulse) and is_equal_approx(fox.motion.vertical_speed,vertical) and fox.position.is_equal_approx(freeze_at),str(["restore",fox.magic_stasis_remaining,fox._impulse_velocity,impulse,fox.motion.vertical_speed,vertical,fox.position,freeze_at]))
	assert(w.world_clock.set_pace_scale(0.))
	await frames(.3)
	assert(fox.position.is_equal_approx(freeze_at) and is_equal_approx(fox.motion.elevation,height) and fox.magic_stasis_remaining>2.4)
	assert(w.world_clock.set_pace_scale(1.))
	if "--qa-temporal-composition" in OS.get_cmdline_user_args():
		# A restored flight inside STASIS still belongs to the actual body.
		# Other tools have their ordinary controls, but cannot drag it out
		# of stopped time or replace its saved impulse in the background.
		assert(w.hud.activate_tool("gravity-gun"))
		await settle()
		motion(screen(fox.position-Vector2(0,fox.motion.elevation+fox.body_height()*.5)))
		tap(KEY_F)
		assert(not w.utility_artifacts.pull_held() and fox._impulse_velocity.is_equal_approx(impulse))
		assert(w.hud.activate_tool("compass"))
		var gravity_before:int=w.utility_artifacts.gravity_index
		motion(w.hud.tool_center())
		tap(KEY_E)
		await frames(.1)
		assert(w.utility_artifacts.gravity_index!=gravity_before and fox.world_gravity_multiplier!=1.)
		assert(fox.position.is_equal_approx(freeze_at) and is_equal_approx(fox.motion.elevation,height))
		assert(fox._impulse_velocity.is_equal_approx(impulse) and is_equal_approx(fox.motion.vertical_speed,vertical))
		# Cycle through ordinary compass modes with no physics tick between
		# the remaining inputs; do not corrupt the original test's timeline.
		for i in 6:
			if w.utility_artifacts.gravity_index==gravity_before:break
			tap(KEY_E)
		assert(w.utility_artifacts.gravity_index==gravity_before and w.hud.activate_tool("wand"))
		await frames(.05)
		assert(fox.world_gravity_multiplier==1. and fox.magic_stasis_remaining>0.)
		print("MEADOWS STASIS TOOL COMPOSITION OK: restored frozen flight, F pull refused, real E compass changes preserved native impulses")
	await frames(1.3)
	var mark:Dictionary=w.world_history.selection(.05)
	assert(not mark.is_empty())
	var mark_fox:Dictionary={}
	for row:Dictionary in mark.state.world.entities:
		if row.id==fox.entity_id:mark_fox=row
	assert(mark_fox.get("magic_stasis",0.)>0.)
	await frames(2.0)
	assert(fox.magic_stasis_remaining==0. and fox.position.distance_to(freeze_at)>1.)
	# Real full-world rewind restores the local stopped state, not just visuals.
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
	fox=w._fox
	assert(fox.magic_stasis_remaining>0. and fox.position.is_equal_approx(freeze_at) and fox._impulse_velocity.is_equal_approx(impulse))
	assert(w.magic.slots==[6,7,2,3])
	print("MEADOWS TEMPORAL WAND OK: real second wand, individual position history, blocked occupied destination, no stat/world rewind, scaled stasis airborne impulse, save/restore and genuine rewind ",hz)
	quit()
