extends SceneTree
# Real keyboard input through the ordinary game session and actual art nodes.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
var w:Node
var host:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func tap(code:Key):
	for down in [true,false]:
		var event:=InputEventKey.new()
		event.keycode=code
		event.physical_keycode=code
		event.pressed=down
		w.get_viewport().push_input(event,true)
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
	host.profile_path="user://jump_art_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(12)
	w=host.world
	var actor:Node=w.actor
	var luna:Node=w.moon
	assert(w._fox.set_parameter("behavior_mode","IDLE"))
	place(w._fox,Vector2(730,493))
	place(actor,Vector2(590,493))
	await frames(5)
	assert(luna._jump_banks.size()==8)
	var unique:Dictionary={}
	for i in 8:
		var facing:StringName=luna.DIRECTIONS[i]
		var tool:String="remote" if i%2==0 else "compass"
		assert(w.hud.activate_tool(tool))
		luna.direction=facing
		await frames(2)
		var seen:Dictionary={}
		var first_scale:=0.
		var ground_land:=false
		tap(KEY_SPACE)
		for j in range(hz+10):
			await physics_frame
			if luna.visual_state!="jump":continue
			var slot:int=luna.jump_frame
			assert(slot>=0 and slot<4 and luna.direction==facing and luna.source_key=="interactions/jump/"+String(facing))
			var cel:Sprite2D=luna._sprite
			var row:Dictionary=luna._jump_banks[String(facing)].frames[slot]
			assert(cel.material==luna.palette.pose_material and luna.palette.has_pose(luna.source_key,slot) and not cel.flip_h and cel.texture!=null)
			var colors:Array=luna.palette.pose_rows[luna.source_key][str(slot)].rgb
			assert(cel.material.get_shader_parameter("fabric_delta").is_equal_approx(Vector3(colors[1][0],colors[1][1],colors[1][2])))
			if first_scale<=0.:first_scale=cel.scale.x
			assert(is_equal_approx(cel.scale.x,first_scale) and is_equal_approx(cel.scale.y,first_scale))
			var root_pos:Vector2=cel.transform*Vector2(row.foot[0],row.foot[1])
			assert(absf(root_pos.x)<.01 and absf(root_pos.y+actor.motion.elevation)<24.,str(root_pos))
			if slot==3:
				assert(actor.motion.grounded and not actor.motion.quick_jump)
				ground_land=true
			var grip:Vector2=luna.right_hand_grip()
			var expected:Vector2=cel.transform*Vector2(row.grip[0],row.grip[1])
			assert(luna.has_hand_grip() and grip.is_equal_approx(expected))
			assert(cel.texture.get_image().get_pixelv(Vector2i(row.grip[0],row.grip[1])).a>.6)
			w._present_equipped_art()
			assert(w._equipped_art.visible and w._equipped_art.position.is_equal_approx(grip))
			seen[slot]=true
			unique[cel.texture.resource_path]=true
		assert(seen.size()==4 and ground_land and actor.motion.grounded and luna.visual_state!="jump",str([facing,seen,ground_land,luna.visual_state]))
	assert(unique.size()==32)
	# Held-eye front jump stays on existing eye-closure-compatible art,
	# not an open-eye jump cel. Genuine physics still occurs.
	luna.direction=&"south"
	w.observer.luna_eyes_open=false
	tap(KEY_SPACE)
	await frames(4)
	assert(actor.motion.quick_jump and luna.visual_state!="jump")
	w.observer.luna_eyes_open=true
	await frames(hz)
	assert(actor.motion.grounded and luna.visual_state!="jump")
	print("PASS Luna drawn jump art: 8 real facings, 32 cels, body anchors, tool grip, ground-only landing, eye context ",hz," ",root.size)
	quit()
