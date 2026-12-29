extends "res://tests/test_meadows_cursor_drag.gd"

func outer(p:Vector2)->Vector2:
	return s.frame.position+p*s.frame.size/Vector2(s.game_viewport.size)

func mini_grab()->Vector2:
	return w.hud._map_player_icon.get_rect().get_center()

func drag_to(p:Vector2,big:=false,release:=true)->Vector2:
	var h=w.hud
	var grab:Vector2=h._world_map.player_badge_screen().get_center() if big else mini_grab()
	var at:Vector2=h._world_map.player_foot_screen() if big else h.map_screen_point(w.actor.position)
	var dest:=p-(at-grab)
	button(outer(grab),true)
	assert(w.map_drag.pending,"pin wasn't captured")
	motion(outer(dest))
	assert(w.map_drag.dragging and not w.save_meadow_profile())
	if release:button(outer(dest),false)
	return outer(dest)

func atlas_point(world:Vector2)->Vector2:
	var h=w.hud
	var a=h._world_map
	var uv:Vector2=a.MEADOW_AREA.position+((world-h.MAP_FIELD.position)/h.MAP_FIELD.size)*a.MEADOW_AREA.size
	return a.get_global_transform_with_canvas()*a._map_point(uv)

func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	Prefs.write_mode("WINDOWED",cfg)
	s=Session.instantiate()
	s.profile_path=save_path
	s.display_path=cfg
	root.add_child(s)
	current_scene=s
	await frames(12)
	w=s.world
	var a=w.actor
	var h=w.hud
	var fox=w._fox
	fox.set_parameter("ai_enabled",false)
	place(a,Vector2(490,445))
	place(fox,Vector2(800,445))
	await frames(3)
	# Stock cursor: map pin is just another normal map click.
	var initial:Vector2=a.position
	click(outer(mini_grab()))
	assert(h.map_large and not w.map_drag.busy() and a.position==initial)
	press(KEY_M)
	assert(not h.map_large)
	# Unlock through the actual editor, not a test permission flag.
	_aim_action(foot(),KEY_Z)
	await frames(3)
	assert(w._target=="PLAYER_CURSOR")
	await switch("WINDOW_LIMIT")
	assert(not w.window_limit)
	var ids=w.entities.list_ids()
	var bank=w.backpack.items.duplicate()
	var safe:=Vector2(970,430)
	assert(w.utility_artifacts.portals._arrival_safe(a,safe,0.0))
	var clock_before:float=w.world_clock.snapshot().day_minute
	var end:Vector2=await drag_to(h.map_screen_point(safe),false,false)
	assert(a.position.distance_to(initial)<3.0)
	await seconds(.2)
	assert(w.world_clock.snapshot().day_minute>clock_before)
	button(end,false)
	await frames(3)
	assert(not w.map_drag.busy() and not h.map_large and a.position.distance_to(safe)<2.0,str(a.position))
	assert(w.cam.get_screen_center_position().distance_to(w.cam.position)<2.0, "Camera swept across skipped terrain")
	assert(w.entities.list_ids()==ids and w.backpack.items==bank and not s.outside)
	# Invalid and occupied destinations never move the body.
	for p in [h.map_screen_point(fox.position),h.map_rect().position+Vector2(6,6)]:
		await drag_to(p)
		await frames(2)
		assert(a.position.distance_to(safe)<2.0)
	# A short click retains ordinary Atlas opening.
	click(outer(mini_grab()))
	assert(h.map_large and not w.map_drag.busy())
	await frames(2)
	var atlas=h._world_map
	# A zoomed atlas remains a mapping of the actual local ground.
	atlas._zoom_at(atlas._chart().get_center(),2.0)
	var target:=Vector2(370,480)
	assert(w.utility_artifacts.portals._arrival_safe(a,target,0))
	var marker:Vector2=atlas_point(target)
	assert(h.atlas_world_at(marker).distance_to(target)<.01)
	await drag_to(marker,true)
	await frames(3)
	assert(h.map_large and a.position.distance_to(target)<2.0)
	var unknown:Vector2=atlas.get_global_transform_with_canvas()*atlas._map_point(Vector2(.56,.29))
	await drag_to(unknown,true)
	await frames(2)
	assert(a.position.distance_to(target)<2.0)
	# Escape cancels the hold and dismisses the atlas without travel.
	end=await drag_to(atlas_point(safe),true,false)
	press(KEY_ESCAPE)
	button(end,false)
	await frames(2)
	assert(not h.map_large and not w.map_drag.busy() and a.position.distance_to(target)<2.0)
	end=await drag_to(h.map_screen_point(safe),false,false)
	w._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	button(end,false)
	await frames(2)
	assert(not w.map_drag.busy() and a.position.distance_to(target)<2.0)
	end=await drag_to(h.map_screen_point(safe),false,false)
	w.window_limit=true
	button(end,false)
	await frames(2)
	assert(not w.map_drag.busy() and a.position.distance_to(target)<2.0)
	w.window_limit=false
	s.refresh_cursor_limit()
	end=await drag_to(h.map_screen_point(safe),false,false)
	var old_size:=root.size
	root.size=old_size-Vector2i(50,40)
	await frames(5)
	button(end,false)
	assert(not w.map_drag.busy() and a.position.distance_to(target)<2.0)
	root.size=old_size
	await frames(5)
	# Map manipulation does not silently switch a locked camera.
	w.utility_artifacts.camera_locked=true
	await frames(2)
	var camera_before:Vector2=w.cam.position
	await drag_to(h.map_screen_point(safe))
	await frames(3)
	assert(w.utility_artifacts.camera_locked and w.cam.position==camera_before and a.position.distance_to(safe)<2.0)
	w.utility_artifacts.camera_locked=false
	# No false ordinary-atlas pin in the cave; the local mini-map works.
	place(a,Lake.MEADOW_GATE)
	await frames(3)
	press(KEY_E)
	await frames(8)
	assert(w.duplication_lake.inside() and h.map_is_lake())
	var cave_from:Vector2=a.position
	var cave_to:=Lake.ART.position+Vector2(700,650)
	assert(w.utility_artifacts.portals._arrival_safe(a,cave_to,0))
	await drag_to(h.map_screen_point(cave_to))
	await frames(3)
	assert(a.position.distance_to(cave_to)<2.0 and a.location_id==Lake.ID)
	await drag_to(h.map_screen_point(Lake.deep_contact(cave_to.x)))
	await frames(2)
	assert(a.position.distance_to(cave_to)<2.0 and w.entities.list_ids()==ids)
	assert(w.save_meadow_profile())
	var saved:Dictionary=Profile.make(w)
	var fresh=Entry.instantiate()
	root.add_child(fresh)
	assert(fresh.restore_meadow_profile(saved))
	assert(fresh.actor.location_id==Lake.ID and fresh.actor.position.distance_to(cave_to)<2.0)
	fresh.free()
	print("MEADOWS MAP DRAG OK: actual cursor unlock, both maps, zoom, illegal targets, cancellation, lake, persistence")
	quit()

func _aim_action(point:Vector2,code:Key)->void:
	var move:=InputEventMouseMotion.new()
	move.position=point
	root.push_input(move,true)
	for down in [true,false]:
		var key:=InputEventKey.new()
		key.keycode=code
		key.physical_keycode=code
		key.pressed=down
		root.push_input(key,true)
