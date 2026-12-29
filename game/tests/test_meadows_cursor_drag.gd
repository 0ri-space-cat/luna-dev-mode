extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
const Prefs=preload("res://scripts/meadows/meadow_display_preferences.gd")
const Sockets=preload("res://scripts/meadows/meadow_ability_sockets.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Lake=preload("res://scripts/meadows/meadow_lake_geometry.gd")
var cfg: String="user://cursor_drag_%d.cfg"%OS.get_process_id()
var save_path: String="user://cursor_drag_%d.json"%OS.get_process_id()
var s:Node
var w:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func seconds(t:float):await frames(roundi(hz*t))
func button(at:Vector2,down:bool):
	var e:=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.position=at
	e.pressed=down
	root.push_input(e,true)
func motion(at:Vector2):
	var m:=InputEventMouseMotion.new()
	m.position=at
	m.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(m,true)
func click(at:Vector2):
	button(at,true)
	button(at,false)
func press(k:Key):
	for down:bool in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=k
		e.physical_keycode=k
		e.pressed=down
		root.push_input(e,true)
func switch(field:String):
	var toggle:Control=w.editor.controls[field]
	click(s.frame.position+toggle.get_global_rect().get_center())
	await frames(2)
	for b in w.editor.get_children():
		if b is Button and b.tooltip_text=="Сохранить":
			click(s.frame.position+b.get_global_rect().get_center())
			await frames(2)
			return
	assert(false,"Save control not found")
func place(body:Node,p:Vector2):
	body.position=p
	body.motion.reset_on_surface(p,0.0)
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body.direction=Vector2.ZERO
	body._sync_projection()
func foot()->Vector2:
	return s.frame.position+w.luna_screen()*s.frame.size/Vector2(s.game_viewport.size)
func grab()->Vector2:
	var art:Sprite2D=w.moon._sprite
	var rect:Rect2=Sockets.visible_bounds(art)
	var center:=art.get_global_transform_with_canvas()*rect.get_center()
	return s.frame.position+center*s.frame.size/Vector2(s.game_viewport.size)
func pick_near_feet()->Vector2:
	for dy:float in [8.0,12.0,16.0,20.0,24.0,28.0]:
		var p:=foot()-Vector2(0,dy)
		if s.cursor_drag._hit(p):return p
	return Vector2.INF
func lift(target_foot:Vector2):
	var from:=grab()
	var offset:=foot()-from
	button(from,true)
	assert(s.cursor_drag.pending)
	for i in range(1,13):
		motion(from.lerp(target_foot-offset,i/12.0))
		await frames(1)
	assert(s.cursor_drag.active and s.outside and w.actor.stowed)
	return target_foot-offset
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
	var moon=w.moon
	var ids=w.entities.list_ids()
	w._fox.set_parameter("behavior_mode","IDLE")
	w.cam.position_smoothing_enabled=false
	place(a,Vector2(500,450))
	await frames(4)
	assert(w.window_limit and w.game_frame_solid and not w.utility_artifacts.camera_locked)
	var initial:Vector2=a.position
	# A locked cursor cannot lift a real avatar, even if directed beyond
	# the window. The original click may open the usual cursor editor.
	var p:=grab()
	button(p,true)
	motion(Vector2(70,p.y))
	button(Vector2(70,p.y),false)
	await frames(3)
	assert(not s.outside and not s.cursor_drag.active and not a.stowed)
	if not w._target.is_empty():press(KEY_ESCAPE)
	# Actual legal hack through the existing editor.
	_aim_action(foot(),KEY_H)
	await frames(3)
	assert(w._target=="PLAYER_CURSOR")
	await switch("WINDOW_LIMIT")
	assert(s.desktop_unlocked() and w.game_frame_solid)
	# A short tap on her lower visible silhouette still edits the same
	# cursor; the new gesture has no extra secret checkbox.
	p=pick_near_feet()
	assert(p.is_finite())
	button(p,true)
	assert(s.cursor_drag.pending)
	button(p,false)
	await frames(3)
	assert(w._target.is_empty() and not s.outside)
	_aim_action(p,KEY_H)
	assert(w._target=="PLAYER_CURSOR" and not s.outside)
	press(KEY_ESCAPE)
	await frames(3)
	assert(w._target.is_empty())
	# Deliberate lift inside the viewport is the same entity and visual,
	# but releasing inside is a cancelled meta gesture, not a free TP.
	initial=a.position # Ordinary earlier clicks may have moved Luna a few pixels at 30 FPS.
	var scale_before:Vector2=moon.get_global_transform_with_canvas().get_scale()
	var logical_size:float=moon.body_visual_size
	var mid:=foot()+Vector2(60,0)
	var end:Vector2=await lift(mid)
	assert(not w._profile_quiet() and not w.save_meadow_profile())
	var held_time:float=w.world_clock.snapshot().day_minute
	await seconds(.22)
	assert(w.world_clock.snapshot().day_minute>held_time and s.cursor_drag.active and not s.in_meta_test_space)
	assert(moon.get_parent()==s._outside_layer and a==w.actor and a.entity_id==w.ENTITY_ID)
	button(end,false)
	await frames(3)
	assert(not s.outside and not a.stowed and a.position.distance_to(initial)<2.0,str([s.outside,a.stowed,a.position,initial,s._outside_anchor]))
	# Crossing the actual virtual frame doesn't require GAME_FRAME OFF
	# or CAMERA LOCKED. ESC while held cancels the same physical lift.
	var outside_at:=Vector2(s.game_rect().position.x-65,s.game_rect().get_center().y+50)
	end=await lift(outside_at)
	assert(not s.game_rect().has_point(s._outside_pos) and w.game_frame_solid and not w.utility_artifacts.camera_locked)
	assert(moon.get_global_transform_with_canvas().get_scale().is_equal_approx(scale_before))
	press(KEY_ESCAPE)
	assert(not s.cursor_drag.active and not s.outside and not a.stowed)
	button(end,false)
	await frames(3)
	# Releasing the genuine grab outside commits physical desktop play.
	end=await lift(outside_at)
	button(end,false)
	await frames(3)
	assert(s.outside and not s.cursor_drag.active and a.stowed and w.actor==a)
	assert(w.entities.list_ids()==ids and moon.body_visual_size==logical_size)
	assert(moon.get_global_transform_with_canvas().get_scale().is_equal_approx(scale_before))
	assert(not s.in_meta_test_space and s._tear_fall<0.0)
	assert(w.save_meadow_profile())
	press(KEY_HOME)
	await frames(3)
	assert(not s.outside and not a.stowed and a==w.actor and a.position.distance_to(initial)<2.0)
	# Losing the application pointer/real focus or resizing the native
	# window cannot leave a half-lifted body or commit a meta exit.
	end=await lift(outside_at)
	s._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert(not s.outside and not a.stowed and not s.cursor_drag.active)
	button(end,false)
	await frames(3)
	end=await lift(outside_at)
	var root_before:Vector2i=root.size
	root.size=root_before-Vector2i(70,45)
	await frames(5)
	assert(not s.outside and not a.stowed and not s.cursor_drag.active)
	button(end,false)
	root.size=root_before
	await frames(5)
	outside_at=Vector2(s.game_rect().position.x-65,s.game_rect().get_center().y+50)
	# A pointer losing its rights before release cannot commit a lift.
	end=await lift(outside_at)
	w.window_limit=true
	button(end,false)
	await frames(3)
	assert(not s.outside and not s.cursor_drag.active and not a.stowed)
	w.window_limit=false
	s.refresh_cursor_limit()
	# Cursor works from an ordinary second screen, too.
	place(a,Lake.MEADOW_GATE)
	await frames(3)
	press(KEY_E)
	await frames(8)
	assert(w.duplication_lake.inside())
	assert(a.set_parameter("size",1.3))
	await frames(4)
	var lake_pos:Vector2=a.position
	var lake_scale:Vector2=moon.get_global_transform_with_canvas().get_scale()
	outside_at=Vector2(s.game_rect().position.x-65,s.game_rect().get_center().y+50)
	end=await lift(outside_at)
	button(end,false)
	await frames(3)
	assert(s.outside and s._outside_location==Lake.ID)
	assert(moon.get_global_transform_with_canvas().get_scale().is_equal_approx(lake_scale))
	var saved:Dictionary=Profile.make(w)
	var row:Dictionary=saved.world.entities.filter(func(r):return r.id==a.entity_id)[0]
	assert(row.location_id==Lake.ID and not row.stowed)
	assert(w.save_meadow_profile())
	var loaded:=Entry.instantiate()
	root.add_child(loaded)
	assert(loaded.restore_meadow_profile(saved))
	assert(loaded.actor.location_id==Lake.ID and loaded.actor.position.distance_to(lake_pos)<2.0)
	loaded.queue_free()
	await process_frame
	w.cam.make_current()
	press(KEY_HOME)
	await frames(3)
	assert(not s.outside and a.location_id==Lake.ID and a.position.distance_to(lake_pos)<2.0)
	# Simulate a future authored screen where following-camera bounds
	# naturally put the viewport edge alongside a safe walkable patch.
	# No artificial lock is involved in the actual frame hack or step.
	place(a,Lake.CAVE_GATE)
	await frames(3)
	press(KEY_E)
	await frames(8)
	assert(not w.duplication_lake.inside() and not w.utility_artifacts.camera_locked)
	place(a,Vector2(1000,430))
	w.cam.limit_right=1060
	w.cam.reset_smoothing()
	w.cam.force_update_scroll()
	await frames(5)
	var local_foot:Vector2=w.luna_screen()
	var edge:=Vector2(s.game_viewport.size.x-5,local_foot.y)
	assert(local_foot.distance_to(edge)<=120.0,str(local_foot))
	_aim_action(s.frame.position+edge,KEY_H)
	await frames(3)
	assert(w._target=="GAME_FRAME" and not w.utility_artifacts.camera_locked)
	await switch("GAME_FRAME")
	assert(not w.game_frame_solid)
	# The common discontinuous-travel hook (portal, TP, door or body
	# switch) must not confuse a world relocation with a walking exit.
	place(a,Vector2(1075,430))
	w.reset_player_travel_trace()
	await frames(4)
	assert(not s.outside and not a.stowed)
	place(a,Vector2(1000,430))
	w.reset_player_travel_trace()
	await frames(4)
	w.set_test_input(Vector2.RIGHT,true)
	for i in range(roundi(hz*2.0)):
		await physics_frame
		if s.outside:break
	w.set_test_input(Vector2.ZERO)
	await frames(3)
	assert(s.outside and a.stowed and not w.utility_artifacts.camera_locked)
	press(KEY_HOME)
	await frames(3)
	assert(not s.outside and a==w.actor and not a.stowed)
	print("CURSOR DRAG OK: actual input, ordinary tap, cancel, same avatar and scale, two locations, profile, natural frame, ",hz," FPS ",root.size)
	s.queue_free()
	await process_frame
	quit(0)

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
