extends SceneTree
# Contact and secondary-motion audit through the real keyboard + F5 entry.
const Meadow=preload("res://meadow.tscn")
const Stage=preload("res://world/painted_stage.gd")
const Model=preload("res://luna/build.gd")
var w:Node
var hz:=60
var proof:=""
var max_support_error:=0.
var max_support_slide:=0.
var support_samples:=0
var max_joint_error:=0.
var max_hair:=0.
var max_hat:=0.
var max_independent:=0.
var walk_cycles:=0.
var arm_range:Dictionary={}
var hair_range:Dictionary={}
var max_hair_tip_travel:=0.
var run_cycles:=0.
var previous_support:Dictionary={}
var previous_actual:Dictionary={}
func _initialize():call_deferred("_test")
func tick(n:int):
	for i in n:await physics_frame
	await process_frame
func key(k:Key,down:bool):
	var e:=InputEventKey.new()
	e.physical_keycode=k;e.keycode=k;e.pressed=down
	Input.parse_input_event(e);Input.flush_buffered_events()
func shot(label:String):
	if proof.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(proof)
	assert(root.get_texture().get_image().save_png(proof.path_join(label+".png"))==OK)
func check_weights():
	var rig:Skeleton3D=w.girl.rig
	assert(rig.get_bone_count()==43,str(rig.get_bone_count()))
	var hat:MeshInstance3D=rig.get_node("hat")
	var hair:MeshInstance3D=rig.get_node("locks")
	var hat_depth:float=hat.mesh.get_aabb().size.z
	var hair_depth:float=hair.mesh.get_aabb().size.z
	print("SCULPT DEPTH hat ",hat_depth," hair ",hair_depth)
	assert(hat_depth>.85 and hair_depth>.45,"The model must have real spatial thickness")
	var named:=Dictionary()
	for n:Node in rig.get_children():
		if not n is MeshInstance3D or not n.skin:continue
		var data:Array=n.mesh.surface_get_arrays(0)
		var weights:PackedFloat32Array=data[Mesh.ARRAY_WEIGHTS]
		var ids:PackedInt32Array=data[Mesh.ARRAY_BONES]
		for i in range(0,weights.size(),4):
			var sum:=0.
			for j in 4:
				assert(ids[i+j]>=0 and ids[i+j]<rig.get_bone_count())
				assert(weights[i+j]>=-.0001 and weights[i+j]<=1.0001)
				sum+=weights[i+j]
				if weights[i+j]>.1:
					named[String(rig.get_bone_name(ids[i+j]))]=true
			assert(absf(sum-1.)<.0005,str([n.name,i,sum]))
	for label:String in ["HatRoot","HatCurl","HatTip","ElbowL","ElbowR","WristL","WristR","HairMid0","HairTip0","HairMid11","HairTip11"]:
		assert(named.has(label),str(["unused bone",label]))
func check_pose():
	var g:Node=w.girl
	var rig:Skeleton3D=g.rig
	for suffix:String in ["L","R"]:
		var thigh:Vector3=rig.get_bone_global_pose(g.joints["Thigh"+suffix]).origin
		var knee:Vector3=rig.get_bone_global_pose(g.joints["Shin"+suffix]).origin
		var foot:Vector3=rig.get_bone_global_pose(g.joints["Foot"+suffix]).origin
		max_joint_error=maxf(max_joint_error,absf(thigh.distance_to(knee)-g.L1))
		max_joint_error=maxf(max_joint_error,absf(knee.distance_to(foot)-g.L2))
		if g.last_foot_targets.has(suffix) and w.air<.03:
			var data:Dictionary=g.last_foot_targets[suffix]
			var actual:Vector3=g.to_global(foot)
			if data.support:
				var target:Vector3=data.world
				max_support_error=maxf(max_support_error,actual.distance_to(target))
				if previous_support.has(suffix) and previous_support[suffix].distance_to(target)<.001:
					max_support_slide=maxf(max_support_slide,actual.distance_to(previous_actual[suffix]))
				previous_support[suffix]=target
				previous_actual[suffix]=actual
				support_samples+=1
			else:
				previous_support.erase(suffix);previous_actual.erase(suffix)
		else:
			previous_support.erase(suffix);previous_actual.erase(suffix)
	# Measure actual articulated arm and curl displacement, not just
	# a nonzero rotation on an otherwise rigid-looking pose.
	for suffix:String in ["L","R"]:
		var shoulder:float=rig.get_bone_pose_rotation(g.joints["Shoulder"+suffix]).get_euler().x
		var wrist:float=rig.get_bone_pose_rotation(g.joints["Wrist"+suffix]).get_euler().x
		for k:String in ["Shoulder"+suffix,"Wrist"+suffix]:
			var v:float=shoulder if k.begins_with("Shoulder") else wrist
			var r:Vector2=arm_range.get(k,Vector2(v,v))
			arm_range[k]=Vector2(minf(r.x,v),maxf(r.y,v))
	var head:Transform3D=rig.get_bone_global_pose(g.joints.Head)
	for i in 12:
		var name:="HairTip%d"%i
		var tip:Vector3=head.affine_inverse()*rig.get_bone_global_pose(g.joints[name]).origin
		if hair_range.has(name):
			max_hair_tip_travel=maxf(max_hair_tip_travel,tip.distance_to(hair_range[name]))
		else:hair_range[name]=tip
	for i in 12:
		max_hair=maxf(max_hair,rig.get_bone_pose_rotation(g.joints["HairTip%d"%i]).angle_to(Quaternion.IDENTITY))
	max_hat=maxf(max_hat,rig.get_bone_pose_rotation(g.joints.HatTip).angle_to(Quaternion.IDENTITY))
	max_independent=maxf(max_independent,rig.get_bone_pose_rotation(g.joints.HairTip0).angle_to(rig.get_bone_pose_rotation(g.joints.HairTip5)))
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,720)
	proof=OS.get_environment("LUNA_MOTION_PROOF")
	w=Meadow.instantiate();root.add_child(w);current_scene=w
	await tick(hz/2)
	check_weights()
	w.view_ratio=.72
	await tick(hz/2)
	await shot("00-idle")
	var still_root:Vector3=w.player.position
	var still_hat:Quaternion=w.girl.rig.get_bone_pose_rotation(w.girl.joints.HatTip)
	var still_hair:Quaternion=w.girl.rig.get_bone_pose_rotation(w.girl.joints.HairTip4)
	await tick(roundi(.65*hz))
	assert(w.player.position.distance_to(still_root)<.002)
	var idle_hat:float=still_hat.angle_to(w.girl.rig.get_bone_pose_rotation(w.girl.joints.HatTip))
	var idle_hair:float=still_hair.angle_to(w.girl.rig.get_bone_pose_rotation(w.girl.joints.HairTip4))
	print("IDLE BREEZE hat ",idle_hat," hair ",idle_hair)
	assert(idle_hat>.012 and idle_hair>.012,"Stationary character must retain living secondary motion")
	await shot("00b-idle-breeze")
	var start:Vector3=w.player.position
	key(KEY_D,true)
	var prior:float=w.phase
	for i in roundi(.8*hz):
		await physics_frame
		walk_cycles+=fposmod(w.phase-prior,1.)
		prior=w.phase
		check_pose()
		if i in [roundi(.28*hz),roundi(.50*hz),roundi(.71*hz)]:await shot("walk-%d"%i)
	assert(w.player.position.x>start.x+1.0 and w.player.is_on_floor())
	key(KEY_SHIFT,true)
	for i in roundi(.43*hz):
		await physics_frame
		run_cycles+=fposmod(w.phase-prior,1.)
		prior=w.phase
		check_pose()
		if i in [roundi(.16*hz),roundi(.34*hz)]:await shot("run-%d"%i)
	key(KEY_SHIFT,false);key(KEY_D,false)
	var stop:Vector3=w.player.position
	for i in roundi(.65*hz):
		await physics_frame;check_pose()
		if i in [roundi(.08*hz),roundi(.4*hz)]:await shot("stop-%d"%i)
	assert(w.player.position.distance_to(stop)<.30 and w.player.velocity.length()<.05)
	for label:String in ["HatTip","HairTip0","HairTip5","HairTip11"]:
		var v:Vector3=w.girl.secondary.states[label].speed
		assert(v.length()<1.25,str([label,v]))
	key(KEY_A,true)
	for i in roundi(.55*hz):await physics_frame;check_pose()
	key(KEY_A,false)
	await tick(hz/3)
	await shot("turn")
	key(KEY_SPACE,true);key(KEY_SPACE,false)
	var airborne:=0
	for i in roundi(.85*hz):
		await physics_frame;check_pose()
		if not w.player.is_on_floor():airborne+=1
		if i in [roundi(.17*hz),roundi(.34*hz),roundi(.57*hz)]:await shot("jump-%d"%i)
	assert(airborne>hz*.45 and w.player.is_on_floor())
	print("MOTION METRICS ",hz," support_samples ",support_samples," error ",max_support_error," slide/tick ",max_support_slide," joint length error ",max_joint_error," hair angle ",max_hair," hat angle ",max_hat," catch steps ",w.girl.gait.forced_steps)
	assert(support_samples>hz and max_joint_error<.001)
	assert(max_support_error<.08 and max_support_slide<.030,"Actual grounded shoes slide or cannot reach their anchors")
	assert(max_hair>.16 and max_hat>.12 and max_independent>.045,"Secondary physics is visually too weak or the locks move together")
	for suffix:String in ["L","R"]:
		var srange:Vector2=arm_range["Shoulder"+suffix]
		var wrange:Vector2=arm_range["Wrist"+suffix]
		assert(srange.y-srange.x>.75 and wrange.y-wrange.x>.20,str([suffix,srange,wrange]))
	assert(max_hair_tip_travel>.09,"Actual styled curl tips must change position")
	print("LIVING RANGE shoulder/wrist ",arm_range," hair travel ",max_hair_tip_travel)
	print("CADENCE walk footsteps/s ",walk_cycles*2./.8," run footsteps/s ",run_cycles*2./.43," independent curls radians ",max_independent)
	assert(walk_cycles>.80 and walk_cycles<1.65 and run_cycles>.48 and run_cycles<1.25,"Cadence must be comfortable without tiny repeated steps")
	print("PASS MOTION: independent articulated curls, weighted hat curl/pom, planted support, realistic cadence, turn, jump, settle ",hz)
	quit()
