extends SceneTree
const Scene=preload("res://scenes/meadows/interface_demo.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Geometry=preload("res://scripts/meadows/meadow_lake_geometry.gd")
const Lake=preload("res://scripts/meadows/meadow_duplication_lake.gd")
var w:Node
func _initialize()->void:call_deferred("_test")
func frames(n:int)->void:
	for i in n:await physics_frame
	await process_frame
func key(code:Key)->void:
	var e:=InputEventKey.new()
	e.keycode=code
	e.pressed=true
	root.push_input(e,true)
	e.pressed=false
	root.push_input(e,true)
func point(body:Node,p:Vector2)->void:
	body.position=p
	body.location_id=w._entity_location(p)
	body.motion.reset_on_surface(p,0.0)
	body.velocity=Vector2.ZERO
	body._sync_projection()
func _test()->void:
	root.size=Vector2i(1024,640) if "--qa-compact" in OS.get_cmdline_user_args() else Vector2i(1280,800)
	w=Scene.instantiate()
	root.add_child(w)
	current_scene=w
	await frames(8)
	var hud:Control=w.hud
	var lake:Lake=w.duplication_lake
	assert(not hud.map_is_lake() and hud.map_art()==hud.MAP_ART and w.map_points().has(w.FOX_ID))
	point(w.actor,Geometry.MEADOW_GATE-Vector2(45,0))
	key(KEY_E)
	await frames(8)
	assert(lake.inside() and hud.map_is_lake() and hud.map_art()==hud.LAKE_MAP_ART)
	assert(hud.map_art().get_size()==Vector2(512,512) and hud.map_art().resource_path.ends_with("duplication-lake-painted.webp"))
	assert(not w.map_points().has(w.FOX_ID) and not w.map_points().has("tree"),"no phantom meadow pins underground")
	assert(hud._world_map.current==Geometry.ID and not hud._world_map.discovered.has(Geometry.ID),"no false atlas pin or invented cave geography")
	var p:=Geometry.ART.position+Vector2(668,650)
	point(w.actor,p)
	await frames(4)
	var rect:Rect2=hud.map_rect()
	var expected:Vector2=rect.position+(hud.LAKE_MAP_AREA.position+((p-Geometry.ART.position)/Geometry.ART.size)*hud.LAKE_MAP_AREA.size)*rect.size
	assert(hud.map_screen_point(p).distance_to(expected)<.01)
	assert(hud._map_player_icon.position.distance_to((expected-hud._map_player_icon.size*Vector2(.5,.91)).round())<1.01)
	var old:Vector2=hud.map_screen_point(p)
	w.cam.zoom*=1.13
	hud.refresh_map_player()
	assert(hud.map_screen_point(p)==old,"marker projection is world local, not camera relative")
	point(w._fox,p+Vector2(120,-45))
	w._fox.set_parameter("ai_enabled",false)
	await frames(3)
	assert(w.map_points()[w.FOX_ID].position==w._fox.position)
	var mark:Dictionary=hud.map_marker(w.FOX_ID,w.map_points()[w.FOX_ID])
	assert(mark.texture.resource_path.ends_with("fox.svg") and hud.map_screen_point(mark.position).x>old.x)
	# A physical invisible resident must not be leaked by the minimap.
	var emot:Node=w.entities.get_entity(w.utility_artifacts.antimemetic.EMOT)
	point(emot,p+Vector2(-85,0))
	emot.set_parameter("ai_enabled",false)
	w.actor.set_parameter("see_invisible",false)
	await frames(3)
	assert(not w.map_points().has(emot.entity_id))
	w.actor.set_parameter("see_invisible",true)
	await frames(3)
	assert(w.utility_artifacts.antimemetic.can_perceive(emot) and w.map_points().has(emot.entity_id))
	w.actor.set_parameter("see_invisible",false)
	await frames(3)
	assert(not w.map_points().has(emot.entity_id))
	# Create the clone through actual water contact; marker is its own body,
	# not a duplicated pin at the selected Luna.
	point(w.actor,Geometry.deep_contact(Geometry.ART.position.x+660))
	await frames(5)
	var copy:Node=w.entities.get_entity(Lake.LUNA_COPY)
	assert(is_instance_valid(copy) and w.map_points()[copy.entity_id].position==copy.position)
	var copy_pin: Dictionary=hud.map_marker(copy.entity_id,w.map_points()[copy.entity_id])
	assert(copy_pin.texture==hud.map_player_texture("LUNA") and copy_pin.width<hud.MAP_PLAYER_WIDTH)
	assert(hud.map_screen_point(copy.position).distance_to(hud.map_screen_point(w.actor.position))>8.0)
	point(copy,p+Vector2(60,0))
	copy.set_parameter("ai_enabled",false)
	copy.set_parameter("control_source","PLAYER")
	point(w.actor,p)
	await frames(5)
	var capture:=OS.get_environment("MEADOWS_LAKE_MAP_CAPTURE")
	if not capture.is_empty():
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(capture)==OK)
	key(KEY_E)
	await frames(3)
	assert(w.actor==copy and not w.map_points().has(copy.entity_id) and w.map_points().has(w.ENTITY_ID))
	# Save while observer and creature positions belong to cave.
	var data:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w)))
	var fresh:Node=Scene.instantiate()
	root.add_child(fresh)
	assert(fresh.restore_meadow_profile(data))
	fresh.hud.refresh_map_player()
	assert(fresh.hud.map_is_lake() and fresh.hud.map_art()==hud.LAKE_MAP_ART)
	fresh.free()
	w.cam.make_current()
	w.return_to_luna()
	point(w.actor,Geometry.CAVE_GATE+Vector2(40,0))
	key(KEY_E)
	await frames(8)
	assert(not lake.inside() and hud.map_art()==hud.MAP_ART and not hud.map_is_lake())
	assert(not w.map_points().has(w.FOX_ID) and not w.map_points().has(copy.entity_id),"cave creatures are no longer pinned on meadow map")
	assert(hud._world_map.current==hud.WORLD_MAP.Meadows.LOCATION_ID)
	print("MEADOWS LOCAL LAKE MINIMAP OK: real image, local coordinates/creatures, observer and visibility, atlas safety, save and return")
	quit()
