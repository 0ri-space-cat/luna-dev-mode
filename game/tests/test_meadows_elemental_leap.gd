extends SceneTree
# Real Space/Shift and physical body jump, no extra collision or thrust.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Magic=preload("res://scripts/skeleton/wand_magic_2d.gd")
var w:Node
var host:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func key(code:Key,down:bool):
	var e:=InputEventKey.new()
	e.keycode=code;e.physical_keycode=code;e.pressed=down
	w.get_viewport().push_input(e,true)
func tap(code:Key):key(code,true);key(code,false)
func click(p:Vector2):
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT;e.position=p;e.pressed=down
		w.get_viewport().push_input(e,true)
func snap(name:String):
	var d:=OS.get_environment("LUNA_LEAP_PROOF")
	if d.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(d)
	assert(root.get_texture().get_image().save_png(d.path_join(name+".png"))==OK)
func land():
	for i in hz*2:
		if w.actor.motion.grounded:break
		await physics_frame
	assert(w.actor.motion.grounded)
	await frames(5)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://elemental_leap_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	await frames(9)
	w=host.world
	w.cam.position_smoothing_enabled=false
	assert(w.hud.activate_tool("wand"))
	assert(Travel._place(w,w.actor,Vector2(790,475),0.,w._entity_location(Vector2(790,475))))
	assert(Travel._place(w,w._fox,Vector2(445,530),0.,w._entity_location(Vector2(445,530))))
	assert(w._fox.set_parameter("behavior_mode","IDLE") and w._fox.set_parameter("ai_enabled",false))
	await frames(6)
	var actor:Node=w.actor
	var effect:Node=w.moon._elemental_leap
	var count:int=w.entities.count_live()
	var decks:int=w._decks.size()
	var hp:int=actor.get_parameter("health")
	# Neutral jump remains a normal physical jump with no magical visual.
	tap(KEY_SPACE)
	var neutral_speed:float=actor.motion.vertical_speed
	assert(not actor.motion.grounded and neutral_speed>0. and effect.launches==0)
	await land()
	for spell in [0,1,2,3,Magic.LOVE]:
		if spell==Magic.LOVE:
			var id:String=w.magic.retained
			assert(w.magic.set_enabled(id,3,false) and w.magic.set_enabled(id,Magic.LOVE,true))
		click(w.hud.spell_center(3 if spell==Magic.LOVE else spell))
		assert(w.magic.selected==spell)
		var prev:int=effect.launches
		var origin:Vector2=actor.global_position-Vector2(0.,actor.motion.elevation)
		key(KEY_SHIFT,true)
		await frames(ceili(.19*hz))
		tap(KEY_SPACE)
		assert(not actor.motion.grounded and absf(actor.motion.vertical_speed-neutral_speed)<.1,"same approved jump motion")
		assert(effect.kind==spell and effect.launches==prev+1 and effect.origin.distance_to(origin)<.02)
		while effect.visible and effect.age<.085:await physics_frame
		assert(effect.visible and effect.extent>0. and effect.z_index==w.moon._sprite.z_index-1)
		if spell==Magic.LOVE:
			var animal:Sprite2D=effect._love_animal
			assert(animal.visible and animal.region_enabled and animal.texture==effect.LOVE_HAMSTER)
			assert(absf(animal.global_position.y+animal.region_rect.size.y*animal.scale.y-origin.y)<.05,"hamster rises from the real support")
			assert(animal.region_rect.size.y>0. and animal.region_rect.size.y<=animal.texture.get_height())
		await snap("spell-%02d-1-ignition"%spell)
		# A second physical press in the air cannot produce another jump.
		tap(KEY_SPACE)
		assert(effect.launches==prev+1)
		while effect.visible and effect.age<.19:await physics_frame
		assert(effect.visible and effect.phase==1 and effect.origin.distance_to(origin)<.02,"spell=%s age=%s visible=%s phase=%s drift=%s"%[spell,effect.age,effect.visible,effect.phase,effect.origin.distance_to(origin)])
		if spell!=Magic.LOVE:
			assert(effect._sprites.any(func(s):return s.visible and s.texture!=null))
			for s:Sprite2D in effect._sprites:
				if s.visible:assert(s.global_position.distance_to(origin)<.03,"art stays pinned to launch support")
		else:
			var visible:Array=effect._hearts.filter(func(s):return s.visible)
			assert(visible.size()>=24 and effect._love_animal.visible)
			assert(w.moon._magic_haze._cloud.all(func(s):return not s.visible) and w.moon._magic_haze._trail.all(func(s):return not s.visible),"no second scattered halo in flight")
			var spread:=Rect2(visible[0].global_position,Vector2.ZERO)
			for heart:Sprite2D in visible:spread=spread.expand(heart.global_position)
			assert(spread.size.x<=effect.hero_height*.39 and spread.size.y<=effect.hero_height*.24,"dense cloud")
			assert(absf(effect._love_animal.global_position.y+effect._love_animal.region_rect.size.y*effect._love_animal.scale.y-origin.y)<.05)
			print("LOVE trampoline: ",effect._love_animal.region_rect," hearts=",visible.size()," spread=",spread.size)
		await snap("spell-%02d-2-lift"%spell)
		if spell==Magic.LOVE:
			while effect.age<.29:await physics_frame
			var animal:Sprite2D=effect._love_animal
			assert(animal.visible and effect._love_retract_start<0.)
			var actual_rise:float=actor.motion.elevation-effect.launch_elevation
			assert(actual_rise>90. and animal.region_rect.size.y*animal.scale.y>=actual_rise,"extends the entire rise")
			assert(is_equal_approx(animal.scale.x,animal.scale.y))
			var bounds:=preload("res://scripts/meadows/meadow_ability_sockets.gd").visible_bounds(w.moon._sprite)
			var sole:float=w.moon._sprite.to_global(Vector2(bounds.get_center().x,bounds.end.y)).y
			var crown:float=animal.global_position.y+effect.HAMSTER_CROWN.y*animal.scale.y
			assert(absf(crown-sole)<14.,str([crown,sole,actual_rise]))
			await snap("spell-%02d-2b-apex"%spell)
		while effect.visible and effect.age<.34:await physics_frame
		assert(effect.visible and effect.phase==2)
		await snap("spell-%02d-3-dissipate"%spell)
		if spell==Magic.LOVE:
			while effect.visible and effect.age<.43:await physics_frame
			assert(effect._love_retract_start>=0.)
			await snap("spell-%02d-4-retract"%spell)
		key(KEY_SHIFT,false)
		await land()
		await frames(ceili(.32*hz))
		assert(not effect.visible and effect.kind<0)
		if spell==Magic.LOVE:assert(not effect._love_animal.visible and effect._hearts.all(func(s):return not s.visible))
	assert(w.entities.count_live()==count and w._decks.size()==decks and actor.get_parameter("health")==hp)
	print("PASS ELEMENTAL LEAPS: real five spell takeoffs, three drawn phases tied to actual support, no double jump, unchanged jump physics/entities/terrain, lossless presentation ",hz," ",root.size)
	quit()
