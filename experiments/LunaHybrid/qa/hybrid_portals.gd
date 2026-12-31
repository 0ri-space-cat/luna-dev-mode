extends SceneTree
# Test through F5 scene and real input. Native viewport captures show actual
# pair, size control, paired view, flight and opposite region.
const Meadow=preload("res://meadow.tscn")
const Stage=preload("res://world/hybrid_stage.gd")
const Lake=preload("res://world/lake_stage.gd")
var w:Node
var g:Node
var p:Node
var ui:Node
var proof:=""
var hz:=30
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func snap(name:String):
	if proof.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame;await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(proof)
	assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func move(to:Vector2):
	var e:=InputEventMouseMotion.new();e.position=to;root.push_input(e,true)
func click(to:Vector2,button:=MOUSE_BUTTON_LEFT):
	move(to)
	for down in [true,false]:
		var e:=InputEventMouseButton.new();e.position=to;e.button_index=button;e.pressed=down;root.push_input(e,true)
func key(code:Key,down:bool):
	var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=down;Input.parse_input_event(e)
func tap(code:Key):
	key(code,true);key(code,false)
func world_screen(at:Vector3)->Vector2:return w.camera.unproject_position(at)
func mouth_at(at:Vector3,slot:int):
	var s:=world_screen(at)
	assert(not ui.is_pointer_over_ui(s),"test target falls on HUD")
	var m:Dictionary=p.candidate(s)
	print("shot ",slot," at ",s," candidate ",m.get("valid",false)," normal ",m.get("normal"))
	assert(not m.is_empty() and m.valid,"not a real dry fitted surface")
	click(s,MOUSE_BUTTON_LEFT if slot==0 else MOUSE_BUTTON_RIGHT)
	await frames(2)
	assert(p.pair_mask()&(1<<slot)!=0)
	await frames(ceili(.85*hz));assert(p.portal_ready(slot))
func clear():
	tap(KEY_X);await frames(2);assert(p.pair_mask()==0)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1280,720)
	proof=OS.get_environment("LUNA_PORTAL_PROOF")
	w=Meadow.instantiate();root.add_child(w);current_scene=w
	await frames(hz/2);g=w.gameplay;p=g.portals;ui=g.hud
	for b in g.foxes.values():
		b.record.set_parameter("ai_enabled",false);b.record.set_parameter("behavior_mode","IDLE")
	g.select_tool("portal-gun");await frames(2)
	assert(ui.hud.portal_size_visible())
	# Original live +/- control, not a decorative slider.
	var r:Rect2=ui.hud.portal_size_rect()
	click(r.position+Vector2(r.size.x*.87,r.size.y*.5));await frames(2)
	assert(p.aim_scale>1.)
	click(r.position+Vector2(r.size.x*.13,r.size.y*.5));await frames(2)
	assert(absf(p.aim_scale-1.)<.001)
	var a:=Stage.ground_point(Vector2(638,455))
	var b:=Stage.ground_point(Vector2(860,410))
	await mouth_at(a,0)
	# Trackpad alternative orange shot (Q) uses same physical candidate.
	move(world_screen(b));tap(KEY_Q);await frames(ceili(.85*hz));assert(p.pair_ready())
	assert(p.mouths[0].center.distance_to(a)<.03 and p.mouths[1].center.distance_to(b)<.03)
	await snap("01-live-pair")
	if DisplayServer.get_name()!="headless":
		for i in 2:
			var img:Image=p.viewports[i].get_texture().get_image()
			assert(not img.is_empty())
			var pixels:Dictionary={}
			for y in range(0,img.get_height(),15):
				for x in range(0,img.get_width(),15):pixels[img.get_pixel(x,y).to_html()]=true
			assert(pixels.size()>30,"portal must show live spatial scene, not flat color")
			if not proof.is_empty():img.save_png(proof.path_join("portal-live-view-%d.png"%i))
	# Floor collision overhang rejected; prior blue stays installed.
	var old:Vector3=p.mouths[0].center
	var edge:=world_screen(Stage.ground_point(Vector2(252,199)))
	var bad:Dictionary=p.candidate(edge)
	print("overhang ",bad.get("valid",false))
	assert(bad.is_empty() or not bad.valid)
	click(edge);await frames(2);assert(p.mouths[0].center==old)
	# A second physical ellipse cannot overlap the first one. The
	# existing installed blue must survive the rejected replacement.
	click(world_screen(b+Vector3(.15,0.,0.)));await frames(2)
	assert(p.mouths[0].center==old and p.last_rejection=="surface")
	move(world_screen(a));key(KEY_W,true)
	for j in 5*hz:
		await physics_frame
		if p.traversal_count>0:break
	key(KEY_W,false)
	print("player after approach ",w.player.position," input ",w.last_input," travels ",p.traversal_count," rejects ",p.last_rejection)
	assert(p.traversal_count==1 and p.last_travel.id==w.player.get_instance_id(),"walking entrance")
	assert(w.player.global_position.distance_to(b)<.75 and w.player.velocity.y>1.8,"real exit lift")
	await frames(4);assert(w.player.position.y>.13)
	await snap("02-exit-vault")
	# Only an immediate unwanted re-entry is forbidden. A genuine
	# downward return is intended and separately verified in portal_player_transit.
	await frames(roundi(.15*hz));assert(p.traversal_count==1 and not p.player_transit.active(),"no premature re-entry during ascent")
	await clear()
	# Size: a small mouth may sit on the floor, but enlarged Luna does
	# not fit and cannot traverse either endpoint.
	w.reset_player();assert(w.set_body_size(1.55));await frames(hz)
	p.aim_scale=.36
	await mouth_at(a,0)
	p.aim_scale=1.
	await mouth_at(b,1)
	var before:int=p.rejected_count
	var traversals:int=p.traversal_count
	key(KEY_W,true);await frames(2*hz);key(KEY_W,false)
	assert(p.traversal_count==traversals and p.rejected_count>before and p.last_rejection=="size","oversized traveller rejection")
	await snap("03-size-rejected")
	await clear()
	# Find a small *visible dry cliff* candidate. Wall placement is
	# validated against exact collision, not a screenshot rectangle.
	w.reset_player();assert(w.set_body_size(.55));await frames(hz)
	# Approach the rear cliff and use the game's existing closer framing.
	# In the starting wide view the upper cliff is under the vitals.
	w.player.position=Stage.ground_point(Vector2(438,248))+Vector3.UP*.1
	tap(KEY_2);await frames(2*hz)
	p.aim_scale=.55
	var wall_screen:=world_screen(Stage.ground_point(Vector2(436.5,188.5))+Vector3.UP*.65)
	assert(not ui.is_pointer_over_ui(wall_screen))
	var wall:Dictionary=p.candidate(wall_screen)
	print("visible wall ",wall)
	assert(not wall.is_empty() and wall.valid and wall.normal.y<.2,"dry authored cliff fit")
	click(wall_screen);await frames(ceili(.85*hz));assert(p.portal_ready(0) and p.pair_mask()==1)
	p.aim_scale=.85
	var wall_exit:=Stage.ground_point(Vector2(650,300))
	await mouth_at(wall_exit,1)
	await snap("04-wall-floor")
	# Enter from standing wall approach with the real capsule and
	# keyboard, using the physical inward normal.
	var n:Vector3=wall.normal
	w.player.position=wall.center+n*.23
	w.player.position.y=.045
	w.player.velocity=Vector3.ZERO
	await frames(6)
	var move_key:Key=KEY_W if n.z>.5 else KEY_S if n.z<-.5 else KEY_A if n.x>.0 else KEY_D
	traversals=p.traversal_count
	key(move_key,true);tap(KEY_SPACE)
	for j in 4*hz:
		await physics_frame
		if p.traversal_count>traversals:break
	key(move_key,false)
	print("wall player ",w.player.position," rejection ",p.last_rejection," traversal ",p.traversal_count)
	assert(p.traversal_count>traversals,"wall entrance")
	await snap("05-wall-exit")
	await clear()
	print("PASS physical 3D portal input, fit, linked live views, momentum, size, wall-floor ",hz)
	quit()
