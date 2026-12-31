extends SceneTree
const Meadow=preload("res://meadow.tscn")
const Stage=preload("res://world/hybrid_stage.gd")
const Restore=preload("res://mechanics/world_restore_3d.gd")
class FaultCore extends Restore:
	var fail_once:=true
	func _matches(plan:Dictionary)->bool:
		if fail_once:fail_once=false;return false
		return super._matches(plan)
var w:Node
var g:Node
var panel:Control
var hz:=60
var proof:=""
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func tap(k:Key):
	for down in [true,false]:
		var e:=InputEventKey.new();e.keycode=k;e.physical_keycode=k;e.pressed=down;root.push_input(e,true)
func click(at:Vector2):
	var m:=InputEventMouseMotion.new();m.position=at;root.push_input(m,true)
	for down in [true,false]:
		var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.position=at;e.pressed=down;root.push_input(e,true)
func shot(name:String):
	if proof.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame;await RenderingServer.frame_post_draw;DirAccess.make_dir_recursive_absolute(proof)
	assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func select_tool(id:String):
	var h:Control=g.hud.hud
	tap(KEY_TAB);await frames(2);assert(h.wheel_open)
	click(h.screen(h.wheel_center()));await frames(2);assert(h.catalog_open)
	var index:int=h.catalog_tools().find(id);assert(index>=0)
	var size:Vector2=root.get_visible_rect().size
	var p:Vector2=size*.5+(h.catalog_tile(index).get_center()-h.DESIGN*.5)*h.vitals_scale(size)
	click(p);await frames(2);assert(g.active_tool==id and not h.catalog_open)
func open_catalog():
	await select_tool("catalog");tap(KEY_ENTER);await frames(2);assert(panel.visible and paused and not g.hud.hud.visible)
	await frames(9)
func choose(id:String):
	for i in 4:
		if panel._selected.get("id","")==id:break
		panel._step(1)
	assert(panel._selected.id==id)
	click(panel._open_card.get_global_rect().get_center());await process_frame
	assert(panel._configuring)
func print_selected():
	click(panel._summon.get_global_rect().get_center());await process_frame
	assert(not panel.visible and not paused and not g.catalog.pending.is_empty())
	await frames(ceili(.65*hz))
	assert(g.catalog.pending.is_empty())

func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
	w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
	g=w.gameplay;panel=g.catalog.panel
	# Fixture only: settle the existing authored bodies on separated
	# permanent meadow locations. Creation and deletion below are actual UI.
	w.player.position=Stage.ground_point(Vector2(640.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
	var i:=0
	var original:Dictionary={}
	for b:RigidBody3D in g.foxes.values():
		original[b.entity_id]=b
		b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
		b.capture();await frames(2)
		var point:Vector3=w.player.position+Vector3(cos(i*TAU/3.),0,sin(i*TAU/3.))*1.15
		point.y=w.stage.height_at(Vector2(point.x,point.z),-4.);assert(b.release_at(point));i+=1
	await frames(hz)
	await select_tool("catalog");await frames(hz*3)
	assert(g.catalog.known.has("fox") and g.world_history.restore_core._quiet())
	var before:Dictionary=g.world_history.checkpoint(1.)
	assert(not before.is_empty() and before.state.core_restore_ready and before.state.core.fauna.size()==original.size())
	var branch:int=g.world_history.branch
	var b:RigidBody3D=await print_ordinary()
	var first_id:String=b.entity_id
	var first_rid:RID=b.get_rid()
	assert(bool(b.get_meta(&"catalog_printed",false)) and b.record.get_components().is_empty())
	await frames(hz)
	# Real print after the selected snapshot must disappear only after
	# successful commit. A forced postcondition failure preserves its RID.
	var clock:float=g.world_clock.world_seconds
	var order:Array=g.foxes.keys().duplicate()
	var old_core:RefCounted=g.world_history.restore_core
	var fault:=FaultCore.new();fault.setup(g.world_history);g.world_history.restore_core=fault
	assert(not g.world_history.restore_checkpoint(before) and g.world_history.last_restore_rejection=="postcondition_rollback",g.world_history.last_restore_rejection)
	assert(g.world_history.branch==branch and g.world_clock.world_seconds==clock and g.foxes[first_id]==b and b.get_rid()==first_rid and not b.is_queued_for_deletion() and b.collision_layer==4 and g.foxes.keys()==order)
	g.world_history.restore_core=old_core;await frames(3)
	assert(g.script_recovery.reserve_supernova())
	var pressure:float=g.script_recovery.reserved_work
	# A mutable caller view cannot delete an unrelated authored entity.
	before.state.core.fauna.erase(original.keys()[0])
	assert(g.world_history.restore_checkpoint(before),g.world_history.last_restore_rejection)
	assert(g.world_history.branch==branch+1 and not g.foxes.has(first_id) and b.is_queued_for_deletion() and g.script_recovery.reserved_work==pressure and g.foxes.keys()==original.keys())
	for id:String in original:assert(g.foxes[id]==original[id])
	await frames(3)
	assert(not is_instance_valid(b))
	# New timeline: a genuine second catalog print can reuse a logical ID,
	# but its physical identity is fresh and the old future is inaccessible.
	await frames(hz)
	b=await print_ordinary();var id:String=b.entity_id;var deleted_rid:RID=b.get_rid();var process_id:int=b.get_instance_id()
	assert(deleted_rid!=first_rid and bool(b.get_meta(&"catalog_printed",false)))
	await frames(hz)
	b.damage(13)
	# Actual vertical impulse recorded in the same immutable world sample,
	# not an invented stored velocity. Time exactly at the next sample.
	# Launch far enough ahead of the actual sample that solver ordering
	# cannot capture the pre-impulse floor state at 30 Hz. Select that
	# real immutable stamp explicitly, not the most recent process frame.
	while g.world_history.now<float(g.world_history._next)-.22:await physics_frame
	var stamp_count:int=g.world_history.count()
	b.sim_impulse(Vector3(0.,7.0,.45)*b.mass)
	for j in hz:
		await physics_frame
		if g.world_history.count()>stamp_count:break
	assert(g.world_history.count()>stamp_count)
	var sampled_stamp:float=g.world_history._records.back().stamp
	while g.world_history.now<=sampled_stamp+.00001:await physics_frame
	var after:Dictionary=g.world_history.checkpoint(g.world_history.now-sampled_stamp)
	assert(absf(float(after.stamp)-sampled_stamp)<.00001)
	assert(not after.is_empty() and after.state.core_restore_ready and after.state.core.fauna.has(id))
	var saved:Dictionary=after.state.core.fauna[id]
	var velocity:Vector3=g.world_history.restore_core.read_vec(saved.velocity)
	var at:Vector3=g.world_history.restore_core.read_vec(saved.position)
	assert(velocity.y>1. and saved.hp==87,str([velocity,at,saved.hp]))
	await frames(hz)
	# Genuine wand hack and its ordinary Delete action.
	tap(KEY_3);await frames(3);assert(g.active_tool=="wand")
	# The author now requires adjacent ordinary hacking. Place Luna on a
	# genuine dry floor next to the printed actor before the actual click.
	if not g.ordinary_hack_reachable(b):
		for dir:Vector3 in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
			var near:Vector3=g.floor_point(b.global_position+dir*.85)
			if not near.is_finite() or not w.stage.is_walkable(near) or w.stage.in_water(near):continue
			w.player.position=near+Vector3.UP*.08;w.player.velocity=Vector3.ZERO
			await frames(ceili(.2*hz))
			if g.ordinary_hack_reachable(b):break
	assert(g.ordinary_hack_reachable(b))
	var ray:=Vector2.INF
	for y:float in [.34,.50,.20,.64]:
		var screen:Vector2=w.camera.unproject_position(b.global_position+Vector3.UP*y)
		if g.cursor_ray(screen,1|2|4).get("collider")==b:ray=screen;break
	assert(ray.is_finite())
	w.girl.rotation.y=atan2(b.global_position.x-w.player.global_position.x,b.global_position.z-w.player.global_position.z);tap(KEY_E);await frames(ceili(hz*2.7));assert(g.hud.editor.visible and g.hud.editor.id==id)
	var delete_button:Button
	for child:Node in g.hud.editor.get_children():
		if child is Button and child.tooltip_text=="Удалить":delete_button=child;break
	assert(is_instance_valid(delete_button))
	click(delete_button.get_global_rect().get_center());await frames(3)
	assert(not g.foxes.has(id) and not is_instance_valid(b))
	# Actual geometry at historical position prevents even staged creation.
	var wall:=StaticBody3D.new();wall.collision_layer=8;wall.collision_mask=0;w.add_child(wall)
	var col:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(.32,.65,.32);col.shape=box;wall.add_child(col);wall.global_position=at+Vector3.UP*.30
	await frames(2);branch=g.world_history.branch
	assert(not g.world_history.restore_checkpoint(after) and g.world_history.last_restore_rejection=="fauna_geometry",g.world_history.last_restore_rejection)
	assert(not g.foxes.has(id) and g.world_history.branch==branch)
	wall.queue_free();await frames(3)
	old_core=g.world_history.restore_core;fault=FaultCore.new();fault.setup(g.world_history);g.world_history.restore_core=fault
	clock=g.world_clock.world_seconds
	assert(not g.world_history.restore_checkpoint(after) and g.world_history.last_restore_rejection=="postcondition_rollback",g.world_history.last_restore_rejection)
	assert(not g.foxes.has(id) and g.world_history.branch==branch and g.world_clock.world_seconds==clock)
	g.world_history.restore_core=old_core;await frames(3)
	assert(not is_instance_valid(g.get_node_or_null(NodePath(id))))
	assert(g.world_history.restore_checkpoint(after),g.world_history.last_restore_rejection)
	var recreated:RigidBody3D=g.foxes[id]
	assert(recreated.entity_id==id and recreated.record.id==id and recreated.get_instance_id()!=process_id and recreated.get_rid()!=deleted_rid and recreated.get_rid()!=first_rid)
	assert(recreated.hp==87 and absf(recreated.size_current-float(saved.size))<.001 and recreated.paint_color==Color.html(saved.color) and recreated.global_position.distance_to(at)<.003 and recreated.sim_velocity().distance_to(velocity)<.02)
	assert(g.world_history.branch==branch+1 and not g.world_history.echo_position(recreated,1.).is_finite() and not g.world_history.restore_checkpoint(after))
	for original_id:String in original:assert(g.foxes[original_id]==original[original_id])
	await physics_frame
	var rise:=false
	for j in hz/2:
		await physics_frame
		rise=rise or recreated.global_position.y>at.y+.03
	assert(rise and recreated.get_rid()!=deleted_rid and recreated.collision_layer==4)
	print("PASS structural rewind: actual Catalog print and actual wand Delete, parked rollback retains original RID, fresh reconstruction preserves logical ID/state/impulse, geometry rejection and Echo lineage ",hz)
	quit()
func print_ordinary()->RigidBody3D:
	if g.active_tool!="catalog":await select_tool("catalog")
	tap(KEY_ENTER);await frames(2);assert(panel.visible and paused)
	await frames(9);await choose("fox")
	panel._size_slider.value=1.2;panel._speed_slider.value=0.;panel._palette.value=4
	await print_selected()
	var body:RigidBody3D=g.foxes.get(g.catalog.last_id)
	assert(is_instance_valid(body) and body.species=="fox" and body.record.get_components().is_empty() and body.remote_hue>=0.)
	return body
