extends RefCounted
## Scoped F6 absence scheduler. Increase the number of real fixed physics steps
## per wall-clock second, NOT the size of a physics step. The private lease
## preserves the Hourglass, world clock and every body's local time policy.
const TimeFlash=preload("res://alpha2d/scripts/meadows/meadow_time_flash.gd")
const TARGET_WORLD_RATE:=12.0
const MAX_FACTOR:=16
const MAX_HZ:=960
const MAX_WALL_MSEC:=45000
const MAX_STEPS:=18000
static var _holder:WeakRef
var _saved:Dictionary={}
var _world:WeakRef
var _started:=0
var _cover:CanvasLayer
var _watchdog:Timer
var steps:=0
var max_delta:=0.0

func active()->bool:return not _saved.is_empty()

func begin(owner:Node,pace:float,duration:float,cancel:Callable,corrupted:=false)->bool:
	if active() or not is_instance_valid(owner) or not owner.is_inside_tree() or not is_finite(pace) or pace<=0.0:return false
	if _holder!=null and _holder.get_ref()!=null:return false
	# Do not accelerate another live scene (for example a staging restore).
	var scene:Node=owner.get_tree().current_scene
	if not is_instance_valid(scene) or (scene!=owner and not scene.is_ancestor_of(owner)):return false
	var base_hz:=Engine.physics_ticks_per_second
	if not is_finite(Engine.time_scale) or Engine.time_scale<=0.0 or base_hz<=0:return false
	# Extremely slow worlds cannot be simulated within the bounded budget.
	# Refuse before departure, never pretend a full hour was completed.
	if duration*base_hz/(pace*Engine.time_scale)>MAX_STEPS:return false
	var factor:=mini(MAX_FACTOR,mini(floori(float(MAX_HZ)/base_hz),ceili(TARGET_WORLD_RATE/pace)))
	if factor<1:return false
	_saved={"scale":Engine.time_scale,"hz":base_hz,"steps":Engine.max_physics_steps_per_frame}
	_world=weakref(owner)
	_holder=weakref(self)
	_started=Time.get_ticks_msec()
	steps=0
	max_delta=0.0
	# Denser native ticks preserve the original physics delta and collision
	# integration; no hidden giant delta, no hand-ticking selected entities.
	Engine.physics_ticks_per_second=base_hz*factor
	Engine.max_physics_steps_per_frame=maxi(int(_saved.steps),factor*2)
	Engine.time_scale=float(_saved.scale)*factor
	owner.tree_exiting.connect(release,CONNECT_ONE_SHOT)
	_watchdog=Timer.new()
	_watchdog.process_mode=Node.PROCESS_MODE_ALWAYS
	_watchdog.ignore_time_scale=true
	_watchdog.wait_time=.1
	owner.add_child(_watchdog)
	_watchdog.timeout.connect(func():
		if not active():return
		if owner.get_tree().paused:cancel.call("INTERRUPTED")
		elif expired():cancel.call("BUDGET"))
	_watchdog.start()
	# Conceal the accelerated simulation. This is only transition plumbing;
	# the authored electrical flash and native visual audit are separate.
	if DisplayServer.get_name()!="headless":
		if corrupted:
			_cover=TimeFlash.new()
			owner.add_child(_cover)
		else:
			_cover=CanvasLayer.new()
			_cover.layer=71
			var shade:=ColorRect.new()
			shade.color=Color("#101426")
			shade.mouse_filter=Control.MOUSE_FILTER_IGNORE
			_cover.add_child(shade)
			owner.add_child(_cover)
			shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return true

func record_tick(dt:float)->void:
	if not active():return
	steps+=1
	max_delta=maxf(max_delta,dt)

func expired()->bool:
	return active() and Time.get_ticks_msec()-_started>MAX_WALL_MSEC

func release()->void:
	if not active():return
	Engine.time_scale=float(_saved.scale)
	Engine.physics_ticks_per_second=int(_saved.hz)
	Engine.max_physics_steps_per_frame=int(_saved.steps)
	_saved.clear()
	if _holder!=null and _holder.get_ref()==self:_holder=null
	if _world!=null:
		var owner=_world.get_ref()
		if is_instance_valid(owner) and owner.tree_exiting.is_connected(release):owner.tree_exiting.disconnect(release)
	_world=null
	if is_instance_valid(_watchdog):
		_watchdog.stop()
		_watchdog.queue_free()
	_watchdog=null
	if is_instance_valid(_cover):
		if _cover is TimeFlash and _cover.is_inside_tree():_cover.arrive()
		else:
			_cover.hide()
			_cover.queue_free()
	_cover=null
