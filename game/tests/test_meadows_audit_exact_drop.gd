extends SceneTree
# Test actual pointer capture in a real Session; no clamped/silent
# relocation and no unavailable icons in the ring or catalog.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Policy=preload("res://scripts/runtime2d/wand_edit_policy_2d.gd")
var w:Node
var host:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func key(k:Key):
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.physical_keycode=k;e.keycode=k;e.pressed=down
		w.get_viewport().push_input(e,true)
func button(p:Vector2,down:bool,canceled:=false):
	var e:=InputEventMouseButton.new()
	e.position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;e.canceled=canceled
	w.get_viewport().push_input(e,true)
func click(p:Vector2):
	button(p,true);button(p,false)
func motion(p:Vector2,held:=true):
	var e:=InputEventMouseMotion.new()
	e.position=p;e.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0
	w.get_viewport().push_input(e,true)
func place(body:Node,p:Vector2):
	body.position=p
	body.motion.reset_on_surface(p,0.)
	body.velocity=Vector2.ZERO
	body.direction=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body._sync_projection()
func slot_screen(id:String)->Vector2:
	var hub:Vector2=w.hud.wheel_center()
	var i:int=w.hud.favorites.find(id)
	assert(i>=0)
	return w.hud.screen(hub)+(w.hud.wheel_slot(hub,i)-hub)*w.hud.compass_scale()
func screen(p:Vector2)->Vector2:return w.get_viewport().get_canvas_transform()*(p-Vector2(0,w.actor.motion.elevation))
func capture(label:String):
	var d:=OS.get_environment("LUNA_EXACT_DROP_PROOF")
	if d.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(d)
	root.get_texture().get_image().save_png(d.path_join(label+".png"))
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://exact_drop_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	await frames(9)
	w=host.world
	var a:Node=w.actor
	var hud:Node=w.hud
	var start:=Vector2(590,444)
	place(a,start)
	place(w._fox,Vector2(806,385))
	w._fox.set_parameter("behavior_mode","IDLE")
	w.cam.position_smoothing_enabled=false
	await frames(4)
	var exact:=Vector2.INF
	var far:=Vector2.INF
	for i in 32:
		var dir:=Vector2.from_angle(i*TAU/32.)
		var point:=start+dir*105.
		var p:=screen(point)
		if hud.hit(p).is_empty() and w._tool_floor_address("gravity-gun",p).is_finite():exact=p;break
	for i in 32:
		var point:=start+Vector2.from_angle(i*TAU/32.)*(Policy.REACH_PX+80.)
		var p:=screen(point)
		if w.get_viewport_rect().has_point(p) and hud.hit(p).is_empty():far=p;break
	assert(exact.is_finite() and far.is_finite())
	assert(not w._tool_floor_address("gravity-gun",far).is_finite())
	# Short click in wheel still activates, no drop.
	key(KEY_TAB);assert(hud.wheel_open)
	click(slot_screen("gravity-gun"))
	assert(hud.active_tool()=="gravity-gun" and not hud.wheel_open and w.tool_is_carried("gravity-gun"))
	assert(hud.activate_tool("wand"))
	# Long drag of a non-selected tool: exact destination or retain.
	key(KEY_TAB)
	var source:=slot_screen("gravity-gun")
	button(source,true)
	assert(w._wheel_drag_candidate=="gravity-gun")
	motion(far)
	assert(w._drag_id.ends_with("gravity-gun") and not hud.wheel_open)
	button(far,false)
	assert(w.tool_is_carried("gravity-gun") and w._drag_id.is_empty() and hud.active_tool()=="wand")
	# A lost trackpad button cannot turn hover into a release/selection.
	key(KEY_TAB);button(slot_screen("gravity-gun"),true)
	motion(exact,false)
	assert(w._wheel_drag_candidate.is_empty() and not hud.tool_down and hud.wheel_open)
	button(exact,false)
	assert(w.tool_is_carried("gravity-gun") and hud.active_tool()=="wand")
	key(KEY_ESCAPE)
	# Opening map interrupts pending ring capture and never commits drop.
	key(KEY_TAB);button(slot_screen("gravity-gun"),true)
	key(KEY_M);assert(hud.map_large and w._wheel_drag_candidate.is_empty())
	button(exact,false);key(KEY_ESCAPE)
	assert(w.tool_is_carried("gravity-gun") and not hud.map_large)
	key(KEY_TAB);button(slot_screen("gravity-gun"),true)
	motion(exact)
	assert(not hud.wheel_open and not w._drag_id.is_empty())
	await frames(12)
	await capture("01-ring-drag")
	var address:Vector3=w._tool_floor_address("gravity-gun",exact)
	assert(address.is_finite())
	button(exact,false)
	assert(not w.tool_is_carried("gravity-gun") and hud.active_tool()=="wand" and w._drag_id.is_empty())
	var item:Dictionary=w._showcase_ground["gravity-gun"]
	assert(Vector2(item.point).distance_to(Vector2(address.x,address.y))<.05)
	await frames(hz)
	await capture("02-exact-tool")
	# Missing tool is a blank ring slot, not a dim icon or catalog tile.
	key(KEY_TAB)
	var index:int=hud.favorites.find("gravity-gun")
	assert(index>=0 and hud.wheel_tool(index).is_empty())
	assert(not hud.catalog_tools().has("gravity-gun"))
	await capture("03-ring-absent")
	click(hud.screen(hud.wheel_center()))
	assert(hud.catalog_open and not hud.catalog_tools().has("gravity-gun"))
	await capture("04-catalog-absent")
	key(KEY_ESCAPE)
	var icon:Sprite2D=item.icon
	var p:Vector2=icon.get_global_transform_with_canvas().origin
	aim_at(p);key(KEY_E)
	assert(w.tool_is_carried("gravity-gun") and hud.wheel_tool(index)=="gravity-gun" and hud.catalog_tools().has("gravity-gun"))
	# Real pocket item exact, reachable, rejected out of reach, no duplicates.
	assert(hud.activate_tool("wand"))
	key(KEY_I)
	var donut:Node=w.entities.get_entity("DONUT")
	assert(is_instance_valid(donut) and donut.stowed)
	var slot:int=w.backpack.items.find("DONUT")
	assert(slot>=0)
	var src:Vector2=hud.slot_visual_rect(slot).get_center()
	button(src,true);motion(far);button(far,false)
	assert(donut.stowed and w.backpack.items[slot]=="DONUT")
	var pocket_point:=Vector2.INF
	for i in 32:
		var point:=start+Vector2.from_angle(i*TAU/32.)*100.
		var p2:=screen(point)
		if hud.hit(p2).is_empty() and w._reachable_pocket_drop(donut,point,0.).is_finite():pocket_point=p2;break
	assert(pocket_point.is_finite())
	var picked:Vector3=w._projected_drop_address(pocket_point)
	button(src,true);motion(pocket_point)
	await frames(10)
	await capture("05-pocket-drag")
	button(pocket_point,false)
	assert(not donut.stowed and w.backpack.items[slot].is_empty() and donut.position.distance_to(Vector2(picked.x,picked.y))<.05)
	await frames(hz)
	assert(donut.motion.grounded and donut.position.distance_to(Vector2(picked.x,picked.y))<.1)
	await capture("06-exact-pocket")
	key(KEY_I)
	# Wand is another physical artifact, not a special cursor clamp.
	var wand_source:Vector2=hud.tool_center()
	button(wand_source,true);motion(far);button(far,false)
	assert(w.projection.carried and w._drag_id.is_empty())
	var wand_dest:=Vector2.INF
	for i in 32:
		var candidate:Vector2=start+Vector2.from_angle(i*TAU/32.)*88.
		var ps:=screen(candidate)
		if hud.hit(ps).is_empty() and w._tool_floor_address("wand",ps).is_finite():wand_dest=ps;break
	assert(wand_dest.is_finite())
	var wand_ground:Vector3=w._tool_floor_address("wand",wand_dest)
	button(wand_source,true);motion(wand_dest);button(wand_dest,false)
	assert(not w.projection.carried and w.projection.ground_position.distance_to(Vector2(wand_ground.x,wand_ground.y))<.05)
	await frames(hz)
	await capture("07-exact-wand")
	assert(w._take_ground_wand() and w.projection.carried)
	print("PASS exact drop, real ring click/drag, missing tool hidden/reappears, map cancels, reachable exact pocket, unreachable retains ",hz," ",root.size)
	quit()
func aim_at(p:Vector2):
	var e:=InputEventMouseMotion.new();e.position=p
	w.get_viewport().push_input(e,true)
