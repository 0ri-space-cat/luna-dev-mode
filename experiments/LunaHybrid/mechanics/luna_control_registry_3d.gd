extends RefCounted
## Private native-body control foundation. Never installed by normal game.
## Canonical original is immutable; selection returns a preflight plan,
## not a camera-only possession or a mutation of world.player.
const Stage=preload("res://world/hybrid_stage.gd")
const Model=preload("res://luna/luna.gd")
const ORIGINAL:="LUNA"
const INTERACT_REACH:=105.*Stage.UNIT
const SHARED_REACH:=180.*Stage.UNIT
var world:Node3D
var original:CharacterBody3D
var active_id:=ORIGINAL
var original_ai:=false
var original_source:="PLAYER"
var frame:Dictionary={}
# Explicit private QA opt-in only. Normal Meadow never installs this registry.
# Group crossing and persisted actor binding are not authorized yet.
var selection_enabled:=false

func setup(owner:Node3D)->bool:
	if not is_instance_valid(owner) or not is_instance_valid(owner.player) or not is_instance_valid(owner.lake):return false
	world=owner;original=owner.canonical_luna
	if owner.player!=original or owner.body_state_for(original)==null:return false
	active_id=ORIGINAL;original_ai=false;original_source="PLAYER"
	return true

func body(id:String)->CharacterBody3D:
	if id==ORIGINAL:return original if is_instance_valid(original) else null
	var subject:Node3D=world.lake.clones.get(id) if is_instance_valid(world) else null
	if not is_instance_valid(subject) or subject.is_queued_for_deletion() or subject.entity_id!=id or subject.get_parent()!=world:return null
	return subject as CharacterBody3D

func identity(subject:CharacterBody3D)->String:
	if subject==original:return ORIGINAL
	if is_instance_valid(subject) and "entity_id" in subject and body(subject.entity_id)==subject:return subject.entity_id
	return ""

func state()->Dictionary:
	var rows:Dictionary={ORIGINAL:{"ai":original_ai,"source":original_source}}
	for id:String in world.lake.clones:
		var b:=body(id)
		if is_instance_valid(b):rows[id]={"ai":b.ai_enabled,"source":b.control_source}
	return {"schema":1,"active":active_id,"rows":rows}

static func valid_state(raw:Variant,known_ids:Array)->bool:
	if not raw is Dictionary or raw.size()!=3 or raw.get("schema")!=1 or not raw.get("rows") is Dictionary or not raw.get("active") is String or not raw.rows.has(raw.active) or not raw.rows.has(ORIGINAL):return false
	if raw.rows.size()!=known_ids.size() or not known_ids.all(func(id):return raw.rows.has(id)):return false
	for id in raw.rows:
		if not id is String:return false
		var row:Variant=raw.rows[id]
		if not row is Dictionary or row.size()!=2 or not row.get("ai") is bool or row.get("source") not in ["NONE","PLAYER"]:return false
	return true

func assign_clone(id:String,ai:bool,source:String)->bool:
	# Called only by isolated development tests until the normal editor
	# authorization and snapshot transaction can be migrated atomically.
	var b:=body(id)
	if id==ORIGINAL or not is_instance_valid(b) or source not in ["NONE","PLAYER"]:return false
	return b.configure_control(ai,source)

func _receives(row:Dictionary)->bool:return not bool(row.ai) and row.source=="PLAYER"

func _eligible(subject:CharacterBody3D)->bool:
	if not is_instance_valid(subject) or not subject.visible:return false
	if subject==original:return world.body_state_for(subject).health>0. and not world.body_state_for(subject).passive_portal_in_transit and not world.player_outside
	return world.body_state_for(subject)!=null and world.body_state_for(subject).health>0. and not subject.portal_in_transit and not subject.in_stasis() and subject.action!="BIRTH"

# Read-only F6 selection preflight. The future owner-transfer transaction
# must prove tool drop, per-body bindings, portal/history and save before
# applying this plan. No setter for active_id exists in this foundation.
func selection_plan(target_id:String,together:bool,home:=false)->Dictionary:
	var from:=body(active_id);var target:=body(target_id)
	if not _eligible(from) or not _eligible(target):return {}
	var current:=state();var rows:Dictionary=current.rows
	if not home and target_id!=active_id:
		if not _receives(rows[target_id]) or (from.position.x>20.)!=(target.position.x>20.):return {}
		var gap:=Vector2(from.position.x-target.position.x,from.position.z-target.position.z).length()
		if gap>INTERACT_REACH or (together and gap>SHARED_REACH):return {}
	if home and (target_id!=ORIGINAL or together):return {}
	rows[target_id]={"ai":false,"source":"PLAYER"}
	if not together:
		for id in rows:
			if id!=target_id and _receives(rows[id]):
				rows[id]={"ai":id!=ORIGINAL,"source":"NONE"}
	return {"before":current.active,"after":target_id,"state":{"schema":1,"active":target_id,"rows":rows},"requires_wand_drop":target_id!=active_id and world.gameplay.inventory.carried("wand")}

func begin_tick():
	frame={}

func capture(axis:Vector2,jump:bool,sprint:bool):
	if not is_instance_valid(world) or world.player!=body(active_id) or not axis.is_finite():return
	if world.profile_staging or world.player_outside or world.gameplay.modal() or world.gameplay.camera_runtime.released_luna or world.gameplay.phantom_wand.active() or world.gameplay.time_forward.active():return
	frame={"axis":axis.limit_length(),"jump":jump,"sprint":sprint}

func frame_for(subject:CharacterBody3D)->Dictionary:
	var id:=identity(subject)
	if id.is_empty() or id==active_id:return {}
	if id==ORIGINAL:
		if original_ai or original_source!="PLAYER":return {}
	elif not subject.accepts_player_input():return {}
	# Explicit neutral input when global input is blocked, never stale drive.
	var out:=frame.duplicate()
	out["authorized"]=true
	return out

# Local proof-only selection transaction. Normal controls are not offered
# until the later group and history contracts are implemented.
func _quiet_local()->bool:
	var g:Node=world.gameplay
	return selection_enabled and not world.profile_staging and not world.player_outside and not g.modal() and g.eyes_open() and not g.luna_nap.active() and not g.camera_runtime.released_luna and not g.portals.player_transit.active() and g.portals.other_routes.is_empty() and not g.door_runtime.busy() and not g.ride.busy() and not g.hand_carry.busy() and not g.direct_hack.busy() and not g.pockets.busy() and not g.pockets.selected() and not g.remote_printer.busy() and not g.cast_button and g.pending_spell<0 and not g.pull_held and not g.phantom_wand.active() and not g.time_forward.active() and not g.flute.playing and g.wands.authority_quiet() and g.alchemy.hero_switch_safe() and g.alchemy.flights.is_empty()

func candidate(point:Vector2)->String:
	if not _quiet_local():return ""
	var g:Node=world.gameplay
	var hit:Dictionary=g.cursor_ray(point,world.hero_pick_mask(g.PICK_MASK))
	var pointed:CharacterBody3D=hit.get("collider") as CharacterBody3D
	var id:=identity(pointed)
	if not id.is_empty() and id!=active_id and not selection_plan(id,false).is_empty():return id
	var best:=""
	var distance:float=INTERACT_REACH
	for other:String in state().rows:
		if other==active_id or selection_plan(other,false).is_empty():continue
		var b:=body(other)
		var d:float=world.player.global_position.distance_to(b.global_position)
		if d<distance:best=other;distance=d
	return best

func _wand_anchor(previous:CharacterBody3D)->Vector3:
	var g:Node=world.gameplay
	if not previous.is_on_floor():return Vector3.INF
	var id:String=g.inventory.physical_id("wand")
	var at:Vector3=previous.global_position
	var state:RefCounted=world.body_state_for(previous)
	# F6 old hand drops in place. Actual native capsule/item clearance
	# requires a small nearest nonoverlapping ground anchor beside its feet.
	for distance in [0.,.30,.42,.55,.72]:
		for i in 8:
			var angle:=TAU*float(i)/8.
			var p:Vector3=at+Vector3(cos(angle),0.,sin(angle))*float(distance)*state.physical_size
			var ray:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*.3,p-Vector3.UP*.5,1)
			var floor:Dictionary=world.get_world_3d().direct_space_state.intersect_ray(ray)
			if floor.is_empty():continue
			var anchor:Vector3=g.inventory.floor_anchor(id,floor.position,g.inventory.REACH)
			if anchor.is_finite():return anchor
	return Vector3.INF

func select_local(target_id:String,together:bool,home:=false)->bool:
	if not _quiet_local():return false
	var plan:=selection_plan(target_id,together,home)
	if plan.is_empty():return false
	var previous:=body(active_id);var target:=body(target_id)
	var g:Node=world.gameplay
	var cross_region:bool=(previous.global_position.x>20.)!=(target.global_position.x>20.)
	if cross_region and not home:return false
	if world.body_state_for(target)==null or world.body_state_for(previous)==null:return false
	var before:=state()
	for id:String in plan.state.rows:
		if id==ORIGINAL or before.rows[id]==plan.state.rows[id]:continue
		var subject:=body(id)
		if not _eligible(subject):return false
	var drop:=Vector3.INF
	if plan.requires_wand_drop:
		drop=_wand_anchor(previous)
		if not drop.is_finite():return false
	# All checks precede any mutation. The exact existing retained item
	# goes through the native custody path, never a cloned tool model.
	if target!=previous:
		g.cancel_pointer();g.magic_held=false;g.click_goal=Vector3.INF;g.click_run=false
		g.portals.player_transit.reset_flip();g.portals.player_transit.return_mouth.clear();g.portals.player_transit.reentry_armed=false
		g._retire_held()
		if plan.requires_wand_drop:g.inventory.commit_ground(g.inventory.physical_id("wand"),drop)
		world.body_state_for(previous).jump_queued=false
		world.body_state_for(previous).magic_jump_kind=-1
		world.body_state_for(previous).model_for(previous).set_held_eye_amount(0.)
		var rebound:bool=world.rebind_private_control(target)
		assert(rebound)
		active_id=target_id;world.reset_count+=1
		if cross_region:
			world.lake.arrive_via_portal(world.lake.cave if target.global_position.x>20. else world.lake.meadow)
			world._forward_region=world.stage
		g.self_hack.rebind_native()
		g.eyes.release(true)
		g.alchemy.configure_clock()
		world.jump_queued=false;world.magic_jump_kind=-1
		g.camera_runtime.return_to_luna()
		if cross_region:g.camera_runtime.region_reset()
	for id:String in plan.state.rows:
		var row:Dictionary=plan.state.rows[id]
		if id==ORIGINAL:
			original_ai=row.ai;original_source=row.source
		elif before.rows[id]!=row:
			var applied:bool=body(id).configure_control(row.ai,row.source)
			assert(applied)
	return true

func advance_passive_original(real_dt:float,pace:float):
	if not selection_enabled or active_id==ORIGINAL or pace<=0. or not is_instance_valid(original):return
	var b:=original
	if world.gameplay.direct_hack.dragging_subject(b):return
	var st:RefCounted=world.body_state_for(b)
	if st.passive_portal_in_transit:return
	var model:Node3D=st.model_for(b)
	var dt:=real_dt*pace
	var command:Dictionary=frame_for(b)
	var axis:Vector2=command.get("axis",Vector2.ZERO)
	var fallen:bool=st.window_slide.knockdown.active()
	var rooted:bool=b.has_meta("alchemy_rooted") or b.has_meta("alchemy_ice_active") or b.has_meta("alchemy_sink_active")
	if fallen or rooted:axis=Vector2.ZERO
	var stage:Node3D=world.lake.cave if b.position.x>20. else world.lake.meadow
	var wet:bool=stage.liquid_contact(b.position) if stage.has_method("liquid_contact") else stage.in_water(b.position)
	st.sprint=move_toward(st.sprint,1. if command.get("sprint",false) and axis.length_squared()>.001 else 0.,dt*5.5)
	var speed:float=st.speed*lerpf(1.,2.45/1.25,st.sprint)
	if wet:speed*=.58
	if b.has_meta("alchemy_energy_active"):speed*=2.
	if b.has_meta("alchemy_chill_active"):speed*=.5
	if b.has_meta("alchemy_titan_active"):speed*=.52
	# Preserve an in-flight size spring on the inactive native original.
	if absf(st.physical_size-st.size_goal)>=.001 or absf(st.size_velocity)>=.005:
		st.size_velocity+=(st.size_goal-st.physical_size)*175.*dt;st.size_velocity*=exp(-dt*15.)
		var next:float=clampf(st.physical_size+st.size_velocity*dt,.55,1.55)
		var capsule:=CapsuleShape3D.new();capsule.radius=.21*.70/1.05*next;capsule.height=1.42*.70/1.05*next
		var q:=PhysicsShapeQueryParameters3D.new();q.shape=capsule;q.transform=Transform3D(Basis.IDENTITY,b.global_position+Vector3.UP*(capsule.height*.5+.053));q.collision_mask=b.collision_mask;q.exclude=[b.get_rid()]
		if next<=st.physical_size or b.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty():
			st.physical_size=next
			var native:CollisionShape3D=st.collider_for(b);native.shape.radius=capsule.radius;native.shape.height=capsule.height;native.position.y=capsule.height*.5;model.scale=Vector3.ONE*.70*next
		else:st.size_goal=st.physical_size;st.size_velocity=0.
	st.portal_flight=maxf(0.,st.portal_flight-dt)
	st.window_slide.before_drive(b,dt);st.magnetic_slide.before_drive(b,dt)
	var planar:=Vector2(b.velocity.x,b.velocity.z)
	if st.portal_flight<=0.:planar=planar.move_toward(axis*speed,dt*(22. if not axis.is_zero_approx() else 29.))
	elif not axis.is_zero_approx():planar=planar.move_toward(axis*speed,dt*4.5)
	b.velocity.x=planar.x;b.velocity.z=planar.y
	if b.is_on_floor() and (st.portal_flight<=0. or b.velocity.y<=0.):
		b.velocity.y=4.10 if command.get("jump",false) and not fallen and not rooted else 0.
	else:b.velocity.y-=19.*st.gravity_scale*world.gameplay.gravity_for("AFFECTS_CREATURES")*dt
	st.window_slide.add_to_body(b);st.magnetic_slide.add_to_body(b)
	if rooted:b.velocity=Vector3.ZERO
	var previous:=b.global_position;var incoming:=b.velocity
	b.velocity*=pace;b.move_and_slide();b.velocity/=pace
	st.window_slide.after_sweep(b);st.magnetic_slide.after_sweep(b)
	if world.gameplay.portals.step_clone(b,previous,incoming):
		st.window_slide.clear(b,true);st.magnetic_slide.clear(b,true);return
	var velocity:Vector3=(b.global_position-previous)/maxf(dt,.001)
	var travel:=Vector2(velocity.x,velocity.z)
	if st.window_slide.knockdown.active():model.rotation.y=st.window_slide.knockdown.yaw
	elif travel.length()>.12:model.rotation.y=lerp_angle(model.rotation.y,atan2(travel.x,travel.y),1.-exp(-dt*12.))
	var moved:float=travel.length()*dt
	st.amount=move_toward(st.amount,clampf(moved/maxf(.001,dt*speed),0.,1.),dt*9.)
	if b.is_on_floor():st.phase=fposmod(st.phase+moved/(Model.Gait.cycle(st.sprint)*model.scale.x),1.)
	st.air=move_toward(st.air,0. if b.is_on_floor() else 1.,dt*11.)
	model.motion_pose(st.phase,st.amount,world.clock,st.sprint,st.air,clampf(b.velocity.y/4.10,-1.,1.),dt,velocity,b.is_on_floor())
	if st.window_slide.knockdown.active():model.present_knockdown(st.window_slide.knockdown)
	else:model.present_window_brace(st.window_slide.velocity)
	if fallen and not st.window_slide.knockdown.active():model.reset_motion()

# The canonical original is not a clone registry row. When passive it
# nevertheless travels through the same actual capsule/route pipeline.
func begin_original_route()->bool:
	if not selection_enabled or active_id==ORIGINAL or not is_instance_valid(original):return false
	var state:RefCounted=world.body_state_for(original)
	if state.passive_portal_in_transit:return false
	state.window_slide.clear(original,true);state.magnetic_slide.clear(original,true)
	state.body_history_epoch+=1;state.passive_portal_in_transit=true
	state.passive_portal_layer=original.collision_layer;state.passive_portal_mask=original.collision_mask
	original.collision_layer=0;original.collision_mask=0;original.velocity=Vector3.ZERO;original.hide()
	return true
func write_original_portal_size(value:float):
	var state:RefCounted=world.body_state_for(original)
	state.physical_size=value;state.size_goal=value;state.size_velocity=0.
	var collider:CollisionShape3D=state.collider_for(original)
	var shape:=collider.shape as CapsuleShape3D
	shape.radius=.21*.70/1.05*value;shape.height=1.42*.70/1.05*value
	collider.position.y=shape.height*.5;state.model_for(original).scale=Vector3.ONE*.70*value
func finish_original_route(at:Vector3,v:Vector3):
	var state:RefCounted=world.body_state_for(original)
	if not state.passive_portal_in_transit:return
	state.window_slide.clear(original,true);state.magnetic_slide.clear(original,true)
	original.global_position=at;original.velocity=v;original.reset_physics_interpolation()
	original.collision_layer=state.passive_portal_layer;original.collision_mask=state.passive_portal_mask
	state.passive_portal_in_transit=false;state.portal_flight=.34 if not v.is_zero_approx() else 0.
	state.model_for(original).reset_motion();original.show()
