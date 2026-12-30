extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Registry=preload("res://scripts/meadows/meadow_named_heroes.gd")
const Pairs=preload("res://scripts/meadows/meadow_named_hero_pairs.gd")
const Hero=preload("res://scripts/meadows/meadow_named_hero_body.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
var host:Node
var w:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(seconds:float):
	for i in ceili(seconds*hz):await physics_frame
	await process_frame
func place(b:Node,p:Vector2):
	assert(Travel._place(w,b,p,0.,w._entity_location(p)),str([b.entity_id,p]))
func make(slot:int,p:Vector2,size_value:float)->String:
	var id:=Registry.base_id("toffi") if slot==0 else Registry.copy_id("toffi",slot)
	var b:Hero=w.spawn_named_hero("toffi",p,0.,id) as Hero
	assert(is_instance_valid(b),str([slot,p]))
	assert(b.set_parameter("size",size_value))
	b.walk_remaining=3.
	b.walk_heading=Vector2.ZERO
	return id
func body(id:String)->Hero:return w.entities.get_entity(id) as Hero
func stage()->Dictionary:return w.named_hero_pairs.snapshot(w)
func row_for(id:String)->Dictionary:
	for row:Dictionary in w.named_hero_pairs.active:
		if id in [row.a,row.b]:return row
	return {}
func art(id:String)->Node:return body(id).get_meta(&"named_hero_visual")
func paw_x(id:String,high:bool)->float:
	var sprite:Sprite2D=art(id)._sprite
	var x:=323. if high else 308.
	if sprite.flip_h:x=432.-x
	return sprite.to_global(Vector2(x,202. if high else 260.)).x
func assert_hug(a:String,b:String,expected_high:String)->bool:
	var high:=expected_high
	var low:=b if high==a else a
	assert(body(high).meeting_pose=="hug_high" and body(low).meeting_pose=="hug_low")
	assert(art(high)._sprite.texture.resource_path.ends_with("/encounter/hug_high.webp") and art(low)._sprite.texture.resource_path.ends_with("/encounter/hug_low.webp"))
	assert(art(a)._sprite.flip_h!=art(b)._sprite.flip_h and body(a).meeting_face.dot(body(b).meeting_face)<-.99)
	assert(art(a).registered_foot().distance_to(Vector2(0,-body(a).motion.elevation))<.01 and art(b).registered_foot().distance_to(Vector2(0,-body(b).motion.elevation))<.01)
	assert(absf(body(a).position.distance_to(body(b).position)-27.*Pairs.Bank.stature("toffi")*(body(a).body_size+body(b).body_size))<5.)
	# Near paws reach the physical partner's torso at this registered canvas,
	# not empty space at a fabricated shared position.
	assert(absf(paw_x(high,true)-body(low).global_position.x)<20.*body(low).body_size,str([paw_x(high,true),body(low).position]))
	assert(absf(paw_x(low,false)-body(high).global_position.x)<20.*body(high).body_size,str([paw_x(low,false),body(high).position]))
	assert(body(a).get_parameter("ai_enabled") and body(b).get_parameter("ai_enabled"))
	return true
func wait_meet(a:String)->bool:
	for i in hz*5:
		if row_for(a).get("phase")=="MEET":break
		await physics_frame
	await process_frame
	return row_for(a).get("phase")=="MEET"
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://toffi_hug_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.25)
	w=host.world
	place(w.actor,Vector2(230,440))
	place(w._fox,Vector2(540,575))
	assert(w._fox.set_parameter("ai_enabled",false))
	# High arm is assigned to the smaller actual body, not the oldest ID.
	var a:=make(0,Vector2(350,415),1.15)
	var b:=make(1,Vector2(500,415),.85)
	var pre_a:=body(a).position
	var pre_b:=body(b).position
	assert(await wait_meet(a),str(stage()))
	assert(row_for(a).high==b and body(a).position.x>pre_a.x and body(b).position.x<pre_b.x)
	assert(body(a).meeting_pose=="open" and body(b).meeting_pose=="open")
	assert(art(a)._sprite.texture.resource_path.ends_with("/encounter/open.webp"))
	await frames(.4)
	assert(assert_hug(a,b,b))
	assert(w.world_clock.set_pace_scale(0.))
	var stop:Dictionary=stage()
	var pos:=body(a).position
	await frames(.5)
	assert(stage()==stop and body(a).position==pos and body(a).meeting_pose=="hug_low")
	var saved:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w),"",true,true))
	var forged:=saved.duplicate(true)
	forged.world.named_hero_pairs.active[0].high="MEADOWS_NAMED_TOFFI_COPY_099"
	assert(not w.restore_meadow_profile(forged))
	assert(stage()==stop and body(a).position==pos)
	# An old revision-zero rehearsal is a valid old save, but must never
	# replay as a pretend real hug or consume the newly illustrated scene.
	var old:=saved.duplicate(true)
	old.world.named_hero_pairs.active[0].revision=0
	old.world.named_hero_pairs.active[0].remaining=.8
	old.world.named_hero_pairs.active[0].erase("high")
	assert(w.restore_meadow_profile(old) and row_for(a).is_empty() and not body(a).meeting_hold)
	assert(w.restore_meadow_profile(saved))
	assert(row_for(a).high==b and body(b).meeting_pose=="hug_high")
	await frames(.08)
	assert(assert_hug(a,b,b))
	assert(w.world_clock.set_pace_scale(1.))
	# Existing body forces may interrupt contact; no static joint locks or
	# teleporting the two actors back into alignment.
	assert(body(b).apply_impulse(Vector2(200.,0.)))
	await frames(.22)
	assert(row_for(a).is_empty() and not body(a).meeting_hold and not body(b).meeting_hold and not w.named_hero_pairs.completed.has(a),str(stage()))
	assert(w.named_hero_pairs.retry.has(a) and w.named_hero_pairs.retry.has(b))
	# Let the genuine world-clock retry expire, then bring the existing two
	# bodies together via normal movement on safe meadow support.
	place(body(a),Vector2(350,415))
	place(body(b),Vector2(500,415))
	body(a).walk_heading=Vector2.ZERO
	body(b).walk_heading=Vector2.ZERO
	body(a).walk_remaining=3.
	body(b).walk_remaining=3.
	await frames(2.2)
	assert(await wait_meet(a),str(stage()))
	await frames(.4)
	assert(assert_hug(a,b,b))
	var retreated:=false
	for i in hz*5:
		await physics_frame
		if row_for(a).get("phase")=="UNHUG" and body(a).position.distance_to(body(b).position)>65.:retreated=true
		if w.named_hero_pairs.completed.has(a):break
	assert(retreated and w.named_hero_pairs.completed.has(a) and w.named_hero_pairs.completed.has(b),str(stage()))
	assert(not body(a).meeting_hold and not body(b).meeting_hold)
	# Wildly different heights do not fake airborne hands. Both remain free
	# and can meet once a legal physical size change brings them into range.
	var c:=make(2,Vector2(690,420),.6)
	var d:=make(3,Vector2(820,420),1.4)
	await frames(.8)
	assert(row_for(c).is_empty() and row_for(d).is_empty() and not w.named_hero_pairs.completed.has(c))
	assert(body(d).set_parameter("size",.85))
	assert(await wait_meet(c),str(stage()))
	await frames(.4)
	assert(assert_hug(c,d,c))
	print("PASS Toffi self-hug: actual complementary cels, unequal heights, anchored paws, stop, old/rejected/current save, physical interruption/retry, deliberate release and size compatibility ",hz," ",root.size)
	quit()
