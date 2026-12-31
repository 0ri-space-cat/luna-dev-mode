extends SceneTree
# Real F5 ring/catalog mouse drag, physical body drop, E pickup, same models.
const Meadow=preload("res://meadow.tscn")
const Hud=preload("res://ui/meadows_slice/meadow_hud.gd")
var w:Node
var g:Node
var inv:Node
var ui:Node
var hz:=60
var proof:=""
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func key(k:Key,down:bool):
	var e:=InputEventKey.new();e.physical_keycode=k;e.keycode=k;e.pressed=down;root.push_input(e,true)
func tap(k:Key):
	key(k,true);key(k,false)
func motion(p:Vector2,held:=false):
	var e:=InputEventMouseMotion.new();e.position=p;e.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0;root.push_input(e,true)
func button(p:Vector2,down:bool,canceled:=false):
	var e:=InputEventMouseButton.new();e.position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;e.canceled=canceled;root.push_input(e,true)
func click(p:Vector2):
	motion(p);button(p,true);button(p,false)
func shot(name:String):
	if proof.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame;await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(proof)
	assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func wheel_point(id:String)->Vector2:
	var i:int=ui.hud.favorites.find(id)
	assert(i>=0)
	var hub:Vector2=ui.hud.wheel_center()
	return ui.hud.screen(hub)+(ui.hud.wheel_slot(hub,i)-hub)*ui.hud.vitals_scale(root.size)
func open_ring():
	tap(KEY_TAB);await frames(1);assert(ui.hud.wheel_open)
func valid_drop(id:String,offset:=Vector3.ZERO,avoid:=Vector2.INF)->Vector2:
	var base:Vector3=w.player.global_position+offset
	for radius:float in [.85,1.05,1.25,1.40]:
		for i in 12:
			var a:=TAU*float(i)/12.
			var p:=base+Vector3(cos(a)*radius,0.,sin(a)*radius)
			p.y=w.stage.height_at(Vector2(p.x,p.z),-4.)
			var screen:Vector2=w.camera.unproject_position(p)
			if inv._surface(id,screen).is_finite() and (not avoid.is_finite() or screen.distance_to(avoid)>28.):return screen
	assert(false,"No actual dry physical drop inside reach")
	return Vector2.INF
func drag(start:Vector2,finish:Vector2):
	motion(start);button(start,true);motion(finish,true)
	await frames(1)
	assert(not inv.dragging_id.is_empty() and not ui.hud.dragged_item.is_empty(),str([start,finish,start.distance_to(finish),inv.candidate_id,inv.candidate_menu,ui.hud.catalog_open,ui.hud.dragged_item]))
	button(finish,false)
	await frames(1)
	assert(inv.dragging_id.is_empty() and ui.hud.dragged_item.is_empty())
func pickup(id:String):
	var b:RigidBody3D=inv.records[id].body
	var p:=Vector2.INF
	for delta in [Vector3.ZERO,Vector3.UP*.04,Vector3.UP*.08,Vector3.DOWN*.02]:
		var screen:Vector2=w.camera.unproject_position(b.global_position+delta)
		if inv.pointed_tool(screen)==id:p=screen;break
	assert(p.is_finite(),str([id,b.global_position,b.get_contact_count(),b.linear_velocity]))
	motion(p);tap(KEY_E);await frames(3)
	assert(inv.carried(id) and g.active_tool==id and g.held_mesh==inv.records[id].model,str([id,inv.carried(id),b.position,b.get_contact_count()]))
func select_camera():
	if ui.hud.favorites.has("camera"):
		await open_ring();click(wheel_point("camera"));await frames(2)
	else:
		g.select_tool("camera");await frames(2)
	assert(g.active_tool=="camera")
func pointed_camera()->Vector2:
	var body:RigidBody3D=inv.records["camera"].body
	for offset in [Vector3.ZERO,Vector3.UP*.04,Vector3.UP*.08,Vector3.DOWN*.02]:
		var p:Vector2=w.camera.unproject_position(body.global_position+offset)
		if inv.pointed_tool(p)=="camera":return p
	assert(false,"camera pointer target")
	return Vector2.INF
func open_camera_editor():
	tap(KEY_3);await frames(2)
	w.girl.rotation.y=atan2(inv.records["camera"].body.global_position.x-w.player.global_position.x,inv.records["camera"].body.global_position.z-w.player.global_position.z);tap(KEY_E);await frames(ceili(hz*2.7))
	assert(ui.editor.visible and ui.editor.id=="CAMERA" and ui.editor.controls.keys()==["CAMERA_MODE","FOLLOW_TARGET"])
func choose_camera(mode:String,target:String):
	for id in ["CAMERA_MODE","FOLLOW_TARGET"]:
		var opt:OptionButton=ui.editor.controls[id]
		var value:String=mode if id=="CAMERA_MODE" else target
		var found:=false
		for i in opt.item_count:
			if opt.get_item_metadata(i)==value:
				opt.select(i);opt.item_selected.emit(i);found=true;break
		assert(found,str([id,value]))
	ui.editor.submitted.emit("CAMERA",ui.editor.pending.duplicate())
	await frames(2)
	assert(not ui.editor.visible)
func walk(action:String,seconds:float):
	Input.action_press(action);await frames(ceili(seconds*hz));Input.action_release(action);await frames(2)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
	proof=OS.get_environment("LUNA_CAMERA_PROOF")
	w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
	g=w.gameplay;inv=g.inventory;ui=g.hud
	var cam:Node=g.camera_runtime
	var fox:RigidBody3D
	for b:RigidBody3D in g.foxes.values():
		b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
		if b.species=="fox":fox=b
		else:b.capture()
	assert(cam.mode=="FOLLOW" and cam.subject()==w.player)
	# Actual existing selected tool action. Stabilise view, lock current
	# camera, then move physical Luna while the camera remains still.
	ui.hud.favorites[5]="camera"
	await select_camera()
	tap(KEY_E);await frames(2)
	assert(cam.mode=="LOCKED" and ui.utility_artifacts.camera_locked and inv.carried("camera"))
	var before:Transform3D=w.camera.global_transform
	var size:float=w.camera.size
	var at:Vector3=w.player.global_position
	var observed:=AABB(at,Vector3.ONE*.15)
	assert(w.external_camera_observes(observed) and not cam.observes_point(Vector3(100.,0.,0.)))
	key(KEY_V,true);await frames(8)
	assert(w.external_camera_observes(observed))
	key(KEY_V,false)
	await walk("walk_right",.75)
	assert(w.player.global_position.distance_to(at)>.35 and w.camera.global_transform.is_equal_approx(before))
	tap(KEY_2);await frames(5);assert(w.camera.size==size)
	await shot("01-camera-locked")
	tap(KEY_E);await frames(8);assert(cam.mode=="FOLLOW" and not ui.utility_artifacts.camera_locked)
	var initial:Transform3D=w.camera.global_transform
	await walk("walk_left",.7)
	assert(not w.camera.global_transform.is_equal_approx(initial))
	await shot("02-follow-restored")
	# Drop the same camera at a validated physical floor point.
	w.player.position=w.start_pos;w.player.velocity=Vector3.ZERO;tap(KEY_1);await frames(ceili(1.0*hz))
	await open_ring();await drag(wheel_point("camera"),valid_drop("camera"));await frames(ceili(1.25*hz))
	var physical:RigidBody3D=inv.records["camera"].body
	var physical_rid:RID=physical.get_rid()
	assert(not inv.carried("camera") and inv._grounded(inv.records["camera"]),str([inv.carried("camera"),physical.position,physical.linear_velocity,physical.get_contact_count(),inv.last_rejection]))
	tap(KEY_3);await frames(2)
	var token:String=g.wands.hack_wand_token()
	for tier in ["ORDINARY","PLAYFUL"]:
		g.wands.modes[token]=tier
		click(pointed_camera());await frames(1)
		assert(not ui.editor.visible and not g.click_goal.is_finite())
	g.wands.modes[token]="DEVELOPER"
	await open_camera_editor()
	assert(not cam.commit({"CAMERA_MODE":"LOCKED","FOLLOW_TARGET":"BAD_ID"}))
	assert(cam.mode=="FOLLOW" and cam.subject()==w.player)
	await shot("03-real-camera-editor")
	var fox_ai:bool=fox.record.get_parameter("ai_enabled")
	await choose_camera("LOCKED",fox.entity_id)
	assert(cam.mode=="LOCKED" and cam.subject()==fox and not cam.released_luna)
	await open_camera_editor()
	await choose_camera("FOLLOW",fox.entity_id)
	assert(cam.subject()==fox and cam.released_luna and not cam.allows_phantom_focus())
	assert(fox.record.get_parameter("ai_enabled")==fox_ai)
	var start:Vector3=w.player.global_position
	var camera_at:Transform3D=w.camera.global_transform
	tap(KEY_TAB);tap(KEY_M);key(KEY_V,true);key(KEY_V,false);tap(KEY_SPACE)
	assert(not ui.hud.wheel_open and not ui.hud.map_large and g.eyes_open() and not w.jump_queued)
	click(w.camera.unproject_position(fox.global_position+Vector3.UP*.4));assert(not ui.editor.visible)
	await frames(ceili(1.0*hz))
	assert(w.player.global_position.distance_to(start)>.2)
	assert(not w.camera.global_transform.is_equal_approx(camera_at))
	await shot("04-observe-fox")
	var tracked:Vector3=fox.global_position
	var tracking_camera:Transform3D=w.camera.global_transform
	fox.sim_impulse(Vector3.LEFT*2.2)
	await frames(ceili(.65*hz))
	assert(fox.global_position.distance_to(tracked)>.10 and not w.camera.global_transform.is_equal_approx(tracking_camera),str([tracked,fox.global_position,tracking_camera,w.camera.global_transform]))
	# User can return to Luna with Home and Escape without changing any
	# creature record or reconstructing the physical camera.
	tap(KEY_HOME);await frames(3)
	assert(cam.subject()==w.player and not cam.released_luna and cam.mode=="FOLLOW")
	assert(cam.configure("FOLLOW",fox.entity_id));tap(KEY_ESCAPE);await frames(3)
	assert(cam.subject()==w.player and not cam.released_luna and not ui.pause_menu.visible)
	assert(cam.configure("FOLLOW",fox.entity_id))
	# Missing or captured target restores only the release lease.
	fox.capture();await frames(3)
	assert(cam.subject()==w.player and not cam.released_luna)
	tap(KEY_HOME);assert(cam.mode=="FOLLOW" and cam.target_id.is_empty())
	# Recover actual artifact via E, same identity. Home and Esc restore a
	# camera lease, not an item or actor; ground records are not recreated.
	w.player.position=w.start_pos;w.player.velocity=Vector3.ZERO;await frames(2)
	await pickup("camera")
	assert(inv.records["camera"].body.get_rid()==physical_rid)
	# Enter lake through ordinary world gate. Existing static authored frame
	# is reset on region transition, then can be unlocked without blank margins.
	w.player.position=w.lake.gate_point()+Vector3.UP*.09;w.player.velocity=Vector3.ZERO;await frames(4)
	tap(KEY_E);await frames(4)
	assert(w.lake.inside and cam.mode=="LOCKED" and not cam.released_luna)
	var lake_anchor:Transform3D=w.camera.global_transform
	await walk("walk_right",.8)
	assert(w.camera.global_transform.is_equal_approx(lake_anchor))
	tap(KEY_E);await frames(15)
	assert(cam.mode=="FOLLOW" and not w.camera.global_transform.is_equal_approx(lake_anchor))
	var limit:Vector2=(Vector2(1280.,800.)*.5-Vector2(w.camera.size*float(root.size.x)/root.size.y,w.camera.size)*.5/w.Stage.UNIT).max(Vector2.ZERO)
	assert(absf(w.camera_pan.x)<=limit.x+.01 and absf(w.camera_pan.y)<=limit.y+.01)
	await shot("05-lake-unlocked-follow")
	print("PASS Camera: real carried lock, world independent, original editor and target lease, actual Luna autonomy, recovery, region and lake bounds")
	quit()
