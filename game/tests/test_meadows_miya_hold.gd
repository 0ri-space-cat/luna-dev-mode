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
	assert(not PlayerProfile.available(false).has("MIA"))
	host=Session.instantiate()
	host.profile_path="user://miya_hold_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	await frames(.25)
	w=host.world
	var actor:Node=w.actor
	assert(not w.restore_player_profile_key("MIA") and not w.restore_player_profile_key("LUNA_CHIBI"))
	assert(w.moon.configure_profile("LUNA_CHIBI"))
	var v:Node=w.moon._profile_visual
	assert(v.configure("miya"))
	w.player_profile.active="MIA" # isolated art fixture; never a public unlock or snapshot
	var held_doc:=Bank.read(Bank.ROOT+"miya/hold/manifest.json")
	assert(held_doc.frames.size()==83)
	for face:StringName in Hero.FACES:
		var canonical:StringName=Hero.ALIASES.get(face,face)
		var heading:=Vector2.from_angle(Hero.FACES.find(face)*PI/4.)
		v.reset_air_pose(true)
		var held:Dictionary=held_doc.frames[String(canonical)+"/idle"]
		assert(Bank.hold_frame(held,"miya",true) and not Bank.hold_frame(held,"ori",true))
		assert(v.step(Vector2.ZERO,heading,true,0.,1.15,1.,1./hz,false,true,false))
		assert_grip(v,held,face,0.)
		var watches:Dictionary={}
		for i in 48:
			assert(v.step(heading*3.,heading,true,0.,1.15,1.,1./hz,false,true,false))
			var phase:Dictionary=held_doc.frames[String(canonical)+"/walk-"+str(v.active_cel)]
			assert_grip(v,phase,face,0.)
			watches[v.active_cel]=true
		assert(watches.size()==Bank.read(Bank.ROOT+"manifest.json").heroes.miya.views[String(canonical)].walk.size(),str([face,watches]))
		var sprint:Dictionary={}
		for i in 50:
			assert(v.step(heading*4.,heading,true,0.,1.15,1.,1./hz,true,true,false))
			var phase:Dictionary=held_doc.frames[String(canonical)+"/run-"+str(v.active_cel)]
			assert_grip(v,phase,face,0.)
			sprint[v.active_cel]=true
		assert(sprint.size()==4)
		var frozen:=path(v)
		assert(v.step(Vector2.ZERO,Vector2.ZERO,true,0.,1.15,1.,0.,false,true,false) and path(v)==frozen)
		v.reset_air_pose(true)
		assert(v.step(Vector2.ZERO,heading,false,38.,1.15,1.,1./hz,false,true,false))
		assert_grip(v,held_doc.frames[String(canonical)+"/air"],face,38.)
		assert(v.step(Vector2.ZERO,heading,true,0.,1.15,1.,1./hz,false,true,false))
		assert_grip(v,held_doc.frames[String(canonical)+"/crouch"],face,0.)
		v.reset_air_pose(true)
		assert(v.step(Vector2.ZERO,heading,true,0.,1.15,1.,1./hz,false,false,false))
		assert(not v.registered_grip().is_finite())
		var strokes:Dictionary={}
		for i in 50:
			assert(v.step(heading*3.,heading,false,-27.,1.15,.91,1./hz,false,true,false,true,0.))
			var row:Dictionary=held_doc.frames[String(canonical)+"/swim-"+str(v.active_cel)]
			assert(Bank.hold_frame(row,"miya",true) and path(v).ends_with("/"+row.file) and v._sprite.flip_h==Hero.ALIASES.has(face))
			var contact:=Vector2(row.grip[0]-row.pivot[0],row.grip[1]-row.pivot[1])*float(row.unit)*1.15
			if Hero.ALIASES.has(face):contact.x=-contact.x
			contact.y=contact.y*.91+27.
			assert(v.registered_grip().distance_to(contact)<.035 and v.registered_foot().distance_to(Vector2(0.,27.))<.035)
			strokes[v.active_cel]=true
		assert(strokes.size()==4)
		var water_frozen:=path(v)
		assert(v.step(Vector2.ZERO,Vector2.ZERO,false,-27.,1.15,.91,0.,false,true,false,true,0.) and path(v)==water_frozen)
		var stroke_gait:float=v.gait_distance
		assert(v.step(Vector2.ZERO,Vector2.ZERO,false,-23.,1.15,.91,1./hz,false,true,false,true,1.) and v.gait_distance>stroke_gait)
		assert(v.step(Vector2.ZERO,heading,true,0.,1.15,1.,1./hz,false,true,false) and path(v).contains("/miya/hold/") and path(v).ends_with("-idle.webp"))
	# Real physical actor and equipped tool presentation with actual input.
	assert(w.hud.activate_tool("remote"))
	assert(place(actor,Vector2(490,475)))
	await frames(.15)
	w._present_equipped_art()
	assert(w.moon.has_hand_grip() and w._equipped_art.visible and path(v).contains("/miya/hold/"))
	assert(w._equipped_art.position.distance_to(w.moon.right_hand_grip())<30.)
	w.set_test_input(Vector2.RIGHT,true)
	await frames(.35)
	assert(path(v).contains("/miya/hold/") and path(v).contains("-run-") and w.moon.has_hand_grip(),path(v))
	w.set_test_input(Vector2.ZERO)
	await frames(.15)
	var frozen:=path(v)
	assert(w.world_clock.set_pace_scale(0.))
	await frames(.12)
	assert(path(v)==frozen)
	assert(w.world_clock.set_pace_scale(1.))
	w.player_profile.active="LUNA"
	assert(w.moon.configure_profile("LUNA"))
	assert(w.actor==actor and not w.restore_player_profile_key("MIA"))
	print("PASS Miya own 83 dry/water grip cels, eight directions and original per-direction step counts, registered grip/elevation, real remote and sprint, STOP, no public unlock ",hz," ",root.size)
	quit()
func assert_grip(v:Node,held:Dictionary,face:StringName,altitude:float)->void:
	assert(Bank.hold_frame(held,"miya",true) and path(v).ends_with("/"+held.file))
	var pin:=Vector2(held.grip[0]-held.pivot[0],held.grip[1]-held.pivot[1])*float(held.unit)*1.15
	if Hero.ALIASES.has(face):pin.x=-pin.x
	pin.y-=altitude
	assert(v.registered_grip().distance_to(pin)<.025 and v.registered_foot().distance_to(Vector2(0.,-altitude))<.025)
	assert(v._sprite.flip_h==Hero.ALIASES.has(face))
