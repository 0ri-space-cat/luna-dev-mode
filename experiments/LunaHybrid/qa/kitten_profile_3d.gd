extends "res://qa/cat_profile_variant_3d.gd"
var expected:Dictionary={}
func witness():
	var restored:Node=builder.staging_game
	assert(restored.world.kitten_family and restored.module_bank.cat_tokens().size()==5)
	for id:String in expected:
		var b:RigidBody3D=restored.foxes[id]
		var row:Array=expected[id]
		assert(b.cat_coat==row[0] and b.model.material.get_shader_parameter("pattern")==row[0])
		assert(b.species_label==row[1] and absf(b.size_current-row[2])<.001)
		assert(b.paint_color.to_html()==row[3] and restored.module_bank.instances(b).keys()==row[4])
	witnessed={"count":expected.size()}

func test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,720)
	builder=Builder.new()
	root.add_child(builder)
	builder.staging_restored.connect(witness)
	w=Meadow.instantiate()
	w.kitten_family=true
	root.add_child(w)
	current_scene=w
	g=w.gameplay
	for b in g.foxes.values():
		b.record.set_parameter("behavior_mode","IDLE")
	await frames(hz)
	var white:RigidBody3D
	for b in g.foxes.values():
		if b.species=="cat" and b.cat_coat==1:white=b
	assert(is_instance_valid(white))
	white.begin_recolor(Color("#85b2f6"),.58)
	await frames(hz*3)
	assert(white.cat_coat==1 and white.remote_hue>=0.)
	var snapshot:Dictionary=await wait_quiet(false)
	var core:RefCounted=g.world_history.restore_core
	white.set_cat_coat(2)
	assert(core.restore(snapshot),core.last_rejection)
	assert(white.cat_coat==1)
	await frames(5)
	await wait_quiet()
	for b in g.foxes.values():
		if b.species=="cat":
			expected[b.entity_id]=[b.cat_coat,b.species_label,b.size_current,b.paint_color.to_html(),g.module_bank.instances(b).keys()]
	assert(expected.size()==5)
	var path:="user://luna_hybrid_profile_qa_kittens_%d.json"%hz
	cleanup(path)
	var store:RefCounted=Store.new()
	assert(await builder.validate_and_save(g,store,path),builder.last_rejection)
	var payload:Dictionary=await builder.validate_disk(g,store,path)
	assert(payload.get("kitten_family",false) and witnessed.count==5)
	payload.core.fauna[white.entity_id].cat_coat=44
	assert(not await builder._try_validate(g,payload))
	cleanup(path)
	print("PASS kitten family portable profile, natural coats and tint, rewind, finite modules, invalid coat rejected ",hz)
	quit()
