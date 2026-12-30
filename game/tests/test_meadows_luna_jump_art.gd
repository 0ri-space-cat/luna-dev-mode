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
			assert(not w._equipped_art.visible) # Selection alone is not use.
			w._render_registered_tool(tool)
			assert(w._equipped_art.visible and w._equipped_art.position.is_equal_approx(grip))
			w._present_equipped_art()
			seen[slot]=true
			unique[cel.texture.resource_path]=true
		assert(seen.size()==4 and ground_land and actor.motion.grounded and luna.visual_state!="jump",str([facing,seen,ground_land,luna.visual_state]))
	assert(unique.size()==32)
	# Same real ballistic phase/contacts through held V, without switching
	# into a grounded fallback during a jump with visible eyes.
	var closed_unique:Dictionary={}
	var rear_unique:Dictionary={}
	var down:=InputEventKey.new()
	down.keycode=KEY_V;down.physical_keycode=KEY_V;down.pressed=true
	w.get_viewport().push_input(down,true)
	await frames(3)
	assert(not w.observer.luna_eyes_open and luna.eyes_closed)
	for i in 8:
		var facing:StringName=luna.DIRECTIONS[i]
		luna.direction=facing
		await frames(2)
		tap(KEY_SPACE)
		var seen:Dictionary={}
		for j in range(hz+10):
			await physics_frame
			if luna.visual_state!="jump":continue
			var row:Dictionary=luna._jump_banks[String(facing)].frames[luna.jump_frame]
			var cel:Sprite2D=luna._sprite
			var rear:bool=row.get("eye_free",false)
			var expected:String=row.file if rear else row.closed_file
			assert(cel.texture.resource_path.ends_with("/"+expected),str([facing,luna.jump_frame,cel.texture.resource_path,expected]))
			assert(luna.eyes_closed and luna.has_hand_grip() and luna.right_hand_grip().is_equal_approx(cel.transform*Vector2(row.grip[0],row.grip[1])))
			assert(cel.material==luna.palette.pose_material)
			seen[luna.jump_frame]=true
			if rear:rear_unique[expected]=true
			else:closed_unique[expected]=true
		assert(seen.size()==4 and actor.motion.grounded,str([facing,seen]))
	assert(closed_unique.size()==20 and rear_unique.size()==12)
	var up:=InputEventKey.new()
	up.keycode=KEY_V;up.physical_keycode=KEY_V;up.pressed=false
	w.get_viewport().push_input(up,true)
	await frames(3)
	assert(w.observer.luna_eyes_open and not luna.eyes_closed and actor.motion.grounded and luna.visual_state!="jump")
	print("PASS Luna jump: 32 original cels, 20 authored closed eyes and 12 eye-free rear cels, all directions, actual V/Space, unchanged contact and grip ",hz," ",root.size)
	quit()
