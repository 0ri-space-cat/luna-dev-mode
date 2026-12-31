extends SceneTree
# Ratio is a physical property, including the clipped emergent model,
# capsule, slider source of truth, and precise inverse through the pair.
const Meadow=preload("res://meadow.tscn")
const Stage=preload("res://world/hybrid_stage.gd")
var w:Node
var p:Node
var hz:=30
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func place(at:Vector3,slot:int,size:float):
	p.aim_scale=size
	assert(p.fire(w.camera.unproject_position(at),slot))
	await frames(ceili(hz*.9));assert(p.portal_ready(slot))
func pass_pair(a:Vector3,b:Vector3,ratio:float,target:float):
	w.player.position=a+Vector3(0.,.04,1.05);w.player.velocity=Vector3.ZERO
	await frames(5)
	var before:int=p.traversal_count;var id:int=w.player.get_instance_id()
	var seen_split:=false
	Input.action_press("walk_forward")
	for i in 3*hz:
		await physics_frame
		if p.player_transit.active():break
	Input.action_release("walk_forward")
	assert(p.player_transit.active())
	assert(is_equal_approx(float(p.player_transit.route.result.ratio),ratio))
	while p.player_transit.active():
		await physics_frame
		if p.player_transit.active() and p.player_transit.ghosts[1].visible:
			seen_split=true
			var entry:Node3D=p.player_transit.ghosts[0]
			var exit:Node3D=p.player_transit.ghosts[1]
			assert(is_equal_approx(exit.global_basis.x.length()/entry.global_basis.x.length(),ratio))
	assert(seen_split)
	assert(p.traversal_count==before+1 and w.player.get_instance_id()==id)
	assert(is_equal_approx(w.physical_size,target))
	assert(is_equal_approx(w.size_goal,target))
	assert(is_equal_approx((w.collider.shape as CapsuleShape3D).radius,.14*target))
	assert(w.player.global_position.distance_to(b)<.75)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
	w=Meadow.instantiate();root.add_child(w);current_scene=w
	await frames(hz/2)
	w.gameplay.select_tool("portal-gun");p=w.gameplay.portals
	for creature in w.gameplay.foxes.values():creature.capture()
	var a:=Stage.ground_point(Vector2(640,455))
	var b:=Stage.ground_point(Vector2(766,455))
	await place(a,0,1.);await place(b,1,1.25)
	await pass_pair(a,b,1.25,1.25)
	await frames(hz)
	# Reset only the latch via the genuine pair clear, not body size.
	p.clear_pair()
	w.player.position=b+Vector3(0.,.04,1.05);w.player.velocity=Vector3.ZERO
	await frames(8)
	await place(a,0,1.);await place(b,1,1.25)
	await pass_pair(b,a,.8,1.)
	print("PASS precise player emergence and inverse ratios, same body ",hz)
	quit()
