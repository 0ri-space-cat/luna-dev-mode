extends SceneTree
const Scene=preload("res://meadow.tscn")
const Stage=preload("res://world/hybrid_stage.gd")
const Restore=preload("res://mechanics/world_restore_3d.gd")
class FaultCore extends Restore:
	var fail_once:=true
	func _matches(plan:Dictionary)->bool:
		if fail_once:fail_once=false;return false
		return super._matches(plan)
var w:Node
var g:Node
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
	var hub:Vector2=hud.wheel_center()
	return hud.screen(hub)+(hud.wheel_slot(hub,slot)-hub)*hud.vitals_scale(root.size)
func select_catalog(id:String):
	tap(KEY_TAB);await frames(2);var hud:Node=g.hud.hud;assert(hud.wheel_open)
	click(hud.screen(hud.wheel_center()));await frames(2);assert(hud.catalog_open)
	var index:int=hud.catalog_tools().find(id);assert(index>=0)
	var view:Vector2=root.get_visible_rect().size
	click(view*.5+(hud.catalog_tile(index).get_center()-hud.DESIGN*.5)*hud.vitals_scale(view));await frames(5)
	assert(g.active_tool==id and g.inventory.carried(id) and g.held_name==id)
func drop_point(id:String)->Vector2:
	for radius:float in [.85,1.05,1.25,1.40]:
		for i in 16:
			var p:Vector3=w.player.global_position+Vector3(cos(i*TAU/16.),0.,sin(i*TAU/16.))*radius;p.y=w.stage.height_at(Vector2(p.x,p.z),-4.)
			var screen:Vector2=w.camera.unproject_position(p)
			if g.inventory._surface(id,screen).is_finite():return screen
	return Vector2.INF
func test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
	w=Scene.instantiate();root.add_child(w);current_scene=w;await frames(hz/2);g=w.gameplay
	w.player.position=Stage.ground_point(Vector2(640.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
	var i:=0
	for b:RigidBody3D in g.foxes.values():
		b.record.set_parameter("ai_enabled",false);b.capture();await frames(2)
		var p:Vector3=w.player.position+Vector3(cos(i*TAU/3.),0,sin(i*TAU/3.))*1.15;p.y=w.stage.height_at(Vector2(p.x,p.z),-4.);assert(b.release_at(p));i+=1
	await frames(4*hz)
	var hist:Node=g.world_history;var choice:Dictionary=hist.checkpoint(2.)
	assert(choice.state.core_restore_ready and choice.state.core.active_tool=="wand")
	var old_keys:Array=choice.state.core.artifacts.keys();assert(not old_keys.has("remote") and not old_keys.has("time-button"))
	assert(g.inventory.carried("remote") and g.inventory.carried("time-button"))
	var old_branch:int=hist.branch
	# First materialization and real physical drag into the scene after the snapshot.
	tap(KEY_TAB);await frames(2);click(wheel("remote"));await frames(5)
	var remote:Dictionary=g.inventory.records.remote;var remote_rid:RID=remote.body.get_rid();var remote_model:Node3D=remote.model
	assert(g.active_tool=="remote" and g.held_mesh==remote_model)
	var target:=drop_point("remote");assert(target.is_finite())
	tap(KEY_TAB);await frames(2);var start:=wheel("remote")
	motion(start);button(start,true);motion(target,true);await frames(1);assert(g.inventory.dragging_id=="remote")
	button(target,false);await frames(hz);assert(not remote.carried and remote.body.visible and not remote.body.freeze)
	var ground:Vector3=remote.body.global_position;var time:float=g.world_clock.world_seconds
	assert(not hist.restore_checkpoint(choice) and hist.last_restore_rejection=="roster",hist.last_restore_rejection)
	assert(hist.branch==old_branch and remote.body.global_position==ground and not remote.carried and g.world_clock.world_seconds==time)
	# Pick the same native object back with the real cursor + E.
	var pointed:=Vector2.INF
	for delta in [Vector3.ZERO,Vector3.UP*.04,Vector3.UP*.08,Vector3.DOWN*.02]:
		var p:Vector2=w.camera.unproject_position(remote.body.global_position+delta)
		if g.inventory.pointed_tool(p)=="remote":pointed=p;break
	assert(pointed.is_finite());motion(pointed);tap(KEY_E);await frames(4)
	assert(remote.carried and remote.body.get_rid()==remote_rid and g.held_mesh==remote_model)
	await select_catalog("time-button")
	var timer:Dictionary=g.inventory.records["time-button"];var timer_rid:RID=timer.body.get_rid();var timer_model:Node3D=timer.model
	assert(remote.model.get_parent()==remote.body and not remote.model.visible)
	# Fault-injected postcondition MUST roll back the preexisting actual
	# cache and active tool too, without fabricating a historical record.
	var core:RefCounted=hist.restore_core;var fault:=FaultCore.new();fault.setup(hist);hist.restore_core=fault
	time=g.world_clock.world_seconds
	assert(not hist.restore_checkpoint(choice) and hist.last_restore_rejection=="postcondition_rollback",hist.last_restore_rejection)
	assert(hist.branch==old_branch and g.world_clock.world_seconds==time and g.active_tool=="time-button" and g.held_mesh==timer_model and timer.body.get_rid()==timer_rid and remote.body.get_rid()==remote_rid)
	hist.restore_core=core;await frames(3)
	assert(hist.restore_checkpoint(choice),hist.last_restore_rejection)
	assert(hist.branch==old_branch+1 and g.active_tool=="wand" and remote.carried and timer.carried)
	for r:Dictionary in [remote,timer]:assert(r.body.freeze and r.body.collision_layer==0 and not r.body.visible and r.model.get_parent()==r.body and not r.model.visible)
	assert(remote.body.get_rid()==remote_rid and remote.model==remote_model and timer.body.get_rid()==timer_rid and timer.model==timer_model)
	assert(choice.state.core.artifacts.keys()==old_keys and g.inventory.records.size()==old_keys.size()+2)
	await frames(4);await select_catalog("time-button");assert(g.held_mesh==timer_model and timer.body.get_rid()==timer_rid)
	print("PASS real lazy artifact materialization, grounded refusal, same-object recovery, atomic rollback, original historical roster and later reuse ",hz);quit()
