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
func has_warning(node:Node)->bool:
	if node is Label and node.has_meta("warning_notice") and node.text=="Нестабильное заклинание.\nРекомендуем не включать до отладки.":return true
	for child:Node in node.get_children():
		if has_warning(child):return true
	return false
func _button(book:Control,id:String)->void:
	var button:Button=book._controls[id]
	assert(button.visible and not button.disabled)
	button.pressed.emit()
	await process_frame
	await process_frame
func add_program(index:int):
	var book=w.notebook
	tap(KEY_ENTER)
	book._open_example({"source":"EVERY 30 MIN THEN SET ACTOR.MASS = 2","target":"fox","title":"Shared budget test"})
	await _button(book,"code")
	var doc:="SCRIPT \"Budget %d\"\nCARRIER NOTEBOOK\n"%index
	for rule in range(1,6):
		doc+="RULE %d\n   TARGET WORLD fox\n   EVERY 30 MIN\n   THEN SET MASS = 2\n   AND SET GRAVITY_SCALE = 0.8\n   AND SET SIZE = 0.8\n   AND SET IS_ASLEEP = ON\n"%rule
	book._code.text=doc
	await _button(book,"done")
	assert(book.mode=="edit" and book._draft_rows.size()==5)
	await _button(book,"install")
	tap(KEY_ESCAPE)
	await frames(.1)
	assert(not book.has_focus_mode())
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://nova_wand_%s.json"%OS.get_process_id()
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
	w.editor.show_tab("Заклинания")
	assert(has_warning(w.editor),"actual warning row has the approved text and no editable value")
	assert(not w.editor.controls.has("SUPERNOVA_WARNING"))
	var groups:Array=w.editor.entries["Заклинания"].filter(func(row):return row.get("kind")=="group")
	assert(groups.map(func(row):return row.label)==["Элементальные","Пространственно-временные","???"])
	assert(not w.editor.controls.has("SPELL_CATEGORY_UNKNOWN"))
	assert(not w.commit_target(Pair.DUPLICATE,{"SPELL_ENABLED_10":true,"SPELL_POWER_10":20}))
	assert(w.magic.loadouts[Pair.DUPLICATE].slots==[0,1,2,3])
	assert(not w.commit_target(Pair.DUPLICATE,{"SPELL_ENABLED_12":true,"SPELL_ENABLED_0":false}))
	assert(w.commit_target(Pair.DUPLICATE,{"SPELL_ENABLED_10":true,"SPELL_ENABLED_0":false,"SPELL_POWER_10":20}))
	assert(w.magic.loadouts[Pair.DUPLICATE].slots==[10,1,2,3])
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
	place(luna,Vector2(610,450))
	place(fox,Vector2(700,450))
	place(turtle,Vector2(520,450))
	fox.set_parameter("ai_enabled",false)
	turtle.set_parameter("ai_enabled",false)
	await settle()
	tap(KEY_1)
	assert(w.magic.selected==10)
	var recovery=w.script_recovery
	var wall:Dictionary={"bounds":Rect2(650,410,5,85),"height":250.,"layer":1}
	w._walls.append(wall)
	var stock:float=w.mana
	var fox_hp:int=fox.get_parameter("health")
	var turtle_hp:int=turtle.get_parameter("health")
	motion(w.hud.tool_center())
	key(KEY_SHIFT,true)
	tap(KEY_Q)
	key(KEY_SHIFT,false)
	assert(is_equal_approx(w.mana,stock-24.) and w.magic.cooldowns[10]>1.9)
	assert(recovery.reserved_work==recovery.NOVA_WORK and not recovery.warning() and not recovery.busy())
	assert(fox._impulse_velocity.is_zero_approx() and turtle._impulse_velocity.x< -10.,str(["wall",fox._impulse_velocity,turtle._impulse_velocity]))
	assert(fox.get_parameter("health")==fox_hp and turtle.get_parameter("health")==turtle_hp)
	assert(w.fire.supernova_gust._radial and w.fire.supernova_gust._remaining>0.)
	w._walls.erase(wall)
	# Cooldown is actual caster-wide state; failed quick repeat consumes nothing.
	stock=w.mana
	key(KEY_SHIFT,true)
	tap(KEY_Q)
	key(KEY_SHIFT,false)
	assert(is_equal_approx(w.mana,stock) and recovery.reserved_work==recovery.NOVA_WORK)
	var snapshot:Dictionary=Profile.make(w)
	assert(snapshot.script_recovery.reserved_work==recovery.NOVA_WORK)
	assert(w.save_meadow_profile())
	var path:String=host.profile_path
	assert(Profile.load_scene(host,path))
	host=current_scene
	w=host.world
	luna=w.actor
	fox=w._fox
	turtle=w.entities.get_entity(turtle_id)
	recovery=w.script_recovery
	assert(recovery.reserved_work==recovery.NOVA_WORK and w.magic.cooldowns[10]>1.9 and turtle._impulse_velocity.x< -10.)
	# Two ordinary casts fit the shared reservation; the third at minimum
	# cooldown does not. Reposition both bodies only as test setup.
	await frames(2.02)
	place(luna,Vector2(610,450))
	place(fox,Vector2(700,450))
	place(turtle,Vector2(520,450))
	await settle()
	var mark:Dictionary=w.world_history.selection(.05)
	assert(not mark.is_empty() and mark.state.script_recovery.serial==0)
	stock=w.mana
	key(KEY_SHIFT,true)
	tap(KEY_Q)
	key(KEY_SHIFT,false)
	assert(is_equal_approx(w.mana,stock-24.) and recovery.warning() and not recovery.busy(),str(["second",recovery.reserved_work,w.magic.cooldowns[10],w.mana]))
	assert(fox._impulse_velocity.x>10. and turtle._impulse_velocity.x< -10.)
	await frames(2.02)
	place(luna,Vector2(610,450))
	place(fox,Vector2(700,450))
	place(turtle,Vector2(520,450))
	# Keep within the actual overload window; do not artificially reset the clock.
	w.cam.position_smoothing_enabled=false
	w._update_camera()
	w.cam.force_update_scroll()
	stock=w.mana
	var before_ids:Array=w.entities.list_ids()
	var before_bag:Array=w.backpack.items.duplicate()
	var checkpoint:Vector2=luna.position
	var world_minute:float=w.world_clock._day_minute
	key(KEY_SHIFT,true)
	tap(KEY_Q)
	key(KEY_SHIFT,false)
	assert(recovery.busy() and recovery.serial==1 and recovery.history.back().source=="SUPERNOVA",str(["third",recovery.reserved_work,w.magic.cooldowns[10],recovery.history]))
	assert(recovery.history.back().cost>512 and recovery.history.back().scripts==0 and recovery.reserved_work==0.)
	assert(is_equal_approx(w.mana,stock) and w.magic.cooldowns[10]==0. and fox._impulse_velocity.is_zero_approx() and turtle._impulse_velocity.is_zero_approx())
	await frames(.15)
	assert(recovery.active and w.pause_world.mode=="recovery" and recovery._label.visible)
	assert("Uncommitted spell" in recovery._label.text and not w.save_meadow_profile())
	assert(luna.position==checkpoint and w.world_clock._day_minute==world_minute)
	await frames(10.0)
	assert(not recovery.busy() and recovery.serial==1 and w.pause_world.mode.is_empty())
	assert(w.entities.list_ids()==before_ids and w.backpack.items==before_bag)
	# The exact same overload queue governs installed notebook scripts.
	# Two batches each cost 225: under 512 alone, but not with a current
	# Supernova reservation. The complete script definitions are retained.
	assert(w.utility_artifacts.summons.spawn_plain("fox",8,{})==8)
	var foxes:Array=[]
	for id:String in w.entities.list_ids():
		var b:Node=w.entities.get_entity(id)
		if b.record.category=="fox":
			foxes.append(b)
			assert(b.set_parameter("ai_enabled",false) and b.set_parameter("behavior_mode","IDLE") and b.set_parameter("mass",1.))
	assert(foxes.size()==9)
	assert(w.hud.activate_tool("laptop"))
	for i in 2:await add_program(i)
	assert(w.notebook.installed.size()==2)
	assert(w.hud.activate_tool("wand"))
	tap(KEY_1)
	await settle()
	w.mana=100.
	stock=w.mana
	key(KEY_SHIFT,true)
	tap(KEY_Q)
	key(KEY_SHIFT,false)
	assert(is_equal_approx(w.mana,stock-24.) and recovery.reserved_work==recovery.NOVA_WORK and not recovery.busy())
	var runs:int=w.notebook.runs
	for entry in w.notebook.installed.values():
		for row in w.notebook._rows(entry):row.elapsed=29.999
	await frames(.2)
	assert(recovery.active and recovery.serial==2 and recovery.history.back().scripts==2 and not recovery.history.back().has("source"))
	assert(recovery.history.back().cost>512 and w.notebook.runs==runs)
	for b:Node in foxes:assert(b.get_parameter("mass")==1.)
	for entry in w.notebook.installed.values():
		for row in w.notebook._rows(entry):assert(not row.enabled)
	await frames(10.15)
	assert(not recovery.busy() and recovery.serial==2)
	assert(w.save_meadow_profile())
	var saved:Dictionary=Profile.make(w)
	assert(saved.script_recovery.history.size()==2 and saved.script_recovery.reserved_work==0. and saved.script_recovery.instability>39.)
	# Real hour rewind to a frame recorded before either incident. Gameplay
	# positions rewind, but the canonical technical incident facts do not.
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
	assert(w.script_recovery.serial==2 and w.script_recovery.history[0].source=="SUPERNOVA" and not w.script_recovery.busy())
	assert(w.notebook.installed.is_empty() and w.entities.list_ids()==before_ids)
	assert(w.save_meadow_profile())
	assert(Profile.load_scene(host,path))
	host=current_scene
	w=host.world
	assert(w.script_recovery.serial==2 and w.script_recovery.history[0].source=="SUPERNOVA" and not w.script_recovery.busy() and w.magic.slots==[10,1,2,3])
	print("MEADOWS SUPERNOVA OK: real second wand, warning, wall and radial two bodies, cooldown and persisted reservation, common rejected spell/script batches, one recovery path, save/reload and real rewind ",hz)
	quit()
