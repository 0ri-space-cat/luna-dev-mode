extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Registry=preload("res://scripts/meadows/meadow_named_heroes.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Hero=preload("res://scripts/meadows/meadow_hero_locomotion.gd")
const Bank=preload("res://scripts/meadows/meadow_hero_pose_bank.gd")
const PlayerProfile=preload("res://scripts/meadows/meadow_player_profile.gd")
var host:Node
var w:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(seconds:float):
	for i in ceili(seconds*hz):await physics_frame
	await process_frame
func path(v:Node)->String:return v._sprite.texture.resource_path
func place(b:Node,p:Vector2)->bool:return Travel._place(w,b,p,0.,w._entity_location(p))
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	var doc:=Bank.motion_document("miya")
	var jump:=Bank.motion_group("miya",doc,"air",true)
	var run:=Bank.motion_group("miya",doc,"run",true)
	var swim:=Bank.motion_group("miya",doc,"swim",true)
	assert(jump.size()==10 and run.size()==20 and swim.size()==20,str([jump.size(),run.size(),swim.size()]))
	var damaged:=doc.duplicate(true)
	damaged.frames.erase("north/crouch")
	assert(Bank.motion_group("miya",damaged,"air").is_empty() and Bank.motion_group("miya",damaged,"run").size()==20)
	damaged=doc.duplicate(true)
	damaged.frames["east/run-0"].file="ori/run/east-0.webp"
	assert(Bank.motion_group("miya",damaged,"run").is_empty() and Bank.motion_group("miya",damaged,"air").size()==10)
	assert(not PlayerProfile.available(false).has("MIA"))
	host=Session.instantiate()
	host.profile_path="user://miya_motion_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	await frames(.25)
	w=host.world
	var id:=Registry.base_id("miya")
	var b:Node=w.spawn_named_hero("miya",Vector2(490,475),0.,id)
	assert(is_instance_valid(b) and place(b,Vector2(490,475)))
	b.walk_remaining=4.
	b.walk_heading=Vector2.ZERO
	await frames(.1)
	var v:Node=b.get_meta(&"named_hero_visual")
	assert(v.configure("ori"))
	assert(v.step(Vector2.ZERO,Vector2.DOWN,true,0.,1.,1.,1./hz,false,true,true))
	assert(v._last_displayed.has("lens_patch") and v.registered_grip().is_finite())
	assert(v.configure("miya"))
	assert(v.step(Vector2.ZERO,Vector2.DOWN,true,0.,1.,1.,1./hz))
	assert(path(v).contains("/miya/idle-") and not v.registered_grip().is_finite() and not v._last_displayed.has("lens_patch"))
	for face:StringName in Hero.FACES:
		var canonical:StringName=Hero.ALIASES.get(face,face)
		var heading:=Vector2.from_angle(Hero.FACES.find(face)*PI/4.)
		v.reset_air_pose(true)
		# The original original mixed-phase walking is intact.
		var walks:Dictionary={}
		for i in 48:
			assert(v.step(heading*3.,heading,true,0.,1.15,1.,1./hz,false))
			assert(path(v).contains("/miya/walk-") and v._sprite.flip_h==Hero.ALIASES.has(face))
			walks[v.active_cel]=true
		assert(walks.size()==Bank.read(Bank.ROOT+"manifest.json").heroes.miya.views[String(canonical)].walk.size(),str([face,walks]))
		v.reset_air_pose(true)
		assert(v.step(Vector2.ZERO,heading,false,38.,1.15,1.,1./hz))
		assert(path(v).ends_with("/miya/jump/"+String(canonical)+"-air.webp") and v._sprite.flip_h==Hero.ALIASES.has(face))
		assert(v.registered_foot().distance_to(Vector2(0,-38.))<.02)
		assert(v.step(Vector2.ZERO,Vector2.ZERO,true,0.,1.15,1.,1./hz))
		assert(path(v).ends_with("/miya/jump/"+String(canonical)+"-crouch.webp") and v.registered_foot().length()<.02)
		var hold:float=v._landing_remaining
		assert(v.step(Vector2.ZERO,Vector2.ZERO,true,0.,1.15,1.,0.))
		assert(is_equal_approx(v._landing_remaining,hold))
		v.reset_air_pose(true)
		var steps:Dictionary={}
		for i in 50:
			assert(v.step(heading*4.,heading,true,0.,1.15,1.,1./hz,true))
			assert(path(v).contains("/miya/run/"+String(canonical)+"-") and v.registered_foot().length()<.02)
			steps[v.active_cel]=true
		assert(steps.size()==4)
		var old:=path(v)
		assert(v.step(Vector2.ZERO,Vector2.ZERO,true,0.,1.15,1.,0.,false) and path(v)==old)
		assert(v.step(Vector2.ZERO,heading,true,0.,1.15,1.,1./hz,true) and path(v).contains("/miya/idle-"))
		# Independent actual swimming projection, no walking/jump substitution.
		v.reset_air_pose(true)
		var strokes:Dictionary={}
		for i in 50:
			assert(v.step(heading*3.,heading,false,-27.,1.15,.91,1./hz,false,false,false,true,0.))
			var row:Dictionary=swim[String(canonical)+"/swim-"+str(v.active_cel)]
			assert(path(v).ends_with("/"+row.file) and v._sprite.flip_h==Hero.ALIASES.has(face))
			assert(v.registered_foot().distance_to(Vector2(0.,27.))<.035 and not v.registered_grip().is_finite())
			strokes[v.active_cel]=true
		assert(strokes.size()==4)
		var still:=path(v)
		assert(v.step(Vector2.ZERO,Vector2.ZERO,false,-27.,1.15,.91,0.,false,false,false,true,0.) and path(v)==still)
		var vertical_gait:float=v.gait_distance
		assert(v.step(Vector2.ZERO,Vector2.ZERO,false,-23.,1.15,.91,1./hz,false,false,false,true,1.))
		assert(v.gait_distance>vertical_gait and path(v).contains("/miya/swim/"))
		assert(v.step(Vector2.ZERO,heading,true,0.,1.15,1.,1./hz) and path(v).contains("/miya/idle-"))
	b.walk_heading=Vector2.ZERO
	await frames(.05)
	assert(b.motion.grounded)
	b.jump()
	var air:=false
	for i in hz:
		await physics_frame
		await process_frame
		if not b.motion.grounded and b.motion.elevation>1.:
			air=true
			assert(path(v).contains("/miya/jump/") and path(v).ends_with("-air.webp"))
			assert(v.registered_foot().distance_to(Vector2(0,-b.motion.elevation))<.02)
			break
	assert(air)
	assert(w.world_clock.set_pace_scale(0.))
	var altitude:float=b.motion.elevation
	await frames(.12)
	assert(is_equal_approx(b.motion.elevation,altitude) and path(v).ends_with("-air.webp"))
	var snap:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w),"",true,true))
	assert(w.restore_meadow_profile(snap))
	b=w.entities.get_entity(id);v=b.get_meta(&"named_hero_visual")
	await frames(.04)
	assert(is_equal_approx(b.motion.elevation,altitude) and path(v).ends_with("-air.webp"))
	assert(w.world_clock.set_pace_scale(1.))
	var landed:=false
	for i in hz*4:
		await physics_frame
		await process_frame
		if b.motion.grounded:
			landed=true
			assert(path(v).ends_with("-crouch.webp") and v.registered_foot().distance_to(Vector2(0,-b.motion.elevation))<.02)
			break
	assert(landed)
	await frames(.2)
	assert(path(v).contains("/miya/idle-"))
	assert(place(b,Vector2(490,475)))
	b.walk_remaining=4.
	b.walk_heading=Vector2.RIGHT
	b.sprinting=true
	var start:Vector2=b.position
	var seen:Dictionary={}
	for i in hz*2:
		await physics_frame
		await process_frame
		if path(v).contains("/miya/run/"):seen[v.active_cel]=true
		if seen.size()==4:break
	assert(seen.size()==4 and b.position.distance_to(start)>10.)
	assert(w.world_clock.set_pace_scale(0.))
	var still:=path(v)
	await frames(.15)
	assert(path(v)==still)
	assert(w.world_clock.set_pace_scale(1.))
	b.sprinting=false
	b.walk_heading=Vector2.ZERO
	b.walk_remaining=3.
	await frames(.2)
	assert(path(v).contains("/miya/idle-"))
	assert(w.active_character_key()=="LUNA" and not w.restore_player_profile_key("MIA") and not w.restore_player_profile_key("LUNA_CHIBI"))
	print("PASS Miya own 50 running/air/swim cels, original mixed-phase walking unchanged, eight directions, real jump/run, STOP and saved air, no foreign cache or ordinary avatar ",hz," ",root.size)
	quit()
