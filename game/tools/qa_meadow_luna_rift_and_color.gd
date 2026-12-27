extends "res://tests/test_meadows_rift_ground.gd"
const Colors=preload("res://scripts/meadows/meadow_color_states.gd")
func eat()->void:
	var e:=InputEventKey.new()
	e.keycode=KEY_E
	e.physical_keycode=KEY_E
	e.pressed=true
	w._input(e)
	e.pressed=false
	w._input(e)
func place(body:Node,p:Vector2):
	assert(Travel._place(w,body,p,0.,"ET_RIFT_SANDBOX"))
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO

func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,800)
	var host:=Session.instantiate()
	host.location_catalog_path="res://data/meadows/stroll_catalog.json"
	host.profile_path="user://qa_luna_rift_and_disco_%d.json"%hz
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	assert(Travel.move_to_address(w,w.actor,"ET_RIFT_SANDBOX"))
	w.cam.position_smoothing_enabled=false
	place(w.actor,Vector2(5390,480))
	place(w._fox,Vector2(5530,510))
	w._fox.set_parameter("ai_enabled",false)
	w._fox.set_parameter("behavior_mode","IDLE")
	await frames(.25)
	# This is the real food item, real pickup, real E consumption and color lease.
	var donut:Node=w.create_meadow_consumable("QA_DISCO_DONUT","RAINBOW_DONUT",Vector2(5450,480),0.)
	assert(is_instance_valid(donut))
	var hero:Node=w.actor
	var id:String=hero.entity_id
	var original:float=hero.get_parameter("size")
	print("CLIP_BEGIN rainbow ",Engine.get_process_frames())
	await frames(.65)
	w.hud.bag_open=true
	await frames(.2)
	var slot:int=w.backpack.items.find("")
	var art:Sprite2D=w._visual_for_target(donut.entity_id)
	var p:Vector2=art.get_global_transform_with_canvas().origin
	mouse(p,true)
	aim(w.hud.slot_visual_rect(slot).get_center())
	mouse(w.hud.slot_visual_rect(slot).get_center(),false)
	await frames(.12)
	assert(donut.stowed and w.backpack.items[slot]==donut.entity_id)
	w.hud.slot_selected=slot
	eat()
	w.hud.bag_open=false
	await frames(.2)
	assert(Colors.state(hero).has("rainbow") and w.entities.get_entity("QA_DISCO_DONUT")==null)
	var hues:Dictionary={}
	for i in hz*12:
		await physics_frame
		if Colors.state(hero).has("rainbow"):hues[roundi(float(w.moon._sprite.material.get_shader_parameter("temporary_pigment_hue"))*100.)]=true
	assert(hues.size()==8 and not Colors.state(hero).has("rainbow"),str(hues.size()))
	print("CLIP_END rainbow ",Engine.get_process_frames())
	await frames(.45)
	# The actual head socket crosses the tear as Luna walks, no forced status.
	place(hero,Vector2(5175,420))
	await frames(.25)
	w.rift._rng.seed=39287
	print("CLIP_BEGIN head ",Engine.get_process_frames())
	w.set_test_input(Vector2.RIGHT)
	for i in hz*3:
		await physics_frame
		if w.rift.contaminated(id):break
	w.set_test_input(Vector2.ZERO)
	assert(w.rift.contaminated(id))
	print("HEAD CONTACT ",Engine.get_process_frames())
	var key:=Rift.body_key(id)
	var sizes:Dictionary={}
	var prior:Vector2=hero.position
	var teleports:=0
	var paired:=0
	var previous_size:float=hero.get_parameter("size")
	var last_actions:int=w.rift.actions.get(key,0)
	var short_audit:=OS.get_cmdline_user_args().has("--qa-head-short")
	for i in hz*(8 if short_audit else 61):
		await physics_frame
		if hero.position.distance_to(prior)>26.:
			teleports+=1
			if not is_equal_approx(previous_size,float(hero.get_parameter("size"))):paired+=1
			print("TELEPORT FRAME ",Engine.get_process_frames()," position ",hero.position)
		prior=hero.position
		previous_size=float(hero.get_parameter("size"))
		if w.rift.actions.get(key,0)>last_actions:
			sizes[hero.get_parameter("size")]=true
			last_actions=w.rift.actions.get(key,0)
			print("RIFT ACTION FRAME ",Engine.get_process_frames()," size ",hero.get_parameter("size"))
		assert(hero.location_id=="ET_RIFT_SANDBOX")
		if not w.rift.contaminated(id):break
	if short_audit:assert(teleports>=3 and paired>=3 and sizes.size()>=3)
	else:assert(teleports>=12 and paired>=10 and sizes.size()>=8 and not w.rift.contaminated(id) and is_equal_approx(hero.get_parameter("size"),original),str([teleports,sizes,w.rift.actions]))
	await frames(.6)
	print("CLIP_END head ",Engine.get_process_frames())
	print("PASS real rainbow food + actual head dip: ",hues.size()," hues, ",teleports," teleports, ",sizes.size()," sizes", " (short audit)" if short_audit else ", normal size restored")
	current_scene.queue_free()
	await process_frame
	quit()
