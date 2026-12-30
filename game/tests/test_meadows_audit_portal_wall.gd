extends SceneTree
# Real F6 scene, actual pointer and explicit HUD control. Original low
# cliff, neither artificial geometry nor an invisible oversized mouth.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Pair=preload("res://scripts/meadows/meadow_portal_pair.gd")
const Optics=preload("res://scripts/meadows/meadow_portal_optics.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Surface=preload("res://scripts/meadows/meadow_portal_wall_surface.gd")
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
	Input.parse_input_event(e)
func key(k:Key):edge(k,true);edge(k,false)
func screen(point:Vector2)->Vector2:return w.get_viewport().get_canvas_transform()*point
func point_at(point:Vector2):
	var e:=InputEventMouseMotion.new()
	e.position=screen(point)
	w.get_viewport().push_input(e,true)
func click_screen(point:Vector2,index:=MOUSE_BUTTON_LEFT):
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.position=point;e.button_index=index;e.pressed=down
		w.get_viewport().push_input(e,true)
func click(point:Vector2,index:=MOUSE_BUTTON_LEFT):click_screen(screen(point),index)
func wheel(point:Vector2,up:bool):
	var e:=InputEventMouseButton.new()
	e.position=screen(point)
	e.button_index=MOUSE_BUTTON_WHEEL_UP if up else MOUSE_BUTTON_WHEEL_DOWN
	e.pressed=true
	w.get_viewport().push_input(e,true)
func size_button(up:bool):
	var r:Rect2=w.hud.portal_size_rect()
	click_screen(r.position+r.size*Vector2(.86 if up else .14,.5))
func place(body:Node,p:Vector2):
	body.position=p
	body.motion.reset_on_surface(p,0.)
	body.direction=Vector2.ZERO
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body.location_id=w._entity_location(p)
	body._sync_projection()
func capture(label:String):
	var d:=OS.get_environment("LUNA_PORTAL_WALL_PROOF")
	if d.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(d)
	assert(root.get_texture().get_image().save_png(d.path_join(label+".png"))==OK)
func cross(k:Key,p:Node):
	p.reset_traveler_trace()
	await frames(2)
	edge(k,true)
	for i in hz*2:
		await physics_frame
		if p.phase==Pair.Phase.CROSSING:break
	edge(k,false)
	assert(p.phase==Pair.Phase.CROSSING,str([w.actor.position,p._points,p._sizes,p._arrival_size(w.actor,1)]))
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://natural_portal_wall_audit_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	await frames(9);w=host.world
	var a:Node=w.actor
	var fox:Node=w._fox
	var p:Node=w.utility_artifacts.portals
	assert(w.get_node_or_null("PortalCliff")==null and not w._walls.any(func(row):return row.get("portal_wall_surface",false)))
	assert(Optics.FLOOR_WIDTH==108. and Pair.FLOOR_MOUTH_RADII.x>50. and Pair.FLOOR_ENTRY_RADII.x>Pair.FLOOR_ENTRY_RADII.y)
	var face:=Vector2(708,92)
	var surface:=Surface.by_id("FALLS_CENTRAL")
	var foot:=Surface.anchor(surface,face.x)
	var exit:=Surface.arrival(surface,face.x)
	assert(Surface.face_contains(surface,face) and Surface.aperture_fits(surface,foot,.243) and not Surface.aperture_fits(surface,foot,1.))
	assert(p._surface_live(surface,face.x) and not w.spatial.contains(Surface.physical_edge(surface,face.x)-Vector2(0,8)))
	place(a,Vector2(800,260));place(fox,Vector2(800,400));fox.set_parameter("behavior_mode","IDLE");fox.set_parameter("ai_enabled",false)
	w.cam.position_smoothing_enabled=false
	await frames(4)
	assert(w.hud.activate_tool("portal-gun"))
	point_at(face);await frames(2)
	assert(p._aim.wall and p._aim.surface==surface.id and not p._aim.valid and p._aim.size==1.)
	click(face);assert(p.pair_mask()==0)
	await capture("01-large-rejected-on-actual-face")
	# Clicking the visible control edits the requested scale, without
	# shooting or silently shrinking to the wall's allowable size.
	for i in 9:size_button(false)
	await frames(2)
	var small:float=p.aim_scale
	assert(small>=Pair.MIN_SCALE and small<.25 and p.pair_mask()==0 and p._aim.wall and p._aim.valid,str([small,p._aim]))
	assert(p._aim.art.is_equal_approx(foot) and p._aim.size==small)
	await capture("02-explicit-size-small-fits")
	# Deliberate increase makes the outline red again; no clamping.
	size_button(true);size_button(true);await frames(2)
	assert(p.aim_scale>small and p._aim.size==p.aim_scale and not p._aim.valid)
	size_button(false);size_button(false);await frames(2)
	assert(is_equal_approx(p.aim_scale,small) and p._aim.valid)
	click(face);assert(p.pair_mask()==1 and p._wall_ends[0] and p._opening[0]==0.)
	await frames(roundi(.3*hz))
	assert(p._points[0].is_equal_approx(exit) and p._art_points[0].is_equal_approx(foot) and p._opening[0]==1.)
	await capture("03-small-opening-on-natural-rock")
	# Actual floor partner has the same selected size, and a normal Luna
	# cannot enter the small mouth even when the path reaches its center.
	var floor:=Vector2(650,270)
	click(floor,MOUSE_BUTTON_RIGHT);assert(p.pair_mask()==3 and not p._wall_ends[1])
	assert(not p._aperture_fits(a,1,1.) and not p._aperture_fits(a,0,1.))
	place(a,floor-Vector2(28,0));p.reset_traveler_trace();await frames(2)
	edge(KEY_D,true);await frames(roundi(.24*hz));edge(KEY_D,false)
	assert(p.phase==Pair.Phase.READY and a.position.distance_to(Vector2(exit.x,exit.y))>60.)
	await capture("04-normal-body-cannot-pass")
	assert(a.set_parameter("size",.5))
	a.apply_size_potion("SHRINK",18.)
	assert(is_equal_approx(a.body_size,.25))
	place(a,floor-Vector2(28,0));await frames(3)
	assert(p._aperture_fits(a,1,1.) and p._aperture_fits(a,0,1.))
	await cross(KEY_D,p)
	var arrivals:Array=[]
	p.traversed.connect(func(slot):arrivals.append([slot,a.position,a._impulse_velocity,a.motion.vertical_speed,w.moon.visual_state,w.moon.direction,w.moon.jump_frame]))
	for i in 4*hz:
		if p.phase==Pair.Phase.READY:break
		await frames(1)
	assert(p.phase==Pair.Phase.READY and arrivals.size()==1)
	assert(arrivals[0][0]==1 and arrivals[0][2].dot(Vector2.DOWN)>=Pair.WALL_EXIT_SPEED-.01 and arrivals[0][3]>=Pair.WALL_EXIT_LIFT-.01)
	assert(is_equal_approx(w.moon.body_visual_size,.25))
	assert(arrivals[0][4]=="jump" and arrivals[0][5]==&"south" and arrivals[0][6]==0,str(arrivals))
	await capture("05-proportional-wall-outlet")
	await frames(hz);assert(a.motion.grounded and a.position.y>exit.y+20.)
	await capture("06-settled-small-body")
	# A smaller body can also enter the real opening from its approach;
	# cancellation preserves identity/scale and safe return.
	place(a,Vector2(exit.x,exit.y+28.))
	await cross(KEY_W,p)
	key(KEY_X);await frames(3)
	assert(p.pair_mask()==0 and p.phase==Pair.Phase.READY and a.visible and w.moon.visible and a.motion.grounded)
	# A separate authored natural face uses the very same fit contract.
	place(a,Vector2(430,300));await frames(4)
	assert(w.hud.activate_tool("portal-gun"))
	var side:=Vector2(420,110)
	p.aim_scale=.42
	point_at(side);await frames(2)
	assert(p._aim.get("surface","")=="FALLS_WEST" and p._aim.get("valid",false),str([p._aim,screen(side),w.hud.hit(screen(side)),w.hud.active_tool()]))
	click(side);await frames(roundi(.3*hz))
	assert(p.pair_mask()==1 and p._wall_ends[0] and p.wall_mouth_id(p._points[0],p._art_points[0],p._sizes[0])=="FALLS_WEST")
	await capture("07-second-natural-face")
	click(floor,MOUSE_BUTTON_RIGHT);assert(p.pair_mask()==3)
	var data:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w)))
	assert(data.portals[0].surface_id=="FALLS_WEST")
	assert(w.restore_meadow_profile(data))
	p=w.utility_artifacts.portals
	assert(p.pair_mask()==3 and p._opening[0]==1. and p.wall_mouth_id(p._points[0],p._art_points[0],p._sizes[0])=="FALLS_WEST")
	# A genuine old prototype-wall save migrates only its removed mouth.
	# Its valid partner, actor, equipment and all other state survive.
	var legacy:Dictionary=data.duplicate(true)
	legacy.portals[0]={"wall":true,"point":[678.,180.,0.],"art":[678.,146.,0.],"size":1.22,"location_id":Surface.LOCATION}
	assert(w.restore_meadow_profile(legacy))
	p=w.utility_artifacts.portals
	assert(p.pair_mask()==2 and p._points[1].is_equal_approx(Vector3(floor.x,floor.y,0.)) and p._opening[1]==1.)
	assert(is_equal_approx(float(w.actor.get_parameter("size")),.5))
	print("PASS NATURAL PORTAL WALL: original terrain, multiple traced faces, buttons and rejection, large body refuses small opening, real proportional outlet, floor oval, migration ",hz," ",root.size)
	quit()
