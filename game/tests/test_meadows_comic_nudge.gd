extends SceneTree
# Contact and priority through the real game viewport.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
var w:Node
var host:Node
var hz:=60
var proof:=OS.get_environment("LUNA_NUDGE_CONTACT_PROOF")
func shot(label:String)->void:
	if proof.is_empty():return
	RenderingServer.frame_post_draw.connect(func():
		assert(root.get_texture().get_image().save_png(proof.path_join(label+".png"))==OK),CONNECT_ONE_SHOT)

func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func click(point:Vector2):
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.pressed=down
		e.position=point
		e.button_index=MOUSE_BUTTON_RIGHT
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
	host.profile_path="user://comic_nudge_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(12)
	w=host.world
	var a:Node=w.actor
	var fox:Node=w._fox
	assert(fox.set_parameter("behavior_mode","IDLE"))
	place(a,Vector2(590,493))
	place(fox,Vector2(632,493))
	w.cam.position_smoothing_enabled=false
	await frames(4)
	assert(w.hud.activate_tool("wand"))
	var target:Vector2=w._hack_pick_rect(fox).get_center()
	var health:int=fox.get_parameter("health")
	var mana:float=w.mana
	var releases:int=w.fire.releases
	click(target)
	assert(w.comic_nudge.busy() and w.comic_nudge.tool=="wand")
	assert(fox.get_parameter("health")==health,"not instant damage on press")
	await frames(ceili(.19*hz))
	assert(w.comic_nudge.last_target==fox.entity_id and w.comic_nudge.contacts==1)
	assert(fox.get_parameter("health")==health-1 and w.fire.releases==releases and w.mana>=mana,str([health,fox.get_parameter("health"),releases,w.fire.releases,mana,w.mana]))
	await frames(ceili(.30*hz))
	assert(not w.comic_nudge.busy())
	place(fox,Vector2(632,493))
	await frames(3)
	assert(w.hud.activate_tool("remote"))
	target=w._hack_pick_rect(fox).get_center()
	click(target)
	assert(w.comic_nudge.busy() and w.comic_nudge.tool=="remote")
	await frames(ceili(.32*hz))
	assert(w.comic_nudge.contacts==2 and fox.get_parameter("health")==health-2)
	assert(not w.remote.has_focus_mode())
	# A target that retreats during preparation is not contacted magically.
	place(fox,Vector2(632,493))
	await frames(3)
	click(w._hack_pick_rect(fox).get_center())
	place(fox,Vector2(790,493))
	await frames(ceili(.32*hz))
	assert(w.comic_nudge.contacts==2)
	# Right click still belongs to the orange portal, never the swat.
	assert(w.hud.activate_tool("portal-gun"))
	click(w.get_viewport().get_canvas_transform()*Vector2(760,470))
	assert(not w.comic_nudge.busy() and w.comic_nudge.contacts==2)
	assert(w.hud.activate_tool("wand"))
	var drop:=Vector2(555,493)
	assert(w.projection.drop_at(drop,w._entity_location(drop)))
	w._restore_ground_wand(drop,0.0)
	place(fox,Vector2(632,493))
	await frames(3)
	click(w._hack_pick_rect(fox).get_center())
	assert(w.comic_nudge.busy() and w.comic_nudge.tool.is_empty())
	await frames(ceili(.33*hz))
	assert(w.comic_nudge.contacts==3 and fox.get_parameter("health")==health-3)
	# Relative body size matters independently of the editable mass.
	# Each real click contacts at the same physical gap, never teleports.
	var speeds:Array[float]=[]
	var launches:Array[float]=[]
	var travel:Array[float]=[]
	for size in [0.50,1.0,3.0]:
		place(a,Vector2(590,493))
		place(fox,Vector2(780,450))
		assert(fox.set_parameter("size",size),str(size))
		if size==.50:
			assert(fox.can_apply_size_potion("SHRINK"))
			fox.apply_size_potion("SHRINK",.8)
		await frames(hz/2)
		# Keep the real foot radii from overlapping as body size changes.
		var gap:float=maxf(27.0,a.foot_radius()+fox.foot_radius()+2.0)
		place(fox,a.position+Vector2(gap,0.0))
		await frames(2)
		var contacts:int=w.comic_nudge.contacts
		click(w._hack_pick_rect(fox).get_center())
		for i in ceili(.24*hz):
			await physics_frame
			if w.comic_nudge.contacts>contacts:break
		assert(w.comic_nudge.contacts==contacts+1,str([size,fox.body_size,gap,w.comic_nudge.last_target]))
		shot("size-%s-contact"%str(size))
		speeds.append(fox._impulse_velocity.length())
		launches.append(fox.motion.vertical_speed)
		var start:Vector2=fox.position
		var max_gap:=0.0
		for i in ceili(.7*hz):
			await physics_frame
			max_gap=maxf(max_gap,fox.position.distance_to(start))
			if i==roundi(.23*hz):shot("size-%s-flight"%str(size))
		travel.append(max_gap)
	assert(speeds[0]>speeds[1]*6.0 and speeds[0]>1100.0 and launches[0]>150.0,str(speeds))
	assert(speeds[2]<speeds[1]*.25 and absf(launches[2])<5.0,str(speeds))
	assert(travel[0]>travel[1]*3.0 and travel[2]<travel[1]*.3,str(travel))
	print("PASS comic nudge: one HP, wand/tool/palm/portal, real size-dependent velocity ",speeds," lift ",launches," distance ",travel," ",hz)
	quit()
