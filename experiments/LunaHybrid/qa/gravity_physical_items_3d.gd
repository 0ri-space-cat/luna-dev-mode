extends "res://qa/physical_hook_drag_3d.gd"
func point_body(body:RigidBody3D)->Vector2:
	var base:Vector2=w.camera.unproject_position(body.global_position)
	for x in range(-12,13,2):
		for y in range(-12,13,2):
			var p:=base+Vector2(x,y)
			if g._point_pull(p)==body:return p
	return Vector2.INF
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_GRAVITY_ITEM_PROOF")
	if OS.get_environment("LUNA_HOOK_SHELL")=="1":
		host=Session.instantiate();host.preferences_path="user://gravity_items_%d.cfg"%hz
		DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;await frames(hz/2)
		assert(host.set_display_mode("WINDOWED"));w=host.world;await frames(3)
	else:
		w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
	g=w.gameplay;inv=g.inventory;ui=g.hud
	for b in g.foxes.values():b.capture()
	w.player.position=Stage.ground_point(Vector2(640.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
	# Real ring drag and physical recovery of a previously equipped remote.
	tap(KEY_4);await frames(3)
	var r:Dictionary=inv.records["remote"];var body:RigidBody3D=r.body;var rid:RID=body.get_rid();var model:Node3D=r.model
	await open_ring();await drag(wheel_point("remote"),valid_drop("remote"));await frames(hz)
	assert(not inv.carried("remote") and body.get_contact_count()>0)
	await shot("01-remote-ground")
	tap(KEY_5);await frames(2)
	var screen:=point_body(body);assert(screen.is_finite())
	var start:Vector3=body.global_position;var p0:Vector3=w.player.global_position
	motion(screen);button(screen,true);assert(g.pull_held and g.pull_target==body and not g.pull_reverse)
	await frames(ceili(hz*.65))
	assert(body.global_position.distance_to(start)>.12 and body.global_position.y>start.y+.12 and w.player.global_position.distance_to(p0)<.1,str([body.global_position,start,p0,w.player.global_position]))
	assert(not inv.carried("remote") and body.get_rid()==rid and model.get_parent()==body)
	var shift_cursor:Vector2=w.camera.unproject_position(p0+Vector3(0.,0.,.78))
	motion(shift_cursor,true);await frames(ceili(hz*.65))
	assert(g.pull_held and absf(body.global_position.z-p0.z)>.24)
	await shot("02-held-by-gravity")
	var released_at:Vector3=body.global_position
	button(shift_cursor,false)
	var lowest:=INF
	for i in hz:
		await physics_frame
		var b:Basis=body.global_basis;var half:Vector3=r.collider.shape.size*.5
		var extent:=absf(b.x.y)*half.x+absf(b.y.y)*half.y+absf(b.z.y)*half.z
		var ground:float=w.stage.height_at(Vector2(body.global_position.x,body.global_position.z),-4.)
		lowest=minf(lowest,body.global_position.y-extent-ground)
		if i%maxi(1,hz/10)==0:await shot("fall-%03d"%i)
	await process_frame
	# A rescue teleport to the original drop point counts as FAILURE,
	# even if the body happens to be grounded by the time E is pressed.
	assert(lowest>-.09 and Vector2(body.global_position.x-released_at.x,body.global_position.z-released_at.z).length()<.45,str([lowest,body.global_position,released_at]))
	print("Native gravity release lowest support gap=",lowest," same RID=",body.get_rid()==rid)
	await shot("03-settled-where-released")
	assert(not g.pull_held and inv._grounded(r) and body.get_rid()==rid)
	# Same item can be picked up through original E.
	await pickup("remote");assert(body.get_rid()==rid and g.held_mesh==model)
	await shot("04-E-same-remote-in-hand")
	# Real physical pocket object, test Q latch and release plus preservation
	# of finite portions; fixture only creates a legal grounded item.
	var p:Node=g.pockets
	var floor:=Vector3.INF
	for angle in range(16):
		var candidate:Vector3=w.player.global_position+Vector3(cos(angle*TAU/16.),0.,sin(angle*TAU/16.))*1.15
		candidate.y=w.stage.height_at(Vector2(candidate.x,candidate.z),-4.)
		if w.stage.is_walkable(candidate) and not w.stage.in_water(candidate):
			floor=candidate;break
	assert(floor.is_finite() and p.create_consumable("QA_GROUND_DONUT","food",[], -1,floor,3))
	await frames(hz)
	var pr:Dictionary=p.records["QA_GROUND_DONUT"];body=pr.body;rid=body.get_rid();start=body.global_position
	tap(KEY_5);await frames(2)
	screen=point_body(body);assert(screen.is_finite())
	motion(screen);button(screen,true);button(screen,false);await frames(2)
	assert(not g.pull_held and body.linear_velocity.length()>.08 and p.portions("QA_GROUND_DONUT")==3)
	await frames(hz)
	# The item survives the quick tap and remains the same registered body.
	screen=point_body(body);assert(screen.is_finite());motion(screen);tap(KEY_Q)
	assert(g.pull_held and g._pull_latched and g.pull_target==body)
	await frames(ceili(hz*.65));assert(body.global_position.y>start.y+.1 and p.portions("QA_GROUND_DONUT")==3 and pr.slot==-1)
	tap(KEY_Q);await frames(hz);assert(not g.pull_held and body.get_rid()==rid)
	# Lower threshold; same grounded body now anchors Luna, not the item.
	assert(g.set_reverse_pull_threshold(0.))
	for i in hz*4:
		if g._reverse_anchor(body):break
		await physics_frame
	assert(g._reverse_anchor(body),str([body.global_position,body.linear_velocity,body.get_contact_count()]))
	screen=point_body(body);assert(screen.is_finite())
	var origin:Vector3=w.player.global_position;start=body.global_position
	motion(screen);tap(KEY_Q)
	assert(g.pull_held and g.pull_reverse and g._pull_latched,str([body.global_position,origin,g._reverse_anchor(body),g._pull_gap(body)]))
	await frames(ceili(hz*.22))
	assert(w.player.global_position.distance_to(origin)>.1 and body.global_position.distance_to(start)<.10)
	tap(KEY_ESCAPE);await frames(2);assert(paused and not g.pull_held)
	g.hud.resume_game();await frames(3);assert(not paused)
	# No unseen pull through a real wall, no item duplication.
	w.player.position=origin;w.player.velocity=Vector3.ZERO;await frames(hz/2)
	var wall:=StaticBody3D.new();wall.collision_layer=8;w.add_child(wall)
	var shape:=BoxShape3D.new();shape.size=Vector3(.4,1.4,.4);var c:=CollisionShape3D.new();c.shape=shape;wall.add_child(c);wall.global_position=(body.global_position+w.player.global_position)*.5+Vector3.UP*.5;await frames(2)
	g.start_pull(body);assert(not g.pull_held)
	wall.free();assert(p.portions("QA_GROUND_DONUT")==3 and body.get_rid()==rid)
	print("PASS real physical remote and donut, same RID and model, cursor follow, Q latched and release, mass reverse anchor, pause and wall guards ",hz," shell=",is_instance_valid(host));quit()
