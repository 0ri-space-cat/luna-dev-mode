extends SceneTree
# Current real F6 session: short click and authored aim cel, actual body
# contact, blocked ray and recovery at both simulation rates.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Portion=preload("res://scripts/skeleton/flask_portion_2d.gd")
const ElementRay=preload("res://scripts/meadows/meadow_element_module.gd")
var host:Node
var w:Node
var hz:=60
var proof:=""
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func push_key(code:Key,down:bool):
	var event:=InputEventKey.new()
	event.keycode=code;event.physical_keycode=code;event.pressed=down
	w.get_viewport().push_input(event,true)
func mouse(p:Vector2,held:=false):
	var event:=InputEventMouseMotion.new();event.position=p
	event.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0
	w.get_viewport().push_input(event,true)
func button(p:Vector2,down:bool):
	var event:=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT;event.position=p;event.pressed=down
	w.get_viewport().push_input(event,true)
func place(body:Node,p:Vector2):
	body.position=p
	body.motion.reset_on_surface(p,0.)
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body._sync_projection()
func open_session():
	host=Session.instantiate()
	host.profile_path="user://contact_audit_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	await frames(9)
	w=host.world
	w.cam.position_smoothing_enabled=false
	assert(w._fox.set_parameter("behavior_mode","IDLE") and w._fox.set_parameter("ai_enabled",false))
	assert(w.hud.activate_tool("wand"))
func close_session():
	host.queue_free()
	await process_frame
	await process_frame
func shot(name:String):
	if proof.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(proof)
	assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func trial(slot:int,index:int,near:=false,wall:=false)->Dictionary:
	await open_session()
	assert(w.magic.select(slot))
	var actor:Node=w.actor
	var fox:Node=w._fox
	var heading:=Vector2.from_angle(PI*float(index)/4.)
	# Keep all eight positions on the central meadow instead of the
	# former demo's arbitrary obstructed southern edge.
	var start:=Vector2(590,400 if index in [1,2] else 493)
	var end:=start+heading*(65. if near else 135.)
	place(actor,start);place(fox,end)
	if wall:
		var record:Dictionary={"bounds":Rect2(start.x+65.,start.y-65.,1.,130.),"height":250.,"layer":1}
		w._walls.append(record);w._build_wall(record)
		if not actor.walls.has(record):actor.walls.append(record)
		if not fox.walls.has(record):fox.walls.append(record)
	await frames(4)
	assert(actor.motion.grounded and fox.motion.grounded,str([index,start,end,actor.position,fox.position]))
	var cursor:Vector2=w._hack_pick_rect(fox).get_center()
	var click_world:Vector2=w.get_viewport().get_canvas_transform().affine_inverse()*cursor
	var actual_target:Vector3=w.fire.point_for_click(click_world)
	assert(Vector2(actual_target.x,actual_target.y).distance_to(fox.position)<1.,str(["selection",index,actual_target,fox.position]))
	var hp:int=fox.get_parameter("health")
	var count:int=w.fire.releases
	mouse(cursor);push_key(KEY_SHIFT,true);button(cursor,true);button(cursor,false);push_key(KEY_SHIFT,false)
	assert(w.fire.clock>=0. and not w.fire.channel_active(),str(["request",slot,index,cursor,w.hud.hit(cursor)]))
	var released:=false
	var held:=false
	var recovered:=false
	var aimed_slot:=-1
	var angle:=-1.
	var released_direction:StringName=&""
	for i in ceili(1.05*hz):
		await physics_frame
		if w.fire.releases==count+1 and not released:
			released=true
			aimed_slot=w.moon.cast_pose_frame
			released_direction=w.moon.direction
			assert(aimed_slot in [w.moon.CAST_LEVEL,w.moon.CAST_MIDDLE,w.moon.CAST_LOWER],str(["aim-slot",aimed_slot]))
			var clip:Dictionary=w.moon._catalog[w.moon.cast_bank(released_direction)]
			var cel:Dictionary=clip.frames[aimed_slot]
			var sprite:Sprite2D=w.moon._sprite
			var tip:=Vector2(cel.tip[0],cel.tip[1])
			var foot:=Vector2(cel.foot[0],cel.foot[1])
			var grip:=Vector2(cel.grip[0],cel.grip[1])
			var actual_tip:Vector2=actor.position+sprite.transform*tip
			assert(actual_tip.distance_to(w.fire._visual_muzzle)<.05,str(["muzzle",slot,index,actual_tip,w.fire._visual_muzzle]))
			assert((sprite.transform*foot).distance_to(Vector2(0,-actor.motion.elevation))<.05)
			assert(sprite.texture==w.moon._cast_cels(released_direction)[aimed_slot] and sprite.material==w.moon.palette.pose_material)
			var art:Image=sprite.texture.get_image()
			if art.is_compressed():art.decompress()
			assert(art.get_pixelv(Vector2i(tip)).a>.5)
			var actual_axis:Vector2=(sprite.transform*tip-sprite.transform*grip).normalized()
			var target_axis:Vector2=w.moon.cast_screen_axis(click_world-actor.position,actual_tip-actor.position,heading)
			angle=actual_axis.dot(target_axis)
			# The illustration must not point into the opposite half-plane.
			assert(angle>.35,str(["wand aim",slot,index,angle,aimed_slot,released_direction]))
			# A north-west target previously selected the front-facing SW cel;
			# the actual rendered rod was nearly 60 degrees off.
			if index==5 and not near and not wall:
				assert(released_direction==&"north_west" and angle>.90,str(["depth-facing",released_direction,angle]))
			await shot("release-%d-%d-%d-%d"%[slot,index,int(near),int(wall)])
		if released and w.fire._hold_wand():
			assert(w.moon.cast_pose_frame==aimed_slot and w.moon.direction==released_direction,str(["hold",slot,index,w.moon.cast_pose_frame,aimed_slot]))
			held=true
		if released and w.fire.clock<0. and w.moon.cast_pose_frame<0:recovered=true
	assert(released and (held or wall) and recovered and w.fire.releases==count+1 and not w.fire.channel_active(),str(["cycle",slot,index,released,held,recovered,w.fire.releases]))
	var report:Dictionary={"slot":slot,"heading":index,"near":near,"wall":wall,"terminal":w.fire.terminal,"receiver":w.fire.last_receiver,"actual":released_direction,"cel":aimed_slot,"dot":angle,"hp":fox.get_parameter("health"),"thermal":fox.thermal_state,"moved":fox.position.distance_to(end)}
	print("CONTACT ",report)
	if wall:assert(w.fire.terminal==&"wall" and fox.get_parameter("health")==hp and w.fire.last_receiver.is_empty(),str(report))
	elif slot==3:assert(w.fire.terminal==&"gust" and fox.position.distance_to(end)>2. and fox.get_parameter("health")==hp,str(report))
	else:
		assert(w.fire.last_receiver==fox.entity_id and w.fire.terminal==&"body",str(report))
		if slot==0:assert(fox.get_parameter("health")<hp and fox.thermal_state.get("mode")=="burn",str(report))
		if slot==1:assert(fox.thermal_state.get("mode")=="frozen" and not fox._can_act() and fox.get_parameter("health")==hp,str(report))
		if slot==2:assert(fox.get_parameter("health")<hp and not fox.electric_charge.is_empty(),str(report))
	await close_session()
	return report
func edge_contact_trial()->bool:
	await open_session()
	var fox:Node=w._fox
	place(fox,Vector2(700,465))
	var copy:Node=w.spawn_entity({"id":"QA_EDGE_SECOND_FOX","category":"fox","label":"Лисичка","material":"FABRIC"},Vector2(820,465),0.)
	assert(is_instance_valid(copy))
	assert(copy.set_parameter("behavior_mode","IDLE") and copy.set_parameter("ai_enabled",false))
	copy.reparent(w.layer,true)
	copy.set_meta(&"meadow_ground_contact",w._soft_contact(copy,Vector2(50,14)))
	copy._marker.hide()
	copy.self_modulate.a=0.
	var copy_art:Sprite2D=w._add_fauna_visual(copy,"fox")
	w.fire.track_body(copy,copy_art)
	assert(copy.set_parameter("size",1.3))
	await frames(3)
	assert(w.fire.bodies.has(fox) and w.fire.bodies.has(copy))
	for body:Node in [fox,copy]:
		var center:Vector2=body.position
		var radius:float=body.foot_radius()+2.5
		var top:float=body.motion.elevation+body.body_height()
		var a:=Vector3(center.x-radius*2.,center.y,top+radius*2.5)
		var b:=Vector3(center.x+radius*2.,center.y,top-radius*1.5)
		assert(not is_finite(Portion.body_contact_distance(body,a,b)),"legacy center sample misses upper edge")
		var fraction:=ElementRay.body_contact_fraction(body,a,b)
		assert(is_finite(fraction) and fraction>.5 and fraction<.75)
		var found:Node=w.fire._find_body(a,b,false,[])
		assert(found==body,"short-projectile runtime must detect actual upper edge, not its center")
		assert(w.fire._body_contact.distance_to(a.lerp(b,fraction))<.001)
		# Direct vertical ray through the same actual body, plus overflight.
		var high:=Vector3(center.x,center.y,top+30.)
		var low:=Vector3(center.x,center.y,body.motion.elevation-10.)
		assert(w.fire._find_body(high,low,false,[])==body and absf(w.fire._body_contact.z-top)<.001)
		assert(w.fire._find_body(a+Vector3(0,0,100.),b+Vector3(0,0,100.),false,[])==null)
	await close_session()
	return true

func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	proof=OS.get_environment("LUNA_LIVE_CONTACT_QA")
	assert(await edge_contact_trial())
	if OS.get_environment("LUNA_EDGE_ONLY")=="1":
		print("PASS short projectile actual edge contact on two live bodies");quit();return
	for i in 8:assert(not (await trial(0,i)).is_empty())
	for slot in [1,2,3]:assert(not (await trial(slot,0)).is_empty())
	assert(not (await trial(0,0,true)).is_empty())
	assert(not (await trial(2,0,false,true)).is_empty())
	print("PASS real F6 live short contact, authored selected star and rod, eight headings, all elements, nearby creature and thin wall ",hz)
	quit()
