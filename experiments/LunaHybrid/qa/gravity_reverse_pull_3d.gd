extends SceneTree
const Scene=preload("res://meadow.tscn")
const Stage=preload("res://world/hybrid_stage.gd")
var w:Node
var g:Node
var fox:RigidBody3D
var hz:=60
func _initialize():call_deferred("test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func tap(k:Key):
	for down in [true,false]:
		var e:=InputEventKey.new();e.physical_keycode=k;e.keycode=k;e.pressed=down;root.push_input(e,true)
func motion(p:Vector2,held:=false):
	var e:=InputEventMouseMotion.new();e.position=p;e.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0;root.push_input(e,true)
func button(p:Vector2,down:bool):
	var e:=InputEventMouseButton.new();e.position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;root.push_input(e,true)
func click(p:Vector2):motion(p);button(p,true);button(p,false)
func wheel(id:String)->Vector2:
	var hud:Node=g.hud.hud;var slot:int=hud.favorites.find(id);assert(slot>=0)
	var hub:Vector2=hud.wheel_center();return hud.screen(hub)+(hud.wheel_slot(hub,slot)-hub)*hud.vitals_scale(root.size)
func point_fox()->Vector2:
	var base:Vector2=w.camera.unproject_position(fox.global_position+Vector3.UP*.35*fox.size_current)
	for x:int in range(-18,20,3):
		for y:int in range(-20,22,3):
			var p:=base+Vector2(x,y)
			if g.target_fox(p)==fox and not g.hud.is_pointer_over_ui(p):return p
	return Vector2.INF
func point_gun()->Vector2:
	var r:Dictionary=g.inventory.records["gravity-gun"]
	for delta in [Vector3.ZERO,Vector3.UP*.06,Vector3.UP*.12,Vector3.DOWN*.03]:
		var p:Vector2=w.camera.unproject_position(r.body.global_position+delta)
		if g.inventory.pointed_tool(p)=="gravity-gun":return p
	return Vector2.INF
func safe_drop()->Vector2:
	for radius:float in [.85,1.05,1.25,1.40]:
		for i in 16:
			var p:Vector3=w.player.global_position+Vector3(cos(i*TAU/16.),0.,sin(i*TAU/16.))*radius;p.y=w.stage.height_at(Vector2(p.x,p.z),-4.)
			var screen:Vector2=w.camera.unproject_position(p)
			if g.inventory._surface("gravity-gun",screen).is_finite():return screen
	return Vector2.INF
func save():
	var e:Control=g.hud.editor;click(e.global_position+Vector2(226,e.size.y-41));await frames(2)
func test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
	w=Scene.instantiate();root.add_child(w);current_scene=w;await frames(hz/2);g=w.gameplay
	w.player.position=Stage.ground_point(Vector2(640.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
	fox=g.foxes["MEADOWS_FOX"];var i:=0
	for b:RigidBody3D in g.foxes.values():
		b.record.set_parameter("ai_enabled",false);b.capture();await frames(2)
		var p:Vector3=w.player.position+Vector3(cos(i*TAU/3.),0,sin(i*TAU/3.))*1.65;p.y=w.stage.height_at(Vector2(p.x,p.z),-4.);assert(b.release_at(p));i+=1
	assert(fox.apply_changes({"mass":6.}));await frames(hz)
	assert(g.reverse_pull_threshold==3. and fox.grounded and w.player.is_on_floor())
	tap(KEY_5);await frames(4);assert(g.active_tool=="gravity-gun")
	var old_player:Vector3=w.player.global_position;var old_fox:Vector3=fox.global_position;var rid:RID=fox.get_rid();var p:=point_fox();assert(p.is_finite())
	motion(p);button(p,true);assert(g.pull_held and g.pull_reverse and not fox.held,str([old_player,old_fox,g._reverse_anchor(fox)]))
	await frames(ceili(.35*hz));assert(w.player.global_position.distance_to(old_player)>.22 and fox.global_position.distance_to(old_fox)<.10 and w.player.global_position.distance_to(fox.global_position)<old_player.distance_to(old_fox)-.18,str([old_player,w.player.global_position,old_fox,fox.global_position]))
	button(g.hud.hud.tool_center(),false);await frames(3);assert(not g.pull_held and not g.pull_reverse and fox.get_rid()==rid)
	await frames(hz/2)
	# ESC owns input and cannot leave a force latched in a paused scene.
	w.player.position=old_player;w.player.velocity=Vector3.ZERO;await frames(hz/2)
	p=point_fox();motion(p);button(p,true);assert(g.pull_held);tap(KEY_ESCAPE);await frames(2);assert(paused and not g.pull_held)
	button(p,false);g.hud.resume_game();await frames(3);assert(not paused and not g.pull_held)
	# A real obstructing wall and unsupported airborne target do not anchor Luna.
	w.player.position=old_player;w.player.velocity=Vector3.ZERO;await frames(hz/2)
	var wall:=StaticBody3D.new();wall.collision_layer=8;wall.collision_mask=0;w.add_child(wall)
	var box:=BoxShape3D.new();box.size=Vector3(.18,1.4,.8);var col:=CollisionShape3D.new();col.shape=box;wall.add_child(col)
	wall.global_position=(w.player.global_position+fox.global_position)*.5+Vector3.UP*.45;await frames(2)
	var velocity:Vector3=w.player.velocity;g.start_pull(fox);assert(not g.pull_held and w.player.velocity==velocity)
	wall.queue_free();await frames(3)
	fox.sim_impulse(Vector3.UP*fox.mass*3.);await frames(3);assert(not fox.grounded)
	g.start_pull(fox);assert(not g.pull_held)
	await frames(hz*2);assert(fox.grounded)
	# Physical artifact ground editor, no new HUD button or unauthorized direct edit.
	var at:=safe_drop();assert(at.is_finite());tap(KEY_TAB);await frames(2);var begin:=wheel("gravity-gun")
	motion(begin);button(begin,true);motion(at,true);await frames(1);assert(g.inventory.dragging_id=="gravity-gun")
	button(at,false);await frames(hz);assert(not g.inventory.carried("gravity-gun"))
	tap(KEY_3);await frames(3);var gp:=point_gun();assert(gp.is_finite())
	var token:String=g.wands.hack_wand_token();g.wands.modes[token]="PLAYFUL";click(gp);await frames(2);assert(not g.hud.editor.visible and g.reverse_pull_threshold==3.)
	g.wands.modes[token]="DEVELOPER";w.girl.rotation.y=atan2(g.inventory.records["gravity-gun"].body.global_position.x-w.player.global_position.x,g.inventory.records["gravity-gun"].body.global_position.z-w.player.global_position.z);tap(KEY_E);await frames(ceili(hz*2.7));assert(g.hud.editor.visible and g.hud.editor.id=="GRAVITY_GUN",str([gp,g._gravity_gun_edit_allowed()]))
	g.hud.editor.pending["REVERSE_PULL_THRESHOLD"]=11.;await save();assert(g.hud.editor.visible and g.reverse_pull_threshold==3.)
	var slider:HSlider=g.hud.editor.controls["REVERSE_PULL_THRESHOLD"];slider.value=10.;await save();assert(not g.hud.editor.visible and g.reverse_pull_threshold==10.)
	motion(gp);tap(KEY_E);await frames(4);assert(g.active_tool=="gravity-gun" and g.inventory.carried("gravity-gun"))
	# At the higher threshold the very same heavy fox moves, not Luna.
	w.player.position=old_player;w.player.velocity=Vector3.ZERO;await frames(hz/2)
	p=point_fox();assert(p.is_finite());old_player=w.player.global_position;old_fox=fox.global_position
	motion(p);button(p,true);assert(g.pull_held and not g.pull_reverse and fox.held)
	await frames(ceili(.35*hz));assert(w.player.global_position.distance_to(old_player)<.08 and fox.global_position.distance_to(old_fox)>.06 and fox.linear_velocity.length()>.08,str([old_player,w.player.global_position,old_fox,fox.global_position]))
	button(p,false);await frames(2);assert(not g.pull_held and not fox.held)
	assert(not g.set_reverse_pull_threshold(-1.) and not g.set_reverse_pull_threshold(11.) and not g.set_reverse_pull_threshold("3"))
	# The real history uses the persistent field, not a local UI copy.
	await frames(hz*2);var history:Node=g.world_history;var choice:Dictionary=history.checkpoint(1.)
	assert(choice.state.core_restore_ready and choice.state.core.reverse_pull_threshold==10.)
	assert(g.set_reverse_pull_threshold(2.) and history.restore_checkpoint(choice),history.last_restore_rejection)
	assert(g.reverse_pull_threshold==10. and fox.get_rid()==rid)
	print("PASS real grounded reverse pull, tool-specific editor and developer custody, validated threshold, same fox ordinary pull, release and history ",hz);quit()
