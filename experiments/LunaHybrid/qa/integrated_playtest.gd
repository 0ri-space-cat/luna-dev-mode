extends SceneTree
# Cross-packet test of actual F5 entry, original UI, all new real bodies,
# and the smooth physical size of the player and independent Lake copies.
const Meadow=preload("res://meadow.tscn")
const Lake=preload("res://world/lake_stage.gd")
var w:Node
var g:Node
var ui:Node
var hz:=60
var proof:=""
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func key(k:Key,down:bool):
	var e:=InputEventKey.new();e.physical_keycode=k;e.keycode=k;e.pressed=down;root.push_input(e,true)
func tap(k:Key):key(k,true);key(k,false)
func face(at:Vector3):
	var d:Vector3=at-w.player.global_position;w.girl.rotation.y=atan2(d.x,d.z)
func click(p:Vector2):
	var m:=InputEventMouseMotion.new();m.position=p;root.push_input(m,true)
	for down in [true,false]:
		var e:=InputEventMouseButton.new();e.position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;root.push_input(e,true)
func shot(name:String):
	if proof.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame;await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(proof)
	assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func point(body:RigidBody3D)->Vector2:
	for f:float in [.60,.48,.35,.72,.24]:
		var p:Vector2=w.camera.unproject_position(body.global_position+Vector3.UP*body.collider.shape.height*f)
		if g.target_fox(p)==body and not ui.is_pointer_over_ui(p):return p
	return Vector2.INF
func select(id:String):
	g.select_tool(id);await frames(3)
func save():
	click(ui.editor.global_position+Vector2(226,ui.editor.size.y-41));await frames(3)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,720)
	proof=OS.get_environment("LUNA_INTEGRATED_PROOF")
	w=Meadow.instantiate();root.add_child(w);current_scene=w
	await frames(hz/2);g=w.gameplay;ui=g.hud
	var by_species:Dictionary={}
	for b in g.foxes.values():
		by_species[b.species]=b
		b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
	assert(by_species.size()==3 and ui.hud.catalog_tools().size()==19)
	await shot("01-world-all-three")
	for species:String in ["turtle","axolotl"]:
		var body:RigidBody3D=by_species[species]
		# Preserve live identities, bring one subject to a safe visible region
		# on the existing map, not a stand-alone art preview.
		w.player.position=w.start_pos;w.player.velocity=Vector3.ZERO
		for other in by_species.values():
			if other!=body:other.global_position=w.start_pos+Vector3(-1.3,0,-1.0 if other.species=="fox" else 1.1);other.linear_velocity=Vector3.ZERO
		body.global_position=w.start_pos+Vector3(1.05,.08,-.9);body.linear_velocity=Vector3.ZERO
		await frames(hz/3)
		await select("wand")
		var p:=point(body);assert(p.is_finite(),str([species,body.global_position]))
		face(body.global_position);tap(KEY_E);await frames(ceili(hz*2.7))
		assert(ui.editor.visible and ui.editor.id==body.entity_id)
		ui.editor.show_tab("Физика");await frames(3)
		assert(ui.editor.controls.has("size") and ui.editor.controls.has("mass"))
		await shot("02-hack-"+species)
		ui.editor.pending["size"]=1.22;ui.editor.pending["mass"]=1.8
		await save()
		assert(not ui.editor.visible and absf(float(body.get_parameter("size"))-1.22)<.001 and is_equal_approx(body.mass,1.8),str([species,ui.editor.visible,body.get_parameter("size"),body.mass,g.rejected_edits,ui.editor.size,body.can_place(body.global_position,1.22)]))
		assert(body.size_current<1.22)
		var maximum:float=body.size_current
		for i in hz:
			await physics_frame
			maximum=maxf(maximum,body.size_current)
			assert(is_equal_approx(body.collider.shape.radius,body.shape_at(body.size_current).radius))
		assert(absf(body.size_current-1.22)<.008 and maximum>1.22,str([species,body.size_current,maximum]))
		await shot("03-spring-sized-"+species)
		await select("remote");p=point(body);assert(p.is_finite());click(p);await frames(3)
		assert(ui.remote.visible and ui.remote._paint_kind=="hybrid_"+species)
		var center:Vector2=ui.remote.hue_wheel.get_global_rect().get_center()
		var radius:float=minf(ui.remote.hue_wheel.size.x,ui.remote.hue_wheel.size.y)*.425
		click(center+Vector2.from_angle(-PI*.5+TAU*.66)*radius);await frames(3)
		await shot("04-remote-"+species)
		click(ui.remote.submit.get_global_rect().get_center());await frames(ceili(.52*hz))
		assert(not ui.remote.visible and body.color_progress>0. and body.color_progress<1.)
		await shot("05-paint-rain-"+species)
		await frames(ceili(hz*1.25))
		assert(body.color_progress>=1. and body.paint_color!=body.original_color)
		await shot("06-painted-"+species)
	# Deliberate six-second self-hack and continuous physical spring.
	w.player.position=w.start_pos;w.player.velocity=Vector3.ZERO
	for b in by_species.values():b.capture()
	await frames(hz/4);await select("wand")
	click(ui.hud.hack_contact_rect("PORTRAIT").get_center());await frames(3);assert(not ui.editor.visible)
	var m:=InputEventMouseMotion.new();m.position=Vector2(1100,500);root.push_input(m,true)
	w.girl.rotation.y=PI*.5
	key(KEY_E,true);await frames(ceili(hz*6.2));key(KEY_E,false)
	assert(ui.editor.visible and ui.editor.id=="LUNA")
	ui.editor.pending["size"]=1.28;await save()
	assert(not ui.editor.visible and w.physical_size<1.28)
	var peak:float=w.physical_size
	for i in hz:
		await physics_frame
		peak=maxf(peak,w.physical_size)
		assert(absf(w.collider.shape.radius-.21*w.BASE_SCALE/1.05*w.physical_size)<.0001)
	assert(absf(w.physical_size-1.28)<.005 and peak>1.28,str([peak,w.physical_size]))
	await shot("07-player-sized")
	# E at real gateway wins even with a display-only book equipped.
	assert(w.set_body_size(1.));await frames(hz)
	await select("catalog")
	w.player.position=w.lake.gate_point()+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
	await frames(hz/3);tap(KEY_E);await frames(hz/3)
	assert(w.lake.inside and ui.hud.map_is_lake())
	await shot("08-lake-map")
	w.player.position=Lake.ground_point(Vector2(610,Lake.shore_y(610)-36.))+Vector3.UP*.06
	await frames(hz)
	assert(w.lake.clones.size()==1)
	var copy:Node=w.lake.clones.values()[0]
	assert(copy.girl!=w.girl and copy.get_rid()!=w.player.get_rid())
	await select("wand")
	await shot("09-lake-copy")
	w.player.position=Lake.ground_point(Vector2(650,625))+Vector3.UP*.08;w.player.velocity=Vector3.ZERO
	copy.position=Lake.ground_point(Vector2(728,610))+Vector3.UP*.08
	copy.velocity=Vector3.ZERO;copy.ai_enabled=false;copy.action="ROAM"
	await frames(hz/3)
	var click_at:=Vector2.INF
	for f:float in [.58,.46,.74,.32]:
		var pin:Vector2=w.camera.unproject_position(copy.global_position+Vector3.UP*copy.collider.shape.height*f)
		if g.cursor_ray(pin).get("collider")==copy and not ui.is_pointer_over_ui(pin):click_at=pin;break
	assert(click_at.is_finite() and g.ordinary_hack_reachable(copy))
	face(copy.global_position);tap(KEY_E);await frames(ceili(hz*2.7))
	assert(ui.editor.visible and ui.editor.id==copy.entity_id)
	await shot("10-copy-hack")
	ui.editor.pending["size"]=.78
	await save()
	assert(not ui.editor.visible and copy.size_goal==.78 and absf(w.physical_size-1.)<.005)
	var minimum:float=copy.body_size
	for i in hz:
		await physics_frame
		minimum=minf(minimum,copy.body_size)
		assert(absf(copy.collider.shape.radius-.21*.70/1.05*copy.body_size)<.0001)
	assert(absf(copy.body_size-.78)<.005 and minimum<.78,str([minimum,copy.body_size]))
	await shot("11-copy-sized")
	print("PASS integrated actual UI, all three species, two new real model remotes, physical size springs, real transition and clone ",hz)
	quit()
