extends "res://tests/test_meadows_fauna_inventory.gd"
# Actual outer-window pointer capture. The bag/ground object is never
# duplicated and a modal must not keep an invisible pointer down.
var dest:=OS.get_environment("LUNA_DRAG_PLAYFEEL_PROOF")
var failures:Array[String]=[]
func snap(name:String):
	if dest.is_empty() or DisplayServer.get_name()=="headless":return
	DirAccess.make_dir_recursive_absolute(dest)
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(dest.path_join(name+".png"))==OK)
func hover(point:Vector2):
	var e:=InputEventMouseMotion.new()
	e.position=point
	root.push_input(e,true)
func physical_key(code:Key,down:bool):
	var e:=InputEventKey.new()
	e.keycode=code;e.physical_keycode=code;e.pressed=down
	Input.parse_input_event(e)
	Input.flush_buffered_events()
func begin_drag(start:Vector2,target:Vector2):
	hover(start)
	button(start,true)
	await frames(1)
	for i in range(1,7):
		motion(start.lerp(target,i/6.0))
		await frames(1)
	assert(not w._drag_id.is_empty() and not w.hud.dragged_item.is_empty(),str([w._drag_id,w.hud.dragged_item,start,target]))
func clean_capture()->bool:
	return w._drag_id.is_empty() and w.hud.dragged_item.is_empty() and not is_instance_valid(w._drag_world_art) and w._tool_press_age<0. and w.hud._drag_fauna_preview.texture==null and not w.hud._drag_fauna_preview.visible
func report(label:String,ok:bool):
	print("DRAG QA ",label," ",ok)
	if not ok:failures.append(label)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	Prefs.write_mode("WINDOWED",cfg)
	s=Session.instantiate()
	s.profile_path=save_path
	s.display_path=cfg
	root.add_child(s);current_scene=s
	await frames(12);w=s.world
	var a=w.actor
	var fox=w._fox
	var turtle=w._spawn_demo_fauna(w.TURTLE_ID,"turtle","Черепашка",[Vector2(435,395),Vector2(435,395)],1.0,1.35)
	w._turtle=turtle
	w._turtle_cel=w._add_fauna_visual(turtle,"turtle")
	w.fire.track_body(turtle,w._turtle_cel)
	await frames(3)
	for body in [fox,turtle]:
		assert(body.set_parameter("behavior_mode","IDLE") and body.set_parameter("ai_enabled",false))
	w.cam.position_smoothing_enabled=false
	place(a,Vector2(500,450));place(fox,Vector2(565,395));place(turtle,Vector2(435,395));await frames(6)
	_aim_action(foot(),KEY_H);await frames(3)
	assert(w._target=="PLAYER_CURSOR")
	await switch("WINDOW_LIMIT")
	press(KEY_I);await frames(3)
	assert(w.hud.bag_open and not w.window_limit)
	var initial_ids:Array=w.entities.list_ids()
	var donut=w.entities.get_entity("DONUT")
	var drag_to:=world_point(Vector2(577,458))
	# Picking up a pocket item starts a real pointer preview. Enter can
	# open one of the ordinary tool panels while this physical press is down.
	assert(w.hud.activate_tool("bestiary"))
	var selection_before:int=w.hud.slot_selected
	await begin_drag(slot(1),drag_to)
	assert(not w.save_meadow_profile())
	await snap("01-held-food")
	press(KEY_ENTER);await frames(3)
	assert(w.utility_artifacts.field_guide.visible)
	report("bestiary acquires pointer",clean_capture() and donut.stowed and w.hud.items[1]==donut.entity_id and w.hud.slot_selected==selection_before)
	await snap("02-modal")
	button(drag_to,false);await frames(3)
	press(KEY_ESCAPE);await frames(3)
	report("bestiary closes clean",clean_capture() and donut.stowed)
	await snap("03-modal-closed")
	# Recover after baseline observation so the rest of the gesture matrix
	# executes instead of hiding other independently reproducible conflicts.
	hover(drag_to);await frames(2)
	assert(clean_capture())
	if not w.hud.bag_open:press(KEY_I)
	await frames(3)
	# All other existing Enter-modal tools use the same capture contract.
	for tool in ["catalog","stamp","tamagotchi-care"]:
		assert(w.hud.activate_tool(tool))
		await begin_drag(slot(1),drag_to)
		press(KEY_ENTER);await frames(3)
		assert(w.utility_artifacts.has_window(),tool)
		assert(clean_capture() and donut.stowed and w.hud.items[1]==donut.entity_id,tool)
		button(drag_to,false);await frames(3)
		press(KEY_ESCAPE);await frames(3)
		assert(not w.utility_artifacts.has_window() and clean_capture() and donut.stowed,tool)
		if not w.hud.bag_open:press(KEY_I)
		await frames(2)
	# Ordinary floor objects remain reachable while a different tool is held.
	# Living fauna requires the advanced wand cursor, so use the same donut.
	await move_drag(slot(1),drag_to)
	await seconds(.65)
	assert(not donut.stowed and donut.motion.grounded)
	assert(w.hud.activate_tool("mia-lab"))
	var source:Sprite2D=donut.get_meta(&"loose_art")
	var ground_food:=outer(source.get_global_transform_with_canvas()*source.get_rect().get_center())
	await begin_drag(ground_food,slot(1))
	assert(source.self_modulate.a==0.)
	press(KEY_ENTER);await frames(3)
	assert(w.utility_artifacts._lab_open)
	report("lab acquires floor pointer",clean_capture() and is_equal_approx(source.self_modulate.a,1.) and not donut.stowed and w.hud.items[1].is_empty())
	await snap("04-lab")
	button(slot(1),false);await frames(3)
	press(KEY_ESCAPE);await frames(3)
	report("lab closes clean",clean_capture() and is_equal_approx(source.self_modulate.a,1.) and not donut.stowed)
	await snap("05-lab-closed")
	hover(drag_to);await frames(2)
	assert(clean_capture())
	# Drag a real living creature to an empty cell, then try illegal release
	# on the traversing avatar and cross the outer window edge while held.
	assert(w.hud.activate_tool("wand"))
	if not w.hud.bag_open:press(KEY_I)
	await frames(2)
	# The actual cel in this legal palette/facing must survive the handoff.
	assert(w.remote.apply_color(fox,.6))
	await frames(3)
	var grabbed_art:Sprite2D=w._fox_cel
	var grabbed_tex:=grabbed_art.texture
	var grabbed_flip:=grabbed_art.flip_h
	var grabbed_tint:=grabbed_art.modulate*grabbed_art.self_modulate
	var grabbed_material:=grabbed_art.material as ShaderMaterial
	var to_world:=world_point(Vector2(555,458))
	await snap("06a-fox-source")
	await begin_drag(creature_point(fox),to_world)
	await seconds(.25)
	var preview:Sprite2D=w.hud._drag_fauna_preview
	var material:=preview.material as ShaderMaterial
	assert(preview.visible and preview.texture==grabbed_tex and preview.flip_h==grabbed_flip and preview.modulate==grabbed_tint)
	assert(material!=null and material!=grabbed_material and material.shader==grabbed_material.shader)
	for uniform:String in ["coat_mask","coat_enabled","fur_mid","accent_mid"]:
		assert(material.get_shader_parameter(uniform)==grabbed_material.get_shader_parameter(uniform),uniform)
	assert(preview.scale.is_equal_approx(w.hud._drag_fauna_source_scale) or preview.scale.distance_to(w.hud._drag_fauna_source_scale)<.01)
	await snap("06b-fox-world-drag")
	for i in range(1,7):
		motion(to_world.lerp(slot(2),i/6.0));await frames(1)
	await snap("06-fox-drag")
	button(slot(2),false);await frames(3)
	assert(fox.stowed and w.hud.items[2]==fox.entity_id and w.entities.list_ids()==initial_ids)
	await snap("07-fox-pocket")
	await move_drag(slot(2),world_point(a.position))
	assert(fox.stowed and w.hud.items[2]==fox.entity_id)
	await begin_drag(slot(2),drag_to)
	var edge:=Vector2(s.game_rect().position.x-26.,s.game_rect().get_center().y)
	motion(edge);await frames(2)
	button(edge,false);await frames(2)
	report("window edge cancels",clean_capture() and fox.stowed and w.hud.items[2]==fox.entity_id)
	await snap("08-edge")
	hover(drag_to);await frames(2)
	assert(clean_capture())
	var fox_release:=world_point(Vector2(558,440))
	await move_drag(slot(2),fox_release)
	assert(not fox.stowed and fox.position.distance_to(Vector2(558,440))<3. and fox.entity_id in initial_ids)
	await snap("09-fox-release")
	# Real body scaling is preserved instead of resetting to the inventory icon.
	# A blocked drop retains the same body, whatever its footprint.
	for size in [.5,1.7]:
		place(fox,Vector2(602,396));await frames(3)
		assert(fox.set_parameter("size",size))
		await frames(3)
		var clear_drop:=Vector2(567,404)
		assert(w._can_drop_at(fox,clear_drop,0.))
		await begin_drag(creature_point(fox),world_point(Vector2(568,406)))
		await seconds(.25)
		assert(w.hud._drag_fauna_preview.visible and w.hud._drag_fauna_preview.scale.distance_to(w.hud._drag_fauna_source_scale)<.01)
		await snap("09-size-%s"%str(size))
		motion(slot(2));await frames(2);button(slot(2),false);await frames(3)
		assert(fox.stowed and w.hud.items[2]==fox.entity_id and is_equal_approx(fox.body_size,size))
		await move_drag(slot(2),world_point(a.position))
		assert(fox.stowed and w.hud.items[2]==fox.entity_id)
		await move_drag(slot(2),world_point(clear_drop))
		assert(not fox.stowed and fox.position.distance_to(clear_drop)<3. and is_equal_approx(fox.body_size,size))
	place(fox,Vector2(600,396));await frames(2)
	assert(fox.set_parameter("size",1.0));await frames(3)
	# Equipped tool throw and ground pickup remain a single real tool, not
	# a mouse drag copy. Portal mode must not consume drop/release.
	assert(w.hud.activate_tool("portal-gun"))
	var tool_screen:=outer(w.hud.tool_center())
	var portal_drop:=world_point(Vector2(520,510))
	await begin_drag(tool_screen,portal_drop)
	await snap("10-tool-drag")
	button(portal_drop,false);await seconds(.55)
	assert(not w.tool_is_carried("portal-gun") and w._showcase_ground.has("portal-gun") and w.utility_artifacts.portals.pair_mask()==0)
	await snap("11-tool-floor")
	var art:Sprite2D=w._showcase_ground["portal-gun"].icon
	var ground:=outer(art.get_global_transform_with_canvas()*art.get_rect().get_center())
	await move_drag(ground,tool_screen)
	assert(w.tool_is_carried("portal-gun") and not w._showcase_ground.has("portal-gun"))
	await snap("12-tool-recovered")
	# A physically held bag gesture has priority over magic and the ordinary
	# mouse click route; the player remains free to cancel it deliberately.
	assert(w.hud.activate_tool("wand"))
	await begin_drag(slot(0),world_point(Vector2(518,481)))
	var mana:float=w.mana
	var spells:int=w.fire.releases
	physical_key(KEY_SHIFT,true);physical_key(KEY_Q,true)
	var walked_from:Vector2=a.position
	physical_key(KEY_D,true);await seconds(.18);physical_key(KEY_D,false)
	physical_key(KEY_Q,false);physical_key(KEY_SHIFT,false)
	assert(a.position.x>walked_from.x+2. and w._drag_id=="HEALTH_POTION")
	assert(not w.fire.channel_active() and w.fire.releases==spells and w.mana>=mana-.01 and not w.click_walk.active)
	press(KEY_ESCAPE);button(world_point(Vector2(518,481)),false);await frames(3)
	assert(clean_capture() and w.hud.items[0]=="HEALTH_POTION")
	press(KEY_I);await frames(2)
	assert(not w.hud.bag_open and clean_capture() and w.save_meadow_profile())
	var fox_pos:Vector2=fox.position
	var donut_pos:Vector2=donut.position
	assert(Profile.load_scene(s,s.profile_path))
	s=current_scene;w=s.world;await frames(6)
	fox=w._fox;donut=w.entities.get_entity("DONUT")
	assert(w.entities.list_ids()==initial_ids and not fox.stowed and not donut.stowed)
	assert(fox.position.distance_to(fox_pos)<1. and donut.position.distance_to(donut_pos)<1.)
	assert(w.tool_is_carried("portal-gun") and is_equal_approx(float(w.remote.painted_hues[fox.entity_id]),.6) and clean_capture())
	await snap("13-restored")
	print("DRAG QA failures ",failures)
	if not failures.is_empty():quit(1);return
	print("PASS real window drag candidate, modal handoff, edge rollback, creature release and portal tool recovery ",hz," ",root.size)
	quit()
