extends SceneTree
const Meadow=preload("res://meadow.tscn")
const Stage=preload("res://world/hybrid_stage.gd")
var w:Node
var hz:=60
func _initialize():call_deferred("_test")
func tick(n:int):
	for i in n:await physics_frame
	await process_frame
func key(k:Key,down:bool):
	var bindings:Dictionary={KEY_A:"walk_left",KEY_D:"walk_right",KEY_W:"walk_forward",KEY_S:"walk_back",KEY_SHIFT:"sprint"}
	if k==KEY_SPACE:
		if down:w.jump_queued=true
		return
	var action:String=bindings[k]
	if not InputMap.has_action(action):return
	if down:Input.action_press(action)
	else:Input.action_release(action)
func shot(label:String):
	var proof:=OS.get_environment("HYBRID_TERRAIN_PROOF")
	if proof.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(proof)
	assert(root.get_texture().get_image().save_png(proof.path_join(label+".png"))==OK)
func place(p:Vector2):
	w.player.position=Stage.ground_point(p)+Vector3.UP*.1
	w.player.velocity=Vector3.ZERO
	w.girl.reset_motion()
	await tick(15)
	assert(w.player.is_on_floor(),str([p,w.player.position]))
func walk(k:Key,n:int):
	key(k,true);await tick(n);key(k,false);await tick(8)
func _test():
	hz=60
	root.size=Vector2i(1280,720)
	w=Meadow.instantiate();root.add_child(w);current_scene=w
	await tick(30)
	assert(w.player.is_on_floor(),"not grounded")
	await shot("00-spawn")
	assert(w.stage.collision_bodies.size()==2)
	for p in [Vector2(638,515),Vector2(350,400),Vector2(1115,350),Vector2(450,240)]:
		await place(p)
		assert(w.stage.is_walkable(w.player.position))
		assert(not w.stage.in_water(w.player.position))
	var pairs:=[[Vector2(200,383),KEY_A],[Vector2(380,225),KEY_W],[Vector2(1110,430),KEY_D],[Vector2(350,610),KEY_S]]
	for i:int in pairs.size():
		await place(pairs[i][0])
		key(KEY_SHIFT,true);key(pairs[i][1],true)
		var contacts:=0
		for j in 100:
			await physics_frame
			assert(w.stage.is_walkable(w.player.position),"crossed perimeter "+str(w.player.position))
			for k:int in w.player.get_slide_collision_count():
				if w.player.get_slide_collision(k).get_collider().name=="NaturalEdgeBarriers":contacts+=1
		key(pairs[i][1],false);key(KEY_SHIFT,false)
		assert(contacts>0,str([i,w.player.position]))
		await shot("border-%d"%i)
		print("BORDER ",i," contacts ",contacts," source ",Stage.source_point(w.player.position))
	for data:Array in [[Vector2(205,357),"left"],[Vector2(530,216),"far"],[Vector2(930,196),"stream"]]:
		await place(data[0])
		assert(not w.stage.in_water(w.player.position))
		key(KEY_W,true)
		var wet_frames:=0
		for i:int in 115:
			await physics_frame
			assert(w.player.is_on_floor() and absf(w.player.position.y)<.06)
			if w.stage.in_water(w.player.position):wet_frames+=1
		key(KEY_W,false)
		assert(wet_frames>15,str([data[1],wet_frames,w.player.position]))
		await shot("water-"+str(data[1]))
		print("WET ",data[1]," frames ",wet_frames)
		key(KEY_S,true);await tick(80);key(KEY_S,false)
		assert(not w.stage.in_water(w.player.position) and w.player.is_on_floor())
	await place(Vector2(638,515))
	var origin:float=w.player.position.y
	var apex:=0.
	key(KEY_SPACE,true);key(KEY_SPACE,false)
	for i:int in 60:
		await physics_frame
		apex=maxf(apex,w.player.position.y)
		if i==12:await shot("jump-apex")
	assert(w.player.is_on_floor() and apex-origin>.35 and apex-origin<.70,str(apex-origin))
	print("PASS HYBRID TERRAIN; low apex ",apex-origin,"; physical floor, four edges, three stable wet regions")
	quit()
