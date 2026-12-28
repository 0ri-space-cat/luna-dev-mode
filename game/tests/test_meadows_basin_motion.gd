extends SceneTree
const Motion=preload("res://scripts/skeleton/elevation_motion_2d.gd")
func _initialize():call_deferred("_test")
func _test():
	var hole:=Rect2(100,50,100,100)
	var outline:=PackedVector2Array([Vector2(0,0),Vector2(300,0),Vector2(300,200),Vector2(0,200)])
	var floor:Dictionary={"bounds":Rect2(0,0,300,200),"height":0.,"outline":outline,"convex_outline":true,"holes":[hole]}
	var bed:Dictionary={"bounds":hole,"height":-62.,"safe":false}
	var surfaces:Array[Dictionary]=[floor,bed]
	assert(not Motion.surface_contains(floor,Vector2(150,100)))
	assert(Motion.surface_contains(floor,Vector2(90,100)))
	assert(not Motion.surface_contains(floor,Vector2(90,100),14.))
	var pieces:=Motion.render_pieces(floor)
	var area:=0.
	for p in pieces:area+=Motion._polygon_area(p)
	assert(absf(area-50000.)<.1,str(area))
	var m:=Motion.new()
	m.fast_stationary=true
	m.safe_margin=14.
	m.footprint_radius=11.
	m.reset_on_surface(Vector2(70,100),0.)
	assert(is_equal_approx(m._support_exit(Vector2(70,100),Vector2(230,100),surfaces),(111.-70.)/160.))
	# The old convex shortcut must not jump over a hole between two banks.
	m.step(Vector2(70,100),Vector2(108,100),.15,-620.,surfaces)
	assert(m.grounded and m.elevation==0.)
	m.step(Vector2(108,100),Vector2(150,100),.2,-620.,surfaces)
	assert(not m.grounded and m.elevation<0. and m.elevation>-62.)
	for i in 180:
		m.step(Vector2(150,100),Vector2(150,100),1./60.,-620.,surfaces)
		if m.grounded:break
	assert(m.grounded and m.elevation==-62. and m._safe_elevation==0. and m._safe_position.x<90.)
	var saved:=m.snapshot(Vector2(150,100),surfaces)
	var restored:=Motion.new()
	restored.footprint_radius=11.
	restored.safe_margin=14.
	assert(restored.load_snapshot(saved,Vector2(150,100),surfaces,-96.))
	assert(restored.grounded and restored.elevation==-62.)
	# A giant footprint spans the small basin without creating dry anchor
	# points in the cut-out. No hidden step or fabricated bed at zero.
	m.footprint_radius=60.
	m.reset_on_surface(Vector2(70,100),0.)
	assert(m._support_exit(Vector2(70,100),Vector2(230,100),surfaces)==1.)
	print("PASS BASIN MOTION: exact hole, footprint rim, physical bed, render area, safe anchor and snapshot")
	quit()
