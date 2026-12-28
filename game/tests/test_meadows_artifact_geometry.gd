extends "res://tests/test_meadows_rift_ground.gd"
# Ordinary F6, an actual authored perimeter and finite overhead slab.
# A small Luna could put a tool on a dry edge, but the default living
# recovery margin made the exact airborne snapshot impossible to restore.
const SlabFixture="res://tests/fixtures/meadow_slab_catalog.json"

func release(id:String,point:Vector2):
	await ready()
	assert(w.hud.activate_tool(id))
	w.cam.force_update_scroll()
	var slot:Vector2=w.hud.tool_center()
	mouse(slot,true)
	assert(not w._drag_id.is_empty(),str([id,w.hud.hit(slot),w._can_use_scene_controls(),w.actor.position,w.actor.motion.grounded,w.actor.accepts_player_input(),w.hud.active_tool(),w._target,w.hud.bag_open,w.pause_world.mode]))
	aim(screen(point))
	await frames(.95)
	mouse(screen(point),false)
	assert(w._drag_id.is_empty())

func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	var host:=Session.instantiate()
	host.location_catalog_path=SlabFixture
	host.profile_path="user://artifact_geometry.json"
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	assert(Travel.move_to_address(w,w.actor,Region))
	w.cam.position_smoothing_enabled=false
	assert(w.actor.set_parameter("size",.5))
	place(w.actor,Vector2(5200,345))
	await frames(.15)
	var edge:=Vector2(5200,294.5)
	var overlap:=Vector2(5200,292)
	assert(w.actor.motion._has_support(overlap,0.,w._decks,true))
	assert(not w.loose_tools.anchor_valid(w,overlap,0.))
	await release("camera",overlap)
	assert(w.tool_is_carried("camera"),"Carrier size cannot make artifact fit through the wall.")
	await release("camera",edge)
	assert(not w.tool_is_carried("camera"))
	var camera:Dictionary=w._showcase_ground.camera
	assert(camera.point.distance_to(edge)<.2 and not camera.drop.grounded)
	var snapshot:Dictionary=Profile.make(w)
	assert(snapshot.ground.camera.has("motion"))
	assert(Profile._preflight(w,snapshot,host.profile_path),"Every actual supported release must be persistable.")
	assert(w.save_meadow_profile())
	var forged:=snapshot.duplicate(true)
	forged.ground.camera.point=[overlap.x,overlap.y]
	forged.ground.camera.motion.anchor=[overlap.x,overlap.y,0.]
	assert(not Profile._preflight(w,forged,host.profile_path),"Actual artifact footprint intersects the perimeter.")
	var origin:Vector2=camera.point
	var altitude:float=camera.drop.elevation
	assert(Profile.load_scene(host,host.profile_path))
	host=current_scene
	w=host.world
	camera=w._showcase_ground.camera
	assert(camera.point==origin and is_equal_approx(camera.drop.elevation,altitude))
	await frames(.6)
	assert(camera.drop.grounded)
	# Decayed planar impulse may start at the genuine edge and move inward.
	assert(w.loose_tools.push(w,"camera",Vector2(0,120),125.))
	await frames(.2)
	assert(camera.point.y>origin.y+5. and camera.drop.elevation>1.)
	assert(w.save_meadow_profile())
	await frames(.8)
	assert(camera.drop.grounded)
	# Ceiling at 18, artifact height 12. Initial release must already
	# satisfy the same envelope as every later flight and reload.
	place(w.actor,Vector2(5045,395))
	await frames(.15)
	await release("laptop",Vector2(5120,395))
	assert(not w.tool_is_carried("laptop"))
	var laptop:Dictionary=w._showcase_ground.laptop
	assert(laptop.drop.elevation<=6.01 and not laptop.drop.grounded)
	assert(w.save_meadow_profile())
	var low:Dictionary=Profile.make(w)
	var illegal:=low.duplicate(true)
	illegal.ground.laptop.motion.elevation=9.
	assert(not Profile._preflight(w,illegal,host.profile_path),"Impossible head inside solid slab must not load.")
	await frames(.5)
	await release("wand",Vector2(5120,420))
	assert(not w.projection.carried and w._wand_drop_motion.elevation<=6.01 and not w._wand_drop_motion.grounded)
	assert(w.save_meadow_profile())
	var both:Dictionary=Profile.make(w)
	assert(not both.wand_motion.is_empty() and both.wand_motion.elevation<=6.01)
	assert(Profile.load_scene(host,host.profile_path))
	host=current_scene
	w=host.world
	await frames(.7)
	assert(w._wand_drop_motion.grounded and w._showcase_ground.laptop.drop.grounded)
	# Stationary old profile shape (no trajectory) above genuinely dry
	# support still restores without moving either floor identity.
	var legacy:Dictionary=Profile.make(w)
	assert(not legacy.ground.laptop.has("motion") and legacy.wand_motion.is_empty())
	assert(Profile._preflight(w,legacy,host.profile_path))
	# Pick the grounded wand back up before walking outside its
	# projection. The underside deliberately masks the ordinary HUD.
	place(w.actor,Vector2(5100,420))
	await frames(.15)
	w.cam.force_update_scroll()
	await pick("wand")
	assert(w.projection.carried)
	# A real impulse may approach the oblique native edge, but the
	# complete fixed-size footprint must stay on the true polygon.
	place(w.actor,Vector2(5045,645))
	await frames(.15)
	await release("remote",Vector2(5042,674))
	await frames(.6)
	var remote:Dictionary=w._showcase_ground.remote
	assert(w.loose_tools.push(w,"remote",Vector2(0,200),0.))
	await frames(1.)
	assert(remote.point.y>684. and remote.point.y<690.,"Stopped at actual diagonal: "+str(remote.point))
	assert(w.loose_tools.anchor_valid(w,remote.point,0.) and remote.drop.grounded)
	assert(w.save_meadow_profile())
	print("PASS F6 ARTIFACT GEOMETRY: own footprint, genuine edge, real input/flight, low roof, exact save/load, old stable rows, rejected wall/ceiling at ",hz," ",root.size)
	host.queue_free()
	await process_frame
	quit()
