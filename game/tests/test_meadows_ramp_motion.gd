extends SceneTree
const Motion=preload("res://scripts/skeleton/elevation_motion_2d.gd")
func _initialize():call_deferred("_test")
func _test():
	var floor:Dictionary={"bounds":Rect2(0,0,600,300),"height":0.0}
	var ramp:Dictionary={"bounds":Rect2(100,50,200,100),"height":0.0,"ramp_axis":Vector2.RIGHT,"ramp_rise":40.0}
	var upper:Dictionary={"bounds":Rect2(300,50,200,100),"height":40.0}
	var s:Array[Dictionary]=[floor,ramp,upper]
	var m:=Motion.new()
	m.fast_stationary=true
	m.safe_margin=5.
	assert(is_equal_approx(Motion.surface_height(ramp,Vector2(200,100)),20.0))
	assert(Motion.projected_point(ramp,Vector2(200,80)).is_equal_approx(Vector3(200,100,20)))
	for direction:Vector2 in [Vector2.LEFT,Vector2.UP,Vector2.DOWN]:
		var alternate:Dictionary={"bounds":Rect2(100,50,200,100),"height":10.,"ramp_axis":direction,"ramp_rise":25.}
		var p:=Vector2(171,96)
		var h:=Motion.surface_height(alternate,p)
		assert(Motion.projected_point(alternate,p-Vector2(0,h)).distance_to(Vector3(p.x,p.y,h))<.002)
	assert(Motion.ramp_safe_anchor(Vector2(298,100),39.6,s,14.))
	assert(Motion.ramp_safe_anchor(Vector2(302,100),40.,s,14.))
	assert(not Motion.ramp_safe_anchor(Vector2(298,53),39.6,s,14.))
	var broken:Array[Dictionary]=[floor,ramp,{"bounds":Rect2(302,50,198,100),"height":40.}]
	assert(not Motion.ramp_safe_anchor(Vector2(298,100),39.6,broken,14.))
	m.reset_on_surface(Vector2(80,100),0.)
	var at:=Vector2(80,100)
	for x in range(84,341,4):
		var next:=Vector2(x,100)
		m.step(at,next,1./60.,-620.,s)
		assert(m.grounded and is_equal_approx(m.elevation,clampf((x-100)*.2,0.,40.)),str([x,m.snapshot()]))
		at=next
	for x in range(336,79,-4):
		var next:=Vector2(x,100)
		m.step(at,next,1./60.,-620.,s)
		assert(m.grounded and is_equal_approx(m.elevation,clampf((x-100)*.2,0.,40.)),str([x,m.snapshot()]))
		at=next
	# Under the one-way plane, not a snap upwards from a side.
	m.reset_on_surface(Vector2(200,170),0.)
	m.step(Vector2(200,170),Vector2(200,100),.25,-620.,s)
	assert(m.grounded and m.elevation==0.)
	# Complete two seams in one valid physical traversal.
	m.reset_on_surface(Vector2(80,100),0.)
	m.step(Vector2(80,100),Vector2(340,100),.8,-620.,s)
	assert(m.grounded and m.elevation==40.)
	# Landing into the actual varying plane, not its lower or upper endpoint.
	m.reset_on_surface(Vector2(200,100),20.)
	m.grounded=false
	m.elevation=75.
	m.vertical_speed=-30.
	m.step(Vector2(200,100),Vector2(230,100),.6,-620.,s)
	assert(m.grounded and is_equal_approx(m.elevation,26.),str(m.snapshot()))
	var saved:=m.snapshot(Vector2(230,100),s)
	assert(saved.grounded)
	var restored:=Motion.new()
	restored.fast_stationary=true
	restored.safe_margin=5.
	assert(restored.load_snapshot(saved,Vector2(230,100),s,-200.))
	# Walk off the side: real fall from the local plane height.
	m.reset_on_surface(Vector2(200,100),20.)
	m.step(Vector2(200,100),Vector2(200,160),.12,-620.,s)
	assert(not m.grounded and m.elevation<20. and m.elevation>0.)
	# Jump up through the underside and settle on the actual incline.
	m.reset_on_surface(Vector2(200,100),0.)
	m.add_impulse(250.)
	m.step(Vector2(200,100),Vector2(200,100),.10,-620.,s)
	assert(not m.grounded and m.elevation>20.)
	for i in 120:
		m.step(Vector2(200,100),Vector2(200,100),1./60.,-620.,s)
		if m.grounded:break
	assert(m.grounded and is_equal_approx(m.elevation,20.))
	m.step(Vector2(200,100),Vector2(200,100),.10,620.,s)
	assert(not m.grounded and m.elevation>20.)
	print("PASS RAMP MOTION: continuous uphill/downhill, underpass, multi-seam, real landing, side fall, save")
	quit()
