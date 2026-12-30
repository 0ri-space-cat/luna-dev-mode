extends "res://tests/test_meadows_luna_air_cast.gd"
## Real F6 bodies, identical source art for NPC and avatar, registered feet,
## and a single immutable relative stature independent of hacked SIZE.
const Registry=preload("res://scripts/meadows/meadow_named_heroes.gd")
const Bank=preload("res://scripts/meadows/meadow_hero_pose_bank.gd")
const HeroArt=preload("res://scripts/meadows/meadow_hero_locomotion.gd")
var proof_dir:=""
func capture(name:String):
	if proof_dir.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame
	await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	assert(im.save_png(proof_dir.path_join(name+".png"))==OK)
func check_registered(v:Node,size:float,elevation:float):
	assert(v._sprite.visible and v._sprite.texture.resource_path.begins_with(Bank.ROOT+v.hero_key+"/"))
	assert(v.registered_foot().distance_to(Vector2(0.,-elevation))<.02)
	assert(is_equal_approx(v._last_displayed.unit,v._last_displayed.base_unit*size))
	assert(is_equal_approx(v._sprite.scale.x,v._sprite.scale.y))
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	proof_dir=OS.get_environment("LUNA_STATURE_PROOF")
	if not proof_dir.is_empty():DirAccess.make_dir_recursive_absolute(proof_dir)
	host=Session.instantiate()
	host.profile_path="user://hero_stature_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	await frames(.3)
	w=host.world
	w.cam.position_smoothing_enabled=false
	assert(w._fox.set_parameter("behavior_mode","IDLE") and w._fox.set_parameter("ai_enabled",false))
	place(w._fox,Vector2(855,585))
	place(w.actor,Vector2(710,490))
	await frames(.1)
	var variant:=HeroArt.new()
	w.actor.add_child(variant)
	var bodies:Dictionary={}
	for k:String in Registry.NAMES:
		var b:Node=w.spawn_named_hero(k,Vector2(635,490),0.)
		# Spawn positions must be individually clear; use existing authored
		# sandbox placement when building the actual roster.
		if not is_instance_valid(b):
			for p:Vector2 in [Vector2(700,400),Vector2(800,400),Vector2(900,400),Vector2(1000,400),Vector2(600,415),Vector2(450,485),Vector2(400,575)]:
				b=w.spawn_named_hero(k,p,0.)
				if is_instance_valid(b):break
		assert(is_instance_valid(b),k)
		bodies[k]=b
		b.walk_heading=Vector2.ZERO;b.walk_remaining=4.
		var v:Node=b.get_meta(&"named_hero_visual")
		assert(variant.configure(k))
		for face:StringName in HeroArt.OWN_FACES:
			var row:Dictionary=v._hero.views[String(face)]
			v.step(Vector2.ZERO,Vector2.from_angle(HeroArt.FACES.find(face)*PI/4.),true,0.,1.,1.)
			variant.step(Vector2.ZERO,Vector2.from_angle(HeroArt.FACES.find(face)*PI/4.),true,0.,1.,1.)
			check_registered(v,1.,0.);check_registered(variant,1.,0.)
			assert(is_equal_approx(v._last_displayed.unit,Bank.world_unit(k,row.idle.unit)))
			assert(v._last_displayed==variant._last_displayed)
			for factor:float in [.7,1.3]:
				v.step(Vector2.from_angle(HeroArt.FACES.find(face)*PI/4.)*2.,Vector2.from_angle(HeroArt.FACES.find(face)*PI/4.),true,0.,factor,1.)
				check_registered(v,factor,0.)
		assert(is_equal_approx(b.body_size,1.))
		# Park away from the focused lineup; no persistent state mutated.
		place(b,Vector2(350.+float(bodies.size())*65.,410.))
	variant.hide()
	assert(Bank.stature("toffi")>Bank.stature("miya") and Bank.stature("chibi")==1.)
	# Matched floor, full illustrations, not pasted sprites. Two groups on
	# the same clear central meadow, Luna remains real player in each.
	w.moon.direction=&"south"
	for group:Array in [["ori","toffi","miya"],["leya","yuki","oni","chibi"]]:
		for k:String in bodies:place(bodies[k],Vector2(325.+float(Registry.NAMES.keys().find(k))*70.,390.))
		place(w.actor,Vector2(710,490))
		aim(Vector2(50,545))
		for i in group.size():
			var b:Node=bodies[group[i]]
			place(b,Vector2([610.,810.,915.,1010.][i],490.))
			b.walk_remaining=4.;b.walk_heading=Vector2.ZERO
			b.direction=Vector2.ZERO
			var v:Node=b.get_meta(&"named_hero_visual")
			v.reset_air_pose(true)
			v.step(Vector2.ZERO,Vector2.DOWN,true,0.,1.,1.)
		await frames(.24)
		for k:String in group:assert(bodies[k].motion.grounded,str([k,bodies[k].position]))
		await capture("lineup-"+group[0])
		# Visible gait from real independent body travel on the same row.
		for k:String in group:
			bodies[k].walk_heading=Vector2.DOWN
			bodies[k].walk_remaining=2.
		await frames(.30)
		await capture("walk-"+group[0])
	print("AUDIT HERO STATURE PASS ",root.size," ",hz)
	quit()
