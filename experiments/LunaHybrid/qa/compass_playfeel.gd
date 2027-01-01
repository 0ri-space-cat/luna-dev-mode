extends SceneTree
# Original F6 rail and editor exercised through real F5 HUD/scene input.
const Meadow=preload("res://meadow.tscn")
const Hud=preload("res://ui/meadows_slice/meadow_hud.gd")
const Lake=preload("res://world/lake_stage.gd")
const UtilityFixture=preload("res://qa/utility_hack_fixture.gd")
const GROUPS:=["AFFECTS_LUNA","AFFECTS_CREATURES","AFFECTS_OBJECTS"]
var w:Node
var g:Node
var ui:Node
var fox:RigidBody3D
var obj:RigidBody3D
var clone:Node3D
var hz:=60
var proof:=""
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func tap(k:Key):
	for pressed in [true,false]:
		var e:=InputEventKey.new();e.physical_keycode=k;e.keycode=k;e.pressed=pressed;root.push_input(e,true)
func button(p:Vector2,down:bool,canceled:=false):
	var e:=InputEventMouseButton.new();e.position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;e.canceled=canceled;root.push_input(e,true)
func motion(p:Vector2,held:=false):
	var e:=InputEventMouseMotion.new();e.position=p;e.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0;root.push_input(e,true)
func click(p:Vector2):
	motion(p);button(p,true);button(p,false)
func rail(y:float)->Vector2:
	return ui.hud.tool_center()+(Hud.COMPASS_CENTER+Vector2(0,y))*ui.hud.compass_scale()
func shot(name:String):
	if proof.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame;await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(proof)
	assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func set_groups(mask:int):
	# A carried compass does not open a secret on ordinary click.
	click(root.size*.5);await frames(2);assert(not ui.editor.visible)
	await UtilityFixture.open(self,"compass","GRAVITY_COMPASS")
	for i in GROUPS.size():
		var sw:CheckButton=ui.editor.controls[GROUPS[i]]
		var desired:bool=bool(mask&(1<<i))
		if sw.button_pressed!=desired:
			click(sw.get_global_rect().get_center());await process_frame
		assert(sw.button_pressed==desired)
	if mask==2:await shot("02-compass-original-hack")
	click(ui.editor.global_position+Vector2(226,ui.editor.size.y-41))
	await frames(2)
	assert(not ui.editor.visible)
	for i in GROUPS.size():assert(g.gravity_groups[GROUPS[i]]==bool(mask&(1<<i)))
	await UtilityFixture.pickup(self,"compass")
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
	proof=OS.get_environment("LUNA_COMPASS_PROOF")
	w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
	g=w.gameplay;ui=g.hud
	var orig_start:Vector3=w.start_pos
	for b:RigidBody3D in g.foxes.values():
		b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
		if b.species=="fox":fox=b
		elif b.species=="turtle":obj=b
		else:b.capture()
	obj.record.set_parameter("alive",false)
	obj.record.set_parameter("gravity_scale",.5)
	fox.record.set_parameter("gravity_scale",.75)
	# Exercise original lake gate, deep water and real independent clone.
	w.player.position=w.lake.gate_point()+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
	await frames(hz/3);tap(KEY_E);await frames(hz/3)
	assert(w.lake.inside)
	w.player.position=Lake.ground_point(Vector2(610,Lake.shore_y(610)-35.))+Vector3.UP*.06
	await frames(hz+10)
	assert(not w.lake.clones.is_empty())
	clone=w.lake.clones.values()[0]
	var clone_rid:RID=clone.get_rid()
	clone.ai_enabled=false;clone.action="ROAM";clone.gravity_scale_value=.8
	w.player.position=w.lake.gate_point()+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
	await frames(hz/3);tap(KEY_E);await frames(hz/3)
	assert(not w.lake.inside)
	w.player.position=orig_start;w.player.velocity=Vector3.ZERO
	await frames(5)
	tap(KEY_6);await frames(2)
	assert(g.active_tool=="compass")
	# E cycle never enters the rail-only extremes.
	for idx in [1,2,3,0]:
		tap(KEY_E);await frames(1)
		assert(g.gravity_index==idx)
	# Capture removes queued click-to-walk; drag remains active outside
	# original rail. Escape cancels the preview, not the game.
	g.click_goal=orig_start+Vector3.RIGHT*.5;g.click_run=true
	button(rail(0.),true);motion(rail(-42.),true);await frames(1)
	assert(g.gravity_index==2 and ui.utility_artifacts.compass_dragging and not g.click_goal.is_finite() and not g.click_run)
	motion(rail(-65.)+Vector2(100,0),true);await frames(2)
	assert(g.gravity_index==4)
	await shot("01-zero-field-preview")
	tap(KEY_ESCAPE);await frames(1)
	assert(g.gravity_index==0 and not ui.utility_artifacts.compass_dragging and not ui.pause_menu.visible)
	button(rail(0.),false)
	# Lost left mask/focus cancellation and switch cancellation.
	button(rail(0.),true);motion(rail(60.),true)
	assert(g.gravity_index==5)
	motion(rail(60.),false);await frames(1)
	assert(g.gravity_index==0 and not ui.utility_artifacts.compass_dragging)
	button(rail(0.),true);motion(rail(60.),true);button(rail(60.),false,true)
	await frames(1);assert(g.gravity_index==0 and not ui.utility_artifacts.compass_dragging)
	button(rail(0.),true);motion(rail(60.),true);tap(KEY_3);await frames(1)
	assert(g.active_tool=="wand" and g.gravity_index==0 and not ui.utility_artifacts.compass_dragging)
	button(rail(60.),false);tap(KEY_6);await frames(1)
	# F6 exact six field strengths and threshold positions.
	for row in [[-60.,4],[-44.,2],[-20.,1],[0.,0],[40.,3],[60.,5]]:
		click(rail(row[0]));await frames(2)
		assert(g.gravity_index==row[1])
		assert(is_equal_approx(g.gravity_for(GROUPS[0]),g.GRAVITY_STRENGTHS[row[1]]))
	assert(g.gravity_for(GROUPS[0])==5.)
	await shot("03-overload-field")
	tap(KEY_E);await frames(1);assert(g.gravity_index==0)
	click(rail(-60.));await frames(2);assert(g.gravity_index==4)
	# All group combinations independently affect the same real bodies
	# including dead critter (object category) and a real Luna lake clone.
	var clone_base:=Lake.ground_point(Vector2(530,655))+Vector3.UP*.65
	var fox_base:Vector3=orig_start+Vector3(1.,.72,-.8)
	var obj_base:Vector3=orig_start+Vector3(-1.,.72,-.7)
	for mask in 8:
		await set_groups(mask)
		w.player.position=orig_start+Vector3.UP*.65;w.player.velocity=Vector3.ZERO
		fox.global_position=fox_base;fox.linear_velocity=Vector3.ZERO;fox.sleeping=false
		obj.global_position=obj_base;obj.linear_velocity=Vector3.ZERO;obj.sleeping=false
		clone.position=clone_base;clone.velocity=Vector3.ZERO
		await frames(3)
		var y_player:float=w.player.velocity.y
		var y_fox:float=fox.linear_velocity.y
		var y_obj:float=obj.linear_velocity.y
		var y_clone:float=clone.velocity.y
		print("mask ",mask," measured physical vy ",[y_player,y_fox,y_obj,y_clone])
		assert((absf(y_player)<.08) if mask&1 else (y_player<-.1))
		assert((absf(y_fox)<.08 and absf(y_clone)<.08) if mask&2 else (y_fox<-.1 and y_clone<-.1))
		assert((absf(y_obj)<.08) if mask&4 else (y_obj<-.1))
		assert(absf(fox.gravity_scale-float(fox.get_parameter("gravity_scale"))*(0. if mask&2 else 1.))<.005,str([fox.gravity_scale,fox.get_parameter("gravity_scale")]))
		assert(absf(obj.gravity_scale-float(obj.get_parameter("gravity_scale"))*(0. if mask&4 else 1.))<.005)
		assert(clone.get_rid()==clone_rid and is_equal_approx(clone.gravity_scale_value,.8))
		if mask==2:await shot("04-creatures-only-field")
	# The same object awakened joins the creatures group, preserving RID.
	await set_groups(2)
	var item_rid:RID=obj.get_rid()
	obj.record.set_parameter("alive",true);await frames(3)
	assert(obj.get_rid()==item_rid and is_zero_approx(obj.gravity_scale))
	obj.record.set_parameter("alive",false);await frames(3)
	assert(obj.get_rid()==item_rid and is_equal_approx(obj.gravity_scale,.5))
	click(rail(0.));await frames(2)
	assert(g.gravity_index==0 and absf(fox.gravity_scale-float(fox.get_parameter("gravity_scale")))<.005 and absf(obj.gravity_scale-float(obj.get_parameter("gravity_scale")))<.005,str([g.gravity_index,fox.gravity_scale,obj.gravity_scale]))
	print("PASS original compass rail, cancellation, all 8 real physical categories and clone identity ",hz)
	quit()
