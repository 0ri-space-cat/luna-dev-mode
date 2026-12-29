extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Registry=preload("res://scripts/meadows/meadow_named_heroes.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Hero=preload("res://scripts/meadows/meadow_hero_locomotion.gd")
const Fall=preload("res://scripts/meadows/meadow_knockdown.gd")
var host:Node
var w:Node
var hz:=60
func _initialize():call_deferred("_test")
func ticks(n:int):
	for i in n:await physics_frame
	await process_frame
func file(art:Node)->String:return art._sprite.texture.resource_path
func test_direction(v:Node,face:StringName):
	var i:=Hero.FACES.find(face)
	var dir:=Vector2.from_angle(i*PI/4.)
	var expected:StringName=Hero.ALIASES.get(face,face)
	var mirror:=Hero.ALIASES.has(face)
	v.reset_air_pose(true)
	assert(v.step(Vector2.ZERO,dir,false,42.,1.2,1.))
	assert(file(v).ends_with("/chibi/jump/"+String(expected)+"-air.webp"),file(v))
	assert(v._sprite.flip_h==mirror and v.active_cel==-1 and v.registered_foot().distance_to(Vector2(0,-42.))<.01)
	assert(v.step(Vector2.ZERO,Vector2.ZERO,true,0.,1.2,1.,1./hz))
	assert(file(v).ends_with("/chibi/jump/"+String(expected)+"-crouch.webp") and v.registered_foot().length()<.01)
	var stopped:float=v._landing_remaining
	assert(v.step(Vector2.ZERO,Vector2.ZERO,true,0.,1.2,1.,0.))
	assert(is_equal_approx(v._landing_remaining,stopped))
	for n:int in ceili(hz*.2):assert(v.step(Vector2.ZERO,Vector2.ZERO,true,0.,1.2,1.,1./hz))
	assert(file(v).ends_with("/chibi/idle.webp") and v.registered_foot().length()<.01)
func test_run_direction(v:Node,face:StringName):
	var i:=Hero.FACES.find(face)
	var dir:=Vector2.from_angle(i*PI/4.)
	var expected:StringName=Hero.ALIASES.get(face,face)
	var seen:Dictionary={}
	v.reset_air_pose(true)
	for n in 40:
		assert(v.step(dir*4.,dir,true,0.,1.2,1.,1./hz,true))
		assert(file(v).contains("/chibi/run/"+String(expected)+"-"),file(v))
		assert(v._sprite.flip_h==Hero.ALIASES.has(face) and v.registered_foot().length()<.01)
		seen[v.active_cel]=true
	assert(seen.size()==4,str(seen))
	var held:=file(v)
	assert(v.step(Vector2.ZERO,Vector2.ZERO,true,0.,1.2,1.,0.,false))
	assert(file(v)==held,"stop must not change the visual sprint phase")
	assert(v.step(Vector2.ZERO,dir,true,0.,1.2,1.,1./hz,true))
	assert(file(v).ends_with("/chibi/idle.webp"),"blocked run cannot animate fictional steps")

func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://chibi_jump_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await ticks(12)
	w=host.world
	var id:String=Registry.base_id("chibi")
	var b:Node=w.spawn_named_hero("chibi",Vector2(680,440),0.,id)
	assert(is_instance_valid(b))
	assert(Travel._place(w,b,Vector2(680,440),0.,w._entity_location(Vector2(680,440))))
	b.walk_remaining=4.
	b.walk_heading=Vector2.ZERO
	await ticks(3)
	var v:Node=b.get_meta(&"named_hero_visual")
	# All 8 actual texture directions and mirrored pivots on the same real body.
	for face:StringName in Hero.FACES:
		test_direction(v,face)
		test_run_direction(v,face)
	v.step(Vector2.ZERO,Vector2.DOWN,true,0.)
	# Grounded→actual native jump, not a QA-only elevation or pose override.
	assert(b.motion.grounded)
	var before:Vector2=b.position
	b.jump()
	var saw_air:=false
	for i in hz:
		await physics_frame
		await process_frame
		if not b.motion.grounded and b.motion.elevation>1.:
			saw_air=true
			assert(file(v).contains("/chibi/jump/") and file(v).ends_with("-air.webp"))
			assert(v.registered_foot().distance_to(Vector2(0,-b.motion.elevation))<.02)
			break
	assert(saw_air,"native jump didn't start")
	assert(w.world_clock.set_pace_scale(0.))
	var altitude:float=b.motion.elevation
	await ticks(ceili(hz*.15))
	assert(is_equal_approx(b.motion.elevation,altitude) and file(v).ends_with("-air.webp"))
	var snapshot:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w),"",true,true))
	assert(w.restore_meadow_profile(snapshot))
	b=w.entities.get_entity(id)
	v=b.get_meta(&"named_hero_visual")
	await ticks(2)
	assert(is_equal_approx(b.motion.elevation,altitude) and file(v).ends_with("-air.webp"))
	assert(w.world_clock.set_pace_scale(1.))
	var saw_land:=false
	for i in hz*4:
		await physics_frame
		await process_frame
		if b.motion.grounded:
			assert(v.registered_foot().distance_to(Vector2(0,-b.motion.elevation))<.02)
			assert(file(v).ends_with("-crouch.webp"),file(v))
			saw_land=true
			break
	assert(saw_land and b.position.distance_to(before)<12.)
	assert(w.world_clock.set_pace_scale(0.))
	await ticks(ceili(hz*.2))
	assert(file(v).ends_with("-crouch.webp"))
	assert(w.world_clock.set_pace_scale(1.))
	await ticks(ceili(hz*.25))
	assert(file(v).ends_with("/chibi/idle.webp") and v.active_cel==-1)
	# Actual voluntary sprint in the same live scene, using existing body
	# sprint multiplier, without inventing motion inside the sprite class.
	assert(Travel._place(w,b,Vector2(490,475),0.,w._entity_location(Vector2(490,475))))
	b.walk_remaining=4.
	b.walk_heading=Vector2.RIGHT
	b.sprinting=true
	await ticks(2)
	var run_frames:Dictionary={}
	var run_start:Vector2=b.position
	for i in hz*2:
		await physics_frame
		await process_frame
		if file(v).contains("/chibi/run/"):run_frames[v.active_cel]=true
		if run_frames.size()==4:break
	assert(run_frames.size()==4 and b.position.distance_to(run_start)>20.,str([run_frames,b.position,run_start,file(v)]))
	assert(w.world_clock.set_pace_scale(0.))
	var stopped_file:=file(v)
	await ticks(ceili(hz*.15))
	assert(file(v)==stopped_file)
	assert(w.world_clock.set_pace_scale(1.))
	b.sprinting=false
	b.walk_heading=Vector2.ZERO
	b.walk_remaining=3.
	await ticks(5)
	assert(file(v).ends_with("/chibi/idle.webp"))
	# Chibi is a nonplayable named body. The new art is used by her
	# autonomous presentation, rather than only the retired avatar fixture.
	assert(b.try_fall_asleep(.25))
	await ticks(3)
	assert(v._last_displayed.has("lens_patch") and v._native_material.get_shader_parameter("profile_lens_closed"))
	await ticks(ceili(hz*.3))
	await ticks(3)
	assert(not v._last_displayed.has("lens_patch"))
	assert(Fall.start(b,1.))
	var seen_fall:Dictionary={}
	for i in hz*2:
		await physics_frame
		await process_frame
		if not Fall.active(b):break
		if file(v).contains("/chibi/knockdown/"):seen_fall[v.active_cel]=true
	assert(seen_fall.size()==4,str(seen_fall))
	await ticks(3)
	assert(file(v).ends_with("/chibi/idle.webp"))
	print("PASS Chibi illustrated motion: 30 cels, 8 directions, actual jump and sprint, registered foot, STOP and saved air, landing and idle ",hz," ",root.size)
	quit()
