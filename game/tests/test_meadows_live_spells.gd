extends SceneTree
# Current playable entry, preserving the original art continuity, real
# thermal/electric response, relative flight timing and physical wall test.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const FOX:=&"MEADOWS_FOX"
const NAMES:=["fire","ice","lightning","wind"]
var hz:=60
var frame_id:=0
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func push_key(scene:Node,k:Key,down:bool):
	var e:=InputEventKey.new()
	e.physical_keycode=k;e.keycode=k;e.pressed=down
	scene.get_viewport().push_input(e,true)
func place(body:Node,p:Vector2):
	body.position=p
	body.motion.reset_on_surface(p,0.)
	body.velocity=Vector2.ZERO
	body.direction=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body._sync_projection()
func _shot(qa:String,slot:int,local_frame:int):
	if qa.is_empty() or local_frame%2!=0 or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	var picture:=root.get_texture().get_image()
	assert(picture.save_jpg(qa+"/%s-%04d.jpg"%[NAMES[slot],frame_id],.93)==OK)
	frame_id+=1
func _trial(slot:int,qa:String,wall_enabled:=false)->Dictionary:
	var host:=Session.instantiate()
	host.profile_path="user://live_spell_%d_%d_%s.json"%[OS.get_process_id(),slot,str(wall_enabled)]
	host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	await frames(9)
	var scene:Node=host.world
	var fox:Node=scene._fox
	assert(is_instance_valid(fox) and scene.fire.bodies.has(fox))
	fox.set_parameter("behavior_mode","IDLE")
	fox.set_parameter("ai_enabled",false)
	place(scene.actor,Vector2(590,493))
	place(fox,Vector2(725,493))
	scene.cam.position_smoothing_enabled=false
	if wall_enabled:
		var record:Dictionary={"bounds":Rect2(655,428,1,130),"height":250.0,"layer":1}
		scene._walls.append(record);scene._build_wall(record)
		if not scene.actor.walls.has(record):scene.actor.walls.append(record)
		if not fox.walls.has(record):fox.walls.append(record)
	await frames(4)
	assert(scene.actor.motion.grounded and fox.motion.grounded)
	var point:Vector2=scene._hack_pick_rect(fox).get_center()
	var click_world:Vector2=scene.get_viewport().get_canvas_transform().affine_inverse()*point
	var click_plane:Vector3=scene.fire.point_for_click(click_world)
	assert(Vector2(click_plane.x,click_plane.y).distance_to(fox.position)<1. and click_plane.z>3.)
	var start:Vector2=fox.position
	var health:int=fox.get_parameter("health")
	assert(scene.hud.activate_tool("wand") and scene.magic.select(slot))
	var motion:=InputEventMouseMotion.new();motion.position=point
	scene.get_viewport().push_input(motion,true)
	# Physical Shift+LMB tap; calibration is in real time, not one
	# obsolete east-only drawing or an assumed 60-frame demo.
	push_key(scene,KEY_SHIFT,true)
	for down in [true,false]:
		var click:=InputEventMouseButton.new()
		click.position=point;click.button_index=MOUSE_BUTTON_LEFT;click.pressed=down
		scene.get_viewport().push_input(click,true)
	push_key(scene,KEY_SHIFT,false)
	assert(scene.fire.clock>=0. and scene.fire.releases==0)
	var release_at:=-1
	var contact_at:=-1
	var aimed:=-1
	var direction:StringName=&""
	var saw_hold:=false
	var saw_lower:=false
	var saw_raise:=false
	var saw_windup_middle:=false
	var saw_recover_middle:=false
	var recovered:=false
	frame_id=0
	for i in ceili(1.05*hz):
		await physics_frame
		var cel_index:int=scene.moon.cast_pose_frame
		if scene.fire.releases==0 and cel_index==scene.moon.CAST_READY:saw_raise=true
		if scene.fire.releases==0 and cel_index==scene.moon.CAST_MIDDLE:saw_windup_middle=true
		if scene.fire.releases==1 and release_at<0:
			release_at=i
			assert(scene.mana<100.)
			aimed=cel_index;direction=scene.moon.direction
			assert(aimed in [scene.moon.CAST_LEVEL,scene.moon.CAST_MIDDLE,scene.moon.CAST_LOWER])
		if contact_at<0 and not scene.fire.terminal.is_empty():contact_at=i
		if release_at>=0 and scene.fire._hold_wand():
			assert(scene.moon.cast_pose_frame==aimed and scene.moon.direction==direction)
			var clip:Dictionary=scene.moon._catalog[scene.moon.cast_bank(direction)]
			var cel:Dictionary=clip.frames[aimed]
			var sprite:Sprite2D=scene.moon._sprite
			assert(sprite.texture==scene.moon._cast_cels(direction)[aimed] and sprite.material==scene.moon.palette.pose_material)
			var sole:=Vector2(cel.foot[0],cel.foot[1])
			var tip:=Vector2(cel.tip[0],cel.tip[1])
			var grip:=Vector2(cel.grip[0],cel.grip[1])
			assert(is_equal_approx(sprite.scale.y*float(clip.drawn_height),scene.moon.IDLE_HEIGHT_WORLD*scene.moon.body_visual_size*scene.moon.body_squeeze_ratio*scene.moon.visual_scale_factor))
			assert((sprite.transform*sole).length()<.05)
			assert((sprite.transform*tip-sprite.transform*grip).length()>scene.moon.IDLE_HEIGHT_WORLD*scene.moon.body_visual_size*.10)
			assert((scene.actor.position+sprite.transform*tip).distance_to(scene.fire._visual_muzzle)<.05)
			saw_hold=true
		elif release_at>=0 and scene.fire._recovery_age>=0.:
			if cel_index==scene.moon.CAST_MIDDLE:saw_recover_middle=true
			if cel_index==scene.moon.CAST_LOWER:saw_lower=true
		if release_at>=0 and scene.fire.clock<0. and cel_index<0:recovered=true
		if not wall_enabled:await _shot(qa,slot,i)
	assert(scene.fire.releases==1 and release_at>=0 and absf(float(release_at)/hz-scene.fire.release_time(slot))<=2./hz and contact_at>=release_at)
	assert(saw_raise and saw_windup_middle and saw_recover_middle and saw_lower and recovered and (saw_hold or wall_enabled),str([slot,saw_raise,saw_windup_middle,saw_recover_middle,saw_lower,recovered,saw_hold]))
	if wall_enabled:
		assert(scene.fire.terminal==&"wall" and scene.fire.last_receiver.is_empty() and fox.get_parameter("health")==health)
	else:
		match slot:
			0:
				assert(scene.fire.last_receiver==FOX and fox.thermal_state.get("mode")=="burn")
				assert(fox.get_parameter("health")<health)
				assert(scene._fox_cel._fox_material.get_shader_parameter("heat")>.9)
				var flame:Node2D=scene.fire._cues[fox]
				assert(flame.z_index<scene._fox_cel.z_index and flame.get_parent()==fox)
				assert(flame.target_bounds.has_area() and flame.strength>.9)
				var burned_hp:int=fox.get_parameter("health")
				await frames(ceili(1.3*hz))
				assert(fox.get_parameter("health")<burned_hp)
			1:
				assert(scene.fire.last_receiver==FOX and fox.thermal_state.get("mode")=="frozen")
				assert(scene.fire._frozen_cues[fox].drawable and fox.position.is_equal_approx(start))
				assert(fox.get_parameter("health")==health and not fox._can_act())
				for i in ceili(8.*hz):
					if fox.thermal_state.is_empty():break
					await physics_frame
				await frames(2)
				assert(fox._can_act() and not scene.fire._frozen_cues[fox].drawable and fox.get_parameter("health")==health)
			2:
				assert(scene.fire.last_receiver==FOX and fox.get_parameter("health")<health and not fox.electric_charge.is_empty())
				assert(absf(scene.fire.impact_pos.x-fox.position.x)<fox.foot_radius()+3.)
			3:
				assert(scene.fire.terminal==&"gust" and fox.position.x>start.x+30. and fox.get_parameter("health")==health,str([fox.position,start]))
				assert(is_equal_approx(scene.fire._gust_origin.distance_to(scene.fire._gust_end),scene.fire.MEADOW_GUST_REACH))
	assert(not scene.magic.cooldowns.is_empty())
	host.queue_free()
	await process_frame;await process_frame
	return {"release":release_at,"contact":contact_at,"travel":contact_at-release_at}

func _verify_body_continuity() -> void:
	const LUNA_ASSETS := "res://assets/meadows_slice/characters/luna/"
	var idle := Image.load_from_file(LUNA_ASSETS + "empty/idle/east.webp")
	idle.convert(Image.FORMAT_RGBA8)
	for pose in ["ready","middle","aim","lower"]:
		var art := Image.load_from_file(LUNA_ASSETS + "wand/east-master/" + pose + ".png")
		art.convert(Image.FORMAT_RGBA8)
		assert(art.get_height() == idle.get_height())
		for y in range(idle.get_height()):
			for x in range(idle.get_width()):
				var side_edge := 69 if y < 143 else (68 if y < 154 else (67 if y < 168 else 66))
				var backpack := y >= 121 and y <= 175 and x <= side_edge
				if y >= 114 and y < 192 and not backpack:
					continue
				var original := idle.get_pixel(x,y)
				if original.a > 0.0:
					assert(original == art.get_pixel(x,y), "Original protected body pixels stay unchanged.")



func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	_verify_body_continuity()
	var qa:=OS.get_environment("MEADOWS_LIVE_SPELLS_QA")
	if not qa.is_empty():DirAccess.make_dir_recursive_absolute(qa)
	var results:=[]
	var capture_from:=OS.get_environment("MEADOWS_LIVE_SPELLS_QA_FROM")
	for i in 4:
		results.append(await _trial(i,qa if capture_from.is_empty() or i>=int(capture_from) else ""))
	assert(results[2].travel<=results[0].travel and results[0].travel<=results[1].travel,str(results))
	if hz==60:assert(results[2].travel<results[0].travel,str(results))
	assert(results[3].travel==0)
	await _trial(2,"",true)
	print("PASS live spells: protected original pixels, authored physical phases and four living contacts, thermal expiry, thin wall ",hz," ",results)
	quit()
