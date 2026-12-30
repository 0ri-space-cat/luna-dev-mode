extends SceneTree
# Contact follows the actual authored reach, not a 35px foot-only click.
# Test the real right button, target head, miss, retreat, and solid geometry.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Sockets=preload("res://scripts/meadows/meadow_ability_sockets.gd")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
var w:Node
var host:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(seconds:float):
	for i in ceili(seconds*hz):await physics_frame
	await process_frame
func click(point:Vector2):
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.pressed=down;e.position=point;e.button_index=MOUSE_BUTTON_RIGHT
		w.get_viewport().push_input(e,true)
func place(body:Node,p:Vector2,region:="ET_MEADOWS_ART_TEST"):
	assert(Travel._place(w,body,p,0.,region),str([p,region]))
	body.velocity=Vector2.ZERO;body._impulse_velocity=Vector2.ZERO;body._sync_projection()
func target(body:Node)->Vector2:
	var art:Sprite2D=w._visual_for_target(body.entity_id)
	assert(is_instance_valid(art))
	var r:=Sockets.visible_bounds(art)
	# Intentionally point at an actual painted pixel in the upper half.
	for y in range(roundi(r.position.y+r.size.y*.18),roundi(r.position.y+r.size.y*.55)):
		for offset in [0.,-.10,.10,-.20,.20,-.35,.35]:
			var p:=Vector2(r.get_center().x+r.size.x*offset,y)
			if art.is_pixel_opaque(p):return art.get_global_transform_with_canvas()*p
	assert(false,"No actual painted target")
	return Vector2.INF
func snap(label:String):
	var d:=OS.get_environment("LUNA_NUDGE_REACH_PROOF")
	if d.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(d)
	assert(root.get_texture().get_image().save_png(d.path_join(label+".png"))==OK)
func strike(fox:Node,gap:Vector2,expect:bool,label:String)->bool:
	place(w.actor,Vector2(650,450));place(fox,w.actor.position+gap)
	await frames(.08);w.cam.force_update_scroll()
	var before:int=w.comic_nudge.contacts
	var hp:int=fox.get_parameter("health")
	var start:Vector2=fox.position
	click(target(fox))
	assert(w.comic_nudge.busy(),label)
	assert(fox.get_parameter("health")==hp)
	await frames(.065)
	await snap(label+"-windup")
	for i in ceili(.15*hz):
		await physics_frame
		if w.comic_nudge.age>=w.comic_nudge.WINDUP and w.comic_nudge.age<.19:break
	await snap(label+"-strike")
	await frames(.24)
	assert(w.comic_nudge.contacts==before+int(expect),str([label,before,w.comic_nudge.contacts,gap]))
	assert(fox.get_parameter("health")==hp-int(expect))
	if expect:
		assert(fox.position.distance_to(start)>5.,str([label,start,fox.position]))
		await snap(label+"-reaction")
	return true
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT").begins_with("1024") else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://nudge_reach_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	await frames(.3);w=host.world
	w.cam.position_smoothing_enabled=false
	var fox:Node=w._fox
	assert(fox.set_parameter("behavior_mode","IDLE"))
	assert(w.hud.activate_tool("wand"))
	assert(await strike(fox,Vector2(83,-6),true,"01-wand-visible-reach"))
	assert(await strike(fox,Vector2(135,0),false,"02-wand-miss"))
	assert(w.hud.activate_tool("remote"))
	assert(await strike(fox,Vector2(74,-6),true,"03-tool-visible-reach"))
	assert(w.hud.activate_tool("wand"))
	assert(w.projection.drop_at(Vector2(640,515),"ET_MEADOWS_ART_TEST"))
	w._restore_ground_wand(Vector2(640,515),0.)
	assert(await strike(fox,Vector2(60,-5),true,"04-palm-visible-reach"))
	assert(await strike(fox,Vector2(114,0),false,"05-palm-miss"))
	# Show the same contact rule on actual physical geometry, without a
	# fake QA wall insertion. The authored terrace is 56 wide and 100 high.
	host.queue_free();await process_frame
	host=Session.instantiate()
	host.location_catalog_path="res://tests/fixtures/meadow_hostility_catalog.json"
	host.profile_path="user://nudge_wall_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	await frames(.3);w=host.world
	var region:="QA_HOSTILITY_SETTLEMENT"
	assert(Travel.move_to_address(w,w.actor,region))
	w.cam.position_smoothing_enabled=false
	fox=w._fox
	assert(fox.set_parameter("behavior_mode","IDLE"))
	assert(w.hud.activate_tool("wand"))
	place(w.actor,Vector2(5683,435),region);place(fox,Vector2(5773,435),region)
	await frames(.08);w.cam.force_update_scroll()
	var hp:int=fox.get_parameter("health")
	assert(not Body.segment_clears_walls(Vector3(5683,435,14),Vector3(5773,435,12),w._walls))
	click(target(fox))
	assert(w.comic_nudge.busy())
	await frames(.3)
	assert(w.comic_nudge.contacts==0 and fox.get_parameter("health")==hp)
	print("PASS F6 NUDGE REACH: real painted head, wand/tool/palm contact at visible reach, actual miss, no through solid, ",hz," ",root.size)
	host.queue_free();await process_frame
	quit()
