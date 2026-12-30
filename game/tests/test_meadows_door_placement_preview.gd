extends "res://tests/test_meadows_luna_air_cast.gd"
## Real F6 scene, one physical door, exact prospective address and action.
const Door=preload("res://scripts/meadows/meadow_luna_door.gd")
var dest:=""
func proof(name:String):
	if dest.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(dest.path_join(name+".png"))==OK)
func screen(p:Vector2)->Vector2:
	return w.get_viewport().get_canvas_transform()*p
func pointer_at(p:Vector2):
	aim(p)
	await frames(.08)
func tap_click(p:Vector2):
	click(p,true);click(p,false)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	dest=OS.get_environment("LUNA_DOOR_PREVIEW_PROOF")
	if not dest.is_empty():DirAccess.make_dir_recursive_absolute(dest)
	host=Session.instantiate()
	host.profile_path="user://door_preview_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	await frames(.3)
	w=host.world
	var d:Node=w.luna_door
	var a:Node=w.actor
	var fox:Node=w._fox
	w.cam.position_smoothing_enabled=false
	assert(fox.set_parameter("behavior_mode","IDLE") and fox.set_parameter("ai_enabled",false))
	place(a,Vector2(590,444));place(fox,Vector2(850,440))
	await frames(.12)
	assert(w.hud.activate_tool(Door.ID))
	var p:=Vector2(668,455)
	await pointer_at(screen(p))
	assert(d._placement_preview.visible and d._placement_valid and d._placement_address.is_equal_approx(Vector3(p.x,p.y,0.)),str([d._placement_address,d._placement_valid]))
	assert(d._placement_preview.texture==w.hud.showcase_tool_art(Door.ID))
	assert(d._placement_preview.position.is_equal_approx(p-Vector2(0.,Door.DOOR_HEIGHT*.5)))
	assert(not w._equipped_art.visible and d.ground_door().is_empty())
	await proof("01-valid-preview")
	w.cancel_shell_pointer()
	await frames(.08)
	assert(not d._placement_preview.visible and not d._placement_ring.visible)
	tap(KEY_E)
	assert(w.tool_is_carried(Door.ID))
	await pointer_at(screen(p))
	assert(d._placement_valid and d._placement_preview.visible and d._placement_ring.visible)
	# No clipping across a creature at a threshold edge, even if the
	# center-only player's old support check would have accepted it.
	place(fox,Vector2(715,455));await frames(.12)
	await pointer_at(screen(p))
	assert(d._placement_preview.visible and not d._placement_valid and d._placement_address==Vector3.INF,str([d._placement_address,fox.position]))
	tap_click(screen(p))
	assert(w.tool_is_carried(Door.ID) and d.ground_door().is_empty() and not w.click_walk.active)
	await proof("02-blocked-edge")
	place(fox,Vector2(850,440));await frames(.12)
	await pointer_at(screen(Vector2(1100,400)))
	assert(not d._placement_valid)
	tap_click(screen(Vector2(1100,400)))
	assert(w.tool_is_carried(Door.ID) and not w.click_walk.active)
	await pointer_at(w.hud.tool_center())
	assert(not d._placement_preview.visible)
	assert(w.hud.activate_tool("wand"))
	await pointer_at(screen(p))
	assert(not d._placement_preview.visible)
	assert(w.hud.activate_tool(Door.ID))
	await pointer_at(screen(p))
	assert(d._placement_valid)
	tap_click(screen(p))
	assert(not w.tool_is_carried(Door.ID) and not d._placement_preview.visible and not w.click_walk.active)
	var item:Dictionary=d.ground_door()
	assert(item.point.is_equal_approx(p) and not item.appearance.ready_to_use())
	await frames(.33)
	await proof("03-growing")
	await frames(.6)
	assert(item.appearance.ready_to_use() and d.near_home() and d._collect.visible)
	assert(item.icon.texture==w.hud.showcase_tool_art(Door.ID) and item.node.position.is_equal_approx(p))
	await proof("04-placed")
	var button:Vector2=d._collect.get_global_rect().get_center()
	# Pressing and releasing outside the contextual action does not pick or
	# enter a door. The same genuine node stays put.
	click(button,true);click(button+Vector2(0,55),false)
	assert(d.ground_door().node==item.node and not d.running())
	await frames(.08)
	assert(d._collect.visible)
	click(d._collect.get_global_rect().get_center(),true)
	w.cancel_shell_capture()
	click(d._collect.get_global_rect().get_center(),false)
	assert(not w.tool_is_carried(Door.ID) and d.ground_door().node==item.node)
	await frames(.12)
	tap_click(d._collect.get_global_rect().get_center())
	assert(w.tool_is_carried(Door.ID) and d.ground_door().is_empty() and not d.running() and not w.click_walk.active)
	await frames(.12)
	# E remains the equivalent placement gesture, and actual E aimed at the
	# placed threshold wins over the adjacent real rift.
	await pointer_at(screen(p))
	assert(d._placement_valid)
	tap(KEY_E);await frames(.85)
	assert(not w.tool_is_carried(Door.ID) and d.near_home())
	await pointer_at(d.ground_door().icon.get_global_transform_with_canvas().origin)
	tap(KEY_E);assert(d.phase==Door.Phase.LEAVING)
	await frames(.6)
	assert(d.in_room and a.location_id==Door.ROOM_ID and not d._placement_preview.visible and not d._collect.visible)
	await proof("05-interior")
	var return_point:Vector2=d.RETURN_DOOR-Vector2(12.,0.)
	tap_click(screen(return_point));await frames(1.7)
	assert(d.near_exit())
	tap(KEY_E);await frames(.6)
	assert(not d.running() and a.location_id!=Door.ROOM_ID and not w.tool_is_carried(Door.ID))
	await proof("06-return")
	print("PASS DOOR PLACEMENT: actual LMB/E, same painted preview/real threshold, invalid edge/range/HUD, collect release, return, ",hz," ",root.size)
	quit()
