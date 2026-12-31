extends SceneTree
const Scene=preload("res://meadow.tscn")
const Stage=preload("res://world/hybrid_stage.gd")
var w:Node
var g:Node
var hz:=60
func _initialize():call_deferred("test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func tap(k:Key):
	for down in [true,false]:
		var e:=InputEventKey.new();e.physical_keycode=k;e.keycode=k;e.pressed=down;root.push_input(e,true)
func click(p:Vector2):
	var m:=InputEventMouseMotion.new();m.position=p;root.push_input(m,true)
	for down in [true,false]:
		var e:=InputEventMouseButton.new();e.position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;root.push_input(e,true)
func select_button():
	# Use the existing original ring and physical catalogue, not injected custody.
	tap(KEY_TAB);await frames(2);var hud:Node=g.hud.hud;assert(hud.wheel_open)
	click(hud.screen(hud.wheel_center()));await frames(2);assert(hud.catalog_open)
	var index:int=hud.catalog_tools().find("time-button");assert(index>=0)
	var viewport:Vector2=root.get_visible_rect().size
	click(viewport*.5+(hud.catalog_tile(index).get_center()-hud.DESIGN*.5)*hud.vitals_scale(viewport));await frames(hz)
	assert(g.inventory.carried("time-button") and g.inventory.records.has("time-button"))
func test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
	w=Scene.instantiate();root.add_child(w);current_scene=w;await frames(hz/2);g=w.gameplay
	var hist:Node=g.world_history
	assert(not hist.restore_hour_core() and hist.last_restore_rejection=="time_button_custody")
	# Stable dry official-world support and actual bodies; no mock timeline,
	# no modification of world_seconds, no fabricated samples.
	w.player.position=Stage.ground_point(Vector2(640.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
	var i:=0
	for b:RigidBody3D in g.foxes.values():
		b.record.set_parameter("ai_enabled",false);b.capture();await frames(2)
		var p:Vector3=w.player.position+Vector3(cos(i*TAU/3.),0,sin(i*TAU/3.))*1.15;p.y=w.stage.height_at(Vector2(p.x,p.z),-4.);assert(b.release_at(p));i+=1
	var late:=OS.get_environment("LUNA_HOUR_LATE_TOOL")=="1"
	if not late:
		await select_button()
		assert(not hist.restore_hour_core() and hist.last_restore_rejection=="insufficient_history",hist.last_restore_rejection)
	else:assert(not g.inventory.records.has("time-button") and g.inventory.carried("time-button"))
	assert(g.world_clock.set_pace_scale(4.));await frames(hz)
	var start:float=g.world_clock.world_seconds
	# Advance the *actual* solver at the supported faster world pace to
	# collect an hour of history. Every retained sample was observed on a tick.
	while g.world_clock.world_seconds-start<62.:
		await physics_frame
	await process_frame
	if late:
		assert(not g.inventory.records.has("time-button"));await select_button()
	var b:RigidBody3D=g.foxes["MEADOWS_FOX"];var rid:RID=b.get_rid();var model:Node3D=b.model
	b.damage(13);assert(b.apply_changes({"mass":2.,"speed":.8}))
	# A real native impulse also changes the position; the historical body
	# is not merely compared against an unchanged stationary endpoint.
	b.sim_impulse(Vector3(1.5,2.,0.)*b.mass);await frames(12)
	assert(b.hp==87 and b.mass>1.5)
	var prior:float=g.world_clock.world_seconds;var branch:int=hist.branch;var chosen:Dictionary=hist.checkpoint(60.)
	assert(not chosen.is_empty() and chosen.state.core_restore_ready and not chosen.state.restore_ready,str([prior,chosen.get("age"),chosen.get("state",{}).get("core_restore_ready")]))
	assert(chosen.age>=59.99999 and chosen.age<=61.50001)
	assert(chosen.state.core.artifacts.has("time-button")!=late)
	var timer_rid:RID=g.inventory.records["time-button"].body.get_rid()
	var target:float=chosen.stamp;var phase:float=chosen.state.core.clock.minute
	var target_position:Vector3=hist.restore_core.read_vec(chosen.state.core.fauna[b.entity_id].position)
	assert(b.global_position.distance_to(target_position)>.08,str([b.global_position,target_position]))
	# Technical log/pressure persists across the physical time branch.
	assert(g.script_recovery.reserve_supernova());var pressure:float=g.script_recovery.reserved_work
	# A modal/paused endpoint cannot advance or alter the history.
	paused=true;assert(not hist.restore_hour_core() and hist.last_restore_rejection=="unsupported_active_state");paused=false
	assert(hist.branch==branch and g.world_clock.world_seconds==prior and b.hp==87)
	assert(hist.restore_hour_core(),hist.last_restore_rejection)
	assert(hist.branch==branch+1 and is_equal_approx(g.world_clock.world_seconds,target) and is_equal_approx(g.world_clock.precise_minute_of_day(),phase))
	assert(b.get_rid()==rid and b.model==model and b.hp==100 and absf(b.mass-1.)<.01 and b.global_position.distance_to(target_position)<.01)
	assert(g.script_recovery.reserved_work==pressure and not hist.restore_checkpoint(chosen) and hist.last_restore_rejection=="stale_choice")
	# The first real solver tick finalizes the restored rigid-body state.
	assert(not hist.restore_hour_core() and hist.last_restore_rejection==( "time_button_custody" if late else "unsupported_active_state"),hist.last_restore_rejection)
	await frames(3);assert(b.get_rid()==rid and b.hp==100 and b.global_position.distance_to(target_position)<.06)
	if late:
		assert(g.active_tool=="wand" and g.inventory.records["time-button"].body.get_rid()==timer_rid and g.inventory.carried("time-button"));await select_button()
	assert(not hist.restore_hour_core() and hist.last_restore_rejection=="insufficient_history",hist.last_restore_rejection)
	print("PASS real simulated hour (late materialization=",late,") , canonical history tolerance, actual selected custody, insufficient and paused refusal, physical same RID, branch cut, preserved technical pressure; scoped internal core only ",hz);quit()
