extends Node3D
signal luna_jumped
signal magic_landed(kind:int,at:Vector3,size_value:float)
const Stage=preload("res://world/hybrid_stage.gd")
const LakeRuntime=preload("res://mechanics/lake_runtime.gd")
const Maple=preload("res://world/maple_organic.gd")
const Playtest=preload("res://mechanics/playtest_mechanics.gd")
const BASE_SCALE:=.70
const LunaModel=preload("res://luna/luna.gd")
const SHADOW=preload("res://world/shadow.gdshader")
const START_PIXEL:=Vector2(638,515)
const WALK:=1.25
const RUN:=2.45
const GRAVITY:=19.0
const JET_THRUST:=GRAVITY*(1080./620.) # preserve F6 thrust relative to baseline gravity
const HYBRID_ASCENT_LIMIT:=1.16
const JUMP:=4.10
const ACCEL:=22.
const STOP:=29.
var authored_maples_enabled:=true
var maples:Dictionary={}
var shell_host:Node
@export var developer_demo:=true
@export var meadow_cat_enabled:=false
var profile_staging:=false
var player_outside:=false
var stage:Node3D
var daylight:Node
var gameplay:Node3D
var temporal_realm:Node3D
var lake:Node3D
var camera:Camera3D
var player:CharacterBody3D
const LunaBodyRuntime=preload("res://mechanics/luna_body_runtime_3d.gd")
var canonical_luna:CharacterBody3D
var canonical_luna_state:=LunaBodyRuntime.new()
var girl:Node3D
var shadow:MeshInstance3D
var shadow_mat:ShaderMaterial
var contact_shadows_enabled:=true
var contact_shadow_renderer:Node3D
var fox_shadows:Dictionary={}
var clock:=0.
var phase:float:
	get:return active_luna_state().phase
	set(value):active_luna_state().phase=value
var amount:float:
	get:return active_luna_state().amount
	set(value):active_luna_state().amount=value
var sprint:float:
	get:return active_luna_state().sprint
	set(value):active_luna_state().sprint=value
var air:float:
	get:return active_luna_state().air
	set(value):active_luna_state().air=value
var start_pos:Vector3
var last_floor:float:
	get:return active_luna_state().last_floor
	set(value):active_luna_state().last_floor=value
var last_input:Vector2:
	get:return active_luna_state().last_input
	set(value):active_luna_state().last_input=value
var jump_queued:bool:
	get:return active_luna_state().jump_queued
	set(value):active_luna_state().jump_queued=value
# A history relocation cannot directly mutate CharacterBody floor cache.
# Reconcile on the next real native sweep, without inventing contact.
var history_contact_pending:int:
	get:return active_luna_state().history_contact_pending
	set(value):active_luna_state().history_contact_pending=value
var magic_jump_kind:int:
	get:return active_luna_state().magic_jump_kind
	set(value):active_luna_state().magic_jump_kind=value
var steps:int:
	get:return active_luna_state().steps
	set(value):active_luna_state().steps=value
var reset_count:=0
var physical_size:float:
	get:return active_luna_state().physical_size
	set(value):active_luna_state().physical_size=value
var portal_flight:float:
	get:return active_luna_state().portal_flight
	set(value):active_luna_state().portal_flight=value
const BodyWindowSlide=preload("res://mechanics/window_slide_3d.gd")
const BodyMagneticSlide=preload("res://mechanics/magnetic_slide_3d.gd")
var window_slide:BodyWindowSlide:
	get:return active_luna_state().window_slide
var magnetic_slide:BodyMagneticSlide:
	get:return active_luna_state().magnetic_slide
var size_goal:float:
	get:return active_luna_state().size_goal
	set(value):active_luna_state().size_goal=value
var size_velocity:float:
	get:return active_luna_state().size_velocity
	set(value):active_luna_state().size_velocity=value
var collider:CollisionShape3D
var view_ratio:=.86
var camera_ratio:=.86
var camera_pan:=Vector2.ZERO
const UnderlayerActorStyle=preload("res://rendering/underlayer_actor_style_3d.gd")
var _underlayer_actor_active:=false
var _underlayer_glow:ColorRect
var underlayer_data_stream:Node3D
var _underlayer_actor_refresh:=0.
func _refresh_underlayer_actors(dt:float,force:=false):
	if not is_instance_valid(stage):return
	var enabled:bool=stage.underlayer_visible
	if is_instance_valid(_underlayer_glow):_underlayer_glow.visible=enabled and not stage.projection_debug
	var changed:=enabled!=_underlayer_actor_active
	_underlayer_actor_refresh-=dt
	if not force and not changed and (not enabled or _underlayer_actor_refresh>0.):return
	_underlayer_actor_active=enabled;_underlayer_actor_refresh=.15
	UnderlayerActorStyle.apply(canonical_luna_state.model_for(canonical_luna),enabled)
	if is_instance_valid(gameplay):
		for body in gameplay.foxes.values():
			if is_instance_valid(body):UnderlayerActorStyle.apply(body.model,enabled)
	if is_instance_valid(lake):
		for copy in lake.clones.values():
			if is_instance_valid(copy):UnderlayerActorStyle.apply(copy.girl,enabled)
	for tree in maples.values():
		if is_instance_valid(tree):tree.set_underlayer_style(enabled)


func _ready():
	magic_landed.connect(_wind_magic_landed)
	magic_landed.connect(_element_magic_landed)
	_setup_actions()
	camera=Camera3D.new()
	camera.name="ReferenceCamera"
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=Stage.HEIGHT*camera_ratio
	camera.rotation=Vector3(-Stage.PITCH,0,0)
	camera.position=Stage.FOCUS+camera.basis.z*Stage.DISTANCE
	camera.near=.1
	camera.far=100.
	add_child(camera)
	camera.current=true
	stage=Stage.new()
	stage.name="HybridWorld"
	add_child(stage)
	stage.setup(camera)
	stage.set_art_variant(3)
	var glow_layer:=CanvasLayer.new();glow_layer.name="UnderlayerWorldGlow";glow_layer.layer=0;add_child(glow_layer)
	_underlayer_glow=ColorRect.new();_underlayer_glow.name="SharedNeonHalo";_underlayer_glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);_underlayer_glow.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var glow_material:=ShaderMaterial.new();glow_material.shader=preload("res://rendering/underlayer_glow_3d.gdshader");_underlayer_glow.material=glow_material;glow_layer.add_child(_underlayer_glow);_underlayer_glow.hide()
	underlayer_data_stream=preload("res://rendering/underlayer_data_stream_3d.gd").new();add_child(underlayer_data_stream);underlayer_data_stream.setup(self)
	player=CharacterBody3D.new()
	player.name="LunaBody"
	player.collision_layer=2
	player.collision_mask=1|4|8
	player.floor_snap_length=.15
	player.floor_max_angle=deg_to_rad(52.)
	player.safe_margin=.025
	add_child(player)
	collider=CollisionShape3D.new()
	collider.name="PhysicalBody"
	var capsule:=CapsuleShape3D.new()
	capsule.radius=.21*BASE_SCALE/1.05
	capsule.height=1.42*BASE_SCALE/1.05
	collider.shape=capsule
	collider.position.y=capsule.height*.5
	player.add_child(collider)
	girl=LunaModel.new()
	girl.name="Luna"
	girl.scale=Vector3.ONE*BASE_SCALE
	player.add_child(girl)
	canonical_luna=player
	var bound:=canonical_luna_state.bind_native(player,girl,collider)
	assert(bound)
	girl.rotation.y=.35
	shadow_mat=ShaderMaterial.new()
	shadow_mat.shader=SHADOW
	shadow=MeshInstance3D.new()
	shadow.name="ContactShadow"
	var q:=PlaneMesh.new()
	q.size=Vector2(1.05,.82)*BASE_SCALE/1.05
	shadow.mesh=q
	shadow.material_override=shadow_mat
	shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow)
	shadow.hide()
	start_pos=Stage.ground_point(START_PIXEL)+Vector3.UP*.10
	reset_player()
	gameplay=Playtest.new()
	add_child(gameplay)
	gameplay.setup(self)
	lake=LakeRuntime.new();add_child(lake);lake.setup(self)
	if authored_maples_enabled:
		for i in 2:
			var tree:=Maple.new();tree.variant=i;tree.entity_id=["MEADOWS_MAPLE_ROUND","MEADOWS_MAPLE_TIERED"][i]
			add_child(tree);tree.name=tree.entity_id;tree.global_position=Stage.ground_point([Vector2(350,525),Vector2(1060,380)][i]);tree.authored_position=tree.global_position;tree.set_clock_source(gameplay);maples[tree.entity_id]=tree
	daylight=preload("res://world/daylight_3d.gd").new();add_child(daylight);daylight.setup(self)
	contact_shadow_renderer=preload("res://rendering/contact_shadows_3d.gd").new();add_child(contact_shadow_renderer);contact_shadow_renderer.setup(self)
	temporal_realm=preload("res://mechanics/temporal_superposition_3d.gd").new();add_child(temporal_realm);temporal_realm.setup(self)

func active_luna_state()->LunaBodyRuntime:
	if is_instance_valid(player) and player!=canonical_luna and is_instance_valid(lake) and lake.control_foundation!=null and lake.control_foundation.selection_enabled:
		var state:RefCounted=body_state_for(player)
		if state!=null:return state as LunaBodyRuntime
		# Native body ownership cannot alias the canonical original even
		# if an external renderer loses the model or a custody receipt.
		var physical:RefCounted=player.body_state if "body_state" in player else null
		assert(physical!=null and physical.physical_identity(player),"selected native body identity lost")
		return physical as LunaBodyRuntime
	return canonical_luna_state
func rebind_private_control(subject:CharacterBody3D)->bool:
	if not is_instance_valid(lake) or lake.control_foundation==null or not lake.control_foundation.selection_enabled:return false
	var state:RefCounted=body_state_for(subject)
	if state==null:return false
	# The actual native body and its actual rig/capsule switch together.
	player=subject;girl=state.model_for(subject);collider=state.collider_for(subject)
	_forward_before=subject.global_position;_forward_region=stage
	return true
func body_state_for(subject:CharacterBody3D)->RefCounted:
	if subject==canonical_luna and canonical_luna_state.owns(subject):return canonical_luna_state
	if not is_instance_valid(subject) or not is_instance_valid(lake) or not "entity_id" in subject or lake.clones.get(subject.entity_id)!=subject or subject.get_parent()!=self:return null
	return subject.body_state if subject.body_state.owns(subject) else null

# Stable body classification for body-local effects. Ordinary prototype
# clones still use the established AI path until private control is enabled.
func hero_state_for(subject:Node)->RefCounted:
	if not subject is CharacterBody3D:return null
	if subject==canonical_luna:return body_state_for(subject)
	if not is_instance_valid(lake) or lake.control_foundation==null or not lake.control_foundation.selection_enabled:return null
	return body_state_for(subject)
func hero_identity(subject:Node)->String:
	if hero_state_for(subject)==null:return ""
	return "LUNA" if subject==canonical_luna else subject.entity_id
func hero_bodies()->Array:
	var rows:Array=[canonical_luna]
	if is_instance_valid(lake) and lake.control_foundation!=null and lake.control_foundation.selection_enabled:rows.append_array(lake.clones.values())
	return rows
func hero_in_transit(subject:Node)->bool:
	var local_state:RefCounted=hero_state_for(subject)
	if local_state==null:return true
	if subject==player:return player_outside or gameplay.portals.player_transit.active()
	return local_state.passive_portal_in_transit if subject==canonical_luna else subject.portal_in_transit
func hero_pick_mask(mask:int)->int:
	return mask|2 if player!=canonical_luna and hero_state_for(player)!=null else mask
func hero_pace(subject:Node)->float:
	return gameplay.world_clock.luna_scale() if subject==player else gameplay.world_clock.simulation_scale()*gameplay.alchemy.local_scale(subject)

func _element_magic_landed(kind:int,at:Vector3,size_value:float):
	if kind in [13,14,15]:
		_triad_jump_art(kind,at,size_value,true);return
	if kind not in [0,1,2]:return
	var effect:=preload("res://mechanics/element_landing_3d.gd").new()
	add_child(effect);effect.start_landing(kind,at,size_value)

func _triad_jump_art(kind:int,at:Vector3,s:float,landing:bool):
	var effect:=preload("res://mechanics/triad_jump_3d.gd").new()
	add_child(effect);effect.start(kind,at,s,self,landing)

func _wind_magic_landed(kind:int,at:Vector3,size_value:float):
	if kind!=3:return
	var swirl:=preload("res://mechanics/element_wind_3d.gd").new()
	add_child(swirl);swirl.start_landing(at,size_value)

func _setup_actions():
	var bindings:Dictionary={
		"walk_left":[KEY_A,KEY_LEFT],"walk_right":[KEY_D,KEY_RIGHT],
		"walk_forward":[KEY_W,KEY_UP],"walk_back":[KEY_S,KEY_DOWN],
		"sprint":[KEY_Z,KEY_META],"jump":[KEY_SPACE],"reset_meadow":[KEY_F7],
		"camera_wide":[KEY_1],"camera_close":[KEY_2]
	}
	for a:String in bindings:
		if not InputMap.has_action(a):InputMap.add_action(a)
		for code:Key in bindings[a]:
			var e:=InputEventKey.new()
			e.physical_keycode=code
			if not InputMap.action_has_event(a,e):InputMap.action_add_event(a,e)

func _can_fit_size(value:float)->bool:return _can_fit_hero_size(player,value)
func _can_fit_hero_size(subject:CharacterBody3D,value:float)->bool:
	if hero_state_for(subject)==null:return false
	var candidate:=CapsuleShape3D.new()
	candidate.radius=.21*value*BASE_SCALE/1.05
	candidate.height=1.42*value*BASE_SCALE/1.05
	var q:=PhysicsShapeQueryParameters3D.new()
	q.shape=candidate
	q.transform=Transform3D(Basis.IDENTITY,subject.global_position+Vector3.UP*(candidate.height*.5+.053))
	q.collision_mask=subject.collision_mask
	q.exclude=[subject.get_rid()]
	return subject.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty()

func set_body_size(value:float)->bool:
	if is_instance_valid(gameplay) and is_instance_valid(gameplay.luna_nap) and gameplay.luna_nap.active():return false
	if player.has_meta("alchemy_sink_active") or not is_finite(value) or value<.55 or value>1.55:return false
	if value>physical_size and not _can_fit_size(value):return false
	size_goal=value
	return true

func _write_body_size(value:float):
	physical_size=value
	girl.scale=Vector3.ONE*(BASE_SCALE*value)
	var capsule:=collider.shape as CapsuleShape3D
	capsule.radius=.21*value*BASE_SCALE/1.05
	capsule.height=1.42*value*BASE_SCALE/1.05
	collider.position.y=capsule.height*.5

func _step_body_size(dt:float):
	if is_instance_valid(gameplay) and is_instance_valid(gameplay.luna_nap) and gameplay.luna_nap.active():return
	if absf(physical_size-size_goal)<.001 and absf(size_velocity)<.005:
		if physical_size!=size_goal:_write_body_size(size_goal)
		size_velocity=0.
		return
	size_velocity+=(size_goal-physical_size)*175.*dt
	size_velocity*=exp(-dt*15.)
	var next:=clampf(physical_size+size_velocity*dt,.55,1.55)
	if next<=physical_size or _can_fit_size(next):_write_body_size(next)
	else:
		# Do not let the delightful overshoot expand through an actual wall.
		size_velocity=0.
		if size_goal<=physical_size or _can_fit_size(size_goal):_write_body_size(size_goal)
		else:size_goal=physical_size

func set_fabric_color(value:Color,strength:float):
	var material:ShaderMaterial=girl.rig.get_node("body").material_override
	material.set_shader_parameter("fabric_tint",value)
	material.set_shader_parameter("recolor_strength",clampf(strength,0.,1.))
	if player!=canonical_luna and hero_state_for(player)!=null:
		player.visual_color=value;player.color_strength=clampf(strength,0.,1.)

func reset_player():
	history_contact_pending=-1
	if is_instance_valid(gameplay):
		if is_instance_valid(gameplay.luna_nap):gameplay.luna_nap.interrupt("RESET")
		if is_instance_valid(gameplay.alchemy) and is_instance_valid(gameplay.alchemy.sink):gameplay.alchemy.sink.clear_body(player,true)
		if is_instance_valid(gameplay.hand_carry):gameplay.hand_carry.force_detach()
		if is_instance_valid(gameplay.ride):gameplay.ride.force_detach()
		gameplay.portals.player_transit.cancel();gameplay.portals.player_transit.reset_flip()
	window_slide.clear(player,true);magnetic_slide.clear(player,true)
	player.position=start_pos
	player.velocity=Vector3.ZERO
	portal_flight=0.
	amount=0.
	air=0.
	phase=0.
	sprint=0.
	last_floor=0.
	last_input=Vector2.ZERO
	jump_queued=false
	magic_jump_kind=-1
	reset_count+=1
	if is_instance_valid(girl):
		reset_visual_motion()

func reset_visual_motion():
	girl.rotation.y=.35
	girl.reset_motion()

func _unhandled_key_input(e:InputEvent):
	if is_instance_valid(temporal_realm) and temporal_realm.busy():
		if temporal_realm.route_input(e):get_viewport().set_input_as_handled()
		return
	if is_instance_valid(gameplay) and is_instance_valid(gameplay.luna_nap) and gameplay.luna_nap.route(e):get_viewport().set_input_as_handled();return
	if is_instance_valid(gameplay) and is_instance_valid(gameplay.time_forward) and gameplay.time_forward.active():get_viewport().set_input_as_handled();return
	if player_outside:return
	if is_instance_valid(gameplay) and is_instance_valid(gameplay.phantom_wand) and gameplay.phantom_wand.route(e):get_viewport().set_input_as_handled();return
	if is_instance_valid(gameplay) and is_instance_valid(gameplay.camera_runtime) and gameplay.camera_runtime.released_luna:return
	if is_instance_valid(gameplay) and is_instance_valid(gameplay.door_runtime) and gameplay.door_runtime.busy():get_viewport().set_input_as_handled();return
	if is_instance_valid(gameplay) and gameplay.modal():return
	if window_slide.knockdown.active():return
	if e.is_action_pressed("jump") and not e.is_echo():jump_queued=true
	if e.is_action_pressed("reset_meadow") and not e.is_echo():reset_player()
	if e.is_action_pressed("camera_wide") and not e.is_echo():view_ratio=.86
	if e.is_action_pressed("camera_close") and not e.is_echo():view_ratio=.72
	if e.keycode==KEY_F8 and e.pressed and not e.echo:
		if e.shift_pressed and stage.underlayer_visible and is_instance_valid(underlayer_data_stream):
			underlayer_data_stream.toggle()
		else:
			stage.set_underlayer(not stage.underlayer_visible)
			_refresh_underlayer_actors(0.,true)
	if e.keycode==KEY_F9 and e.pressed and not e.echo:stage.cycle_art()
	if e.keycode==KEY_F10 and e.pressed and not e.echo:contact_shadows_enabled=not contact_shadows_enabled
	if e.keycode==KEY_F11 and e.pressed and not e.echo:gameplay.cycle_fox_face()
	if e.keycode==KEY_F12 and e.pressed and not e.echo:gameplay.cycle_fox_body()

func _unhandled_input(e:InputEvent):
	if is_instance_valid(temporal_realm) and temporal_realm.busy():
		if temporal_realm.route_input(e):get_viewport().set_input_as_handled()
		return
	if is_instance_valid(gameplay) and is_instance_valid(gameplay.luna_nap) and gameplay.luna_nap.route(e):get_viewport().set_input_as_handled();return
	if profile_staging:return
	if player_outside:return
	if is_instance_valid(gameplay) and gameplay.portals.player_transit.active():
		if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode==KEY_X:gameplay.portals.clear_pair()
		get_viewport().set_input_as_handled();return
	if is_instance_valid(gameplay) and gameplay.handle_input(e):get_viewport().set_input_as_handled()

var _forward_before:=Vector3.ZERO
var _forward_region:Node3D
func _physics_process(real_dt:float):
	if is_instance_valid(lake) and lake.control_foundation!=null:lake.control_foundation.begin_tick()
	if not is_instance_valid(player):return
	if is_instance_valid(temporal_realm):
		if temporal_realm.escaping():temporal_realm.tick_escape(real_dt);return
		if is_instance_valid(temporal_realm.realm) and temporal_realm.realm.active:temporal_realm.realm.tick(real_dt);return
		# F6 escape intent precedes all world-clock advancement on that tick.
		if gameplay.world_clock.superposition_active() and gameplay.world_clock.affects_luna and not profile_staging:
			var intention:=Input.get_vector("walk_left","walk_right","walk_forward","walk_back")
			if intention.length_squared()<.04 and gameplay.click_goal.is_finite() and gameplay.eyes_open():
				var d:Vector3=gameplay.click_goal-player.global_position
				if Vector2(d.x,d.z).length()>.09:intention=Vector2(d.x,d.z).normalized()
			if temporal_realm.try_escape(intention):return
	var pace:=1.
	_forward_before=player.global_position;_forward_region=stage
	if is_instance_valid(gameplay):
		gameplay.begin_world_tick(real_dt)
		pace=gameplay.world_clock.luna_scale()
	var dt:=real_dt*pace
	steps+=1
	clock+=gameplay.world_clock.idle_visual_delta(real_dt,dt) if is_instance_valid(gameplay) else dt
	if is_instance_valid(temporal_realm):temporal_realm.sample(real_dt)
	if player_outside:
		if player.has_meta("alchemy_jet_thrust"):player.remove_meta("alchemy_jet_thrust")
		_finish_outside_world(real_dt);return
	if is_instance_valid(gameplay) and is_instance_valid(gameplay.door_runtime) and gameplay.door_runtime.busy():
		window_slide.clear(player,true);magnetic_slide.clear(player,true)
		if player.has_meta("alchemy_jet_thrust"):player.remove_meta("alchemy_jet_thrust")
		gameplay.door_runtime.advance(real_dt)
		_finish_frame(real_dt)
		return
	if is_instance_valid(gameplay) and gameplay.portals.player_transit.active():
		window_slide.clear(player,true);magnetic_slide.clear(player,true)
		if player.has_meta("alchemy_jet_thrust"):player.remove_meta("alchemy_jet_thrust")
		gameplay.portals.player_transit.advance(real_dt)
		jump_queued=false;magic_jump_kind=-1
		_finish_frame(real_dt)
		return
	# Existing in-flight portal/door transactions above own their real-time
	# completion. Afterward STOP holds every ordinary player sweep/pose.
	if pace<=0.:
		jump_queued=false
		_finish_frame(real_dt);return
	if is_instance_valid(gameplay) and is_instance_valid(gameplay.ride) and gameplay.ride.busy():
		window_slide.clear(player,true);magnetic_slide.clear(player,true)
		if player.has_meta("alchemy_jet_thrust"):player.remove_meta("alchemy_jet_thrust")
		gameplay.ride.advance(dt,real_dt)
		_finish_frame(real_dt)
		return
	if is_instance_valid(gameplay) and is_instance_valid(gameplay.direct_hack) and gameplay.direct_hack.dragging_player():
		if player.has_meta("alchemy_jet_thrust"):player.remove_meta("alchemy_jet_thrust")
		window_slide.clear(player,true);magnetic_slide.clear(player,true)
		player.velocity=Vector3.ZERO;jump_queued=false
		_finish_frame(real_dt)
		return
	if player.has_meta("alchemy_sink_active"):
		player.velocity=Vector3.ZERO;jump_queued=false;magic_jump_kind=-1
		_finish_frame(real_dt);return
	_step_body_size(dt)
	var fallen_before:=window_slide.knockdown.active()
	var input:=Vector2.ZERO if profile_staging else Input.get_vector("walk_left","walk_right","walk_forward","walk_back")
	if is_instance_valid(gameplay):input=gameplay.input_direction(input,dt)
	if is_instance_valid(gameplay) and is_instance_valid(gameplay.hand_carry):input=gameplay.hand_carry.filter_direction(input,dt)
	# Feed the same real, filtered movement and jump edge to eligible bodies
	# before actor-local root/knockdown suppresses its own motion. In the
	# shipping runtime this opt-in foundation is not installed.
	if is_instance_valid(lake) and lake.control_foundation!=null:
		var shared_run:bool=Input.is_action_pressed("sprint") or (is_instance_valid(gameplay) and gameplay.click_run)
		lake.control_foundation.capture(input,jump_queued,shared_run)
	var rooted:=player.has_meta("alchemy_rooted")
	var ice_statue:=player.has_meta("alchemy_ice_active")
	var napping:bool=is_instance_valid(gameplay) and is_instance_valid(gameplay.luna_nap) and gameplay.luna_nap.active()
	if fallen_before or rooted or ice_statue or napping:input=Vector2.ZERO;jump_queued=false
	if (rooted or ice_statue) and is_instance_valid(gameplay):gameplay.click_goal=Vector3.INF;gameplay.click_run=false
	last_input=input
	var dir:=Vector3(input.x,0,input.y)
	var active:=input.length_squared()>.001
	var wants_run:bool=not profile_staging and not (is_instance_valid(gameplay) and is_instance_valid(gameplay.time_forward) and gameplay.time_forward.active()) and (Input.is_action_pressed("sprint") or (is_instance_valid(gameplay) and gameplay.click_run))
	if is_instance_valid(gameplay) and is_instance_valid(gameplay.camera_runtime) and gameplay.camera_runtime.released_luna:wants_run=false;jump_queued=false
	sprint=move_toward(sprint,1. if active and wants_run else 0.,dt*5.5)
	var base_speed:float=gameplay.luna_speed if is_instance_valid(gameplay) else WALK
	if player.has_meta("alchemy_energy_active"):base_speed*=2.
	if player.has_meta("alchemy_chill_active"):base_speed*=.5
	if player.has_meta("alchemy_titan_active"):base_speed*=.52
	var speed:=lerpf(base_speed,base_speed*(RUN/WALK),sprint)
	if (stage.liquid_contact(player.position) if stage.has_method("liquid_contact") else stage.in_water(player.position)):speed*=.58
	portal_flight=maxf(0.,portal_flight-dt)
	window_slide.before_drive(player,dt);magnetic_slide.before_drive(player,dt)
	var planar:=Vector2(player.velocity.x,player.velocity.z)
	var vaulting:=portal_flight>0. and (not player.is_on_floor() or player.velocity.y>.1)
	if vaulting:
		# A player may steer a little, but the launch cannot be erased by
		# ordinary ground friction while Luna is still in the air.
		if active:planar=planar.move_toward(input*speed,dt*4.5)
	else:planar=planar.move_toward(input*speed,dt*(ACCEL if active else STOP))
	player.velocity.x=planar.x
	player.velocity.z=planar.y
	var history_contact:=history_contact_pending
	history_contact_pending=-1
	if history_contact==1 and not player.is_on_floor():player.apply_floor_snap()
	var was_on_floor:=player.is_on_floor() and history_contact!=0
	if magic_jump_kind>=0 and (not is_instance_valid(gameplay) or not gameplay.magic_held or gameplay.active_tool!="wand" or gameplay.spell!=magic_jump_kind):
		magic_jump_kind=-1
	var jet:bool=player.has_meta("alchemy_jet_active") and not profile_staging and not (is_instance_valid(gameplay) and is_instance_valid(gameplay.time_forward) and gameplay.time_forward.active()) and Input.is_action_pressed("jump") and not rooted and not ice_statue and not fallen_before and not gameplay.modal() and not gameplay.camera_runtime.released_luna and not gameplay.hand_carry.busy() and not (stage.liquid_contact(player.position) if stage.has_method("liquid_contact") else stage.in_water(player.position))
	if jet:player.set_meta("alchemy_jet_thrust",true)
	elif player.has_meta("alchemy_jet_thrust"):player.remove_meta("alchemy_jet_thrust")
	var glide:bool=not jet and (player.has_meta("alchemy_glide_active") or player.has_meta("alchemy_ghost_flight")) and not rooted and not ice_statue and not fallen_before and not (stage.liquid_contact(player.position) if stage.has_method("liquid_contact") else stage.in_water(player.position)) and not gameplay.hand_carry.busy()
	var glide_lift:bool=player.has_meta("alchemy_glide_lift")
	if glide_lift:player.remove_meta("alchemy_glide_lift")
	if was_on_floor and (portal_flight<=0. or player.velocity.y<=0.):
		player.velocity.y=0.
		if glide and glide_lift and not jump_queued:player.velocity.y=JUMP*(90./295.)
		if jet and not jump_queued:
			var g:float=gameplay.gravity_for("AFFECTS_LUNA")*gameplay.luna_gravity
			player.velocity.y=maxf(0.,(JET_THRUST-GRAVITY*g)*dt)
		if jump_queued:
			player.velocity.y=JUMP
			luna_jumped.emit()
			magic_jump_kind=gameplay.spell if is_instance_valid(gameplay) and gameplay.magic_held and gameplay.active_tool=="wand" and gameplay.spell in [0,1,2,3,12,13,14,15] else -1
			if magic_jump_kind in [13,14,15]:_triad_jump_art(magic_jump_kind,player.global_position,physical_size,false)
	else:
		var g:float=gameplay.gravity_for("AFFECTS_LUNA")*gameplay.luna_gravity if is_instance_valid(gameplay) else 1.
		var vertical_accel:float=-GRAVITY*g
		if jet:vertical_accel+=JET_THRUST
		elif glide:vertical_accel=vertical_accel*.24-player.velocity.y*4.
		player.velocity.y+=vertical_accel*dt
		# Hybrid presentation does not support a character leaving the image's physical layer.
		if player.position.y>HYBRID_ASCENT_LIMIT and player.velocity.y>0. and portal_flight<=0.:player.velocity.y=0.
	if jet and player.velocity.y>0. and portal_flight<=0.:player.velocity.y=minf(player.velocity.y,maxf(0.,(HYBRID_ASCENT_LIMIT-player.position.y)/maxf(dt,.00001)))
	jump_queued=false
	if is_instance_valid(gameplay):player.velocity=gameplay.reverse_pull_motion(player.velocity,dt)
	window_slide.add_to_body(player)
	if rooted or ice_statue:magnetic_slide.clear(player,true)
	else:magnetic_slide.add_to_body(player)
	if rooted:player.velocity.x=0.;player.velocity.z=0.
	var prev:=player.position
	var incoming:=player.velocity
	# CharacterBody's sweep integrates the real solver delta. Keep canonical
	# velocities in simulation seconds so a pace change never adds momentum,
	# and portals continue to transform the canonical incoming vector.
	player.velocity*=pace
	var previous_snap:=player.floor_snap_length
	if history_contact==0:player.floor_snap_length=0.
	player.move_and_slide()
	if history_contact==0:player.floor_snap_length=previous_snap
	player.velocity/=pace
	window_slide.after_sweep(player);magnetic_slide.after_sweep(player)
	var teleported:bool=is_instance_valid(gameplay) and gameplay.portals.step_player(prev,incoming)
	if is_instance_valid(gameplay):gameplay.reverse_pull_after_move(teleported)
	if teleported:
		window_slide.clear(player,true);magnetic_slide.clear(player,true)
		magic_jump_kind=-1
		_finish_frame(real_dt)
		return
	if is_instance_valid(shell_host) and shell_host.frame_runtime.check_crossing(prev):
		if player_outside:_finish_outside_world(real_dt)
		else:_finish_frame(real_dt)
		return
	if not was_on_floor and player.is_on_floor() and magic_jump_kind>=0:
		magic_landed.emit(magic_jump_kind,player.global_position,physical_size)
		magic_jump_kind=-1
	if player.position.y<-3.:
		reset_player()
		return
	var real_velocity:Vector3=player.velocity if teleported else (player.position-prev)/maxf(.001,dt)
	var travel:=Vector2(real_velocity.x,real_velocity.z)
	if ice_statue:pass
	elif napping:pass # nap owns presentation yaw
	elif window_slide.knockdown.active():girl.rotation.y=window_slide.knockdown.yaw
	elif travel.length()>.12:
		# The BODY follows the physical travel direction. A mild neck
		# turn preserves the expressive 3/4 face without lateral skating.
		var yaw:=atan2(travel.x,travel.y)
		girl.rotation.y=lerp_angle(girl.rotation.y,yaw,1.-exp(-dt*12.))
	elif is_instance_valid(gameplay) and gameplay.active_tool=="portal-gun" and gameplay.portals._aim_active() and not gameplay.portals.aimed.is_empty():
		var aim:Vector3=gameplay.portals.aimed.center-player.position
		if Vector2(aim.x,aim.z).length()>.15:
			girl.rotation.y=lerp_angle(girl.rotation.y,atan2(aim.x,aim.z),1.-exp(-dt*12.))
	elif is_instance_valid(gameplay) and gameplay.active_tool=="wand" and (gameplay.magic_held or gameplay.cast_button or gameplay.pending_spell>=0 or gameplay.tool_show>0.) and not gameplay.modal():
		var target:Vector3=gameplay.pending_aim if gameplay.pending_spell>=0 else gameplay.spell_aim(gameplay.mouse_pos) if (gameplay.magic_held or gameplay.cast_button) else gameplay.tool_aim
		var aim:=target-player.position
		if Vector2(aim.x,aim.z).length()>.15:
			girl.rotation.y=lerp_angle(girl.rotation.y,atan2(aim.x,aim.z),1.-exp(-dt*12.))
	var moved:=Vector2(player.position.x-prev.x,player.position.z-prev.z).length()
	var effect:=clampf(moved/maxf(.001,dt*speed),0.,1.)
	amount=move_toward(amount,effect,dt*9.)
	var cycle:=LunaModel.Gait.cycle(sprint)*girl.scale.x
	if player.is_on_floor():phase=fposmod(phase+moved/cycle,1.)
	air=move_toward(air,0. if player.is_on_floor() else 1.,dt*11.)
	var rising:=clampf(player.velocity.y/JUMP,-1.,1.)
	if not ice_statue:
		girl.motion_pose(phase,amount,clock,sprint,air,rising,dt,real_velocity,player.is_on_floor())
		if window_slide.knockdown.active():girl.present_knockdown(window_slide.knockdown)
		elif not napping:girl.present_window_brace(window_slide.velocity)
		if fallen_before and not window_slide.knockdown.active():girl.reset_motion()
	if is_instance_valid(gameplay):gameplay.portals.player_transit.update_flight(dt)
	_finish_frame(real_dt)

func _finish_outside_world(dt:float):
	# The real actor is parked exactly once; its same visual is on the
	# desktop. Ambient world and independent bodies continue normally.
	shadow.hide();gameplay.tick(dt);_update_fox_shadows()
	stage.set_water_contact(player.position,physical_size*BASE_SCALE)
	stage.animate(gameplay.world_clock.world_seconds)
	if is_instance_valid(lake):lake.tick(dt,gameplay.world_clock.simulation_scale())
	if is_instance_valid(daylight):daylight.present(dt)
	gameplay.world_history.observe()

func _finish_frame(dt:float):
	if is_instance_valid(gameplay):
		if gameplay.world_clock.luna_scale()>0.:gameplay.pose_tool(dt)
		gameplay.tick(dt)
	var ray:=PhysicsRayQueryParameters3D.create(player.position+Vector3.UP*.21,player.position-Vector3.UP*6.,1)
	ray.exclude=[player.get_rid()]
	var contact:=get_world_3d().direct_space_state.intersect_ray(ray)
	if not contact.is_empty():last_floor=contact.position.y
	_update_fox_shadows()
	stage.set_water_contact(player.position,physical_size*BASE_SCALE)
	stage.animate(gameplay.world_clock.world_seconds if is_instance_valid(gameplay) else clock)
	if is_instance_valid(lake):lake.tick(dt,gameplay.world_clock.simulation_scale() if is_instance_valid(gameplay) else 1.)
	if is_instance_valid(daylight):daylight.present(dt)
	if is_instance_valid(gameplay):
		if is_instance_valid(gameplay.time_forward):gameplay.time_forward.finish_tick(dt,_forward_before,_forward_region)
		gameplay.world_history.observe()
	_refresh_underlayer_actors(dt)
	_update_camera(dt)

func _update_fox_shadows():
	if is_instance_valid(contact_shadow_renderer):contact_shadow_renderer.update()

func _update_camera(dt:float):
	if is_instance_valid(gameplay) and is_instance_valid(gameplay.direct_hack):gameplay.direct_hack.restore_secret_camera(camera)
	var runtime:Node=gameplay.camera_runtime if is_instance_valid(gameplay) else null
	var subject:Node3D=player
	var subject_size:=physical_size
	if is_instance_valid(runtime):
		var locked:bool=runtime.apply_lock()
		runtime.present(dt)
		if locked:
			if is_instance_valid(gameplay.direct_hack):gameplay.direct_hack.apply_secret_focus(camera,dt)
			return
		subject=runtime.subject()
		subject_size=runtime.size_of(subject)
	var observed:Vector3=subject.global_position
	if is_instance_valid(runtime) and runtime.allows_phantom_focus() and "phantom_wand" in gameplay:
		var phantom:Node=gameplay.get("phantom_wand")
		if is_instance_valid(phantom) and phantom.active():observed=phantom.point
	if is_instance_valid(lake) and lake.inside:
		if is_instance_valid(runtime):runtime.lake_follow(dt,subject,observed)
		else:
			camera.size=Stage.HEIGHT
			camera.position=lake.cave.FOCUS+camera.basis.z*Stage.DISTANCE
		if is_instance_valid(gameplay) and is_instance_valid(gameplay.direct_hack):gameplay.direct_hack.apply_secret_focus(camera,dt)
		return
	# Framing uses the spatial stage bounds, not a cropped backdrop.
	camera_ratio=move_toward(camera_ratio,view_ratio,dt*.72)
	var centre:=observed+Vector3.UP*(.85 if subject==player else .43*subject_size)
	var ref:=Vector2(centre.x,centre.z*Stage.S-(centre.y-Stage.FOCUS.y)*Stage.C)/Stage.UNIT
	var foot:=Vector2(observed.x,observed.z*Stage.S-(observed.y-Stage.FOCUS.y)*Stage.C)/Stage.UNIT
	var half:Vector2=Stage.VIEW*.5*camera_ratio
	var art_bounds:Rect2=Rect2(Vector2.ZERO,Stage.VIEW) if stage.adapted_art and not stage.underlayer_visible else Stage.ART_BOUNDS
	var low:Vector2=art_bounds.position-Stage.VIEW*.5+half
	var high:Vector2=art_bounds.end-Stage.VIEW*.5-half
	# The normal wide composition stays still. At a real elevated ledge
	# or a jump near an edge, frame the entire body using the approved
	# camera reserve. The close camera follows within the same bounds.
	var room:=Vector2(72.,190.)*subject_size
	var need_low:=Vector2(foot.x+room.x-half.x,foot.y+25.-half.y)
	var need_high:=Vector2(foot.x-room.x+half.x,foot.y-room.y+half.y)
	var desired:=ref if subject!=player else Vector2.ZERO.lerp(ref,(1.-smoothstep(.72,1.,camera_ratio)))
	var target:=desired.clamp(need_low,need_high).clamp(low,high)
	camera_pan=camera_pan.lerp(target,1.-exp(-dt*9.)).clamp(need_low,need_high).clamp(low,high)
	if camera_pan.length()<.05 and target.is_zero_approx():camera_pan=Vector2.ZERO
	camera.size=Stage.HEIGHT*camera_ratio
	camera.position=Stage.FOCUS+camera.basis.z*Stage.DISTANCE+(Vector3.RIGHT*camera_pan.x-Vector3(0,Stage.C,-Stage.S)*camera_pan.y)*Stage.UNIT
	if is_instance_valid(gameplay) and is_instance_valid(gameplay.direct_hack):gameplay.direct_hack.apply_secret_focus(camera,dt)


func external_camera_observes(bounds:AABB)->bool:
	return is_instance_valid(gameplay) and is_instance_valid(gameplay.camera_runtime) and gameplay.camera_runtime.observes_bounds(bounds)

