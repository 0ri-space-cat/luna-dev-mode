extends SceneTree
# Real F5 gameplay entry and the original F6 HUD input, backed by live
# 3D actors, physics queries and actual UI save events.
const Meadow=preload("res://meadow.tscn")
var w:Node
var g:Node
var ui:CanvasLayer
var fox:RigidBody3D
var hz:=60
var proof:=""
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func key(k:Key,down:bool):
	var e:=InputEventKey.new();e.keycode=k;e.physical_keycode=k;e.pressed=down
	root.push_input(e,true)
func tap(k:Key):
	key(k,true);key(k,false)
func motion(p:Vector2):
	var e:=InputEventMouseMotion.new();e.position=p;root.push_input(e,true)
func button(p:Vector2,down:bool):
	var e:=InputEventMouseButton.new();e.position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down
	root.push_input(e,true)
func click(p:Vector2):
	motion(p);button(p,true);button(p,false)
func shot(name:String):
	if proof.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(proof)
	assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func target()->Vector2:
	return w.camera.unproject_position(fox.global_position+Vector3.UP*.43*fox.size_current)
func prep_fauna(distance:=1.12):
	fox.record.set_parameter("behavior_mode","IDLE")
	fox.record.set_parameter("ai_enabled",false)
	fox.frozen=0.;fox.burned=0.
	fox.linear_velocity=Vector3.ZERO
	w.player.position=w.start_pos
	w.player.velocity=Vector3.ZERO
	fox.global_position=w.player.position+Vector3(distance,-.07,-1.15)
	await frames(ceili(.25*hz))
func select(id:String):
	g.select_tool(id)
	await frames(2)
func save_editor():
	var p:Vector2=ui.editor.global_position+Vector2(226,ui.editor.size.y-41)
	click(p)
	await frames(2)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,720)
	proof=OS.get_environment("LUNA_3D_MECH_PROOF")
	w=Meadow.instantiate();root.add_child(w);current_scene=w
	await frames(hz/2)
	g=w.gameplay;preload("res://qa/legacy_wand_profile_fixture.gd").install(g)
	assert(is_instance_valid(g) and is_instance_valid(g.hud))
	ui=g.hud
	assert(g.foxes.values().filter(func(b):return b.species=="fox").size()==1)
	for body in g.foxes.values():
		if body.species!="fox":body.capture()
	fox=g.foxes.values()[0]
	await prep_fauna(.65)
	assert(w.player.is_on_floor() and fox.grounded)
	await shot("00-spatial-hud")
	# Show same actual physics geometry with painted art hidden, without
	# altering player or collision state.
	var previous_mask:int=w.player.collision_mask
	tap(KEY_F8);await frames(2)
	assert(w.stage.underlayer_visible and w.player.collision_mask==previous_mask)
	await shot("00b-underside")
	tap(KEY_F8);await frames(2);assert(not w.stage.underlayer_visible)
	# Activate real wand via original HUD and face actual fox in scene.
	await select("wand")
	var p:=target()
	print("PICK ",p," hit ",g.cursor_ray(p)," target ",fox.global_position);assert(g.target_fox(p)==fox,str(["pick",p,fox.global_position]))
	w.girl.rotation.y=atan2(fox.global_position.x-w.player.global_position.x,fox.global_position.z-w.player.global_position.z);tap(KEY_E);await frames(ceili(hz*2.7))
	assert(ui.editor.visible and ui.editor.id==fox.entity_id)
	ui.editor.show_tab("Физика");await frames(2)
	await shot("01-original-hack")
	assert(ui.editor.controls.has("size") and ui.editor.controls.has("mass"))
	# Set the original slider then click its actual original Save area.
	ui.editor.pending["size"]=1.36
	ui.editor.pending["mass"]=2.0
	await save_editor()
	print("HACK SAVE ",ui.editor.visible," size ",fox.get_parameter("size")," mass ",fox.mass," rejected ",g.rejected_edits," pending ",ui.editor.pending," place ",fox.can_place(fox.global_position,1.36));assert(not ui.editor.visible and absf(fox.get_parameter("size")-1.36)<.01 and is_equal_approx(fox.mass,2.0))
	await frames(hz/2)
	assert(fox.size_current>1.3 and is_equal_approx(fox.collider.shape.radius,fox.BASE_RADIUS*fox.size_current))
	await shot("02-scaled-fox")
	# Remote uses the exact F6 color window; actual shared fox shader wave.
	await select("remote");click(target());await frames(2)
	assert(ui.remote.visible)
	var center:Vector2=ui.remote.hue_wheel.get_global_rect().get_center()
	var radius:float=minf(ui.remote.hue_wheel.size.x,ui.remote.hue_wheel.size.y)*.425
	click(center+Vector2.from_angle(-PI*.5+TAU*.66)*radius);await frames(2)
	await shot("03-original-remote")
	click(ui.remote.submit.get_global_rect().get_center())
	await frames(ceili(.54*hz))
	assert(fox.color_progress>0. and fox.color_progress<1. and is_instance_valid(fox.rain_fx) and not fox.rain_fx.committed)
	await shot("04-color-rain")
	await frames(ceili(hz*1.25))
	assert(fox.color_progress>=1. and fox.paint_color!=fox.COLOR_ORIGINAL)
	await shot("05-painted-fox")
	# Real compass settings: actual click on original compass mark 4.
	await select("compass")
	var Hud=preload("res://ui/meadows_slice/meadow_hud.gd")
	var k:float=ui.hud.vitals_scale(root.size)
	var point:Vector2=ui.hud.tool_center()+(Hud.COMPASS_CENTER+Vector2(0.,Hud.COMPASS_MARKS[4]-4.))*k
	click(point);await frames(4)
	assert(g.gravity_index==4 and is_zero_approx(fox.gravity_scale))
	await shot("06-compass-zero-g")
	g.set_gravity_index(0);await frames(4)
	assert(is_equal_approx(fox.gravity_scale,1.))
	# Actual gravity-gun press holding a massive fox; force physically
	# changes RigidBody velocity, released capture cannot stick to HUD.
	await prep_fauna(1.36)
	await select("gravity-gun")
	var dist_before:float=fox.global_position.distance_to(w.player.global_position)
	var gun_target:=target();motion(gun_target);button(gun_target,true)
	assert(g.pull_held and g.pull_target==fox)
	await frames(ceili(.40*hz))
	print("PULL actual velocity ",fox.linear_velocity," dist ",fox.global_position.distance_to(w.player.global_position)," before ",dist_before," held ",g.pull_held);assert(fox.linear_velocity.length()>.10 and fox.global_position.distance_to(w.player.global_position)<dist_before+.15)
	await shot("07-gravity-pull")
	button(ui.hud.tool_center(),false);await frames(2)
	assert(not g.pull_held and not fox.held)
	await prep_fauna(1.25)
	await select("tamagotchi");click(target());await frames(ceili(.60*hz))
	assert(is_instance_valid(g.capsule) and g.capsule==fox and fox.stored and fox.freeze and not fox.visible)
	await shot("08-captured")
	var landing:Vector3=w.player.global_position+Vector3(-1.25,0.,-.12)
	var landing_screen:Vector2=w.camera.unproject_position(landing)
	click(landing_screen);await frames(ceili(.60*hz))
	assert(g.capsule==null and not fox.stored and fox.visible and fox.collision_layer==4)
	assert(Vector2(fox.global_position.x-landing.x,fox.global_position.z-landing.z).length()<.45)
	await shot("09-released-same-fox")
	# Four ordinary spells, exact original orbs, actual world contacts.
	for slot:int in [0,1,2,3]:
		await prep_fauna(1.42)
		g.mana=100.
		g.cooldowns.clear()
		await select("wand")
		click(ui.hud.spell_center(slot));await frames(2)
		assert(g.spell==slot)
		var hp:int=fox.hp
		var point_fox:=target()
		motion(point_fox);key(KEY_SHIFT,true)
		button(point_fox,true);button(point_fox,false)
		key(KEY_SHIFT,false)
		await frames(ceili(.38*hz))
		await shot("10-spell-%d"%slot)
		await frames(ceili(.50*hz))
		match slot:
			0:assert(fox.hp<hp and fox.burned>0.,str([slot,fox.hp,g.last_spell_contact]))
			1:assert(fox.frozen>1.,str([slot,fox.frozen,g.last_spell_contact]))
			2:assert(fox.hp<hp,str([slot,fox.hp,g.last_spell_contact]))
			3:assert(g.last_spell_contact==fox.entity_id)
	# Held directional beam follows the aim and stops immediately on release.
	await prep_fauna(1.42)
	g.mana=100.;g.cooldowns.clear()
	await select("wand");click(ui.hud.spell_center(0));await frames(2)
	var aim:=target();motion(aim);key(KEY_SHIFT,true);button(aim,true)
	var before_hp:int=fox.hp
	await frames(ceili(.65*hz))
	assert(g.cast_channel and g.mana<90. and fox.hp<before_hp)
	await shot("11-held-stream")
	button(aim,false);key(KEY_SHIFT,false);await frames(2)
	assert(not g.cast_channel and not g.cast_button)
	await select("remote");tap(KEY_ENTER);await frames(3)
	assert(ui.remote.visible and ui.remote._item_buttons.has("fox"))
	click(ui.remote._item_buttons["fox"].get_global_rect().get_center());await frames(2)
	await shot("12-original-spawner")
	click(ui.remote.submit.get_global_rect().get_center());await frames(4)
	assert(g.foxes.values().filter(func(b):return b.species=="fox").size()==2 and not ui.remote.visible)
	await shot("13-spawned-fox")
	print("PASS HYBRID MECHANICS: actual original UI hack/size/mass, color rain, compass, gravity hold/release, capsule identity, four magic contacts, real underside geometry ",hz)
	quit()
