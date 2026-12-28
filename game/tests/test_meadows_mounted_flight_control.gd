extends SceneTree
# Standard historical meadow, without any authored basin or new asset.
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
var hz:=60
func _initialize():call_deferred("_test")
func frames(t:float):
	for i in ceili(t*hz):await physics_frame
	await process_frame
func key(code:Key,down:bool):
	var e:=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=down
	root.push_input(e,true)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT").begins_with("1024") else Vector2i(1280,800)
	var w=Entry.instantiate()
	root.add_child(w)
	await frames(.3)
	var fox:Body=w._fox
	var a:Body=w.actor
	assert(not w.swim_control.has_basins and not a.can_fly())
	assert(fox.set_parameter("ai_enabled",false) and fox.set_parameter("rideable",true) and fox.set_parameter("mass",3.))
	var donor:Body=w.utility_artifacts.reality_stamp.lamp
	assert(donor.record.set_component("ABILITY_SET",{"instances":{"QA_RIDE_FLIGHT":{"ability_id":"FLY","enabled":true,"protected":false}}}))
	var bank=w.utility_artifacts.module_bank
	assert(bank.move_instance(a.entity_id,donor.entity_id,"QA_RIDE_FLIGHT",true))
	assert(bank.move_instance(a.entity_id,fox.entity_id,"QA_RIDE_FLIGHT",false))
	for body:Body in [fox,a]:
		body.position=Vector2(485 if body==fox else 458,443)
		body.motion.reset_on_surface(body.position,0.)
		body.direction=Vector2.ZERO
		body.velocity=Vector2.ZERO
		body._impulse_velocity=Vector2.ZERO
	w.moon.direction=&"east"
	key(KEY_R,true)
	key(KEY_R,false)
	assert(a.is_riding() and a._carrier==fox)
	key(KEY_SPACE,true)
	w.set_test_input(Vector2.RIGHT)
	var low:=fox.motion.elevation
	await frames(.85)
	key(KEY_SPACE,false)
	w.set_test_input(Vector2.ZERO)
	print("MOUNT FLIGHT ",low," -> ",fox.motion.elevation," ",fox.position)
	assert(fox.motion.elevation>low+12. and not fox.motion.grounded and not a.can_fly() and a.position.is_equal_approx(fox.position))
	await frames(1.7)
	assert(fox.motion.grounded and not fox.thrust_requested and is_zero_approx(a.swim_intent) and a.is_riding())
	key(KEY_R,true)
	key(KEY_R,false)
	assert(not a.is_riding())
	print("PASS F6 ordinary mounted flight held and released through the actual input ",hz," ",root.size)
	quit()
