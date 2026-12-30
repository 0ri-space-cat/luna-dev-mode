extends SceneTree
# Standard F6 outer window. Physical close approach, ordinary far clicks,
# tool identity lease, a real destroyed/repaired HUD cell and permissions.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
var w:Node
var host:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(seconds:float):
	for i in ceili(seconds*hz):await physics_frame
	await process_frame
func place(p:Vector2)->bool:
	if not Travel._place(w,w.actor,p,0.,w._entity_location(p)):return false
	w.actor.velocity=Vector2.ZERO;w.actor._impulse_velocity=Vector2.ZERO
	return true
func outer(p:Vector2)->Vector2:return host.frame.position+p*host.frame.size/Vector2(host.game_viewport.size)
func mouse(p:Vector2,down:bool,canceled:=false):
	var e:=InputEventMouseButton.new()
	e.position=outer(p);e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;e.canceled=canceled
	root.push_input(e,true)
func aim(p:Vector2,down:=false):
	var e:=InputEventMouseMotion.new()
	e.position=outer(p);e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
	root.push_input(e,true)
func click(p:Vector2):mouse(p,true);mouse(p,false)
func key(code:Key):
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.pressed=down;e.physical_keycode=code;e.keycode=code
		Input.parse_input_event(e)
func snap(label:String):
	var d:=OS.get_environment("LUNA_HUD_CONTACT_PROOF")
	if d.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(d)
	assert(root.get_texture().get_image().save_png(d.path_join(label+".png"))==OK)
func legal_compass_drop()->Dictionary:
	for radius:float in [52.,65.,80.,98.,110.]:
		for i in 32:
			var point:Vector2=w.actor.position+Vector2.from_angle(float(i)*TAU/32.)*radius
			var candidate:Vector2=w.get_viewport().get_canvas_transform()*point
			if w.get_viewport_rect().has_point(candidate) and w.hud.hit(candidate).is_empty() and w._tool_floor_address("compass",candidate).is_finite():
				return {"point":point,"screen":candidate}
	return {}

func near(id:String,require_drop:=false)->bool:
	var placed:=0
	var overlaps:=0
	# Place only on real dry ground. Camera stays in the already supported
	# LOCKED mode; repeated physics ticks update the actual sprite/canvas.
	for anchor:Vector2 in [Vector2(650,430),Vector2(430,470),Vector2(870,360),Vector2(1010,350),Vector2(280,480),Vector2(690,280),Vector2(260,207),Vector2(310,192),Vector2(170,389),Vector2(300,238)]:
		assert(w.utility_artifacts.configure_camera("FOLLOW",""))
		if not place(anchor):continue
		await frames(.08);w.cam.force_update_scroll()
		assert(w.utility_artifacts.configure_camera("LOCKED",""))
		await frames(.05);w.cam.force_update_scroll()
		var rect:Rect2=w.hud.hack_contact_rect(id)
		var inverse:Transform2D=w.get_viewport().get_canvas_transform().affine_inverse()
		for dy in [65.,110.,155.,32.,0.,190.,-20.,-45.,-62.]:
			for dx in [0.,-50.,50.,-90.,90.]:
				var desired:Vector2=inverse*(rect.get_center()+Vector2(dx,dy)*w.hud.vitals_scale(w.get_viewport_rect().size))
				if not place(desired):continue
				placed+=1
				await frames(.04)
				if w._hud_contact_rect_reachable(id):overlaps+=1
				if w._hud_contact_at(rect.get_center())==id and (not require_drop or not legal_compass_drop().is_empty()):return true
	print("CONTACT SEARCH ",id," placed ",placed," overlaps ",overlaps," BASE ",w._hud_contact_base()," eligible ",w._hud_contact_eligible(id)," hit ",w.hud.hit(w.hud.hack_contact_rect(id).get_center())," body ",w.luna_screen()," rect ",w.hud.hack_contact_rect(id))
	return false
func far()->void:
	assert(w.utility_artifacts.configure_camera("FOLLOW",""))
	assert(place(Vector2(650,430)))
	await frames(.1)
func edit_field(id:String,field:String,value:Variant):
	assert(w._target==id and w.editor.visible,str([id,w._target]))
	assert(w.commit_target(id,{field:value}),str([id,field,value]))
	assert(w._target.is_empty())
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT").begins_with("1024") else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://hud_contact_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	await frames(.3);w=host.world
	w.cam.position_smoothing_enabled=false
	assert(w.hud.activate_tool("wand") and w.window_limit)
	var count:int=w.entities.count_live()
	await far()
	var health:Vector2=w.hud.hack_contact_rect("HEALTH").get_center()
	assert(w._hud_contact_at(health)=="" and w._hud_contact_previews.is_empty())
	click(health);assert(w._target.is_empty())
	click(w.hud.map_rect().get_center());assert(w.hud.map_large and w._target.is_empty())
	key(KEY_ESCAPE);await frames(.08);assert(not w.hud.map_large)
	await snap("01-far-hud-no-contour")
	assert(await near("HEALTH"),"physical health HUD not reachable")
	health=w.hud.hack_contact_rect("HEALTH").get_center()
	aim(health);await frames(.12)
	assert(w._hud_contact_previews.has("HEALTH"))
	await snap("02-health-close-rainbow")
	mouse(health,true);assert(w._target.is_empty())
	mouse(health,false,true);assert(w._target.is_empty())
	click(health);assert(w._target=="HEALTH" and is_instance_valid(w.editor.get_node_or_null("TargetPortrait")))
	await frames(.4);await snap("03-health-editor")
	edit_field("HEALTH","max_health",150)
	assert(w.actor.get_parameter("max_health")==150 and w.window_limit)
	# PLAYFUL or closed eyes do not acquire a nearby HUD editor.
	assert(w.access.set_wand_mode("PLAYFUL"))
	click(health);assert(w._target.is_empty() and w._hud_contact_at(health)=="")
	assert(w.access.set_wand_mode("DEVELOPER"))
	assert(await near("PORTRAIT"),"actual portrait contact")
	var portrait:Vector2=w.hud.hack_contact_rect("PORTRAIT").get_center()
	aim(portrait);await frames(.08)
	click(portrait);assert(w._target=="PORTRAIT" and w.editor.visible)
	assert(w.editor.entries.has("Физика") and not w.editor.entries["Разум"].any(func(spec):return spec.id=="see_invisible"))
	w.close_target()
	await far()
	click(w.hud.hack_contact_rect("BACKPACK").get_center());assert(w.hud.bag_open)
	var slot:int=w.backpack.items.find("")
	assert(slot>=0)
	var id:="BACKPACK_SLOT_%d"%slot
	assert(await near(id),"empty cell contact")
	var cell:Vector2=w.hud.hack_contact_rect(id).get_center()
	aim(cell);await frames(.12);await snap("04-cell-close")
	click(cell);assert(w._target==id and w.editor.controls.has("MAX_HEALTH") and not w.editor.controls.has("COLLISION"))
	edit_field(id,"MAX_HEALTH",0)
	assert(not w.backpack.slot_solid(slot) and w.bag_traveler.slot_health(slot)==0)
	click(cell);edit_field(id,"MAX_HEALTH",24)
	assert(w.backpack.slot_solid(slot) and w.bag_traveler.slot_health(slot)==24)
	w.hud.bag_open=false
	await far()
	assert(w.hud.activate_tool("compass"))
	assert(await near("WAND_SLOT",true),"carried compass contact with reachable legal drop")
	# The deliberate drag out of a contacted tool slot still moves the real
	# carried artifact rather than opening its editor.
	var drop:=legal_compass_drop()
	assert(not drop.is_empty())
	var drag_pos:Vector2=drop.point
	var drag_target:Vector2=drop.screen
	mouse(w.hud.tool_center(),true);aim(drag_target,true);await frames(.25);mouse(drag_target,false)
	await frames(.5)
	assert(w._target.is_empty() and not w.tool_is_carried("compass") and w._showcase_ground["compass"].point.distance_to(drag_pos)<.2)
	assert(w._pick_showcase_tool("compass"))
	assert(w.hud.activate_tool("compass"))
	await frames(.08)
	assert(w._hud_contact_at(w.hud.tool_center())=="WAND_SLOT")
	var button:Vector2=w.hud.tool_center()
	aim(button);await frames(.12);await snap("05-tool-close")
	click(button);assert(w._target=="GRAVITY_COMPASS" and w._hud_tool_lease=="compass")
	assert(w.editor.entries.has("Параметры") and is_instance_valid(w.editor.get_node_or_null("TargetPortrait")))
	assert(w.access.set_wand_mode("PLAYFUL"))
	assert(not w.commit_target("GRAVITY_COMPASS",{"AFFECTS_CREATURES":false}))
	assert(w.access.set_wand_mode("DEVELOPER"))
	var title:Label=w.editor.get_node("TargetTitle")
	assert(title.get_theme_font("font").get_string_size(title.text,HORIZONTAL_ALIGNMENT_LEFT,-1,title.get_theme_font_size("font_size")).x<=168.+.01)
	await frames(.4);await snap("06-carried-tool-editor")
	edit_field("GRAVITY_COMPASS","AFFECTS_CREATURES",false)
	assert(not w.utility_artifacts.gravity_groups.AFFECTS_CREATURES and w.tool_is_carried("compass") and w._hud_tool_lease.is_empty())
	# All existing editable artifact contracts are shared, not fabricated
	# new parameters: carried hourglass, gravity gun and time button.
	for item in [["hourglass","HOURGLASS","AFFECTS_LUNA",false],["gravity-gun","GRAVITY_GUN","REVERSE_PULL_THRESHOLD",4.],["time-button","TIME_BUTTON","TIME_DIRECTION","FORWARD"]]:
		assert(w.hud.activate_tool(item[0]))
		await frames(.08)
		assert(w._hud_contact_at(w.hud.tool_center())=="WAND_SLOT",str(item))
		click(w.hud.tool_center())
		edit_field(item[1],item[2],item[3])
		assert(w.tool_is_carried(item[0]) and w._hud_tool_lease.is_empty())
	assert(not w.world_clock.affects_luna and is_equal_approx(w.utility_artifacts.reverse_pull_threshold,4.) and w.utility_artifacts.time_direction=="FORWARD")
	# Far click remains normal wheel selection, not an unrestricted tool hack.
	await far();click(w.hud.tool_center());assert(w.hud.wheel_open and w._target.is_empty())
	key(KEY_ESCAPE);await frames(.08)
	assert(w.hud.activate_tool("wand"))
	assert(w.entities.count_live()==count)
	var data:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w)))
	assert(w.restore_meadow_profile(data))
	assert(w.actor.get_parameter("max_health")==150 and not w.utility_artifacts.gravity_groups.AFFECTS_CREATURES and w.bag_traveler.slot_health(slot)==24)
	print("PASS F6 HUD CONTACT: actual close UI, far ordinary clicks, rights, repair, carried compass identity and profile ",hz," ",root.size)
	host.queue_free();await process_frame
	quit()
