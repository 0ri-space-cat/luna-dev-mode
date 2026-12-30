extends SceneTree
# Physical prism dip/drop, visible room-wide rune cels, snapshot-derived timing.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Rift=preload("res://scripts/meadows/meadow_rift.gd")
const Inscription=preload("res://scripts/runtime2d/prism_inscription_2d.gd")
const Wave=preload("res://assets/meadows_slice/fx/silhouette_glitch.gdshader")
const Fixture="res://tests/fixtures/meadow_rift_catalog.json"
const Region="QA_SPATIAL_TEMPLATE"
var w:Node
var hz:=30
func _initialize():call_deferred("_test")
func frames(t:float):
	for i in ceili(t*hz):await physics_frame
	await process_frame
func mouse(p:Vector2,down:bool):
	var e:=InputEventMouseButton.new()
	e.position=p
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=down
	w._input(e)
func aim(p:Vector2):
	var e:=InputEventMouseMotion.new()
	e.position=p
	e.button_mask=MOUSE_BUTTON_MASK_LEFT
	w._input(e)
func place(body:Node,p:Vector2):
	assert(Travel._place(w,body,p,0.,Region))
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
func ready():
	for i in hz*7:
		if w._can_use_scene_controls():break
		await physics_frame
	assert(w._can_use_scene_controls(),str(["not ready",w.actor.motion.grounded,w.actor.accepts_player_input(),w.actor.get_parameter("health"),w.actor.position,w.pause_world.mode,w._target,w._tab_clock]))
func drag(from:Vector2,to:Vector2):
	mouse(from,true)
	assert(not w._drag_id.is_empty(),str([from,w.hud.hit(from),w._can_use_scene_controls(),w.actor.position,w.actor.motion.grounded,w.actor.accepts_player_input(),w.hud.active_tool(),w._showcase_tool_at(from),w._target,w.hud.bag_open]))
	aim(to)
	await frames(.95)
	mouse(to,false)
	await frames(.12)
	assert(w._drag_id.is_empty())
func screen(point:Vector2)->Vector2:return w.get_viewport().get_canvas_transform()*point
func dip(id:String):
	await ready()
	place(w.actor,Vector2(5180,420))
	await frames(.16)
	w.cam.force_update_scroll()
	assert(w.hud.activate_tool(id),id)
	print("DIP ",id," FRAME ",Engine.get_process_frames())
	await drag(w.hud.tool_center(),screen(Vector2(5250,420)))
	assert(w.rift.contaminated(id,true) and w.tool_is_carried(id),id)
	var row:Dictionary=w.rift.states[Rift.tool_key(id)]
	row.delay=5.
	row.remaining=60.
func drop(id:String):
	await ready()
	assert(w.hud.activate_tool(id),id)
	var point:=Vector2.INF
	# All true dry support, outside rupture and current body footprint.
	for p:Vector2 in [Vector2(5100,420),Vector2(5180,340),Vector2(5180,505),Vector2(5095,460),Vector2(5110,370),Vector2(5260,480),Vector2(5225,515),Vector2(5265,363),Vector2(5085,425)]:
		if id=="wand":
			if w._can_drop_at(w.actor,p,0.) and w._clear_of_ground_tools(id,p):point=p;break
		elif w._tool_floor_clear(id,p,0.):point=p;break
	assert(point.is_finite(),id)
	await drag(w.hud.tool_center(),screen(point))
	await frames(1.)
	assert(not w.tool_is_carried(id),id)
	assert(not w.rift.ground_source(id).is_empty(),"No physical source "+id)
	var row:Dictionary=w.rift.states[Rift.tool_key(id)]
	row.delay=5.
	row.remaining=60.
	assert(w.hud.activate_tool("time-button" if id!="time-button" else "camera"))
func pick(id:String):
	await ready()
	if w.rift.states.has(Rift.tool_key(id)):w.rift.states[Rift.tool_key(id)].delay=5.
	# Real moving emitters cannot be grabbed while up in the air; let the
	# existing drop integrator finish before the real pickup gesture.
	for i in hz*4:
		var drop=w._wand_drop_motion if id=="wand" else w._showcase_ground[id].drop
		if drop.grounded:break
		await physics_frame
	var art:Sprite2D=w.rift._tool_art(id)
	assert(is_instance_valid(art),id)
	var physical:Vector2=w.projection.ground_position if id=="wand" else w._showcase_ground[id].point
	if not w._ground_tool_reachable(physical,0.):
		# QA repositions only the subject to a nearby legal support; the
		# pickup itself remains the real pointer gesture.
		for offset:Vector2 in [Vector2(50,0),Vector2(-50,0),Vector2(0,50),Vector2(0,-50)]:
			if w.utility_artifacts.portals._arrival_safe(w.actor,physical+offset,0.,1.,0.,Region,false):
				place(w.actor,physical+offset)
				break
		await frames(.15)
		w.cam.force_update_scroll()
		assert(w._ground_tool_reachable(physical,0.),id)
	var from:Vector2=(art.get_global_transform_with_canvas()*art.get_rect()).get_center()
	await drag(from,w.hud.tool_center())
	assert(w.tool_is_carried(id),id)
	assert(w.hud.activate_tool("time-button" if id!="time-button" else "camera"))
func arm(id:String,seed:=0):
	var row:Dictionary=w.rift.states[Rift.tool_key(id)]
	row.remaining=60.
	row.delay=.05
	if seed>0:row.seed=seed
func pulse(id:String,limit:=7.):
	var k:=Rift.tool_key(id)
	var count:int=w.rift.actions.get(k,0)
	arm(id)
	for i in ceili(hz*limit):
		await physics_frame
		if w.rift.actions.get(k,0)>count:break
	await process_frame
	assert(w.rift.actions.get(k,0)>count,"No physical ground pulse: "+id)
	assert(w.pause_world.mode.is_empty() and not w.editor.visible and not w.utility_artifacts.has_window(),id)
	if id!="prism":w.rift.states[k].delay=5.
	print("GROUND ACTION ",id," FRAME ",Engine.get_process_frames())
func setup_tool(id:String):
	await dip(id)
	await drop(id)
func make_sign(p:Vector2,id:String)->Node2D:
	var sign:=Inscription.new()
	sign.position=p
	sign.parameter_id=id
	w._prism_inscriptions.add_child(sign)
	return sign

func capture_prism(name:String):
	var dir:=OS.get_environment("LUNA_RIFT_PRISM_PROOF")
	if dir.is_empty():return
	assert(DisplayServer.get_name()!="headless")
	DirAccess.make_dir_recursive_absolute(dir)
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(dir.path_join(name+".png"))==OK)

func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	var host:=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://rift_prism_%d_%d.json"%[hz,root.size.x]
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	w.rift._rng.seed=92732
	assert(Travel.move_to_address(w,w.actor,Region))
	w.cam.position_smoothing_enabled=false
	place(w.actor,Vector2(5180,420))
	await frames(.25)
	await setup_tool("prism")
	var a:=make_sign(Vector2(5075,400),"BODY_SIZE")
	var b:=make_sign(Vector2(5360,440),"IS_ALIVE")
	var far:=make_sign(Vector2(730,400),"GRAVITY_FORCE")
	await frames(.1)
	assert(not a.visible and not b.visible and not far.visible)
	await capture_prism("ground-dormant")
	var key:=Rift.tool_key("prism")
	var anchor:Vector2=w._showcase_ground["prism"].point
	var zoom:float=w._prism_zoom_target
	if OS.get_environment("LUNA_MOVIE_MARKERS")=="1":print("VIDEO_BEGIN prism-ground ",Engine.get_process_frames())
	arm("prism",814)
	var on_ticks:=0
	var phases:=0
	var was:=false
	var saved:Dictionary={}
	for i in hz*4:
		await physics_frame
		await process_frame
		var expected:bool=not w.rift.prism_ground_pulse().is_empty()
		var active:bool=a.visible
		# process_frame is emitted before node _process; allow only one
		# render-frame lag, never count a false non-transition reveal.
		assert(active==b.visible and not far.visible)
		assert(active==expected or active==was)
		assert(not w._prism_glass.visible and w._prism_zoom_target==zoom and w._showcase_ground["prism"].point.distance_to(anchor)<.1)
		if active:
			on_ticks+=1
			assert(a._rift_active and b._rift_active and a._rift_sprite.material.shader==Wave)
			if not was:
				phases+=1
				if phases==1:await capture_prism("ground-reveal")
			if saved.is_empty() and expected:
				saved=w.rift.snapshot()
				assert(saved[key].has("sequence"))
		elif was:
			assert(abs(on_ticks-hz*.5)<=2,str(["pulse duration ticks",on_ticks]))
			on_ticks=0
			if phases==1:await capture_prism("ground-hide")
		was=active
		if phases>=3 and not active and not expected:break
	assert(phases==3 and not saved.is_empty())
	if OS.get_environment("LUNA_MOVIE_MARKERS")=="1":print("VIDEO_END prism-ground ",Engine.get_process_frames())
	# Restored snapshot reconstructs the active visual window from the saved
	# step/delay, without starting a separate wall-time lease.
	w.rift.restore(saved)
	await frames(.05)
	assert(not w.rift.prism_ground_pulse().is_empty() and a.visible and b.visible)
	await pick("prism")
	await frames(.1)
	assert(not a.visible and not b.visible and not w.prism_held())
	assert(w.hud.activate_tool("prism"))
	# Held corrupted prism does not replace the ordinary moveable lens.
	w.rift.states[key].erase("sequence")
	arm("prism",814)
	var drift:=0.
	for i in hz:
		await physics_frame
		await process_frame
		var center:Vector2=w.rift.prism_scene_center()
		if center.is_finite():drift=maxf(drift,center.distance_to(Vector2(.5,.52)))
		assert(w._prism_zoom_target==zoom and w._pane_motion._target==Vector2(.5,.52))
	assert(drift>.001 and drift<.02 and w._prism_glass.visible)
	await capture_prism("held-glitch")
	print("PASS F6 RIFT PRISM: three half-second room-wide inscription pulses on both actual rune nodes, exact shared glitch shader, no lens or physical displacement, snapshot restore, carry/pickup and gentle held twitches")
	host.queue_free()
	await process_frame
	quit()
