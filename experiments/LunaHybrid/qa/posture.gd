extends SceneTree
# Measure true rig posture while the real controller walks or runs.
# The same probe can be run on an earlier build for comparison.
const Meadow=preload("res://meadow.tscn")
var w:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func key(k:Key,down:bool):
	var event:=InputEventKey.new()
	event.physical_keycode=k;event.keycode=k;event.pressed=down
	Input.parse_input_event(event);Input.flush_buffered_events()
func posture(run:bool)->Dictionary:
	w.reset_player()
	await frames(hz/2)
	if run:key(KEY_SHIFT,true)
	key(KEY_D,true)
	var hips:=0.
	var flex:=0.
	var min_hips:=INF
	var ahead:=0.
	var planted_error:=0.
	var samples:=0
	var count:=0
	for i in roundi(hz*1.04):
		await physics_frame
		if i<roundi(hz*.28):continue
		if not w.player.is_on_floor():continue
		var g:Node=w.girl
		var rig:Skeleton3D=g.rig
		var pelvis:Vector3=rig.get_bone_global_pose(g.joints.Pelvis).origin
		hips+=pelvis.y;min_hips=minf(min_hips,pelvis.y);samples+=1
		for side:String in ["L","R"]:
			if not g.last_foot_targets.has(side):continue
			var data:Dictionary=g.last_foot_targets[side]
			if not data.support:continue
			var thigh:Vector3=rig.get_bone_global_pose(g.joints["Thigh"+side]).origin
			var knee:Vector3=rig.get_bone_global_pose(g.joints["Shin"+side]).origin
			var foot:Vector3=rig.get_bone_global_pose(g.joints["Foot"+side]).origin
			flex+=rad_to_deg(PI-(thigh-knee).angle_to(foot-knee))
			ahead=maxf(ahead,foot.z-thigh.z)
			planted_error=maxf(planted_error,g.to_global(foot).distance_to(data.world))
			count+=1
	key(KEY_D,false)
	if run:key(KEY_SHIFT,false)
	await frames(hz/2)
	assert(samples>hz*.45 and count>hz*.40)
	return {"hip_mean":hips/float(samples),"hip_min":min_hips,"knee_flex_deg":flex/float(count),"max_foot_ahead":ahead,"anchor_error":planted_error,"planted_samples":count}
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,720)
	w=Meadow.instantiate();root.add_child(w);current_scene=w
	await frames(hz/2)
	var walking:=await posture(false)
	var running:=await posture(true)
	print("POSTURE WALK ",hz," ",walking)
	print("POSTURE RUN ",hz," ",running)
	if OS.get_environment("POSTURE_BASELINE")!="1":
		assert(walking.hip_mean>.847 and walking.knee_flex_deg<43. and walking.max_foot_ahead<.30,str(walking))
		assert(walking.anchor_error<.015 and running.anchor_error<.015)
		print("PASS POSTURE: upright supported gait without reaching too far")
	quit()
