extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Colors=preload("res://scripts/meadows/meadow_color_states.gd")
const Space=preload("res://scripts/meadows/meadow_spatial_catalog.gd")
const Router=preload("res://scripts/runtime2d/location_router_2d.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const STATIC=[{"id":"COLOR","hue":.57,"value":20}]
const RAINBOW=[{"id":"RAINBOW","value":2}]
var w:Node
var hz:=60
func _initialize()->void:call_deferred("_test")
func frames(seconds:float):
	for i in ceili(seconds*hz):await physics_frame
	await process_frame
func key(code:Key,down:bool)->void:
	var e:=InputEventKey.new()
	e.physical_keycode=code
	e.keycode=code
	e.pressed=down
	w._input(e)
func press(code:Key)->void:
	key(code,true)
	key(code,false)
func aim(p:Vector2,held_left:=false)->void:
	var e:=InputEventMouseMotion.new()
	e.position=p
	if held_left:e.button_mask=MOUSE_BUTTON_MASK_LEFT
	w._input(e)
func mouse(p:Vector2,down:bool)->void:
	var e:=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=down
	e.position=p
	w._input(e)
func place(b:Node,p:Vector2)->void:
	b.position=p
	b.motion.reset_on_surface(p,0.)
	b.velocity=Vector2.ZERO
	b._sync_projection()
func slot_for(id:String)->int:
	return w.backpack.items.find(id)
func select_slot(id:String)->void:
	if not w.hud.bag_open:press(KEY_I)
	var slot:=slot_for(id)
	assert(slot>=0)
	var p:Vector2=w.hud.slot_visual_rect(slot).get_center()
	mouse(p,true)
	mouse(p,false)
	assert(w.hud.slot_selected==slot)
func dose(id:String,item:String,fx:Array)->Node:
	var index:int=w.backpack.items.find("")
	assert(index>=0)
	var result:Node=w.create_meadow_consumable(id,item,w.actor.position,w.actor.motion.elevation,index,fx)
	assert(is_instance_valid(result) and result.stowed)
	return result
func valid_authoring():
	var data:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/meadow_population_catalog.json"))
	var rows:Array=data.locations.back().entities
	rows[2].form="rainbow_donut"
	rows[2].dose=RAINBOW.duplicate(true)
	rows[3].form="color_potion"
	rows[3].dose=STATIC.duplicate(true)
	var router:=Router.new()
	var space:=Space.new()
	assert(router.import_catalog(data) and space.import_catalog(data,router),space.last_error)
	assert(space.population[rows[2].id].dose==RAINBOW)
	for bad in [[{"id":"COLOR","hue":2.,"value":3}],[{"id":"RAINBOW","value":61}],[{"id":"RAINBOW","value":1},{"id":"RAINBOW","value":2}],[{"id":"HEAL","value":1}]]:
		rows[3].dose=bad
		assert(router.import_catalog(data) and not space.import_catalog(data,router),"invalid authored dose: "+str(bad))
	assert(not Colors.valid_effects([{"id":"MORI"},{"id":"RAINBOW","value":2}],false))
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,800)
	valid_authoring()
	var host:=Session.instantiate()
	host.location_catalog_path="res://tests/fixtures/meadow_color_population_catalog.json"
	root.add_child(host)
	current_scene=host
	await frames(.15)
	w=host.world
	assert(w.spatial.population.size()==4)
	assert(is_equal_approx(float(w.entities.get_entity("LEVEL_QA_DONUT").food_effects[0].value),2.0) and w.entities.get_entity("LEVEL_QA_DONUT").food_effects[0].id=="RAINBOW")
	assert(is_equal_approx(float(w.entities.get_entity("LEVEL_QA_POTION").food_effects[0].hue),.57) and w.entities.get_entity("LEVEL_QA_POTION").food_effects[0].id=="COLOR")
	assert(w._visual_for_target("LEVEL_QA_DONUT").material.get_shader_parameter("temporary_pigment_enabled"))
	var hero:Node=w.actor
	var fox:Node=w._fox
	w.cam.position_smoothing_enabled=false
	place(hero,Vector2(650,500))
	place(fox,Vector2(730,500))
	fox.set_parameter("ai_enabled",false)
	fox.set_parameter("control_source","NONE")
	await frames(.15)
	assert(w.remote.apply_color(hero,.2))
	var base_hue:float=w.moon._sprite.material.get_shader_parameter("remote_pigment_hue")
	var vial:=dose("QA_STATIC","COLOR_VIAL",STATIC)
	assert(is_instance_valid(vial))
	select_slot("QA_STATIC")
	press(KEY_E)
	assert(w.entities.get_entity("QA_STATIC")==null)
	assert(Colors.state(hero).static.source=="QA_STATIC")
	assert(w.moon._sprite.material.get_shader_parameter("temporary_pigment_enabled"))
	assert(is_equal_approx(w.moon._sprite.material.get_shader_parameter("temporary_pigment_hue"),.57))
	var donut:Node=w.create_meadow_consumable("QA_RAINBOW","RAINBOW_DONUT",Vector2(600,500),0.,-1,RAINBOW)
	assert(is_instance_valid(donut))
	var art:Sprite2D=w._visual_for_target(donut.entity_id)
	assert(art.material.get_shader_parameter("temporary_pigment_enabled"))
	var phase0:float=art.material.get_shader_parameter("temporary_pigment_hue")
	await frames(.10)
	assert(is_equal_approx(phase0,art.material.get_shader_parameter("temporary_pigment_hue")))
	await frames(.25)
	assert(not is_equal_approx(phase0,art.material.get_shader_parameter("temporary_pigment_hue")))
	var authored_effects:Array=donut.food_effects.duplicate(true)
	donut.food_effects=[]
	await frames(.04)
	assert(Colors.state(donut).is_empty() and not art.material.get_shader_parameter("temporary_pigment_enabled"))
	donut.food_effects=authored_effects
	await frames(.07)
	assert(art.material.get_shader_parameter("temporary_pigment_enabled"))
	# Real grab into an empty pocket; then eat the same object with E.
	var index:int=w.backpack.items.find("")
	assert(index>=0 and w.hud.bag_open)
	var p:=art.get_global_transform_with_canvas().origin
	var dest:Vector2=w.hud.slot_visual_rect(index).get_center()
	# A lost button cancels the real drag. The actual held pointer must
	# advertise LEFT, just as a physical mouse/trackpad event does.
	mouse(p,true)
	aim(dest)
	mouse(dest,false)
	assert(not donut.stowed and slot_for("QA_RAINBOW")==-1 and w._drag_id.is_empty())
	mouse(p,true)
	aim(dest,true)
	mouse(dest,false)
	assert(donut.stowed and slot_for("QA_RAINBOW")==index)
	select_slot("QA_RAINBOW")
	press(KEY_E)
	assert(not w.backpack.items.has("QA_RAINBOW") and w.entities.get_entity("QA_RAINBOW")==null)
	assert(Colors.state(hero).rainbow.source=="QA_RAINBOW" and Colors.state(hero).has("static"))
	assert(not is_equal_approx(w.moon._sprite.material.get_shader_parameter("temporary_pigment_hue"),.57))
	var both:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w)))
	assert(w.moon._sprite.material.get_shader_parameter("temporary_pigment_vivid"))
	var saved_phase:float=Colors.state(hero).rainbow.phase
	assert(w.remote.apply_color(hero,.8))
	assert(not is_equal_approx(base_hue,w.moon._sprite.material.get_shader_parameter("remote_pigment_hue")))
	await frames(2.2)
	assert(not Colors.state(hero).has("rainbow") and Colors.state(hero).has("static"))
	assert(is_equal_approx(w.moon._sprite.material.get_shader_parameter("temporary_pigment_hue"),.57))
	assert(is_equal_approx(w.remote.painted_hues[hero.entity_id],.8))
	w.world_clock.set_pace_scale(8.0)
	w.world_clock.affects_luna=true
	await frames(2.6)
	assert(Colors.state(hero).is_empty() and not w.moon._sprite.material.get_shader_parameter("temporary_pigment_enabled"))
	assert(is_equal_approx(w.remote.painted_hues[hero.entity_id],.8))
	assert(w.restore_meadow_profile(both))
	hero=w.actor
	fox=w._fox
	assert(is_equal_approx(Colors.state(hero).rainbow.phase,saved_phase))
	assert(is_equal_approx(w.moon._sprite.material.get_shader_parameter("temporary_pigment_hue"),Colors.rainbow_hue(saved_phase)))
	assert(is_equal_approx(w.remote.painted_hues[hero.entity_id],.2))
	# A thrown color vial uses the real FlaskPortion collision and receiver.
	place(hero,Vector2(650,500))
	place(fox,Vector2(730,500))
	fox.set_parameter("ai_enabled",false)
	fox.set_parameter("control_source","NONE")
	await frames(.12)
	dose("QA_THROW","COLOR_VIAL",STATIC)
	select_slot("QA_THROW")
	var target:Vector2=w._hack_pick_rect(fox).get_center()
	aim(target)
	key(KEY_E,true)
	await frames(.6)
	assert(w.reflected_cast._potion_hold>=w.reflected_cast.DRINK_HOLD)
	key(KEY_E,false)
	await frames(1.0)
	assert(w.reflected_cast.last_receiver==StringName(fox.entity_id),"real potion hit")
	assert(Colors.state(fox).static.source=="QA_THROW")
	assert(w._visual_for_target(fox.entity_id).material.get_shader_parameter("temporary_pigment_enabled"))
	# Same local/world clock, the player remains independent at a stopped world.
	w.world_clock.affects_luna=false
	assert(w.world_clock.set_pace_scale(0.0))
	var fox_remaining:float=Colors.state(fox).static.remaining
	var hero_remaining:float=Colors.state(hero).static.remaining
	await frames(.4)
	assert(is_equal_approx(Colors.state(fox).static.remaining,fox_remaining))
	assert(Colors.state(hero).static.remaining<hero_remaining)
	w.world_clock.set_mode("NORMAL")
	await frames(.2)
	assert(Colors.state(fox).static.remaining<fox_remaining)
	# Bad snapshot must be rejected before altering the real color.
	var bad:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w)))
	for row in bad.world.entities:
		if row.id==hero.entity_id:row.color_states.static.hue=2.0
	assert(not w.restore_meadow_profile(bad))
	assert(Colors.state(hero).static.hue==.57)
	print("MEADOWS COLOR DOSES OK: authoring, real food and drinks, layered color, remote base, snapshot, actual throw and clocks")
	quit()
