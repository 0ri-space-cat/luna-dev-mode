extends SceneTree
# One active item: an explicitly selected backpack item cannot apply a
# previously selected artifact through any alternate key or hidden UI.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
var w:Node
var host:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func edge(k:Key,down:bool):
	var e:=InputEventKey.new()
	e.physical_keycode=k;e.keycode=k;e.pressed=down
	w.get_viewport().push_input(e,true)
func key(k:Key):
	edge(k,true);edge(k,false)
func click(p:Vector2):
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down
		w.get_viewport().push_input(e,true)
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
	var d:=OS.get_environment("LUNA_ACTIVE_POCKET_PROOF")
	if d.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(d)
	root.get_texture().get_image().save_png(d.path_join(label+".png"))
func pocket(id:String):
	assert(w.hud.bag_open and w.hud.activate_tool(id))
	click(w.hud.slot_visual_rect(0).get_center())
	assert(w._selected_pocket() and w.hud.slot_selected==0)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://active_pocket_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	await frames(9);w=host.world
	var a:Node=w.actor
	var fox:Node=w._fox
	var u:Node=w.utility_artifacts
	var start:=Vector2(590,444)
	place(a,start);place(fox,start+Vector2(110,0))
	fox.set_parameter("behavior_mode","IDLE")
	w.cam.position_smoothing_enabled=false
	await frames(4)
	key(KEY_I)
	pocket("wand")
	assert(w.hud.hit(w.hud.spell_center(0)).is_empty())
	var mana:float=w.mana
	edge(KEY_SHIFT,true);key(KEY_Q);edge(KEY_SHIFT,false)
	assert(w.fire.clock<0. and w.mana==mana)
	key(KEY_ENTER);assert(not w.tool_window.visible)
	aim(w._hack_pick_rect(fox).get_center());key(KEY_H)
	assert(not w.editor.visible and w._selected_pocket())
	await capture("01-potion-active")
	click(w.hud.tool_center())
	assert(not w._selected_pocket() and not w.hud.wheel_open)
	assert(w.hud.hit(w.hud.spell_center(0))=="SPELL_0")
	await capture("02-wand-active")
	click(w.hud.tool_center());assert(w.hud.wheel_open)
	key(KEY_ESCAPE)
	pocket("gravity-gun")
	aim(w._hack_pick_rect(fox).get_center())
	var impulse:Vector2=fox._impulse_velocity
	key(KEY_F)
	assert(not u.pull_held() and fox._impulse_velocity==impulse and u._pull_cooldown==0.)
	# Previously active peg/compass and prism cannot quietly receive focus.
	pocket("compass")
	var vial:Node=w._inventory_bodies["HEALTH_POTION"]
	assert(vial.set_parameter("portions",2))
	var g:int=u.gravity_index
	var former_dial:Vector2=w.hud.tool_center()+w.hud.COMPASS_CENTER*w.hud.compass_scale()+Vector2(0,66)*w.hud.compass_scale()
	click(former_dial)
	assert(not u.compass_dragging and u.gravity_index==g)
	# If the old dial is now free world space, this deliberately active
	# potion may throw exactly one real portion, never change gravity.
	if w.reflected_cast.potion_in_flight():assert(vial.get_parameter("portions")==1)
	else:assert(vial.get_parameter("portions")==2)
	pocket("prism")
	await frames(3)
	assert(not w.prism_held() and not w._prism_glass.visible)
	pocket("hourglass")
	assert(not w.hud.hourglass_arc_visible())
	pocket("laptop");key(KEY_ENTER)
	assert(not w.notebook.has_focus_mode())
	pocket("remote");key(KEY_ENTER)
	assert(not w.remote.has_focus_mode())
	pocket("bestiary");key(KEY_ENTER)
	assert(not u.field_guide.visible)
	pocket("tamagotchi");click(w.hud.tool_center())
	assert(not w._selected_pocket() and not w.hud.wheel_open)
	await capture("03-ball-active")
	print("PASS one active pocket or tool: first touch selects, spell, pull, prism, compass, Enter, H isolated ",hz," ",root.size)
	quit()
