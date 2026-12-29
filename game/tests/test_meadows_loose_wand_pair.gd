extends SceneTree
const Scene=preload("res://scenes/meadows/interface_demo.tscn")
const Geometry=preload("res://scripts/meadows/meadow_lake_geometry.gd")
const Lake=preload("res://scripts/meadows/meadow_duplication_lake.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Pair=preload("res://scripts/skeleton/wand_pair_2d.gd")
var w:Node
var left_pressed:=false
func _initialize()->void:call_deferred("_test")
func frames(n:int)->void:
	for i in n:await physics_frame
	await process_frame
func point(body:Node,p:Vector2)->void:
	body.position=p
	body.location_id=w._entity_location(p)
	body.motion.reset_on_surface(p,0.0)
	body.velocity=Vector2.ZERO
	body._sync_projection()
func screen(p:Vector2)->Vector2:return root.get_canvas_transform()*p
func key(code:Key)->void:
	var e:=InputEventKey.new()
	e.keycode=code
	e.pressed=true
	root.push_input(e,true)
	e.pressed=false
	root.push_input(e,true)
func mouse(p:Vector2,button:MouseButton,down:bool)->void:
	if button==MOUSE_BUTTON_LEFT:left_pressed=down
	var e:=InputEventMouseButton.new()
	e.position=p
	e.button_index=button
	e.pressed=down
	root.push_input(e,true)
func motion(p:Vector2)->void:
	var e:=InputEventMouseMotion.new()
	e.position=p
	e.button_mask=MOUSE_BUTTON_MASK_LEFT if left_pressed else 0
	root.push_input(e,true)
func _test()->void:
	root.size=Vector2i(1024,640) if "--qa-compact" in OS.get_cmdline_user_args() else Vector2i(1280,800)
	w=Scene.instantiate()
	root.add_child(w)
	current_scene=w
	await frames(8)
	var lake:Lake=w.duplication_lake
	point(w.actor,Geometry.MEADOW_GATE-Vector2(45,0))
	key(KEY_E)
	await frames(8)
	assert(lake.inside() and w.actor.location_id==Geometry.ID)
	var contact:=Geometry.deep_contact(Geometry.ART.position.x+645)
	point(w.actor,contact+Vector2(0,68))
	await frames(4)
	w.access.set_wand_mode("PLAYFUL")
	assert(w.hud.activate_tool("wand"))
	mouse(w.hud.tool_center(),MOUSE_BUTTON_LEFT,true)
	motion(screen(contact))
	for i in 45:await process_frame
	mouse(screen(contact),MOUSE_BUTTON_LEFT,false)
	await frames(4)
	assert(w.wand_pair.duplicate!=null)
	var field=w.wand_pair.duplicate
	var original=w.wand_pair.original
	var rows:Dictionary=w.loose_tools.physical(w)
	assert(rows.has("wand-copy") and not rows.has("wand"))
	var start:Vector2=field.ground_position
	var heading:=Vector2.ZERO
	for axis:Vector2 in [Vector2.DOWN,Vector2.UP,Vector2.LEFT,Vector2.RIGHT]:
		if w.loose_tools._clear(w,"wand-copy",start,start+axis*16.,0.,field.ground_location_id,rows):
			heading=axis
			break
	assert(not heading.is_zero_approx(),str(start))
	assert(w.loose_tools.push(w,"wand-copy",heading*140.,145.))
	await frames(9)
	assert(lake.other_motion.elevation>3. and not lake.other_motion.grounded and field.ground_position.distance_to(start)>5.)
	var airborne:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w)))
	assert(airborne.second_wand.motion.elevation>3. and airborne.loose_tool_velocity.has("wand-copy"))
	var fresh:Node=Scene.instantiate()
	root.add_child(fresh)
	assert(fresh.restore_meadow_profile(airborne))
	assert(fresh.wand_pair.original.carried and not fresh.wand_pair.duplicate.carried)
	assert(is_equal_approx(fresh.duplication_lake.other_motion.elevation,float(airborne.second_wand.motion.elevation)))
	assert(is_equal_approx(fresh.duplication_lake.other_motion.vertical_speed,float(airborne.second_wand.motion.vertical_speed)))
	assert(fresh.loose_tools.velocities.has("wand-copy"))
	var restored_height:float=fresh.duplication_lake.other_motion.elevation
	fresh.duplication_lake._refresh_wands()
	assert(fresh.duplication_lake.other_motion.elevation==restored_height)
	fresh.free()
	w.cam.make_current()
	var forged:Dictionary=airborne.duplicate(true)
	forged.second_wand.motion.anchor[0]+=30.
	fresh=Scene.instantiate()
	root.add_child(fresh)
	assert(not fresh.restore_meadow_profile(forged))
	fresh.free()
	w.cam.make_current()
	# Old profiles have no second-wand trajectory; a genuine grounded
	# checkpoint after landing still migrates exactly as before.
	await frames(40)
	assert(lake.other_motion.grounded)
	var legacy:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w)))
	legacy.erase("second_wand")
	fresh=Scene.instantiate()
	root.add_child(fresh)
	assert(fresh.restore_meadow_profile(legacy) and fresh.duplication_lake.other_motion.grounded)
	fresh.free()
	w.cam.make_current()
	print("DUPLICATE SLIDE ",start," -> ",field.ground_position)
	assert(field.ground_position.distance_to(start)>8. and w.wand_pair.original==original and original.carried and not field.carried)
	assert(w.duplication_lake.other_art.position.distance_to(field.ground_position)<20.)
	# Real exchange then verify identity keys do not follow the HUD slot.
	point(w.actor,field.ground_position+Vector2(20,0))
	key(KEY_E)
	await frames(8)
	assert(w.wand_pair.retained==Pair.DUPLICATE and w.projection==field and field.carried and not original.carried)
	assert(w.loose_tools.physical(w).has("wand") and not w.loose_tools.physical(w).has("wand-copy"))
	assert(not w.loose_tools.velocities.has("wand-copy"))
	# Both unique wands can now be loose and airborne together; identity,
	# not the currently retained slot, owns each separate vertical state.
	var goal:=Vector2.INF
	for axis:Vector2 in [Vector2.DOWN,Vector2.UP,Vector2.RIGHT,Vector2.LEFT]:
		var candidate:Vector2=w.actor.position+axis*58.
		if w._tool_floor_clear("wand",candidate,0.):
			goal=candidate
			break
	assert(goal.is_finite())
	mouse(w.hud.tool_center(),MOUSE_BUTTON_LEFT,true)
	motion(screen(goal))
	for i in 45:await process_frame
	mouse(screen(goal),MOUSE_BUTTON_LEFT,false)
	await frames(40)
	assert(not w.projection.carried and not original.carried)
	assert(w.loose_tools.push(w,"wand",Vector2(70,0),120.))
	assert(w.loose_tools.push(w,"wand-copy",Vector2(-80,0),150.))
	await frames(9)
	assert(w._wand_drop_motion.elevation>1. and lake.other_motion.elevation>1.)
	assert(not is_equal_approx(w._wand_drop_motion.elevation,lake.other_motion.elevation))
	var both:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w)))
	fresh=Scene.instantiate()
	root.add_child(fresh)
	assert(fresh.restore_meadow_profile(both))
	assert(not fresh.wand_pair.original.carried and not fresh.wand_pair.duplicate.carried)
	assert(is_equal_approx(fresh._wand_drop_motion.elevation,float(both.wand_motion.elevation)))
	assert(is_equal_approx(fresh.duplication_lake.other_motion.elevation,float(both.second_wand.motion.elevation)))
	fresh.free()
	w.cam.make_current()
	# The retained duplicate has already been checked when floor tools
	# mount. The original wand is reconstructed later from the pair;
	# it must not be allowed to overlap that reserved physical anchor.
	assert(both.duplication_lake.pair.retained==Pair.DUPLICATE)
	var overlap:Dictionary=both.duplicate(true)
	overlap.duplication_lake.base.position=both.wand.position.duplicate()
	overlap.duplication_lake.base.location_id=both.wand.location_id
	for i in 2:overlap.second_wand.motion.anchor[i]=both.wand.position[i]
	fresh=Scene.instantiate()
	root.add_child(fresh)
	assert(not fresh.restore_meadow_profile(overlap),"Both physical identities need distinct supported anchors.")
	fresh.free()
	w.cam.make_current()
	print("PASS F6 LOOSE WAND PAIR: physical duplicated wand flies, profile and legacy migration, unique ownership through exchange")
	quit()
