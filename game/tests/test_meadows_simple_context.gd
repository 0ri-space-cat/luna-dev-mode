extends "res://tests/test_meadows_luna_air_cast.gd"
## Play through the normal controls without Enter, F, R, Q, X or RMB.
const Sockets=preload("res://scripts/meadows/meadow_ability_sockets.gd")
var dest:=""
func held(code:Key,down:bool):
	var event:=InputEventKey.new()
	event.keycode=code;event.physical_keycode=code;event.pressed=down
	Input.parse_input_event(event)
	Input.flush_buffered_events()
func press(code:Key):
	held(code,true);held(code,false)
func point(b:Node)->Vector2:
	var s:Sprite2D=w._visual_for_target(b.entity_id)
	return (s.get_global_transform_with_canvas()*Sockets.visible_bounds(s)).get_center()
func proof(label:String):
	if dest.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(dest.path_join(label+".png"))==OK)
func wait_mount(a:Node):
	for i in hz*2:
		if a.is_riding():break
		await physics_frame
	await process_frame
	assert(a.is_riding())
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	dest=OS.get_environment("LUNA_SIMPLE_PROOF")
	if not dest.is_empty():DirAccess.make_dir_recursive_absolute(dest)
	host=Session.instantiate()
	host.profile_path="user://simple_context_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	await frames(.3)
	w=host.world
	var a:Node=w.actor
	var fox:Node=w._fox
	var u:Node=w.utility_artifacts
	w.cam.position_smoothing_enabled=false
	assert(fox.set_parameter("behavior_mode","IDLE") and fox.set_parameter("ai_enabled",false) and fox.set_parameter("pickable",true) and fox.set_parameter("rideable",true) and fox.set_parameter("mass",3.))
	place(a,Vector2(588,524));place(fox,Vector2(650,524))
	assert(w.hud.activate_tool("wand"))
	await frames(.2)
	var screen:=point(fox)
	aim(screen);await frames(.03)
	assert(w._interaction_context(screen)=="RIDE_TARGET",str([screen,w._interaction_context(screen)]))
	press(KEY_E)
	assert(w.click_walk.active and w.click_walk.boarding_target==fox)
	await wait_mount(a);await frames(.4)
	assert(a._carrier==fox and w.moon.visual_state=="fox_ride")
	await proof("01-mounted")
	aim(point(fox));press(KEY_E);await frames(.4)
	assert(not a.is_riding())
	await frames(.4)
	place(a,Vector2(588,524));place(fox,Vector2(614,524))
	assert(fox.set_parameter("size",.6) and fox.set_parameter("mass",1.))
	await frames(.12)
	screen=point(fox);aim(screen);await frames(.03)
	assert(w._interaction_context(screen)=="HAND_PICK",str([w._interaction_context(screen),fox.position,a.position]))
	press(KEY_E)
	assert(fox.is_carried_by(a));await frames(.35)
	await proof("02-carried")
	aim(Vector2(650,500)*float(root.size.x)/1280.);press(KEY_E)
	assert(not fox.is_attached());await frames(.75)
	assert(fox.motion.grounded)
	# Deliberate E on an incompatible visible animal does not turn into
	# a self-hack, an approach to a different animal, or a nearby threshold.
	place(a,Vector2(588,524));place(fox,Vector2(650,524))
	assert(fox.set_parameter("pickable",false) and fox.set_parameter("rideable",false))
	await frames(.12)
	screen=point(fox);aim(screen)
	assert(w._interaction_context(screen)=="ANIMAL_BLOCKED")
	press(KEY_E);await frames(.12)
	assert(not a.has_passenger() and not a.is_riding() and not w.click_walk.active and w._self_hold<0. and not w.editor.visible)
	assert(fox.set_parameter("pickable",true) and fox.set_parameter("rideable",true))
	# E against a real attacking animal is a defensive slap, never
	# mounts or lifts it. A chase without ATTACK does not select defense.
	place(a,Vector2(588,524));place(fox,Vector2(650,524))
	assert(fox.set_parameter("size",1.) and fox.set_parameter("mass",3.) and fox.set_parameter("target_group","LUNA"))
	assert(fox.set_parameter("behavior_mode","CHASE") and fox.set_parameter("ai_enabled",true))
	await frames(.15)
	screen=point(fox);aim(screen)
	assert(fox.brain.last_resolved_mode=="CHASE" and w._interaction_context(screen)!="DEFEND")
	assert(fox.set_parameter("behavior_mode","ATTACK"))
	await frames(.15)
	screen=point(fox);aim(screen)
	assert(w._interaction_context(screen)=="DEFEND",str([fox.brain.last_resolved_mode,fox.brain.last_target_id,w._interaction_context(screen)]))
	var hp:int=fox.get_parameter("health")
	press(KEY_E)
	assert(w.comic_nudge.busy() and not a.is_riding() and not a.has_passenger())
	await frames(.19)
	assert(fox.get_parameter("health")==hp-1)
	await proof("02b-defense")
	assert(fox.set_parameter("behavior_mode","IDLE") and fox.set_parameter("ai_enabled",false))
	await frames(.5)
	# A world click on the same live target still hacks rather than mounts.
	place(a,Vector2(588,524));place(fox,Vector2(650,524))
	assert(fox.set_parameter("size",1.) and fox.set_parameter("mass",3.))
	await frames(.12)
	screen=point(fox);click(screen,true);click(screen,false)
	assert(w.editor.visible and w._target==fox.entity_id)
	press(KEY_ESCAPE)
	await frames(.12)
	# Standalone instruments share E on their own icon, or in free world.
	for tool:String in ["mia-lab","catalog","tamagotchi-care","bestiary","stamp","laptop","remote","wand"]:
		assert(w.hud.activate_tool(tool),tool)
		aim(w.hud.tool_center());press(KEY_E)
		assert(u.has_window() or w.notebook.has_focus_mode() or w.remote.has_focus_mode() or w.tool_window.visible,tool)
		assert(not w.click_walk.active and w.fire.clock<0.)
		await frames(.55)
		if tool in ["mia-lab","remote"]:await proof("menu-"+tool)
		press(KEY_ESCAPE);await frames(.15)
		assert(not u.has_window() and not w.notebook.has_focus_mode() and not w.remote.has_focus_mode() and not w.tool_window.visible,tool)
	# E with flute still gives the hold/notes rule, no animal interaction.
	assert(w.hud.activate_tool("flute"))
	aim(point(fox));held(KEY_E,true);assert(w.flute.playing)
	held(KEY_E,false);assert(not w.flute.playing)
	# Portal second color uses the same physical placement as RMB, no
	# click-walk or stale target; E on the icon clears, not another shot.
	# Select the actual favorite with only the mouse, not Tab or direct
	# activation. The circular UI has its real viewport transform.
	var icon:Vector2=w.hud.tool_center()
	click(icon,true);click(icon,false)
	assert(w.hud.wheel_open)
	var slot:int=w.hud.favorites.find("portal-gun")
	assert(slot>=0)
	var hub:Vector2=w.hud.wheel_center()
	var favorite:Vector2=w.hud.screen(hub)+(w.hud.wheel_slot(hub,slot)-hub)*w.hud.vitals_scale(root.size)
	assert(w.hud.wheel_slot_at(favorite)==slot)
	click(favorite,true);click(favorite,false)
	assert(w.hud.active_tool()=="portal-gun" and not w.hud.wheel_open)
	place(a,Vector2(588,524));place(fox,Vector2(806,385))
	await frames(.12)
	var tr:Transform2D=w.get_viewport().get_canvas_transform()
	var blue:=tr*Vector2(532,444);var orange:=tr*Vector2(650,447)
	click(blue,true);click(blue,false)
	assert(u.portals.pair_mask()==1)
	aim(orange);press(KEY_E)
	assert(u.portals.pair_mask()==3 and not w.click_walk.active)
	await frames(.35)
	await proof("03-portals")
	var old:Vector3=u.portals._points[1]
	aim(blue);press(KEY_E)
	assert(u.portals._points[1]==old)
	aim(w.hud.tool_center());press(KEY_E)
	assert(u.portals.pair_mask()==0)
	press(KEY_ESCAPE);await frames(.12)
	assert(w._pause_menu.visible)
	await proof("04-guide")
	print("PASS SIMPLE CONTEXT: E aim mount/release, hand carry/drop, actual LMB hack, eight menus, flute hold, blue LMB/orange E/clear E, pause ",hz," ",root.size)
	quit()
