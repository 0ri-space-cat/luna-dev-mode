extends SceneTree
# Test the genuine E route with the isolated retired Chibi art adapter.
# This is a geometry/shader contract for future ready main profiles, NOT
# a released or selectable Chibi avatar.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Controls=preload("res://ui/meadows_slice/meadow_controls.gd")
const Rift=preload("res://scripts/meadows/meadow_rift.gd")
const Bank=preload("res://scripts/meadows/meadow_hero_pose_bank.gd")
const Profile=preload("res://scripts/meadows/meadow_player_profile.gd")
var w:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(seconds:float):
	for i in ceili(seconds*hz):await physics_frame
	await process_frame
func place(point:Vector2)->bool:
	if not Travel._place(w,w.actor,point,0.,w.actor.location_id):return false
	w.actor.velocity=Vector2.ZERO
	w.actor._impulse_velocity=Vector2.ZERO
	return true
func interact():
	var e:=InputEventKey.new()
	e.keycode=Controls.ITEM
	e.physical_keycode=Controls.ITEM
	e.pressed=true
	w._input(e)
	e.pressed=false
	w._input(e)
func check_pin(cel:Dictionary,name:String,actual:Vector2,mirrored:bool):
	var px:=Vector2(cel[name][0],cel[name][1])
	if mirrored:px.x=float(cel.rect[2])-px.x
	var sprite:Sprite2D=w.moon._sprite
	assert(actual.distance_to(sprite.to_global(px))<.035,str([name,actual,sprite.to_global(px)]))
func near_peek(side:float)->bool:
	# Character art has its own reach, so deliberately find the actual
	# authored near contour rather than hardcode Luna's body offset.
	for dx in range(40,121,3):
		if not place(Vector2(5250.-float(dx)*side,420)):continue
		await frames(.035)
		var candidate:Dictionary=w.rift.head_dip_candidate()
		if not candidate.is_empty() and candidate.side==side:return true
	return false
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	var host:=Session.instantiate()
	host.profile_path="user://profile_peek_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	await frames(.3)
	w=host.world
	w.cam.position_smoothing_enabled=false
	assert(not Profile.available(true).has("LUNA_CHIBI"))
	assert(w.actor.location_id=="ET_MEADOWS_ART_TEST")
	assert(place(Vector2(400,440)))
	await frames(.15)
	interact()
	await frames(.6)
	assert(w.actor.location_id=="ET_RIFT_SANDBOX")
	var id:String=w.actor.entity_id
	assert(w.moon.configure_profile("LUNA_CHIBI"))
	var v:Node=w.moon._profile_visual
	assert(w.moon.can_braced_peek() and w.active_character_key()=="LUNA")
	# An incomplete bank cannot start interaction or emit a fake pin.
	assert(v.configure("oni"))
	assert(not w.moon.can_braced_peek())
	assert(not w.moon.peek_pin(3,1.,0.).is_finite())
	assert(w.rift.head_dip_candidate().is_empty())
	for hero_key:String in ["chibi","ori","toffi","leya","miya","yuki"]:
		var cells:=Bank.special_frames(hero_key,"peek",true)
		assert(cells.size()==4 and v.configure(hero_key))
		for side in [1.,-1.]:
			await frames(.4)
			assert(await near_peek(side),"authored palm/head reach")
			var planted:=Vector2.INF
			interact()
			assert(w.rift.dip_busy() and not w.rift.contaminated(id))
			var seen:Dictionary={}
			var held:=false
			for i in hz*4:
				await physics_frame
				await process_frame
				if not w.rift.dip_busy():break
				if w.rift._dip_frame<0:continue
				var f:int=w.rift._dip_frame
				if not planted.is_finite():planted=w.actor.position
				assert(w.moon.visual_state=="braced_peek" and w.moon.peek_frame==f)
				assert(w.moon._sprite.texture.resource_path.ends_with("/%s/peek/%d.webp"%[hero_key,f]))
				assert(w.moon._sprite.flip_h==(side<0.))
				assert(planted.distance_to(w.actor.position)<3.)
				assert(v.registered_foot().distance_to(Vector2(0.,-w.actor.motion.elevation))<.035)
				check_pin(cells[f],"head",w.moon.peek_pin(f,side,w.actor.motion.elevation),side<0.)
				check_pin(cells[f],"neck",w.moon.peek_pin(f,side,w.actor.motion.elevation,true),side<0.)
				seen[f]=true
				if w.rift._dip_phase=="HOLD":
					held=true
					check_pin(cells[3],"palm",w.moon.peek_grip(side,w.actor.motion.elevation),side<0.)
					var grip:Vector2=w.layer.to_local(w.moon.peek_grip(side,w.actor.motion.elevation))
					assert(absf(grip.x-w.rift._near_edge(w.rift.geometry["SANDBOX_RIFT"],grip.y,side))<8.)
					assert(w.rift._head_rift(w.actor)=="SANDBOX_RIFT")
					assert(w.rift.contaminated(id))
					assert(float(v._native_material.get_shader_parameter("peek_noise_amount"))>.85,str([hero_key,side,f,w.rift._dip_phase,v._native_material.get_shader_parameter("peek_noise_amount")]))
					assert(is_equal_approx(float(v._native_material.get_shader_parameter("peek_neck_y")),w.moon.peek_pin(f,side,w.actor.motion.elevation,true).y))
					assert(float(w.moon.palette.pose_material.get_shader_parameter("peek_noise_amount"))==0.)
			assert(held and seen.size()==4,str(seen))
			assert(not w.rift.dip_busy() and w.moon.peek_frame==-1)
			assert(float(v._native_material.get_shader_parameter("peek_noise_amount"))==0.)
			await frames(.08)
			assert(w.moon._sprite.texture.resource_path.contains("/"+hero_key+"/idle"),str([w.moon.visual_state,w.moon._sprite.texture.resource_path,v._last_displayed]))
			# Reset only the test's contamination to explore the opposite side.
			w.rift.states.erase(Rift.body_key(id))
	assert(w.moon.configure_profile("LUNA"))
	assert(w.moon._profile_visual._native_material.get_shader_parameter("peek_noise_amount")==0.)
	assert(w.moon.peek_frame==-1 and w.active_character_key()=="LUNA")
	assert(not Profile.available(true).has("LUNA_CHIBI"))
	print("PASS profile peek: actual E, Chibi, Ori, Toffi, Leia, Miya and Yuki own cels, both contour sides, head/palm/neck, shader clearance, incomplete bank refused; ",hz," ",root.size)
	quit()
