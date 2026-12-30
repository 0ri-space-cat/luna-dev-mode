extends SceneTree
# Physical wand dip/drop and actual half-size opaque rainbow echoes.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Rift=preload("res://scripts/meadows/meadow_rift.gd")
const Sockets=preload("res://scripts/meadows/meadow_ability_sockets.gd")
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
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	var host:=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://rift_rainbow_echo_%d_%d.json"%[hz,root.size.x]
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	w.rift._rng.seed=92732
	assert(Travel.move_to_address(w,w.actor,Region))
	w.cam.position_smoothing_enabled=false
	place(w.actor,Vector2(5180,420))
	await frames(.25)
	for i in 6:
		var point:Vector2=[Vector2(5220,475),Vector2(5220,370),Vector2(5350,440),Vector2(5380,480),Vector2(5110,370),Vector2(5130,515)][i]
		var item:Node=w.create_meadow_consumable("QA_RAINBOW_ECHO_%d"%i,"DONUT",point,0.)
		assert(is_instance_valid(item))
	await setup_tool("wand")
	var hues:Dictionary={}
	for i in 4:
		if OS.get_environment("LUNA_MOVIE_MARKERS")=="1":print("VIDEO_BEGIN infected-",i," ",Engine.get_process_frames())
		arm("wand",173+i)
		await frames(.25)
		assert(w.rift._hack_panels.size()>0)
		var unique:Dictionary={}
		var hero:Sprite2D=w.moon._sprite
		var face:Rect2=hero.get_global_transform_with_canvas()*Sockets.visible_bounds(hero)
		face.size.y*=.5
		for echo:Dictionary in w.rift._hack_panels:
			var hue:float=echo.panel.echo_hue
			assert(hue in Rift.HACK_ECHO_HUES and not unique.has(hue))
			var panel:Control=echo.panel
			assert(panel.modulate.a==1. and panel.scale==Vector2.ONE*.5 and panel.mouse_filter==Control.MOUSE_FILTER_IGNORE)
			assert(not Rect2(panel.position,panel.size*panel.scale).intersects(face),"Small echo should avoid Luna’s face when space is available")
			var title_labels:=0
			for child in panel.get_children():
				if child is Label and child.position.y<80.:
					assert(child.get_theme_color("font_color")==Color.WHITE)
					title_labels+=1
			assert(title_labels>=3)
			for item:ColorRect in panel._comment_rows:
				assert(absf(item.color.h-panel._echo_matte.h)<.02,"Row must carry exactly the matte card hue")
				assert(item.get_meta("caption").get_theme_color("font_color")==Color.WHITE)
			assert(panel._echo_detail_material.get_shader_parameter("echo_detail"))
			unique[hue]=true
			hues[hue]=true
		assert(w.editor.echo_hue==-1. and w.pause_world.mode.is_empty())
		var proof:=OS.get_environment("LUNA_RIFT_ECHO_PROOF")
		if not proof.is_empty():
			DirAccess.make_dir_recursive_absolute(proof)
			await RenderingServer.frame_post_draw
			assert(root.get_texture().get_image().save_png(proof.path_join("echo-%d.png"%i))==OK)

		w.rift.states[Rift.tool_key("wand")].delay=5.
		await frames(1.05)
		assert(w.rift._hack_panels.is_empty())
		if OS.get_environment("LUNA_MOVIE_MARKERS")=="1":print("VIDEO_END infected-",i," ",Engine.get_process_frames())
	assert(hues.size()==8,str(hues))
	print("PASS F6 RAINBOW ECHO: actual ground wand, all eight shades, stable opaque half-size windows, no pause or ordinary editor change")
	host.queue_free()
	await process_frame
	quit()
