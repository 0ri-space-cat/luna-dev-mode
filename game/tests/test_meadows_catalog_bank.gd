extends SceneTree
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
var m
var t
var stamp
const Rain = preload("res://scripts/meadows/pink_rain.gd")
const Profile = preload("res://scripts/meadows/meadow_profile.gd")
func _initialize(): call_deferred("_test")
func frames(n:int):
	for i in n: await physics_frame
	await process_frame
func key(k: Key):
	var e:=InputEventKey.new()
	e.keycode=k
	e.physical_keycode=k
	e.pressed=true
	root.push_input(e,true)
	e=InputEventKey.new()
	e.keycode=k
	e.physical_keycode=k
	root.push_input(e,true)
func click(p:Vector2):
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.position=p
		e.button_index=MOUSE_BUTTON_LEFT
		e.pressed=down
		root.push_input(e,true)
func move(b,p:Vector2):
	b.position=p
	b.motion.reset_on_surface(p,0)
func drag(p:Vector2,q:Vector2):
	var e:=InputEventMouseButton.new()
	e.position=p
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=true
	root.push_input(e,true)
	for i in range(1,8):
		var motion:=InputEventMouseMotion.new()
		motion.position=p.lerp(q,i/7.0)
		motion.relative=(q-p)/7.0
		motion.button_mask=MOUSE_BUTTON_MASK_LEFT
		root.push_input(motion,true)
		await process_frame
	e=InputEventMouseButton.new()
	e.position=q
	e.button_index=MOUSE_BUTTON_LEFT
	root.push_input(e,true)
	await process_frame
func finish_print():
	var rain: Rain = t.summons.pending.get_child(0)
	rain.set_process(false)
	rain.advance(Rain.LENGTH+1)
	await frames(3)


func _test():
	var compact := "--qa-compact" in OS.get_cmdline_user_args()
	root.size=Vector2i(1024,640) if compact else Vector2i(1280,800)
	m=Entry.instantiate()
	root.add_child(m)
	await frames(10)
	t=m.utility_artifacts
	stamp=t.reality_stamp
	var bank=t.module_bank
	var holder: String = m.actor.entity_id
	var lamp=stamp.lamp
	var glow := "MEADOWS_LAMP_GLOW"
	assert(lamp.has_active_ability("GLOW"))
	move(m.actor,lamp.position+Vector2(70,35))
	m.cam.position_smoothing_enabled=false
	await frames(5)
	assert(m.hud.activate_tool("scanner"))
	var art:Sprite2D=m._visual_for_target(lamp.entity_id)
	_aim_action(art.get_global_transform_with_canvas()*Vector2.ZERO,KEY_E)
	assert(t._scanner_open)
	var panel=t.scanner_panel
	await process_frame
	await drag(panel._entries[0].button.get_global_rect().get_center(),panel._bank_rows.get_child(0).get_global_rect().get_center())
	assert(bank.amount(holder,"GLOW")==1 and not lamp.has_active_ability("GLOW"))
	key(KEY_ESCAPE)
	await frames(2)
	assert(not stamp._lamp_light.enabled)
	# Player encounters the fox in the actual Meadows, no QA review panel.
	move(m.actor,Vector2(610,444))
	move(m._fox,Vector2(686,463))
	m._fox.set_parameter("behavior_mode","IDLE")
	await frames(16)
	assert(m.hud.activate_tool("catalog"))
	key(KEY_ENTER)
	var catalog=t.catalog_panel
	assert(t._catalog_open and catalog._selected.id=="fox")
	catalog._open_card.pressed.emit()
	await process_frame
	assert(catalog._bank.size()==1 and catalog._bank[0].id==glow)
	assert(catalog._abilities.get_child_count()==1)
	catalog._abilities.get_child(0).button_pressed=true
	assert(catalog._tokens==[glow] and bank.amount(holder,"GLOW")==1)
	# Real cancellation doesn't change the bank.
	key(KEY_ESCAPE)
	key(KEY_ESCAPE)
	assert(not t._catalog_open and bank.amount(holder,"GLOW")==1)
	key(KEY_ENTER)
	catalog._open_card.pressed.emit()
	await process_frame
	assert(catalog._tokens.is_empty())
	catalog._abilities.get_child(0).button_pressed=true
	var proof := OS.get_environment("CATALOG_LINK_PROOF")
	if not proof.is_empty():
		for i in 12: await process_frame
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(proof.path_join("01-catalog-bank.png"))==OK)
	var invalid: Array[String] = [glow,glow]
	t._summon_from_catalog("fox","original",invalid)
	assert(not is_instance_valid(t.summons.pending) and t._catalog_open)
	catalog._summon.pressed.emit()
	assert(is_instance_valid(t.summons.pending) and bank.amount(holder,"GLOW")==1)
	await finish_print()
	var born=m.entities.get_entity(t.summons.live_id)
	assert(is_instance_valid(born) and born!=m._fox)
	assert(bank.amount(holder,"GLOW")==0 and born.has_active_ability("GLOW"))
	assert(born.record.get_component("ABILITY_SET").instances.keys()==[glow])
	assert(born.emits_local_light() and is_instance_valid(born._ability_glow) and born._ability_glow.enabled)
	assert(born._ability_glow.range_item_cull_mask==0)
	var rim: Node2D=born.get_meta(&"meadow_ability_rim")
	assert(is_instance_valid(rim) and rim.visible and rim.get_parent()==m._visual_for_target(born.entity_id))
	assert(rim.material.get_shader_parameter("glow_mode"))
	assert(not m._fox.has_active_ability("GLOW"))
	# New entity ID, same rendering law; no special-case for the original fox.
	stamp.present_glow()
	var born_art:Sprite2D=m._visual_for_target(born.entity_id)
	var born_bounds:Rect2=stamp._visible_light_bounds(born_art)
	var born_light:PointLight2D=born.get_meta(&"meadow_world_glow")
	var born_center:Vector2=born_art.to_local(born_light.global_position)
	assert(((born_center-born_bounds.position)/born_bounds.size).distance_to(Vector2(.5,.58))<.001)
	assert(born_light.enabled)
	if not proof.is_empty():
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(proof.path_join("02-born.png"))==OK)
	# Undo/redo must move the same token, not reproduce it.
	assert(m.commands.undo())
	await frames(2)
	assert(bank.amount(holder,"GLOW")==1 and not born.has_active_ability("GLOW"))
	assert(m.commands.redo())
	await frames(2)
	assert(bank.amount(holder,"GLOW")==0 and born.has_active_ability("GLOW"))
	# Move the module back via the scanner and verify it becomes available again.
	move(m.actor,born.position+Vector2(-55,35))
	await frames(3)
	assert(m.hud.activate_tool("scanner"))
	var visual:Sprite2D=m._visual_for_target(born.entity_id)
	_aim_action(visual.get_global_transform_with_canvas()*Vector2.ZERO,KEY_E)
	assert(t._scanner_open)
	await process_frame
	await drag(panel._entries[0].button.get_global_rect().get_center(),panel._bank_rows.get_child(0).get_global_rect().get_center())
	assert(bank.amount(holder,"GLOW")==1 and not born.has_active_ability("GLOW"))
	assert(not born.emits_local_light() and not rim.visible)
	key(KEY_ESCAPE)
	await frames(2)
	# Revalidate the point at the end of printing: a blocked spawn leaves the bank intact.
	assert(m.hud.activate_tool("catalog"))
	key(KEY_ENTER)
	catalog._open_card.pressed.emit()
	await process_frame
	catalog._abilities.get_child(0).button_pressed=true
	catalog._summon.pressed.emit()
	assert(is_instance_valid(t.summons.pending))
	move(m.actor,t.summons.pending.position)
	var previous: String=t.summons.live_id
	await finish_print()
	assert(t.summons.live_id==previous and bank.amount(holder,"GLOW")==1)
	# FLY is an explicit test fixture until a real donor species is authored.
	# Two identical capabilities cannot occupy separate slots or be minted.
	var stock: Dictionary=m.actor.record.get_component("ABILITY_BANK").instances
	stock["QA_FLIGHT_A"]={"ability_id":"FLY","enabled":true,"protected":false}
	stock["QA_FLIGHT_B"]={"ability_id":"FLY","enabled":true,"protected":false}
	stock["QA_PROTECTED"]={"ability_id":"FLY","enabled":true,"protected":true}
	assert(m.actor.record.set_component("ABILITY_BANK",{"instances":stock}))
	var two_flights: Array[String]=["QA_FLIGHT_A","QA_FLIGHT_B"]
	var protected: Array[String]=["QA_PROTECTED"]
	assert(bank.catalog_selection(holder,two_flights).is_empty())
	assert(bank.catalog_selection(holder,protected).is_empty())
	move(m.actor,Vector2(610,444))
	await frames(2)
	key(KEY_ENTER)
	assert(t._catalog_open)
	catalog._open_card.pressed.emit()
	await process_frame
	assert(catalog._bank.size()==4 and catalog._abilities.get_child(3).disabled)
	catalog._abilities.get_child(0).button_pressed=true
	catalog._abilities.get_child(1).button_pressed=true
	catalog._abilities.get_child(2).button_pressed=true
	assert(catalog._tokens.size()==2)
	catalog._summon.pressed.emit()
	assert(is_instance_valid(t.summons.pending))
	await finish_print()
	var combined=m.entities.get_entity(t.summons.live_id)
	assert(is_instance_valid(combined) and combined!=born)
	assert(combined.can_fly() and combined.emits_local_light())
	assert(combined.record.get_component("ABILITY_SET").instances.keys().size()==2)
	assert(bank.amount(holder,"GLOW")==0 and bank.amount(holder,"FLY")==2)
	# Serialize and restore the same printed creature with both modules once.
	var saved_id: String=combined.entity_id
	var snapshot:=Profile.make(m)
	var reloaded=Entry.instantiate()
	root.add_child(reloaded)
	await frames(2)
	assert(Profile.restore(reloaded,snapshot))
	var restored=reloaded.entities.get_entity(saved_id)
	assert(is_instance_valid(restored) and restored.can_fly() and restored.emits_local_light())
	assert(restored.record.get_component("ABILITY_SET").instances.keys().size()==2)
	assert(reloaded.utility_artifacts.module_bank.amount(holder,"GLOW")==0)
	assert(reloaded.utility_artifacts.module_bank.amount(holder,"FLY")==2)
	reloaded.queue_free()
	print("CATALOG LINK OK: real lamp donor, selection/cancel, exact module and effect, undo/redo, scanner recovery, blocked print, duplicate/protected rejection, two properties and profile restoration")
	m.queue_free()
	await process_frame
	quit(0)

func _aim_action(point:Vector2,code:Key)->void:
	var move:=InputEventMouseMotion.new()
	move.position=point
	root.push_input(move,true)
	for down in [true,false]:
		var key:=InputEventKey.new()
		key.keycode=code
		key.physical_keycode=code
		key.pressed=down
		root.push_input(key,true)
