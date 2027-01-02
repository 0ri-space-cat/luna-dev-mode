extends Node
const RiftProfile=preload("res://mechanics/rift_camera_profile_3d.gd")
const StopMotion=preload("res://mechanics/hourglass_stop_motion_3d.gd")
## One actual world checkpoint history for temporal mechanics. The immutable
## JSON payload stores world state, not a per-spell coordinate track. A process
## witness is separate solely to invalidate recycled IDs and custody changes.
## These are observational checkpoints, not yet a full save/restore contract.
const MapleHistory=preload("res://mechanics/temporal_maples_3d.gd")
const ControlProfile=preload("res://mechanics/luna_control_profile_3d.gd")
const LunaMotion=preload("res://mechanics/temporal_luna_motion_3d.gd")
const ModuleHistory=preload("res://mechanics/temporal_modules_3d.gd")
const CatalogHistory=preload("res://mechanics/temporal_catalog_3d.gd")
const LakeFauna=preload("res://mechanics/temporal_lake_fauna_3d.gd")
const PocketHistory=preload("res://mechanics/temporal_pockets_3d.gd")
const RETENTION:=75.
const INTERVAL:=1.
const MAX_GAP:=1.5
const MAX_RECORDS:=76
const MAX_BYTES:=24*1024*1024
var now:=0.
var bytes:=0
var branch:=0
var _next:=0.
var _records:Array[Dictionary]=[]
var gameplay:Node
var world:Node3D
var restore_core:RefCounted
var last_restore_rejection:=""
var _active_maple_witness:Dictionary={}
var _active_luna_witness:Array=[]
var _active_control_witness:Array=[]
var _active_clone_motion_witness:Array=[]
var _active_pocket_witness:Array=[]
var _active_lake_fauna_witness:Array=[]
var _active_catalog_witness:Array=[]
var _active_module_witness:Array=[]
var _active_rift_witness:Dictionary={}
func setup(g:Node):
	gameplay=g;world=g.world;name="WorldHistory3D"
	restore_core=preload("res://mechanics/world_restore_3d.gd").new();restore_core.setup(self)
func count()->int:return _records.size()
func reset():
	_records.clear();bytes=0;now=0.;_next=0.;branch+=1
func address(p:Vector3)->String:
	if is_instance_valid(world.temporal_realm) and is_instance_valid(world.temporal_realm.realm) and world.temporal_realm.realm.is_walkable(p):return world.temporal_realm.realm.ID
	return "DUPLICATION_LAKE" if p.x>20. else "MEADOWS"
func _v(p:Vector3)->Variant:return [p.x,p.y,p.z] if p.is_finite() else null
func _stage(p:Vector3)->Node3D:return world.lake.cave if p.x>20. else world.lake.meadow
func _permanent_ground(b:Node3D)->bool:
	var p:Vector3=b.global_position
	var stage:Node3D=_stage(p)
	if not is_instance_valid(stage) or not stage.is_walkable(p) or stage.in_water(p):return false
	var q:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.13,p-Vector3.UP*.17,1|2|8)
	q.exclude=[b.get_rid()]
	var hit:=world.get_world_3d().direct_space_state.intersect_ray(q)
	return not hit.is_empty() and hit.collider is StaticBody3D and not hit.collider.has_meta("temporary_alchemy_support") and (hit.normal as Vector3).y>=cos(world.player.floor_max_angle) and not stage.in_water(hit.position) and absf(float(hit.position.y)-p.y)<=.15
func _body_snapshot(b:Node3D,id:String)->Dictionary:
	var rigid:=b is RigidBody3D
	var player:bool=b==world.canonical_luna
	var active:bool=b==world.player
	var hero:bool=player or not rigid
	var stored:bool=not player and rigid and b.stored
	var transit:bool=(world.player_outside or gameplay.portals.player_transit.active()) if active else world.canonical_luna_state.passive_portal_in_transit if player else b.portal_pending() if rigid else b.portal_in_transit
	# A reserved cursor body is not an available past pose for local Echo.
	if is_instance_valid(gameplay.direct_hack) and gameplay.direct_hack.dragging_subject(b):transit=true
	if active and (gameplay.ride.busy() or gameplay.hand_carry.busy() or gameplay.door_runtime.busy() or gameplay.camera_runtime.released_luna):transit=true
	if (hero and (world.body_state_for(b).window_slide.active() or world.body_state_for(b).magnetic_slide.active())) or (rigid and (not b.window_brace.is_zero_approx() or b.window_knockdown.active())):transit=true
	var alive:bool=world.body_state_for(b).health>0. if hero else bool(b.get_parameter("alive"))
	var v:Vector3=b.sim_velocity() if rigid else b.velocity
	var state:Dictionary={"id":id,"position":_v(b.global_position),"address":address(b.global_position),"stored":stored,"alive":alive,"transit":transit,"grounded":not stored and not transit and absf(v.y)<.65 and _permanent_ground(b),"velocity":_v(v)}
	if player:
		state.merge({"kind":"player","size":world.canonical_luna_state.physical_size,"health":world.canonical_luna_state.health,"max_health":world.canonical_luna_state.max_health,"mana":gameplay.mana,"stamina":gameplay.stamina,"speed":world.canonical_luna_state.speed,"gravity":world.canonical_luna_state.gravity_scale})
	elif rigid:
		state.merge({"kind":b.species,"parameters":b.record.parameters.duplicate(true),"size":b.size_current,"size_goal":b.size_goal,"size_velocity":b.size_velocity,"health":b.hp,"held":b.held,"color":b.paint_color.to_html(),"hue":b.remote_hue,"frozen":b.frozen,"burned":b.burned,"stasis":b.magic_stasis_remaining,"stasis_velocity":_v(b.stasis_velocity),"angular_velocity":_v(b.sim_angular_velocity()),"stasis_angular_velocity":_v(b.stasis_angular_velocity),"rng_state":str(b.rng.state),"wander_timer":b.wander_timer,"wander_direction":_v(b.wander_dir)})
	else:
		state.merge({"kind":"luna_clone","size":b.body_size,"size_goal":b.size_goal,"size_velocity":b.size_velocity,"speed":b.speed,"gravity":b.gravity_scale_value,"ai":b.ai_enabled,"age":b.age,"action":b.action,"roaming_goal":_v(b.roaming_goal),"birth_exit":_v(b.birth_exit),"stasis":b.magic_stasis_remaining,"stasis_velocity":_v(b.stasis_velocity),"color":b.visual_color.to_html(),"recolor_strength":b.color_strength,"rng_state":str(b.rng.state)})
	return state
func _capture()->Dictionary:
	var entities:Array[Dictionary]=[_body_snapshot(world.canonical_luna,"LUNA")]
	var witnesses:Dictionary={}
	if entities[0].alive and not entities[0].transit and world.canonical_luna.visible:witnesses["LUNA"]=[world.canonical_luna.get_instance_id(),entities[0].address,world.reset_count,branch]
	for registry:Dictionary in [gameplay.foxes,world.lake.clones]:
		for id:String in registry:
			var b:Node3D=registry[id]
			if not is_instance_valid(b) or b.is_queued_for_deletion():continue
			var state:=_body_snapshot(b,id);entities.append(state)
			if not state.stored and not state.transit and state.alive and b.visible:
				witnesses[id]=[b.get_instance_id(),state.address,b.local_history_epoch]
	# Door thresholds have independent physical witnesses even when a
	# later collapse reuses their logical index. Capture from the live rows.
	for row:Dictionary in [gameplay.door_runtime.root_row]+gameplay.door_runtime.ends:
		if not row.is_empty() and is_instance_valid(row.get("body")) and not row.body.is_queued_for_deletion():
			witnesses["DOOR:"+row.id]=[row.body.get_instance_id(),row.location]
	var tools:Array[Dictionary]=[]
	for id:String in gameplay.inventory.records:
		var r:Dictionary=gameplay.inventory.records[id]
		var b:RigidBody3D=r.body
		if not is_instance_valid(b):continue
		tools.append({"id":id,"carried":r.carried,"position":_v(b.global_position),"rotation":_v(b.rotation),"velocity":_v(StopMotion.linear(b,float(r.pace))),"angular_velocity":_v(StopMotion.angular(b,float(r.pace)))})
	# Capture separate native witnesses, not the serialized core's copy.
	var portal_witnesses:Dictionary=preload("res://mechanics/temporal_portals_3d.gd").witnesses(gameplay.portals)
	for slot:String in portal_witnesses:witnesses["PORTAL:"+slot]=portal_witnesses[slot]
	var module_witness:=ModuleHistory.witness(gameplay,restore_core)
	if not module_witness.is_empty():witnesses["MODULE_CUSTODY"]=module_witness
	var catalog_witness:=CatalogHistory.witness(gameplay,restore_core)
	if not catalog_witness.is_empty():witnesses["CATALOG"]=catalog_witness
	var lake_fauna_witness:=LakeFauna.witness(gameplay,restore_core)
	if not lake_fauna_witness.is_empty():witnesses["LAKE_FAUNA"]=lake_fauna_witness
	var pocket_witness:=PocketHistory.witness(gameplay.pockets)
	if not pocket_witness.is_empty():witnesses["POCKET_LIFETIME"]=pocket_witness
	var luna_motion_witness:=LunaMotion.witness(world,world.canonical_luna)
	if not luna_motion_witness.is_empty():witnesses["LUNA_MOTION"]=luna_motion_witness
	var control_witness:=ControlProfile.witness(world)
	if not control_witness.is_empty():
		witnesses["LUNA_CONTROL"]=control_witness
		if world.player!=world.canonical_luna:
			var selected_pose:=LunaMotion.witness(world,world.player)
			if not selected_pose.is_empty():witnesses["LUNA_SELECTED_MOTION"]=selected_pose
	var maple_witnesses:=MapleHistory.witnesses(world)
	for id:String in maple_witnesses:witnesses["MAPLE:"+id]=maple_witnesses[id]
	var mouths:Array=[]
	for m:Dictionary in gameplay.portals.mouths:
		if m.is_empty():mouths.append({});continue
		mouths.append({"center":_v(m.center),"normal":_v(m.normal),"size":m.size,"address":address(m.center)})
	var state:Dictionary={"schema":1,"restore_ready":false,"world":{"entities":entities,"artifacts":tools,"portals":mouths,"region":address(world.player.global_position),"lake_serial":world.lake.serial,"lake_cooldowns":world.lake.cooldowns.duplicate(true),"clock":{"seconds":gameplay.world_clock.world_seconds,"minute":gameplay.world_clock.day_minute,"scale":gameplay.world_clock.scale(),"affects_luna":gameplay.world_clock.affects_luna},"gravity_index":gameplay.gravity_index,"gravity_groups":gameplay.gravity_groups.duplicate(true),"reverse_pull_threshold":gameplay.reverse_pull_threshold,"capsule":gameplay.capsule.entity_id if is_instance_valid(gameplay.capsule) else "","active_tool":gameplay.active_tool,"spell_cooldowns":gameplay.cooldowns.duplicate(true),"wand_profiles":gameplay.wands.magic.loadouts.duplicate(true),"retained_wand":gameplay.wands.retained_body,"duplicate_exists":gameplay.wands.duplicate_exists,"technical":gameplay.script_recovery.snapshot()}}
	if "pockets" in gameplay and is_instance_valid(gameplay.pockets):state.world["pockets"]=gameplay.pockets.snapshot()
	var core:Dictionary=restore_core.capture()
	state.core_restore_ready=not core.is_empty()
	if not core.is_empty():
		state.core=core
		var rift_witness:=RiftProfile.witness(gameplay,gameplay.rift_camera.snapshot())
		if not rift_witness.is_empty():witnesses["RIFT_CAMERA"]=rift_witness
	return {"state":state,"witnesses":witnesses}
func observe():
	# Called at the end of real physics/world work, after lake actors move.
	if not is_instance_valid(world.lake) or not is_instance_valid(gameplay.wands):return
	var stamp:float=gameplay.world_clock.world_seconds
	if not is_finite(stamp):return
	if stamp+0.000001<now:reset()
	if stamp<=now:return
	now=stamp;_trim()
	if now+0.000001<_next:return
	_next=now+INTERVAL
	# Original F6 leaves a genuine history gap in superposition or White Void.
	if gameplay.world_clock.superposition_active() or (is_instance_valid(world.temporal_realm) and world.temporal_realm.busy()):return
	var captured:=_capture()
	var encoded:=JSON.stringify(captured.state,"",true,true).to_utf8_buffer()
	var witnesses:Dictionary=captured.witnesses
	var size:=encoded.size()+JSON.stringify(witnesses).to_utf8_buffer().size()
	if size<=0 or size>MAX_BYTES:return
	_records.append({"stamp":now,"bytes":size,"encoded":encoded,"witnesses":witnesses});bytes+=size
	_trim()
func _trim():
	while not _records.is_empty() and (now-float(_records[0].stamp)>RETENTION or bytes>MAX_BYTES or _records.size()>MAX_RECORDS):
		bytes-=int(_records.pop_front().bytes)
func checkpoint(seconds:float)->Dictionary:
	if not is_finite(seconds) or seconds<=0. or seconds>60. or now<seconds:return {}
	var desired:=now-seconds
	for i in range(_records.size()-1,-1,-1):
		var row:=_records[i]
		if float(row.stamp)>desired+.000001:continue
		if desired-float(row.stamp)>MAX_GAP:return {}
		var state:Variant=JSON.parse_string(row.encoded.get_string_from_utf8())
		return {"stamp":row.stamp,"age":now-float(row.stamp),"branch":branch,"state":state} if state is Dictionary else {}
	return {}
func echo_position(b:Node3D,seconds:float)->Vector3:
	if gameplay.world_clock.superposition_active() or (is_instance_valid(world.temporal_realm) and world.temporal_realm.busy()):return Vector3.INF
	if not is_instance_valid(b) or not is_finite(seconds) or seconds<=0. or seconds>60. or now<seconds:return Vector3.INF
	var desired:=now-seconds
	var previous:=now
	var player:bool=b==world.canonical_luna
	var id:String="LUNA" if player else b.entity_id
	var expected:Array=[b.get_instance_id(),address(b.global_position),world.reset_count,branch] if player else [b.get_instance_id(),address(b.global_position),b.local_history_epoch]
	for i in range(_records.size()-1,-1,-1):
		var row:=_records[i]
		var stamp:float=row.stamp
		if previous-stamp>MAX_GAP or row.witnesses.get(id,[])!=expected:return Vector3.INF
		previous=stamp
		if stamp>desired+.000001:continue
		if desired-stamp>MAX_GAP:return Vector3.INF
		var state:Variant=JSON.parse_string(row.encoded.get_string_from_utf8())
		if not state is Dictionary:return Vector3.INF
		for entry:Dictionary in state.world.entities:
			if entry.id!=id:continue
			if entry.address!=expected[1] or entry.stored or entry.transit or not entry.alive or not entry.grounded or entry.get("held",false):return Vector3.INF
			var p:Variant=entry.position
			if not p is Array or p.size()!=3:return Vector3.INF
			return Vector3(float(p[0]),float(p[1]),float(p[2]))
		return Vector3.INF
	return Vector3.INF


# Only the immutable history choice, never the caller's mutable decoded
# copy, can authorize an atomic restore. Full-world UI remains disabled.
func restore_checkpoint(choice:Dictionary)->bool:
	last_restore_rejection=""
	if gameplay.world_clock.superposition_active() or (is_instance_valid(world.temporal_realm) and world.temporal_realm.busy()):last_restore_rejection="superposition";return false
	if choice.get("branch")!=branch or not (choice.get("stamp") is float or choice.get("stamp") is int):
		last_restore_rejection="stale_choice";return false
	var selected:Dictionary={}
	for row:Dictionary in _records:
		if row.stamp==choice.stamp:selected=row;break
	if selected.is_empty():last_restore_rejection="missing_choice";return false
	var decoded:Variant=JSON.parse_string(selected.encoded.get_string_from_utf8())
	if not decoded is Dictionary or not decoded.get("core_restore_ready",false):
		last_restore_rejection="unsupported_checkpoint";return false
	# Process witnesses are captured separately from the immutable state.
	# Every sampled clone must name exactly its true native instance.
	var clones:Dictionary=decoded.core.get("temporal_clones",{}).get("instances",{})
	for id:String in clones:
		var witness:Array=selected.witnesses.get(id,[])
		if witness.is_empty() or str(witness[0])!=clones[id]:
			last_restore_rejection="clone_witness";return false
	var doors:Dictionary=decoded.core.get("temporal_doors",{}).get("instances",{})
	for id:String in doors:
		var witness:Array=selected.witnesses.get("DOOR:"+id,[])
		if witness.is_empty() or str(witness[0])!=doors[id]:
			last_restore_rejection="door_witness";return false
	var portals:Dictionary=decoded.core.get("temporal_portals",{}).get("instances",{})
	for slot:String in portals:
		var witness:Array=selected.witnesses.get("PORTAL:"+slot,[])
		if witness.is_empty() or witness!=portals[slot]:
			last_restore_rejection="portal_witness";return false
	var maple_witness:Dictionary={}
	for k:String in selected.witnesses:
		if k.begins_with("MAPLE:"):maple_witness[k.trim_prefix("MAPLE:")]=selected.witnesses[k]
	if decoded.core.has("temporal_maples") and not MapleHistory.verifies(decoded.core.temporal_maples,maple_witness):
		last_restore_rejection="maple_witness";return false
	var luna_witness:Array=selected.witnesses.get("LUNA_MOTION",[])
	if decoded.core.has("temporal_luna_motion") and not LunaMotion.verifies(decoded.core.temporal_luna_motion,luna_witness):
		last_restore_rejection="luna_motion_witness";return false
	var control_witness:Array=selected.witnesses.get("LUNA_CONTROL",[])
	var selected_motion:Array=selected.witnesses.get("LUNA_SELECTED_MOTION",[])
	if decoded.core.has("body_control") and not ControlProfile.verifies(decoded.core.body_control,control_witness,world.canonical_luna,clones):
		last_restore_rejection="body_control_witness";return false
	if decoded.core.has("temporal_selected_motion") and not LunaMotion.verifies(decoded.core.temporal_selected_motion,selected_motion):
		last_restore_rejection="selected_motion_witness";return false
	var pocket_witness:Array=selected.witnesses.get("POCKET_LIFETIME",[])
	if decoded.core.has("temporal_pockets") and not PocketHistory.verifies(decoded.core.pockets,decoded.core.temporal_pockets,pocket_witness):
		last_restore_rejection="pocket_witness";return false
	var lake_fauna_witness:Array=selected.witnesses.get("LAKE_FAUNA",[])
	if decoded.core.has("temporal_lake_fauna") and not LakeFauna.verifies(decoded.core,lake_fauna_witness):
		last_restore_rejection="lake_fauna_witness";return false
	var catalog_witness:Array=selected.witnesses.get("CATALOG",[])
	if decoded.core.has("temporal_catalog") and not CatalogHistory.verifies(decoded.core,catalog_witness):
		last_restore_rejection="catalog_witness";return false
	var module_witness:Array=selected.witnesses.get("MODULE_CUSTODY",[])
	if decoded.core.has("temporal_modules") and not ModuleHistory.verifies(decoded.core,module_witness):
		last_restore_rejection="module_witness";return false
	var rift_witness:Dictionary=selected.witnesses.get("RIFT_CAMERA",{})
	if (decoded.core.has("rift_camera") or not gameplay.rift_camera.state.is_empty()) and not RiftProfile.verifies(gameplay,decoded.core.get("rift_camera",{}),rift_witness):
		last_restore_rejection="rift_camera_witness";return false
	_active_rift_witness=rift_witness
	_active_control_witness=control_witness;_active_clone_motion_witness=selected_motion
	_active_module_witness=module_witness
	_active_catalog_witness=catalog_witness
	_active_lake_fauna_witness=lake_fauna_witness
	_active_maple_witness=maple_witness;_active_luna_witness=luna_witness;_active_pocket_witness=pocket_witness
	var restored:bool=restore_core.restore(decoded.core,false,true)
	_active_control_witness=[];_active_clone_motion_witness=[];_active_maple_witness={};_active_luna_witness=[];_active_pocket_witness=[];_active_lake_fauna_witness=[];_active_catalog_witness=[];_active_module_witness=[];_active_rift_witness={}
	if not restored:
		last_restore_rejection=restore_core.last_rejection;return false
	# Successful commit changes branch and time; future checkpoints are
	# destroyed only now. Process witnesses never cross the time branch.
	while not _records.is_empty() and float(_records.back().stamp)>float(selected.stamp):
		bytes-=int(_records.pop_back().bytes)
	branch+=1;now=float(decoded.core.clock.seconds);_next=now+INTERVAL
	for b:Node3D in gameplay.foxes.values()+world.lake.clones.values():
		if is_instance_valid(b):b.local_history_epoch+=1
	return true

# Internal one-hour REWIND adapter. The ordinary input/HUD stays disabled
# until the complete world passport and cross-address transaction exist.
# The same immutable history and validated atomic core are the sole source.
const HOUR_SIM_SECONDS:=60.
func restore_hour_core()->bool:
	last_restore_rejection=""
	if gameplay.active_tool!="time-button" or not gameplay.tool_is_carried("time-button"):
		last_restore_rejection="time_button_custody";return false
	if get_tree().paused or not restore_core._quiet():
		last_restore_rejection="unsupported_active_state";return false
	# Only the latest completed simulation tick can authorize this action.
	# No calendar-phase approximation or interpolation of a missing record.
	if not is_equal_approx(now,gameplay.world_clock.world_seconds):
		last_restore_rejection="incomplete_tick";return false
	var choice:=checkpoint(HOUR_SIM_SECONDS)
	if choice.is_empty():last_restore_rejection="insufficient_history";return false
	return restore_checkpoint(choice)
