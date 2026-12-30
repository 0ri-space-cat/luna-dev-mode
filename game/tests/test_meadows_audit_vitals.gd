extends SceneTree
# Real outer session, live resource values, bright and dark world, and
# resized window. The decorative shadow never changes HUD hit targets.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
var w:Node
var host:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(t:float):
	for i in ceili(t*hz):await physics_frame
	await process_frame
func snap(label:String):
	var d:=OS.get_environment("LUNA_VITALS_PROOF")
	if d.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(d)
	assert(root.get_texture().get_image().save_png(d.path_join(label+".png"))==OK)
func check_hit():
	var h:Node=w.hud
	for id:String in ["PORTRAIT","HEALTH","MANA","STAMINA"]:
		assert(h.hit(h.screen(h.anchor_for(id)))==id)
	assert(h.hit(Vector2(420,65)*h.vital_block_scale()).is_empty())
	for i in 3:
		var l:Dictionary=h.vital_text_layout(i,"100 / 100")
		assert(l.label==l.label.round() and l.amount==l.amount.round())
		assert(l.label.x+l.widths.x+2.<=l.amount.x,str(l))
		assert(l.size<=roundi(h.VITAL_LABEL_SIZE*h.vital_block_scale()) and l.size>=7)
	assert(h._vital_shadow.resource_path.ends_with("/vitals/light/backing.png"))
	var soft:Image=h._vital_soft_matte.get_image()
	assert(soft.get_width()==1080 and soft.get_height()==476)
	assert(soft.get_pixel(0,238).a<.01 and soft.get_pixel(1079,238).a<.01)
	assert(soft.get_pixel(540,0).a<.01 and soft.get_pixel(540,475).a<.01)
	assert(soft.get_pixel(540,238).a>.45)
	# The broad edge's neighboring samples are not a hard alpha jump.
	for x in range(720,1040,8):assert(absf(soft.get_pixel(x,238).a-soft.get_pixel(x+8,238).a)<.08)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT").begins_with("1024") else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://vital_audit_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	await frames(.3)
	w=host.world
	w.cam.position_smoothing_enabled=false
	await frames(.1)
	check_hit()
	await snap("01-day-full")
	assert(w.actor.record.set_parameter("health",34))
	w.mana=47.;w.stamina=18.
	await frames(.05)
	assert(w.vitals()[0]==34 and w.vitals()[1]<55. and w.vitals()[2]<25.)
	await snap("02-day-partial")
	assert(w.world_clock.set_time_of_day(70.))
	await frames(.3)
	await snap("03-night-partial")
	assert(host.set_display_mode("WINDOWED"))
	await frames(.1)
	check_hit()
	await snap("04-windowed")
	assert(host.set_display_mode("FULLSCREEN"))
	await frames(.1)
	check_hit()
	print("PASS F6 VITALS: same actual resource values, targets, full/windowed, ",hz," ",root.size)
	host.queue_free();await process_frame
	quit()
