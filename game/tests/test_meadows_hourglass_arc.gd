extends SceneTree
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
const Clock=preload("res://scripts/runtime2d/world_clock_2d.gd")
var w:Node

func _initialize() -> void: call_deferred("_test")
func _frames(n:int) -> void:
	for i in n: await physics_frame
	await process_frame
func _button_point(p:Vector2,down:bool) -> void:
	var e:=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=down
	e.position=p
	root.push_input(e,true)
func _button(rate:float,down:bool) -> void:_button_point(w.hud.hourglass_arc_point(rate),down)
func _move_point(p:Vector2) -> void:
	var e:=InputEventMouseMotion.new()
	e.position=p
	e.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(e,true)
func _move(rate:float) -> void:
	_move_point(w.hud.hourglass_arc_point(rate))
	assert(is_equal_approx(w.world_clock.scale(),rate))
func _special(side:int) -> void:
	var endpoint:=.1 if side<0 else 8.0
	_button(endpoint,true)
	_move_point(w.hud.hourglass_secret_point(side))
	_button_point(w.hud.hourglass_secret_point(side),false)
	assert(w.hud.hourglass_secret_side()==side)
func _capture(name:String) -> void:
	var directory:=OS.get_environment("MEADOWS_HOURGLASS_ARC_CAPTURE")
	if directory.is_empty():return
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(directory.path_join(name+".png"))==OK)
func _test() -> void:
	var hz:=30 if OS.get_environment("LUNA_TIME_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_TIME_VIEWPORT")=="1024" else Vector2i(1280,800)
	w=Entry.instantiate()
	w.qa_turtle_enabled=true
	w.profile_path="user://hourglass_arc_%d.json"%OS.get_process_id()
	root.add_child(w)
	current_scene=w
	await _frames(5)
	assert(w.world_clock.affects_luna)
	assert(w.hud.activate_tool("hourglass"))
	assert(w.hud.hit(w.hud.tool_center())=="WAND_SLOT")
	assert(w.hud.hit(w.hud.hourglass_arc_point(1.0))=="HOURGLASS_ARC")
	# A lost release over the secret extension must not activate it.
	_button(.1,true)
	var hover := InputEventMouseMotion.new()
	hover.position = w.hud.hourglass_secret_point(-1)
	root.push_input(hover,true)
	assert(not w.utility_artifacts.hourglass_dragging and w.world_clock.scale()==.1)
	_button(8.,true)
	var canceled := InputEventMouseButton.new()
	canceled.button_index=MOUSE_BUTTON_LEFT
	canceled.position=w.hud.hourglass_secret_point(1)
	canceled.canceled=true
	root.push_input(canceled,true)
	assert(not w.utility_artifacts.hourglass_dragging and not w.world_clock.superposition_active())
	_button(1.0,true)
	assert(w.utility_artifacts.hourglass_dragging)
	_move(.5)
	_move(.13)
	_move(.1)
	_button(.1,false)
	assert(w.world_clock.scale()==.1 and w.hud.hourglass_secret_side()==0)
	# Endpoints never trigger the secret by a click or unarmed cursor jump.
	_button(8.0,true)
	_button(8.0,false)
	assert(w.world_clock.scale()==8.0 and not w.world_clock.superposition_active())
	_button(1.0,true)
	_move_point(w.hud.hourglass_secret_point(1))
	_button_point(w.hud.hourglass_secret_point(1),false)
	assert(not w.world_clock.superposition_active())
	_special(-1)
	assert(w.world_clock.scale()==0.0 and not w.utility_artifacts.hourglass_dragging and not w.utility_artifacts.has_window())
	await _frames(3)
	var before:Vector2=w.actor.position
	var fox:Vector2=w._fox.position
	var water:float=w._water_seconds
	w.set_test_input(Vector2.RIGHT)
	await _frames(roundi(hz*.2))
	assert(w.actor.position==before and w._fox.position==fox and w._water_seconds==water)
	w.set_test_input(Vector2.ZERO)
	w.world_clock.affects_luna=false
	await _frames(3)
	before=w.actor.position
	w.set_test_input(Vector2.RIGHT)
	await _frames(roundi(hz*.2))
	assert(w.actor.position.distance_to(before)>5.0 and not w.superposition.escaping())
	w.set_test_input(Vector2.ZERO)
	w.world_clock.affects_luna=false
	await _capture("01-stop")
	_button_point(w.hud.hourglass_secret_point(-1),true)
	_move(1.0)
	_move(3.14)
	_move(8.0)
	_button(8.0,false)
	assert(not w.utility_artifacts.hourglass_dragging and w.world_clock.scale()==8.0 and not w.world_clock.superposition_active())
	_special(1)
	assert(w.world_clock.superposition_active())
	var clock_test:=Clock.new()
	assert(clock_test.restore(w.world_clock.snapshot()) and clock_test.superposition_active())
	assert(clock_test.set_pace_scale(8.0) and not clock_test.superposition_active())
	# The same idle animation is 3x in real time, with natural blink hold.
	w.set_test_input(Vector2.ZERO)
	w.actor.velocity=Vector2.ZERO
	w.actor._impulse_velocity=Vector2.ZERO
	w._prev=w.actor.position
	w.moon.show_pose(Vector2.ZERO,0.0,false,w.actor.motion.elevation,Vector2.DOWN)
	await _frames(5)
	w.moon.idle_time=1.65
	var idle_before:float=w.moon.idle_time
	var blink_frames:=0
	for i in roundi(hz*.20):
		await physics_frame
		if w.moon._sprite.texture==w.moon.SOUTH_BLINK:blink_frames+=1
	assert(absf(w.moon.idle_time-idle_before-.6)<.11)
	assert(blink_frames>=roundi(hz*.06) and blink_frames<=ceili(hz*.14))
	# Also when the unmodified hourglass affects Luna, retain moderate idle pace.
	w.world_clock.affects_luna=true
	idle_before=w.moon.idle_time
	await _frames(roundi(hz*.20))
	assert(absf(w.moon.idle_time-idle_before-.6)<.11 and not w.superposition.escaping())
	w.world_clock.affects_luna=false
	# Same location and true clock phase: not cosmetic time or copied entities.
	w.world_clock.set_time_of_day(720)
	var lamp=w.utility_artifacts.reality_stamp
	var saw_on:=false
	var saw_off:=false
	var saw_echo:=false
	var count:int=w.entities.list_ids().size()
	var largest_jump:=0.0
	var last_fox:Vector2=w._fox.position
	var fox_locations:Dictionary={}
	var fox_facing:Dictionary={}
	var turtle_facing:Dictionary={}
	for i in 18:
		await _frames(roundi(hz*.29))
		saw_on=saw_on or lamp._lamp_light.enabled
		saw_off=saw_off or not lamp._lamp_light.enabled
		largest_jump=maxf(largest_jump,last_fox.distance_to(w._fox.position))
		last_fox=w._fox.position
		fox_locations[Vector2i(last_fox)]=true
		if w._fox.has_meta(&"temporal_facing"):
			var direction:Vector2=w._fox.get_meta(&"temporal_facing")
			assert(w._fox_cel.flip_h==(direction.x<0.0))
			fox_facing[direction.x<0.0]=true
		if w._turtle.has_meta(&"temporal_facing"):
			var direction:Vector2=w._turtle.get_meta(&"temporal_facing")
			assert(w._turtle_cel.flip_h==(direction.x<0.0))
			turtle_facing[direction.x<0.0]=true
		for group in w.superposition.echoes.values():
			for ghost in group:
				if ghost.visible:saw_echo=true
		if i==2:await _capture("02-superposition")
	assert(saw_on and saw_off and saw_echo and w.entities.list_ids().size()==count and largest_jump>90.0 and fox_locations.size()>5 and fox_facing.size()==2 and turtle_facing.size()==2)
	before=w.actor.position
	w.set_test_input(Vector2.RIGHT)
	await _frames(roundi(hz*.2))
	assert(not w.superposition.escaping() and w.actor.position.distance_to(before)>4.0)
	w.set_test_input(Vector2.ZERO)
	_button_point(w.hud.hourglass_secret_point(1),true)
	_move(1.0)
	var escape:=InputEventKey.new()
	escape.keycode=KEY_ESCAPE
	escape.pressed=true
	root.push_input(escape,true)
	assert(not w.utility_artifacts.hourglass_dragging and not w.world_clock.superposition_active())
	await _frames(3)
	assert(w.superposition.echoes.is_empty())
	# Leave maximum speed on the visible track harmless; only hidden state
	# with the explicit AFFECTS_LUNA hack ejects the current hero to the Void.
	_special(1)
	w.world_clock.affects_luna=true
	var hero=w.actor
	var origin:Vector2=hero.position
	var id:String=hero.entity_id
	w.set_test_input(Vector2.RIGHT)
	await _frames(2)
	assert(w.superposition.escaping() and not hero.visible)
	var launch:Vector2=w.superposition.escape_sprite.position
	await _frames(roundi(hz*.20))
	assert(w.superposition.escape_sprite.position.x>launch.x+100.0)
	await _capture("03-ejection")
	w.set_test_input(Vector2.ZERO)
	await _frames(roundi(hz*.68))
	assert(w.white_void.active and not w.superposition.escaping() and w.actor==hero and w.actor.entity_id==id and hero.location_id=="META_WHITE_VOID" and hero.visible)
	var landing:Vector2=w.white_void.landing
	assert(w.white_void.FLOOR.has_point(landing) and w.world_clock.scale()==1.0 and not w.world_clock.superposition_active())
	await _capture("04-white-void")
	var void_start:Vector2=hero.position
	w.set_test_input(Vector2.RIGHT)
	await _frames(roundi(hz*.25))
	assert(hero.position.distance_to(void_start)>8.0 and w.actor==hero)
	w.set_test_input(Vector2.ZERO)
	var home:=InputEventKey.new()
	home.keycode=KEY_HOME
	home.pressed=true
	root.push_input(home,true)
	assert(not w.white_void.active and hero.position.distance_to(origin)<2.0 and hero.location_id!="META_WHITE_VOID" and w.hud.visible)
	print("MEADOWS HOURGLASS SECRETS OK: deliberate extremes, true STOP, discrete creature jumps + bilateral facing, 3x idle & natural blink, cycling lamp, intact player into real Void and return ",root.size," @",hz)
	w.queue_free()
	await process_frame
	quit(0)
