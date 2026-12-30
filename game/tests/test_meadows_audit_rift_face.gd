extends SceneTree
# Standard playtest, actual visible face instead of an invisible foot-only
# target. No hidden transfer. Original item and slot survive dipping.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Rift=preload("res://scripts/meadows/meadow_rift.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
var w:Node
var host:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(t:float):
	for i in ceili(t*hz):await physics_frame
	await process_frame
func place(p:Vector2):
	assert(Travel._place(w,w.actor,p,0.,w.actor.location_id))
	w.actor.velocity=Vector2.ZERO
	w.actor._impulse_velocity=Vector2.ZERO
	w.actor._sync_projection()
func mouse(p:Vector2,down:bool,canceled:=false):
	var e:=InputEventMouseButton.new()
	e.position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;e.canceled=canceled
	w.get_viewport().push_input(e,true)
func aim(p:Vector2):
	var e:=InputEventMouseMotion.new()
	e.position=p;e.button_mask=MOUSE_BUTTON_MASK_LEFT
	w.get_viewport().push_input(e,true)
func screen(p:Vector2)->Vector2:return w.get_viewport().get_canvas_transform()*p
func capture(label:String):
	var d:=OS.get_environment("LUNA_RIFT_FACE_PROOF")
	if d.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(d)
	assert(root.get_texture().get_image().save_png(d.path_join(label+".png"))==OK)
func drag_to_face(origin:Vector2, target:Vector2):
	assert(w.hud.hit(target).is_empty(),str([target,w.hud.hit(target)]))
	mouse(origin,true)
	assert(not w._drag_id.is_empty(),str([origin,w.hud.hit(origin)]))
	aim(target)
	await frames(.5)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT").begins_with("1024") else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://rift_face_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	await frames(.3)
	w=host.world
	var id:="MEADOW_PLAYTEST_RIFT"
	assert(w.rift.geometry.has(id))
	w.cam.position_smoothing_enabled=false
	place(Vector2(455,492))
	await frames(.15)
	w.cam.force_update_scroll()
	assert(w.hud.activate_tool("remote"))
	var face:=Vector2(530,382)
	var target:=screen(face)
	await drag_to_face(w.hud.tool_center(),target)
	assert(not w.rift.contaminated("remote",true),"wrong depth")
	# Move the drawing back onto its initiating slot to retain it.
	aim(w.hud.tool_center());await frames(.3);mouse(w.hud.tool_center(),false)
	assert(w.tool_is_carried("remote") and not w.rift.contaminated("remote",true))
	place(Vector2(455,440));await frames(.15);w.cam.force_update_scroll()
	target=screen(face)
	await capture("01-tear-on-meadow")
	await drag_to_face(w.hud.tool_center(),target)
	assert(w.rift._held_rift()==id and w.rift.contaminated("remote",true),str([w.rift._held_rift(),w.hud.drag_screen,w.hud.drag_world_blend,target]))
	w.rift.states[Rift.tool_key("remote")].delay=5.
	await capture("02-real-held-tool-in-face")
	mouse(target,false)
	assert(w.tool_is_carried("remote") and w._drag_id.is_empty())
	var slot:int=w.backpack.items.find("")
	assert(slot>=0)
	var donut:Node=w.create_meadow_consumable("FACE_DONUT","DONUT",w.actor.position,0.,slot)
	assert(is_instance_valid(donut))
	w.hud.bag_open=true
	await frames(.2)
	await drag_to_face(w.hud.slot_visual_rect(slot).get_center(),target)
	assert(w.rift._held_rift()==id and w.rift.contaminated(donut.entity_id),str([w.rift._held_rift(),w.hud.drag_screen,w.hud.drag_world_blend]))
	w.rift.states[Rift.body_key(donut.entity_id)].delay=5.
	await capture("03-pocket-item-in-face")
	mouse(target,false)
	assert(w.backpack.items[slot]==donut.entity_id and donut.stowed and w._drag_id.is_empty())
	w.hud.bag_open=false
	await capture("04-retained-corrupted-item")
	assert(w.actor.location_id=="ET_MEADOWS_ART_TEST")
	var data:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w)))
	assert(w.restore_meadow_profile(data))
	assert(w.rift.contaminated("remote",true) and w.rift.contaminated("FACE_DONUT"))
	assert(w.actor.location_id=="ET_MEADOWS_ART_TEST")
	print("PASS F6 RIFT FACE: visible face, wrong depth rejected, real tool and item retained, profile ",hz," ",root.size)
	host.queue_free();await process_frame
	quit()
