extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Hero=preload("res://scripts/meadows/meadow_hero_locomotion.gd")
var host:Node
var w:Node
var hz:=60
# Physical movement in the real current layout, not a legacy GUI action.
func _physical_movement(code:Key,down:bool)->void:
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.keycode=code
	e.pressed=down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _initialize():call_deferred("_test")
func ticks(n:int):
	for i in n:await physics_frame
	await process_frame
func key(code:Key,down:bool):
	var e:=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=down
	root.push_input(e,true)
func place(body:Node,p:Vector2):
	body.position=p
	body.motion.reset_on_surface(p,0.)
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body._sync_projection()
func check_frame(v:Node,lift:float):
	assert(v._sprite.visible and v._sprite.texture!=null)
	assert(v._sprite.texture.resource_path.begins_with(Hero.ROOT+v.hero_key+"/"))
	assert(v.registered_foot().distance_to(Vector2(0,-lift))<.01)
	var rect:Rect2=v._sprite.region_rect
	var t:Vector2=v._sprite.texture.get_size()
	assert(Rect2(Vector2.ZERO,t).encloses(rect))
	var expected:=Vector4(rect.position.x/t.x,rect.position.y/t.y,rect.end.x/t.x,rect.end.y/t.y)
	assert(v._native_material.get_shader_parameter("source_bounds").is_equal_approx(expected))
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://hero_locomotion_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await ticks(12)
	w=host.world
	var actor:Node=w.actor
	var fox:Node=w._fox
	var v:=Hero.new()
	var v2:=Hero.new()
	# Actual F6 physics and projection are the integration seam. Do not
	# give either actor fictitious story identity or change its own data.
	actor.add_child(v)
	fox.add_child(v2)
	var names:=v.available_heroes()
	assert(names.size()==7)
	var unique:Dictionary={}
	for h in names:
		assert(v.configure(h),h)
		var expected_files:Dictionary={}
		for own_face:StringName in Hero.OWN_FACES:
			var view:Dictionary=v._hero.views[String(own_face)]
			for cell:Dictionary in [view.idle]+view.walk:expected_files[cell.file]=true
		assert(v._atlases.size()==expected_files.size())
		for path:String in expected_files:
			assert(v._atlases.has(path) and v._atlases[path].resource_path==Hero.ROOT+path)

		for dir in Hero.FACES:
			var angle:=Hero.FACES.find(dir)*PI/4.
			var movement:=Vector2.from_angle(angle)
			var canonical:StringName=Hero.ALIASES.get(dir,dir)
			var mirror:=Hero.ALIASES.has(dir)
			assert(v.step(Vector2.ZERO,movement,true,24.,1.35,.8))
			assert(v.facing==dir and v.active_cel==-1 and v._sprite.flip_h==mirror)
			check_frame(v,24.)
			var local:Dictionary=v._hero.views[String(canonical)]
			unique[local.idle.file+str(local.idle.rect)]=true
			var seen:Dictionary={}
			for i in range(120):
				assert(v.step(movement*float(v._hero.stride_world)/60.,movement,true,24.,1.35,.8))
				check_frame(v,24.)
				seen[v.active_cel]=true
				var cell:Dictionary=local.walk[v.active_cel]
				unique[cell.file+str(cell.rect)]=true
			assert(seen.size()==local.walk.size(),str([h,dir,seen]))
			assert(v.step(Vector2.ZERO,Vector2.ZERO,true,24.,1.,1.) and v.active_cel==-1 and v.gait_distance==0.)
	assert(unique.size()==203,str(unique.size()))
	assert(not v.configure("unapproved_pixel_bank") and not v._sprite.visible)
	assert(v.configure("ori") and v2.configure("miya"))
	place(actor,Vector2(590,493))
	place(fox,Vector2(750,500))
	assert(fox.set_parameter("behavior_mode","WANDER") and fox.set_parameter("ai_enabled",true))
	await ticks(3)
	var previous_a:Vector2=actor.position
	var previous_b:Vector2=fox.position
	var previous_player_body:Vector2=actor.position
	var a_slots:Dictionary={}
	var b_slots:Dictionary={}
	_physical_movement(KEY_RIGHT,true)
	for i in range(hz):
		await physics_frame
		var da:Vector2=actor.position-previous_a
		var db:Vector2=fox.position-previous_b
		previous_a=actor.position
		previous_b=fox.position
		assert(v.step(da,Vector2.RIGHT,actor.motion.grounded,actor.motion.elevation,actor.body_size,1.))
		assert(v2.step(db,db.normalized(),fox.motion.grounded,fox.motion.elevation,fox.body_size,1.))
		if v.active_cel>=0:a_slots[v.active_cel]=true
		if v2.active_cel>=0:b_slots[v2.active_cel]=true
		check_frame(v,actor.motion.elevation)
		check_frame(v2,fox.motion.elevation)
	_physical_movement(KEY_RIGHT,false)
	assert(actor.position.distance_to(previous_player_body)>5. and a_slots.size()>=2 and not b_slots.is_empty(),str([actor.position,previous_player_body,a_slots,b_slots]))
	assert(v.step(Vector2(200,0),Vector2.RIGHT,true,0.) and v.active_cel==-1,"teleport doesn't walk")
	assert(v.step(Vector2.RIGHT*5.,Vector2.ZERO,true,0.) and v.active_cel==-1,"external displacement doesn't walk")
	assert(v.step(Vector2.RIGHT*5.,Vector2.RIGHT,false,50.) and v.active_cel==-1,"air does not fake walk")
	v.set_remote_pigment(true,.4)
	v.set_temporary_pigment(true,.8,true)
	assert(v._native_material.get_shader_parameter("remote_pigment_enabled") and not v2._native_material.get_shader_parameter("remote_pigment_enabled"))
	assert(v._native_material.get_shader_parameter("temporary_pigment_vivid"))
	print("PASS hero illustrated bank: 7 names, 203 source cels, 8 directions, anchors, bounded atlas sampling, actual independent bodies, no pixel fallback ",hz," ",root.size," ",a_slots," ",b_slots)
	quit()
