extends SceneTree
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
var w:Node
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func place(b:Node,p:Vector2):
	b.position=p
	b.motion.reset_on_surface(p,0)
	b.velocity=Vector2.ZERO
	b.direction=Vector2.ZERO
	b._sync_projection()
func capture(name:String):
	var dir:=OS.get_environment("SPECTRAL_STATUS_PROOF")
	if dir.is_empty():return
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(dir.path_join(name+".png"))==OK)
func _test():
	var hz:=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	w=Entry.instantiate()
	root.add_child(w)
	await frames(9)
	var actor=w.actor
	var fox=w._fox
	var stamp=w.utility_artifacts.reality_stamp
	fox.set_parameter("behavior_mode","IDLE")
	w.set_test_input(Vector2.ZERO)
	place(actor,Vector2(580,450))
	place(fox,Vector2(685,458))
	w.world_clock.set_time_of_day(720)
	await frames(6)
	# Real unique token travels into the physical stamp and applies to both
	# targets, no change to their painted material.
	assert(actor.record.set_component("ABILITY_BANK",{"instances":{"TEST_STATUS":{"ability_id":"STOMP","enabled":true,"protected":false}}}))
	assert(w.hud.activate_tool("stamp") and stamp.load_template("TEST_STATUS"))
	var point:Vector2=w._hack_pick_rect(actor).get_center()
	w._aim_pointer=point
	assert(stamp.start_self_hold(point) and stamp.step_self_hold(stamp.SELF_HOLD+.1))
	assert(stamp.apply(fox))
	await frames(5)
	var sa:Node=actor.get_meta(&"temporary_status_visual")
	var sf:Node=fox.get_meta(&"temporary_status_visual")
	assert(sa.states==["STOMP"] and sf.states==["STOMP"])
	assert(sa.badge_tint("STOMP")!=sa.badge_tint("REGEN") and sa.badge_tint("FLY")!=sa.badge_tint("SLOW_FALL"))
	assert(sa.contour.material.get_shader_parameter("spectral_mode"))
	assert(sf.contour.material.get_shader_parameter("spectral_mode"))
	var art:Sprite2D=w._visual_for_target(actor.entity_id)
	assert(sa.contour.get_parent()==art and art.material.shader.resource_path.ends_with("canonical_palette.gdshader"))
	await capture("01-stamp")
	# Consume actual carried healing + regeneration drink through the normal
	# gameplay selected-item action, not an invented potion flag.
	actor.record.set_parameter("health",50)
	var slot:int=w.backpack.items.find("HEALTH_POTION")
	assert(slot>=0)
	w.hud.slot_selected=slot
	assert(w._apply_active(Vector2.ZERO,true))
	await frames(3)
	assert(actor.alchemy_regen_remaining>0.0 and actor.get_parameter("health")>=75)
	assert(actor.get_meta(&"temporary_status_visual")==sa and sa.states==["STOMP","REGEN"])
	assert(fox.get_meta(&"temporary_status_visual")==sf)
	await capture("02-multiple-effects")
	var data:=Profile.make(w)
	var fresh:=Entry.instantiate()
	root.add_child(fresh)
	assert(fresh.restore_meadow_profile(data))
	fresh.utility_artifacts.reality_stamp.present_statuses()
	assert(fresh.actor.get_meta(&"temporary_status_visual").states==["STOMP","REGEN"])
	fresh.queue_free()
	await process_frame
	stamp.tick(91.0)
	assert(not fox.has_meta(&"temporary_status_visual"))
	assert(sa.states==["REGEN"] and sa.is_visible_in_tree() and sa.contour.is_visible_in_tree())
	await capture("03-potion-only")
	actor.alchemy_regen_remaining=0
	stamp.present_statuses()
	assert(not actor.has_meta(&"temporary_status_visual"))
	assert(not sa.contour.visible)
	print("MEADOWS SPECTRAL STATUS OK: white unmodified silhouette + real property/potion badges, multi-effect independently expires, save restores ",root.size," @",hz)
	w.queue_free()
	await process_frame
	quit(0)
