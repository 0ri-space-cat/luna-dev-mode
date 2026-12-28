extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Third="QA_SPATIAL_TEMPLATE"
const Basin:=Rect2(5190,420,260,180)
var w:Node
func _initialize():call_deferred("_test")
func frames(t:float):
	for i in ceili(t*60):await physics_frame
	await process_frame
func underwater(body:Body,point:Vector2,h:float,grounded:=false):
	# Set a legal initial case at depth without inventing a safe underwater
	# anchor. The actual engine resolves subsequent collisions and flow.
	body.position=point
	body.motion.elevation=h
	body.motion.grounded=grounded
	body.motion.vertical_speed=0.
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body.direction=Vector2.ZERO
	body._sync_projection()
func _test():
	Engine.physics_ticks_per_second=60
	root.size=Vector2i(1280,800)
	var host:=Session.instantiate()
	host.location_catalog_path="res://tests/fixtures/meadow_basin_catalog.json"
	host.profile_path="user://water_contacts_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	var a:Body=w.entities.get_entity("LEVEL_SWIM_FOX")
	var b:Body=w.entities.get_entity("LEVEL_SWIM_TURTLE")
	a.set_parameter("ai_enabled",false)
	b.set_parameter("ai_enabled",false)
	assert(a.set_parameter("gravity_scale",0.) and b.set_parameter("gravity_scale",0.))
	assert(Travel.move_to_address(w,w.actor,Third,"entry"))
	underwater(a,Vector2(5290,515),-40.)
	underwater(b,Vector2(5318,515),-40.)
	var separation:=a.foot_radius()+b.foot_radius()
	var prior:=b.position
	assert(a.apply_impulse(Vector2(160,0)*a._total_mass()))
	await frames(.5)
	print("WATER CONTACT ",a.position," ",b.position," delta ",b.position-prior," gap ",a.position.distance_to(b.position))
	assert(b.position.x>prior.x+4. and a.position.distance_to(b.position)>=separation-1.6)
	assert(a.motion.elevation==-40. and b.motion.elevation==-40.)
	assert(not a.motion.grounded and not b.motion.grounded)
	# Different real depths: water creatures may pass above one another.
	underwater(a,Vector2(5300,520),-60.)
	underwater(b,Vector2(5300,520),-20.)
	await frames(.2)
	assert(a.position.distance_to(b.position)<1.5 and absf(a.motion.elevation-b.motion.elevation)>35.)
	# A body next to the rim cannot be pushed through the solid bank.
	underwater(a,Vector2(5203,500),-40.)
	underwater(b,Vector2(5220,500),-40.)
	assert(b.apply_impulse(Vector2(-190,0)*b._total_mass()))
	await frames(.45)
	assert(Basin.has_point(a.position) and Basin.has_point(b.position) and a.position.x>=Basin.position.x+a.foot_radius()-.5)
	assert(a.fits_motion_walls_at(a.position,a.motion.elevation) and b.fits_motion_walls_at(b.position,b.motion.elevation))
	print("PASS F6 WATER CONTACTS: real push, separate depths, native bank")
	host.queue_free()
	await process_frame
	quit()
