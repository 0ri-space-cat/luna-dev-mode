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
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
	proof=OS.get_environment("LUNA_CUSTODY_PROOF")
	w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
	g=w.gameplay;inv=g.inventory;ui=g.hud
	var orig_start:Vector3=w.start_pos
	var fox:RigidBody3D
	for b:RigidBody3D in g.foxes.values():
		b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
		if b.species=="fox":fox=b
		else:b.capture()
	var wand_model:Node3D=g.held_mesh
	var wand_body:RigidBody3D=inv.records["wand"].body
	var wand_rid:RID=wand_body.get_rid()
	assert(inv.carried("wand") and wand_model.get_parent()==w.girl.rig)
	# Click inside slop remains original selection. Cancelled or invalid
	# drag never creates a floor ownership transition.
	await open_ring();click(wheel_point("remote"));await frames(2)
	assert(g.active_tool=="remote" and inv.carried("remote"))
	tap(KEY_3);await frames(2)
	assert(g.held_mesh==wand_model)
	await open_ring()
	var wp:=wheel_point("wand")
	button(wp,true);motion(wp+Vector2(70,-40),true);await frames(1)
	assert(inv.dragging_id=="wand")
	tap(KEY_ESCAPE);button(wp,false);await frames(1)
	assert(inv.carried("wand") and not wand_body.visible)
	await open_ring();await drag(wheel_point("wand"),Vector2(78,75))
	assert(inv.carried("wand") and not wand_body.visible and inv.last_rejection=="surface")
	# A rejected physical UI release now returns to the original re-opened wheel.
	assert(ui.hud.wheel_open);await frames(ceili(hz*.22));assert(ui.hud.returning_drag_item.is_empty())
	await shot("01-ring-before")
	var target:=valid_drop("wand")
	var fall_start:float=inv._surface("wand",target).y
	var start:=wheel_point("wand")
	button(start,true);motion(target,true);await frames(1);await shot("02-drag-wand")
	button(target,false);await frames(2)
	assert(not inv.carried("wand") and not ui.tool_is_carried("wand"))
	assert(wand_body.visible and wand_model.get_parent()==wand_body and g.held_mesh==null)
	assert(wand_body.get_rid()==wand_rid and wand_body.collision_layer==4)
	await frames(ceili(hz*.65))
	assert(inv._grounded(inv.records["wand"]) and wand_body.position.y<fall_start-.015 and Vector2(wand_body.linear_velocity.x,wand_body.linear_velocity.z).length()<.6)
	assert(ui.hud.wheel_tool(ui.hud.favorites.find("wand")).is_empty() and not ui.hud.catalog_tools().has("wand") and not ui.projection.carried)
	await shot("03-wand-real-ground")
	var mana:float=g.mana
	key(KEY_SHIFT,true);click(w.camera.unproject_position(fox.global_position+Vector3.UP*.3));key(KEY_SHIFT,false);await frames(3)
	assert(g.mana==mana and not g.cast_button and not ui.editor.visible)
	click(Vector2(82,80));await frames(2);assert(not ui.editor.visible)
	tap(KEY_4);await frames(2);assert(g.active_tool=="remote")
	tap(KEY_3);await frames(2);assert(g.active_tool=="remote")
	# Reset only the test player coordinates after click-to-walk probe;
	# the physical wand is never recreated or moved here.
	g.click_goal=Vector3.INF;w.player.position=orig_start;w.player.velocity=Vector3.ZERO;await frames(2)
	await pickup("wand")
	assert(inv.records["wand"].body.get_rid()==wand_rid and g.held_mesh==wand_model and not wand_body.visible and wand_body.collision_layer==0)
	assert(ui.hud.wheel_tool(ui.hud.favorites.find("wand"))=="wand" and ui.projection.carried)
	await shot("04-wand-recovered")
	# Dropping the physical original compass turns off its stored field;
	# picking that SAME body restores selected field and categories.
	tap(KEY_6);await frames(2)
	g.set_gravity_index(4);await frames(3)
	assert(g.gravity_for("AFFECTS_CREATURES")==0. and is_zero_approx(fox.gravity_scale))
	var cm:Node3D=g.held_mesh;var cb:RigidBody3D=inv.records["compass"].body;var cr:RID=cb.get_rid()
	await open_ring();await drag(wheel_point("compass"),valid_drop("compass"))
	await frames(ceili(hz*.65))
	assert(not inv.carried("compass") and g.gravity_index==4 and g.gravity_for("AFFECTS_CREATURES")==1. and fox.gravity_scale==1.)
	assert(cb.get_contact_count()>0 and cm.get_parent()==cb and g.held_mesh==null)
	await shot("05-compass-ground-field-off")
	await pickup("compass");await frames(3)
	assert(g.held_mesh==cm and cb.get_rid()==cr and g.gravity_for("AFFECTS_CREATURES")==0. and is_zero_approx(fox.gravity_scale))
	g.set_gravity_index(0);await frames(2)
	# Original catalog grid also accepts drag, with the original star
	# target and click selection still separate.
	tap(KEY_4);await frames(2)
	var rm:Node3D=g.held_mesh;var rb:RigidBody3D=inv.records["remote"].body;var rr:RID=rb.get_rid()
	await open_ring();click(ui.hud.screen(ui.hud.wheel_center()));await frames(2)
	assert(ui.hud.catalog_open)
	var remote_idx:int=ui.hud.catalog_tools().find("remote")
	var tile:Rect2=ui.hud.catalog_tile(remote_idx)
	var rp:Vector2=root.size*.5+(tile.get_center()-Hud.DESIGN*.5)*ui.hud.vitals_scale(root.size)
	await drag(rp,valid_drop("remote"));await frames(ceili(hz*.65))
	assert(not inv.carried("remote") and not ui.hud.catalog_tools().has("remote") and rb.get_contact_count()>0 and rm.get_parent()==rb)
	await shot("06-remote-ground")
	tap(KEY_ENTER);await frames(1);assert(not ui.remote.visible)
	await pickup("remote")
	assert(rb.get_rid()==rr and g.held_mesh==rm and inv.carried("remote"))
	await shot("07-same-remote-recovered")
	if OS.get_environment("LUNA_CUSTODY_ALL")=="1":await extended_custody()
	print("PASS original ring/catalog drag & E, invalid cancel, three actual rigid artifacts and same model/RID, empty active no magic, compass field drop/restore ",hz)
	quit()

func extended_custody():
	# Data-driven physical ownership of the entire ordinary artifact bank.
	for id:String in inv.DROPPABLE:
		if id in ["wand","compass","remote"]:continue
		var r:Dictionary=inv.record(id)
		var rid:RID=r.body.get_rid();var model:Node3D=r.model
		await open_ring();click(ui.hud.screen(ui.hud.wheel_center()));await frames(1)
		assert(ui.hud.catalog_open)
		var idx:int=ui.hud.catalog_tools().find(id)
		var tile:Rect2=ui.hud.catalog_tile(idx)
		var start:Vector2=root.size*.5+(tile.get_center()-Hud.DESIGN*.5)*ui.hud.vitals_scale(root.size)
		await drag(start,valid_drop(id,Vector3.ZERO,start));await frames(ceili(hz*.65))
		assert(not inv.carried(id) and r.body.get_rid()==rid and r.model==model and inv._grounded(r),id)
		await pickup(id)
		assert(r.body.get_rid()==rid and g.held_mesh==model,id)
		print("physical custody ",id," same body + model")
	# Object-only zero gravity acts on the actual dropped third-dimensional
	# asset. Restoring gravity really makes it settle, even under 2x time.
	g.gravity_groups={"AFFECTS_LUNA":false,"AFFECTS_CREATURES":false,"AFFECTS_OBJECTS":true}
	g.set_gravity_index(4)
	g.world_clock.set_pace_scale(2.)
	await frames(2)
	await open_ring()
	await drag(wheel_point("remote"),valid_drop("remote"))
	var rr:Dictionary=inv.records["remote"]
	var before:Vector3=rr.body.position
	await frames(ceili(Engine.physics_ticks_per_second*.25))
	assert(not inv.carried("remote") and is_zero_approx(rr.body.gravity_scale) and rr.body.position.distance_to(before)<.025)
	assert(not inv._grounded(rr))
	g.set_gravity_index(0);await frames(ceili(Engine.physics_ticks_per_second*.45))
	assert(inv._grounded(rr) and rr.body.position.y<before.y-.03 and is_equal_approx(rr.body.gravity_scale,4.))
	await pickup("remote")
	g.world_clock.set_pace_scale(1.)
	print("PASS all 17 ordinary custody models + object-only compass + 2x hourglass actual Rigidbody")
