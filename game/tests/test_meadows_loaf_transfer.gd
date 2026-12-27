extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Third:="QA_SPATIAL_TEMPLATE"
const Fixture:="res://tests/fixtures/meadow_loaf_catalog.json"
const Under:=Vector2(5330,520)
const Open:=Vector2(5155,520)
const Hero:=Vector2(5230,520)
var host:Node
var w:Node
var hz:=30
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func place(a:Body,p:Vector2,h:=0.):
	a.position=p
	a.location_id=Third
	a.motion.reset_on_surface(p,h)
	a.velocity=Vector2.ZERO
	a._impulse_velocity=Vector2.ZERO
	a.direction=Vector2.ZERO
	a.refresh_squeeze()
	a._sync_projection()
	if a==w.actor:w.reset_player_travel_trace()
func screen(point:Vector2)->Vector2:
	return w.get_viewport().get_canvas_transform()*point
func capture(pet:Body):
	var capsule=w.utility_artifacts.capsule
	assert(w.hud.activate_tool("tamagotchi"))
	await frames(2)
	var mark:Vector2=w._hack_pick_rect(pet).get_center()
	assert(capsule.aim(mark)==pet,"actual aim must select the same giant")
	assert(capsule.use(mark))
	for i in hz*3:
		await physics_frame
		if not capsule.busy():break
	assert(capsule.occupied() and capsule.body==pet and pet.stowed)
func release(pet:Body,at:Vector2,fold:bool):
	var capsule=w.utility_artifacts.capsule
	assert(capsule._landing(pet,at,0.)==at,"exact requested support")
	assert(capsule.use(screen(at)))
	var saw_blend:=false
	var saw_final:=false
	var saw_bounce:=false
	var saw_hop:=false
	var saw_anticipation:=false
	var expected:Texture2D=w._fox_cel.LOAF_ART if fold else w._fox_cel.IDLE_CEL
	var old:Texture2D=w._fox_cel.texture
	assert(old!=expected)
	for i in hz*4:
		await physics_frame
		var arc=capsule._arc
		if is_instance_valid(arc) and is_instance_valid(arc.target_echo):
			assert(arc.target_echo.texture==expected)
			assert(arc.echo.texture==old)
			if arc.shape_blend>.08 and arc.shape_blend<.92:
				saw_blend=true
				assert(arc.echo.visible and arc.target_echo.visible and arc.echo.modulate.a>0. and arc.target_echo.modulate.a>0.)
			if arc.shape_blend>.97 and arc.target_echo.visible:
				saw_final=true
				if arc._t>.94:
					var anticipated:Vector2=arc.target_echo.global_transform.get_scale()/arc.target_pose_frame.get_scale()
					assert(anticipated.x>1.0 and anticipated.y<1.0)
					saw_anticipation=true
		if not pet.stowed and pet.loaf_rebound_remaining>0.:
			assert(pet.loaf_rebound_mode==("FOLD" if fold else "UNFOLD"))
			assert(w._fox_cel.texture==expected if fold else w._fox_cel.texture!=w._fox_cel.LOAF_ART)
			if not pet.loaf_rebound_scale().is_equal_approx(Vector2.ONE):saw_bounce=true
			if pet.motion.elevation>1.:saw_hop=true
			if fold:assert(pet.motion.grounded and pet.squeeze_jammed() and pet.motion.elevation==0.)
		if not capsule.busy() and pet.loaf_rebound_remaining<=0. and pet.motion.grounded:break
	print("release fold ",fold," blend ",saw_blend," target ",saw_final," spring ",saw_bounce," hop ",saw_hop)
	assert(saw_blend and saw_final and saw_anticipation and saw_bounce and saw_hop!=fold)
	assert(not capsule.occupied() and not capsule.busy() and pet.is_squeezed()==fold and pet.motion.grounded)
func _test():
	hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,800)
	host=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://loaf_transfer_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(9)
	w=host.world
	var a:Body=w.actor
	var fox:Body=w._fox
	assert(fox.set_parameter("behavior_mode","IDLE") and fox.set_parameter("ai_enabled",false))
	assert(Travel.move_to_address(w,fox,Third,"entry"))
	place(fox,Under)
	assert(Travel.move_to_address(w,a,Third,"entry"))
	place(a,Hero)
	w.cam.position_smoothing_enabled=false
	await frames(5)
	assert(fox.set_parameter("size",3.) and fox.is_squeezed())
	await frames(5)
	var original_body:=fox.record
	var ids=w.entities.list_ids()
	assert(is_equal_approx(fox.body_height(),48.))
	await capture(fox)
	await release(fox,Open,false)
	assert(fox.record==original_body and fox.body_size==3. and fox.body_height()==81.)
	await capture(fox)
	await release(fox,Under,true)
	assert(fox.record==original_body and fox.body_size==3. and fox.body_height()==48.)
	# Same geometric rule, a separate real tool: exact-address travel.
	assert(Travel.move_to_address(w,fox,Third,"open_floor") and not fox.is_squeezed())
	assert(fox.body_height()==81.)
	assert(Travel.move_to_address(w,fox,Third,"under_roof") and fox.squeeze_jammed())
	assert(fox.body_height()==48.)
	assert(not is_finite(fox.placement_headroom(Under,0.,7.5,true)),"do not silently reduce an impossible giant")
	assert(Travel.move_to_address(w,fox,Third,"open_floor"))
	# Actual local floor portal pair, real motion/impulse crossover. It
	# uses the same envelope as the wand and Pokeball, no cave special-case.
	var p=w.utility_artifacts.portals
	place(fox,Vector2(5105,570))
	place(a,Hero)
	await frames(3)
	assert(w.hud.activate_tool("portal-gun"))
	p.aim_scale=1.55
	assert(p.place_at_screen(screen(Vector2(5160,570)),0))
	assert(p.place_at_screen(screen(Under),1))
	p.reset_traveler_trace()
	await frames(3)
	assert(fox.apply_impulse(Vector2(200,0)*fox._total_mass(),0.))
	for i in hz*3:
		await physics_frame
		if fox.is_squeezed():break
	assert(fox.is_squeezed() and fox.squeeze_jammed() and fox.position.distance_to(Under)<.1)
	assert(fox.record==original_body and fox.body_size==3. and ids==w.entities.list_ids())
	p.clear_pair()
	# Mid-bounce save/restore stores the real air motion and the one
	# presentation lease, not an extra body or manufactured history.
	place(a,Hero)
	await frames(3)
	var capsule=w.utility_artifacts.capsule
	assert(capsule._capture(fox))
	assert(capsule._release(fox,Open,0.))
	assert(fox.loaf_rebound_mode=="UNFOLD" and not fox.motion.grounded)
	await frames(2)
	var snap:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w,false),"",true,true))
	assert(snap.world.entities.any(func(r):return r.id==fox.entity_id and r.has("loaf_rebound")))
	assert(w.restore_meadow_profile(snap))
	fox=w._fox
	assert(fox.loaf_rebound_mode=="UNFOLD" and fox.loaf_rebound_remaining>0. and not fox.motion.grounded)
	await frames(hz)
	assert(fox.motion.grounded and fox.loaf_rebound_remaining==0. and not fox.is_squeezed())
	# A ludicrous giant cannot fit through the same low ceiling even with
	# compression. Refuse the exact drop, keep it safely in the capsule,
	# and allow a nearby genuinely spacious placement without resizing.
	a=w.actor
	capsule=w.utility_artifacts.capsule
	place(a,Hero)
	place(fox,Vector2(5100,535))
	await frames(3)
	assert(fox.set_parameter("size",7.5))
	assert(capsule._capture(fox))
	assert(not capsule._safe(fox,Under,0.) and not capsule._release(fox,Under,0.) and capsule.occupied())
	assert(capsule._release(fox,Vector2(5100,550),0.))
	assert(not fox.is_squeezed() and fox.body_size==7.5)
	assert(fox.set_parameter("size",1.))
	place(fox,Vector2(5620,635))
	# Player arriving at a cramped portal exit does not enter an endless
	# floor-flight loop: the squeezed body is already on its safe support.
	place(a,Hero)
	await frames(3)
	assert(w.hud.activate_tool("portal-gun"))
	p=w.utility_artifacts.portals
	p.aim_scale=1.2
	assert(p.place_at_screen(screen(Vector2(5160,570)),0))
	assert(p.place_at_screen(screen(Under),1))
	place(a,Vector2(5105,570))
	assert(a.set_parameter("size",2.))
	p.reset_traveler_trace()
	await frames(3)
	w.set_test_input(Vector2.RIGHT)
	for i in hz*2:
		await physics_frame
		if p.phase==p.Phase.CROSSING:break
	w.set_test_input(Vector2.ZERO)
	assert(p.phase==p.Phase.CROSSING)
	await frames(hz*3)
	assert(p.phase==p.Phase.READY and a.is_squeezed() and a.position.distance_to(Under)<.1 and a.motion.grounded)
	assert(a.set_parameter("size",1.))
	p.clear_pair()
	var path:String=host.profile_path
	host.queue_free()
	await process_frame
	for file in [path,path+".bak",path+".cfg"]:DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	print("MEADOWS LOAF TRANSFER OK ",hz," two genuine capsule throws, visible pose blend and spring, exact teleport, real portal, unchanged identity, mid-bounce snapshot")
	quit(0)
