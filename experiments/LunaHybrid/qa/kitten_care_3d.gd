extends "res://qa/tamagotchi_runtime_3d.gd"
const Kitten=preload("res://cat/kitten_3d.gd")
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,720)
	proof=OS.get_environment("LUNA_KITTEN_PROOF")
	w=Meadow.instantiate()
	w.kitten_family=true
	root.add_child(w)
	current_scene=w
	g=w.gameplay
	ui=g.hud
	tama=g.tama_runtime
	shell=tama.shell
	var baby:RigidBody3D
	for b in g.foxes.values():
		b.record.set_parameter("behavior_mode","IDLE")
		if b.species=="cat" and b.cat_coat==2:baby=b
	await frames(hz/2)
	assert(is_instance_valid(baby) and not Kitten.attached_to_luna(baby))
	var rid:=baby.get_rid()
	await capture(baby)
	await select_handheld()
	await open_handheld()
	assert(tama.preview_source_id==baby.entity_id and tama.preview_mesh_count>0)
	await shot("01-black-kitten")
	await care("play")
	assert(Kitten.attached_to_luna(baby))
	tap(KEY_ESCAPE)
	await frames(2)
	await release(baby)
	assert(baby.get_rid()==rid and baby.cat_coat==2 and g.module_bank.protected_by_nine_lives(baby))
	assert(baby.apply_changes({"behavior_mode":"WANDER"}))
	await frames(hz/2)
	var distance:float=w.player.global_position.distance_to(baby.global_position)
	assert(distance<1.6,str(distance))
	var fox:RigidBody3D=g.foxes.MEADOWS_FOX
	fox.record.set_parameter("luna_relation","HOSTILE")
	var at:=Vector3.INF
	for i in 16:
		var direction:=Vector3.RIGHT.rotated(Vector3.UP,i*TAU/16.)
		var p:Vector3=g.floor_point(baby.global_position+direction*.95)
		if p.is_finite() and fox.can_place(p,1.) and baby.pursuit._safe(-direction):
			at=p
			break
	assert(at.is_finite() and fox.can_place(at,1.))
	fox.relocate_local(at+Vector3.UP*.04)
	var before:float=fox.global_position.distance_to(baby.global_position)
	await frames(hz/2)
	assert(fox.global_position.distance_to(baby.global_position)>before+.12)
	baby.record.set_parameter("luna_relation","AFRAID")
	assert(not Kitten.attached_to_luna(baby))
	print("PASS kitten captive care, trust, escape from nearby hostile body and explicit fear takes precedence ",hz)
	quit()
