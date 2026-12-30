extends SceneTree
func _initialize():
	call_deferred("run")
func run():
	var actor = load("res://luna/luna.gd").new()
	root.add_child(actor)
	var length_error = 0.
	var slide = 0.
	var min_y = 10.
	var flex = 0.
	var clearance = 0.
	var feet = {}
	var valid = true
	for side in ["L","R"]:
		var shoe = actor.rig.get_node("boot"+side).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var points = PackedVector3Array()
		for v in shoe:
			if v.y<.10: points.append(v-Vector3(actor.Model.HALF_WIDTH*(-1 if side=="L" else 1),actor.Model.ANKLE,0))
		feet[side]=points
	for part in actor.rig.get_children():
		if not part.skin: continue
		var weights = part.mesh.surface_get_arrays(0)[Mesh.ARRAY_WEIGHTS]
		for i in range(0,weights.size(),4):
			valid = valid and absf(weights[i]+weights[i+1]-1.)<.0002
	for k in 241:
		var cycle = k/240.
		actor.pose(cycle,1.,cycle)
		for side in ["L","R"]:
			var hip = actor.rig.get_bone_global_pose(actor.joints["Thigh"+side]).origin
			var knee = actor.rig.get_bone_global_pose(actor.joints["Shin"+side]).origin
			var foot = actor.rig.get_bone_global_pose(actor.joints["Foot"+side])
			var p = fposmod(cycle+(.5 if side=="R" else 0.),1.)
			length_error = maxf(length_error,absf(hip.distance_to(knee)-actor.L1))
			length_error = maxf(length_error,absf(knee.distance_to(foot.origin)-actor.L2))
			flex = maxf(flex,rad_to_deg((knee-hip).angle_to(foot.origin-knee)))
			if p>=actor.SWING:
				var ideal = Vector3(actor.Model.HALF_WIDTH*(-1 if side=="L" else 1),actor.Model.ANKLE,actor.stride(p).z)
				slide = maxf(slide,foot.origin.distance_to(ideal))
			var bottom = 10.
			for v in feet[side]:
				bottom = minf(bottom,(foot*v).y)
			min_y = minf(min_y,bottom)
			clearance = maxf(clearance,bottom)
			valid = valid and hip.y>knee.y and knee.y>foot.origin.y and knee.z>(hip.z+foot.origin.z)*.5
	print("241 poses x 2 | ordered joints, forward flex and weights ",valid," | max flex ° ",flex," | lengths ",length_error," | support drift ",slide," | sole min/max ",min_y," / ",clearance)
	quit(0 if valid and min_y>=0. and slide<.001 and length_error<.0001 and clearance>.09 else 1)
