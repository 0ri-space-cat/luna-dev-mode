extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Space=preload("res://scripts/meadows/meadow_spatial_catalog.gd")
const Router=preload("res://scripts/runtime2d/location_router_2d.gd")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Fixture="res://tests/fixtures/meadow_ecological_carrier_catalog.json"
const Third="QA_SPATIAL_TEMPLATE"
const First="QA_EMOT_LIFT"
const Second="QA_EMOT_LIFT_TWO"
var w:Node
var host:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(t:float):
	for i in ceili(t*hz):await physics_frame
	await process_frame
func invalid_catalogs():
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Fixture))
	var router:=Router.new()
	var space:=Space.new()
	assert(router.import_catalog(data))
	assert(space.import_catalog(data,router),space.last_error)
	var stable:Array=space.carrier_specs()
	assert(stable.size()==2 and stable[0].appearance.emots.size()==1)
	for kind in ["unknown","missing_plate","bad_path","non_texture","bad_contact","empty","too_many","outside","overlap","no_space","too_tall","bad_emot_size","orphan_size","bad_appearance","plate_depth"]:
		var bad:Dictionary=data.duplicate(true)
		var a:Dictionary=bad.locations.back().spatial.carriers[0].appearance
		match kind:
			"unknown":a.reveal=true
			"missing_plate":a.erase("plate")
			"bad_path":a.plate="res://assets/../project.godot"
			"non_texture":a.plate="res://assets/meadows_slice/world/antimemetic/emot_iridescence.gdshader"
			"bad_contact":a.contact=[1.1,.5]
			"empty":bad.locations.back().spatial.carriers[0].appearance={}
			"too_many":a.emots=[[.1,.5],[.3,.5],[.5,.5],[.7,.5],[.9,.5]]
			"outside":a.emots=[[1.1,.5]]
			"overlap":a.emots=[[.48,.5],[.52,.5]]
			"no_space":a.emots=[[.02,.5]]
			"too_tall":a.emot_height=40
			"bad_emot_size":a.emot_height=0
			"orphan_size":a.emots=[]
			"bad_appearance":bad.locations.back().spatial.carriers[0].appearance="emot"
			"plate_depth":a.contact=[.5,.1]
		assert(router.import_catalog(bad))
		assert(not space.import_catalog(bad,router) and space.carrier_specs()==stable,kind)
	var normal:=data.duplicate(true)
	normal.locations.back().spatial.carriers[0].appearance.erase("emot_height")
	normal.locations.back().spatial.carriers[0].appearance.emots=[]
	assert(router.import_catalog(normal) and space.import_catalog(normal,router),space.last_error)
	assert(space.carrier_specs()[0].appearance.emots.is_empty())
func tap(code:Key):
	for down:bool in [true,false]:
		var e:=InputEventKey.new()
		e.pressed=down
		e.keycode=code
		e.physical_keycode=code
		w.get_viewport().push_input(e,true)
func lift(id:=First)->Dictionary:return w.observation_surfaces.definitions[id].surface
func art(id:=First):return w.observation_surfaces.carrier_presentations[id]
func h(id:=First)->float:return float(lift(id).height)
func count_visible(id:=First)->int:
	var count:=0
	for sprite:Sprite2D in art(id).supporters:
		if sprite.visible:count+=1
	return count
func assert_pose(id:=First):
	var presentation=art(id)
	var surface:=lift(id)
	assert(is_same(presentation.surface,surface) and surface in w._surfaces and w.observation_surfaces.active.has(id))
	assert(presentation.global_position.is_equal_approx(surface.bounds.get_center()))
	assert(presentation.plate.position.is_equal_approx(Vector2(0,-h(id))) and presentation.plate.scale.x==presentation.plate.scale.y)
	var source:=Rect2(presentation.plate.texture.get_image().get_used_rect())
	assert(is_equal_approx(presentation.plate.scale.x*source.size.x,surface.bounds.size.x))
	var contact:=Vector2(.5,.97 if id==First else .92)
	assert(presentation.plate.to_global(source.position+source.size*contact+presentation.plate.offset).is_equal_approx(surface.bounds.get_center()-Vector2(0,h(id))))
	assert(presentation.plate.visible and presentation.get_child_count()==presentation.supporters.size()+1)
	assert(is_equal_approx(presentation.supporter_drop,maxf(4.,source.size.y*(1.-contact.y)*presentation.plate.scale.y)))
	if id==Second:assert(presentation.supporter_drop>4.)
	assert(h(id)-presentation.supporter_drop-presentation.emot_height>=0.)
	for i in presentation.supporters.size():
		var supporter:Sprite2D=presentation.supporters[i]
		var at:Vector2=presentation.anchors[i]
		assert(supporter.global_position.is_equal_approx(at-Vector2(0,h(id)-presentation.supporter_drop-presentation.emot_height*.5)))
		assert(is_equal_approx(supporter.scale.x,supporter.scale.y) and supporter.texture==w.utility_artifacts.antimemetic.EMOT_ART)
func place(body:Body,point:Vector2,region:=Third,height:=0.):
	assert(not body.is_attached() and not body.has_passenger())
	assert(Travel._place(w,body,point,height,region),str([body.entity_id,point]))
func drop(body:Body,point:Vector2,height:float):
	place(body,point)
	body.motion.grounded=false
	body.motion.elevation=height
	body.motion.vertical_speed=-10.
	body._sync_projection()
func reload_world():
	assert(Profile.load_scene(host,host.profile_path))
	host=current_scene
	w=host.world
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	invalid_catalogs()
	host=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://ecological_carrier.json"
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	assert(w.observation_surfaces.carrier_presentations.has(First) and w.observation_surfaces.carrier_presentations.has(Second),"The real support has its own persistent presentation")
	assert_pose()
	assert_pose(Second)
	assert(count_visible()==0 and count_visible(Second)==0 and h()==72. and h(Second)==80.)
	assert(art().supporters.size()==1 and art(Second).supporters.size()==2)
	var ids:Array=w.entities.list_ids()
	var surfaces:int=w._surfaces.size()
	var first_instance:int=art().get_instance_id()
	var first_sprite:int=art().supporters[0].get_instance_id()
	var a:Body=w.actor
	var fox:Body=w._fox
	assert(fox.set_parameter("behavior_mode","IDLE") and fox.set_parameter("ai_enabled",false) and fox.set_parameter("mass",1.5))
	# Ordinary gate into the authoring region, not a reveal-driven spawn.
	place(a,Vector2(420,440),w.LevelID)
	tap(KEY_E)
	await frames(.15)
	assert(a.location_id==Third and count_visible()==0 and count_visible(Second)==0)
	assert(w.utility_artifacts.antimemetic.awaken_sight_from_toffi())
	await frames(.12)
	assert(count_visible()==1 and count_visible(Second)==0)
	assert(art().get_instance_id()==first_instance and art().supporters[0].get_instance_id()==first_sprite and w.entities.list_ids()==ids and w._surfaces.size()==surfaces)
	# Invisible carrier is not a second selectable Entity or map creature.
	assert(not is_instance_valid(w.entities.get_entity(First)) and not w.map_points().has(First))
	# Physical load independent of the hidden layer: live fox on actual
	# one-way top, a floor donut does not count until it lands above.
	drop(fox,Vector2(5250,550),96.)
	await frames(.8)
	assert(fox.motion.grounded and h()==72. and fox.motion.elevation==72.,str(fox.motion.snapshot()))
	var donut:Body=w.create_meadow_consumable("QA_ECOLOGY_DONUT","RAINBOW_DONUT",Vector2(5350,560),0.)
	assert(donut!=null and donut.set_parameter("mass",3.))
	await frames(.25)
	assert(h()==72.)
	drop(donut,Vector2(5340,570),95.)
	for i in 2*hz:
		await physics_frame
		if h()<65.:break
	assert(h()<65. and h()>36. and fox.motion.elevation==h() and donut.motion.elevation==h())
	await process_frame
	assert_pose()
	var before:=h()
	assert(w.world_clock.set_pace_scale(0.))
	_eye_key(true)
	await frames(.2)
	assert(h()==before and count_visible()==0 and art().plate.visible and art().supporters[0].get_instance_id()==first_sprite)
	_eye_key(false)
	await frames(.2)
	assert(h()==before and count_visible()==1 and w._surfaces.size()==surfaces)
	# Perception may be occluded without touching the actual platform.
	w._walls.append({"bounds":Rect2(5180,508,16,75),"height":180.,"layer":1})
	place(a,Vector2(5150,550))
	w.utility_artifacts.antimemetic.present(0.)
	assert(count_visible()==0 and h()==before)
	w._walls.pop_back()
	w.utility_artifacts.antimemetic.present(0.)
	assert(count_visible()==1)
	_eye_key(true)
	await frames(.12)
	var saved:=Profile.make(w)
	assert(not saved.eyes and saved.carrier_heights[First]==before and saved.carrier_heights[Second]==80.)
	var malformed:=saved.duplicate(true)
	malformed.carrier_heights[First]=72.
	assert(not w.restore_meadow_profile(malformed) and is_equal_approx(h(),before))
	assert(art().get_instance_id()==first_instance and art().supporters[0].get_instance_id()==first_sprite)
	assert_pose()
	assert(w.restore_meadow_profile(saved))
	assert(art().get_instance_id()==first_instance and art().supporters[0].get_instance_id()==first_sprite and w.observation_surfaces.carrier_presentations.size()==2)
	assert_pose()
	assert(w.save_meadow_profile())
	reload_world()
	a=w.actor
	fox=w._fox
	donut=w.entities.get_entity("QA_ECOLOGY_DONUT")
	assert(h()==before and fox.motion.elevation==before and donut.motion.elevation==before)
	assert_pose()
	assert_pose(Second)
	assert(count_visible()==0 and art().plate.visible and not w.observer.luna_eyes_open and w.utility_artifacts.antimemetic.sight_awakened)
	assert(w.world_clock.set_pace_scale(1.))
	await frames(2.2)
	assert(h()==36. and h(Second)==80.)
	_eye_key(false)
	await frames(.15)
	assert(count_visible()==1 and count_visible(Second)==0)
	# Underlayer sees the very same outline at its actual height, not
	# an extra creature sprite or a separate copy of the physical support.
	assert(w.wand_pair.drop_held(Vector2(280,450),w.LevelID))
	w._restore_ground_wand(Vector2(280,450),0.)
	await frames(.75)
	assert(w._underside_figure_active and count_visible()==0 and h()==36.)
	var outline:=PackedVector2Array()
	for p:Vector2 in lift().outline:outline.append(p-Vector2(0,h()))
	assert(w._underside_view._edge_polygons.has(outline))
	assert(not w._underside_view._figures.has(First) and not w._underside_view._hidden_footprints.has(First))
	assert(w.projection.pick_up_from(Vector2(280,450),36.,w.LevelID))
	await frames(.4)
	assert(not w._underside_figure_active and count_visible()==1 and h()==36.)
	# Removing one real load lets the first carrier rise, and an
	# overloaded different support continues lowering on another part
	# of the same region even when its cause is outside Luna's vision.
	place(donut,Vector2(5460,570))
	await frames(2.6)
	assert(h()==72. and fox.motion.elevation==72.)
	assert(donut.set_parameter("mass",8.))
	place(a,Vector2(5510,480))
	await frames(.15)
	assert(count_visible(Second)==2)
	drop(donut,Vector2(5600,550),105.)
	for i in hz*2:
		await physics_frame
		if h(Second)<76.:break
	assert(h(Second)<76. and h(Second)>40. and donut.motion.elevation==h(Second))
	await process_frame
	assert_pose(Second)
	# Ordinary E leaves this region; its physical weight and both exact
	# presentation poses persist offscreen. Store a historical point
	# after the departure, then complete a real hour without the player.
	place(a,Vector2(5160,480))
	tap(KEY_E)
	await frames(.15)
	assert(a.location_id==w.LevelID and count_visible()==0 and count_visible(Second)==0)
	assert(w.hud.activate_tool("time-button"))
	var history=w.world_history
	var boundary:float=history._next
	while history.now<boundary+.02:await physics_frame
	var mark:Dictionary=history._records.back()
	var old:Dictionary=JSON.parse_string(mark.encoded.get_string_from_utf8())
	var intermediate:float=old.carrier_heights[Second]
	assert(intermediate>40. and intermediate<80.,str(intermediate))
	assert(w.world_clock.set_pace_scale(4.))
	w.utility_artifacts.time_forward.qa_disable_episodes=true
	w.utility_artifacts.time_direction="FORWARD"
	tap(KEY_Q)
	assert(w.utility_artifacts.time_forward.active())
	while w.utility_artifacts.time_forward.active():await physics_frame
	assert(w.utility_artifacts.time_forward.last_result=="COMPLETED" and h(Second)==40. and h()==72.)
	assert_pose(Second)
	assert(donut.motion.elevation==40. and count_visible(Second)==0)
	assert(history.selection().stamp==mark.stamp,str([history.selection().stamp,mark.stamp]))
	w.utility_artifacts.time_direction="REWIND"
	tap(KEY_Q)
	for i in 12:
		await process_frame
		if current_scene!=host:break
	assert(current_scene!=host)
	host=current_scene
	w=host.world
	a=w.actor
	donut=w.entities.get_entity("QA_ECOLOGY_DONUT")
	assert(a.location_id==w.LevelID and h(Second)>40. and h(Second)<80. and absf(h(Second)-intermediate)<2.)
	assert(donut.motion.elevation==h(Second) and count_visible(Second)==0)
	assert_pose(Second)
	place(a,Vector2(420,440),w.LevelID)
	tap(KEY_E)
	await frames(.15)
	place(a,Vector2(5510,480))
	await frames(.15)
	assert(count_visible(Second)==2)
	assert_pose()
	assert_pose(Second)
	assert(w.entities.get_entity(First)==null and w.entities.get_entity(Second)==null and w._surfaces.size()==surfaces)
	print("PASS F6 ECOLOGICAL CARRIERS: validated persistent art bindings, actual load, independent gaze, underside, save and full FORWARD/REWIND ",hz," ",root.size)
	quit()

func _eye_key(down:bool)->void:
	var event:=InputEventKey.new()
	event.keycode=KEY_V
	event.physical_keycode=KEY_V
	event.pressed=down
	w._input(event)
