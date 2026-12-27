extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Space=preload("res://scripts/meadows/meadow_spatial_catalog.gd")
const Router=preload("res://scripts/runtime2d/location_router_2d.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Fixture:="res://tests/fixtures/meadow_elevated_routes_catalog.json"
const ID:="QA_SPATIAL_TEMPLATE"
const SUMMIT:=Vector2(5625,555)
const DEFAULT:=Vector2(5750,550)
var hz:=60
var host:Node
var w:Node

func _initialize():call_deferred("_test")
func frames(seconds:float):
	for i in ceili(seconds*hz):await physics_frame
	await process_frame
func key(code:Key):
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=code
		e.physical_keycode=code
		e.pressed=down
		w._input(e)
func place(b:Node,p:Vector2,height:float):
	b.position=p
	b.motion.reset_on_surface(p,height)
	b.velocity=Vector2.ZERO
	b._impulse_velocity=Vector2.ZERO
	b._sync_projection()
func click_at(point:Vector2,height:float):
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.position=w.get_viewport().get_canvas_transform()*(point-Vector2(0,height))
		e.button_index=MOUSE_BUTTON_LEFT
		e.pressed=down
		w._input(e)

func invalid_catalogs():
	var doc:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Fixture))
	var router:=Router.new()
	var space:=Space.new()
	assert(router.import_catalog(doc) and space.import_catalog(doc,router),space.last_error)
	var base:Dictionary=space.regions.duplicate()
	var population:Dictionary=space.population.duplicate()
	assert(space.resolve_entry(router,ID,0,"entry").height==28.)
	assert(space.resolve_entry(router,ID,0,"summit").height==52.)
	assert(not space.resolve_entry(router,ID,0,"typo").ok)
	assert(not space.resolve_entry(router,"MEADOWS_DOOR_TEST_SESSION").ok)
	for kind in ["unknown_entry_height","height_type","wrong_height","missing_height","bad_map","legacy_height","wrong_gate_height","bad_gate_number","unknown_gate_entry","reserved_entry","reserved_gate","console_wrong_floor","console_bad_point","missing_default","duplicate_gate_position"]:
		var bad:Dictionary=doc.duplicate(true)
		var row:Dictionary=bad.locations.back()
		match kind:
			"unknown_entry_height":row.spatial.entry_heights.typo=28
			"height_type":row.spatial.entry_heights.entry="28"
			"wrong_height":row.spatial.entry_heights.summit=28
			"missing_height":row.spatial.entry_heights.erase("entry")
			"bad_map":row.spatial.entry_heights=[]
			"legacy_height":bad.locations[0].spatial.entry_heights={"entry":28}
			"wrong_gate_height":row.spatial.gates[1].height=28
			"bad_gate_number":row.spatial.gates[1].height=-2
			"unknown_gate_entry":bad.locations[0].spatial.gates[1].entry="typo"
			"reserved_entry":row.entities=[{"id":"LEVEL_BLOCK","form":"fox","point":row.entries.summit,"height":52}]
			"reserved_gate":row.entities=[{"id":"LEVEL_BLOCK","form":"fox","point":row.spatial.gates[1].point,"height":52}]
			"console_wrong_floor":row.spatial.console.height=52
			"console_bad_point":row.spatial.console.point=[5450,380]
			"missing_default":
				row.entries.erase("entry")
				row.spatial.entry_heights.erase("entry")
			"duplicate_gate_position":
				row.spatial.gates[2].point=row.spatial.gates[1].point
				row.spatial.gates[2].height=row.spatial.gates[1].height
		assert(router.import_catalog(bad))
		assert(not space.import_catalog(bad,router),kind)
		assert(space.regions==base and space.population==population,kind)
	var private_doc:Dictionary=doc.duplicate(true)
	private_doc.locations.back().required_access=2
	assert(router.import_catalog(private_doc) and space.import_catalog(private_doc,router))
	assert(not space.resolve_entry(router,ID,0,"summit").ok)
	assert(space.resolve_entry(router,ID,2,"summit").height==52.)
	assert(router.import_catalog(doc) and space.import_catalog(doc,router))

func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	invalid_catalogs()
	host=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://elevated_routes_%d_%d.json"%[hz,root.size.x]
	host.display_path="user://elevated_display_%d_%d.cfg"%[hz,root.size.x]
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	var a=w.actor
	var fox=w._fox
	var actor_id:String=a.entity_id
	assert(fox.set_parameter("ai_enabled",false) and fox.set_parameter("control_source","NONE"))
	assert(Travel.move_to_address(w,fox,ID,"summit"))
	assert(fox.position==SUMMIT and fox.motion.elevation==52.)
	place(a,Vector2(420,440),0.)
	await frames(.1)
	var before:Vector2=a.position
	key(KEY_E)
	await frames(.2)
	assert(a.location_id==w.LevelID and a.position.distance_to(before)<1.,"Occupied elevated arrival must not move Luna")
	assert(Travel.move_to_address(w,fox,w.LevelID))
	key(KEY_E)
	await frames(.25)
	assert(a.location_id==ID and a.position.distance_to(SUMMIT)<1. and a.motion.elevation==52.)
	assert(a.emergency_anchor==Vector3(SUMMIT.x,SUMMIT.y,52.))
	assert(w.moon._shadow_height==52.)
	# Correct upper gate resolves the named return point.
	assert(w.spatial.gate_near(ID,a.position,85.,52.).door=="QA_UPPER_RETURN")
	key(KEY_E)
	await frames(.2)
	assert(a.location_id==w.LevelID and a.position.distance_to(Vector2(430,450))<1. and a.motion.elevation==0.)
	place(a,Vector2(420,440),0.)
	await frames(.1)
	key(KEY_E)
	await frames(.2)
	assert(a.location_id==ID)
	# Projected proximity on the wrong storey is not an entrance.
	place(a,Vector2(5490,555),28.)
	await frames(.1)
	assert(w.spatial.gate_near(ID,a.position,85.,28.).is_empty())
	assert(w.spatial.gate_near(ID,a.position,85.,52.).door=="QA_UPPER_RETURN")
	key(KEY_E)
	await frames(.15)
	assert(a.location_id==ID and a.motion.elevation==28.)
	# Even the same-height gate cannot be reached across a real gap.
	place(a,Vector2(5250,550),28.)
	await frames(.1)
	assert(w.spatial.gate_near(ID,a.position,85.,28.).door=="QA_LOWER_RETURN")
	assert(a.motion._support_exit(a.position,Vector2(5325,550),w._decks)<1.)
	key(KEY_E)
	await frames(.15)
	assert(a.location_id==ID and a.position.distance_to(Vector2(5250,550))<1.)
	place(a,Vector2(5350,550),28.)
	await frames(.1)
	key(KEY_E)
	await frames(.2)
	assert(a.location_id==w.LevelID)
	# Real physical ancient console: exact address uses default elevated entry,
	# not the named gate's summit or the base projection at height zero.
	place(a,w._entrance,0.)
	await frames(.15)
	key(KEY_E)
	await frames(.08)
	assert(w.ancient_console.eligible(),"QA authored ancient console")
	w.ancient_console.field.text_submitted.emit("TELEPORT "+ID)
	await frames(.2)
	assert(w.ancient_console.last_ok and not w.ancient_console.visible)
	assert(a.location_id==ID and a.position.distance_to(DEFAULT)<1. and a.motion.elevation==28.)
	# A physical console at an elevated authored point is only usable while
	# standing on its own floor, even if a higher footprint is close.
	place(a,Vector2(5540,585),52.)
	await frames(.1)
	assert(not w.ancient_console.reachable())
	place(a,Vector2(5490,585),28.)
	await frames(.1)
	key(KEY_E)
	assert(w.ancient_console.eligible())
	w.ancient_console.field.text_submitted.emit("SET TIME NIGHT")
	assert(w.ancient_console.last_ok)
	key(KEY_ESCAPE)
	await frames(.1)
	assert(not w.ancient_console.visible)
	# The usual death resolver recovers at the same real high default entry.
	place(a,SUMMIT,52.)
	await frames(.1)
	assert(w.player_life.fatal_contact(a)=="DEATH")
	await frames(.95)
	assert(w.actor==a and not w.player_life.active() and a.get_parameter("alive"))
	assert(a.location_id==ID and a.position.distance_to(DEFAULT)<1. and a.motion.elevation==28.)
	# Ordinary remote creature addressing shares the same resolver.
	assert(Travel.move_to_address(w,fox,ID,"summit"))
	assert(fox.position==SUMMIT and fox.motion.elevation==52.)
	assert(Travel.move_to_address(w,a,w.LevelID))
	place(a,Vector2(590,444),0.)
	w.cam.position_smoothing_enabled=false
	await frames(.15)
	w.cam.force_update_scroll()
	var door=w.luna_door
	var links=door.addresses
	assert(w.hud.activate_tool(door.ID))
	click_at(Vector2(668,455),0.)
	await frames(.9)
	assert(door.near_home() and not links.active())
	assert(w.hud.activate_tool("wand"))
	assert(w.access.set_wand_mode("DEVELOPER"))
	assert(links.set_target(links.ROOT,ID))
	key(KEY_E)
	assert(links.busy())
	await frames(1.4)
	assert(not links.busy() and a.location_id==ID and a.motion.elevation==28.)
	assert(links.ends.size()==1 and links.ends[0].height==28.)
	assert(links.nearest()==links.ends[0].id)
	var end_id:String=links.ends[0].id
	var end_point:Vector2=links.ends[0].point
	assert(w.save_meadow_profile())
	assert(Profile.load_scene(host,host.profile_path))
	await frames(.3)
	host=current_scene
	w=host.world
	a=w.actor
	links=w.luna_door.addresses
	assert(a.entity_id==actor_id and a.location_id==ID and a.motion.elevation==28.)
	assert(links.ends.size()==1 and links.ends[0].id==end_id and links.ends[0].height==28. and links.ends[0].point==end_point)
	assert(w.entities.get_entity(fox.entity_id if is_instance_valid(fox) else w.FOX_ID).motion.elevation==52.)
	assert(links.nearest()==end_id)
	key(KEY_E)
	await frames(.7)
	assert(a.location_id==w.LevelID and a.motion.elevation==0. and w.luna_door.near_home())
	print("MEADOWS ELEVATED ROUTES OK: exact heights, blocked entry, wrong floor and gap, terminal, death, fauna, portable door and profile ",hz," FPS ",root.size)
	host.queue_free()
	await process_frame
	quit()
