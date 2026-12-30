extends SceneTree
# Chase the real WASD-controlled Luna on ordinary meadow geometry. The
# fixture sets legal initial positions only; subsequent motion is native.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
var hz:=60
var w:Node
var proof:=OS.get_environment("LUNA_CHASE_PROOF")

func _initialize()->void:call_deferred("_test")
func frames(n:int)->void:
	for i in n:await physics_frame
	await process_frame
func place(body:Node,p:Vector2)->void:
	body.position=p
	body.motion.reset_on_surface(p,0.)
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body._sync_projection()
func held(code:Key,down:bool)->void:
	var e:=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=down
	Input.parse_input_event(e)
	Input.flush_buffered_events()
func hack(body:Node)->void:
	var p:Vector2=w._hack_pick_rect(body).get_center()
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down
		root.push_input(e,true)
	assert(w.editor.visible and w._target==body.entity_id)
	assert(w.commit_target(body.entity_id,{"behavior_mode":"CHASE","target_group":"LUNA","speed":1.5}))
	w.close_target()
func shot(label:String)->void:
	if proof.is_empty():return
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(proof.path_join(label+".png"))==OK)
func trial(body:Node,art:Sprite2D,label:String)->bool:
	var luna:Node=w.actor
	place(luna,Vector2(650,440))
	place(body,Vector2(750,440))
	assert(body.set_parameter("ai_enabled",true))
	await frames(3)
	hack(body)
	await frames(3)
	var before_player:Vector2=luna.position
	var before_body:Vector2=body.position
	var hp:int=luna.get_parameter("health")
	await shot(label+"-01-start")
	held(KEY_A,true)
	await frames(roundi(hz*.65))
	held(KEY_A,false)
	var player_travel:float=before_player.x-luna.position.x
	var body_travel:float=before_body.x-body.position.x
	await shot(label+"-02-follow")
	assert(player_travel>35. and body_travel>30.,str([label,player_travel,body_travel]))
	var clearance:float=body.pursuit_clearance(luna) if body.has_method("pursuit_clearance") else body.foot_radius()+luna.foot_radius()+12.
	var minimum:=INF
	for i in hz*4:
		await physics_frame
		var gap:float=luna.position.distance_to(body.position)
		minimum=minf(minimum,gap)
		if gap<=clearance+.8 and body.direction.is_zero_approx():break
	var settled:Vector2=body.position
	var gap:float=luna.position.distance_to(body.position)
	assert(absf(gap-clearance)<1.6,str([label,gap,clearance]))
	await frames(roundi(hz*.55))
	assert(body.position.distance_to(settled)<.15 and luna.get_parameter("health")==hp)
	assert(minimum>=body.foot_radius()+luna.foot_radius()+6.)
	assert(not art.texture in art.angry_cels)
	await shot(label+"-03-settled")
	print("PASS moving CHASE ",label,": actual player ",player_travel,", pursuer ",body_travel,", gap ",gap,", no damage/stationary")
	assert(body.set_parameter("behavior_mode","IDLE"))
	await frames(3)
	return true

func _test()->void:
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	var h:=Session.instantiate()
	h.profile_path="user://chase_playfeel_%d.json"%OS.get_process_id()
	h.display_path=h.profile_path+".cfg"
	root.add_child(h);current_scene=h
	await frames(12)
	w=h.world
	w.cam.position_smoothing_enabled=false
	assert(w.hud.activate_tool("wand"))
	var fox:Node=w._fox
	assert(await trial(fox,w._fox_cel,"fox"))
	place(fox,Vector2(900,480))
	var turtle:Node=w._spawn_demo_fauna(w.TURTLE_ID,"turtle","Черепашка",[Vector2(750,440),Vector2(750,440)],1.0,1.35)
	assert(is_instance_valid(turtle))
	var art:Sprite2D=w._add_fauna_visual(turtle,"turtle")
	assert(await trial(turtle,art,"turtle"))
	print("PASS actual WASD chase playfeel ",hz," ",root.size)
	quit()
