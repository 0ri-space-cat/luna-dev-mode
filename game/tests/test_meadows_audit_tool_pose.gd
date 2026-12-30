extends SceneTree
# Real prototype: selecting a tool is not holding it; only real use owns
# the approved grip or the authored wand/ball animation.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Sockets=preload("res://scripts/meadows/meadow_ability_sockets.gd")
var w:Node
var host:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func edge(k:Key,down:bool):
	var e:=InputEventKey.new()
	e.physical_keycode=k
	e.keycode=k
	e.pressed=down
	Input.parse_input_event(e)
	Input.flush_buffered_events()
func key(k:Key):
	edge(k,true)
	edge(k,false)
func button(p:Vector2,down:bool,side:=MOUSE_BUTTON_LEFT):
	var e:=InputEventMouseButton.new()
	e.position=p
	e.button_index=side
	e.pressed=down
	w.get_viewport().push_input(e,true)
func click(p:Vector2,side:=MOUSE_BUTTON_LEFT):
	button(p,true,side)
	button(p,false,side)
func aim(p:Vector2,held:=false):
	var e:=InputEventMouseMotion.new()
	e.position=p
	e.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0
	w.get_viewport().push_input(e,true)
func place(body:Node,p:Vector2):
	body.position=p
	body.motion.reset_on_surface(p,0.)
	body.direction=Vector2.ZERO
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body._sync_projection()
func at(body:Node)->Vector2:
	var s:Sprite2D=w._visual_for_target(body.entity_id)
	return s.get_global_transform_with_canvas()*Sockets.visible_bounds(s).get_center()
func ground(p:Vector2)->Vector2:return w.get_viewport().get_canvas_transform()*p
func capture(label:String):
	var d:=OS.get_environment("LUNA_TOOL_POSE_PROOF")
	if d.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(d)
	root.get_texture().get_image().save_png(d.path_join(label+".png"))
func empty_hand():
	w._present_equipped_art()
	assert(not w._equipped_art.visible and not w.moon.handheld_on_palm(),str([w.hud.active_tool(),w.moon.visual_state]))
func present_hand():
	w._present_equipped_art()
	assert(w._equipped_art.visible and w.moon.has_hand_grip(),str([w.hud.active_tool(),w._tool_use_id,w.moon.visual_state,w.moon.direction]))
	assert(w._equipped_art.texture!=null)
	var grip:Vector2=w.moon.right_hand_grip()
	assert(grip.is_finite() and w._equipped_art.position.distance_to(grip)<32.*w.actor.body_size)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://tool_pose_audit_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(9)
	w=host.world
	var a:Node=w.actor
	var fox:Node=w._fox
	var u:Node=w.utility_artifacts
	var start:=Vector2(590,444)
	place(a,start)
	place(fox,start+Vector2(100,20))
	fox.set_parameter("behavior_mode","IDLE")
	w.cam.position_smoothing_enabled=false
	await frames(5)
	for id:String in ["wand","remote","prism","gravity-gun","portal-gun","compass","camera","laptop","hourglass","time-button","mia-lab","catalog","luna-door","tamagotchi","tamagotchi-care","bestiary","stamp","flute","scanner"]:
		assert(w.hud.activate_tool(id),id)
		await frames(2)
		empty_hand()
		edge(KEY_A,true)
		await frames(3)
		edge(KEY_A,false)
		empty_hand()
		place(a,start)
		await frames(3)
	assert(w.hud.activate_tool("remote"))
	await frames(3)
	await capture("01-selected-remote-idle")
	# Actual palette editor, no arbitrary selected icon on the sleeve.
	aim(at(fox))
	click(at(fox))
	assert(w.remote.mode=="appearance")
	await frames(6)
	present_hand()
	await capture("02-real-remote-editor")
	key(KEY_ESCAPE)
	await frames(5)
	empty_hand()
	# A wand is drawn into the original pose during a legitimate hack.
	assert(w.hud.activate_tool("wand"))
	click(at(fox))
	assert(w._ordinary_target and w.editor.visible and w.moon.visual_state=="cast" and not w._equipped_art.visible)
	await frames(5)
	await capture("03-real-wand-hack")
	key(KEY_ESCAPE)
	await frames(5)
	empty_hand()
	assert(w.moon.visual_state!="cast")
	# The real gun hold owns the art through movement; release hides it.
	place(fox,start+Vector2(100,20))
	place(a,start)
	await frames(3)
	assert(w.hud.activate_tool("gravity-gun"))
	button(at(fox),true)
	assert(u.pull_held())
	await frames(5)
	present_hand()
	assert(w._equipped_art.flip_h and w.moon.direction in [&"east",&"south_east"])
	await capture("04-gravity-held")
	edge(KEY_A,true)
	await frames(5)
	present_hand()
	assert(w._equipped_art.flip_h and w._equipped_art.show_behind_parent,"gun aims at the live object while walking away, behind torso")
	await capture("05-gravity-held-walk")
	edge(KEY_A,false)
	button(at(fox),false)
	await frames(3)
	assert(not u.pull_held())
	empty_hand()
	await capture("06-gravity-released")
	place(a,Vector2(588,524))
	place(fox,Vector2(806,385))
	await frames(4)
	assert(w.hud.activate_tool("portal-gun"))
	click(ground(Vector2(532,444)))
	assert(u.portals.pair_mask()==1)
	await frames(2)
	present_hand()
	await capture("07-portal-active")
	await frames(roundi(.5*hz))
	empty_hand()
	key(KEY_X)
	assert(u.portals.pair_mask()==0)
	assert(w.hud.activate_tool("camera"))
	aim(w.hud.tool_center())
	key(KEY_E)
	assert(u.camera_locked)
	await frames(2)
	present_hand()
	await capture("08-camera-active")
	await frames(roundi(.5*hz))
	empty_hand()
	key(KEY_E)
	assert(not u.camera_locked)
	await frames(2)
	present_hand()
	assert(w.hud.activate_tool("remote"))
	await frames(2)
	empty_hand()
	# One real ball moving between hand and world (no duplicate held icon).
	place(a,start)
	place(fox,start+Vector2(95,0))
	await frames(4)
	assert(w.hud.activate_tool("tamagotchi"))
	click(at(fox))
	assert(u.capsule.busy())
	await frames(4)
	assert(not w._equipped_art.visible)
	await capture("09-ball-flight")
	await frames(roundi(1.7*hz))
	assert(u.capsule.occupied() and u.capsule.body==fox)
	empty_hand()
	click(ground(start+Vector2(115,20)))
	assert(u.capsule.busy())
	await frames(roundi(1.7*hz))
	assert(not u.capsule.occupied() and not fox.stowed)
	empty_hand()
	# The spatial door NEVER appears in a hand.
	assert(w.hud.activate_tool("luna-door"))
	await frames(3)
	empty_hand()
	await capture("10-door-idle")
	print("PASS intentional tool pose, selected idle/walk hidden, real hack, remote editor, pull hold/release, portal shot, camera pulse, one physical capsule, door ",hz," ",root.size)
	quit()
