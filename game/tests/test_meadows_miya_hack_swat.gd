extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Registry=preload("res://scripts/meadows/meadow_named_heroes.gd")
const Reaction=preload("res://scripts/meadows/meadow_named_hack_reactions.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
var host:Node
var w:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(seconds:float):
	for i in ceili(seconds*hz):await physics_frame
	await process_frame
func place(b:Node,p:Vector2)->bool:
	return Travel._place(w,b,p,0.,w._entity_location(p))
func open_editor(b:Node)->bool:
	var rect:Rect2=w._hack_pick_rect(b)
	var p:=Vector2.INF
	for v:Vector2 in [Vector2(.5,.5),Vector2(.5,.7),Vector2(.5,.85),Vector2(.4,.55),Vector2(.6,.55)]:
		var candidate:=rect.position+rect.size*v
		if w._pick_ordinary_item(candidate)==b:
			p=candidate
			break
	if not p.is_finite():return false
	for down in [true,false]:
		var click:=InputEventMouseButton.new()
		click.position=p
		click.button_index=MOUSE_BUTTON_LEFT
		click.pressed=down
		root.push_input(click,true)
	return w.editor.visible and w._target==b.entity_id
func footer(label:String)->bool:
	for node:Node in w.editor.get_children():
		if node is Button and node.tooltip_text==label and not node.disabled:
			node.pressed.emit()
			return true
	return false
func key_event(code:Key,down:bool):
	var e:=InputEventKey.new()
	e.pressed=down
	e.keycode=code
	e.physical_keycode=code
	root.push_input(e,true)
func face_east():
	key_event(KEY_D,true)
	await frames(.08)
	key_event(KEY_D,false)
	await frames(.12)
func actual_pose(b:Node)->String:
	var art:Node=b.get_meta(&"named_hero_visual")
	return art._sprite.texture.resource_path.get_file().get_basename() if art._sprite.texture.resource_path.contains("/warning/") else ""
func assert_recoil_palette(heading:StringName):
	var key:="interactions/hack_recoil/"+String(heading)
	var mat:ShaderMaterial=w.moon._sprite.material
	assert(mat==w.moon.palette.pose_material and w.moon.palette.has_pose(key,0))
	var row:Dictionary=w.moon.palette.pose_rows[key]["0"]
	var idle:Dictionary=w.moon.palette.pose_rows["empty/idle/"+String(heading)]["0"]
	assert(row.rgb==idle.rgb and mat.get_shader_parameter("cel_y")==Vector2(7.,567.))
	for i in w.moon.palette.UNIFORMS.size():
		var delta:Array=idle.rgb[i]
		var expected:=Vector3(delta[0],delta[1],delta[2])
		assert(mat.get_shader_parameter(w.moon.palette.UNIFORMS[i]).is_equal_approx(expected))
	assert(float(mat.get_shader_parameter("idle_weight"))==0. and not mat.get_shader_parameter("special_eye_active"))
func other_direction(m:Node,heading:StringName,facing:Vector2):
	assert(place(w.actor,Vector2(650,430)) and place(m,Vector2(525,460)))
	m.walk_remaining=3.
	m.walk_heading=Vector2.ZERO
	w.moon.show_pose(Vector2.ZERO,0.,false,w.actor.motion.elevation,facing)
	await frames(.1)
	assert(w.moon.direction==heading and open_editor(m) and footer("Удалить"))
	assert(m.miya_swat.get("phase")=="APPROACH",str([heading,m.miya_swat,Reaction._grip(w),Reaction._goal(w,m,1)]))
	var touched:=false
	var recoiled:=false
	for i in hz*3:
		await physics_frame
		await process_frame
		if m.miya_swat.get("phase")=="TOUCH":
			var grip:=Reaction._grip(w)
			assert(grip.is_finite() and Reaction.palm_world(m,m.miya_swat.face).distance_to(grip)<=Reaction.CONTACT_EPS)
			touched=true
		if w.moon.visual_state=="hack_recoil":
			assert(w.moon._sprite.texture.resource_path.ends_with("/hack_recoil/"+String(heading)+".webp") and w.moon.has_hand_grip())
			assert_recoil_palette(heading)
			recoiled=true
		if m.miya_swat.is_empty():break
	assert(touched and recoiled,str([heading,touched,recoiled,m.miya_swat]))

func proof(name:String):
	var dest:=OS.get_environment("LUNA_MIYA_SWAT_PROOF")
	if dest.is_empty() or DisplayServer.get_name()=="headless":return
	DirAccess.make_dir_recursive_absolute(dest)
	await process_frame
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	assert(image.save_png(dest.path_join(name+".png"))==OK)

func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://miya_swat_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.25)
	w=host.world
	assert(place(w.actor,Vector2(280,440)) and place(w._fox,Vector2(540,575)))
	assert(w._fox.set_parameter("ai_enabled",false) and w.hud.activate_tool("wand"))
	w.moon.show_pose(Vector2.ZERO,0.,false,w.actor.motion.elevation,Vector2.RIGHT)
	await frames(.08)
	assert(w.moon.direction==&"east" and w.moon.visual_state=="idle",str([w.moon.direction,w.moon.visual_state]))
	var id:=Registry.base_id("miya")
	var m:Node=w.spawn_named_hero("miya",Vector2(395,460),0.,id)
	assert(is_instance_valid(m))
	m.walk_remaining=3.
	m.walk_heading=Vector2.ZERO
	await frames(.1)
	var health:int=w.actor.get_parameter("health")
	var count:int=w.entities.count_live()
	var before:=Vector2(m.position)
	var luna_at:=Vector2(w.actor.position)
	assert(open_editor(m) and footer("Удалить"))
	assert(not w.editor.visible and w.pause_world.mode.is_empty())
	assert(m.miya_swat.get("phase")=="APPROACH",str([m.miya_swat,m.hack_warning_remaining,w.moon.visual_state,w.moon.direction,Reaction._grip(w),Reaction._goal(w,m,-1),w.actor.position,m.position]))
	for i in hz*2:
		await physics_frame
		await process_frame
		if m.miya_swat.get("phase")=="RAISE":break
	assert(m.miya_swat.get("phase")=="RAISE",str([m.miya_swat,m.position,w.actor.position]))
	assert(m.position.distance_to(before)>10. and w.actor.position.distance_to(luna_at)<.01)
	assert(w.world_clock.set_pace_scale(0.))
	var stop:Dictionary=m.miya_swat.duplicate(true)
	await frames(.3)
	assert(m.miya_swat==stop)
	var saved:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w),"",true,true))
	var forged:=saved.duplicate(true)
	for row:Dictionary in forged.world.entities:
		if row.id==id:row.hero_walk.swat.face=0
	assert(not w.restore_meadow_profile(forged))
	for row:Dictionary in saved.world.entities:
		if row.id==id:assert(preload("res://scripts/meadows/meadow_named_hero_body.gd").valid_walk(row.hero_walk),str(row.hero_walk))
	assert(w.restore_meadow_profile(saved),str(saved.world.named_hero_pairs))
	m=w.entities.get_entity(id)
	assert(m.miya_swat.phase=="RAISE" and w.world_clock.set_pace_scale(1.))
	var seen:Dictionary={}
	var hit_grip:=Vector2.INF
	var recoil_grip:=Vector2.INF
	for i in hz*2:
		await physics_frame
		await process_frame
		var phase:String=m.miya_swat.get("phase","")
		var pose:=actual_pose(m)
		if not pose.is_empty():seen[pose]=true
		if phase=="TOUCH":
			var grip:=Reaction._grip(w)
			assert(grip.is_finite() and Reaction.palm_world(m,m.miya_swat.face).distance_to(grip)<=Reaction.CONTACT_EPS)
			if not hit_grip.is_finite():await proof("touch")
			hit_grip=grip
			assert(pose=="touch")
		if w.moon.visual_state=="hack_recoil":
			if not recoil_grip.is_finite():await proof("recoil")
			recoil_grip=w.moon.to_global(w.moon.right_hand_grip())
			assert(w.moon.has_hand_grip() and w.moon._sprite.texture.resource_path.ends_with("/hack_recoil/east.webp"))
			assert_recoil_palette(&"east")
		if phase.is_empty():break
	assert(hit_grip.is_finite() and recoil_grip.is_finite() and recoil_grip.y<hit_grip.y-15.,str([hit_grip,recoil_grip,seen]))
	assert(seen.has("raise") and seen.has("touch") and seen.has("follow") and m.miya_swat.is_empty())
	assert(w.actor.get_parameter("health")==health and w.entities.count_live()==count and w.actor.position.distance_to(luna_at)<.1)
	# If Luna moves, the hand no longer lines up. No fake contact/recoil.
	assert(place(m,Vector2(395,460)))
	m.walk_remaining=3.
	m.walk_heading=Vector2.ZERO
	await frames(.1)
	assert(open_editor(m) and footer("Удалить"))
	assert(not m.miya_swat.is_empty())
	assert(place(w.actor,Vector2(150,550)))
	await frames(.3)
	assert(m.miya_swat.is_empty() and w.moon.visual_state!="hack_recoil")
	assert(w.actor.get_parameter("health")==health and w.entities.count_live()==count)
	# If she is looking north, the available side/front recoil artwork
	# cannot be used. The existing warning still works without a fake hit.
	assert(place(w.actor,Vector2(280,440)) and place(m,Vector2(395,460)))
	w.moon.show_pose(Vector2.ZERO,0.,false,w.actor.motion.elevation,Vector2.UP)
	m.walk_remaining=3.
	m.walk_heading=Vector2.ZERO
	await frames(.1)
	assert(open_editor(m) and footer("Удалить"))
	assert(m.miya_swat.is_empty() and m.hack_warning_remaining>0.)
	await frames(.15)
	assert(actual_pose(m)=="east" and w.moon.visual_state!="hack_recoil")
	assert(open_editor(m))
	assert(w.commit_target(m.entity_id,{"size":1.1}) and is_equal_approx(m.body_size,1.1))
	await frames(.8)
	await other_direction(m,&"west",Vector2.LEFT)
	await other_direction(m,&"south",Vector2.DOWN)
	# Restore the captured actual in-progress state to the history ring.
	# Switching to Time Button interrupts the gesture (wand is no longer
	# held); rewind restores the original stage with the original tool.
	assert(w.restore_meadow_profile(saved))
	m=w.entities.get_entity(id)
	assert(w.world_clock.set_pace_scale(1.))
	w.world_history.reset()
	await frames(.06)
	assert(w.hud.activate_tool("time-button"))
	w.utility_artifacts.time_direction="FORWARD"
	w.utility_artifacts.time_forward.qa_disable_episodes=true
	assert(w.world_clock.set_pace_scale(4.))
	var e:=InputEventMouseMotion.new()
	e.position=w.hud.tool_center()
	root.push_input(e,true)
	key_event(KEY_E,true)
	key_event(KEY_E,false)
	assert(w.utility_artifacts.time_forward.active())
	while w.utility_artifacts.time_forward.active():await physics_frame
	assert(w.utility_artifacts.time_forward.last_result=="COMPLETED" and m.miya_swat.is_empty())
	assert(w.world_clock.set_pace_scale(1.))
	w.utility_artifacts.time_direction="REWIND"
	key_event(KEY_E,true)
	key_event(KEY_E,false)
	for i in 12:
		await process_frame
		if host!=current_scene:break
	assert(host!=current_scene)
	host=current_scene
	w=host.world
	m=w.entities.get_entity(id)
	assert(m.miya_swat.get("phase")=="RAISE" and w.hud.active_tool()=="wand" and w.entities.count_live()==count)
	print("PASS Miya physical comic hand tap: real palm registration, safe approach, reaction cels and Luna's recoil, no damage/forced movement, STOP/save restore and interruption ",hz," ",root.size)
	quit()
