extends SceneTree
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Space=preload("res://scripts/meadows/meadow_spatial_catalog.gd")
const Router=preload("res://scripts/runtime2d/location_router_2d.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Fixture:="res://tests/fixtures/meadow_population_catalog.json"
const ID:="QA_SPATIAL_TEMPLATE"
const FOX:="LEVEL_QA_FOX"
const TURTLE:="LEVEL_QA_TURTLE"
const DONUT:="LEVEL_QA_DONUT"
const POTION:="LEVEL_QA_POTION"
var host:Node
var w:Node
var hz:=60

func _initialize():call_deferred("_test")

func frames(seconds:float):
	for i in ceili(seconds*hz):await physics_frame
	await process_frame

func place(b:Node,p:Vector2):
	b.position=p
	b.motion.reset_on_surface(p,0.)
	b.velocity=Vector2.ZERO
	b._impulse_velocity=Vector2.ZERO
	b._sync_projection()

func key(code:Key):
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=code
		e.physical_keycode=code
		e.pressed=down
		w._input(e)

func mouse(p:Vector2,down:bool):
	var e:=InputEventMouseButton.new()
	e.position=p
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=down
	w._input(e)

func drag(source:Vector2,target:Vector2):
	mouse(source,true)
	var travel:=InputEventMouseMotion.new()
	travel.position=target
	travel.button_mask=MOUSE_BUTTON_MASK_LEFT
	w._input(travel)
	mouse(target,false)

func invalid_catalogs():
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Fixture))
	var router:=Router.new()
	var space:=Space.new()
	assert(router.import_catalog(data) and space.import_catalog(data,router))
	var baseline:Dictionary=space.population.duplicate(true)
	var geometry:Dictionary=space.regions.duplicate()
	for kind in ["bad_form","reserved_id","duplicate_id","wet","edge","entry","gate","overlap","wrong_field","path_water","path_cross_water","fox_path","legacy","pocket","budget"]:
		var bad:Dictionary=data.duplicate(true)
		var rows:Array=bad.locations.back().entities
		match kind:
			"bad_form":rows[0].form="unmounted_dragon"
			"reserved_id":rows[0].id="DEV_ELEVATION_ACTOR"
			"duplicate_id":rows[1].id=rows[0].id
			"wet":rows[0].point=[5450,380]
			"edge":rows[0].point=[4881,286]
			"entry":rows[0].point=[5102,480]
			"gate":rows[0].point=[5161,480]
			"overlap":rows[1].point=rows[0].point
			"wrong_field":rows[0].modules=["FLY"]
			"path_water":rows[1].patrol=[[5450,380]]
			"path_cross_water":
				rows[1].point=[5360,400]
				rows[1].patrol=[[5580,400]]
			"fox_path":rows[0].patrol=[[5600,580]]
			"legacy":bad.locations[0].entities=[rows[0].duplicate(true)]
			"pocket":bad.locations[2].entities=[rows[0].duplicate(true)]
			"budget":
				rows.clear()
				for i in 13:rows.append({"id":"LEVEL_MANY_%d"%i,"form":"donut","point":[5200+float(i%7)*75,520+float(i/7)*70]})
		if kind in ["legacy","pocket"]:rows.remove_at(0)
		var ok:=router.import_catalog(bad)
		assert(not ok or not space.import_catalog(bad,router),kind)
		assert(space.population==baseline and space.regions==geometry,kind)
	# Real valid catalog still imports after every rejected candidate.
	assert(router.import_catalog(data) and space.import_catalog(data,router))
	assert(space.population==baseline)

func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	invalid_catalogs()
	var normal=Entry.instantiate()
	root.add_child(normal)
	assert(normal.spatial.population.is_empty() and normal.entities.get_entity(FOX)==null)
	normal.queue_free()
	await process_frame
	host=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://population_%d_%d.json"%[hz,root.size.x]
	host.display_path="user://population_display_%d_%d.cfg"%[hz,root.size.x]
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	assert(w.spatial.population.size()==4)
	var fox=w.entities.get_entity(FOX)
	var turtle=w.entities.get_entity(TURTLE)
	var donut=w.entities.get_entity(DONUT)
	var potion=w.entities.get_entity(POTION)
	for body in [fox,turtle,donut,potion]:
		assert(is_instance_valid(body) and body.location_id==ID and body.motion.grounded and not body.stowed)
		assert(w.entities.list_ids().count(body.entity_id)==1)
	assert(fox.record.category=="fox" and turtle.record.category=="turtle")
	assert(w._visual_for_target(FOX).texture!=null and w._visual_for_target(TURTLE).texture!=null)
	assert(fox in w.fire.bodies and turtle in w.fire.bodies)
	assert(fox.get_meta("meadow_ground_contact").texture!=null)
	assert(donut.get_meta("loose_art").texture!=null and potion.food_effects.size()>0)
	assert(w._inventory_bodies[DONUT]==donut and w._consumables[POTION]==potion.record)
	assert(w._ambient_patrols[TURTLE].path.size()==3)
	var fox_start:Vector2=fox.position
	var turtle_start:Vector2=turtle.position
	await frames(2.4)
	assert(fox.position.distance_to(fox_start)>3 and turtle.position.distance_to(turtle_start)>3)
	assert(fox.set_parameter("ai_enabled",false) and fox.set_parameter("control_source","NONE"))
	assert(turtle.set_parameter("ai_enabled",false) and turtle.set_parameter("control_source","NONE"))
	assert(turtle.set_parameter("mass",3.0))
	# Normal authored entrance and real user-facing bag/consumable paths.
	place(w.actor,Vector2(420,440))
	await frames(.15)
	key(KEY_E)
	await frames(.25)
	assert(w.actor.location_id==ID)
	assert(w.hud.activate_tool("camera"))
	key(KEY_Q)
	w.cam.position_smoothing_enabled=false
	place(w.actor,donut.position+Vector2(-40,-25))
	await frames(.15)
	w.cam.force_update_scroll()
	w.hud.bag_open=true
	await frames(.1)
	var empty:int=w.backpack.items.find("")
	assert(empty>=0)
	var grab:Vector2=donut.get_meta("loose_art").get_global_transform_with_canvas().origin
	drag(grab,w.hud.slot_visual_rect(empty).get_center())
	assert(donut.stowed and w.backpack.items[empty]==DONUT)
	# Consume the actual item, not merely hide it: no resurrection at reload.
	assert(w._consume_meadow_portion(donut,empty))
	await frames(.1)
	assert(w.entities.get_entity(DONUT)==null and w.backpack.items[empty].is_empty())
	place(w.actor,potion.position+Vector2(-40,-25))
	await frames(.15)
	w.cam.force_update_scroll()
	grab=potion.get_meta("loose_art").get_global_transform_with_canvas().origin
	drag(grab,w.hud.slot_visual_rect(empty).get_center())
	assert(potion.stowed and w.backpack.items[empty]==POTION)
	w.hud.bag_open=false
	assert(Travel.move_to_address(w,fox,w.LevelID))
	var original_count:int=w.entities.count_live()
	assert(w.save_meadow_profile())
	assert(Profile.load_scene(host,host.profile_path))
	await frames(.3)
	host=current_scene
	w=host.world
	assert(w.entities.count_live()==original_count)
	assert(w.entities.get_entity(DONUT)==null)
	assert(w.entities.get_entity(POTION).stowed and w.backpack.items.count(POTION)==1)
	assert(w.entities.get_entity(FOX).location_id==w.LevelID)
	turtle=w.entities.get_entity(TURTLE)
	assert(turtle.location_id==ID and is_equal_approx(turtle.get_parameter("mass"),3.0))
	assert(w._ambient_patrols[TURTLE].path==w.spatial.population[TURTLE].path)
	assert(w._visual_for_target(FOX).texture!=null and w._visual_for_target(TURTLE).texture!=null)
	assert(w.entities.list_ids().count(POTION)==1 and w.entities.list_ids().count(TURTLE)==1)
	print("MEADOWS AUTHORED POPULATION OK: validated stable placements, real AI/art, item pickup/consumption, migration, profile preserves absences ",hz," FPS ",root.size)
	host.queue_free()
	await process_frame
	quit()
