extends SceneTree
# Real F6 wall/floor pair: visible reveal, physical wall outlet, entry,
# clear during passage, restoration of settled optics.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Pair=preload("res://scripts/meadows/meadow_portal_pair.gd")
const Optics=preload("res://scripts/meadows/meadow_portal_optics.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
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
func click(point:Vector2,index:=MOUSE_BUTTON_LEFT):
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.position=w.get_viewport().get_canvas_transform()*point;e.button_index=index;e.pressed=down
		w.get_viewport().push_input(e,true)
func place(body:Node,p:Vector2):
	body.position=p
	body.motion.reset_on_surface(p,0.)
	body.direction=Vector2.ZERO
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body._sync_projection()
func capture(label:String):
	var d:=OS.get_environment("LUNA_PORTAL_WALL_PROOF")
	if d.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(d)
	root.get_texture().get_image().save_png(d.path_join(label+".png"))
func cross(k:Key,p:Node):
	p.reset_traveler_trace()
	await frames(2)
	edge(k,true)
	for i in hz:
		await physics_frame
		if p.phase==Pair.Phase.CROSSING:break
	edge(k,false)
	assert(p.phase==Pair.Phase.CROSSING)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://portal_wall_audit_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	await frames(9);w=host.world
	var a:Node=w.actor
	var fox:Node=w._fox
	var p:Node=w.utility_artifacts.portals
	place(a,Vector2(800,260));place(fox,Vector2(800,380));fox.set_parameter("behavior_mode","IDLE")
	w.cam.position_smoothing_enabled=false
	await frames(4)
	assert(w.hud.activate_tool("portal-gun"))
	click(Vector2(676,96))
	assert(p.pair_mask()==1 and p._wall_ends[0] and p._opening[0]==0. and p._optics[0]._glass.scale.x<.12)
	await capture("01-opening-start")
	await frames(roundi(.13*hz))
	assert(p._opening[0]>.35 and p._opening[0]<.95 and p._optics[0]._glass.scale.x>.2 and p._optics[0]._glass.scale.x<1.)
	await capture("02-opening-mid")
	await frames(roundi(.3*hz))
	assert(p._opening[0]==1. and p._optics[0]._glass.scale==Vector2.ONE)
	await capture("03-open-wall")
	click(Vector2(609,282),MOUSE_BUTTON_RIGHT)
	assert(p.pair_mask()==3)
	await frames(roundi(.3*hz))
	place(a,Vector2(567,282))
	await cross(KEY_D,p)
	var arrivals:Array=[]
	p.traversed.connect(func(slot):arrivals.append([slot,a.position,a._impulse_velocity,a.motion.vertical_speed]))
	for i in 3*hz:
		if p.phase==Pair.Phase.READY:break
		await frames(1)
	assert(p.phase==Pair.Phase.READY and arrivals.size()==1)
	assert(arrivals[0][0]==1 and arrivals[0][2].dot(Vector2.DOWN)>=Pair.WALL_EXIT_SPEED-.01 and arrivals[0][3]>=Pair.WALL_EXIT_LIFT-.01)
	assert(a.visible and w.moon.visible)
	await frames(roundi(.12*hz));await capture("04-physical-wall-outlet")
	assert(a.position.y>Pair.CLIFF_ARRIVAL.y and a.motion.elevation>0.)
	await frames(hz);assert(a.motion.grounded and a.position.y>Pair.CLIFF_ARRIVAL.y+20.)
	await capture("05-exit-settled")
	# Enter the same actual wall mouth from its front, without a QA teleport
	# across the portal. Remove the pair mid-crossing and verify real recovery.
	place(a,Vector2(Pair.CLIFF_ARRIVAL.x,Pair.CLIFF_ARRIVAL.y+48.))
	await cross(KEY_W,p)
	key(KEY_X);await frames(3)
	assert(p.pair_mask()==0 and p.phase==Pair.Phase.READY and a.visible and w.moon.visible and a.motion.grounded)
	# Scale-aware wall base and restored optical phase.
	place(a,Vector2(674,260));await frames(2)
	click(Vector2(676,96));await frames(roundi(.3*hz))
	var data:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w)))
	assert(w.restore_meadow_profile(data))
	p=w.utility_artifacts.portals
	assert(p.pair_mask()==1 and p._opening[0]==1. and p._optics[0]._glass.scale==Vector2.ONE)
	assert(is_equal_approx(Optics.aperture_center(Pair.CLIFF_FOOT,true,.5).y+Optics.WALL_HEIGHT*.25,Pair.CLIFF_FOOT.y))
	print("PASS portal reveal, real wall impulse, physical entry and cancel, restored optics ",hz," ",root.size)
	quit()
