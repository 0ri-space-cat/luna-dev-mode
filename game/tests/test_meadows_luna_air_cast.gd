extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
var w:Node
var host:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(seconds:float):
	for i in ceili(seconds*hz):await physics_frame
	await process_frame
func key(code:Key,down:bool):
	var e:=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=down
	root.push_input(e,true)
func tap(code:Key):
	key(code,true)
	key(code,false)
func aim(p:Vector2):
	var e:=InputEventMouseMotion.new()
	e.position=p
	root.push_input(e,true)
func click(p:Vector2,down:bool):
	var e:=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.position=p
	e.pressed=down
	root.push_input(e,true)
func place(body:Node,p:Vector2):
	body.position=p
	body.motion.reset_on_surface(p,0.)
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body._sync_projection()
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://aircast_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	var a:Node=w.actor
	var luna:Node=w.moon
	w.cam.position_smoothing_enabled=false
	assert(w._fox.set_parameter("behavior_mode","IDLE") and w._fox.set_parameter("ai_enabled",false))
	place(w._fox,Vector2(825,570))
	assert(w.hud.activate_tool("wand") and w.magic.select(0))
	assert(luna._air_cast_banks.size()==8)
	var seen:Dictionary={}
	var open_geometry:Dictionary={}
	var closed_seen:Dictionary={}
	var ground_seen:Dictionary={}
	var ground_open:Dictionary={}
	for closed:bool in [false,true]:
		key(KEY_V,closed)
		await frames(.12)
		assert(w.observer.luna_eyes_open!=closed and luna.eyes_closed==closed)
		for i in 8:
			place(a,Vector2(590,493))
			await frames(.08)
			w.mana=100.
			w.magic.cooldowns[0]=0.
			var heading:StringName=luna.DIRECTIONS[i]
			var p:Vector2=w.get_viewport().get_canvas_transform()*(a.position+Vector2.from_angle(i*PI/4.)*115.)
			tap(KEY_SPACE)
			await frames(.08)
			assert(a.motion.quick_jump and not a.motion.grounded)
			# Every authored cel is registered against the true airborne body.
			for slot in 4:
				var tip:Vector2=luna.show_cast(heading,slot,a.motion.elevation,true)
				var cel:Sprite2D=luna._sprite
				var r:Dictionary=luna._air_cast_banks[String(heading)].frames[slot]
				assert(luna.source_key=="interactions/air_cast/"+String(heading) and luna.cast_pose_frame==slot and cel.material==luna.palette.pose_material and luna.palette.has_pose(luna.source_key,slot))
				var colors:Array=luna.palette.pose_rows[luna.source_key][str(slot)].rgb
				assert(cel.material.get_shader_parameter("fabric_delta").is_equal_approx(Vector3(colors[1][0],colors[1][1],colors[1][2])))
				assert(cel.texture.resource_path.ends_with(r.file))
				assert((cel.transform*Vector2(r.foot[0],r.foot[1])).distance_to(Vector2(0,-a.motion.elevation))<.01)
				assert((cel.transform*Vector2(r.tip[0],r.tip[1])).distance_to(tip-Vector2(0,a.motion.elevation))<.01)
				if r.tip_visible:assert(cel.texture.get_image().get_pixelv(Vector2i(r.tip[0],r.tip[1])).a>.5,str([heading,slot]))
				var patch:bool=r.has("closed_patch")
				assert(patch!=bool(r.get("eye_free",false)))
				assert(cel.material.get_shader_parameter("special_eye_active")== (closed and patch),str([heading,slot,closed,patch]))
				var geometry:Dictionary=luna.cast_aim_geometry(heading,slot)
				var geometry_key:="%s/%d"%[heading,slot]
				if closed:assert(geometry==open_geometry[geometry_key],str([heading,slot,geometry]))
				else:open_geometry[geometry_key]=geometry
				if closed and patch:
					var rect:Array=r.closed_patch
					var size:=cel.texture.get_size()
					assert(cel.material.get_shader_parameter("special_eye_target").is_equal_approx(Vector4(rect[0]/size.x,rect[1]/size.y,(rect[0]+rect[2])/size.x,(rect[1]+rect[3])/size.y)))
					closed_seen[geometry_key]=true
				seen[cel.texture.resource_path]=true
			# All ground variants use their own registered eye art, even when called
			# from the landing transition. Neither aim nor the source drawing changes.
			for slot in 4:
				var tip:Vector2=luna.show_cast(heading,slot,0.,false)
				var g:Dictionary=luna._ground_cast_eyes[String(heading)][slot]
				var id:="%s/%d"%[heading,slot]
				assert(g.has("closed_patch")!=bool(g.get("eye_free",false)))
				assert(luna.palette.pose_material.get_shader_parameter("special_eye_active")== (closed and g.has("closed_patch")),id)
				if closed:
					assert(ground_open[id]==tip,id)
					if g.has("closed_patch"):ground_seen[id]=true
				else:ground_open[id]=tip
			# Genuine held spell while already airborne, then a landing without releasing.
			aim(p)
			key(KEY_SHIFT,true)
			click(p,true)
			await frames(.37)
			assert(a.motion.quick_jump and w.fire.channel_active(),str([heading,a.motion.elevation,w.fire.channel_active()]))
			assert(luna.source_key.begins_with("interactions/air_cast/"),luna.source_key)
			var actual:Dictionary=luna._air_cast_banks[String(luna.direction)].frames[luna.cast_pose_frame]
			assert(luna.palette.pose_material.get_shader_parameter("special_eye_active")== (closed and actual.has("closed_patch")))
			var muzzle:Vector2=luna._sprite.to_global(Vector2(actual.tip[0],actual.tip[1]))
			assert(muzzle.distance_to(w.fire.channel_fx.to_global(w.fire.channel_fx.start))<26.,str([muzzle,w.fire.channel_fx.start]))
			await frames(.31)
			assert(a.motion.grounded and w.fire.channel_active() and luna.visual_state=="cast" and not luna.source_key.begins_with("interactions/air_cast/"),str([a.motion.grounded,luna.source_key]))
			var landing:Dictionary=luna._ground_cast_eyes[String(luna.direction)][luna.cast_pose_frame]
			assert(luna.palette.pose_material.get_shader_parameter("special_eye_active")== (closed and landing.has("closed_patch")))
			click(p,false)
			key(KEY_SHIFT,false)
			await frames(.26)
			assert(not w.fire.channel_active() and not luna.source_key.begins_with("interactions/air_cast/"))
	key(KEY_V,false)
	await frames(.12)
	assert(w.observer.luna_eyes_open and not luna.eyes_closed)
	assert(closed_seen.size()==20 and ground_seen.size()==20 and ground_open.size()==32)
	assert(seen.size()==32)
	# Only the normal spell pathway opts in, hidden/self/nudge casts keep their own poses.
	tap(KEY_SPACE)
	await frames(.08)
	luna.show_cast(&"east",luna.CAST_LEVEL,a.motion.elevation)
	assert(not luna.source_key.begins_with("interactions/air_cast/"))
	print("PASS real airborne wand cast: 32 cels both eye states, 20 authored patches + 12 rear, identical aim, actual V/Shift/Space/LMB and landing ",hz," ",root.size)
	quit()
