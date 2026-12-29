extends SceneTree
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
var w:Node
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func click(point:Vector2,button:=MOUSE_BUTTON_LEFT):
	var screen:Vector2=w.get_viewport().get_canvas_transform()*point
	for pressed in [true,false]:
		var e:=InputEventMouseButton.new()
		e.button_index=button
		e.position=screen
		e.pressed=pressed
		w._input(e)
func place(body:Node,p:Vector2):
	body.position=p
	body.motion.reset_on_surface(p,0)
	body.velocity=Vector2.ZERO
	body.direction=Vector2.ZERO
	body._sync_projection()
func _test():
	var hz:=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,800)
	w=Entry.instantiate()
	root.add_child(w)
	await frames(9)
	var a=w.actor
	w.cam.position_smoothing_enabled=false
	place(a,Vector2(560,440))
	place(w._fox,Vector2(765,520))
	w._fox.set_parameter("behavior_mode","IDLE")
	w.set_test_input(Vector2.ZERO)
	await frames(5)
	assert(w.hud.activate_tool("wand"))
	var target:=Vector2(675,468)
	click(target)
	assert(w.click_walk.active,"free left click did not start a walk")
	await frames(hz*4)
	print("left target=",target," position=",a.position," active=",w.click_walk.active)
	assert(a.position.distance_to(target)<13,"Luna failed to arrive")
	assert(not w.click_walk.active,"route failed to complete")
	assert(w.hud.activate_tool("hourglass"))
	var target2:=Vector2(500,505)
	click(target2,MOUSE_BUTTON_LEFT)
	assert(w.click_walk.active,"ordinary click with a held tool did not start")
	await frames(hz*5)
	assert(a.position.distance_to(target2)<13,"right-click route failed")
	assert(w.hud.activate_tool("wand"))
	click(Vector2(710,450))
	assert(w.click_walk.active)
	w.set_test_input(Vector2.LEFT)
	await frames(hz/2)
	assert(not w.click_walk.active,"keyboard failed to cancel route")
	assert(w.click_walk._age >= 1.4, "Cancelled marker is still animated")
	w.set_test_input(Vector2.ZERO)
	await frames(hz/3)
	var before:Vector2=a.position
	click(Vector2(620,-300))
	assert(not w.click_walk.active,"out of viewport moved")
	await frames(hz/3)
	assert(a.position.distance_to(before)<15)
	place(w._fox,a.position+Vector2(95,0))
	await frames(4)
	var point:Vector2=w._hack_pick_rect(w._fox).get_center()
	var e:=InputEventMouseButton.new()
	e.position=point
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=true
	w._input(e)
	assert(w._target.is_empty() and w.click_walk.active,"A regular click must walk even over a hackable creature")
	var hack:=InputEventKey.new()
	hack.keycode=KEY_Z
	hack.physical_keycode=KEY_Z
	hack.pressed=true
	w._input(hack)
	assert(w.editor.visible and not w.click_walk.active,"Explicit Z must interrupt movement and hack the aimed creature")
	w.close_target()
	# A genuine physics wall in the central meadow tests the grid detour.
	var wall:Dictionary={"bounds":Rect2(630,400,32,80),"height":250.0,"layer":1}
	w._walls.append(wall)
	w._build_wall(wall)
	if not a.walls.has(wall):a.walls.append(wall)
	place(a,Vector2(560,440))
	place(w._fox,Vector2(790,420))
	await frames(5)
	var detour:=Vector2(735,440)
	var spot:Vector2=w.get_viewport().get_canvas_transform()*detour
	assert(w.click_walk.begin(spot,a),"detour route missing")
	assert(w.click_walk.path.size()>1,"solid body not routed around")
	await frames(hz*6)
	print("detour target=",detour," position=",a.position)
	assert(a.position.distance_to(detour)<13,"detour failed")
	# Clicking off the polygon is never a route into the abyss.
	var illegal:Vector2=w.get_viewport().get_canvas_transform()*Vector2(40,40)
	assert(not w.click_walk.begin(illegal,a))
	assert(w.duplication_lake.travel(true),"lake travel failed")
	await frames(9)
	var lake_goal:=Vector2(2440,650)
	click(lake_goal)
	assert(w.click_walk.active,"lake bank click missing")
	await frames(hz*5)
	assert(a.position.distance_to(lake_goal)<13,"lake route failed")
	print("CLICK WALK OK: left/right, arrival, manual cancellation, rejection, tool priority, wall detour, lake bank @",hz)
	w.queue_free()
	await process_frame
	quit(0)
