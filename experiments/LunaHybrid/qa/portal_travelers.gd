extends SceneTree
# Current real scene, physical rigid bodies and inter-region pair.
const Meadow=preload("res://meadow.tscn")
const Stage=preload("res://world/hybrid_stage.gd")
const Lake=preload("res://world/lake_stage.gd")
var w:Node
var g:Node
var p:Node
var hz:=30
var proof:=""
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func snap(name:String):
	if proof.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame;await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(proof)
	assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func click(at:Vector3,slot:int):
	var s:Vector2=w.camera.unproject_position(at)
	assert(not g.hud.is_pointer_over_ui(s))
	var m:=InputEventMouseMotion.new();m.position=s;root.push_input(m,true)
	for down in [true,false]:
		var e:=InputEventMouseButton.new();e.position=s;e.button_index=MOUSE_BUTTON_LEFT if slot==0 else MOUSE_BUTTON_RIGHT;e.pressed=down;root.push_input(e,true)
	await frames(2)
	assert(p.pair_mask()&(1<<slot)!=0)
	await frames(ceili(.85*hz));assert(p.portal_ready(slot))
func key(code:Key,down:bool):
	var e:=InputEventKey.new();e.physical_keycode=code;e.keycode=code;e.pressed=down;Input.parse_input_event(e)
func tap(code:Key):
	key(code,true);key(code,false)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,720)
	proof=OS.get_environment("LUNA_PORTAL_PROOF")
	w=Meadow.instantiate();root.add_child(w);current_scene=w
	await frames(hz/2);g=w.gameplay;p=g.portals
	var fox:RigidBody3D
	for b in g.foxes.values():
		b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
		if b.species=="fox":fox=b
	var fox_id:String=fox.entity_id
	var fox_rid:RID=fox.get_rid()
	g.select_tool("portal-gun");await frames(3)
	var blue:=Stage.ground_point(Vector2(640,392))
	var amber:=Stage.ground_point(Vector2(895,455))
	await click(blue,0);await click(amber,1)
	assert(p.pair_mask()==3)
	# A real blocker on the far aperture must prevent emergence;
	# never shove Luna into the creature or silently relocate her.
	fox.capture();await frames(2)
	assert(fox.release_at(amber+Vector3(0.,0.,.50)));await frames(15)
	var denied:int=p.rejected_count
	key(KEY_W,true)
	for j in 7*hz:
		await physics_frame
		if p.rejected_count>denied:break
	key(KEY_W,false)
	assert(p.traversal_count==0 and p.last_rejection=="occupied","occupied exit must reject")
	assert(g.foxes[fox_id]==fox)
	w.reset_player();await frames(10)
	# Real physical release and finite impulse into the floor mouth.
	fox.capture();await frames(2)
	var entry:=blue+Vector3(0.,0.,.68)
	assert(fox.release_at(entry));await frames(2)
	fox.apply_central_impulse(Vector3(0.,0.,-5.0)*fox.mass)
	for j in 7*hz:
		await physics_frame
		if p.traversal_count>0:break
	print("fox approach ",fox.position," velocity ",fox.linear_velocity," count ",p.traversal_count," rejection ",p.last_rejection)
	assert(p.traversal_count==1 and p.last_travel.id==fox.get_instance_id())
	await frames(4)
	print("rigid output ",fox.global_position," vs ",amber," velocity ",fox.linear_velocity)
	assert(fox.get_rid()==fox_rid and g.foxes[fox_id]==fox and fox.global_position.distance_to(amber)<1.05)
	assert(fox.global_position.y>.08,"solver must accept actual lift")
	await snap("01-rigid-portal-travel")
	await frames(hz);assert(p.traversal_count==1)
	# Leave the blue mouth installed. The ordinary E gate switches to
	# the actual separate region; the orange endpoint can now be placed.
	w.player.position=w.lake.gate_point()+Vector3(0.,.08,.14);w.player.velocity=Vector3.ZERO
	await frames(12);assert(w.lake.near_gate())
	tap(KEY_E);await frames(8);assert(w.lake.inside)
	var lake_exit:=Lake.ground_point(Vector2(310,585))
	await click(lake_exit,1)
	assert(p.mouths[0].stage==w.lake.meadow and p.mouths[1].stage==w.lake.cave)
	await snap("02-portal-lake-to-meadow")
	if DisplayServer.get_name()!="headless":
		var image:Image=p.viewports[1].get_texture().get_image()
		assert(image.get_width()>0)
		if not proof.is_empty():image.save_png(proof.path_join("03-view-actual-meadow.png"))
	# Actual walking input through the Lake mouth; no reset / recreation.
	var count:int=w.reset_count
	var id:int=w.player.get_instance_id()
	w.player.position=lake_exit+Vector3(0.,.04,.95);w.player.velocity=Vector3.ZERO
	await frames(8)
	var before:int=p.traversal_count
	key(KEY_W,true)
	for j in 7*hz:
		await physics_frame
		if p.traversal_count>before:break
	key(KEY_W,false)
	assert(p.traversal_count==before+1 and not w.lake.inside and w.stage==w.lake.meadow)
	assert(w.player.get_instance_id()==id and w.reset_count==count and w.player.global_position.distance_to(blue)<.75)
	assert(g.hud.actor.location_id=="MEADOWS")
	await frames(4);await snap("04-cross-region-exit")
	assert(g.foxes[fox_id]==fox)
	# A naturally created Lake duplicate is also a real CharacterBody,
	# and the same identity can autonomously walk through the linked pair.
	w.player.position=Stage.ground_point(Vector2(640,515))+Vector3.UP*.1
	await frames(8)
	var source:=Lake.ground_point(Vector2(600,Lake.shore_y(600.)-70.))
	# Gate-independent fixture positions the original temporarily at real
	# duplication water, then uses the actual Lake cloning pathway.
	var saved:Vector3=w.player.position
	w.player.position=source
	assert(w.lake._copy_luna(w.player,"LUNA",w.physical_size))
	w.player.position=saved
	var clone:CharacterBody3D=w.lake.clones.values()[0]
	var clone_id:int=clone.get_instance_id()
	clone.position=lake_exit+Vector3(0.,.04,.95)
	clone.velocity=Vector3.ZERO;clone.action="ROAM";clone.age=3.;clone.linger=40.;clone.turn_time=10.;clone.roaming_goal=lake_exit
	before=p.traversal_count
	for j in 7*hz:
		await physics_frame
		if p.traversal_count>before:break
	print("clone approach ",clone.position," state ",clone.action," region ",clone.region," count ",p.traversal_count," rejection ",p.last_rejection)
	assert(p.traversal_count==before+1 and clone.get_instance_id()==clone_id and clone.region=="MEADOWS")
	assert(clone.position.distance_to(blue)<.75)
	await frames(4);await snap("05-independent-clone-travel")
	print("PASS real rigid-body identity/momentum, player cross-region and independent clone portal, ",hz)
	quit()
