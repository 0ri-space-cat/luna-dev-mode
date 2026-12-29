extends SceneTree
# Real prototype: context dispatch is separate from movement and modal UI.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
var host:Node
var w:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func aim(p:Vector2):
	var e:=InputEventMouseMotion.new()
	e.position=p
	w.get_viewport().push_input(e,true)
func key(code:Key,down:bool):
	var e:=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=down
	w.get_viewport().push_input(e,true)
func tap(code:Key):
	key(code,true)
	key(code,false)
func click(p:Vector2,side:=MOUSE_BUTTON_LEFT):
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.pressed=down
		e.position=p
		e.button_index=side
		w.get_viewport().push_input(e,true)
func place(body:Node,p:Vector2):
	body.position=p
	body.motion.reset_on_surface(p,0.)
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body._sync_projection()
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://context_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(12)
	w=host.world
	var u=w.utility_artifacts
	var a=w.actor
	var fox=w._fox
	assert(fox.set_parameter("behavior_mode","IDLE"))
	place(a,Vector2(590,493))
	place(fox,Vector2(674,493))
	w.cam.position_smoothing_enabled=false
	await frames(5)
	var pointed:Vector2=w._hack_pick_rect(fox).get_center()
	# Regular clicks on hackable, paintable and scannable bodies walk, never
	# run a hidden editor or a tool as a fallback.
	for tool in ["remote","scanner","stamp","laptop","tamagotchi","tamagotchi-care","gravity-gun","compass","camera","time-button","hourglass","bestiary","catalog","mia-lab","luna-door","prism","flute"]:
		assert(w.hud.activate_tool(tool),tool)
		click(pointed)
		assert(w._target.is_empty() and not u.has_window() and not w.remote.has_focus_mode() and not w.notebook.has_focus_mode() and not u.pull_held() and not u.capsule.busy() and not u.time_forward.active(),tool)
		assert(not u.camera_locked and u.gravity_index==0,tool)
		w.click_walk.cancel()
	# Wand clicks select an actual reachable physical target.
	assert(w.hud.activate_tool("wand"))
	aim(pointed)
	click(pointed)
	assert(w._target==fox.entity_id and w.editor.visible)
	w.close_target()
	key(KEY_SHIFT,true)
	tap(KEY_Q)
	key(KEY_SHIFT,false)
	assert(w.fire.clock>=0.)
	w.fire.cancel_windup()
	assert(w.hud.activate_tool("remote"))
	aim(pointed)
	tap(KEY_E)
	assert(w.remote.mode=="appearance")
	tap(KEY_ESCAPE)
	await frames(3)
	assert(w.hud.activate_tool("scanner"))
	aim(pointed)
	tap(KEY_E)
	assert(u._scanner_open)
	tap(KEY_ESCAPE)
	await frames(2)
	# E explicitly consumes a selected item; a world click is not consumption.
	assert(w.hud.activate_tool("wand"))
	var slot:int=w.backpack.items.find("DONUT")
	assert(slot>=0)
	w.hud.slot_selected=slot
	var portions:int=w.pocket_portions("DONUT")
	click(pointed)
	assert(w.pocket_portions("DONUT")==portions)
	tap(KEY_E)
	assert(w.pocket_portions("DONUT")==(-1 if portions==1 else portions-1))
	w.hud.slot_selected=-1
	# Every menu tool uses Enter without falling through to a cast.
	for tool in ["mia-lab","catalog","tamagotchi-care","bestiary","stamp","laptop"]:
		assert(w.hud.activate_tool(tool),tool)
		tap(KEY_ENTER)
		assert(u.has_window() or w.notebook.has_focus_mode(),tool)
		assert(w.fire.clock<0.)
		await frames(hz/2)
		tap(KEY_ESCAPE)
		await frames(3)
		assert(not u.has_window() and not w.notebook.has_focus_mode(),tool)
	assert(w.hud.activate_tool("compass"))
	aim(w.hud.tool_center())
	tap(KEY_E)
	assert(u.gravity_index==1)
	assert(w.hud.activate_tool("camera"))
	aim(w.hud.tool_center())
	tap(KEY_E)
	assert(u.camera_locked)
	tap(KEY_E)
	assert(not u.camera_locked)
	assert(w.hud.activate_tool("flute"))
	aim(pointed)
	key(KEY_E,true)
	assert(w.flute.playing)
	key(KEY_E,false)
	assert(not w.flute.playing)
	# Portal-gun exclusively claims the two world buttons, including a miss.
	assert(w.hud.activate_tool("portal-gun"))
	var t:Transform2D=w.get_viewport().get_canvas_transform()
	click(t*Vector2(532,444))
	click(t*Vector2(650,447),MOUSE_BUTTON_RIGHT)
	assert(u.portals.pair_mask()==3 and not w.click_walk.active)
	click(t*Vector2(-30,-30))
	assert(not w.click_walk.active)
	tap(KEY_X)
	assert(u.portals.pair_mask()==0)
	assert(w.hud.activate_tool("wand"))
	tap(KEY_TAB)
	assert(w.hud.wheel_open)
	tap(KEY_TAB)
	assert(not w.hud.wheel_open)
	print("PASS F6 context actions: 18 independent pointer modes, explicit E, LMB and Shift+Q, inventory, 6 tool windows, portal mouse exception and Tab ",root.size," @",hz)
	quit()
