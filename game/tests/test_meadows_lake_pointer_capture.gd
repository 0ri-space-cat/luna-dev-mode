extends SceneTree
# Real F6, genuine second wand obtained through the lake, physical mouse
# and keyboard holds. A missing pointer release may never escalate rights.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Geometry=preload("res://scripts/meadows/meadow_lake_geometry.gd")
const Pair=preload("res://scripts/skeleton/wand_pair_2d.gd")
var host:Node
var w:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func key(k:Key,down:bool):
	var e:=InputEventKey.new()
	e.keycode=k;e.physical_keycode=k;e.pressed=down
	root.push_input(e,true)
func tap(k:Key):
	key(k,true);key(k,false)
func aim(p:Vector2,held:=false):
	var e:=InputEventMouseMotion.new()
	e.position=p;e.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0
	root.push_input(e,true)
func mouse(p:Vector2,down:bool):
	var e:=InputEventMouseButton.new()
	e.position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down
	root.push_input(e,true)
func point(body:Node,p:Vector2):
	body.position=p;body.location_id=w._entity_location(p)
	body.motion.reset_on_surface(p,0.)
	body.velocity=Vector2.ZERO;body.direction=Vector2.ZERO;body._impulse_velocity=Vector2.ZERO
	body._sync_projection()
func screen(p:Vector2)->Vector2:
	return host.game_rect().position+w.get_viewport().get_canvas_transform()*p
func local_screen(p:Vector2)->Vector2:return p-host.game_rect().position
func proof(label:String):
	var dir:=OS.get_environment("LUNA_LAKE_POINTER_PROOF")
	if dir.is_empty() or DisplayServer.get_name()=="headless":return
	DirAccess.make_dir_recursive_absolute(dir)
	await process_frame
	await RenderingServer.frame_post_draw
	assert(root.get_texture().get_image().save_png(dir.path_join(label+".png"))==OK)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,800) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1280" else Vector2i(1024,640)
	host=Session.instantiate()
	host.profile_path="user://lake_pointer_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	await frames(12);w=host.world
	var lake:Node=w.duplication_lake
	point(w.actor,Geometry.MEADOW_GATE-Vector2(45,0))
	tap(KEY_E)
	await frames(8)
	assert(lake.inside() and w.actor.location_id==Geometry.ID)
	w.cam.position_smoothing_enabled=false
	var contact:=Geometry.deep_contact(Geometry.ART.position.x+645)
	point(w.actor,contact+Vector2(0,68))
	await frames(4)
	assert(w.access.set_wand_mode("PLAYFUL") and w.hud.activate_tool("wand"))
	var slot:Vector2=host.game_rect().position+w.hud.tool_center()
	mouse(slot,true);aim(screen(contact),true)
	for i in 45:await process_frame
	mouse(screen(contact),false)
	await frames(4)
	assert(w.wand_pair.duplicate!=null and w.wand_pair.original!=w.wand_pair.duplicate)
	var fx:Node=lake.wand_contact_fx
	var p:=screen(w.wand_pair.duplicate.ground_position-Vector2(0,5))
	assert(lake.other_at(local_screen(p))==Pair.DUPLICATE,str([p,lake.other_at(local_screen(p))]))
	assert(lake.modes[Pair.DUPLICATE]=="PLAYFUL")
	aim(p);mouse(p,true)
	await frames(ceili(.65*hz))
	assert(w._mouse_hack_hold and lake.other_hold>0. and fx.charging and fx.visible)
	aim(p+Vector2(3,0),true)
	await frames(3)
	assert(lake.other_hold>0. and fx.charging,"Genuine held motion must continue")
	await proof("01-held")
	# No release event is delivered, then a motion arrives with no LMB.
	aim(p,false)
	await frames(3)
	print("LAKE MISSING RELEASE owner=",w._mouse_hack_hold," charge=",lake.other_hold," fx=",fx.charging)
	assert(not w._mouse_hack_hold and lake.other_hold<0. and not fx.charging and not fx.visible,"Lost release grants an unintended escalation")
	await proof("02-canceled")
	await frames(ceili(3.35*hz))
	assert(lake.modes[Pair.DUPLICATE]=="PLAYFUL" and w.access.wand_mode=="PLAYFUL" and not fx.visible)
	# Keyboard H owns its own hold; pointer movement without a button is
	# correct while physically holding that key and must not cancel it.
	aim(p);key(KEY_H,true)
	await frames(ceili(.55*hz))
	aim(p+Vector2(2,0),false)
	await frames(3)
	assert(not w._mouse_hack_hold and lake.other_hold>0. and fx.charging)
	key(KEY_H,false)
	await frames(2)
	assert(lake.other_hold<0. and not fx.charging and lake.modes[Pair.DUPLICATE]=="PLAYFUL")
	# If the player deliberately switches between the two input methods,
	# the newly pressed control owns the new hold, not the old release.
	aim(p);mouse(p,true)
	await frames(ceili(.25*hz))
	key(KEY_H,true)
	await frames(ceili(.25*hz))
	mouse(p,false);aim(p,false)
	await frames(3)
	assert(not w._mouse_hack_hold and lake.other_hold>0. and fx.charging,"H acquired the hold, so releasing LMB must not cancel it")
	key(KEY_H,false)
	assert(lake.other_hold<0. and not fx.charging)
	aim(p);key(KEY_H,true)
	await frames(ceili(.25*hz))
	mouse(p,true)
	await frames(ceili(.25*hz))
	key(KEY_H,false);aim(p,true)
	await frames(3)
	assert(w._mouse_hack_hold and lake.other_hold>0. and fx.charging,"LMB acquired the hold, so releasing H must not cancel it")
	mouse(p,false)
	assert(lake.other_hold<0. and not fx.charging and lake.modes[Pair.DUPLICATE]=="PLAYFUL")
	# Normal re-acquisition and a full intentional hold change only target.
	aim(p);mouse(p,true)
	await frames(ceili(3.25*hz))
	assert(lake.modes[Pair.DUPLICATE]=="DEVELOPER" and w.access.wand_mode=="PLAYFUL" and not fx.charging and fx.burst_remaining>0.)
	await proof("03-success")
	mouse(p,false)
	assert(not w._mouse_hack_hold and fx.visible)
	await frames(ceili(.8*hz))
	assert(not fx.visible)
	point(w.actor,w.wand_pair.duplicate.ground_position+Vector2(20,0))
	tap(KEY_E)
	await frames(4)
	assert(w.wand_pair.retained==Pair.DUPLICATE and w.access.wand_mode=="DEVELOPER")
	var first:=screen(w.wand_pair.original.ground_position-Vector2(0,5))
	aim(first);mouse(first,true);mouse(first,false)
	assert(w._target==Pair.ORIGINAL and w.editor.visible)
	for i in 30:await process_frame # Let the existing editor entrance settle.
	await proof("04-reverse-editor")
	assert(w.commit_target(Pair.ORIGINAL,{"ACCESS_LEVEL":"ORDINARY","SPELL_POWER_0":13}))
	assert(lake.modes[Pair.ORIGINAL]=="ORDINARY" and lake.modes[Pair.DUPLICATE]=="DEVELOPER")
	print("PASS real lake capture: missing release, no escalation, keyboard/mouse handover, deliberate hold & reverse editor ",hz," ",root.size)
	quit()
