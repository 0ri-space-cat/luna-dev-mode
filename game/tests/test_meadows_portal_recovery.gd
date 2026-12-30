extends "res://tests/test_meadows_portal_transit.gd"

const Session=preload("res://scenes/meadows/meadow_session.tscn")

func _test()->void:
	var hz:=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	var host:=Session.instantiate()
	host.profile_path="user://recovery_%d.json"%OS.get_process_id()
	host.display_path="user://recovery_%d.cfg"%OS.get_process_id()
	root.add_child(host)
	current_scene=host
	await _ticks(10)
	var world:Node=host.world
	var actor:Node=world.actor
	var pair:Node=world.utility_artifacts.portals
	var fox:Node=world._fox
	var bag:Array=world.backpack.items.duplicate()
	var mask:int=actor.collision_mask
	var layer:int=actor.collision_layer
	assert(world.hud.activate_tool("portal-gun"))
	var a:=Vector2(536,456)
	var b:=Vector2(875,455)
	var emot:Node=world.entities.get_entity(Ecology.EMOT)
	for body in [fox,emot]:
		assert(body.set_parameter("behavior_mode","IDLE"))
		body.position=Vector2(960,320 if body==fox else 405)
		body.motion.reset_on_surface(body.position,0.)
	await _place(world,pair,a,b)
	await _approach(world,pair,a)
	assert(not actor.visible)
	var entry:Vector3=pair._route.entry
	# The exit was free at takeoff. An unseen physical body now occupies it.
	emot.position=b
	emot.motion.reset_on_surface(b,0.)
	fox.position=Vector2(entry.x,entry.y)
	fox.motion.reset_on_surface(fox.position,0.)
	var supports:Array=world._decks.duplicate()
	world._decks.clear()
	pair.tick(pair.duration+.1)
	assert(not actor.visible and pair.takes_input() and not world._profile_quiet())
	assert(actor.collision_layer==0 and actor.collision_mask==0 and not actor.is_physics_processing())
	# Escape in RETURN_PENDING must pause without restoring an illegal
	# landing point, consuming the transaction, or permitting a save.
	var esc:=InputEventKey.new()
	esc.keycode=KEY_ESCAPE
	esc.physical_keycode=KEY_ESCAPE
	esc.pressed=true
	Input.parse_input_event(esc)
	Input.flush_buffered_events()
	esc=esc.duplicate()
	esc.pressed=false
	Input.parse_input_event(esc)
	Input.flush_buffered_events()
	await process_frame
	assert(paused and world._pause_menu.visible and not actor.visible)
	assert(not world.save_meadow_profile())
	esc=esc.duplicate()
	esc.pressed=true
	Input.parse_input_event(esc)
	Input.flush_buffered_events()
	esc=esc.duplicate()
	esc.pressed=false
	Input.parse_input_event(esc)
	Input.flush_buffered_events()
	await process_frame
	assert(not paused and not actor.visible)
	world._decks.assign(supports)
	pair.tick(.3)
	assert(pair.phase==Pair.Phase.READY and actor.visible and actor.is_physics_processing())
	assert(pair._arrival_safe(actor,actor.position,actor.motion.elevation))
	assert(actor.position.distance_to(a)<100 and actor.position.distance_to(b)>200)
	assert(actor.collision_layer==layer and actor.collision_mask==mask)
	assert(world._prev==actor.position and world._tool_last_player_position==actor.position)
	assert(world.actor==actor and world.backpack.items==bag and world._profile_quiet())
	print("PASS F6 portal recovery, delayed obstruction, return and identity ",root.size," @",hz)
	quit()
