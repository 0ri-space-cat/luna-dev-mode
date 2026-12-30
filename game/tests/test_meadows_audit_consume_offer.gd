extends SceneTree
# Native pointer ownership, actual identity and doses in the real F6 scene.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
var w:Node
var host:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func key(k:Key):
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.physical_keycode=k;e.keycode=k;e.pressed=down
		w.get_viewport().push_input(e,true)
func button(p:Vector2,down:bool):
	var e:=InputEventMouseButton.new()
	e.position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down
	w.get_viewport().push_input(e,true)
func click(p:Vector2):button(p,true);button(p,false)
func aim(p:Vector2):
	var e:=InputEventMouseMotion.new();e.position=p
	w.get_viewport().push_input(e,true)
func place(body:Node,p:Vector2):
	body.position=p
	body.motion.reset_on_surface(p,0.)
	body.direction=Vector2.ZERO
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body._sync_projection()
func capture(label:String):
	var d:=OS.get_environment("LUNA_DOSE_PROOF")
	if d.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(d)
	root.get_texture().get_image().save_png(d.path_join(label+".png"))
func pointed(body:Node)->Vector2:
	var art:Sprite2D=body.get_meta(&"loose_art")
	return (art.get_global_transform_with_canvas()*art.get_rect()).get_center()
func offer()->Vector2:
	return (w._consume_offer.rect as Rect2).get_center()
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://consume_offer_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	await frames(9);w=host.world
	var a:Node=w.actor
	var start:=Vector2(590,444)
	place(a,start);place(w._fox,start+Vector2(190,0))
	w.cam.position_smoothing_enabled=false
	await frames(4)
	assert(a.record.set_parameter("health",20))
	var vial:Node=w.create_meadow_consumable("DOSE_FLOOR","ALC-R12",start+Vector2(75,0),0.)
	assert(is_instance_valid(vial) and vial.set_parameter("portions",2))
	await frames(3)
	aim(pointed(vial));await frames(2)
	assert(w._consume_offer.get("id","")=="DOSE_FLOOR" and w._consume_offer.label=="Выпить")
	await capture("01-ground-drink")
	var p:=offer()
	aim(p);await frames(1)
	button(p,true);assert(vial.get_parameter("portions")==2)
	button(p+Vector2(120,0),false);assert(vial.get_parameter("portions")==2)
	aim(pointed(vial));await frames(2)
	p=offer();click(p)
	assert(vial.get_parameter("portions")==1 and a.get_parameter("health")>20)
	aim(pointed(vial));await frames(2)
	click(offer());await frames(2)
	assert(not is_instance_valid(w.entities.get_entity("DOSE_FLOOR")) and not w._inventory_bodies.has("DOSE_FLOOR"))
	# Food is a different actual body and uses its own label and portion count.
	var food:Node=w.create_meadow_consumable("DOSE_FOOD","DONUT",start+Vector2(-74,0),0.)
	assert(is_instance_valid(food))
	await frames(3);aim(pointed(food));await frames(2)
	assert(w._consume_offer.get("id","")=="DOSE_FOOD" and w._consume_offer.label=="Съесть")
	await capture("02-ground-eat")
	# Walking out of reach immediately revokes the offer.
	place(a,start+Vector2(260,0));await frames(3)
	assert(w._consume_offer.is_empty() and is_instance_valid(food))
	place(a,start);await frames(3)
	key(KEY_I)
	click(w.hud.slot_visual_rect(0).get_center());await frames(2)
	assert(w._consume_offer.get("id","")=="HEALTH_POTION" and w._consume_offer.label=="Выпить")
	await capture("03-pocket-drink")
	click(offer());await frames(2)
	assert(w.backpack.items[0].is_empty() and w.hud.slot_selected==-1 and not w._inventory_bodies.has("HEALTH_POTION"))
	click(w.hud.slot_visual_rect(1).get_center());await frames(2)
	assert(w._consume_offer.get("id","")=="DONUT" and w._consume_offer.label=="Съесть")
	await capture("04-pocket-food")
	var donut:Node=w._inventory_bodies.get("DONUT")
	var count:int=donut.get_parameter("portions")
	click(offer());await frames(2)
	if count>1:assert(donut.get_parameter("portions")==count-1)
	else:assert(not w._inventory_bodies.has("DONUT"))
	key(KEY_ESCAPE);await frames(2);assert(w._consume_offer.is_empty())
	print("PASS real ground and pocket dose buttons, release, actual portions and healing ",hz," ",root.size)
	quit()
