extends SceneTree
const Scene=preload("res://meadow.tscn")
const Stage=preload("res://world/hybrid_stage.gd")
const Lake=preload("res://world/lake_stage.gd")
var w:Node;var g:Node;var door:Node;var proof:="";var hz:=30
func _initialize():call_deferred("run")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func key(k:Key,down:bool):
	var e:=InputEventKey.new();e.physical_keycode=k;e.keycode=k;e.pressed=down;root.push_input(e,true)
func tap(k:Key):key(k,true);key(k,false)
func move(p:Vector2):
	var e:=InputEventMouseMotion.new();e.position=p;root.push_input(e,true)
func shot(name:String):
	if proof.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame;await RenderingServer.frame_post_draw;DirAccess.make_dir_recursive_absolute(proof)
	assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func walk_to(p:Vector3):
	# QA relocates only to prepare ordinary player input at actual physical
	# support. The door's own travel must do the real region transition.
	w.player.position=p+Vector3.UP*.10;w.player.velocity=Vector3.ZERO;await frames(ceili(hz*.35))
func aim_door(row:Dictionary)->Vector2:
	for y in [.65,.8,.50,.92]:
		var p:Vector2=w.camera.unproject_position(row.point+Vector3.UP*y)
		if not door.pointed(p).is_empty():return p
	assert(false,"Door has no real pick collider")
	return Vector2.INF
func run():
	hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_DOOR_PROOF")
	w=Scene.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
	g=w.gameplay;door=g.door_runtime
	# Isolate this route from wandering bodies; explicitly introduce a real
	# destination obstacle during the return to test safe abort separately.
	var blocker:RigidBody3D=g.foxes["MEADOWS_FOX"]
	for b:RigidBody3D in g.foxes.values():
		b.record.set_parameter("ai_enabled",false);b.capture()
	await frames(3)
	assert(not door.known.has("DUPLICATION_LAKE") and door._address_ok("DUPLICATION_LAKE") and not door._address_ok("META_WHITE_VOID") and not door._address_ok("duplication_lake"))
	# Discover real address by the ordinary E gate, not a fake profile list.
	await walk_to(w.lake.gate_point());tap(KEY_E);await frames(hz/3);assert(w.lake.inside and door.known.has("DUPLICATION_LAKE"))
	await walk_to(w.lake.gate_point());tap(KEY_E);await frames(hz/3);assert(not w.lake.inside)
	await walk_to(Stage.ground_point(Vector2(745,490)))
	g.select_tool("luna-door");await frames(2)
	var record:Dictionary=g.inventory.record("luna-door");var identity:RID=record.body.get_rid();var model:Node3D=record.model
	assert(g.inventory.carried("luna-door") and model==g.held_mesh)
	var p:=Vector3.INF
	for rz in [-.9,-1.2,-1.4]:
		for x in [0.,.6,-.6,1.,-1.]:
			var q:Vector3=door._floor(w.stage,w.player.position+Vector3(x,0.,rz))
			if q.is_finite() and door._threshold(w.stage,q) and door._spaced("MEADOWS",q) and g.inventory._clear_line(q+Vector3.UP*.15):
				var h:Dictionary=g.cursor_ray(w.camera.unproject_position(q),1|4)
				if not h.is_empty() and h.normal.y>.85 and (h.position as Vector3).distance_to(q)<.06:p=q;break
		if p.is_finite():break
	assert(p.is_finite(),str(w.player.position))
	var screen:Vector2=w.camera.unproject_position(p)
	# A blocked doorway cannot mutate ownership/identity or silently place elsewhere.
	var wall:=StaticBody3D.new();wall.collision_layer=1;w.add_child(wall)
	var wall_col:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(.4,.55,.4);wall_col.shape=box;wall.add_child(wall_col);wall.global_position=p+Vector3.UP*.30
	await frames(2);move(screen);tap(KEY_E);await frames(2)
	assert(g.inventory.carried("luna-door") and door.root_row.is_empty() and record.body.get_rid()==identity)
	wall.free();await frames(1);move(screen);tap(KEY_E);await frames(2)
	assert(not g.inventory.carried("luna-door") and not door.root_row.is_empty(),str([p,screen,g.mouse_pos,door.root_row]))
	assert(record.body.get_rid()==identity and record.model==model and record.body.freeze and model.basis.y.normalized().is_equal_approx(Vector3.UP))
	await shot("01-placed-closed")
	await walk_to(door.root_row.point+Vector3.BACK*.68)
	g.select_tool("wand");await frames(2)
	var point:=aim_door(door.root_row);move(point);w.girl.rotation.y=atan2(door.root_row.body.global_position.x-w.player.global_position.x,door.root_row.body.global_position.z-w.player.global_position.z);tap(KEY_E);await frames(ceili(hz*2.7))
	assert(g.hud.editor.visible and g.hud.editor.id==door.ROOT and g.hud.editor.controls.has("TARGET_LOCATION"))
	assert(not door.commit(door.ROOT,{"TARGET_LOCATION":"META_WHITE_VOID"}));assert(door.root_row.target=="")
	assert(door.commit(door.ROOT,{"TARGET_LOCATION":"DUPLICATION_LAKE"}));assert(not g.hud.editor.visible)
	# A too-large body is rejected before any route mutation, without shrinking.
	assert(w.set_body_size(1.55));await frames(hz);assert(not door._fits_luna());assert(not door.use(door.root_row) and not door.busy() and door.ends.is_empty())
	assert(w.set_body_size(1.));await frames(hz);assert(door._fits_luna())
	await shot("02-address-set")
	var before:Vector3=w.player.position;move(point);tap(KEY_F);await frames(3)
	assert(door.busy() and not w.lake.inside and w.player.position.distance_to(before)<.4)
	await frames(ceili(hz*.3));await shot("03-open-enter")
	await frames(ceili(hz*1.6));assert(not door.busy() and w.lake.inside and door.ends.size()==1)
	var dest:Dictionary=door.ends[0];assert(dest.location=="DUPLICATION_LAKE" and dest.target=="MEADOWS" and w.player.position.distance_to(dest.point+Vector3.BACK*door.DEPTH)<.22)
	assert(record.body.get_rid()==identity and not g.inventory.carried("luna-door") and not door.root_row.body==dest.body)
	await shot("04-real-lake-return")
	# Temporary StaticBody3D doors have the same direct editor contract.
	move(aim_door(dest));w.girl.rotation.y=atan2(dest.body.global_position.x-w.player.global_position.x,dest.body.global_position.z-w.player.global_position.z)
	tap(KEY_E);await frames(ceili(hz*2.7))
	assert(g.hud.editor.visible and g.hud.editor.id==dest.id)
	g.hud.close_hack();await frames(3)
	# The corridor is clear when F starts, but a real moving body occupies
	# the destination before cross. Abort must preserve both actual ends.
	move(aim_door(dest));tap(KEY_F);await frames(3);assert(door.busy())
	var front:Vector3=door.root_row.point+Vector3.BACK*door.DEPTH
	assert(blocker.release_at(front));blocker.relocate_local(front)
	await frames(ceili(hz*1.1))
	assert(not door.busy() and w.lake.inside and door.proof_log.back()=="abort" and door.ends.size()==1)
	blocker.capture();await frames(3)
	move(aim_door(dest));tap(KEY_F);await frames(ceili(hz*2.0))
	assert(not door.busy() and not w.lake.inside and w.player.position.distance_to(door.root_row.point+Vector3.BACK*door.DEPTH)<.22)
	await shot("05-back-in-meadow")
	# X clears only temporary ends, then retrieves the same actual root.
	tap(KEY_X);await frames(2);assert(door.ends.is_empty() and not g.inventory.carried("luna-door"))
	tap(KEY_X);await frames(2);assert(g.inventory.carried("luna-door") and door.root_row.is_empty() and record.body.get_rid()==identity and record.model==model and g.held_mesh==model)
	print("PASS real known address discovery, E deployment, physical RID/model, E strict editor (both root/temporary), F enter/exit + safe obstruction rollback real Lake & Meadows, X collapse/retrieve ",hz)
	quit()
