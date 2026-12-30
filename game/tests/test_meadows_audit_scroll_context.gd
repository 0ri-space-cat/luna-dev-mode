extends SceneTree
# Actual session input: wheel and native pan must not leak into held items,
# spell selection or tool aim while another pointer context owns the gesture.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
var w:Node
var host:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func edge(k:Key,down:bool):
	var e:=InputEventKey.new()
	e.physical_keycode=k
	e.keycode=k
	e.pressed=down
	w.get_viewport().push_input(e,true)
func key(k:Key):
	edge(k,true)
	edge(k,false)
func button(p:Vector2,side:MouseButton,down:bool):
	var e:=InputEventMouseButton.new()
	e.position=p
	e.button_index=side
	e.pressed=down
	w.get_viewport().push_input(e,true)
func click(p:Vector2):
	button(p,MOUSE_BUTTON_LEFT,true)
	button(p,MOUSE_BUTTON_LEFT,false)
func wheel(p:Vector2):
	button(p,MOUSE_BUTTON_WHEEL_DOWN,true)
	button(p,MOUSE_BUTTON_WHEEL_DOWN,false)
func pan(p:Vector2):
	var e:=InputEventPanGesture.new()
	e.position=p
	e.delta=Vector2(0,-.8)
	w.get_viewport().push_input(e,true)
func capture(label:String):
	var d:=OS.get_environment("LUNA_SCROLL_PROOF")
	if d.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(d)
	root.get_texture().get_image().save_png(d.path_join(label+".png"))
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://scroll_audit_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(9)
	w=host.world
	var hud:Node=w.hud
	var world_point:Vector2=w.luna_screen()+Vector2(130,20)
	assert(hud.hit(world_point).is_empty())
	var spell:int=w.magic.selected
	wheel(world_point)
	assert(w.magic.selected!=spell)
	spell=w.magic.selected
	pan(world_point)
	assert(w.magic.selected==spell)
	wheel(hud.screen(hud.bag_rect().get_center()))
	assert(w.magic.selected==spell)
	key(KEY_I)
	assert(hud.bag_open)
	var slot:Vector2=hud.slot_visual_rect(0).get_center()
	click(slot)
	assert(hud.slot_selected==0)
	wheel(slot)
	wheel(world_point)
	pan(slot)
	assert(w.magic.selected==spell and hud.slot_selected==0)
	# A potion selected from the bag is the only active item. Shift/Q
	# cannot quietly use the previously selected wand behind it.
	var mana:float=w.mana
	var releases:int=w.fire.releases
	edge(KEY_SHIFT,true)
	key(KEY_Q)
	assert(not w._magic_shift and w._magic_source==0 and w.fire.clock<0.)
	edge(KEY_SHIFT,false)
	assert(w.mana==mana and w.fire.releases==releases and hud.slot_selected==0)
	button(slot,MOUSE_BUTTON_LEFT,true)
	assert(not w._drag_id.is_empty())
	wheel(world_point)
	pan(world_point)
	assert(not w._drag_id.is_empty() and w.magic.selected==spell and hud.slot_selected==0)
	button(slot,MOUSE_BUTTON_LEFT,false)
	assert(w._drag_id.is_empty() and hud.slot_selected==0)
	await capture("01-inventory")
	key(KEY_I)
	key(KEY_TAB)
	assert(hud.wheel_open)
	wheel(world_point)
	pan(world_point)
	assert(hud.wheel_open and w.magic.selected==spell)
	await capture("02-wheel")
	key(KEY_ESCAPE)
	assert(not hud.wheel_open)
	assert(hud.activate_tool("prism"))
	var scale:float=w._prism_zoom_target
	pan(world_point)
	assert(w._prism_zoom_target>scale and w.magic.selected==spell)
	scale=w._prism_zoom_target
	key(KEY_I)
	pan(world_point)
	wheel(world_point)
	assert(w._prism_zoom_target==scale)
	await capture("03-prism-inventory")
	key(KEY_I)
	# The map still owns its own native scroll/zoom, not the prism.
	key(KEY_M)
	assert(hud.map_large)
	pan(world_point)
	wheel(world_point)
	assert(w._prism_zoom_target==scale and hud.map_large)
	key(KEY_ESCAPE)
	assert(not hud.map_large)
	print("PASS SCROLL ownership: world ticks, trackpad pan, inventory selection, item drag, wheel, prism and map ",hz," ",root.size)
	quit()
