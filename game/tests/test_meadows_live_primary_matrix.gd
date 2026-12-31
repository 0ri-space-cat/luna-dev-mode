extends SceneTree
# Current playable entry. Every carried tool gets the same real free-world
# primary click; only explicitly armed placement tools consume that click.
# Then verify previously less-covered accepted/denied target routes.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
var w:Node
var host:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func edge(k:Key,down:bool):
	var e:=InputEventKey.new()
	e.physical_keycode=k;e.keycode=k;e.pressed=down
	w.get_viewport().push_input(e,true)
func key(k:Key):
	edge(k,true);edge(k,false)
func button(p:Vector2,down:bool):
	var e:=InputEventMouseButton.new()
	e.position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down
	w.get_viewport().push_input(e,true)
func motion(p:Vector2,held:=false):
	var e:=InputEventMouseMotion.new()
	e.position=p;e.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0
	w.get_viewport().push_input(e,true)
func click(p:Vector2):
	motion(p);button(p,true);button(p,false)
func place(body:Node,p:Vector2):
	body.position=p
	body.motion.reset_on_surface(p,0.)
	body.direction=Vector2.ZERO
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body._sync_projection()
func capture(label:String):
	var d:=OS.get_environment("LUNA_MATRIX_PROOF")
	if d.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(d)
	root.get_texture().get_image().save_png(d.path_join(label+".png"))
func pointed(body:Node)->Vector2:
	return w._hack_pick_rect(body).get_center()
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://primary_matrix_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	await frames(9);w=host.world
	var a:Node=w.actor
	var fox:Node=w._fox
	var u:Node=w.utility_artifacts
	var start:=Vector2(590,444)
	place(a,start);place(fox,Vector2(806,385))
	fox.set_parameter("behavior_mode","IDLE")
	fox.set_parameter("ai_enabled",false)
	w.cam.position_smoothing_enabled=false
	await frames(5)
	var free:Vector2=w.get_viewport().get_canvas_transform()*(start+Vector2(-85,30))
	assert(w.hud.hit(free).is_empty() and w.world_hit(free).is_empty())
	for tool:String in ["wand","remote","scanner","stamp","laptop","gravity-gun","compass","camera","hourglass","time-button","tamagotchi","tamagotchi-care","bestiary","catalog","mia-lab","flute"]:
		assert(w.hud.activate_tool(tool),tool)
		await frames(2)
		click(free)
		assert(w.click_walk.active, "Free floor click did not walk with "+tool)
		assert(w._target.is_empty() and not u.has_window() and not w.notebook.has_focus_mode() and not w.remote.has_focus_mode() and not u.pull_held() and not u.capsule.busy() and not u.time_forward.active(),tool)
		assert(not u.camera_locked and u.gravity_index==0 and w.fire.clock<0. and not w.flute.playing,tool)
		w.click_walk.cancel()
		place(a,start)
		await frames(2)
		if tool=="scanner":await capture("01-ground-with-scanner")
	# Prism's actual opaque glass owns a mouse hold; this point
	# is inside the lens. Keep its explicit drag exception.
	assert(w.hud.activate_tool("prism"))
	await frames(4)
	button(free,true)
	assert(w._pane_motion.dragging and not w.click_walk.active)
	button(free,false)
	assert(not w._pane_motion.dragging)
	await capture("01b-prism")
	# An empty Stamp has no compatible target; no mutation. After loading
	# an existing ordinary module the same physical body owns the click.
	place(fox,start+Vector2(96,0));await frames(4)
	assert(w.hud.activate_tool("stamp"))
	var stamp=u.reality_stamp
	var p:Vector2=pointed(fox)
	assert(stamp.target_at(p,false)==null and stamp.current().is_empty())
	click(p)
	assert(w.click_walk.active and fox.temporary_ability.is_empty() and not w.editor.visible)
	w.click_walk.cancel()
	var lamp:Node=stamp.lamp
	assert(u.module_bank.move_instance(w.ENTITY_ID,lamp.entity_id,"MEADOWS_LAMP_GLOW",true))
	assert(stamp.load_template("MEADOWS_LAMP_GLOW"))
	assert(stamp.target_at(p,false)==fox)
	click(p)
	assert(fox.temporary_ability=="GLOW" and not w.click_walk.active and not w.editor.visible)
	await frames(4)
	await capture("02-real-primary-stamp")
	# Laptop pointed at a fox is not a carrier editor; ground item is.
	assert(w.hud.activate_tool("laptop"))
	assert(not is_instance_valid(w.notebook.preview_host(p)))
	click(p)
	assert(w.click_walk.active and not w.notebook.has_focus_mode())
	w.click_walk.cancel()
	place(a,start);await frames(2)
	key(KEY_I)
	var donut:Node=w._inventory_bodies["DONUT"]
	var slot:int=w.backpack.items.find("DONUT")
	assert(slot>=0 and donut.stowed)
	var src:Vector2=w.hud.slot_visual_rect(slot).get_center()
	var dest:=Vector2.INF
	for i in 32:
		var position:=start+Vector2.from_angle(i*TAU/32.)*85.
		var screen:Vector2=w.get_viewport().get_canvas_transform()*position
		if w.hud.hit(screen).is_empty() and w._reachable_pocket_drop(donut,position,0.).is_finite():
			dest=screen;break
	assert(dest.is_finite())
	button(src,true);motion(dest,true);button(dest,false)
	assert(not donut.stowed and w.backpack.items[slot].is_empty())
	key(KEY_I);await frames(hz)
	var art:Sprite2D=donut.get_meta(&"loose_art")
	p=(art.get_global_transform_with_canvas()*art.get_rect()).get_center()
	assert(w.notebook.preview_host(p)==donut)
	click(p)
	assert(w.notebook.mode=="transfer" and w.notebook._item_context=="DONUT" and not w.click_walk.active)
	await frames(roundi(.7*hz))
	await capture("03-real-primary-laptop")
	key(KEY_ESCAPE);await frames(3)
	assert(not w.notebook.has_focus_mode())
	# Equipped door and portal own invalid aim instead of invoking a walk.
	assert(w.hud.activate_tool("luna-door"))
	var far:=Vector2.INF
	for i in 24:
		var screen:Vector2=w.get_viewport().get_canvas_transform()*(start+Vector2.from_angle(i*TAU/24.)*340.)
		if w.get_viewport_rect().has_point(screen) and w.hud.hit(screen).is_empty() and not w.luna_door.placement_address(screen).is_finite():
			far=screen;break
	assert(far.is_finite())
	click(far)
	assert(w.tool_is_carried("luna-door") and not w.click_walk.active and w.luna_door.ground_door().is_empty())
	assert(w.hud.activate_tool("portal-gun"))
	var invalid:=Vector2.INF
	for i in 48:
		var screen:Vector2=w.get_viewport().get_canvas_transform()*(start+Vector2.from_angle(i*TAU/48.)*370.)
		if not w.get_viewport_rect().has_point(screen) or not w.hud.hit(screen).is_empty():continue
		var candidate:Dictionary=u.portals._candidate(screen)
		if candidate.is_empty() or not candidate.get("valid",false):
			invalid=screen;break
	assert(invalid.is_finite())
	click(invalid)
	assert(not w.click_walk.active and u.portals.pair_mask()==0)
	print("PASS live primary matrix: 16 free-ground contexts and prism drag, empty/loaded stamp, laptop reject/real dropped item, door/portal no fallthrough ",hz," ",root.size)
	quit()
