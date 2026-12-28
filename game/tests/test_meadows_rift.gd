extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Space=preload("res://scripts/meadows/meadow_spatial_catalog.gd")
const Router=preload("res://scripts/runtime2d/location_router_2d.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Rift=preload("res://scripts/meadows/meadow_rift.gd")
const Fixture="res://tests/fixtures/meadow_rift_catalog.json"
const Region="QA_SPATIAL_TEMPLATE"
var w:Node
var hz:=30
func _initialize():call_deferred("_test")
func frames(t:float):
	for i in ceili(t*hz):await physics_frame
	await process_frame
func mouse(p:Vector2,down:bool):
	var e:=InputEventMouseButton.new()
	e.position=p
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=down
	w._input(e)
func aim(p:Vector2):
	var e:=InputEventMouseMotion.new()
	e.position=p
	e.button_mask=MOUSE_BUTTON_MASK_LEFT
	w._input(e)
func place(p:Vector2):
	w.actor.position=p
	w.actor.motion.reset_on_surface(p,0.)
	w.actor.velocity=Vector2.ZERO
	w.actor._impulse_velocity=Vector2.ZERO
	w.actor._sync_projection()
func dip(from:Vector2,id:String,tool:bool):
	var target:Vector2=w.get_viewport().get_canvas_transform()*Vector2(5250,420)
	mouse(from,true)
	assert(not w._drag_id.is_empty(),str([from,w.hud.hit(from),id]))
	aim(target)
	await frames(.95)
	print("DIP ",id," ",w.rift._held_rift())
	assert(w.rift.contaminated(id,tool))
	mouse(target,false)
	await frames(.12)
	assert(w._drag_id.is_empty())
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	var d:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Fixture))
	var router:=Router.new()
	var space:=Space.new()
	assert(router.import_catalog(d) and space.import_catalog(d,router),space.last_error)
	assert(space.rifts.size()==1)
	for bad in [[5455,380],[4881,286]]:
		var broken:Dictionary=d.duplicate(true)
		broken.locations.back().spatial.rifts[0].point=bad
		assert(router.import_catalog(broken) and not space.import_catalog(broken,router))
		assert(space.rifts.size()==1)
	var host:=Session.instantiate()
	host.location_catalog_path=Fixture
	host.profile_path="user://rift_%d_%d.json"%[hz,root.size.x]
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	w.rift._rng.seed=712903
	assert(w.spatial.rifts.size()==1)
	assert(Travel.move_to_address(w,w.actor,Region))
	w.cam.position_smoothing_enabled=false
	place(Vector2(5180,420))
	await frames(.25)
	w.cam.force_update_scroll()
	assert(w.hud.activate_tool("compass"))
	await dip(w.hud.tool_center(),"compass",true)
	assert(w.tool_is_carried("compass"))
	var compass_before:int=w.utility_artifacts.gravity_index
	await frames(5.2)
	assert(w.rift.actions.get(Rift.tool_key("compass"),0)>0)
	print("COMPASS ",compass_before," -> ",w.utility_artifacts.gravity_index)
	assert(w.hud.activate_tool("wand"))
	# The real compass may finish the preceding five-second interval in
	# mid-lift. Selecting the wand ends the field but cannot teleport Luna
	# onto the ground. Wait for the ordinary physical landing before the
	# next actual pointer gesture; the separate ensemble covers overlaps.
	for i in hz*4:
		if w._can_use_scene_controls():break
		await physics_frame
	assert(w._can_use_scene_controls())
	await frames(.15)
	w.cam.force_update_scroll()
	await dip(w.hud.tool_center(),"wand",true)
	assert(w.tool_is_carried("wand"))
	var donuts:int=w.backpack.items.find("")
	assert(donuts>=0)
	var donut:Node=w.create_meadow_consumable("QA_RIFT_DONUT","DONUT",w.actor.position,0.,donuts)
	assert(is_instance_valid(donut))
	var potions:int=w.backpack.items.find("")
	assert(potions>=0)
	var potion:Node=w.create_meadow_consumable("QA_RIFT_POTION","ALC-R12",w.actor.position,0.,potions)
	assert(is_instance_valid(potion))
	w.hud.bag_open=true
	await frames(.15)
	await dip(w.hud.slot_visual_rect(donuts).get_center(),donut.entity_id,false)
	assert(w.backpack.items[donuts]==donut.entity_id and donut.stowed)
	await dip(w.hud.slot_visual_rect(potions).get_center(),potion.entity_id,false)
	assert(w.backpack.items[potions]==potion.entity_id and potion.stowed)
	w.hud.bag_open=false
	var normal_dose:Array=donut.food_effects.duplicate(true)
	assert(w.rift.dose(donut)[0].id in ["RAINBOW","COLOR","HEAL","REGEN"] and donut.food_effects==normal_dose)
	# Body contact must come from the physical head, not a cursor hit.
	w.hud.activate_tool("compass")
	var a:Node=w.actor
	var id:String=a.entity_id
	var original:float=a.get_parameter("size")
	place(Vector2(5175,420))
	await frames(.1)
	var interaction:=InputEventKey.new()
	interaction.keycode=KEY_E
	interaction.physical_keycode=KEY_E
	interaction.pressed=true
	w._input(interaction)
	interaction.pressed=false
	w._input(interaction)
	for i in range(90):
		await physics_frame
		if w.rift.contaminated(id):break
	w.set_test_input(Vector2.ZERO)
	await frames(.1)
	print("HEAD at ",a.position," ",w.rift._head_rift(a))
	assert(w.rift.contaminated(id))
	var key:=Rift.body_key(id)
	assert(is_equal_approx(w.rift.states[key].original_size,original))
	w.rift.states[key].delay=5.0 # Deterministic independent save / dose before chaotic displacement.
	place(Vector2(5200,450))
	await frames(.15)
	assert(w.save_meadow_profile())
	var snapshot:Dictionary=Profile.make(w)
	assert(snapshot.rift_states.has(key))
	var bad:Dictionary=snapshot.duplicate(true)
	bad.rift_states[key].rift="UNKNOWN"
	assert(not Profile.restore(w,bad))
	assert(Profile.load_scene(host,host.profile_path))
	await frames(.4)
	host=current_scene
	w=host.world
	a=w.actor
	assert(w.rift.contaminated(id) and w.rift.contaminated("wand",true) and w.rift.contaminated("QA_RIFT_DONUT"))
	# Use an actual corrupted potion via E. Its seeded dose is chosen
	# deterministically and not simply the original healing recipe.
	assert(w.hud.activate_tool("scanner")) # Neither held corrupted compass nor its lift field interferes with this isolated dose.
	place(Vector2(5350,440))
	await frames(.1)
	var p:Node=w.entities.get_entity("QA_RIFT_POTION")
	var dose_key:=Rift.body_key(p.entity_id)
	var row:Dictionary=w.rift.states[dose_key]
	row.seed=1 # the next real random choice is the rainbow effect
	var held_potion_slot:int=w.backpack.items.find(p.entity_id)
	w.hud.slot_selected=held_potion_slot
	var event:=InputEventKey.new()
	event.keycode=KEY_E
	event.physical_keycode=KEY_E
	event.pressed=true
	w._input(event)
	event.pressed=false
	w._input(event)
	assert(w.entities.get_entity("QA_RIFT_POTION")==null and w.backpack.items[held_potion_slot].is_empty() and not w.rift.states.has(dose_key))
	assert(not preload("res://scripts/meadows/meadow_color_states.gd").state(a).is_empty())
	var held:float=w.rift.states[key].remaining
	w.world_clock.affects_luna=true
	assert(w.world_clock.set_pace_scale(0.0))
	await frames(.5)
	assert(is_equal_approx(w.rift.states[key].remaining,held))
	assert(w.world_clock.set_pace_scale(1.0))
	w.world_clock.affects_luna=false
	var seen_sizes:Dictionary={}
	var moved:=false
	var start:Vector2=a.position
	for i in 35:
		await frames(1.)
		seen_sizes[a.get_parameter("size")]=true
		moved=moved or a.position.distance_to(start)>50.
		assert(a.location_id==Region)
	assert(moved and seen_sizes.size()>1 and w.rift.actions.get(key,0)>1,str([moved,seen_sizes,w.rift.actions]))
	w.hud.activate_tool("camera")
	await frames(30.)
	assert(not w.rift.contaminated(id) and is_equal_approx(a.get_parameter("size"),original))
	assert(not w.rift.contaminated("wand",true) and not w.rift.contaminated("QA_RIFT_DONUT") and not w.rift.contaminated("QA_RIFT_POTION"))
	assert(w.entities.get_entity("QA_RIFT_DONUT").food_effects==normal_dose)
	# A second physical dip, this time with a gravity gun. Its next real
	# pulses should pull every visible loose object and scatter it again.
	w.cam.position_smoothing_enabled=false
	place(Vector2(5180,420))
	await frames(.2)
	w.cam.force_update_scroll()
	var left:Node=w.create_meadow_consumable("QA_FIELD_A","DONUT",Vector2(5220,475),0.)
	var right:Node=w.create_meadow_consumable("QA_FIELD_B","DONUT",Vector2(5220,370),0.)
	assert(is_instance_valid(left) and is_instance_valid(right))
	# Corrupted wand edits real ordinary world targets, and each visual
	# echo is half-size, passive, opaque and never pauses simulation.
	var original_fields:Array=[]
	for b in [left,right]:
		original_fields.append([b.get_parameter("size"),b.get_parameter("mass"),b.get_parameter("gravity_scale"),b.get_parameter("bounciness")])
	assert(w.hud.activate_tool("wand"))
	await dip(w.hud.tool_center(),"wand",true)
	var wand_key:=Rift.tool_key("wand")
	var prior_actions:int=w.rift.actions.get(wand_key,0)
	for i in range(hz*7):
		await physics_frame
		if w.rift.actions.get(wand_key,0)>prior_actions:break
	await process_frame
	assert(w.rift.actions.get(wand_key,0)>prior_actions and w.pause_world.mode.is_empty() and not w.editor.visible)
	assert(w.rift._hack_panels.size()>0)
	for echo:Dictionary in w.rift._hack_panels:
		assert(echo.panel.scale==Vector2.ONE*.5 and echo.panel.modulate.a==1.0 and echo.panel.mouse_filter==Control.MOUSE_FILTER_IGNORE and echo.panel.process_mode==Node.PROCESS_MODE_DISABLED)
	var echo_hues:Dictionary={}
	for echo:Dictionary in w.rift._hack_panels:
		assert(float(echo.panel.echo_hue) in Rift.HACK_ECHO_HUES)
		assert(not echo.panel.echo_hue in echo_hues.values())
		echo_hues[echo.id]=echo.panel.echo_hue
		echo.age=.80
	assert(w.editor.echo_hue < 0.0)
	assert(Rift.HACK_ECHO_HUES.size()==8)
	w.rift._present_hack_panels(.01)
	for echo:Dictionary in w.rift._hack_panels:assert(echo.panel.modulate.a==1.0 and echo.panel.echo_hue==echo_hues[echo.id] and echo.panel._footer_material.get_shader_parameter("echo_hue")==echo_hues[echo.id])
	w.rift._present_hack_panels(.25)
	assert(w.rift._hack_panels.is_empty() and w.pause_world.mode.is_empty())
	var changed_fields:=0
	for j in 2:
		var b:Node=[left,right][j]
		var current:=[b.get_parameter("size"),b.get_parameter("mass"),b.get_parameter("gravity_scale"),b.get_parameter("bounciness")]
		if current!=original_fields[j]:changed_fields+=1
	assert(changed_fields>0)
	for b in [left,right]:b.set_parameter("gravity_scale",1.0)
	assert(w.hud.activate_tool("gravity-gun"))
	await dip(w.hud.tool_center(),"gravity-gun",true)
	var wave_key:=Rift.tool_key("gravity-gun")
	# Polarity is now randomized. These two seeds exercise both real outcomes.
	w.rift.states[wave_key].seed=1
	w.rift.states[wave_key].delay=.05
	for i in range(hz*6):
		await physics_frame
		if w.rift.actions.get(wave_key,0)>=1:break
	assert(w.rift.actions.get(wave_key,0)==1)
	assert(left._impulse_velocity.dot(left.position.direction_to(a.position))>0. and right._impulse_velocity.dot(right.position.direction_to(a.position))>0.,str([left._impulse_velocity,right._impulse_velocity]))
	var before_left:Vector2=left.position
	var before_right:Vector2=right.position
	await frames(.45)
	assert(left.position.distance_to(before_left)>2. and right.position.distance_to(before_right)>2.)
	w.rift.states[wave_key].seed=2
	w.rift.states[wave_key].delay=.05
	for i in range(hz*7):
		await physics_frame
		if w.rift.actions.get(wave_key,0)>=2:break
	assert(w.rift.actions.get(wave_key,0)>=2)
	assert(left._impulse_velocity.dot(a.position.direction_to(left.position))>0. and right._impulse_velocity.dot(a.position.direction_to(right.position))>0.,str([left._impulse_velocity,right._impulse_velocity]))
	# Hourglass changes the real shared simulation pace, never STOP.
	assert(w.hud.activate_tool("hourglass"))
	await dip(w.hud.tool_center(),"hourglass",true)
	var pace_key:=Rift.tool_key("hourglass")
	for i in range(hz*7):
		await physics_frame
		if w.rift.actions.get(pace_key,0)>0:break
	assert(w.rift.actions.get(pace_key,0)>0 and w.world_clock.scale()!=1. and w.world_clock.scale()>0.)
	assert(w.world_clock.set_pace_scale(1.0))
	# Existing history is real, including world/entity state and dips.
	# Force a deterministic QA random branch to exercise automatic rewind
	# without risking a random selection of FORWARD at this test point.
	assert(w.hud.activate_tool("time-button"))
	await dip(w.hud.tool_center(),"time-button",true)
	var old_branch:int=w.world_history.branch
	var previous:Dictionary=w.world_history.selection()
	assert(not previous.is_empty() and not previous.state.rift_states.has(Rift.tool_key("time-button")))
	var t:Dictionary=w.rift.states[Rift.tool_key("time-button")]
	for n in range(1,100):
		var seed:int=n
		for j in 4:seed=(seed*48271)%2147483647
		if float(seed)/2147483647.<.5:
			t.seed=n
			break
	t.delay=.01
	for i in range(120):
		await physics_frame
		if current_scene!=host:break
	await process_frame
	assert(current_scene!=host,"automatic historical rewind did not commit")
	host=current_scene
	w=host.world
	assert(w.world_history.branch==old_branch+1 and not w.rift.contaminated("time-button",true))
	assert(w.entities.get_entity("QA_FIELD_A")==null and w.entities.get_entity("QA_FIELD_B")==null)
	print("PASS F6 RIFT: real dips, actual doses and chaos, physical field, clock, full rewind, safe profile ",hz," ",root.size)
	host.queue_free()
	await process_frame
	quit()
