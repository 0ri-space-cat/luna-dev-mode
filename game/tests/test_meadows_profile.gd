extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
const Profile = preload("res://scripts/meadows/meadow_profile.gd")
const Store = preload("res://scripts/runtime2d/save_store_2d.gd")
var path := "user://meadows_profile_test_%d.json" % OS.get_process_id()

func _initialize() -> void:
	call_deferred("_test")

func _test() -> void:
	var w=Entry.instantiate()
	w.profile_path=path
	root.add_child(w)
	current_scene=w
	await physics_frame
	var u=w.utility_artifacts
	var fox=w._fox
	fox.position=Vector2(670,475)
	fox.motion.reset_on_surface(fox.position,0)
	assert(fox.set_parameter("color",Color("#684a96")))
	assert(fox.set_parameter("size",1.7))
	w.actor.position=Vector2(588,524)
	w.actor.motion.reset_on_surface(w.actor.position,0)
	fox.position=Vector2(806,385)
	fox.motion.reset_on_surface(fox.position,0)
	assert(fox.set_parameter("behavior_mode","IDLE"))
	w.cam.position_smoothing_enabled=false
	w._update_camera()
	w.cam.force_update_scroll()
	await physics_frame
	assert(w.hud.activate_tool("portal-gun"))
	assert(u.portals.place_at_screen(root.get_canvas_transform()*Vector2(532,444),0))
	assert(u.portals.place_at_screen(root.get_canvas_transform()*Vector2(650,447),1))
	assert(w.projection.drop_at(Vector2(620,520),w.LevelID))
	w._ground_wand.position=Vector2(620,515)
	w._ground_wand.show()
	w._wand_drop_motion.reset_on_surface(Vector2(620,520),0)
	w.world_clock.set_time_of_day(1264)
	w.world_clock.set_mode("FAST")
	w.mana=74.0
	w.stamina=67.0
	w.hud.activate_tool("remote")
	w.hud.slot_selected=1
	u.gravity_index=2
	var record=Profile.make(w)
	assert(Profile.valid_envelope(record))
	assert(w.save_meadow_profile())
	var loaded:=Store.new().read_snapshot(path)
	assert(not loaded.is_empty())
	var fresh=Entry.instantiate()
	root.add_child(fresh)
	assert(fresh.restore_meadow_profile(loaded))
	assert(fresh.actor.entity_id==w.actor.entity_id and fresh.actor.position==w.actor.position)
	assert(fresh._fox.entity_id==fox.entity_id and is_equal_approx(fresh._fox.get_parameter("size"),1.7))
	assert(fresh._fox.get_parameter("color")==Color("#684a96"))
	assert(fresh.utility_artifacts.gravity_index==2 and fresh.world_clock.mode=="FAST")
	assert(fresh.world_clock.minute_of_day()==1264)
	assert(fresh.backpack.items==w.backpack.items and fresh.entities.count_live()==w.entities.count_live())
	assert(fresh.hud.slot_selected==1 and fresh.hud.active_tool()=="remote")
	assert(fresh.utility_artifacts.portals.pair_mask()==3 and fresh.utility_artifacts.portals._points==u.portals._points)
	assert(not fresh.projection.carried and fresh._ground_wand.visible and fresh.projection.ground_position==Vector2(620,520))
	assert(fresh._inventory_bodies["DONUT"].stowed)
	assert(fresh.mana==74.0 and fresh.stamina==67.0)
	fresh.queue_free()
	await process_frame
	w.queue_free()
	await process_frame
	for f in [path,path+".bak"]: DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	print("MEADOWS PROFILE basic round trip")
	quit()
