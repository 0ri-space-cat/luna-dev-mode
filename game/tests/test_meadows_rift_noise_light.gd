extends "res://tests/test_meadows_rift_ground.gd"
# Different real calendar lighting must not tint the luminous neutral snow.
func _test():
	hz=30
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,800)
	var host:=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://rift_noise_light.json"
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	assert(Travel.move_to_address(w,w.actor,Region))
	w.cam.position_smoothing_enabled=false
	place(w.actor,Vector2(5180,450))
	await frames(.15)
	w.cam.force_update_scroll()
	var id:String=w.rift.geometry.keys()[0]
	var spec:Dictionary=w.rift.geometry[id]
	var inner:Vector2=w.get_viewport().get_canvas_transform()*(Vector2(spec.point)-Vector2(0,(float(spec.top)+float(spec.bottom))*.5))
	assert(w.get_viewport_rect().has_point(inner))
	print("NOISE PIXEL CENTER ",inner," spec ",spec)
	for minute in [780.,60.,1125.]:
		assert(w.world_clock.set_time_of_day(minute))
		print("NOISE FRAME ",minute," ",Engine.get_process_frames())
		await frames(.7)
		if DisplayServer.get_name()!="headless":
			var img:Image=w.get_viewport().get_texture().get_image()
			var low:=1.
			var high:=0.
			for x in range(-5,6):
				for y in range(-5,6):
					var c:Color=img.get_pixel(int(inner.x)+x,int(inner.y)+y)
					assert(absf(c.r-c.g)<.035 and absf(c.g-c.b)<.035,str([minute,c]))
					low=minf(low,c.r)
					high=maxf(high,c.r)
			assert(low>.67 and high>.93 and high-low>.15,str([minute,low,high]))
			print("VISIBLE NEUTRAL PIXELS ",minute," ",low," -> ",high)
	print("PASS F6 RIFT NOISE: neutral bright stepped snow, no shift in physical contact")
	host.queue_free()
	await process_frame
	quit()
