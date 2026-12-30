extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Registry=preload("res://scripts/meadows/meadow_named_heroes.gd")
const HeroBody=preload("res://scripts/meadows/meadow_named_hero_body.gd")
var host:Node
var w:Node
var hz:=60
func _initialize():call_deferred("_test")
func ticks(n:int):
	for i in n:await physics_frame
	await process_frame
func place(b:Node,p:Vector2):
	b.position=p
	b.motion.reset_on_surface(p,0.)
	b.velocity=Vector2.ZERO
	b._impulse_velocity=Vector2.ZERO
	b._sync_projection()
func open_editor(b:Node):
	var rect:Rect2=w._hack_pick_rect(b)
	var p:=Vector2.INF
	for v:Vector2 in [Vector2(.5,.5),Vector2(.5,.7),Vector2(.5,.85),Vector2(.4,.55),Vector2(.6,.55)]:
		var candidate:=rect.position+rect.size*v
		if w._pick_ordinary_item(candidate)==b:
			p=candidate
			break
	assert(p.is_finite(),str([b.entity_id,rect]))
	for down in [true,false]:
		var click:=InputEventMouseButton.new()
		click.position=p
		click.button_index=MOUSE_BUTTON_LEFT
		click.pressed=down
		root.push_input(click,true)
	assert(w.editor.visible and w._target==b.entity_id)
func footer_action(label:String):
	for node:Node in w.editor.get_children():
		if node is Button and node.tooltip_text==label:
			assert(not node.disabled)
			node.pressed.emit()
			return
	assert(false,label)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://named_heroes_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await ticks(12)
	w=host.world
	var count:int=w.spawn_named_hero_trial()
	assert(count==7,str(count))
	await ticks(4)
	assert(w.hud.activate_tool("wand"))
	var ids:Dictionary={}
	for k:String in Registry.NAMES:
		var b:Node=w.entities.get_entity(Registry.base_id(k))
		assert(b is HeroBody and b.record.category=="hero_"+k and b.get_parameter("alive") and b.get_parameter("ai_enabled"))
		var art:Node=b.get_meta(&"named_hero_visual")
		assert(art.hero_key==k and art._sprite.visible and art.registered_foot().distance_to(Vector2(0,-b.motion.elevation))<.01)
		assert(art._sprite.texture.resource_path.contains("hero_locomotion/"+k+"/"))
		assert(not ids.has(b.walk_rng))
		ids[b.walk_rng]=true
	# Inspect actual drawn rectangles, including the nominal size Lua uses.
	for k:String in Registry.NAMES:
		var b:Node=w.entities.get_entity(Registry.base_id(k))
		var art:Sprite2D=w._visual_for_target(b.entity_id)
		var bounds:Rect2=art.get_global_transform_with_canvas()*art.get_rect()
		assert(root.get_visible_rect().intersects(bounds),str([k,bounds,root.get_visible_rect()]))
	var proof:=OS.get_environment("LUNA_NAMED_SOURCE_PROOF")
	if not proof.is_empty():
		var lineup:Array=[]
		var luna:Sprite2D=w.moon._sprite
		w.moon.show_pose(Vector2.ZERO,0.,false,0.)
		var sprites:Dictionary={"Луна":luna}
		for k:String in Registry.NAMES:
			var b:Node=w.entities.get_entity(Registry.base_id(k))
			var visual:Node=b.get_meta(&"named_hero_visual")
			visual.step(Vector2.ZERO,Vector2.DOWN,true,0.,1.,1.)
			sprites[Registry.NAMES[k]]=visual._sprite
		for title:String in sprites:
			var a:Sprite2D=sprites[title]
			var r:Rect2=a.region_rect if a.region_enabled else Rect2(Vector2.ZERO,a.texture.get_size())
			lineup.append({"title":title,"file":a.texture.resource_path,"region":[r.position.x,r.position.y,r.size.x,r.size.y],"scale":[a.scale.x,a.scale.y],"offset":[a.position.x,a.position.y],"flip":a.flip_h})
		var output:=FileAccess.open(proof,FileAccess.WRITE)
		output.store_string(JSON.stringify(lineup))
		output.close()
	var distinct:Dictionary={}
	var moved:Dictionary={}
	for i in range(hz*3):
		await physics_frame
		for k:String in Registry.NAMES:
			var b:Node=w.entities.get_entity(Registry.base_id(k))
			if b.direction.length_squared()>.01:
				distinct[str(b.direction.round())]=true
			if b.get_meta(&"named_hero_visual").active_cel>=0:moved[k]=true
	assert(distinct.size()>=4 and moved.size()>=5,str([distinct,moved]))
	# Isolate one real character nearby for UI and clone tests.
	place(w.actor,Vector2(590,440))
	var miya:Node=w.entities.get_entity(Registry.base_id("miya"))
	place(miya,Vector2(680,440))
	miya.walk_remaining=3.
	miya.walk_heading=Vector2.ZERO
	await ticks(3)
	var spec:Dictionary=w.target_schema(miya.entity_id)
	assert(spec.tabs.keys()==["Физика"])
	assert(spec.tabs["Физика"].map(func(f):return f.id)==Registry.FIELDS)
	assert(not w.request_wand_parameter_edit(miya.entity_id,"ai_enabled",false))
	open_editor(miya)
	assert(not w.commit_target(miya.entity_id,{"size":1.1,"ai_enabled":false}))
	assert(is_equal_approx(miya.body_size,1.))
	assert(w.commit_target(miya.entity_id,{"size":1.1,"speed":.76}))
	assert(is_equal_approx(miya.body_size,1.1) and is_equal_approx(float(miya.get_parameter("speed")),.76),str([miya.body_size,miya.get_parameter("speed")]))
	await ticks(4)
	open_editor(miya)
	footer_action("Удалить")
	assert(w.entities.get_entity(miya.entity_id)==miya and not w.editor.visible and is_instance_valid(w.editor._detached_reaction))
	var texts:Array[String]=[]
	for child:Node in w.editor._detached_reaction.get_children():
		if child is Label:texts.append(child.text)
	assert("МИЯ" in texts and Registry.DELETE_LINES.miya in texts)
	var actual_stern:=false
	for child:Node in w.editor._detached_reaction.get_children():
		if child is TextureRect and child.texture!=null and child.texture.resource_path.ends_with("/miya/03-stern.webp"):actual_stern=true
	assert(actual_stern,"Miya actual authored stern portrait")
	open_editor(miya)
	footer_action("Копировать")
	var copy_id:=Registry.copy_id("miya",1)
	var clone:Node=w.entities.get_entity(copy_id)
	assert(is_instance_valid(clone) and clone is HeroBody and clone.entity_id!=miya.entity_id and clone.walk_rng!=miya.walk_rng)
	assert(is_equal_approx(clone.body_size,1.1) and is_equal_approx(float(clone.get_parameter("speed")),.76))
	assert(clone.get_parameter("ai_enabled") and clone.get_meta(&"named_hero_visual").hero_key=="miya")
	await ticks(4)
	var state:Dictionary=Profile.make(w)
	var saved_rng:int=clone.walk_rng
	var invalid:Dictionary=state.duplicate(true)
	for row:Dictionary in invalid.world.entities:
		if row.id==copy_id:row.hero_walk.rng=0
	assert(not w.restore_meadow_profile(invalid))
	assert(w.entities.get_entity(copy_id)==clone)
	assert(w.restore_meadow_profile(state))
	clone=w.entities.get_entity(copy_id)
	miya=w.entities.get_entity(Registry.base_id("miya"))
	assert(clone is HeroBody and clone.get_meta(&"named_hero_visual").hero_key=="miya")
	assert(clone.walk_rng==saved_rng and is_equal_approx(miya.body_size,1.1))
	assert(not w.request_wand_parameter_edit(miya.entity_id,"behavior_mode","ATTACK"))
	# Toffi's actual protected deletion now uses the authored concerned
	# portrait, not a foreign pixel sticker, and keeps him in the world.
	var toffi:Node=w.entities.get_entity(Registry.base_id("toffi"))
	var toffi_id:String=toffi.entity_id
	place(w.actor,Vector2(490,440))
	place(toffi,Vector2(560,440))
	toffi.walk_remaining=3.
	toffi.walk_heading=Vector2.ZERO
	await ticks(3)
	open_editor(toffi)
	footer_action("Удалить")
	assert(w.entities.get_entity(toffi_id)==toffi and w.editor.visible and w.editor._comment_panel.visible)
	assert(w.editor._comment_face.texture.resource_path.ends_with("/toffi/03-concerned.webp"))
	assert(w.editor._comment_name.text=="ТОФФИ" and w.editor._comment_line.text==Registry.DELETE_LINES.toffi)
	w.close_target()
	# Leia's actual protected deletion now uses the authored concerned
	# portrait, not a foreign pixel sticker, and keeps him in the world.
	var leya:Node=w.entities.get_entity(Registry.base_id("leya"))
	var leya_id:String=leya.entity_id
	place(w.actor,Vector2(490,440))
	place(leya,Vector2(560,440))
	leya.walk_remaining=3.
	leya.walk_heading=Vector2.ZERO
	await ticks(3)
	open_editor(leya)
	footer_action("Удалить")
	assert(w.entities.get_entity(leya_id)==leya and w.editor.visible and w.editor._comment_panel.visible)
	assert(w.editor._comment_face.texture.resource_path.ends_with("/leya/03-concerned.webp"))
	assert(w.editor._comment_name.text=="ЛЕЯ" and w.editor._comment_line.text==Registry.DELETE_LINES.leya)
	w.close_target()
	print("PASS named heroes real trial: 7 bodies, independent motion, calibrated cels, physical-only edits, protected deletion reaction, independent clone and validated roundtrip ",hz," ",root.size)
	quit()
