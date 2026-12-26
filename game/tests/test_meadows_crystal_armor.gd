extends SceneTree
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Runtime=preload("res://scripts/meadows/meadow_module_runtime.gd")
const FIRE:="FIRE_BREATH"
const BOLT:="ELECTRICITY"
const COLD:="FROST"
const ARMOR:="CRYSTAL_ARMOR"
const Thermal=preload("res://scripts/skeleton/thermal_reactions_2d.gd")
var w:Node
var host:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func place(b:Node,p:Vector2):
	b.position=p
	b.motion.reset_on_surface(p,0.0)
	b.velocity=Vector2.ZERO
	b._impulse_velocity=Vector2.ZERO
	b.direction=Vector2.ZERO
	if b.get("spell_flee_remaining")!=null:
		b.spell_flee_remaining=0.0
		b.spell_fright_remaining=0.0
		b._panic_running=false
	b._sync_projection()
func press_g(at:Vector2):
	var vp:Viewport=w.get_viewport()
	var move:=InputEventMouseMotion.new()
	move.position=at
	vp.push_input(move,true)
	var key:=InputEventKey.new()
	key.physical_keycode=KEY_G
	key.pressed=true
	vp.push_input(key,true)
	key.pressed=false
	vp.push_input(key,true)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	if OS.get_environment("LUNA_ARMOR_HOST")=="1":
		host=Session.instantiate()
		host.profile_path="user://armor_%d.json"%OS.get_process_id()
		host.display_path="user://armor_display_%d.cfg"%OS.get_process_id()
		root.add_child(host)
		current_scene=host
		await frames(10)
		w=host.world
	else:
		w=Entry.instantiate()
		w.qa_turtle_enabled=true
		w.profile_path="user://armor_%d.json"%OS.get_process_id()
		root.add_child(w)
	await frames(6)
	var actor=w.actor
	var fox=w._fox
	var turtle=w._turtle
	var bank=w.utility_artifacts.module_bank
	var stamp=w.utility_artifacts.reality_stamp
	var active=w.module_runtime.directed
	var contacts:Array=[]
	active.landed.connect(func(ability,source,target):contacts.append([ability,source,target]))
	w.cam.position_smoothing_enabled=false
	fox.set_parameter("behavior_mode","IDLE")
	turtle.set_parameter("behavior_mode","IDLE")
	place(actor,Vector2(490,410))
	place(fox,Vector2(620,450))
	place(turtle,Vector2(870,450))
	await frames(4)
	var guard=w.module_runtime.crystal
	var blocks:Array=[]
	guard.blocked.connect(func(source,target,effect):blocks.append([source,target,effect]))
	assert(Runtime.supports(ARMOR))
	assert(fox.record.set_component("ABILITY_SET",{"instances":{"CRYSTAL_TOKEN":{"ability_id":ARMOR,"enabled":true,"protected":false}}}))
	assert(turtle.record.set_component("ABILITY_SET",{"instances":{"FROST_TOKEN":{"ability_id":COLD,"enabled":true,"protected":false},"FIRE_TOKEN":{"ability_id":FIRE,"enabled":true,"protected":false},"BOLT_TOKEN":{"ability_id":BOLT,"enabled":true,"protected":false}}}))
	place(actor,Vector2(510,450))
	place(fox,Vector2(650,450))
	place(turtle,Vector2(790,450))
	await frames(roundi(hz*.4))
	assert(guard.states.is_empty() and blocks.is_empty())
	# The real wand projectile hits an ordinary fox with the property. Its
	# first harmful magic contact activates the shell before damage/thermal.
	assert(w.hud.activate_tool("wand") and w.magic.select_spell(0))
	var hp:int=fox.get_parameter("health")
	assert(w.request_cast_at(w._hack_pick_rect(fox).get_center()))
	await frames(roundi(hz*.57))
	assert(blocks.has([actor.entity_id,fox.entity_id,"PYRO"]) and fox.get_parameter("health")==hp and fox.thermal_state.is_empty())
	assert(guard.remaining(fox)>1.8 and guard.cues.has(fox.entity_id))
	assert(guard.cues[fox.entity_id].drawable)
	var first_limit:float=guard.remaining(fox)
	# Actual natural freeze attack uses exactly the same armor. Repeated
	# hostile contact never extends the current interval or recovery.
	place(fox,Vector2(650,450))
	place(turtle,Vector2(790,450))
	await frames(3)
	assert(active.request(turtle,COLD,fox))
	await frames(roundi(hz*.52))
	assert(blocks.has([turtle.entity_id,fox.entity_id,"ICE"]) and fox.thermal_state.is_empty())
	assert(guard.remaining(fox)<first_limit-.25)
	var left:float=guard.remaining(fox)
	assert(w.world_clock.set_pace_scale(0.0))
	await frames(roundi(hz*.3))
	assert(is_equal_approx(guard.remaining(fox),left))
	assert(w.world_clock.set_pace_scale(1.0))
	await frames(roundi(hz*(left+.18)))
	assert(guard.remaining(fox)==0.0 and guard.states.has(fox.entity_id) and not guard.cues.has(fox.entity_id))
	# During recovery the same property is not unconditional invulnerability.
	place(fox,Vector2(650,450))
	place(turtle,Vector2(790,450))
	await frames(3)
	var n:int=blocks.size()
	assert(active.request(turtle,FIRE,fox))
	await frames(roundi(hz*.8))
	assert(blocks.size()==n and fox.thermal_state.get("mode")=="burn" and fox.get_parameter("health")<hp)
	fox.thermal_state={}
	await frames(roundi(hz*4.0))
	assert(not guard.states.has(fox.entity_id))
	# Drop the exact armor instance into the bank, then give it to the
	# turtle; the separate ordinary sprite receives independent facets.
	assert(bank.move_instance(actor.entity_id,fox.entity_id,"CRYSTAL_TOKEN",true))
	assert(bank.move_instance(actor.entity_id,turtle.entity_id,"CRYSTAL_TOKEN",false))
	assert(bank.move_instance(actor.entity_id,turtle.entity_id,"BOLT_TOKEN",true))
	assert(bank.move_instance(actor.entity_id,fox.entity_id,"BOLT_TOKEN",false))
	place(fox,Vector2(635,450))
	place(turtle,Vector2(765,450))
	place(actor,Vector2(510,530))
	await frames(3)
	var turtle_hp:int=turtle.get_parameter("health")
	assert(active.request(fox,BOLT,turtle))
	await frames(roundi(hz*.42))
	assert(blocks.has([fox.entity_id,turtle.entity_id,"ELECTRO"]) and turtle.electric_charge.is_empty() and turtle.get_parameter("health")==turtle_hp)
	await frames(roundi(hz*.45))
	assert(guard.remaining(turtle)>0.0)
	# A secondary pulse can reach armor but does not bypass the guard or
	# fabricate a second hostile-attack event. Physical contact is separate.
	place(fox,Vector2(610,450))
	place(actor,Vector2(730,450))
	place(turtle,Vector2(790,450))
	await frames(3)
	var before_chain:int=blocks.size()
	assert(active.request(fox,BOLT,actor))
	await frames(roundi(hz*.38))
	assert(blocks.size()==before_chain+1 and blocks[-1]==[fox.entity_id,turtle.entity_id,"ELECTRO"])
	assert(not actor.electric_charge.is_empty() and turtle.electric_charge.is_empty() and turtle.get_parameter("health")==turtle_hp)
	await frames(roundi(hz*.37))
	actor.electric_charge={}
	fox.electric_charge={}
	# Ordinary physical tongue damage passes through the magical protection.
	assert(fox.record.set_component("ABILITY_SET",{"instances":{"BOLT_TOKEN":{"ability_id":BOLT,"enabled":true,"protected":false},"TONGUE_TOKEN":{"ability_id":"STICKY_TONGUE","enabled":true,"protected":false}}}))
	place(fox,Vector2(635,450))
	place(turtle,Vector2(765,450))
	place(actor,Vector2(510,530))
	await frames(3)
	assert(active.request(fox,"STICKY_TONGUE",turtle))
	await frames(roundi(hz*.3))
	assert(guard.remaining(turtle)>0.0 and turtle.get_parameter("health")<turtle_hp and blocks.size()==before_chain+1)
	await frames(roundi(hz*.45))
	# Extraction cancels protection without creating a second token.
	assert(bank.move_instance(actor.entity_id,turtle.entity_id,"CRYSTAL_TOKEN",true))
	await frames(3)
	assert(guard.remaining(turtle)==0.0 and not guard.cues.has(turtle.entity_id))
	# Self-stamp is the same existing hidden physical access; Luna has no
	# permanent ability and the real attacker is the fox, not herself.
	place(actor,Vector2(550,444))
	place(fox,Vector2(685,444))
	place(turtle,Vector2(860,470))
	await frames(4)
	assert(w.hud.activate_tool("stamp") and stamp.load_template("CRYSTAL_TOKEN"))
	var self_at:Vector2=w._hack_pick_rect(actor).get_center()
	w._aim_pointer=self_at
	assert(stamp.start_self_hold(self_at) and stamp.step_self_hold(stamp.SELF_HOLD+.1))
	assert(actor.uses_module(ARMOR) and actor.record.get_component("ABILITY_SET").is_empty())
	assert(w.hud.activate_tool("wand"))
	var hero_hp:int=actor.get_parameter("health")
	assert(active.request(fox,BOLT,actor))
	await frames(roundi(hz*.8))
	assert(blocks.has([fox.entity_id,actor.entity_id,"ELECTRO"]) and actor.electric_charge.is_empty() and actor.get_parameter("health")==hero_hp)
	assert(guard.remaining(actor)>0.0 and not active.busy() and w.save_meadow_profile())
	var saved:Dictionary=Profile.make(w)
	var fresh:=Entry.instantiate()
	fresh.qa_turtle_enabled=true
	root.add_child(fresh)
	assert(fresh.restore_meadow_profile(saved))
	assert(fresh.module_runtime.crystal.remaining(fresh.actor)>0.0)
	assert(not fresh.module_runtime.crystal.restore({fresh.actor.entity_id:{"shell":999.0,"recovery":6.0}}))
	assert(fresh.module_runtime.crystal.remaining(fresh.actor)>0.0)
	fresh.queue_free()
	await process_frame
	stamp.tick(95.0)
	await frames(3)
	assert(guard.remaining(actor)==0.0 and not guard.cues.has(actor.entity_id))
	assert(stamp.unload_template() and bank.amount(actor.entity_id,ARMOR)==1)
	assert(not actor.uses_module(ARMOR))
	print("MEADOWS CRYSTAL ARMOR OK real wand/elemental attacks, shell/recovery, clock, exact transfer/self-stamp and save ",root.size," @",hz)
	if is_instance_valid(host):host.queue_free()
	else:w.queue_free()
	await process_frame
	quit(0)
