extends SceneTree
# Original F5 arc and hack input, real physics at full ordinary limits.
const Meadow=preload("res://meadow.tscn")
const Stage=preload("res://world/hybrid_stage.gd")
const UtilityFixture=preload("res://qa/utility_hack_fixture.gd")
const Hud=preload("res://ui/meadows_slice/meadow_hud.gd")
var w:Node
var g:Node
var ui:Node
var fox:RigidBody3D
var hz:=60
var proof:=""
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func seconds(t:float):
	var deadline:float=g.physics_clock+t
	for i in 2000:
		if g.physics_clock>=deadline:return
		await physics_frame
	assert(false,"real clock not advancing")
func motion(p:Vector2,held:=true):
	var e:=InputEventMouseMotion.new();e.position=p;e.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0
	root.push_input(e,true)
func button(p:Vector2,down:bool,canceled:=false):
	var e:=InputEventMouseButton.new();e.position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;e.canceled=canceled
	root.push_input(e,true)
func click(p:Vector2):
	motion(p,false);button(p,true);button(p,false)
func tap(code:Key):
	for down in [true,false]:
		var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=down
		root.push_input(e,true)
func rate(value:float):
	var p:Vector2=ui.hud.hourglass_arc_point(value)
	click(p)
	await frames(5)
	assert(absf(g.world_clock.scale()-value)<.025,str([value,g.world_clock.scale()]))
func shot(name:String):
	if proof.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame;await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(proof)
	assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func walk(t:float)->float:
	w.player.position=w.start_pos;w.player.velocity=Vector3.ZERO
	w.portal_flight=0.;g.click_goal=Vector3.INF;g.click_run=false
	await seconds(.18)
	var p:Vector3=w.player.position
	Input.action_press("walk_forward")
	await seconds(t)
	Input.action_release("walk_forward")
	var distance:float=Vector2(w.player.position.x-p.x,w.player.position.z-p.z).length()
	assert(w.player.position.is_finite() and w.player.position.y>=-.2)
	return distance
func open_affects(value:bool):
	var near:=Vector2(640,380)
	assert(not ui.is_pointer_over_ui(near))
	click(near);await frames(2);assert(not ui.editor.visible)
	await UtilityFixture.open(self,"hourglass","HOURGLASS")
	await shot("02-original-hourglass-hack")
	var sw:CheckButton=ui.editor.controls["AFFECTS_LUNA"]
	if sw.button_pressed!=value:
		click(sw.get_global_rect().get_center());await process_frame
	assert(sw.button_pressed==value)
	click(ui.editor.global_position+Vector2(226,ui.editor.size.y-41));await frames(2)
	assert(not ui.editor.visible and g.world_clock.affects_luna==value)
	await UtilityFixture.pickup(self,"hourglass")
func put_fox_at(at:Vector3):
	fox.capture();await frames(3)
	assert(fox.release_at(at))
	fox.record.set_parameter("ai_enabled",false)
	fox.record.set_parameter("behavior_mode","IDLE")
	fox.linear_velocity=Vector3.ZERO
	await frames(3)
func portal_pass(pace:float,bypass:bool):
	await rate(pace)
	await open_affects(not bypass)
	await frames(3)
	g.select_tool("portal-gun");await frames(2)
	var p:Node=g.portals
	p.clear_pair()
	var a:=Stage.ground_point(Vector2(640,455))
	var b:=Stage.ground_point(Vector2(766,455))
	w.player.position=a+Vector3(0.,.04,1.05);w.player.velocity=Vector3.ZERO
	await seconds(.1)
	p.aim_scale=1.;assert(p.fire(w.camera.unproject_position(a),0))
	await seconds(.9);assert(p.portal_ready(0))
	p.aim_scale=1.25;assert(p.fire(w.camera.unproject_position(b),1))
	await seconds(.9);assert(p.pair_ready())
	var before:int=p.traversal_count
	var id:int=w.player.get_instance_id()
	Input.action_press("walk_forward")
	var deadline:float=g.physics_clock+3.
	while not p.player_transit.active() and g.physics_clock<deadline:await physics_frame
	Input.action_release("walk_forward")
	assert(p.player_transit.active(),str(["entry",pace,bypass,p.last_rejection,w.player.position]))
	assert(is_equal_approx(float(p.player_transit.route.result.ratio),1.25))
	deadline=g.physics_clock+3.
	while p.player_transit.active() and g.physics_clock<deadline:await physics_frame
	assert(not p.player_transit.active() and p.traversal_count==before+1 and w.player.get_instance_id()==id)
	assert(is_equal_approx(w.physical_size,1.25))
	assert(w.player.position.distance_to(b)<.80 and w.player.velocity.y>2.9)
	await shot("03-portal-ratio-%s"%pace)
	p.clear_pair()
	await seconds(1.5)
	assert(w.player.is_on_floor() and p.traversal_count==before+1)
	w.size_goal=1.;w.size_velocity=0.;w._write_body_size(1.)
	g.select_tool("hourglass");await frames(2)

func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	var max_steps:int=Engine.max_physics_steps_per_frame
	var old_time_scale:=Engine.time_scale
	root.size=Vector2i(1280,720)
	proof=OS.get_environment("LUNA_HOURGLASS_PROOF")
	w=Meadow.instantiate();root.add_child(w);current_scene=w
	await frames(hz/2)
	g=w.gameplay;ui=g.hud
	fox=g.foxes.values()[0]
	for b in g.foxes.values():
		b.capture()
	g.select_tool("hourglass");await frames(3)
	assert(ui.hud.hourglass_arc_visible() and g.world_clock.affects_luna)
	await rate(1.)
	await shot("00-normal-arc")
	var first:Vector2=ui.hud.hourglass_arc_point(1.)
	var edge:Vector2=ui.hud.hourglass_arc_point(8.)
	# Real grab -> motion outside -> Escape rollback. No secret detent.
	button(first,true);motion(edge);assert(ui.utility_artifacts.hourglass_dragging)
	tap(KEY_ESCAPE);assert(not ui.utility_artifacts.hourglass_dragging and not ui.pause_menu.visible and is_equal_approx(g.world_clock.scale(),1.))
	button(edge,true);motion(ui.hud.hourglass_secret_point(1));button(ui.hud.hourglass_secret_point(1),false)
	assert(is_equal_approx(g.world_clock.scale(),8.) and not g.world_clock.superposition_active())
	await frames(5)
	await shot("01-fast-arc")
	await rate(1.)
	button(edge,true);motion(edge,false)
	assert(not ui.utility_artifacts.hourglass_dragging and is_equal_approx(g.world_clock.scale(),1.))
	# Ordinary endpoints and real walking distance. Recovery timer remains unscaled.
	var baseline:=await walk(.36)
	await rate(.1)
	var slow:=await walk(.36)
	var start_sim:float=g.world_clock.world_seconds
	var start_real:float=g.physics_clock
	g.cooldowns[0]=1.
	await seconds(.4)
	assert(absf((g.world_clock.world_seconds-start_sim)/(g.physics_clock-start_real)-.1)<.01)
	assert(absf(float(g.cooldowns[0])-(1.-(g.physics_clock-start_real)))<.02)
	await rate(8.)
	var fast:=await walk(.36)
	print("hourglass movement baseline=",baseline," slow=",slow," fast=",fast," hz=",Engine.physics_ticks_per_second)
	assert(baseline>.27 and slow<baseline*.28 and fast>baseline*4. and Engine.time_scale==old_time_scale)
	assert(Engine.physics_ticks_per_second==240)
	await open_affects(false)
	var bypass:=await walk(.36)
	assert(absf(baseline-bypass)<.13,str([baseline,bypass]))
	# High-tempo real airborne fauna: a thin plate physically catches it.
	# This is a genuine engine collider at known position, with no fake
	# movement or teleport in the measurement.
	var at:=Stage.ground_point(Vector2(790,480))
	var plate:=StaticBody3D.new();plate.collision_layer=1;plate.collision_mask=4
	w.add_child(plate);plate.position=at+Vector3.UP*.43
	var sh:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(1.5,.045,1.5);sh.shape=box;plate.add_child(sh)
	await frames(2)
	# Combining the two real artifacts: at 8× the compass can independently
	# remove gravity from a physical body, then restore it without changing pace.
	g.select_tool("compass");await frames(2)
	var rail:Vector2=ui.hud.tool_center()+Hud.COMPASS_CENTER*ui.hud.compass_scale()
	click(rail+Vector2(0,-60.)*ui.hud.compass_scale());await frames(3)
	assert(g.gravity_index==4 and is_equal_approx(g.world_clock.scale(),8.))
	await put_fox_at(at+Vector3.UP*1.6)
	var y_before:float=fox.position.y
	await seconds(.13)
	assert(absf(fox.position.y-y_before)<.04 and absf(fox.sim_velocity().y)<.12)
	click(rail);await frames(2);assert(g.gravity_index==0 and is_equal_approx(g.world_clock.scale(),8.))
	y_before=fox.position.y
	await seconds(.13)
	print("8x physical fall ",y_before," -> ",fox.position.y, " ground ",fox.grounded)
	assert(fox.position.y<y_before-.4 and fox.position.y>=at.y+.35)
	await seconds(.2)
	assert(fox.position.y>=at.y+.35 and fox.position.y<at.y+.60 and absf(fox.sim_velocity().y)<.8)
	plate.queue_free();fox.capture();await frames(3)
	g.select_tool("hourglass");await frames(2)
	# Exact physical scale ratio + clear + stable landing at normal and
	# accelerated world with Luna exempt. Player ID remains unchanged.
	await rate(1.);await open_affects(true)
	await portal_pass(1.,false)
	await portal_pass(4.,true)
	await rate(1.)
	await open_affects(true)
	assert(Engine.physics_ticks_per_second==hz and Engine.max_physics_steps_per_frame==max_steps)
	# Exit with a non-normal pace. Solver settings must return to baseline.
	await rate(8.)
	assert(Engine.physics_ticks_per_second==240)
	w.queue_free();await process_frame
	assert(Engine.physics_ticks_per_second==hz and Engine.max_physics_steps_per_frame==max_steps and Engine.time_scale==old_time_scale)
	print("PASS hourglass 0.1–8x, real physics, bypass, dial cancellation, cooldown, portal ratio, restored solver")
	quit()
