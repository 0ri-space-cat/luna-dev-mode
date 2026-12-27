extends SceneTree
const Scene=preload("res://scenes/meadows/interface_demo.tscn")
const Geometry=preload("res://scripts/meadows/meadow_lake_geometry.gd")
const Lake=preload("res://scripts/meadows/meadow_duplication_lake.gd")
const Pair=preload("res://scripts/skeleton/wand_pair_2d.gd")
var w:Node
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
	assert(w.loose_tools.push(w,"wand-copy",heading*140.))
	await frames(32)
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
	print("PASS F6 LOOSE WAND PAIR: physical duplicated wand slides and retains unique ownership through exchange")
	quit()
