extends "res://qa/catalog_transfer_3d.gd"
const Cat=preload("res://cat/sdf_cat.gd")
const Growth=preload("res://cat/kitten_3d.gd")
const Session=preload("res://shell/session_3d.tscn")
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,720)
	proof=OS.get_environment("LUNA_KITTEN_PROOF")
	var host:=Session.instantiate()
	host.kitten_family=true
	host.preferences_path="user://luna_qa_kittens_%s.cfg"%hz
	root.add_child(host)
	current_scene=host
	w=host.world
	g=w.gameplay
	panel=g.catalog.panel
	var kittens:Array[RigidBody3D]=[]
	var origins:Dictionary={}
	for b in g.foxes.values():
		if b.species=="cat" and b.size_current<.8:
			kittens.append(b)
			origins[b.entity_id]=b.global_position
	assert(kittens.size()==4 and g.module_bank.cat_tokens().size()==5,str([g.foxes.keys(),g.module_bank.cat_tokens()]))
	for i in 4:
		var b:=kittens[i]
		assert(b.cat_coat==i and b.model.kitten==1. and g.module_bank.protected_by_nine_lives(b))
		assert(b.species_label=="Котёнок" and b.target_schema().portrait!=null)
		assert(b.model.material.get_shader_parameter("pattern")==i)
	await frames(hz/2)
	await shot("01-family")
	await frames(hz)
	assert(kittens.any(func(b):return b.global_position.distance_to(origins[b.entity_id])>.18))
	await shot("02-dash")
	for b in g.foxes.values():b.record.set_parameter("behavior_mode","IDLE")
	var ginger:=kittens[3]
	var rid:=ginger.get_rid()
	var token:String=g.module_bank.instances(ginger).keys()[0]
	assert(g.catalog.known.has("cat"))
	await open_catalog()
	await choose("cat")
	panel._palette.value=3
	panel._size_slider.value=.56
	await frames(2)
	assert(panel._color=="coat_3" and panel._portrait.texture==g.hud._hybrid_portrait("kitten-3").art)
	await shot("03-kitten-catalog")
	panel._size_slider.value=1.
	await frames(2)
	assert(panel._portrait.texture==g.hud._hybrid_portrait("cat-3").art)
	await shot("04-adult-catalog")
	await print_selected()
	var printed:RigidBody3D=g.foxes[g.catalog.last_id]
	assert(printed.species=="cat" and printed.cat_coat==3 and printed.model.kitten==0. and g.module_bank.instances(printed).is_empty())
	assert(printed.apply_changes({"size":.56}))
	await frames(hz)
	assert(printed.model.kitten>.99 and printed.cat_coat==3 and printed.species_label=="Котёнок")
	# Place this native kitten on dry unoccupied ground. Jump only to the
	# tick before each growth boundary, still using real physics and fit.
	var base:=Vector3.INF
	for i in 32:
		var pos:Vector3=g.floor_point(w.player.global_position+Vector3.RIGHT.rotated(Vector3.UP,i*TAU/32.)*2.35)
		if pos.is_finite() and not w.stage.in_water(pos) and ginger.can_place(pos,1.):
			base=pos
			break
	assert(base.is_finite() and ginger.can_place(base,1.))
	ginger.relocate_local(base+Vector3.UP*.04)
	await frames(hz/2)
	RenderingServer.render_loop_enabled=false
	for step in 22:
		ginger.phase_time=(step+1)*Growth.PERIOD-.5/hz
		await frames(hz)
		assert(absf(ginger.size_goal-(.58+step*.02))<.001,str([step,ginger.size_goal,ginger.size_current]))
	assert(ginger.get_rid()==rid and ginger.cat_coat==3 and ginger.species_label=="Котик" and ginger.model.kitten<.001)
	assert(g.module_bank.instances(ginger).has(token))
	RenderingServer.render_loop_enabled=true
	await shot("05-grown")
	print("PASS kitten family ",hz," Hz, 5 unique tokens, natural colors, native movement, Catalog, size, same RID and coat through 22 growth steps")
	quit()
