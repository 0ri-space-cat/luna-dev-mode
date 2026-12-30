extends "res://tests/test_meadows_luna_air_cast.gd"
## Real Session with unchanged orb centres / hit boundaries and native captures.
func proof(name:String):
	var dest:=OS.get_environment("LUNA_SPELL_ORB_PROOF")
	if dest.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(dest)
	assert(root.get_texture().get_image().save_png(dest.path_join(name+".png"))==OK)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://spell-orb-%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	await frames(.3)
	w=host.world
	var h:Node=w.hud
	assert(h.activate_tool("wand"))
	assert(w.magic.select(w.magic.slots[0]))
	await frames(.3)
	aim(Vector2(640,350))
	await frames(.15)
	await proof("selected")
	var k:float=h.vitals_scale(h.get_viewport_rect().size)
	for i:int in range(4):
		var p:Vector2=h.spell_center(i)
		var expected:Vector2=h.tool_center()+Vector2.from_angle(deg_to_rad(-113.0-i*25.0))*102.0*k
		assert(p.is_equal_approx(expected))
		var outward:Vector2=(p-h.tool_center()).normalized()
		assert(h.hit(p)=="SPELL_%d"%i)
		assert(h.hit(p+outward*21.9*k)=="SPELL_%d"%i)
		assert(h.hit(p+outward*22.2*k)!="SPELL_%d"%i)
		aim(p);click(p,true);click(p,false)
		await frames(.12)
		assert(w.magic.selected==w.magic.slots[i])
		if i==2:await proof("hover")
	aim(Vector2(640,350));await frames(.2)
	await proof("last_selected")
	print("PASS real F6 spell orb centres, touch radii and four native selection clicks at ",root.size)
	quit()
