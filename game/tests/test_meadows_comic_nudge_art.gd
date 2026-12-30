extends SceneTree
# Sprite registration and actual equipped tool through the real playable
# session. This checks art selection/anchors, not the native GPU pixels.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
var w:Node
var host:Node
var hz:=60
var proof:=OS.get_environment("LUNA_NUDGE_ART_PROOF")
var shots:Dictionary={}
var low:=OS.get_environment("LUNA_NUDGE_LOW")=="1"
func source_prefix()->String:return "interactions/nudge_low/" if low else "interactions/nudge/"
func shot(key:String,slot:int,closed:bool)->void:
	if proof.is_empty():return
	var direction:=key.get_slice("/",0)
	if direction not in ["east","south_west","north"] or (closed and direction!="east"):return
	var label:=key.replace("/","_")+"_%d_%s"%[slot,"closed" if closed else "open"]
	if shots.has(label):return
	shots[label]=true
	RenderingServer.frame_post_draw.connect(func():
		if w.moon.visual_state!="nudge" or w.moon.source_key!=source_prefix()+key or w.moon.nudge_frame!=slot or w.moon.eyes_closed!=closed:
			shots.erase(label)
			return
		assert(root.get_texture().get_image().save_png(proof.path_join(label+".png"))==OK),CONNECT_ONE_SHOT)

func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func place(body:Node,p:Vector2):
	body.position=p
	body.motion.reset_on_surface(p,0.)
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body._sync_projection()
func swat(point:Vector2):
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.pressed=down
		e.position=point
		e.button_index=MOUSE_BUTTON_RIGHT
		w.get_viewport().push_input(e,true)

func trial(direction:String,mode:String,closed:=false)->bool:
	var a:Node=w.actor
	var fox:Node=w._fox
	var point:=Vector2(650,493)
	var angle:float=float(w.moon.DIRECTIONS.find(StringName(direction)))*PI/4.0
	var side:=Vector2.from_angle(angle)
	place(a,point)
	place(fox,point+side*(42. if low else 58.))
	await frames(3)
	var before:int=w.comic_nudge.contacts
	var screen:Vector2=w._hack_pick_rect(fox).get_center()
	swat(screen)
	assert(w.comic_nudge.busy())
	var key:=direction+"/"+mode
	var used:Dictionary={}
	var reference_scale:=Vector2.ZERO
	assert(w.comic_nudge.low_contact==low,str([direction,mode,low,w.comic_nudge.low_contact,fox.body_size]))
	var bank:Dictionary=(w.moon._nudge_low_banks if low else w.moon._nudge_banks)[key]
	for i in ceili(.35*hz):
		await physics_frame
		if w.moon.visual_state!="nudge":continue
		assert(w.moon.source_key==source_prefix()+key and not w.moon._sprite.flip_h,str([mode,w.moon.source_key]))
		var slot:int=w.moon.nudge_frame
		assert(slot in [0,1,2])
		var frame:Dictionary=bank.frames[slot]
		var art:Sprite2D=w.moon._sprite
		assert(art.texture.resource_path.ends_with(frame.file),art.texture.resource_path)
		var foot:=Vector2(float(frame.foot[0]),float(frame.foot[1]))
		assert((art.transform*foot).distance_to(Vector2(0,-a.motion.elevation))<.01)
		assert(art.material==w.moon.palette.pose_material and w.moon.palette.has_pose(w.moon.source_key,slot))
		var colors:Array=w.moon.palette.pose_rows[w.moon.source_key][str(slot)].rgb
		assert(w.moon.eyes_closed==closed)
		var has_patch:bool=frame.has("closed_patch")
		assert(has_patch!=bool(frame.get("eye_free",false)))
		assert(art.material.get_shader_parameter("special_eye_active")== (closed and has_patch),str([key,slot,closed,has_patch]))
		if closed and has_patch:
			var r:Array=frame.closed_patch
			var size:=art.texture.get_size()
			assert(art.material.get_shader_parameter("special_eye_target").is_equal_approx(Vector4(r[0]/size.x,r[1]/size.y,(r[0]+r[2])/size.x,(r[1]+r[3])/size.y)))
		assert(art.material.get_shader_parameter("fabric_delta").is_equal_approx(Vector3(colors[1][0],colors[1][1],colors[1][2])))
		if reference_scale==Vector2.ZERO:reference_scale=art.scale
		assert(art.scale.is_equal_approx(reference_scale),"no scaling between attack cels")
		if mode=="tool":
			assert(w.moon.has_hand_grip() and is_instance_valid(w._equipped_art) and w._equipped_art.visible and not w._equipped_art.show_behind_parent)
			assert(art.texture.get_image().get_pixelv(Vector2i(frame.grip[0],frame.grip[1])).a>.6)
			var grip:=Vector2(float(frame.grip[0]),float(frame.grip[1]))
			assert(w.moon.right_hand_grip().distance_to(art.transform*grip)<.01)
			assert(w._equipped_art.position.distance_to(w.moon.right_hand_grip())<.01,"actual pult stays attached to authored grip")
		else:
			assert(not w.moon.has_hand_grip() and not w._equipped_art.visible,"no borrowed item in palm/wand artwork")
		used[slot]=true
		shot(key,slot,closed)
	assert(used.size()==3,str([key,used]))
	assert(w.comic_nudge.contacts==before+1)
	await frames(3)
	assert(w.moon.visual_state!="nudge" and w.moon.nudge_frame<0)
	assert(not w.moon.palette.pose_material.get_shader_parameter("special_eye_active"))
	return true

func hold_eyes(on:bool):
	var e:=InputEventKey.new()
	e.pressed=on;e.keycode=KEY_V;e.physical_keycode=KEY_V
	w.get_viewport().push_input(e,true)
	await frames(3)
	assert(w.observer.luna_eyes_open!=on and w.moon.eyes_closed==on)
	if not proof.is_empty():
		# Compare the settled visual state, not the intentional fade while
		# the player opens or closes their eyes between groups of captures.
		await frames(ceili((w.EYE_TRANSITION_SECONDS+.08)*hz))
		assert(is_equal_approx(w._eye_clock,1.0 if on else 0.0))
func all_trials(mode:String):
	for closed:bool in [false,true]:
		await hold_eyes(closed)
		for n in w.moon.DIRECTIONS:
			assert(await trial(n,mode,closed))
	await hold_eyes(false)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://comic_art_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(12)
	w=host.world
	w.cam.position_smoothing_enabled=false
	assert(w._fox.set_parameter("behavior_mode","IDLE"))
	assert(w.moon._nudge_banks.size()==24 and w.moon._nudge_low_banks.size()==24)
	if not low:assert(w._fox.set_parameter("size",1.9))
	assert(w.hud.activate_tool("wand"))
	await all_trials("wand")
	assert(w.hud.activate_tool("remote"))
	await all_trials("tool")
	assert(w.hud.activate_tool("wand"))
	var drop:=Vector2(530,493)
	assert(w.projection.drop_at(drop,w._entity_location(drop)))
	w._restore_ground_wand(drop,0.0)
	await all_trials("palm")
	if not proof.is_empty() and shots.size()!=36:
		push_error(str(["native nudge capture count",shots.size(),shots.keys()]))
		quit(1)
		return
	print("PASS comic nudge art: 72 native cels, all directions, actual V, fixed soles, registered held grip, actual wand/tool/palm, recovery and relative-height selection; low=",low," ",hz)
	quit()
