extends SceneTree
# Test both the procedural project and the packaged, editable scene.
func _initialize():
	call_deferred("run")
func press(code):
	var e=InputEventKey.new()
	e.pressed=true
	e.physical_keycode=code
	e.keycode=code
	current_scene._unhandled_key_input(e)
func run():
	var main=ProjectSettings.get_setting("application/run/main_scene")
	change_scene_to_file(main)
	await scene_changed
	var stage=current_scene
	stage.set_process(false)
	var ok=stage.world.get_child_count()==26 and stage.girl.rig.get_bone_count()==12
	for code in [KEY_3,KEY_2,KEY_1]:
		press(code)
		stage._process(0.)
		ok=ok and stage.view==code-KEY_1+1
	var max_difference=0.
	var baseline=[]
	for hz in [30,60]:
		press(KEY_R)
		press(KEY_SPACE)
		for j in 17*hz:
			stage._process(1./hz)
			var p=stage.girl.position
			ok=ok and p.x>stage.Land.bank(p.z)+.4 and p.z>stage.Land.rim(p.x)+.4
			if (j+1)%hz==0:
				if hz==30: baseline.append(p)
				else: max_difference=maxf(max_difference,p.distance_to(baseline[j/hz]))
			if j==hz*7: ok=ok and p.x>3.1
		press(KEY_SPACE)
		ok=ok and not stage.walk
	press(KEY_R)
	ok=ok and is_zero_approx(stage.travel) and stage.view==1
	press(KEY_4)
	await scene_changed
	ok=ok and current_scene.mannequins.size()==3
	press(KEY_SPACE)
	ok=ok and current_scene.walk
	press(KEY_ESCAPE)
	await scene_changed
	ok=ok and current_scene.scene_file_path==main and max_difference<.02
	print("Cameras, curve at 30/60, studio, walk, return ",ok," | position difference ",max_difference)
	quit(0 if ok else 1)
