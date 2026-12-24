extends SceneTree
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
const Fall=preload("res://scripts/meadows/meadow_knockdown.gd")
const Hue=preload("res://scripts/meadows/remote_fox_palette.gd")
var w
var capture:=OS.get_environment("KNOCKDOWN_CAPTURE")
func _initialize(): call_deferred("_test")
func frames(n:int):
	for i in n: await physics_frame
func snap(name:String):
	if capture.is_empty(): return
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(capture.path_join(name+".png"))
func park(body,at:Vector2):
	body.position=at
	body.motion.reset_on_surface(at,0.0)
	body._impulse_velocity=Vector2.ZERO
	body.velocity=Vector2.ZERO
func _test():
	root.size=Vector2i(1280,800)
	w=Entry.instantiate()
	root.add_child(w)
	await frames(12)
	var actor=w.actor
	var fox=w._fox
	var turtle=w._spawn_demo_fauna("MEADOWS_TURTLE","turtle","Черепашка",[Vector2(455,525),Vector2(480,535)],1.0,1.35)
	assert(is_instance_valid(turtle))
	w._turtle=turtle
	w._turtle_cel=w._add_fauna_visual(turtle,"turtle")
	park(actor,Vector2(650,485))
	park(fox,Vector2(470,465))
	for b in [fox,turtle]:
		b.set_parameter("behavior_mode","IDLE")
	park(actor,Vector2(650,485))
	park(fox,Vector2(470,465))
	park(turtle,Vector2(385,535))
	w.cam.position_smoothing_enabled=false
	await frames(20)
	var artists=[w.moon._sprite,w._fox_cel,w._turtle_cel]
	var names=["luna","fox","turtle"]
	var bodies=[actor,fox,turtle]
	var initial_sizes: Array[float]=[]
	var initial_health: Array[int]=[]
	for b in bodies:
		initial_sizes.append(b.body_size)
		initial_health.append(b.get_parameter("health"))
	await snap("01-standing")
	for i in 3:
		assert(w.knock_body_down(bodies[i],1.0))
		assert(not bodies[i]._can_act())
	var checked:Dictionary={}
	for i in 76:
		await frames(1)
		for j in 3:
			var pose:=Fall.frame(bodies[j])
			if pose<0: continue
			# Parent and child's physics process can differ by one tick.
			if artists[j].texture in Fall.CELS[names[j]]:
				var actual:int=Fall.CELS[names[j]].find(artists[j].texture)
				assert(absf(artists[j].rotation)<.01)
				assert(abs(actual-pose)<=1 or actual==2 and pose==3)
				checked[names[j]+str(actual)]=true
				if j==0:
					assert(artists[j].material==w.moon._fall_palette)
				else:
					assert(artists[j].material.get_shader_parameter("knockdown_grade")==j+1)
		if i==3: await snap("02-lose-balance")
		if i==11: await snap("03-fall")
		if i==27: await snap("04-grounded")
		if i==56: await snap("05-rise")
		if i==30:
			var age:float=actor.get_meta("knockdown_age")
			paused=true
			await frames(8)
			assert(is_equal_approx(age,float(actor.get_meta("knockdown_age"))))
			paused=false
	assert(checked.size()==12,str(checked.keys()))
	for j in 3:
		assert(not Fall.active(bodies[j]) and bodies[j].body_size==initial_sizes[j] and bodies[j].get_parameter("health")==initial_health[j])
		assert(not artists[j].texture in Fall.CELS[names[j]])
	assert(w.moon._sprite.material==w.moon.palette.pose_material)
	assert(w._fox_cel.material.get_shader_parameter("knockdown_grade")==0)
	assert(w._turtle_cel.material.get_shader_parameter("knockdown_grade")==0)
	await snap("06-recovered")
	# A dyed giant fox still uses the corresponding authored coat mask.
	Hue.install(w._fox_cel)
	assert(Hue.apply(w._fox_cel,.6))
	assert(fox.set_parameter("size",1.3))
	park(fox,Vector2(470,465))
	await frames(12)
	assert(w.knock_body_down(fox,-1.0))
	await frames(25)
	assert(Fall.frame(fox)==2 and w._fox_cel.texture==Fall.CELS.fox[2])
	assert(w._fox_cel.material.get_shader_parameter("coat_mask")==Fall.MASKS.fox[2])
	assert(w._fox_cel.material.get_shader_parameter("coat_enabled"))
	assert(w._fox_cel.scale.x>0.23 and absf(w._fox_cel.rotation)<.01)
	assert(fox.body_size>1.0)
	await snap("07-dyed-large")
	# Repeated knocks extend the grounded state instead of flipping the cels.
	var side:=Fall.side(fox)
	assert(w.knock_body_down(fox,1.0))
	assert(Fall.side(fox)==side and Fall.frame(fox)==2)
	await frames(85)
	assert(not Fall.active(fox) and w._fox_cel.coat_palette==&"glacier")
	turtle.set_stowed(true)
	assert(not w.knock_body_down(turtle,1.0))
	print("PASS all 12 authored poses, pause, recovery, size, recolor and repeated knockdown")
	quit()
