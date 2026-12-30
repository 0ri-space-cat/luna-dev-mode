extends SceneTree
# Exact old stable sweep reference compared with the current F6 solver.
# Fixture uses ordinary real bodies; synthetic positions only exercise the
# conservative envelope query and never advance physics or alter a profile.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Fixture="res://tests/fixtures/meadow_regional_population_catalog.json"

func _initialize()->void:call_deferred("_test")

func reference(bodies:Array[Body],starts:Dictionary,budget:float)->Array[Vector2i]:
	var intervals:Array[Dictionary]=[]
	for i in bodies.size():
		var b:=bodies[i]
		var start:Vector2=starts.get(b,b.position)
		var extent:=b.group_foot_radius()+start.distance_to(b.position)+budget
		intervals.append({"index":i,"left":start.x-extent,"right":start.x+extent,"low":start.y-extent,"high":start.y+extent})
	intervals.sort_custom(func(a,b):return a.left<b.left if a.left!=b.left else a.index<b.index)
	var result:Array[Vector2i]=[]
	for i in intervals.size():
		var a:=intervals[i]
		for j in range(i+1,intervals.size()):
			var b:=intervals[j]
			if b.left>a.right:break
			if b.low>a.high or b.high<a.low:continue
			result.append(Vector2i(mini(a.index,b.index),maxi(a.index,b.index)))
	result.sort_custom(func(a,b):return a.x<b.x if a.x!=b.x else a.y<b.y)
	return result

func _test()->void:
	var hz:=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	var host:=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://contact_sweep_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	for i in ceili(hz*.3):await physics_frame
	await process_frame
	var w:Node=host.world
	var solver:Node=w._body_contacts
	var bodies:Array[Body]=[]
	for candidate in w.entities.live_entities_in_order():
		var b:=candidate as Body
		if solver._eligible(b):bodies.append(b)
	assert(bodies.size()>55)
	var old_starts:Dictionary=solver._starts.duplicate()
	var positions:Array[Vector2]=[]
	for b in bodies:positions.append(b.position)
	var rng:=RandomNumberGenerator.new()
	rng.seed=12356
	var cases:=0
	var old_us:=0
	var new_us:=0
	for layout in 160:
		solver._starts.clear()
		for i in bodies.size():
			var b:=bodies[i]
			# Equal sorting keys, touching boundaries, distant world points,
			# dense intersections, and large rollback from the post-step point.
			var at:=positions[i] if layout<40 else Vector2(rng.randf_range(-5000.,9000.),rng.randf_range(-400.,700.))
			if layout>=80:at=Vector2(350.+float(i%7)*24.,400.+float(i%9)*24.)
			if layout>=120:at=Vector2(350.,400.)+Vector2(float(i%4)*.0001,float(i%3)*.0001)
			b.position=at+Vector2(rng.randf_range(-35.,35.),rng.randf_range(-30.,30.))
			if i%6!=0:solver._starts[b]=at
		for budget:float in [0.,300./hz,150.]:
			var t:=Time.get_ticks_usec()
			var expected:=reference(bodies,solver._starts,budget)
			old_us+=Time.get_ticks_usec()-t
			t=Time.get_ticks_usec()
			var actual:Array[Vector2i]=solver._candidate_pairs(bodies,budget)
			new_us+=Time.get_ticks_usec()-t
			assert(expected==actual,str([layout,budget,expected.size(),actual.size()]))
			cases+=1
	# Specifically exercise exact/tiny-gap boundary comparisons at large
	# world coordinates and reverse ordering of the same stable physical pair.
	var pair:Array[Body]=[bodies[0],bodies[1]]
	for n in 2:
		var a:=pair[0]
		var b:=pair[1]
		for gap:float in [-.002,-.0001,0.,.0001,.002]:
			a.position=Vector2(8900.,-380.)
			b.position=a.position+Vector2(a.group_foot_radius()+b.group_foot_radius()+gap,0.)
			solver._starts={a:a.position,b:b.position}
			var want:=reference(pair,solver._starts,0.)
			assert(want==solver._candidate_pairs(pair,0.))
			cases+=1
		pair.reverse()
	for i in bodies.size():bodies[i].position=positions[i]
	solver._starts=old_starts
	# Ordinary live positions, no simulation change while both selectors
	# repeat. This is query-only CPU time, not an FPS or full-hour claim.
	var ordinary_old:=0
	var ordinary_new:=0
	for i in 2000:
		var t:=Time.get_ticks_usec()
		var p:=reference(bodies,solver._starts,300./hz)
		ordinary_old+=Time.get_ticks_usec()-t
		t=Time.get_ticks_usec()
		var q:Array[Vector2i]=solver._candidate_pairs(bodies,300./hz)
		ordinary_new+=Time.get_ticks_usec()-t
		assert(p==q)
	print("PASS contact sweep: ",cases," exact cases; ",bodies.size()," real bodies; mixed CPU us ",old_us," -> ",new_us,"; sparse CPU us ",ordinary_old," -> ",ordinary_new)
	quit()
