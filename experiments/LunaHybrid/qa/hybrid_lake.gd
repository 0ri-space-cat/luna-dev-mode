extends SceneTree
const Meadow=preload("res://meadow.tscn")
const Stage=preload("res://world/hybrid_stage.gd")
const Lake=preload("res://world/lake_stage.gd")
var w:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func tap():
	var e:=InputEventKey.new();e.physical_keycode=KEY_E;e.keycode=KEY_E;e.pressed=true;root.push_input(e,true)
	e.pressed=false;root.push_input(e,true)
func shot(name:String):
	var d:=OS.get_environment("LAKE_PROOF")
	if d.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(d);assert(root.get_texture().get_image().save_png(d.path_join(name+".png"))==OK)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
	w=Meadow.instantiate();root.add_child(w);current_scene=w
	await frames(hz/2)
	assert(not w.lake.inside)
	w.player.position=w.lake.gate_point()+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
	await frames(hz/3)
	assert(w.lake.near_gate())
	tap();await frames(hz/3)
	assert(w.lake.inside and w.player.position.x>20. and w.player.is_on_floor())
	assert(w.stage.collision_bodies.size()==2)
	await shot("01-lake-entry")
	var xp:=610.
	w.player.position=Lake.ground_point(Vector2(xp,Lake.shore_y(xp)-7.))+Vector3.UP*.06
	await frames(hz)
	assert(w.lake.clones.is_empty() and w.stage.in_water(w.player.position))
	w.player.position=Lake.ground_point(Vector2(xp,Lake.shore_y(xp)-35.))+Vector3.UP*.06
	await frames(hz)
	assert(w.lake.clones.size()==1)
	var b:Node3D=w.lake.clones["LUNA_LAKE_COPY"]
	assert(b.get_rid()!=w.player.get_rid() and b.girl!=w.girl and b.body_size==w.physical_size)
	assert(b.position.distance_to(w.player.position)>.5)
	await shot("02-luna-copy")
	await frames(hz*2)
	assert(w.lake.clones.size()==1)
	assert(b.position.is_finite())
	await frames(hz*3)
	assert(w.lake.clones.size()>=2)
	await shot("03-independent-copies")
	# Actual baseline fauna duplicate in the same cave without copying inventory.
	# Isolate this source from the other eligible clones; test the shared
	# two-second cooldown without depending on autonomous race order.
	for i in w.lake.clones.size():
		var other:Node3D=w.lake.clones.values()[i]
		other.position=Lake.ground_point(Vector2(350.+i*95.,655.))+Vector3.UP*.08
		other.velocity=Vector3.ZERO;other.ai_enabled=false;other.action="ROAM"
	var fox:RigidBody3D=w.gameplay.foxes["MEADOWS_FOX"]
	fox.record.set_parameter("behavior_mode","IDLE");fox.record.set_parameter("ai_enabled",false)
	# Travel is done through the ordinary capture/release contract, not
	# setting an active RigidBody transform from a render-frame callback.
	fox.capture()
	await frames(3)
	var release_at:=Lake.ground_point(Vector2(900,Lake.shore_y(900)-42.))
	assert(fox.release_at(release_at))
	w.player.position=Lake.ground_point(Vector2(610,620))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
	await frames(hz*3)
	assert(w.lake.fauna_count>=1 and w.gameplay.foxes.values().filter(func(body):return body.species=="fox").size()>=2,str([fox.position,w.stage.copy_water(fox.position),w.lake.global_cooldown,w.lake.fauna_count]))
	await shot("04-fauna-copy")
	w.player.position=w.lake.gate_point()+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
	await frames(hz/3);tap();await frames(hz/3)
	assert(not w.lake.inside and w.player.position.x<20.)
	assert(w.lake.clones.size()>=2)
	print("PASS physical Lake gate, shallow contact no duplication, deep contact, independent identity/model/collision, cadence, return ",hz)
	quit()
