extends "res://qa/world_restore_modules_3d.gd"
const LIVES:="NINE_LIVES"

func badge(side:int)->Control:
	for entry:Dictionary in panel._entries:
		if entry.side==side and entry.id==LIVES:return entry.button
	return null

func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,720)
	proof=OS.get_environment("LUNA_SCANNER_PROOF")
	w=Meadow.instantiate()
	w.meadow_cat_enabled=true
	root.add_child(w)
	current_scene=w
	g=w.gameplay
	bank=g.module_bank
	panel=g.scanner.panel
	var cat:RigidBody3D
	var fox:RigidBody3D
	for b:RigidBody3D in g.foxes.values():
		b.record.set_parameter("behavior_mode","IDLE")
		if b.species=="cat":cat=b
		if b.species=="fox":fox=b
	await frames(hz)
	await select_scanner()
	await frames(hz)
	assert(is_instance_valid(cat) and bank.protected_by_nine_lives(cat))
	var id:String=bank.cat_tokens()[0]
	var native:=_native(cat)
	assert(not bank.seed_authored_cat(cat))
	assert(bank.stock().is_empty() and bank._count(id)==1 and bank._count(TOKEN)==1)
	cat.damage(6)
	await frames(4)
	assert(cat.hp==94)
	var authored:=await _checkpoint()
	await open_body(cat)
	assert(is_instance_valid(badge(0)))
	click(badge(0).get_global_rect().get_center())
	await process_frame
	await shot("01-cat")
	await drag(badge(0),panel._bank_rows.get_child(0).get_global_rect().get_center())
	assert(bank.stock().has(id) and not bank.protected_by_nine_lives(cat) and not bank.can_reserve_stamp(id))
	assert(cat.get_parameter("luna_relation")=="AFRAID" and cat.nine_lives.flee>0.)
	await shot("02-bank")
	await close_panel()
	var before:=cat.global_position
	await frames(hz/2)
	assert(cat.global_position.distance_to(w.player.global_position)>before.distance_to(w.player.global_position))
	await open_body(fox)
	await drag(badge(1),panel._target_rows.get_child(0).get_global_rect().get_center())
	assert(bank.protected_by_nine_lives(fox) and bank.stock().is_empty() and not bank.accepts(fox,LIVES))
	await shot("03-fox")
	await close_panel()
	await frames(hz*2)
	await _quiet()
	assert(g.world_history.restore_checkpoint(authored),g.world_history.last_restore_rejection)
	await frames(4)
	assert(bank.protected_by_nine_lives(cat) and not bank.protected_by_nine_lives(fox) and _native(cat)==native)
	var origin:=cat.global_position
	await shot("04-before")
	cat.damage(999)
	assert(cat.hp==1 and cat.get_parameter("alive") and not bank.can_extract(cat,id))
	assert(cat.global_position.distance_to(origin)>.5 and not w.stage.in_water(cat.global_position))
	await frames(2)
	await shot("05-puff")
	await frames(hz)
	assert(cat.hp>1 and cat.hp<65)
	assert(g.world_clock.set_pace_scale(0.))
	await frames(3)
	var frozen_hp:int=cat.hp
	await frames(hz/2)
	assert(cat.hp==frozen_hp)
	var started:float=g.world_clock.world_seconds
	assert(g.world_clock.set_pace_scale(4.))
	# Accelerated simulation raises physics Hz. Sample simulation time
	# instead of assuming the previous number of ticks per second.
	for i in hz*6:
		await physics_frame
		if g.world_clock.world_seconds-started>=3.2:break
	assert(g.world_clock.world_seconds-started>=3.2)
	assert(g.world_clock.set_pace_scale(1.))
	await frames(4)
	assert(cat.hp==100 and not cat.nine_lives.busy() and bank.can_extract(cat,id),str([cat.hp,cat.nine_lives.remaining,cat.time_pace]))
	for i in 10:
		cat.damage(150)
		await frames(ceili(hz*.35))
		assert(cat.hp>0 and cat.get_parameter("alive") and _native(cat)==native)
	fox.damage(999)
	assert(fox.hp==0 and not fox.get_parameter("alive"))
	print("PASS Nine Lives ",hz," Hz, Scanner and flee, native rewind, safe escape, STOP and 4x recovery, ten more lethal hits, ordinary death")
	quit()
