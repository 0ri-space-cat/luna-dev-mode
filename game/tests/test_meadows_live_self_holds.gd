extends SceneTree
# Real F6 entry and delivered physical input events; no direct advancement
# of the hidden hold timers or direct editor opening.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
var host:Node
var w:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func key(k:Key,down:bool):
	var e:=InputEventKey.new()
	e.keycode=k;e.physical_keycode=k;e.pressed=down
	root.push_input(e,true)
func tap(k:Key):
	key(k,true);key(k,false)
func aim(p:Vector2,held:=false):
	var e:=InputEventMouseMotion.new()
	e.position=p;e.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0
	root.push_input(e,true)
func mouse(p:Vector2,down:bool):
	var e:=InputEventMouseButton.new()
	e.position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down
	root.push_input(e,true)
func screen(p:Vector2)->Vector2:return host.game_rect().position+p
func local_screen(p:Vector2)->Vector2:return p-host.game_rect().position
func place(p:Vector2):
	var a:Node=w.actor
	a.position=p;a.location_id=w._entity_location(p)
	a.motion.reset_on_surface(p,0.)
	a.velocity=Vector2.ZERO;a.direction=Vector2.ZERO;a._impulse_velocity=Vector2.ZERO
	a._sync_projection()
func proof(label:String):
	var dir:=OS.get_environment("LUNA_SELF_HOLDS_PROOF")
	if dir.is_empty() or DisplayServer.get_name()=="headless":return
	DirAccess.make_dir_recursive_absolute(dir)
	await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(dir.path_join(label+".png"))==OK)
func empty_point()->Vector2:
	var extent:Vector2=w.get_viewport_rect().size
	for y in [.65,.72,.56,.45]:
		for x in [.65,.61,.72,.45,.38,.55]:
			var p:=extent*Vector2(x,y)
			if w._can_hold_self_hack(p) and w._interaction_context(p)=="SELF_HOLD":return screen(p)
	return Vector2.INF
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,800) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1280" else Vector2i(1024,640)
	host=Session.instantiate()
	host.profile_path="user://live_self_holds_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	await frames(12);w=host.world
	w.cam.position_smoothing_enabled=false
	assert(w.access.set_wand_mode("DEVELOPER") and w.hud.activate_tool("wand"))
	place(Vector2(410,510));await frames(4)
	var p:=empty_point()
	assert(p.is_finite(),"No free aim for E self-hack")
	aim(p);key(KEY_E,true)
	await frames(ceili(.30*hz))
	print("E SELF short ",w._self_hold," context=",w._interaction_context(local_screen(p)))
	assert(w._self_hold>0. and not w._self_mouse_hold and w._target.is_empty())
	key(KEY_E,false)
	await frames(2)
	assert(w._self_hold<0. and w._target.is_empty())
	# Deliberate empty-space E survives normal elapsed time.
	aim(p);key(KEY_E,true)
	await frames(ceili(2.85*hz))
	assert(w._self_hold>0. and w._target.is_empty(),str([w._self_hold,w._target]))
	await frames(ceili(.9*hz))
	print("E SELF long hold=",w._self_hold," windup=",w._self_windup," target=",w._target," visible=",w.editor.visible)
	assert(w._target=="LUNA" and w.editor.visible,"E hidden self-hack must open real editor")
	key(KEY_E,false)
	await frames(ceili(.4*hz));await proof("01-E-self-editor")
	assert(w.commit_target("LUNA",{"speed":1.2,"see_invisible":true}))
	assert(w.actor.get_parameter("see_invisible") and is_equal_approx(float(w.actor.get_parameter("speed")),1.2))
	await frames(3)
	# An active physical stamp, loaded with the lamp's real token.
	var service=w.utility_artifacts.module_bank
	var stamp=w.utility_artifacts.reality_stamp
	var lamp:Node=stamp.lamp
	assert(service.move_instance(w.ENTITY_ID,lamp.entity_id,"MEADOWS_LAMP_GLOW",true))
	assert(stamp.load_template("MEADOWS_LAMP_GLOW"))
	assert(w.hud.activate_tool("stamp"))
	place(Vector2(610,444));await frames(6)
	p=screen(w._hack_pick_rect(w.actor).get_center())
	var dip:Dictionary=w.rift.head_dip_candidate()
	assert(not dip.is_empty() and not dip.get("busy",false),"The actual rift must be in reach")
	var rift_point:Vector2=w.get_viewport().get_canvas_transform()*(w.rift.geometry[dip.id].point-Vector2(0,24.))
	assert(not stamp.self_target_at(rift_point) and w._interaction_context(rift_point)=="RIFT","Explicitly pointing the neighbouring rift must still select it")
	print("STAMP context=",w._interaction_context(local_screen(p))," can=",stamp._can_self_hold(local_screen(p))," point=",p)
	assert(stamp._can_self_hold(local_screen(p)),"Physical own silhouette must accept self hold")
	aim(p);mouse(p,true);mouse(p,false)
	assert(w.actor.temporary_ability.is_empty() and not stamp.apply(w.actor))
	aim(p);key(KEY_E,true)
	await frames(ceili(.7*hz))
	print("E STAMP short ",stamp._self_hold)
	assert(stamp._self_hold>0. and w.actor.temporary_ability.is_empty())
	key(KEY_E,false);await frames(2)
	assert(stamp._self_hold<0. and w.actor.temporary_ability.is_empty())
	# Holding on the actual self for the real duration, not a single manual tick.
	p=screen(w._hack_pick_rect(w.actor).get_center())
	aim(p);key(KEY_E,true)
	await frames(ceili(2.85*hz))
	assert(stamp._self_hold>0. and w.actor.temporary_ability.is_empty(),str(stamp._self_hold))
	await frames(ceili(.55*hz))
	print("E STAMP long hold=",stamp._self_hold," ability=",w.actor.temporary_ability," marks=",stamp.marks.size())
	assert(w.actor.temporary_ability=="GLOW" and w.actor.emits_local_light() and stamp.marks.size()==1)
	key(KEY_E,false)
	assert(w.actor.record.get_component("ABILITY_SET").is_empty() and stamp.current().id=="MEADOWS_LAMP_GLOW" and not stamp.unload_template())
	w.world_clock.set_time_of_day(70)
	await frames(10)
	await proof("02-E-self-stamp-glow")
	print("PASS real E self-hack and temporary glow stamp ",hz," ",root.size)
	quit()
