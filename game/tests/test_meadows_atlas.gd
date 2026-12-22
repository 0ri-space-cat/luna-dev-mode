extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
var m
var atlas
func _initialize(): call_deferred("_test")
func frames(n:int):
	for i in n: await physics_frame
	await process_frame
func key(k: Key) -> void:
	var event := InputEventKey.new()
	event.keycode=k
	event.physical_keycode=k
	event.pressed=true
	root.push_input(event,true)
	event=InputEventKey.new()
	event.keycode=k
	event.physical_keycode=k
	root.push_input(event,true)
func button(at:Vector2,button_id:MouseButton,pressed:bool) -> void:
	var event := InputEventMouseButton.new()
	event.position=at
	event.button_index=button_id
	event.pressed=pressed
	root.push_input(event,true)
func motion(at:Vector2,rel:Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position=at
	event.relative=rel
	event.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(event,true)
func world_at(p:Vector2)->Vector2:
	return atlas.get_global_transform_with_canvas()*p
func _test():
	root.size=Vector2i(1280,800)
	m=Entry.instantiate()
	root.add_child(m)
	await frames(9)
	atlas=m.hud._world_map
	assert(not atlas.visible)
	var before:Vector2=m.actor.position
	var marker:Vector2=atlas.player_uv
	key(KEY_M)
	await frames(3)
	assert(atlas.visible and m.hud.map_large)
	assert(atlas.discovered==[atlas.Meadows.LOCATION_ID])
	assert(atlas.PUBLIC_ATLAS.size()==7)
	for region: String in atlas.PUBLIC_ATLAS: assert(atlas._chart().encloses(atlas._label_rect(region)))
	assert(atlas.point_for(atlas.ISLAND_ID)==Vector2.INF)
	assert(is_instance_valid(atlas.player_art) and atlas._chart().has_point(atlas._map_point(marker)))
	# Zoom preserves the cursor's map position. Pan bounds never expose empty edges.
	var local:Vector2=atlas._chart().get_center()
	var pointer:Vector2=world_at(local)
	var anchor:Vector2=atlas._uv_at(local)
	for i in 4: button(pointer,MOUSE_BUTTON_WHEEL_UP,true)
	assert(atlas.zoom>2.0 and atlas._uv_at(local).is_equal_approx(anchor))
	var old:Vector2=atlas.center_uv
	button(pointer,MOUSE_BUTTON_LEFT,true)
	motion(pointer+Vector2(70,50),Vector2(70,50))
	button(pointer+Vector2(70,50),MOUSE_BUTTON_LEFT,false)
	assert(not atlas.center_uv.is_equal_approx(old) and not atlas._panning)
	assert(Rect2(Vector2.ZERO,Vector2.ONE).grow(.001).encloses(atlas._source_uv()))
	for i in 20: button(pointer,MOUSE_BUTTON_WHEEL_DOWN,true)
	assert(is_equal_approx(atlas.zoom,1.0) and atlas.center_uv.is_equal_approx(Vector2(.5,.5)))
	# Clicking other visible region labels does not visit or teleport anywhere.
	var city:Vector2=world_at(atlas._map_point(atlas.PUBLIC_ATLAS[atlas.City.CITY_ID][0]))
	button(city,MOUSE_BUTTON_LEFT,true)
	button(city,MOUSE_BUTTON_LEFT,false)
	await frames(3)
	assert(m.actor.position.is_equal_approx(before))
	assert(atlas.discovered.size()==1)
	# Close with the actual X button, then move the real avatar and reopen.
	var cross:Vector2=world_at(atlas._button_rect("close").get_center())
	button(cross,MOUSE_BUTTON_LEFT,true)
	button(cross,MOUSE_BUTTON_LEFT,false)
	assert(not atlas.visible and not m.hud.map_large)
	m.actor.position=Vector2(610,444)
	m.actor.motion.reset_on_surface(m.actor.position,0.0)
	await frames(4)
	assert(not atlas.player_uv.is_equal_approx(marker))
	key(KEY_M)
	assert(atlas.visible)
	root.size=Vector2i(1024,640)
	await frames(4)
	assert(root.get_visible_rect().encloses(atlas.get_global_rect()))
	for region: String in atlas.PUBLIC_ATLAS: assert(atlas._chart().encloses(atlas._label_rect(region)))
	key(KEY_ESCAPE)
	assert(not atlas.visible)
	print("MEADOWS ATLAS OK: actual position, public labels without discoveries, zoom/pan, safe close, no teleport, two viewports")
	m.queue_free()
	await process_frame
	quit(0)
