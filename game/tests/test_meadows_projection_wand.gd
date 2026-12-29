extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Geometry=preload("res://scripts/meadows/meadow_lake_geometry.gd")
const Pair=preload("res://scripts/skeleton/wand_pair_2d.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Space=preload("res://scripts/meadows/meadow_spatial_catalog.gd")
const Router=preload("res://scripts/runtime2d/location_router_2d.gd")
const Fixture="res://tests/fixtures/meadow_projection_catalog.json"
var host:Node
var w:Node
var hz:=60
var left:=false
func _initialize():call_deferred("_test")
func frames(seconds:float):
	for i in ceili(seconds*hz):await physics_frame
	await process_frame
func key(code:Key,down:bool):
	var e:=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=down
	w.get_viewport().push_input(e,true)
func tap(code:Key):
	key(code,true)
	key(code,false)
func mouse(p:Vector2,down:bool):
	left=down
	var e:=InputEventMouseButton.new()
	e.position=p
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=down
	w.get_viewport().push_input(e,true)
func motion(p:Vector2):
	var e:=InputEventMouseMotion.new()
	e.position=p
	e.button_mask=MOUSE_BUTTON_MASK_LEFT if left else 0
	w.get_viewport().push_input(e,true)
func screen(p:Vector2)->Vector2:return w.get_viewport().get_canvas_transform()*p
func place(b:Node,p:Vector2,h:=0.):
	assert(Travel._place(w,b,p,h,w._entity_location(p)),str([b.entity_id,p,h]))
func settle():
	w.cam.position_smoothing_enabled=false
	w._update_camera()
	w.cam.force_update_scroll()
	await frames(.15)
func cast(point:Vector2):
	motion(screen(point))
	key(KEY_SHIFT,true)
	tap(KEY_Q)
	key(KEY_SHIFT,false)
func _test():
	var source:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Fixture))
	var router:=Router.new()
	var space:=Space.new()
	assert(router.import_catalog(source) and space.import_catalog(source,router))
	var walls:Array=space.regions["QA_SPATIAL_TEMPLATE"].terraces
	assert(walls[0].get("phantom_permeable",false) and not walls[1].get("phantom_permeable",false))
	source.locations.back().spatial.terraces[0].phantom_permeable="true"
	assert(router.import_catalog(source) and not space.import_catalog(source,router),"authoring requires explicit boolean")
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://projection_wand_%s.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.35)
	w=host.world
	var luna:Node=w.actor
	var fox:Node=w._fox
	var turtle:Node
	assert(w.magic.slots==[0,1,2,3])
	# True physical second wand, normal drag, Z editor and E exchange.
	place(luna,Geometry.MEADOW_GATE-Vector2(45,0))
	tap(KEY_E)
	await frames(.15)
	assert(w.duplication_lake.inside())
	var wet:=Geometry.deep_contact(Geometry.ART.position.x+640)
	place(luna,wet+Vector2(0,68))
	await settle()
	var slot:Vector2=w.hud.tool_center()
	mouse(slot,true)
	motion(screen(wet))
	await frames(.8)
	mouse(screen(wet),false)
	await frames(.2)
	assert(w.wand_pair.duplicate!=null)
	motion(screen(w.wand_pair.other().ground_position-Vector2(0,5)))
	tap(KEY_H)
	assert(w.editor.visible and w._target==Pair.DUPLICATE)
	assert(not w.commit_target(Pair.DUPLICATE,{"SPELL_ENABLED_8":true,"SPELL_POWER_8":8}))
	assert(w.magic.loadouts[Pair.DUPLICATE].slots==[0,1,2,3])
	assert(not w.commit_target(Pair.DUPLICATE,{"SPELL_ENABLED_12":true,"SPELL_ENABLED_0":false}))
	assert(w.commit_target(Pair.DUPLICATE,{"SPELL_ENABLED_8":true,"SPELL_ENABLED_9":true,"SPELL_ENABLED_0":false,"SPELL_ENABLED_1":false,"SPELL_POWER_8":8,"SPELL_POWER_9":5}))
	assert(w.magic.loadouts[Pair.DUPLICATE].slots==[8,9,2,3])
	assert(w.magic.loadouts[Pair.ORIGINAL].slots==[0,1,2,3])
	place(luna,w.wand_pair.other().ground_position+Vector2(24,0))
	await settle()
	tap(KEY_E)
	await frames(.1)
	assert(w.wand_pair.retained==Pair.DUPLICATE)
	# Real default region, two living bodies with stable independent IDs.
	place(luna,Vector2(670,470))
	place(fox,Vector2(540,575))
	assert(w.hud.activate_tool("catalog"))
	var summons=w.utility_artifacts.summons
	assert(summons.begin({"id":"turtle","label":"Черепашка","studied":true,"available":true,"portrait":w.TURTLE_CELS[0]},"original",Vector2(760,470)))
	var rain=summons.pending.get_child(0)
	rain.set_process(false)
	rain.advance(rain.LENGTH+.01)
	await frames(.15)
	var turtle_id:String=summons.live_id
	turtle=w.entities.get_entity(turtle_id)
	assert(is_instance_valid(turtle))
	assert(w.hud.activate_tool("wand"))
	place(luna,Vector2(510,450))
	place(fox,Vector2(660,450))
	place(turtle,Vector2(760,470))
	fox.set_parameter("ai_enabled",false)
	turtle.set_parameter("ai_enabled",false)
	await settle()
	tap(KEY_1)
	assert(w.magic.selected==8)
	assert(fox.set_parameter("behavior_mode","WANDER") and fox.set_parameter("ai_enabled",true))
	var original_ids:Array=w.entities.list_ids()
	var goal:=Vector2(570,450)
	var original_position:Vector2=luna.position
	var mana:float=w.mana
	cast(goal)
	assert(not w.wand_projection.illusion.is_empty() and w.wand_projection.illusion_art.visible and w.entities.list_ids()==original_ids)
	assert(is_equal_approx(w.mana,mana-10.) and w.magic.cooldowns[8]>7.9 and fox.magic_illusion_target.is_equal_approx(goal))
	assert(not turtle.magic_illusion_target.is_finite())
	var fox_distance:float=fox.position.distance_to(goal)
	await frames(.75)
	assert(fox.position.distance_to(goal)<fox_distance-3.,str([fox.position,fox.magic_illusion_target]))
	assert(luna.position==original_position,"only physical faunal attention changed")
	place(turtle,Vector2(610,530))
	assert(turtle.set_parameter("ai_enabled",true) and turtle.set_parameter("behavior_mode","WANDER"))
	await frames(.2)
	assert(turtle.magic_illusion_target.is_equal_approx(goal))
	# A wall interrupts the stimulus without making an observer or a new ID.
	var wall:Dictionary={"bounds":Rect2(530.,480.,150.,5.),"height":140.,"layer":1}
	w._walls.append(wall)
	await frames(.2)
	assert(not turtle.magic_illusion_target.is_finite())
	w._walls.erase(wall)
	await frames(.2)
	assert(turtle.magic_illusion_target.is_equal_approx(goal))
	var snapshot:Dictionary=Profile.make(w)
	assert(not snapshot.wand_illusion.is_empty() and snapshot.wand_illusion.remaining<8.)
	assert(w.save_meadow_profile())
	var path:String=host.profile_path
	assert(Profile.load_scene(host,path))
	host=current_scene
	w=host.world
	luna=w.actor
	fox=w._fox
	turtle=w.entities.get_entity(turtle_id)
	await frames(1.3)
	assert(not w.wand_projection.illusion.is_empty() and w.wand_projection.illusion_art.visible and w.entities.list_ids()==original_ids)
	var mark:Dictionary=w.world_history.selection(.05)
	assert(not mark.is_empty() and not mark.state.wand_illusion.is_empty())
	var time:float=float(mark.state.wand_illusion.remaining)
	assert(time>0.)
	assert(w.world_clock.set_pace_scale(4.))
	while w.world_history.now<float(mark.stamp)+60.12:await physics_frame
	assert(w.world_clock.set_pace_scale(1.))
	assert(w.wand_projection.illusion.is_empty() and not fox.magic_illusion_target.is_finite() and not turtle.magic_illusion_target.is_finite())
	assert(w.hud.activate_tool("time-button") and w.world_history.selection().stamp==mark.stamp)
	w.utility_artifacts.time_direction="REWIND"
	tap(KEY_E)
	for i in 12:
		await process_frame
		if host!=current_scene:break
	assert(host!=current_scene)
	host=current_scene
	w=host.world
	luna=w.actor
	assert(not w.wand_projection.illusion.is_empty() and absf(w.wand_projection.illusion.remaining-time)<.1)
	# Real authored ordinary geometry has different passability for the
	# projection; solid walls and the region perimeter remain actual bounds.
	place(luna,Vector2(5160,575))
	w.utility_artifacts.return_camera()
	assert(w.hud.activate_tool("wand"))
	tap(KEY_2)
	assert(w.magic.selected==9)
	await settle()
	var origin:Vector2=luna.position
	var before_camera:Vector2=w.cam.position
	var before_count:int=w.entities.count_live()
	var before_bag:Array=w.backpack.items.duplicate()
	w.magic.cooldowns[9]=0.
	w.mana=100.
	cast(luna.position)
	assert(w.wand_projection.phantom_active() and w.wand_projection.phantom_art.visible)
	assert(w.wand_projection.phantom_remaining==5. and is_equal_approx(w.mana,85.))
	assert(not w.save_meadow_profile() and Profile.make(w).is_empty() and not Profile.load_scene(host,path))
	key(KEY_D,true)
	await frames(1.95)
	key(KEY_D,false)
	assert(w.wand_projection.phantom_position.x>5300. and w.wand_projection.phantom_position.x<5362.,str(["permeable",w.wand_projection.phantom_position]))
	assert(luna.position==origin and w.cam.position.x>before_camera.x+10. and w.entities.count_live()==before_count and w.backpack.items==before_bag,str(["body/camera",luna.position,origin,w.cam.position,before_camera,w.entities.count_live(),before_count]))
	# All normal tool/interaction/movement actions are routed away from
	# the real body while the projection owns the controls.
	tap(KEY_E)
	tap(KEY_H)
	tap(KEY_1)
	key(KEY_SHIFT,true)
	tap(KEY_Q)
	key(KEY_SHIFT,false)
	tap(KEY_SPACE)
	tap(KEY_M)
	tap(KEY_TAB)
	tap(KEY_ENTER)
	assert(w.wand_projection.phantom_active() and w.magic.selected==9 and not w.editor.visible and not w.hud.map_large and not w.hud.wheel_open and luna.position==origin and luna.motion.grounded)
	tap(KEY_ESCAPE)
	assert(not w.wand_projection.phantom_active() and not w.wand_projection.phantom_art.visible and not paused)
	assert(w.cam.position.is_equal_approx(before_camera))
	# A neighbouring ordinary solid terrace is not permeable.
	place(luna,Vector2(5350,575))
	await settle()
	origin=luna.position
	w.magic.cooldowns[9]=0.
	w.mana=100.
	cast(luna.position)
	assert(w.wand_projection.phantom_active())
	key(KEY_D,true)
	await frames(.9)
	key(KEY_D,false)
	assert(w.wand_projection.phantom_position.x>5370. and w.wand_projection.phantom_position.x<5390.,str(["solid",w.wand_projection.phantom_position]))
	assert(luna.position==origin)
	# Cap uses unscaled engine time, even with the whole world stopped.
	assert(w.world_clock.set_pace_scale(0.))
	await frames(4.25)
	assert(not w.wand_projection.phantom_active() and luna.position==origin)
	assert(w.world_clock.set_pace_scale(1.))
	# Projection never acquires the ability to cross the real level border.
	# An independently locked Camera keeps its original shot.
	place(luna,Vector2(4925,400))
	await settle()
	assert(w.utility_artifacts.configure_camera("LOCKED",""))
	var locked_camera:Vector2=w.cam.position
	origin=luna.position
	w.magic.cooldowns[9]=0.
	w.mana=100.
	motion(w.hud.tool_center())
	key(KEY_SHIFT,true)
	tap(KEY_Q)
	key(KEY_SHIFT,false)
	assert(w.wand_projection.phantom_active(),"self-cast does not depend on cursor target")
	key(KEY_A,true)
	await frames(1.0)
	key(KEY_A,false)
	assert(w.wand_projection.phantom_position.x>=4880. and w.wand_projection.phantom_position.x<4910.,str(["boundary",w.wand_projection.phantom_position]))
	assert(w.cam.position.is_equal_approx(locked_camera) and luna.position==origin)
	tap(KEY_ESCAPE)
	assert(w.utility_artifacts.camera_locked and w.cam.position.is_equal_approx(locked_camera))
	assert(w.save_meadow_profile())
	print("MEADOWS PROJECTION WAND OK: real second wand, lure no entity, actual creature drive and wall, persistent illusion / rewind, projection traverses explicit ordinary geometry, rejects wall/actions/save, real body and camera return ",hz)
	quit()
