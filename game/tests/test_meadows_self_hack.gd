extends SceneTree

# The legacy E gesture remains deliberately hidden. Exercise it through the
# same F6 input router and actual elapsed time as the player's LMB gesture.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
var host:Node
var meadow:Node
var hz:=60
var capture:=OS.get_environment("MEADOWS_SELF_HACK_CAPTURE")
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func _move(point:Vector2):
	var e:=InputEventMouseMotion.new()
	e.position=host.game_rect().position+point
	root.push_input(e,true)
func _edge(code:Key,down:bool):
	var e:=InputEventKey.new()
	e.keycode=code;e.physical_keycode=code;e.pressed=down
	root.push_input(e,true)
func _key(code:Key):
	_edge(code,true);_edge(code,false)
func _hold_at(point:Vector2,down:bool):
	_move(point);_edge(KEY_E,down)
func empty_point()->Vector2:
	var extent:Vector2=meadow.get_viewport_rect().size
	for y in [.65,.72,.56,.45]:
		for x in [.65,.61,.72,.45,.38,.55]:
			var p:=extent*Vector2(x,y)
			if meadow._can_hold_self_hack(p) and meadow._interaction_context(p)=="SELF_HOLD":return p
	return Vector2.INF
func open_hidden(point:Vector2):
	var initial:Vector2=meadow.actor.position
	_hold_at(point,true)
	await frames(ceili((meadow.SELF_HACK_HOLD-.35)*hz))
	assert(meadow._self_hold>0. and meadow._target.is_empty() and not meadow.editor.visible)
	# Witness the actual windup, not a synthetic change in a single method.
	var windup_seen:=false
	for i in ceili(.85*hz):
		await physics_frame
		if meadow._self_windup>=0.:
			windup_seen=true
			assert(meadow._target=="LUNA" and meadow.moon.visual_state=="cast" and not meadow.editor.visible)
			assert(meadow.actor.position.distance_to(initial)<.1 and meadow.pause_world.mode=="editor")
		if meadow.editor.visible:break
	assert(windup_seen and meadow.editor.visible and meadow.editor.id=="LUNA")
	_hold_at(point,false)
	assert(not meadow.hud.surveying and meadow.fire.clock<0.)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" or "--qa-compact" in OS.get_cmdline_user_args() else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://self_hack_live_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	await frames(12);meadow=host.world
	meadow.cam.position_smoothing_enabled=false
	var a:Node=meadow.actor
	a.position=Vector2(410,510);a.motion.reset_on_surface(a.position,0.);a.velocity=Vector2.ZERO;a._sync_projection()
	assert(meadow.access.set_wand_mode("DEVELOPER") and meadow.hud.activate_tool("wand"))
	await frames(4)
	var empty:=empty_point()
	assert(empty.is_finite(),"Find an actual empty point away from physical thresholds")
	_hold_at(empty,true)
	await frames(ceili(.1*hz))
	assert(meadow._self_hold>=0. and not meadow._self_mouse_hold)
	_hold_at(empty,false)
	await frames(3)
	assert(meadow._self_hold<0. and meadow._target.is_empty() and not meadow.editor.visible and meadow.fire.clock<0.)
	_hold_at(empty,true)
	_move(empty+Vector2(30,0))
	await frames(3)
	assert(meadow._self_hold<0. and meadow._target.is_empty(),"Moving the pointer cancels the gesture")
	_hold_at(empty,false)
	_hold_at(empty,true)
	_key(KEY_M);_key(KEY_ESCAPE)
	await frames(3)
	assert(meadow._self_hold<0. and meadow._target.is_empty(),"Map cancels even if opened and closed between ticks")
	_hold_at(empty,false)
	_hold_at(meadow.hud.tool_center(),true)
	assert(meadow._self_hold<0. and meadow.tool_window.visible,"E on the actual tool icon opens its ordinary window")
	_hold_at(meadow.hud.tool_center(),false)
	_key(KEY_ESCAPE)
	assert(not meadow.tool_window.visible,"Close the newly opened ordinary window before testing the secret")
	assert(meadow.access.set_wand_mode("PLAYFUL"))
	_hold_at(empty,true)
	assert(meadow._self_hold<0.,"Basic wand has no self-inspection")
	_hold_at(empty,false)
	assert(meadow.access.set_wand_mode("DEVELOPER"))
	await open_hidden(empty)
	assert(not meadow.commit_target("LUNA",{"health":10}))
	assert(not meadow.commit_target("LUNA",{"see_invisible":"yes"}))
	assert(meadow.target_schema("LUNA").tabs["Разум"].any(func(spec):return spec.id=="see_invisible"))
	assert(not meadow.target_schema("PORTRAIT").tabs.get("Разум",[]).any(func(spec):return spec.id=="see_invisible"))
	meadow.editor.show_tab("Физика")
	if not capture.is_empty() and DisplayServer.get_name()!="headless":
		for i in 42:await process_frame
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(capture)==OK)
	assert(meadow.commit_target("LUNA",{"speed":1.2,"see_invisible":true}))
	assert(is_equal_approx(float(a.get_parameter("speed")),1.2) and a.get_parameter("see_invisible"))
	assert(not meadow.editor.visible and meadow.pause_world.mode.is_empty())
	await frames(3)
	await open_hidden(empty_point())
	assert(meadow.commit_target("LUNA",{"see_invisible":false}) and not a.get_parameter("see_invisible"))
	print("PASS real hidden E self-hack: early release, aim, map, tool window, rights, windup and protected editor ",hz," ",root.size)
	quit()
