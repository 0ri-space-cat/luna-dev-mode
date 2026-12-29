extends SceneTree
const Scene=preload("res://scenes/meadows/interface_demo.tscn")
const Geometry=preload("res://scripts/meadows/meadow_lake_geometry.gd")
const Lake=preload("res://scripts/meadows/meadow_duplication_lake.gd")
const Pair=preload("res://scripts/skeleton/wand_pair_2d.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
var w:Node
var proof:=OS.get_environment("MEADOWS_GROUND_WAND_CAPTURE")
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
	var e:=InputEventMouseButton.new()
	e.position=p
	e.button_index=button
	e.pressed=down
	root.push_input(e,true)
func motion(p:Vector2)->void:
	var e:=InputEventMouseMotion.new()
	e.position=p
	e.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(e,true)
func _capture(name:String)->void:
	if proof.is_empty():return
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func _test()->void:
	root.size=Vector2i(1024,640) if "--qa-compact" in OS.get_cmdline_user_args() else Vector2i(1280,800)
	w=Scene.instantiate()
	root.add_child(w)
	current_scene=w
	await frames(8)
	var lake:Lake=w.duplication_lake
	assert(w.hud.wand_sampling_art().resource_path.ends_with("/art/wand.webp") and w.hud.wand_sampling_art().get_size()==Vector2(192,192),"the HUD remains exactly the approved packed art")
	assert(w._ground_wand.texture==w.WAND_GROUND_ART and w.WAND_GROUND_ART.resource_path.ends_with("/source/wand-moonstone.webp") and w.WAND_GROUND_ART.get_size()==Vector2(424,512))
	assert(w._ground_wand.texture_filter==CanvasItem.TEXTURE_FILTER_LINEAR and is_equal_approx(w._ground_wand.scale.y*512.0,w.WAND_GROUND_EDGE))
	assert(w.WAND_GROUND_EDGE>=64.0 and w.WAND_GROUND_EDGE<=72.0,"readable floor prop, not full character-sized art")
	point(w.actor,Geometry.MEADOW_GATE-Vector2(45,0))
	key(KEY_E)
	await frames(8)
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
	assert(w.wand_pair.duplicate!=null and lake.other_art.visible and lake.other_contact.visible)
	assert(lake.other_art.texture==w._ground_wand.texture and lake.other_art.scale==w._ground_wand.scale and lake.other_art.texture_filter==w._ground_wand.texture_filter)
	var dupe:Vector2=w.wand_pair.duplicate.ground_position
	var drop:Vector2=w.actor.position+Vector2(-78.0 if dupe.x>=w.actor.position.x else 78.0,12.0)
	assert(w.actor._is_dry(drop,0.0) and w._tool_floor_clear("wand",drop,0.0))
	mouse(w.hud.tool_center(),MOUSE_BUTTON_LEFT,true)
	motion(screen(drop))
	for i in 45:await process_frame
	assert(is_equal_approx(w.hud.drag_world_edge,w.WAND_GROUND_EDGE*root.get_canvas_transform().y.length()),"world drag preview matches the floor, no resizing pop")
	mouse(screen(drop),MOUSE_BUTTON_LEFT,false)
	await frames(55)
	assert(not w.projection.carried and w._ground_wand.visible and lake.other_art.visible and w._wand_drop_motion.grounded)
	assert(w.projection.ground_position.distance_to(drop)<1.1 and w.wand_pair.duplicate.ground_position==dupe)
	# The heavier ends must first make contact and finish tipping on their supports.
	for i in 180:
		if not w._wand_pose.active and not lake.other_pose.active:break
		await physics_frame
	assert(w._ground_wand.scale==lake.other_art.scale and w._ground_wand.rotation==lake.other_art.rotation and w._wand_contact.scale==lake.other_contact.scale)
	print("PHYSICAL WAND ART: master=",w.WAND_GROUND_ART.get_size()," world edge=",w.WAND_GROUND_EDGE," screen edge=",w.WAND_GROUND_EDGE*root.get_canvas_transform().y.length())
	await _capture("lake-both-wands-floor")
	# Enlarging the sprite and its grab surface must never enlarge the field
	# or the physical reach. Return to the ordinary slot with a real drag.
	var radius:float=w.projection.radius
	var ground:Vector2=w.projection.ground_position
	point(w.actor,ground+Vector2(0,130))
	await frames(4)
	assert(not w._ground_tool_reachable(ground,0.0) and w.projection.radius==radius)
	var grab:Vector2=w._ground_wand.get_global_transform_with_canvas().origin
	mouse(grab,MOUSE_BUTTON_LEFT,true)
	motion(w.hud.tool_center())
	mouse(w.hud.tool_center(),MOUSE_BUTTON_LEFT,false)
	assert(not w.projection.carried,"a bigger icon cannot bypass physical pickup range")
	point(w.actor,ground+Vector2(45,0))
	await frames(5)
	grab=w._ground_wand.get_global_transform_with_canvas().origin
	mouse(grab,MOUSE_BUTTON_LEFT,true)
	motion(w.hud.tool_center())
	mouse(w.hud.tool_center(),MOUSE_BUTTON_LEFT,false)
	assert(w.projection.carried and not w._ground_wand.visible)
	# Keep hack reach anchored at the physical center, not the sprite edge.
	point(w.actor,dupe+Vector2(245,0))
	await frames(6)
	assert(lake.other_at(lake.other_art.get_global_transform_with_canvas().origin).is_empty())
	point(w.actor,dupe+Vector2(50,0))
	await frames(6)
	var target:Vector2=lake.other_art.get_global_transform_with_canvas().origin
	assert(lake.other_at(target)==Pair.DUPLICATE)
	_hold_at(target,true)
	await frames(195)
	_hold_at(target,false)
	assert(lake.modes[Pair.DUPLICATE]=="DEVELOPER" and w.access.wand_mode=="PLAYFUL")
	key(KEY_E)
	await frames(4)
	assert(w.wand_pair.retained==Pair.DUPLICATE and w.access.wand_mode=="DEVELOPER" and lake.other_art.texture==w._ground_wand.texture)
	var data:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w)))
	var fresh:Node=Scene.instantiate()
	root.add_child(fresh)
	assert(fresh.restore_meadow_profile(data) and fresh.duplication_lake.other_art.texture==w.WAND_GROUND_ART and fresh.duplication_lake.other_art.scale==w._ground_wand.scale,"copy and original share the same master after exchanging and restoring")
	fresh.free()
	print("MEADOWS GROUND WAND ART OK: approved unchanged HUD and master, both floor sprites, matching drag, actual pickup/hack/reach and save")
	quit()

func _hold_at(point:Vector2,down:bool)->void:
	var move:=InputEventMouseMotion.new()
	move.position=point
	root.push_input(move,true)
	var event:=InputEventKey.new()
	event.keycode=KEY_Z
	event.physical_keycode=KEY_Z
	event.pressed=down
	root.push_input(event,true)
