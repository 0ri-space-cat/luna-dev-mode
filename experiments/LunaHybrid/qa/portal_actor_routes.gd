extends SceneTree
# Real F5 scene, current portal placement, one solver RID through every route.
const Meadow=preload("res://meadow.tscn")
const Stage=preload("res://world/hybrid_stage.gd")
const Lake=preload("res://world/lake_stage.gd")
var w:Node
var g:Node
var p:Node
var hz:=30
var proof:=""
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func snap(name:String):
	if proof.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame;await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(proof)
	root.get_texture().get_image().save_png(proof.path_join(name+".png"))
func place(at:Vector3,slot:int,size:float=1.):
	p.aim_scale=size
	assert(p.fire(w.camera.unproject_position(at),slot),"real fitted portal")
	await frames(ceili(hz*.9))
	assert(p.portal_ready(slot))
func gate():
	w.player.position=w.lake.gate_point()+Vector3(0.,.08,.14);w.player.velocity=Vector3.ZERO
	await frames(12);assert(w.lake.near_gate())
	assert(w.lake.travel())
	await frames(5)
func kick(body:RigidBody3D,at:Vector3):
	body.capture();await frames(2)
	# Move away from both actual aperture neighborhoods before reuse;
	# a portal latch survives carrying a body across linked mouths.
	if p.locks.has(body.get_instance_id()):
		assert(body.release_at(at+Vector3(2.,0.,.68)))
		await frames(5);assert(not p.locks.has(body.get_instance_id()))
		body.capture();await frames(2)
	assert(body.release_at(at+Vector3(0.,0.,.68)))
	await frames(2)
	body.apply_central_impulse(Vector3(0.,0.,-5.)*body.mass)
func await_route(body:RigidBody3D):
	for i in hz*2:
		await physics_frame
		if p.other_routes.has(body.get_instance_id()):break
	assert(p.other_routes.has(body.get_instance_id()),"cross-screen route begins")
	assert(body.portal_pending() and not body.stored and body.freeze and not body.visible and body.collision_layer==0)
	assert(not g._near(body))
	body.capture();assert(not body.stored)
	assert(not body.apply_changes({"size":1.2}))
func await_completion(body:RigidBody3D):
	for i in hz*7:
		await physics_frame
		if not body.portal_pending():break
	assert(not body.portal_pending() and body.visible and not body.stored and body.collision_layer==4 and not body.freeze)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
	proof=OS.get_environment("LUNA_PORTAL_PROOF")
	w=Meadow.instantiate();root.add_child(w);current_scene=w
	await frames(hz/2);g=w.gameplay;p=g.portals
	var fox:RigidBody3D
	var blocker:RigidBody3D
	for b in g.foxes.values():
		b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
		if b.species=="fox":fox=b
		if b.species=="turtle":blocker=b
		b.capture()
	await frames(3)
	var id:int=fox.get_instance_id();var rid:RID=fox.get_rid()
	g.select_tool("portal-gun");await frames(3)
	var blue:=Stage.ground_point(Vector2(640,392))
	var near:=Stage.ground_point(Vector2(895,455))
	await place(blue,0,1.);await place(near,1,1.25)
	# Ratio test through actual same-screen collision and solver. No wait
	# for a fauna route here: this is the original local non-player canon.
	await kick(fox,blue)
	for j in 3*hz:
		await physics_frame
		if p.traversal_count>0:break
	assert(p.traversal_count==1 and p.other_routes.is_empty())
	await frames(4)
	assert(fox.get_instance_id()==id and fox.get_rid()==rid and fox.position.distance_to(near)<1.1)
	assert(is_equal_approx(fox.size_current,1.25) and is_equal_approx(float(fox.get_parameter("size")),1.25))
	assert(is_equal_approx((fox.collider.shape as CapsuleShape3D).radius,.245*1.25))
	await snap("01-local-ratio-rigid")
	fox.capture();await frames(2)
	await gate();assert(w.lake.inside)
	var amber:=Lake.ground_point(Vector2(310,585))
	await place(amber,1,1.25)
	# Cross-screen exact timing and normalized inverse scale preserve
	# identity, and tiny/large geometry is not substituted.
	await kick(fox,amber);await await_route(fox)
	var trip:Dictionary=p.other_routes[id]
	var duration:float=trip.duration
	assert(duration>=1.5 and duration<=5.)
	var before:int=p.traversal_count
	await frames(floori(duration*hz*.45))
	assert(p.traversal_count==before and p.other_routes.has(id) and not fox.visible)
	await snap("02-cross-screen-dwell")
	await await_completion(fox)
	assert(p.traversal_count==before+1 and fox.position.x<20. and fox.get_rid()==rid)
	assert(is_equal_approx(fox.size_current,1.0))
	# Test exact output blocker installed AFTER valid ingress.
	await kick(fox,amber);await await_route(fox)
	trip=p.other_routes[id]
	var reserved:Vector3=trip.result.position
	assert(blocker.release_at(reserved));await frames(3)
	before=p.traversal_count
	await await_completion(fox)
	assert(p.traversal_count==before and p.last_rejection=="occupied" and fox.position.x>20.)
	assert(fox.get_instance_id()==id and fox.get_rid()==rid and is_equal_approx(fox.size_current,1.0))
	await snap("03-occupied-return")
	blocker.capture();await frames(2)
	# Restore this same real body on explicit portal clear while hidden.
	await kick(fox,amber);await await_route(fox)
	p.clear_pair();await await_completion(fox)
	assert(p.traversal_count==before and fox.position.x>20. and not fox.stored and fox.get_rid()==rid)
	await snap("04-clear-return")
	print("PASS actor local immediate+ratio, cross-screen delay ",duration,", occupied/clear safely return, one RID ",hz)
	quit()
