extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Attack=preload("res://scripts/meadows/meadow_attack_drive.gd")
const FoxArt=preload("res://scripts/meadows/meadow_fox_visual.gd")
const AdventureParams=preload("res://scripts/skeleton/entity_parameters_2d.gd")
var w:Node
var hz:=60
var proof:=OS.get_environment("LUNA_ATTACK_PROOF")
var shots:Dictionary={}
func shot(label:String,tracked:Sprite2D=null,expected_flip:=false)->void:
	if proof.is_empty() or shots.has(label):return
	shots[label]=true
	# Capture completed native frames only; no extra game tick is awaited by
	# the phase assertion. The scene and its actual physics remain live.
	RenderingServer.frame_post_draw.connect(func():
		if tracked!=null and (not is_instance_valid(tracked) or tracked.flip_h!=expected_flip):
			shots.erase(label)
			return
		var result:=root.get_texture().get_image().save_png(proof.path_join(label+".png"))
		assert(result==OK),CONNECT_ONE_SHOT)

func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func hack(b:Node):
	var p:Vector2=w._hack_pick_rect(b).get_center()
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.position=p
		e.button_index=MOUSE_BUTTON_LEFT
		e.pressed=down
		root.push_input(e,true)
	assert(w.editor.visible and w._target==b.entity_id)
func place(b:Node,p:Vector2):
	b.position=p
	b.motion.reset_on_surface(p,0.)
	b.velocity=Vector2.ZERO
	b._impulse_velocity=Vector2.ZERO
	b._sync_projection()
func gait_value(art:Sprite2D)->float:
	return art._fox_step_phase if art.fox_motion else art.gait
func slow_retreat(body:Node,art:Sprite2D,label:String,from_right:bool)->bool:
	var luna:Node=w.actor
	var at:=Vector2(650,460)
	var gap:float=luna.foot_radius()+body.foot_radius()+4.
	var side:=1. if from_right else -1.
	place(luna,at)
	place(body,at+Vector2(gap*side,0.))
	assert(body.set_parameter("ai_enabled",true))
	await frames(3)
	# At the edge of actual contact, the lowest nonzero speeds still have
	# genuine movement, much smaller than the former idle pixel threshold.
	assert(body.set_parameter("speed",.04))
	assert(body.set_parameter("behavior_mode","ATTACK"))
	var hp:int=luna.get_parameter("health")
	var previous:Vector2=body.position
	var moves:=0
	var reversed:=0
	var gait_at_retreat:float=-1.
	var last_gait:float=-1.
	for i in hz*3:
		await physics_frame
		var cycle:Dictionary=Attack.state(body)
		var travel:Vector2=body.position-previous
		previous=body.position
		if cycle.get("phase")=="RETREAT" and absf(travel.x)>.015 and travel.dot(luna.position.direction_to(body.position))>.015:
			moves+=1
			var gait_now:=gait_value(art)
			if gait_at_retreat<0.:gait_at_retreat=gait_now
			last_gait=gait_now
			if art.flip_h!=(travel.x<0.):reversed+=1
			else:shot(label+"-slow-retreat",art,art.flip_h)
		if luna.get_parameter("health")==hp-1 and cycle.get("phase")=="RECOVER":break
	print("QA ",label," slow retreat facing: wrong ",reversed," / ",moves,", gait ",gait_at_retreat," -> ",last_gait)
	if not (moves>3 and reversed==0 and not is_equal_approx(gait_at_retreat,last_gait) and luna.get_parameter("health")==hp-1):
		return false
	assert(body.set_parameter("behavior_mode","IDLE"))
	await frames(4)
	return true

func slow_chase(body:Node,art:Sprite2D,from_right:bool)->bool:
	var luna:Node=w.actor
	var at:=Vector2(650,460)
	var side:=1. if from_right else -1.
	place(luna,at)
	place(body,at+Vector2(105.*side,0.))
	assert(body.set_parameter("speed",.04) and body.set_parameter("behavior_mode","CHASE"))
	await frames(3)
	var before:Vector2=body.position
	var gait_before:=gait_value(art)
	var hp:int=luna.get_parameter("health")
	await frames(hz)
	if before.distance_to(body.position)<1. or is_equal_approx(gait_before,gait_value(art)) or art.flip_h!=from_right or luna.get_parameter("health")!=hp:return false
	assert(body.set_parameter("speed",0.))
	await frames(3)
	before=body.position
	gait_before=gait_value(art)
	await frames(hz/2)
	if before.distance_to(body.position)>.001 or not is_equal_approx(gait_before,gait_value(art)):return false
	assert(body.set_parameter("behavior_mode","IDLE"))
	await frames(3)
	return true

func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	var h=Session.instantiate()
	h.profile_path="user://attack_%d.json"%OS.get_process_id()
	h.display_path=h.profile_path+".cfg"
	root.add_child(h)
	current_scene=h
	await frames(9)
	w=h.world
	w.cam.position_smoothing_enabled=false
	var f:Node=w._fox
	var luna:Node=w.actor
	place(luna,Vector2(590,440))
	place(f,Vector2(695,440))
	assert(not AdventureParams.new().normalize("fox","behavior_mode","ATTACK").ok)
	assert(w.parameters.normalize("fox","behavior_mode","ATTACK").ok)
	assert(w.hud.activate_tool("wand"))
	hack(f)
	var spec:Dictionary=w.target_schema(f.entity_id)
	var field:Dictionary=spec.tabs["Поведение"].filter(func(field):return field.id=="behavior_mode")[0]
	assert(field.choices.any(func(c):return c.value=="ATTACK" and c.name=="Атакует"))
	var start_hp:int=luna.get_parameter("health")
	assert(w.commit_target(f.entity_id,{"behavior_mode":"CHASE","target_group":"LUNA","speed":1.5}))
	w.close_target()
	await frames(hz*3)
	var chase_distance:float=f.position.distance_to(luna.position)
	assert(chase_distance>=f.foot_radius()+luna.foot_radius()+7. and chase_distance<55.,"CHASE gap: %s"%chase_distance)
	assert(luna.get_parameter("health")==start_hp,"no ordinary chase damage")
	shot("01-fox-chase-gap")
	hack(f)
	assert(w.commit_target(f.entity_id,{"behavior_mode":"ATTACK","target_group":"LUNA"}))
	w.close_target()
	var seen:Dictionary={}
	var angry_visible:=false
	for i in hz*4:
		await physics_frame
		var cycle:Dictionary=Attack.state(f)
		if not cycle.is_empty():
			seen[cycle.phase]=true
			if cycle.phase in ["WINDUP","LUNGE"] and w._fox_cel.texture in FoxArt.ANGRY_CELS:shot("02-fox-"+cycle.phase)
		if cycle.get("phase")=="WINDUP" and w._fox_cel.texture==FoxArt.ANGRY_CELS[0]:
			angry_visible=true
			assert(w._fox_cel.material.get_shader_parameter("coat_mask")==FoxArt.ANGRY_MASKS[0])
		if luna.get_parameter("health")<start_hp:break
	assert(seen.has("WINDUP") and seen.has("LUNGE") and angry_visible,"must see authored warning and physical lunge")
	assert(luna.get_parameter("health")==start_hp-1,"single resolved hit")
	assert(Attack.state(f).phase=="RETREAT")
	var hit_gap:float=f.position.distance_to(luna.position)
	shot("03-fox-contact")
	await frames(roundi(hz*.32))
	assert(f.position.distance_to(luna.position)>hit_gap+4.,"real retreat")
	assert(luna.get_parameter("health")==start_hp-1,"no damage during retreat")
	shot("04-fox-retreat")
	var snap:Dictionary=Profile.make(w)
	assert(w.restore_meadow_profile(snap))
	f=w._fox
	luna=w.actor
	assert(Attack.state(f).get("phase")=="RETREAT")
	await frames(hz)
	assert(luna.get_parameter("health")==start_hp-1)
	assert(f.set_parameter("behavior_mode","IDLE"))
	await frames(hz*2)
	assert(Attack.state(f).is_empty() and luna.get_parameter("health")==start_hp-1)
	assert(w._fox_cel.texture not in FoxArt.ANGRY_CELS)
	# Opening distance while the fox winds up must cancel without a hit.
	place(luna,Vector2(590,440))
	place(f,Vector2(630,440))
	assert(f.set_parameter("behavior_mode","ATTACK"))
	for i in hz*2:
		await physics_frame
		if Attack.state(f).get("phase")=="WINDUP":break
	assert(Attack.state(f).get("phase")=="WINDUP")
	place(luna,Vector2(850,440))
	await frames(roundi(hz*.65))
	assert(luna.get_parameter("health")==start_hp-1)
	assert(f.set_parameter("ai_enabled",false))
	await frames(hz)
	assert(Attack.state(f).is_empty() and luna.get_parameter("health")==start_hp-1)
	assert(w._fox_cel.texture not in FoxArt.ANGRY_CELS)
	# A second, non-Fox physical body must not chase into the player's feet.
	place(luna,Vector2(590,440))
	place(f,Vector2(850,440))
	var turtle:Node=w._spawn_demo_fauna(w.TURTLE_ID,"turtle","Черепашка",[Vector2(695,440),Vector2(695,440)],1.0,1.35)
	assert(is_instance_valid(turtle))
	assert(turtle.set_parameter("behavior_mode","CHASE") and turtle.set_parameter("target_group","LUNA") and turtle.set_parameter("speed",1.5))
	await frames(hz*3)
	var turtle_gap:float=turtle.position.distance_to(luna.position)
	assert(turtle_gap>=turtle.foot_radius()+luna.foot_radius()+7. and turtle_gap<60.,"generic CHASE gap: %s"%turtle_gap)
	assert(luna.get_parameter("health")==start_hp-1)
	var art:Node=w._add_fauna_visual(turtle,"turtle")
	assert(art.set_coat_palette(&"emerald"))
	assert(art.angry_cels.size()==3 and art.angry_masks.size()==3)
	assert(art.texture not in art.angry_cels,"CHASE preserves normal expression")
	assert(turtle.set_parameter("behavior_mode","ATTACK"))
	var turtle_seen:Dictionary={}
	var turtle_hit:=false
	var backwards_frames:=0
	var actual_retreat_frames:=0
	var retreat_indices:Dictionary={}
	var previous:Vector2=turtle.position
	for i in hz*4:
		await physics_frame
		var cycle:Dictionary=Attack.state(turtle)
		var travel:Vector2=turtle.position-previous
		previous=turtle.position
		if cycle.get("phase")=="RETREAT" and absf(travel.x)>.12 and travel.dot(luna.position.direction_to(turtle.position))>.1:
			actual_retreat_frames+=1
			retreat_indices[art.cel_index]=true
			if art.flip_h!=(travel.x<0.):
				backwards_frames+=1
				shot("06-turtle-retreat-wrong-facing",art,art.flip_h)
			else:shot("06-turtle-retreat-right-facing",art,art.flip_h)
		if art.texture in art.angry_cels:
			var idx:int=art.angry_cels.find(art.texture)
			assert(art.material.get_shader_parameter("coat_mask")==art.angry_masks[idx])
			assert(art.material.get_shader_parameter("coat_enabled"))
			turtle_seen[idx]=true
			if cycle.get("phase") in ["WINDUP","LUNGE"]:shot("05-turtle-"+cycle.phase)
		if luna.get_parameter("health")==start_hp-2 and cycle.get("phase")=="RETREAT":
			turtle_hit=true
		if turtle_hit and Attack.state(turtle).get("phase")=="RECOVER":break
	print("QA turtle retreat facing: wrong ",backwards_frames," / ",actual_retreat_frames," moving frames, cels ",retreat_indices.keys())
	if actual_retreat_frames<=3 or backwards_frames!=0:
		push_error("turtle retreats with its actual moving direction, no gait-phase facing reversal")
		quit(1)
		return
	assert(turtle_hit and turtle_seen.has(0) and turtle_seen.size()>=2,str([turtle_hit,turtle_seen]))
	assert(turtle.set_parameter("behavior_mode","IDLE"))
	await frames(4)
	assert(art.texture not in art.angry_cels and art.material.get_shader_parameter("coat_mask")==art.coat_masks[art.cel_index] and art.coat_palette==&"emerald")
	# The same ordinary editor on the opposite side: mirror the retreat
	# without borrowing a debug facing flag or imposing an artificial pose.
	place(luna,Vector2(710,440))
	place(turtle,Vector2(605,440))
	await frames(3)
	hack(turtle)
	assert(w.commit_target(turtle.entity_id,{"behavior_mode":"ATTACK","target_group":"LUNA"}))
	w.close_target()
	previous=turtle.position
	var opposite_frames:=0
	var opposite_indices:Dictionary={}
	for i in hz*4:
		await physics_frame
		var cycle:Dictionary=Attack.state(turtle)
		var travel:Vector2=turtle.position-previous
		previous=turtle.position
		if cycle.get("phase")=="RETREAT" and travel.x<-.12 and travel.dot(luna.position.direction_to(turtle.position))>.1:
			opposite_frames+=1
			opposite_indices[art.cel_index]=true
			assert(art.flip_h,"mirrored retreat must not turn its head toward Luna on gait cel zero")
			shot("07-turtle-mirrored-retreat",art,true)
		if luna.get_parameter("health")==start_hp-3 and cycle.get("phase")=="RECOVER":break
	assert(opposite_frames>3 and opposite_indices.size()==3 and luna.get_parameter("health")==start_hp-3)
	print("QA mirrored turtle retreat: ",opposite_frames," moving frames, cels ",opposite_indices.keys())
	assert(turtle.set_parameter("behavior_mode","IDLE"))
	await frames(4)
	assert(art.texture not in art.angry_cels and art.coat_palette==&"emerald")
	place(f,Vector2(850,440))
	assert(await slow_retreat(turtle,art,"08-turtle",true))
	assert(await slow_chase(turtle,art,false))
	place(turtle,Vector2(850,440))
	assert(await slow_retreat(f,w._fox_cel,"09-fox",false))
	assert(await slow_chase(f,w._fox_cel,true))
	print("QA slow CHASE and speed-zero: both species, actual moving gait and stationary stop")
	print("PASS distinct CHASE/ATTACK, windup, contact, retreat, save restore, cancel ",hz," ",root.size)
	quit()
