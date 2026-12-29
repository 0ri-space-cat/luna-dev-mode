extends SceneTree
# Contact and priority through the real game viewport.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
var w:Node
var host:Node
var hz:=60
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
	print("PASS comic nudge: one HP, no mana, real contact, retreat, wand, tool, bare hand and portal priority ",hz)
	quit()
