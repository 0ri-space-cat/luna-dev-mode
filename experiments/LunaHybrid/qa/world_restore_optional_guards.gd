extends SceneTree
const Meadow=preload("res://meadow.tscn")
const Stage=preload("res://world/hybrid_stage.gd")
const Restore=preload("res://mechanics/world_restore_3d.gd")
# Fault injection exercises rollback after a real apply without adding
# a fake failure switch to the production API.
class FaultCore extends Restore:
	var fail_once:=true
	func _matches(plan:Dictionary)->bool:
		if fail_once:fail_once=false;return false
		return super._matches(plan)
var w:Node
var g:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
	w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
	g=w.gameplay
	# Real F5 scene, stable existing identities. Test placement is a
	# fixture: the restore uses only checkpoints actually sampled later.
	w.player.position=Stage.ground_point(Vector2(640.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
	var i:=0
	for b:RigidBody3D in g.foxes.values():
		b.record.set_parameter("ai_enabled",false);b.capture()
		await frames(2)
		var p:Vector3=w.player.position+Vector3(cos(i*TAU/3.),0,sin(i*TAU/3.))*1.15
		p.y=w.stage.height_at(Vector2(p.x,p.z),-4.)
		assert(b.release_at(p));i+=1
	await frames(hz)
	# Pre-create the existing physical remote record via its real key.
	var ev:=InputEventKey.new();ev.keycode=KEY_4;ev.physical_keycode=KEY_4;ev.pressed=true;root.push_input(ev,true)
	await frames(4)
	assert(g.active_tool=="remote" and g.inventory.records.has("remote"))
	g.select_tool("wand");await frames(5)
	await frames(hz*3)
	var choice:Dictionary=g.world_history.checkpoint(2.)
	assert(not choice.is_empty() and choice.state.get("core_restore_ready",false),str([g.world_history.restore_core._quiet(),choice]))
	var core:Dictionary=choice.state.core
	var b:RigidBody3D=g.foxes["MEADOWS_FOX"];var rid:RID=b.get_rid();var model:Node3D=b.model
	var remote:RigidBody3D=g.inventory.records.remote.body;var remote_rid:RID=remote.get_rid()
	var target_pos:Vector3=g.world_history.restore_core.read_vec(core.fauna[b.entity_id].position)
	var old_clock:float=g.world_clock.world_seconds
	var old_branch:int=g.world_history.branch
	# Integrated extensions: the actual occupied starting pocket can be
	# selected, but no partial restore while it owns input. Persistent
	# pet care and laboratory knowledge are fingerprinted, not rewritten.
	assert(g.pockets.select_slot(0) and not g.pockets.active_id().is_empty())
	assert(not g.world_history.restore_checkpoint(choice) and g.world_history.last_restore_rejection=="unsupported_active_state")
	g.pockets.deselect()
	b.set_meta(&"handheld_care",Vector2(.9,.9))
	assert(not g.world_history.restore_checkpoint(choice) and g.world_history.last_restore_rejection=="unsupported_extension_change")
	assert(g.world_history.branch==old_branch and b.get_meta(&"handheld_care")==Vector2(.9,.9))
	b.remove_meta(&"handheld_care")
	var had:bool=g.alchemy.learned.has("ALC-R12")
	g.alchemy.learned["ALC-R12"]=not had
	assert(not g.world_history.restore_checkpoint(choice) and g.world_history.last_restore_rejection=="unsupported_extension_change")
	if had:g.alchemy.learned["ALC-R12"]=true
	else:g.alchemy.learned.erase("ALC-R12")
	assert(g.world_history.branch==old_branch)
	print("PASS optional selected pocket and persistent care/alchemy fingerprint refusals")
	# Move, change living physical data, put an artifact on real ground.
	b.damage(13);assert(b.apply_changes({"mass":2.,"speed":.8,"size":.85}))
	b.sim_impulse(Vector3(0,4.,2.)*b.mass)
	g.select_tool("remote");await frames(3)
	var pos:=Vector2.INF
	for radius:float in [.7,1.,1.3,1.6]:
		for j in 16:
			var ground:Vector3=w.player.position+Vector3(cos(j*TAU/16.),0.,sin(j*TAU/16.))*radius
			ground.y=w.stage.height_at(Vector2(ground.x,ground.z),-4.)
			var candidate:Vector2=w.camera.unproject_position(ground)
			if g.inventory._surface("remote",candidate).is_finite():pos=candidate;break
		if pos.is_finite():break
	assert(pos.is_finite())
	var ev2:=InputEventKey.new();ev2.keycode=KEY_TAB;ev2.physical_keycode=KEY_TAB;ev2.pressed=true;root.push_input(ev2,true);await frames(1)
	assert(g.hud.hud.wheel_open)
	var slot:int=g.hud.hud.favorites.find("remote");assert(slot>=0)
	var hub:Vector2=g.hud.hud.wheel_center()
	var start:Vector2=g.hud.hud.screen(hub)+(g.hud.hud.wheel_slot(hub,slot)-hub)*g.hud.hud.vitals_scale(root.size)
	move_pointer(start);mouse_button(start,true);move_pointer(pos,true);await frames(1)
	assert(g.inventory.dragging_id=="remote")
	mouse_button(pos,false);await frames(3)
	assert(not g.inventory.physical_carried("remote"),str(g.inventory.last_rejection))
	await frames(hz)
	assert(not g.inventory.physical_carried("remote") and b.hp==87 and b.mass>1.5)
	var before_pos:Vector3=b.global_position;var before_mana:float=g.mana;var before_clock:float=g.world_clock.world_seconds
	# Invalid request cannot commit, even if caller supplies a modified
	# decoded snapshot. Real extra roster member must refuse atomically.
	var extra:RigidBody3D=g.spawn_fox(w.player.position+Vector3(-1.6,0.,.9),{"ai_enabled":false})
	assert(is_instance_valid(extra));await frames(2)
	var live_pos:Vector3=b.global_position
	assert(not g.world_history.restore_checkpoint(choice) and g.world_history.last_restore_rejection=="roster",g.world_history.last_restore_rejection)
	assert(g.world_history.branch==old_branch and b.global_position==live_pos and b.hp==87 and not g.inventory.physical_carried("remote"))
	g.foxes.erase(extra.entity_id);extra.queue_free();await frames(3)
	# Actual static obstruction at historical destination must refuse.
	var wall:=StaticBody3D.new();wall.collision_layer=8;wall.collision_mask=0;w.add_child(wall)
	var col:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(.20,.55,.20);col.shape=box;wall.add_child(col)
	wall.global_position=target_pos+Vector3.UP*.28;await frames(2)
	assert(not g.world_history.restore_checkpoint(choice) and g.world_history.last_restore_rejection=="fauna_geometry",g.world_history.last_restore_rejection)
	assert(g.world_history.branch==old_branch and b.hp==87 and not g.inventory.physical_carried("remote"))
	wall.queue_free();await frames(2)
	# Intentionally reject the postcondition after the real commit path
	# applied a validated plan; the rollback must restore actual live state.
	var original_core:RefCounted=g.world_history.restore_core
	var fault:=FaultCore.new();fault.setup(g.world_history)
	g.world_history.restore_core=fault
	var live_clock:float=g.world_clock.world_seconds
	var live_body:Vector3=b.global_position
	var live_tool:Vector3=remote.global_position
	assert(not g.world_history.restore_checkpoint(choice) and g.world_history.last_restore_rejection=="postcondition_rollback",g.world_history.last_restore_rejection)
	assert(g.world_history.branch==old_branch and g.world_clock.world_seconds==live_clock and b.hp==87 and b.global_position.distance_to(live_body)<.003 and not g.inventory.physical_carried("remote") and remote.global_position.distance_to(live_tool)<.003)
	g.world_history.restore_core=original_core
	await frames(3)
	# Technical pressure is retained; the physical state is restored.
	assert(g.script_recovery.reserve_supernova())
	var pressure:float=g.script_recovery.reserved_work
	choice.state.core.player.health=-999 # ignored: immutable record wins
	assert(g.world_history.restore_checkpoint(choice),g.world_history.last_restore_rejection)
	assert(g.world_history.branch==old_branch+1 and g.world_clock.world_seconds<old_clock and b.get_rid()==rid and b.model==model and b.global_position.distance_to(target_pos)<.01)
	assert(b.hp==100 and absf(b.mass-1.)<.01 and remote.get_rid()==remote_rid and g.inventory.physical_carried("remote") and g.active_tool=="wand" and g.health==100.)
	assert(g.script_recovery.reserved_work==pressure)
	assert(not g.world_history.restore_checkpoint(choice) and g.world_history.last_restore_rejection=="stale_choice")
	assert(not g.world_history.echo_position(b,2.).is_finite(),"future Echo identity lineage leaked")
	await frames(3)
	assert(b.global_position.distance_to(target_pos)<.06 and b.get_rid()==rid and g.inventory.physical_carried("remote"))
	print("PASS atomic core real F5 physical data/custody/RID, roster rejection, immutable selection, clock branch, technical pressure and Echo continuity ",hz)
	quit()
func move_pointer(p:Vector2,held:=false):
	var e:=InputEventMouseMotion.new();e.position=p;e.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0;root.push_input(e,true)
func mouse_button(p:Vector2,down:bool):
	var e:=InputEventMouseButton.new();e.position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;root.push_input(e,true)
