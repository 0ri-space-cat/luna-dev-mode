extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
const MODULE := {"ability_id":"FLY","enabled":true,"protected":false}

func _initialize() -> void:
	call_deferred("_test")

func _test() -> void:
	var m = Entry.instantiate()
	root.add_child(m)
	await physics_frame
	var bank = m.utility_artifacts.module_bank
	var holder = m.actor.entity_id
	var fox = m._fox
	var donor = m.spawn_entity({"id":"QA_RAY","category":"prop","label":"Скат","material":"FABRIC"},Vector2(734,440),0.)
	donor.record.set_component("ABILITY_SET",{"instances":{"RAY_FLIGHT":MODULE}})
	assert(donor.can_fly())
	assert(bank.move_instance(holder,donor.entity_id,"RAY_FLIGHT",true))
	assert(not donor.can_fly() and bank.amount(holder,"FLY")==1)
	assert(not bank.move_instance(holder,donor.entity_id,"RAY_FLIGHT",true))
	fox.record.set_component("ABILITY_SET",{"ids":["GLOW","REGENERATION","SWIM","CLIMB"]})
	var held: Dictionary = m.actor.record.get_components().duplicate(true)
	var full: Dictionary = fox.record.get_components().duplicate(true)
	assert(not bank.move_instance(holder,fox.entity_id,"RAY_FLIGHT",false))
	assert(held == m.actor.record.get_components() and full == fox.record.get_components())
	assert(not fox.can_fly())
	# Both storage formats count toward the same four slots.
	assert(bank.extract(holder,fox.entity_id,"CLIMB"))
	assert(bank.move_instance(holder,fox.entity_id,"RAY_FLIGHT",false))
	assert(fox.can_fly() and bank.amount(holder,"FLY") == 0)
	assert(not bank.inject(holder,fox.entity_id,"CLIMB"))
	assert(bank.amount(holder,"CLIMB") == 1)
	assert(not bank.move_instance(holder,fox.entity_id,"RAY_FLIGHT",false))
	assert(m.commands.undo())
	assert(not fox.can_fly() and bank.amount(holder,"FLY") == 1)
	assert(m.commands.redo())
	assert(fox.can_fly() and bank.amount(holder,"FLY") == 0)
	assert(bank.move_instance(holder,fox.entity_id,"RAY_FLIGHT",true))
	assert(bank.inject(holder,fox.entity_id,"CLIMB"))
	assert(not fox.can_fly() and bank.amount(holder,"FLY") == 1)
	print("MEADOWS MODULES OK: four shared slots, no fifth debit, undo/redo and replay")
	quit()
