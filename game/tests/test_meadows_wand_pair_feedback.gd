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
var _test_left:=false
func mouse(p:Vector2,button:MouseButton,down:bool)->void:
	if button==MOUSE_BUTTON_LEFT:_test_left=down
	var e:=InputEventMouseButton.new()
	e.position=p
	e.button_index=button
	e.pressed=down
	root.push_input(e,true)
func motion(p:Vector2)->void:
	var e:=InputEventMouseMotion.new()
	e.position=p
	e.button_mask=MOUSE_BUTTON_MASK_LEFT if _test_left else 0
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
	var fx:Node=lake.wand_contact_fx
	var p:Vector2=screen(w.wand_pair.duplicate.ground_position-Vector2(0,5))
	assert(not fx.visible and lake.other_at(p)==Pair.DUPLICATE)
	_hold_at(p,true)
	await frames(52)
	assert(fx.charging and fx.visible and fx.strength>0.0 and lake.modes[Pair.DUPLICATE]=="PLAYFUL")
	_hold_at(p,false)
	assert(not fx.charging and not fx.visible and lake.modes[Pair.DUPLICATE]=="PLAYFUL")
	_hold_at(p,true)
	await frames(12)
	motion(p+Vector2(50,0))
	await frames(2)
	assert(not fx.charging and lake.other_hold<0.0 and lake.modes[Pair.DUPLICATE]=="PLAYFUL")
	_hold_at(p+Vector2(50,0),false)
	_hold_at(p,true)
	await frames(12)
	# Invalidate the held physical source without moving the screen pointer.
	w.access.set_wand_mode("ORDINARY")
	await frames(2)
	assert(not fx.charging and lake.modes[Pair.DUPLICATE]=="PLAYFUL")
	_hold_at(p,false)
	w.access.set_wand_mode("PLAYFUL")
	_hold_at(p,true)
	await frames(195)
	assert(lake.modes[Pair.DUPLICATE]=="DEVELOPER" and w.access.wand_mode=="PLAYFUL" and fx.burst_remaining>0.0 and not fx.charging)
	var capture:=OS.get_environment("MEADOWS_WAND_CONTACT_CAPTURE")
	if not capture.is_empty():
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(capture)==OK)
	_hold_at(p,false)
	assert(fx.visible,"release doesn't erase actual successful one-shot")
	await frames(45)
	assert(not fx.visible and fx.burst_remaining<=0.0)
	_hold_at(p,true)
	await frames(15)
	assert(not fx.visible and lake.other_hold<0.0,"already upgraded destination is not another escalation")
	_hold_at(p,false)
	point(w.actor,w.wand_pair.duplicate.ground_position+Vector2(20,0))
	key(KEY_E)
	await frames(4)
	assert(w.wand_pair.retained==Pair.DUPLICATE and w.access.wand_mode=="DEVELOPER")
	var reverse:Vector2=screen(w.wand_pair.original.ground_position-Vector2(0,5))
	_hold_at(reverse,true)
	_hold_at(reverse,false)
	assert(w._target==Pair.ORIGINAL and w.editor.visible and not fx.visible)
	assert(w.commit_target(Pair.ORIGINAL,{"ACCESS_LEVEL":"ORDINARY","SPELL_POWER_0":13}))
	assert(lake.modes[Pair.ORIGINAL]=="ORDINARY" and lake.modes[Pair.DUPLICATE]=="DEVELOPER" and w.magic.loadouts[Pair.ORIGINAL].powers[0]!=w.magic.loadouts[Pair.DUPLICATE].powers[0])
	print("MEADOWS WAND PAIR CONTACT OK: genuine hold, early release, aim and authority cancellation, one-shot success, symmetric physical editor")
	quit()

func _hold_at(point:Vector2,down:bool)->void:
	var move:=InputEventMouseMotion.new()
	move.position=point
	root.push_input(move,true)
	var event:=InputEventKey.new()
	event.keycode=KEY_H
	event.physical_keycode=KEY_H
	event.pressed=down
	root.push_input(event,true)
