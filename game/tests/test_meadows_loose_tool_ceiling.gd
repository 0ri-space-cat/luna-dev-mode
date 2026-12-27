extends "res://tests/test_meadows_rift_ground.gd"
# Both low ceilings and elevated authored surfaces are real geography,
# not per-tool special cases.
const SlabFixture="res://tests/fixtures/meadow_slab_catalog.json"
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,800)
	var host:=Session.instantiate()
	host.location_catalog_path=SlabFixture
	host.profile_path="user://loose_tool_ceiling_%d.json"%hz
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	var actor:Node=w.actor
	assert(Travel.move_to_address(w,actor,Region))
	assert(actor.set_parameter("size",.5))
	place(actor,Vector2(5045,395))
	await frames(.15)
	assert(w._place_showcase_tool("camera",Vector2(5120,395),0.))
	await frames(.8)
	var camera:Dictionary=w._showcase_ground.camera
	var start:Vector2=camera.point
	assert(w.loose_tools.push(w,"camera",Vector2(90,0),155.))
	var peak:=0.
	for i in hz:
		await physics_frame
		peak=maxf(peak,camera.drop.elevation)
		assert(camera.drop.elevation<=6.05,"low 18px roof minus 12px artifact")
	assert(peak>5.5 and camera.drop.grounded and camera.point.x>start.x+5.)
	print("CEILING ",peak," safe landing ",camera.point)
	assert(Travel._place(w,actor,Vector2(5300,520),60.,Region))
	await frames(.1)
	assert(w._place_showcase_tool("laptop",Vector2(5350,520),60.))
	await frames(.7)
	var laptop:Dictionary=w._showcase_ground.laptop
	assert(w.loose_tools.push(w,"laptop",Vector2(120,0),140.))
	await frames(.17)
	assert(laptop.drop.elevation>63. and laptop.height==60. and not laptop.drop.grounded)
	var p:Vector2=laptop.point
	assert(w.save_meadow_profile())
	assert(Profile.load_scene(host,host.profile_path))
	host=current_scene
	w=host.world
	laptop=w._showcase_ground.laptop
	assert(laptop.point==p and laptop.drop.elevation>63. and laptop.height==60.)
	await frames(1.2)
	assert(laptop.drop.grounded and laptop.drop.elevation==60. and w.loose_tools._support(w,laptop.point,60.))
	print("PASS F6 LOOSE TOOL CEILING: low slab collision, elevated physical flight, exact profile and supported landing")
	host.queue_free()
	await process_frame
	quit()
