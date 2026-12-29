extends "res://tests/test_meadows_authored_population.gd"
const Props=preload("res://scripts/meadows/meadow_prop_forms.gd")
const History=preload("res://scripts/meadows/meadow_world_history.gd")
const Lake=preload("res://scripts/meadows/meadow_lake_geometry.gd")
const PropsFixture="res://tests/fixtures/meadow_authored_props_catalog.json"
const Second="QA_PROP_SECOND"
const LampA="LEVEL_PROP_LAMP_A"
const LampB="LEVEL_PROP_LAMP_B"
const LampC="LEVEL_PROP_LAMP_C"
const Stone="LEVEL_PROP_STONE"
const Log="LEVEL_PROP_LOG"
const Bench="LEVEL_PROP_BENCH"
const Bush="LEVEL_PROP_BUSH"
const Fox="LEVEL_PROP_FOX"
func body(id:String)->Node:return w.entities.get_entity(id)
func token(id:String)->String:return body(id).record.get_component("ABILITY_SET").get("instances",{}).keys()[0]
func lit(id:String)->bool:return w.utility_artifacts.reality_stamp.lamp_light(body(id)).enabled
func screen(id:String)->Vector2:return w._visual_for_target(id).get_global_transform_with_canvas().origin
func near(id:String,offset:=Vector2(-55.,26.)):
	assert(Travel._place(w,w.actor,body(id).position+offset,body(id).motion.elevation,body(id).location_id))
	await frames(.15)
	w.cam.force_update_scroll()
func gui_drag(from:Vector2,to:Vector2):
	var e:=InputEventMouseButton.new()
	e.position=from
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=true
	root.push_input(e,true)
	for i in range(1,8):
		var motion:=InputEventMouseMotion.new()
		motion.position=from.lerp(to,float(i)/7.)
		motion.relative=(to-from)/7.
		motion.button_mask=MOUSE_BUTTON_MASK_LEFT
		root.push_input(motion,true)
		await process_frame
	e=InputEventMouseButton.new()
	e.position=to
	e.button_index=MOUSE_BUTTON_LEFT
	root.push_input(e,true)
	await process_frame
func invalid_props():
	var d:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(PropsFixture))
	var router:=Router.new()
	var space:=Space.new()
	assert(router.import_catalog(d) and space.import_catalog(d,router),space.last_error)
	var original:Dictionary=space.population.duplicate(true)
	assert(original.size()==10)
	for bad_kind:String in ["fake","foreign_glow","glow_type","wrong_dose","wrong_patrol","overlapping","wet","entry","duplicate","bad_field","near_same_floor","long_id"]:
		var bad:Dictionary=d.duplicate(true)
		var rows:Array=bad.locations[3].entities
		match bad_kind:
			"fake":rows[0].form="unsupported_fridge"
			"foreign_glow":rows[2].glow_enabled=true
			"glow_type":rows[0].glow_enabled="true"
			"wrong_dose":rows[2].dose=[{"id":"RAINBOW","value":12}]
			"wrong_patrol":rows[4].patrol=[[5240,600]]
			"overlapping":rows[1].point=rows[0].point
			"wet":rows[3].point=[5460,400]
			"entry":rows[4].point=bad.locations[3].entries.entry
			"duplicate":bad.locations[4].entities[0].id=rows[0].id
			"bad_field":rows[0].modules=["GLOW"]
			"long_id":rows[0].id="LEVEL_"+"L".repeat(100)
			"near_same_floor":
				rows[5].form="bench"
				rows[5].point=[5230,600] # circle footprints overlap
		assert(not router.import_catalog(bad) or not space.import_catalog(bad,router),bad_kind)
		assert(space.population==original)
	assert(router.import_catalog(d) and space.import_catalog(d,router))
func check_lamps():
	var stamp=w.utility_artifacts.reality_stamp
	assert(stamp._lamps.size()==4 and stamp.lamp.entity_id==stamp.LAMP_ID)
	for id:String in [LampA,LampB,LampC]:
		assert(is_instance_valid(body(id)) and Props.form(body(id))=="lamp" and is_instance_valid(stamp.lamp_light(body(id))))
		assert(stamp.lamp_light(body(id)).get_parent()==body(id) and w._visual_for_target(id).texture==stamp.LAMP_ART)
	assert(stamp.lamp_light(body(LampA))!=stamp.lamp_light(body(LampB)))
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	invalid_props()
	host=Session.instantiate()
	host.location_catalog_path=PropsFixture
	host.profile_path="user://authored_props_%d_%d.json"%[hz,root.size.x]
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	assert(w.spatial.population.size()==10)
	check_lamps()
	assert(lit(LampA) and not lit(LampB) and lit(LampC))
	var initial_a:=token(LampA)
	var initial_b:=token(LampB)
	var initial_c:=token(LampC)
	assert(initial_a!=initial_b and initial_a!=initial_c and initial_b!=initial_c)
	for id:String in [Stone,Log,Bench,Bush,"LEVEL_PROP_STONE_C","LEVEL_PROP_BENCH_C"]:
		var b:=body(id)
		assert(b.record.category=="prop" and b.motion.grounded and b.get_parameter("alive")==false and not b.stowed)
		assert(w._visual_for_target(id).texture==Props.texture_for(b) and w._inventory_bodies[id]==b and b in w.fire.bodies)
		assert(w.hud.pocket_art(id)==w._visual_for_target(id).texture)
		assert(b.record.get_component("ABILITY_SET").is_empty())
	assert(body(Stone).get_parameter("pickable") and body(Log).get_parameter("pickable"))
	assert(not body(Bench).get_parameter("pickable") and not body(Bush).get_parameter("pickable"))
	assert(body(Stone).get_parameter("material")=="STONE" and body(Log).get_parameter("material")=="WOOD")
	assert(Travel.move_to_address(w,w.actor,ID))
	w.cam.position_smoothing_enabled=false
	await near(LampA)
	assert(w.hud.activate_tool("scanner"))
	assert(w.utility_artifacts.reality_stamp.target_at(screen(LampA),true)==body(LampA))
	print("CLIP_BEGIN props ",Engine.get_process_frames())
	var point:=screen(LampA)
	_aim_action(point,KEY_E)
	assert(w.utility_artifacts._scanner_open)
	await frames(.15)
	var panel=w.utility_artifacts.scanner_panel
	assert(panel._entries.size()==1)
	# Real scanner two-column gesture, the ordinary module transaction.
	await gui_drag(panel._entries[0].button.get_global_rect().get_center(),panel._bank_rows.get_child(0).get_global_rect().get_center())
	await frames(.15)
	assert(w.actor.record.get_component("ABILITY_BANK").get("instances",{}).has(initial_a))
	key(KEY_ESCAPE)
	await frames(.25)
	assert(not lit(LampA) and not lit(LampB) and lit(LampC))
	assert(body(LampA).record.get_component("ABILITY_SET").is_empty())
	# An OFF lamp still has its original module. Turn its own component on,
	# which must not manufacture another light or modify the other region.
	var modules:Dictionary=body(LampB).record.get_component("ABILITY_SET")
	modules.instances[initial_b].enabled=true
	assert(body(LampB).record.set_component("ABILITY_SET",modules))
	await frames(.15)
	assert(lit(LampB) and token(LampB)==initial_b and not lit(LampA))
	# Upright fixtures participate in the same pocket law if explicitly
	# made pickable. Their light follows the physical identity, never the HUD.
	await near(LampB)
	assert(w.hud.activate_tool("wand") and w._open_ordinary_item(screen(LampB)))
	assert(w.commit_target(LampB,{"pickable":true}))
	w.hud.bag_open=true
	await frames(.1)
	var lamp_slot:int=w.backpack.items.find("")
	assert(lamp_slot>=0)
	drag(screen(LampB),w.hud.slot_visual_rect(lamp_slot).get_center())
	await frames(.15)
	assert(body(LampB).stowed and w.backpack.items[lamp_slot]==LampB and not lit(LampB))
	assert(w.hud.pocket_art(LampB)==Props.texture("lamp"))
	var lamp_target:Vector2=w.actor.position+Vector2(0,60.)
	assert(w._can_drop_at(body(LampB),lamp_target,w.actor.motion.elevation))
	var lamp_drop:Vector2=w.get_viewport().get_canvas_transform()*lamp_target
	drag(w.hud.slot_visual_rect(lamp_slot).get_center(),lamp_drop)
	await frames(.75)
	assert(not body(LampB).stowed and lit(LampB) and token(LampB)==initial_b and w.backpack.items[lamp_slot].is_empty(),str([body(LampB).stowed,lit(LampB),body(LampB).position,w.backpack.items[lamp_slot]]))
	w.hud.bag_open=false
	# Fixed bench cannot be dragged before hacking its actual pickable field.
	assert(w.hud.activate_tool("time-button"))
	await near(Bench,Vector2(-67.,26.))
	w.hud.bag_open=true
	await frames(.1)
	var slot:int=w.backpack.items.find("")
	assert(slot>=0)
	var empty:Vector2=w.hud.slot_visual_rect(slot).get_center()
	drag(screen(Bench),empty)
	assert(not body(Bench).stowed and w.backpack.items[slot].is_empty())
	w.hud.bag_open=false
	assert(w.hud.activate_tool("wand"))
	assert(w._open_ordinary_item(screen(Bench)),str([screen(Bench),w.hud.hit(screen(Bench)),w._hack_pick_rect(body(Bench)),w._hack_body_reachable(body(Bench)),w._can_use_scene_controls(),w.actor.position,body(Bench).position,w._target,w._drag_id]))
	assert(w._target==Bench)
	assert(w.commit_target(Bench,{"pickable":true,"alive":true,"behavior_mode":"IDLE","size":1.98}))
	await frames(.25)
	assert(body(Bench).get_parameter("alive") and body(Bench).get_parameter("pickable") and body(Bench).record.has_role("CREATURE"))
	var actual_size:float=body(Bench).get_parameter("size")
	assert(actual_size>Props.initial_size("bench"),str(actual_size))
	# Actual pocket pickup and actual fixed-art texture rather than potion.
	w.hud.bag_open=true
	await frames(.1)
	drag(screen(Bench),empty)
	assert(body(Bench).stowed and w.backpack.items[slot]==Bench and w.hud.pocket_art(Bench)==Props.texture("bench"))
	w.hud.bag_open=false
	await near(Stone)
	assert(w.hud.activate_tool("wand"))
	assert(w.request_wand_parameter_edit(Stone,"mass",3.25))
	var edited_mass:float=body(Stone).get_parameter("mass")
	assert(edited_mass>3.0 and w.remote.apply_color(body(Stone),.71))
	w.hud.bag_open=true
	await frames(.1)
	var slot2:int=w.backpack.items.find("")
	assert(slot2>=0 and slot2!=slot)
	drag(screen(Stone),w.hud.slot_visual_rect(slot2).get_center())
	assert(body(Stone).stowed and w.backpack.items[slot2]==Stone)
	w.hud.bag_open=false
	# Carry the real prop through a normal address change to the second screen.
	assert(Travel.move_to_address(w,w.actor,Second))
	await near("LEVEL_PROP_STONE_C")
	w.hud.bag_open=true
	await frames(.12)
	var landing:Vector2=w.actor.position+Vector2(-32.,-30.)
	var target:Vector2=w.get_viewport().get_canvas_transform()*landing
	drag(w.hud.slot_visual_rect(slot2).get_center(),target)
	await frames(.9)
	assert(not body(Stone).stowed and body(Stone).location_id==Second and w.backpack.items[slot2].is_empty())
	assert(body(Stone).position.distance_to(landing)<3.)
	w.hud.bag_open=false
	print("CLIP_END props ",Engine.get_process_frames())
	var snap:Dictionary=Profile.make(w)
	for row:Dictionary in snap.world.entities:
		if row.id==Stone:assert(row.prop_form=="stone" and row.location_id==Second)
	var forged:Dictionary=snap.duplicate(true)
	for row:Dictionary in forged.world.entities:
		if row.id==Bench:row.prop_form="potion"
	assert(not w.restore_meadow_profile(forged))
	assert(body(Bench).stowed and body(Stone).location_id==Second)
	assert(w.save_meadow_profile())
	assert(Profile.load_scene(host,host.profile_path))
	await frames(.3)
	host=current_scene
	w=host.world
	check_lamps()
	assert(not lit(LampA) and lit(LampB) and lit(LampC))
	assert(token(LampB)==initial_b and token(LampC)==initial_c)
	assert(body(Bench).stowed and w.backpack.items[slot]==Bench and w.hud.pocket_art(Bench)==Props.texture("bench"))
	assert(body(Bench).get_parameter("alive") and is_equal_approx(float(body(Bench).get_parameter("size")),actual_size),str([body(Bench).get_parameter("alive"),body(Bench).get_parameter("size"),actual_size]))
	assert(body(Stone).location_id==Second and w._visual_for_target(Stone).texture==Props.texture("stone"))
	assert(is_equal_approx(float(body(Stone).get_parameter("mass")),edited_mass) and is_equal_approx(float(w.remote.painted_hues[Stone]),.71))
	assert(is_equal_approx(float(w._visual_for_target(Bench).get_meta("base_size")),Props.initial_size("bench")))
	# The real hour is recorded with props in two regions; subsequent
	# changes to module ownership and object position are restored by Q.
	assert(Travel.move_to_address(w,w.actor,ID))
	await frames(2.2)
	var past:Dictionary=w.world_history.selection(.2)
	assert(not past.is_empty())
	var past_stamp:float=past.stamp
	assert(w.utility_artifacts.module_bank.move_instance(w.actor.entity_id,LampB,initial_b,true))
	assert(Travel.move_to_address(w,w.actor,Second))
	await near(Stone)
	w.hud.bag_open=true
	await frames(.1)
	drag(screen(Stone),w.hud.slot_visual_rect(slot2).get_center())
	assert(body(Stone).stowed)
	w.hud.bag_open=false
	assert(Travel.move_to_address(w,w.actor,ID))
	assert(Travel._place(w,w.actor,Vector2(5310,530),0.,ID))
	await frames(.18)
	w.cam.force_update_scroll()
	w.hud.bag_open=true
	await frames(.1)
	var drop_point:Vector2=w.get_viewport().get_canvas_transform()*Vector2(5270,535)
	drag(w.hud.slot_visual_rect(slot2).get_center(),drop_point)
	await frames(.8)
	assert(not body(Stone).stowed and body(Stone).location_id==ID)
	w.hud.bag_open=false
	assert(Travel.move_to_address(w,w.actor,Second))
	assert(w.world_clock.set_pace_scale(4.))
	while w.world_history.now<past_stamp+History.HOUR+.25:await physics_frame
	assert(not w.world_history.selection().is_empty())
	# Ordinary time button and its actual historical transaction.
	assert(w.hud.activate_tool("time-button"))
	var old:=host
	key(KEY_E)
	await frames(.5)
	assert(current_scene!=old)
	w=current_scene.world
	check_lamps()
	assert(w.actor.location_id==ID and lit(LampB) and token(LampB)==initial_b and lit(LampC))
	assert(body(Stone).location_id==Second and body(Bench).stowed and w.backpack.items[slot]==Bench)
	assert(not w.actor.record.get_component("ABILITY_BANK").get("instances",{}).has(initial_b))
	# Copy an authored stone in the actual Lake using an ordinary pocket
	# gesture; the copy must never restore as an unrelated bottle.
	host=current_scene
	assert(Travel.move_to_address(w,w.actor,Second))
	await near(Stone)
	w.hud.bag_open=true
	await frames(.1)
	drag(screen(Stone),w.hud.slot_visual_rect(slot2).get_center())
	assert(body(Stone).stowed)
	w.hud.bag_open=false
	assert(Travel.move_to_address(w,w.actor,Lake.ID))
	var contact:Vector2=Lake.deep_contact(Lake.ART.position.x+650)
	assert(Travel._place(w,w.actor,contact+Vector2(0,64),0.,Lake.ID))
	await frames(.15)
	w.cam.force_update_scroll()
	w.hud.bag_open=true
	await frames(.12)
	drag(w.hud.slot_visual_rect(slot2).get_center(),w.get_viewport().get_canvas_transform()*contact)
	await frames(.2)
	var duplicated_id:String=w.DuplicationLake.COPY_PREFIX+str(w.duplication_lake.copy_serial)
	var duplicate:=body(duplicated_id)
	assert(is_instance_valid(duplicate) and duplicate!=body(Stone) and Props.form(duplicate)=="stone" and duplicate.record.get_component("ABILITY_SET").is_empty(),str([duplicated_id,w.duplication_lake.copy_serial]))
	assert(w._visual_for_target(duplicated_id).texture==Props.texture("stone"))
	assert(is_equal_approx(float(duplicate.get_parameter("size")),float(body(Stone).get_parameter("size"))))
	assert(is_equal_approx(float(duplicate.get_parameter("mass")),edited_mass) and is_equal_approx(float(w.remote.painted_hues[duplicated_id]),.71))
	w.hud.bag_open=false
	assert(w.save_meadow_profile())
	assert(Profile.load_scene(host,host.profile_path))
	await frames(.3)
	w=current_scene.world
	assert(body(duplicated_id).location_id==Lake.ID and Props.form(body(duplicated_id))=="stone")
	assert(w._visual_for_target(duplicated_id).texture==Props.texture("stone") and w.hud.pocket_art(duplicated_id)==Props.texture("stone"))
	print("PASS F6 AUTHORED PROPS: 10 declared bodies across two screens; distinct lamp tokens, real scanner and hack, pickability, pocket transport, exact art, genuine lake copy and historical restoration")
	current_scene.queue_free()
	await process_frame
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
