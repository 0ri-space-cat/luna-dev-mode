extends SceneTree
## Exact query fast paths, not a reduced world step or visibility cull.
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Motion=preload("res://scripts/skeleton/elevation_motion_2d.gd")
const Water=preload("res://scripts/skeleton/water_volume_2d.gd")
const Pose=preload("res://scripts/meadows/meadow_ground_item_pose.gd")
var w:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame

func old_water(body:Body)->Water:
	var selected:Water
	var fraction:=0.
	for v in body.water_volumes:
		var sample:=v.submerged_fraction(body.position,body.motion.elevation,body.body_height())
		if sample>fraction:
			fraction=sample
			selected=v
	return selected

func old_dry(body:Body,point:Vector2,feet:float)->bool:
	for v in body.water_volumes:
		if v.submerged_fraction(point,feet,body.body_height())>0.:return false
	return true

func old_support(point:Vector2,m:Motion,surfaces:Array[Dictionary])->float:
	var best:=-INF
	for surface in surfaces:
		var height:=Motion.surface_height(surface,point)
		if height<=m.elevation+.001 and (Motion.surface_contains(surface,point) or (surface.has("holes") and m.grounded and is_equal_approx(height,m.elevation) and m._physical_contains(surface,point))):
			best=maxf(best,height)
	return best

func check_water(body:Body)->void:
	var shared:=body.water_volumes
	var previous:=body.position
	var feet:=body.motion.elevation
	var shallow:=Water.new(Rect2(0,0,120,100),-20.,0.,Vector2.ZERO,1.)
	var twin:=Water.new(Rect2(0,0,120,100),-20.,0.,Vector2(1,0),1.)
	var deep:=Water.new(Rect2(30,20,100,80),-80.,10.,Vector2.ZERO,1.)
	var remote:=Water.new(Rect2(1000,1000,60,60),-100.,40.,Vector2.ZERO,1.)
	var samples:Array[Water]=[shallow,twin,deep,remote]
	body.water_volumes=samples
	for mode in range(4):
		if mode==1:
			samples.erase(shallow) # genuine removal, same body array
			samples.append(Water.new(Rect2(120,0,100,80),-40.,15.,Vector2.ZERO,1.))
		if mode==2:deep.bounds=Rect2(400,400,100,80) # changed footprint, unchanged array size
		if mode==3:twin.surface=20. # live height change
		for x:float in [-1.,0.,29.99,30.,60.,119.99,120.,135.,400.,499.99,500.,1000.]:
			for y:float in [0.,20.,99.99,100.,400.,450.,1000.]:
				for elevation:float in [-100.,-40.,-20.,-1.,0.,10.,20.,40.]:
					body.position=Vector2(x,y)
					body.motion.elevation=elevation
					assert(body._current_water()==old_water(body),str([mode,x,y,elevation]))
					assert(body._is_dry(body.position,elevation)==old_dry(body,body.position,elevation),str([mode,x,y,elevation]))
	body.position=previous
	body.motion.elevation=feet
	body.water_volumes=shared
	body._sync_projection()

func check_shadows()->void:
	var m:=Motion.new()
	m.footprint_radius=8.
	var deck:Dictionary={"bounds":Rect2(0,0,140,100),"height":0.,"holes":[Rect2(30,20,50,55)]}
	var top:Dictionary={"bounds":Rect2(20,20,80,60),"height":30.}
	var ramp:Dictionary={"bounds":Rect2(140,0,80,100),"height":0.,"ramp_axis":Vector2.RIGHT,"ramp_rise":30.}
	var irregular:Dictionary={"bounds":Rect2(220,0,90,90),"height":30.,"outline":PackedVector2Array([Vector2(220,0),Vector2(290,0),Vector2(310,70),Vector2(235,90)])}
	var moving:Dictionary={"bounds":Rect2(260,0,80,100),"height":45.}
	var supports:Array[Dictionary]=[deck,top,ramp,irregular,moving]
	var rng:=RandomNumberGenerator.new()
	rng.seed=17049
	for stage in 4:
		if stage==1:moving.bounds=Rect2(10,10,85,60);moving.height=5.0
		if stage==2:supports.erase(top)
		if stage==3:supports.reverse()
		for i in 500:
			var point:=Vector2(rng.randf_range(-5,350),rng.randf_range(-5,110))
			if i<12:point=[Vector2(0,0),Vector2(30,20),Vector2(34,25),Vector2(79.9,74.9),Vector2(80,75),Vector2(140,0),Vector2(219.999,50),Vector2(220,50),Vector2(309.99,70),Vector2(310,70),Vector2(140,100),Vector2(-.01,20)][i]
			m.elevation=[0.,5.,15.,30.,30.0005,45.,80.][i%7]
			m.grounded=i%2==0
			var expected:=old_support(point,m,supports)
			var got:=Pose.support_height(point,m,supports)
			assert(expected==got,str([stage,point,m.elevation,expected,got]))

func assert_mask(body:Body,feet:float,ghost:bool)->void:
	var provider:=body.motion_mask_provider
	body.ghost_phased=ghost
	body._update_wall_mask(feet)
	var compact:=body.collision_mask
	body.motion_mask_provider=Callable()
	body._update_wall_mask(feet)
	assert(compact==body.collision_mask,str([feet,ghost,compact,body.collision_mask]))
	body.motion_mask_provider=provider

func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	w=Entry.instantiate()
	w.qa_turtle_enabled=true
	w.profile_path="user://spatial_cache_%d.json"%OS.get_process_id()
	root.add_child(w)
	current_scene=w
	await frames(12)
	var fox:Body=w._fox
	var turtle:Body=w._turtle
	assert(is_instance_valid(fox) and is_instance_valid(turtle))
	var rules:Array[Dictionary]=w.native_mask_rules(fox)
	var rebuilt:int=w._native_mask_rebuilds
	await frames(7)
	for body:Body in [fox,turtle]:
		assert(w.native_mask_rules(body)==rules)
		for feet:float in [-20.,0.,10.,30.,50.,80.,250.,260.]:
			for ghost:bool in [false,true]:assert_mask(body,feet,ghost)
		body.ghost_phased=false
		body._update_wall_mask(body.motion.elevation)
	assert(w._native_mask_rebuilds==rebuilt,"unchanged authored geometry must not rebuild each native tick")
	var dynamic:Dictionary={"bounds":Rect2(12000,12000,20,20),"height":43.,"layer":64,"ghost_permeable":true}
	w._walls.append(dynamic);w.invalidate_native_mask_rules()
	for ghost:bool in [false,true]:assert_mask(fox,30.,ghost)
	assert(w._native_mask_rebuilds==rebuilt+1)
	# Live dynamic records keep pointing to the actual dictionary.
	dynamic.height=5.
	assert_mask(fox,30.,false)
	assert(w._native_mask_rebuilds==rebuilt+1)
	var replacement:Dictionary={"bounds":Rect2(12000,12000,20,20),"bottom":15.,"height":75.,"layer":128}
	w._walls[w._walls.size()-1]=replacement
	w.invalidate_native_mask_rules()
	for feet:float in [-10.,0.,35.,80.]:assert_mask(fox,feet,false)
	assert(w._native_mask_rebuilds==rebuilt+2)
	w._walls.erase(replacement);w.invalidate_native_mask_rules()
	fox._update_wall_mask(fox.motion.elevation)
	# A static authored-band replacement must also rebuild the collapsed
	# rule set, even if its array position and length are unchanged.
	var band_index:int=w._walls.find_custom(func(row):return row.get("native_boundary_band",false))
	assert(band_index>=0)
	var band:Dictionary=w._walls[band_index]
	var changed_band:Dictionary=band.duplicate(true)
	changed_band.layer=4096
	changed_band.height=35.
	w._walls[band_index]=changed_band
	w.invalidate_native_mask_rules()
	for feet:float in [0.,34.,36.,260.]:assert_mask(fox,feet,false)
	assert(w._native_mask_rebuilds==rebuilt+4)
	w._walls[band_index]=band
	w.invalidate_native_mask_rules()
	fox._update_wall_mask(fox.motion.elevation)
	assert(w._native_mask_rebuilds==rebuilt+5)
	var authored_walls:Array[Dictionary]=fox.walls
	var private:Array[Dictionary]=[dynamic,replacement]
	fox.walls=private
	for feet:float in [0.,30.,45.,90.]:assert_mask(fox,feet,false)
	assert(w.native_mask_rules(fox)==private)
	fox.walls=authored_walls
	fox._update_wall_mask(fox.motion.elevation)
	check_water(fox)
	check_water(turtle)
	check_shadows()
	await frames(4)
	print("PASS spatial query exact cache: same-size wall replacement/private arrays, live water and supports, two species, ",hz," ",root.size)
	quit()
