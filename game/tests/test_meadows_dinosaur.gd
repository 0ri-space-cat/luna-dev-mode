extends SceneTree
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
const Dinosaur=preload("res://scripts/meadows/meadow_dinosaur_body.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const ID="QA_ANTIMEMETIC_DINOSAUR"
var world:Node
var catches:Array=[]
var fps:=60

func _initialize()->void:call_deferred("_test")
func frames(seconds:float)->void:
	for i in ceili(seconds*Engine.physics_ticks_per_second):await physics_frame
	await process_frame
func move(body:Node,point:Vector2)->void:
	body.position=point
	body.motion.reset_on_surface(point,0.)
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
func key(code:Key)->void:
	for down:bool in [true,false]:
		var event:=InputEventKey.new()
		event.keycode=code
		event.physical_keycode=code
		event.pressed=down
		world._input(event)
func _test()->void:
	fps=int(OS.get_environment("LUNA_MODULE_FPS"))
	if fps<=0:fps=60
	Engine.physics_ticks_per_second=fps
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	world=Entry.instantiate()
	world.authored_dinosaurs.assign([{"id":ID,"point":Vector2(815,410),"location":world.LevelID}])
	root.add_child(world)
	await frames(.12)
	var ecology=world.utility_artifacts.antimemetic
	var d:=world.entities.get_entity(ID) as Dinosaur
	assert(is_instance_valid(d) and d.record.category=="emot_giant" and d.get_parameter("alive"))
	assert(not d.visible and world._body_contacts._eligible(d))
	assert(not d.attention.pursuing)
	world.set_test_input(Vector2.ZERO)
	move(world.actor,Vector2(650,410))
	move(d,Vector2(815,410))
	d.set_parameter("behavior_mode","IDLE")
	await frames(.3)
	assert(not d.attention.pursuing and not d.visible)
	assert(ecology.awaken_sight_from_toffi())
	await frames(.1)
	assert(d.attention.pursuing and d.visible and d.attention.last_known.distance_to(world.actor.position)<1.)
	var initial:float=d.position.distance_to(world.actor.position)
	await frames(.75)
	print("pursuit distance ",initial," -> ",d.position.distance_to(world.actor.position))
	assert(d.position.distance_to(world.actor.position)<initial-10.)
	_eye_key(true)
	await frames(.12)
	assert(not d.attention.pursuing and not d.visible and not d.attention.last_known.is_finite())
	assert(world._body_contacts._eligible(d))
	var last:=d.position
	await frames(.7)
	assert(d.position.distance_to(last)<12.)
	_eye_key(false)
	await frames(.12)
	assert(d.attention.pursuing)
	# Opaque physical wall and separation stop the same attention channel.
	move(d,Vector2(815,410))
	world._walls.append({"bounds":Rect2(720,365,18,100),"height":250.0,"layer":1})
	await frames(.12)
	assert(not d.attention.pursuing and not d.visible)
	world._walls.pop_back()
	await frames(.12)
	assert(d.attention.pursuing)
	world.actor.set_parameter("see_invisible",false)
	await frames(.12)
	assert(not d.attention.pursuing and not d.visible)
	world.actor.set_parameter("see_invisible",true)
	await frames(.12)
	assert(d.attention.pursuing)
	# Real status and world pause prevent approach. Not a visual-only freeze.
	assert(world.pause_world.begin(world.Pause.EDITOR,world.layer,world.actor))
	last=d.position
	await frames(.4)
	assert(d.position.distance_to(last)<1.)
	world.pause_world.finish()
	await frames(.12)
	assert(world.world_clock.set_pace_scale(0.))
	await frames(.12)
	last=d.position
	await frames(.4)
	assert(d.position.distance_to(last)<1.)
	assert(world.world_clock.set_pace_scale(1.))
	await frames(.12)
	# Physical contact returns the same hero and has no effect with eyes closed.
	ecology.dinosaur_caught.connect(func(id,hero,outcome):catches.append([id,hero,outcome]))
	move(d,Vector2(900,415))
	# Occupy the exact entry; recovery must select another dry point.
	move(world._fox,world._entrance)
	world._fox.set_parameter("behavior_mode","IDLE")
	var gap:float=d.foot_radius()+world.actor.foot_radius()
	_eye_key(true)
	move(world.actor,d.position-Vector2(gap+.5,0))
	await frames(.4)
	assert(catches.is_empty())
	var hero=world.actor
	var identities=world.entities.list_ids()
	_eye_key(false)
	await frames(.25)
	print("catch events ",catches," hero ",hero.position)
	assert(catches.size()==1 and catches[0]==[ID,hero.entity_id,"DEATH"])
	assert(world.player_life.active() and hero.get_parameter("health")==0 and not hero.get_parameter("alive"))
	assert(not world.save_meadow_profile())
	await frames(.75)
	assert(not world.player_life.active() and hero.get_parameter("alive") and hero.get_parameter("health")==hero.get_parameter("max_health"))
	assert(world.actor==hero and world.entities.list_ids()==identities)
	assert(hero.position.distance_to(d.position)>290. and hero.get_world_location_id()==world.LevelID)
	assert(hero.position.distance_to(world._fox.position)>=hero.foot_radius()+world._fox.foot_radius()-1.)
	assert(not d.attention.pursuing)
	# Invisibility is independent of distance and the same body stays put
	# when the player is in a different registered space.
	assert(Travel.move_to_address(world,hero,"ET_DUPLICATION_LAKE_TEST"))
	await frames(.12)
	assert(not d.attention.pursuing and not d.visible)
	move(world._fox,Vector2(370,450))
	assert(Travel.move_to_address(world,hero,world.LevelID))
	await frames(.12)
	# Save/load recomputes attention rather than serializing a stale pursuit.
	var data:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(world),"",true,true))
	var path:="user://qa_dinosaur_%s_%s.json"%[fps,root.size.x]
	assert(Profile.write(world,path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path+".bak"))
	var restored=Entry.instantiate()
	restored.authored_dinosaurs=world.authored_dinosaurs.duplicate(true)
	root.add_child(restored)
	assert(restored.restore_meadow_profile(data))
	await frames(.12)
	var loaded:=restored.entities.get_entity(ID) as Dinosaur
	assert(is_instance_valid(loaded) and loaded.get_parameter("alive") and not loaded.attention.pursuing and not loaded.visible)
	assert(restored.entities.list_ids().count(ID)==1)
	# An older profile without the level-authored resident migrates once.
	var legacy:Dictionary=data.duplicate(true)
	legacy.world.entities=legacy.world.entities.filter(func(row):return row.id!=ID)
	legacy.erase("dinosaur_cooldowns")
	var older=Entry.instantiate()
	older.authored_dinosaurs.assign(world.authored_dinosaurs)
	root.add_child(older)
	assert(older.restore_meadow_profile(legacy))
	assert(older.entities.list_ids().count(ID)==1)
	assert(older.entities.get_entity(ID) is Dinosaur)
	older.queue_free()
	restored.queue_free()
	world.queue_free()
	await process_frame
	print("MEADOWS DINOSAUR OK")
	quit(0)

func _eye_key(down:bool)->void:
	var event:=InputEventKey.new()
	event.keycode=KEY_V
	event.physical_keycode=KEY_V
	event.pressed=down
	world._input(event)
