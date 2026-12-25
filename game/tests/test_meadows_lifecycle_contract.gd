extends SceneTree
## Actual editor, save transaction, restored physical state and arbitrary new
## level IDs. The same test runs on both viewport sizes and physics rates.
const Entry = preload("res://scenes/meadows/interface_demo.tscn")
const Store = preload("res://scripts/runtime2d/save_store_2d.gd")
const Fauna = preload("res://scripts/skeleton/fauna_body_2d.gd")
const Fox = preload("res://scripts/meadows/meadow_fox_body.gd")
var w: Node
var path := "user://lifecycle_contract_%d.json" % OS.get_process_id()

func _initialize() -> void: call_deferred("_test")
func frames(n: int) -> void:
	for i in n: await physics_frame
	await process_frame
func move(body: Node, p: Vector2) -> void:
	body.position=p
	body.motion.reset_on_surface(p,0)
	body._sync_projection()
func open_edit(body: Node, values: Dictionary) -> void:
	assert(w.hud.activate_tool("wand"))
	assert(w._open_ordinary_item(w._hack_pick_rect(body).get_center()))
	assert(w._target==body.entity_id)
	assert(w.commit_target(body.entity_id, values))
func mount(kind: String,id: String,point: Vector2) -> Fauna:
	var b = w._spawn_demo_fauna(id,kind,kind,[point,point+Vector2(30,0),point+Vector2(15,22)],.7,1.3)
	assert(b is Fauna and b.birth_point==point and b.birth_height==0)
	var art=w._add_fauna_visual(b,kind)
	w.fire.track_body(b,art)
	return b
func _test() -> void:
	root.size=Vector2i(1024,640) if "--qa-compact" in OS.get_cmdline_user_args() else Vector2i(1280,800)
	w=Entry.instantiate()
	w.profile_path=path
	root.add_child(w)
	await frames(5)
	var f=w._fox
	w.cam.position_smoothing_enabled=false
	move(w.actor,Vector2(625,474))
	move(f,Vector2(698,474))
	open_edit(f,{"asleep":true,"max_health":120})
	assert(f.get_parameter("asleep"))
	var t=mount("turtle","FUTURE_LEVEL_TURTLE",Vector2(530,463))
	var young=mount("fox","FUTURE_LEVEL_FOX",Vector2(450,395))
	assert(young is Fox and t.record.category=="turtle")
	assert(t.set_parameter("behavior_mode","IDLE"))
	await frames(5)
	open_edit(t,{"asleep":true,"mass":4.0,"max_health":90})
	assert(t.get_parameter("asleep") and is_equal_approx(t.get_parameter("mass"),4.0))
	f.take_nonlethal_damage(19)
	t.take_nonlethal_damage(17)
	var fox_hp: int=f.get_parameter("health")
	var turtle_hp: int=t.get_parameter("health")
	assert(f.get_parameter("asleep") and t.get_parameter("asleep"))
	# New fox explores its local birth patch, not the original named fox's path.
	await frames(240)
	assert(young.position.distance_to(young.birth_point)>4.0)
	assert(young.position.distance_to(young.birth_point)<130.0)
	assert(w.save_meadow_profile(),"A permanently sleeping creature is saveable")
	var data=Store.new().read_snapshot(path)
	assert(not data.is_empty())
	var trial=Entry.instantiate()
	root.add_child(trial)
	assert(trial.restore_meadow_profile(data))
	var restored_f=trial.entities.get_entity(f.entity_id)
	var restored_t=trial.entities.get_entity(t.entity_id)
	var restored_y=trial.entities.get_entity(young.entity_id)
	assert(restored_f.get_parameter("asleep") and restored_t.get_parameter("asleep"))
	assert(restored_f.get_parameter("health")==fox_hp and restored_f.get_parameter("max_health")==120)
	assert(restored_t.get_parameter("health")==turtle_hp and restored_t.get_parameter("max_health")==90)
	assert(restored_t.get_parameter("mass")==4.0 and restored_y is Fox)
	assert(restored_t.birth_point==t.birth_point and restored_y.birth_point==young.birth_point)
	trial.queue_free()
	await process_frame
	# Death is a separate life state, not permanent or timed sleep. The same
	# individual may revive at a nearby safe spot if its birth is occupied.
	open_edit(t,{"alive":false})
	assert(not t.get_parameter("alive") and not t.get_parameter("asleep"))
	assert(not t.set_parameter("asleep",true))
	assert(w.save_meadow_profile())
	var dead=Store.new().read_snapshot(path)
	var later=Entry.instantiate()
	root.add_child(later)
	assert(later.restore_meadow_profile(dead))
	var dead_t=later.entities.get_entity(t.entity_id)
	assert(not dead_t.get_parameter("alive") and not dead_t.get_parameter("asleep"))
	assert(dead_t.death_remaining>0.0 and dead_t.birth_point==t.birth_point)
	later.queue_free()
	await process_frame
	move(w.actor,t.birth_point)
	t.death_remaining=.05
	await frames(15)
	assert(t.get_parameter("alive") and t.get_parameter("health")==t.get_parameter("max_health"))
	assert(t.position.distance_to(w.actor.position)>=t.foot_radius()+w.actor.foot_radius()-1.0)
	assert(w.entities.get_entity(t.entity_id)==t)
	print("MEADOWS LIFECYCLE CONTRACT OK: actual editor/sleep/death saves, arbitrary species IDs and local safe respawn")
	quit(0)
