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
	var doc:=Bank.motion_document("ori")
	var jump:=Bank.motion_group("ori",doc,"air",true)
	var run:=Bank.motion_group("ori",doc,"run",true)
	var swim:=Bank.motion_group("ori",doc,"swim",true)
	assert(jump.size()==10 and run.size()==20 and swim.size()==20,str([jump.size(),run.size(),swim.size()]))
	var damaged:=doc.duplicate(true)
	damaged.frames.erase("north/crouch")
	assert(Bank.motion_group("ori",damaged,"air").is_empty() and Bank.motion_group("ori",damaged,"run").size()==20)
	damaged=doc.duplicate(true)
	damaged.frames["east/run-0"].file="chibi/run/east-0.webp"
	assert(Bank.motion_group("ori",damaged,"run").is_empty() and Bank.motion_group("ori",damaged,"air").size()==10)
	assert(not Bank.ready_profile("ORI") and not Bank.ready_profile("LUNA_CHIBI") and not PlayerProfile.available(true).has("ORI"))
	var missing:=Bank.missing_profile_banks("ORI")
	assert(not missing.has("air") and not missing.has("run") and not missing.has("swim") and not missing.has("hold") and missing.has("integration"))
	host=Session.instantiate()
	host.profile_path="user://main_hero_motion_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	await frames(.25)
	w=host.world
	var id:=Registry.base_id("ori")
	var b:Node=w.spawn_named_hero("ori",Vector2(490,475),0.,id)
	assert(is_instance_valid(b) and place(b,Vector2(490,475)))
	b.walk_remaining=4.
	b.walk_heading=Vector2.ZERO
	await frames(.1)
	var v:Node=b.get_meta(&"named_hero_visual")
	# Presentation uses named registrations rather than a Chibi or Luna
	# silhouette. Test the actual visual's reconfiguration cache too.
	assert(v.configure("chibi"))
	assert(v.step(Vector2.ZERO,Vector2.DOWN,true,0.,1.,1.,1./hz,false,true,true))
	assert(v._last_displayed.has("lens_patch") and v.registered_grip().is_finite())
	assert(v.configure("ori"))
	assert(v.step(Vector2.ZERO,Vector2.DOWN,true,0.,1.,1.,1./hz,false,true,true))
	assert(path(v).ends_with("/ori/hold/south-idle.webp") and (not v._last_displayed.has("lens_patch") or v._lens_bank.has(Bank._eye_key(Bank.read(Bank.ROOT+"ori/hold/manifest.json").frames["south/idle"]))) and v.registered_grip().is_finite())
	var held_doc:=Bank.read(Bank.ROOT+"ori/hold/manifest.json")
	assert(held_doc.frames.size()==75)
	for face:StringName in Hero.FACES:
		var canonical:StringName=Hero.ALIASES.get(face,face)
		var heading:=Vector2.from_angle(Hero.FACES.find(face)*PI/4.)
		v.reset_air_pose(true)
		var held:Dictionary=held_doc.frames[String(canonical)+"/idle"]
		assert(Bank.hold_frame(held,"ori",true))
		assert(not Bank.hold_frame(held,"chibi",true))
		assert(v.step(Vector2.ZERO,heading,true,0.,1.15,1.,1./hz,false,true,false))
		var grip:=Vector2(held.grip[0]-held.pivot[0],held.grip[1]-held.pivot[1])*float(held.unit)*1.15
		if Hero.ALIASES.has(face):grip.x=-grip.x
		assert(path(v).ends_with("/"+held.file) and v.registered_grip().distance_to(grip)<.02)
		assert(v.registered_foot().length()<.02)
		var held_seen:Dictionary={}
		for i in 48:
			assert(v.step(heading*3.,heading,true,0.,1.15,1.,1./hz,false,true,false))
			var phase:Dictionary=held_doc.frames[String(canonical)+"/walk-"+str(v.active_cel)]
			assert(Bank.hold_frame(phase,"ori",true))
			assert(path(v).ends_with("/"+phase.file))
			var walk_grip:=Vector2(phase.grip[0]-phase.pivot[0],phase.grip[1]-phase.pivot[1])*float(phase.unit)*1.15
			if Hero.ALIASES.has(face):walk_grip.x=-walk_grip.x
			assert(v.registered_grip().distance_to(walk_grip)<.02)
			assert(v.registered_foot().length()<.02 and not v._last_displayed.has("lens_patch"))
			held_seen[v.active_cel]=true
		assert(held_seen.size()==4,str([face,held_seen]))
		var held_run_seen:Dictionary={}
		for i in 50:
			assert(v.step(heading*4.,heading,true,0.,1.15,1.,1./hz,true,true,false))
			var phase:Dictionary=held_doc.frames[String(canonical)+"/run-"+str(v.active_cel)]
			assert(Bank.hold_frame(phase,"ori",true) and path(v).ends_with("/"+phase.file))
			var run_grip:=Vector2(phase.grip[0]-phase.pivot[0],phase.grip[1]-phase.pivot[1])*float(phase.unit)*1.15
			if Hero.ALIASES.has(face):run_grip.x=-run_grip.x
			assert(v.registered_grip().distance_to(run_grip)<.02)
			assert(v.registered_foot().length()<.02)
			held_run_seen[v.active_cel]=true
		assert(held_run_seen.size()==4)
		var held_running:=path(v)
		assert(v.step(Vector2.ZERO,Vector2.ZERO,true,0.,1.15,1.,0.,false,true,false) and path(v)==held_running)
		v.reset_air_pose(true)
		assert(v.step(Vector2.ZERO,heading,true,0.,1.15,1.,1./hz,false,false,false))
		assert(path(v).contains("/ori/idle-") and not v.registered_grip().is_finite())
		# Held airborne and landing cels use the same physics, with the
		# handle registered to that actual drawn hand instead of idle.
		for phase_name:String in ["air","crouch"]:
			var altitude_test:=38. if phase_name=="air" else 0.
			assert(v.step(Vector2.ZERO,heading,phase_name=="crouch",altitude_test,1.15,1.,1./hz,false,true,false))
			var held_air:Dictionary=held_doc.frames[String(canonical)+"/"+phase_name]
			assert(Bank.hold_frame(held_air,"ori",true) and path(v).ends_with("/"+held_air.file))
			var air_grip:=Vector2(held_air.grip[0]-held_air.pivot[0],held_air.grip[1]-held_air.pivot[1])*float(held_air.unit)*1.15
			if Hero.ALIASES.has(face):air_grip.x=-air_grip.x
			air_grip.y-=altitude_test
			assert(v.registered_grip().distance_to(air_grip)<.02)
			assert(v.registered_foot().distance_to(Vector2(0.,-altitude_test))<.02)
		var held_land:=path(v)
		assert(v.step(Vector2.ZERO,Vector2.ZERO,true,0.,1.15,1.,0.,false,true,false) and path(v)==held_land)
		v.reset_air_pose(true)
		assert(v.step(Vector2.ZERO,heading,false,38.,1.15,1.,1./hz))
		assert(path(v).ends_with("/ori/jump/"+String(canonical)+"-air.webp") and v._sprite.flip_h==Hero.ALIASES.has(face))
		assert(v.registered_foot().distance_to(Vector2(0,-38.))<.02)
		assert(v.step(Vector2.ZERO,Vector2.ZERO,true,0.,1.15,1.,1./hz))
		assert(path(v).ends_with("/ori/jump/"+String(canonical)+"-crouch.webp") and v.registered_foot().length()<.02)
		var hold:float=v._landing_remaining
		assert(v.step(Vector2.ZERO,Vector2.ZERO,true,0.,1.15,1.,0.))
		assert(is_equal_approx(v._landing_remaining,hold))
		v.reset_air_pose(true)
		var seen:Dictionary={}
		for i in 50:
			assert(v.step(heading*4.,heading,true,0.,1.15,1.,1./hz,true))
			assert(path(v).contains("/ori/run/"+String(canonical)+"-") and v.registered_foot().length()<.02)
			seen[v.active_cel]=true
		assert(seen.size()==4)
		var old:=path(v)
		assert(v.step(Vector2.ZERO,Vector2.ZERO,true,0.,1.15,1.,0.,false) and path(v)==old)
		assert(v.step(Vector2.ZERO,heading,true,0.,1.15,1.,1./hz,true) and path(v).contains("/ori/idle-"))
	# All true swimming directions use their own strokes, including actual
	# vertical-only progress, never a false airborne or dry walking pose.
	for face:StringName in Hero.FACES:
		var canonical:StringName=Hero.ALIASES.get(face,face)
		var heading:=Vector2.from_angle(Hero.FACES.find(face)*PI/4.)
		for holding:bool in [false,true]:
			v.reset_air_pose(true)
			var strokes:Dictionary={}
			for i in 50:
				assert(v.step(heading*3.,heading,false,-27.,1.15,.91,1./hz,false,holding,false,true,0.))
				var row:Dictionary=(held_doc.frames if holding else swim)[String(canonical)+"/swim-"+str(v.active_cel)]
				assert(path(v).ends_with("/"+row.file) and v._sprite.flip_h==Hero.ALIASES.has(face))
				assert(v.registered_foot().distance_to(Vector2(0.,27.))<.035)
				if holding:
					var contact:=Vector2(row.grip[0]-row.pivot[0],row.grip[1]-row.pivot[1])*float(row.unit)*1.15
					if Hero.ALIASES.has(face):contact.x=-contact.x
					contact.y=contact.y*.91+27.
					assert(v.registered_grip().distance_to(contact)<.035)
				else:assert(not v.registered_grip().is_finite())
				strokes[v.active_cel]=true
			assert(strokes.size()==4)
			var phase:float=v.gait_distance
			var frozen:=path(v)
			assert(v.step(Vector2.ZERO,Vector2.ZERO,false,-27.,1.15,.91,0.,false,holding,false,true,1.) and path(v)==frozen)
			# Passive displacement in the current or opposed drive does
			# not animate a voluntary stroke. Real vertical drive does.
			assert(v.step(Vector2.LEFT*4.,Vector2.ZERO,false,-28.,1.15,.91,1./hz,false,holding,false,true,1.))
			assert(is_equal_approx(v.gait_distance,phase))
			assert(v.step(Vector2.ZERO,Vector2.ZERO,false,-25.,1.15,.91,1./hz,false,holding,false,true,1.))
			assert(not is_equal_approx(v.gait_distance,phase))
			assert(v.step(Vector2.ZERO,heading,true,0.,1.15,.91,1./hz,false,false,false,false))
			assert(path(v).contains("/ori/idle-"))
	b.walk_remaining=4.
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
			assert(path(v).contains("/ori/jump/") and path(v).ends_with("-air.webp"))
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
	assert(path(v).contains("/ori/idle-"))
	assert(place(b,Vector2(490,475)))
	b.walk_remaining=4.
	b.walk_heading=Vector2.RIGHT
	b.sprinting=true
	var start:Vector2=b.position
	var seen:Dictionary={}
	for i in hz*2:
		await physics_frame
		await process_frame
		if path(v).contains("/ori/run/"):seen[v.active_cel]=true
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
	assert(path(v).contains("/ori/idle-"))
	assert(w.active_character_key()=="LUNA" and not w.restore_player_profile_key("ORI") and not w.restore_player_profile_key("LUNA_CHIBI"))
	print("PASS main hero bank: Ori 50 motion plus 75 grip cels, eight mirrored directions, real jump/run, STOP and saved air, strict QA profile gate, no foreign pose/cache ",hz," ",root.size)
	quit()
