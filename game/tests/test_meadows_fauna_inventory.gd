extends "res://tests/test_meadows_cursor_drag.gd"

func outer(point:Vector2)->Vector2:
	return s.frame.position+point*s.frame.size/Vector2(s.game_viewport.size)

func slot(index:int)->Vector2:
	return outer(w.hud.slot_visual_rect(index).get_center())

func creature_point(body:Node)->Vector2:
	var art:Sprite2D=w._visual_for_target(body.entity_id)
	return outer(art.get_global_transform_with_canvas()*Sockets.visible_bounds(art).get_center())

func move_drag(start:Vector2,target:Vector2):
	button(start,true)
	await frames(1)
	for i in range(1,7):
		motion(start.lerp(target,i/6.0))
		await frames(1)
	button(target,false)
	await frames(2)

func world_point(p:Vector2)->Vector2:
	return outer(w.get_viewport().get_canvas_transform()*p)

func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	Prefs.write_mode("WINDOWED",cfg)
	s=Session.instantiate()
	s.profile_path=save_path
	s.display_path=cfg
	root.add_child(s)
	current_scene=s
	await frames(12)
	w=s.world
	var a=w.actor
	var fox=w._fox
	var turtle=w._spawn_demo_fauna(w.TURTLE_ID,"turtle","Черепашка",[Vector2(435,395),Vector2(435,395)],1.0,1.35)
	w._turtle=turtle
	w._turtle_cel=w._add_fauna_visual(turtle,"turtle")
	w.fire.track_body(turtle,w._turtle_cel)
	await frames(3)
	var ids=w.entities.list_ids()
	w.cam.position_smoothing_enabled=false
	for b in [fox,turtle]:
		b.set_parameter("behavior_mode","IDLE")
		b.set_parameter("ai_enabled",false)
	place(a,Vector2(500,450))
	place(fox,Vector2(565,395))
	place(turtle,Vector2(435,395))
	await frames(6)
	press(KEY_I)
	await frames(3)
	assert(w.hud.bag_open and w.window_limit)
	await move_drag(creature_point(fox),slot(2))
	assert(not fox.stowed and w.hud.items[2].is_empty())
	if w.editor.visible:press(KEY_ESCAPE)
	if w.hud.bag_open:press(KEY_I)
	await frames(3)
	_aim_action(foot(),KEY_H)
	await frames(3)
	assert(w._target=="PLAYER_CURSOR")
	await switch("WINDOW_LIMIT")
	assert(not w.window_limit)
	press(KEY_I)
	await frames(3)
	assert(w.hud.bag_open)
	# A tap still opens the original editor despite the new drag gesture.
	_aim_action(creature_point(fox),KEY_H)
	await frames(2)
	assert(w._target==fox.entity_id)
	press(KEY_ESCAPE)
	await frames(2)
	if not w.hud.bag_open:press(KEY_I)
	await frames(2)
	var hp:int=fox.get_parameter("health")
	var size:float=fox.body_size
	var fox_component:Dictionary=fox.record.get_components().duplicate(true)
	var old_id:String=fox.entity_id
	var old_pos:Vector2=fox.position
	# Cancel over occupied cell; no hidden duplicate or move.
	await move_drag(creature_point(fox),slot(0))
	assert(not fox.stowed and fox.position.distance_to(old_pos)<2 and w.hud.items[0]!="")
	await move_drag(creature_point(fox),slot(2))
	assert(fox.stowed and not fox.visible and w.hud.items[2]==old_id and w.entities.get_entity(old_id)==fox)
	assert(w.hud.pocket_art(old_id)!=null and w.pocket_portions(old_id)==-1)
	assert(w.entities.list_ids()==ids)
	await move_drag(creature_point(turtle),slot(3))
	assert(turtle.stowed and w.hud.items[3]==turtle.entity_id and w.hud.pocket_art(turtle.entity_id)!=null)
	# Swap animals, attempted throw onto occupied avatar fails.
	await move_drag(slot(3),slot(2))
	assert(w.hud.items[3]==old_id and w.hud.items[2]==turtle.entity_id)
	await move_drag(slot(3),world_point(a.position))
	assert(fox.stowed and w.hud.items[3]==old_id)
	assert(w.save_meadow_profile())
	var saved:Dictionary=Profile.make(w)
	var bad:=saved.duplicate(true)
	bad.bag.items[4]=old_id
	var check=Entry.instantiate()
	root.add_child(check)
	assert(not check.restore_meadow_profile(bad))
	check.queue_free()
	await process_frame
	var fresh=Entry.instantiate()
	root.add_child(fresh)
	assert(fresh.restore_meadow_profile(saved))
	await frames(3)
	var restored=fresh.entities.get_entity(old_id)
	assert(restored.stowed and not restored.visible and restored.get_parameter("health")==hp and restored.body_size==size and restored.record.get_components()==fox_component)
	assert(fresh.hud.pocket_art(old_id)!=null and fresh.backpack.items[3]==old_id)
	fresh.queue_free()
	await process_frame
	w.cam.make_current()
	# Relocking the cursor does not strand a captured animal in the bag.
	w.window_limit=true
	await frames(2)
	await move_drag(slot(3),world_point(Vector2(572,450)))
	assert(not fox.stowed and fox.visible and fox.position.distance_to(Vector2(572,450))<3 and w.hud.items[3].is_empty())
	assert(fox.get_parameter("health")==hp and fox.body_size==size and fox.record.get_components()==fox_component)
	await move_drag(slot(2),world_point(Vector2(435,450)))
	assert(not turtle.stowed and w.hud.items[2].is_empty() and w.entities.list_ids()==ids)
	# The same carried creature can cross an actual gate. Release is local
	# to the new dry support and keeps the original birth/recovery identity.
	press(KEY_I)
	await frames(2)
	_aim_action(foot(),KEY_H)
	await frames(3)
	assert(w._target=="PLAYER_CURSOR")
	await switch("WINDOW_LIMIT")
	press(KEY_I)
	await frames(2)
	await move_drag(creature_point(fox),slot(2))
	assert(fox.stowed and w.hud.items[2]==old_id)
	press(KEY_I)
	await frames(2)
	place(a,Lake.MEADOW_GATE)
	press(KEY_E)
	await frames(6)
	assert(a.location_id==Lake.ID and fox.stowed)
	press(KEY_I)
	await frames(2)
	var landing:=Lake.ENTRY+Vector2(70,-40)
	assert(w._can_drop_at(fox,landing,0.0))
	await move_drag(slot(2),world_point(landing))
	assert(not fox.stowed and fox.location_id==Lake.ID and fox.position.distance_to(landing)<3)
	assert(fox.get_meta(&"meadow_foreign_patrol",false) and fox.entity_id==old_id and w.entities.list_ids()==ids)
	assert(w.save_meadow_profile())
	print("MEADOWS FAUNA INVENTORY OK: actual unlock, tap, blocked cell, two living bodies, save, swap and release")
	quit()

func _aim_action(point:Vector2,code:Key)->void:
	var move:=InputEventMouseMotion.new()
	move.position=point
	root.push_input(move,true)
	for down in [true,false]:
		var key:=InputEventKey.new()
		key.keycode=code
		key.physical_keycode=code
		key.pressed=down
		root.push_input(key,true)
