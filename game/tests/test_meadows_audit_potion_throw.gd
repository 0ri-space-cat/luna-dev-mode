extends SceneTree
# Finite actual potion, ordinary click not E/drag, swept collision and
# persisted pool ledger. Use the real F6 scene and physical pointer events.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
var w:Node
var host:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func key(k:Key):
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.physical_keycode=k;e.keycode=k;e.pressed=down
		w.get_viewport().push_input(e,true)
func button(p:Vector2,down:bool):
	var e:=InputEventMouseButton.new()
	e.position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down
	w.get_viewport().push_input(e,true)
func click(p:Vector2):button(p,true);button(p,false)
func aim(p:Vector2):
	var e:=InputEventMouseMotion.new();e.position=p
	w.get_viewport().push_input(e,true)
func place(body:Node,p:Vector2):
	body.position=p
	body.motion.reset_on_surface(p,0.)
	body.direction=Vector2.ZERO
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body._sync_projection()
func capture(label:String):
	var d:=OS.get_environment("LUNA_THROW_PROOF")
	if d.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(d)
	root.get_texture().get_image().save_png(d.path_join(label+".png"))
func wait_shot():
	for i in range(3*hz):
		if not w.reflected_cast.busy():return
		await frames(1)
	assert(false,"projectile did not terminate")
func world_screen(point:Vector2)->Vector2:
	return w.get_viewport().get_canvas_transform()*point
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://throw_audit_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	await frames(9);w=host.world
	var a:Node=w.actor
	var fox:Node=w._fox
	var start:=Vector2(590,444)
	place(a,start);place(fox,start+Vector2(112,0))
	fox.set_parameter("behavior_mode","IDLE")
	fox.record.set_parameter("health",20)
	w.cam.position_smoothing_enabled=false
	await frames(4)
	var vial:Node=w._inventory_bodies["HEALTH_POTION"]
	assert(vial.set_parameter("portions",2))
	key(KEY_I);click(w.hud.slot_visual_rect(0).get_center());await frames(2)
	assert(w._selected_pocket())
	# HUD clicks do not consume the selected dose or emit anything.
	click(w.hud.slot_visual_rect(0).get_center())
	assert(vial.get_parameter("portions")==2 and not w.reflected_cast.busy())
	var target:Vector2=w._hack_pick_rect(fox).get_center()
	aim(target);button(target,true)
	assert(vial.get_parameter("portions")==2 and not w.reflected_cast.busy())
	button(target+Vector2(50,0),false)
	assert(vial.get_parameter("portions")==2 and not w.reflected_cast.busy())
	aim(target);click(target)
	assert(w.reflected_cast.potion_in_flight() and vial.get_parameter("portions")==1 and w._selected_pocket())
	assert(not w._profile_quiet(),"in-flight portion cannot be saved halfway")
	assert(w.reflected_cast._glyph.texture!=null and w.reflected_cast.shot._marker.self_modulate.a==0.)
	assert(w.moon.has_hand_grip() and w.reflected_cast._glyph.global_position.distance_to(w.moon.to_global(w.moon.right_hand_grip()))<.1)
	await capture("00-vial-palm")
	await frames(maxi(1,roundi(.10*hz)));await capture("01-vial-flight")
	await wait_shot();await frames(3)
	print("direct hit: ",w.reflected_cast.last_reason," ",w.reflected_cast.last_receiver," hp=",fox.get_parameter("health")," puddles=",w.rift.puddles.rows.size())
	assert(w.reflected_cast.last_reason==&"body" and w.reflected_cast.last_receiver==StringName(fox.entity_id))
	var healed:int=fox.get_parameter("health")
	assert(healed>20 and w.rift.puddles.rows.size()==1)
	var first_id:String=w.rift.puddles.rows.keys()[0]
	assert(fox.entity_id in w.rift.puddles.rows[first_id].hit)
	await frames(roundi(.35*hz));await capture("02-body-splash")
	assert(fox.get_parameter("health")==healed,"a pool never double-heals its direct receiver")
	# Second portion of same bottle creates independently identified pool.
	var ground:=start+Vector2(-126,52)
	aim(world_screen(ground));click(world_screen(ground))
	assert(w.reflected_cast.potion_in_flight() and not w._inventory_bodies.has("HEALTH_POTION") and w.backpack.items[0].is_empty())
	await wait_shot();await frames(roundi(.3*hz))
	print("ground throw: ",w.reflected_cast.last_reason," puddles=",w.rift.puddles.rows.size())
	assert(w.reflected_cast.last_reason==&"ground" and w.rift.puddles.rows.size()==2)
	var second_id:String=w.rift.puddles.rows.keys().filter(func(id):return id!=first_id)[0]
	var row:Dictionary=w.rift.puddles.rows[second_id]
	var spot:=Vector2(row.point[0],row.point[1])
	assert(spot.distance_to(ground)<20.0,"true projected impact should remain near the target point: "+str(spot))
	await capture("03-ground-pool")
	# Real contact with the pool once only, no duplicate source entity.
	a.record.set_parameter("health",20)
	place(a,spot);await frames(roundi(.2*hz))
	assert(a.get_parameter("health")>20 and a.entity_id in w.rift.puddles.rows[second_id].hit)
	var data:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w)))
	assert(data.potion_puddles.size()==2)
	var fresh:Node=load("res://scenes/meadows/interface_demo.tscn").instantiate()
	root.add_child(fresh)
	assert(fresh.restore_meadow_profile(data))
	assert(fresh.rift.puddles.rows.size()==2 and a.entity_id in fresh.rift.puddles.rows[second_id].hit)
	print("PASS mouse potion throw, real vial, swept hit, one body dose, two unique pools, in-flight snapshot blocked, profile restore ",hz," ",root.size)
	quit()
