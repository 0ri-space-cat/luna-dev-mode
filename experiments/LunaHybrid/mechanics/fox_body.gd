extends RigidBody3D
## 3D counterpart of a Meadows registered fox. Shared schema/normalizer,
## real rigid mass, world collision, material bounce and artificial-intelligence
## force; the model animates measured displacement instead of moving a sprite.
const Creature=preload("res://fauna/creature.gd")
const Fox = preload("res://fox/fox.gd")
const Cat=preload("res://cat/sdf_cat.gd")
const Params = preload("res://scripts/skeleton/entity_parameters_2d.gd")
const Record = preload("res://scripts/core/entity_record.gd")
const BurnSmoke=preload("res://mechanics/fauna_burn_smoke.gd")
const BASE_RADIUS:=.245
const BASE_HEIGHT:=.77
const BASE_SCALE:=.82
const COLOR_ORIGINAL:=Color("#ffdba8")
var entity_id:="MEADOWS_FOX"
var species:="fox"
var species_label:="Лиса"
var original_color:=COLOR_ORIGINAL
var brain:Node3D
var model:Node3D
var record:RefCounted
var parameters:=Params.new()
var collider:CollisionShape3D
var size_current:=1.
var size_goal:=1.
var size_velocity:=0.
var stored:=false

# Independent temporary capture lease. Not a stored/capsule or portal body.
var vortex_captured:=false
var _vortex_layer:=0
var _vortex_mask:=0
func can_vortex_capture()->bool:
	return collision_ready and visible and not vortex_captured and not stored and not held and not hand_carried and not mounted and not portal_pending() and not freeze and not in_stasis() and not earth_encased and grounded and hp>0 and bool(record.get_parameter("alive")) and record.get_parameter("control_source")=="NONE" and not has_meta("alchemy_sink_active") and not has_meta("alchemy_rooted") and not has_meta("flora_rooted") and not has_meta("water_bubble") and not has_meta("alchemy_ghost_active")
func begin_vortex_capture()->bool:
	if not can_vortex_capture():return false
	local_history_epoch+=1
	vortex_captured=true
	_vortex_layer=collision_layer;_vortex_mask=collision_mask
	StopMotion.discard(self)
	window_brace=Vector3.ZERO;window_knockdown.clear()
	linear_velocity=Vector3.ZERO;angular_velocity=Vector3.ZERO
	freeze=true;collision_layer=0;collision_mask=0;hide()
	return true
func release_vortex_capture()->bool:
	if not vortex_captured or time_pace<=0. or not can_place(global_position,size_current):return false
	# Exact capsule occupancy by another body, including a low obstruction;
	# the standard placement query additionally checks static terrain.
	var q:=PhysicsShapeQueryParameters3D.new()
	q.shape=collider.shape;q.transform=collider.global_transform
	q.collision_mask=2|4|8;q.exclude=[get_rid()]
	if not get_world_3d().direct_space_state.intersect_shape(q,1).is_empty():return false
	local_history_epoch+=1
	vortex_captured=false
	collision_layer=_vortex_layer;collision_mask=_vortex_mask
	freeze=false
	StopMotion.discard(self)
	linear_velocity=Vector3.ZERO;angular_velocity=Vector3.ZERO
	previous=global_position
	show();model.reset_motion();sleeping=false
	return true


var held:=false
var hand_carried:=false
var hand_yaw:=0.
var mounted:=false
var hp:=100
var comic_nudge_grace:=0.
var window_brace:=Vector3.ZERO
var window_knockdown:=preload("res://mechanics/window_knockdown_3d.gd").new()
var frozen:=0.
var earth_encased:=false
func begin_earth_encase()->bool:
	if vortex_captured:return false
	if earth_encased or stored or held or portal_pending() or freeze or in_stasis() or not grounded or not bool(record.get_parameter("alive")):return false
	window_knockdown.clear();window_brace=Vector3.ZERO;model.reset_motion()
	earth_encased=true;local_history_epoch+=1;freeze=true;linear_velocity=Vector3.ZERO;angular_velocity=Vector3.ZERO
	return true
func end_earth_encase():
	if not earth_encased:return
	earth_encased=false;local_history_epoch+=1
	if not stored and not portal_pending() and not in_stasis():freeze=false;sleeping=false;linear_velocity=Vector3.ZERO;angular_velocity=Vector3.ZERO
const WIND_SPIN_SECONDS:=.76
var wind_spin_elapsed:=WIND_SPIN_SECONDS
var wind_spin_base:=0.
var wind_spin_axis:=Vector3.RIGHT
var burned:=0.
var burn_smoke:Node3D
var joy_fx:Node3D
const JOY_SECONDS:=1.65
var burn_clock:=0.
var phase:=0.
var phase_time:=0.
var previous:=Vector3.ZERO
var illusion_goal:=Vector3.INF
var music_goal:=Vector3.INF
var music_sleep_remaining:=0.
var voluntary_nap_remaining:=0.
# A reversible suspension is an ALIVE parameter lease, not magic stasis.
var life_suspended_remaining:=0.
var wander_dir:=Vector3.ZERO
var wander_timer:=0.
var pursuit=preload("res://mechanics/fauna_pursuit_3d.gd").new()
var paint_color:=COLOR_ORIGINAL
var remote_hue:=-1.
var color_from:=COLOR_ORIGINAL
var color_progress:=1.
var rain_fx:Node
var gravity_multiplier:=1.
# Real-space velocity = canonical simulation velocity times the local rate.
const StopMotion=preload("res://mechanics/hourglass_stop_motion_3d.gd")
var time_pace:=1.
var _base_linear_damp:=1.6
var _base_angular_damp:=5.0
var grounded:=false
var rng:=RandomNumberGenerator.new()
var collision_ready:=false
var local_history_epoch:=0
var magic_stasis_remaining:=0.
var stasis_velocity:=Vector3.ZERO
var stasis_angular_velocity:=Vector3.ZERO
var _stasis_release_pending:=false
func in_stasis()->bool:return magic_stasis_remaining>0. or _stasis_release_pending
func begin_magic_stasis(seconds:float)->bool:
	if vortex_captured:return false
	if time_pace<=0. or has_meta("alchemy_sink_active") or has_meta("alchemy_ghost_active") or in_stasis() or stored or portal_pending() or held or freeze or not bool(record.get_parameter("alive")) or not is_finite(seconds) or seconds<1. or seconds>5.:return false
	stasis_velocity=sim_velocity();stasis_angular_velocity=sim_angular_velocity()
	magic_stasis_remaining=seconds;freeze=true
	linear_velocity=Vector3.ZERO;angular_velocity=Vector3.ZERO
	return true
func end_magic_stasis():
	if magic_stasis_remaining<=0.:return
	magic_stasis_remaining=0.;_stasis_release_pending=true;freeze=false;sleeping=false
	linear_velocity=stasis_velocity*time_pace;angular_velocity=stasis_angular_velocity*time_pace
var _portal_pending:Dictionary={}
var _local_pending:=Vector3.INF
var _world_restore_pending:Dictionary={}
var _portal_grace:=0.
var portal_in_transit:=false
var _portal_layer:=4
var _portal_mask:=1|2|4|8
func setup(id:String,target:Node3D,overrides:Dictionary={},kind:="fox"):
	species=kind
	species_label={"fox":"Лиса","turtle":"Черепаха","axolotl":"Аксолотль","cat":"Котик"}.get(kind,"Лиса")
	original_color={"fox":COLOR_ORIGINAL,"turtle":Creature.TURTLE,"axolotl":Creature.AXO,"cat":Cat.ORIGINAL}.get(kind,COLOR_ORIGINAL)
	paint_color=original_color;color_from=original_color
	entity_id=id
	brain=target
	pursuit.setup(self)
	var defaults:Dictionary={"alive":true,"ai_enabled":true,"behavior_mode":"WANDER","speed":1.25,"mass":1.,"size":1.,"gravity_scale":1.,"max_health":100,"health":100,"bounciness":0.}
	if kind=="turtle":defaults.speed=.62;defaults.mass=2.3
	if kind=="axolotl":defaults.speed=.86;defaults.mass=.7
	if kind=="cat":defaults.speed=.95;defaults.mass=.8
	defaults.merge(overrides,true)
	record=Record.new(id,species,species_label,parameters,defaults)
	hp=int(record.get_parameter("health"))
	rng.seed=abs(id.hash())+47
func _ready():
	if record==null:setup(entity_id,brain)
	collision_layer=4
	collision_mask=1|2|4|8
	lock_rotation=true
	contact_monitor=true
	max_contacts_reported=6
	can_sleep=false
	continuous_cd=true
	_base_linear_damp=1.6+float(ProjectSettings.get_setting("physics/3d/default_linear_damp",.1))
	_base_angular_damp=5.0+float(ProjectSettings.get_setting("physics/3d/default_angular_damp",.1))
	linear_damp_mode=RigidBody3D.DAMP_MODE_REPLACE
	angular_damp_mode=RigidBody3D.DAMP_MODE_REPLACE
	linear_damp=_base_linear_damp
	angular_damp=_base_angular_damp
	physics_material_override=PhysicsMaterial.new()
	physics_material_override.friction=.68 if species in ["fox","cat"] else .22
	model=Fox.new() if species=="fox" else Cat.new() if species=="cat" else Creature.new(species);model.name="FoxModel";add_child(model);model.position.y=.021
	burn_smoke=BurnSmoke.new();burn_smoke.name="BurnSmoke";add_child(burn_smoke)
	collider=CollisionShape3D.new();collider.name="RealFoxCollision";add_child(collider)
	collision_ready=true
	size_current=float(record.get_parameter("size"))
	size_goal=size_current
	_write_size(size_current)
	_sync_physics()
	previous=global_position
func set_body_style(variant:int):
	# A visual comparison, not a despawn/respawn. The actual RigidBody,
	# record, collision/RID, captured state and color wave survive.
	if species!="fox" or mounted or not is_instance_valid(model) or model.body_variant==variant:return
	var old:Node3D=model
	var previous_transform:Transform3D=old.transform
	var face:int=old.face_variant
	remove_child(old)
	model=Fox.new(variant);model.name="FoxModel"
	add_child(model)
	model.transform=previous_transform
	model.set_face_variant(face)
	if color_progress<1.:
		model.set_fur_color(color_from,0. if color_from.is_equal_approx(COLOR_ORIGINAL) else 1.)
		model.set_color_wave(color_from,paint_color,clampf(color_progress,0.,1.))
	elif remote_hue>=0.:
		model.set_fur_color(paint_color)
	else:
		model.set_fur_color(COLOR_ORIGINAL,0.)
	model.reset_motion()
	old.queue_free()

static func radius_for(kind:String)->float:return BASE_RADIUS if kind=="fox" else .32 if kind=="turtle" else .23 if kind=="cat" else .34
static func height_for(kind:String)->float:return BASE_HEIGHT if kind=="fox" else .66 if kind=="turtle" else .70 if kind=="cat" else .69
static func display_scale_for(kind:String)->float:return BASE_SCALE if kind=="fox" else .79 if kind=="turtle" else .64 if kind=="cat" else .74
func shape_at(value:float)->CapsuleShape3D:
	var s:=CapsuleShape3D.new()
	s.radius=radius_for(species)*value
	s.height=height_for(species)*value
	return s
func _write_size(value:float):
	if not collision_ready:return
	var shape:=shape_at(value)
	# No shared mutable shape between original or clone.
	collider.shape=shape
	collider.position.y=shape.height*.5+.013
	model.scale=Vector3.ONE*(display_scale_for(species)*value)
	size_current=value
func can_place(point:Vector3,value:float)->bool:
	if not point.is_finite() or not is_inside_tree():return false
	var shape:=shape_at(value)
	var query:=PhysicsShapeQueryParameters3D.new()
	query.shape=shape
	query.transform=Transform3D(Basis.IDENTITY,point+Vector3.UP*(shape.height*.5+.055))
	query.collision_mask=1|2|4|8|8
	query.exclude=[get_rid()]
	query.margin=.006
	return get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()
func apply_portal_size(value:float):
	# A validated world-law ratio is precise, unlike a slider's .02 step.
	# Preserve schema bounds while avoiding a rounded body/record mismatch.
	var spec:Dictionary=parameters.get_spec(species,"size")
	if not is_finite(value) or value<float(spec.min) or value>float(spec.max):return
	record.parameters["size"]=value
	size_goal=value;size_velocity=0.;_write_size(value)
var rider_load:=0.
func own_mass()->float:return float(record.get_parameter("mass"))*(5. if has_meta("alchemy_titan_active") else 4. if has_meta("alchemy_stone_active") else 1.)
func sync_effective_mass():mass=own_mass()+rider_load
func glide_air()->bool:
	if not (has_meta("alchemy_glide_active") or has_meta("alchemy_ghost_flight")) or held or hand_carried or mounted or stored or not is_instance_valid(brain):return false
	var w:Node=brain.get_parent()
	if not is_instance_valid(w) or not "lake" in w or not is_instance_valid(w.lake):return false
	var stage:Node3D=w.lake.cave if global_position.x>20. else w.lake.meadow
	return not stage.liquid_contact(global_position)
func _sync_physics():
	sync_effective_mass()
	gravity_scale=float(record.get_parameter("gravity_scale"))*gravity_multiplier*time_pace*time_pace*(.24 if glide_air() else 1.)
	physics_material_override.bounce=float(record.get_parameter("bounciness"))
func set_time_pace(rate:float):
	if rate<=0.:
		StopMotion.hold(self,time_pace);time_pace=0.
		gravity_scale=0.;linear_damp=0.;angular_damp=0.
		return
	if time_pace<=0.:
		StopMotion.resume(self,rate,not vortex_captured and not stored and not held and not in_stasis() and not earth_encased and not hand_carried and not mounted)
	elif is_equal_approx(rate,time_pace):return
	else:
		var ratio:=rate/time_pace
		linear_velocity*=ratio
		angular_velocity*=ratio
		if not _world_restore_pending.is_empty():
			_world_restore_pending.velocity*=ratio;_world_restore_pending.angular*=ratio
	time_pace=rate
	linear_damp=_base_linear_damp*rate
	angular_damp=_base_angular_damp*rate
	gravity_scale=float(record.get_parameter("gravity_scale"))*gravity_multiplier*rate*rate*(.24 if glide_air() else 1.)
func sim_velocity()->Vector3:return StopMotion.linear(self,time_pace)
func sim_angular_velocity()->Vector3:return StopMotion.angular(self,time_pace)
func drive_speed()->float:return float(record.get_parameter("speed"))*(2. if has_meta("alchemy_energy_active") else 1.)*(.5 if has_meta("alchemy_chill_active") else 1.)*(.52 if has_meta("alchemy_titan_active") else 1.)
func sim_force(force:Vector3):
	if not vortex_captured and not in_stasis():apply_central_force(force*time_pace*time_pace)
func sim_impulse(impulse:Vector3):
	if not vortex_captured and not in_stasis():apply_central_impulse(impulse*time_pace)

func get_parameter(key:String)->Variant:
	if key=="health":return hp
	if key=="asleep" and (music_sleep_remaining>0. or voluntary_nap_remaining>0. or has_meta("alchemy_sleep_active")):return true
	return record.get_parameter(key) if record!=null else null
const EDITABLE:=["alive","asleep","max_health","pickable","rideable","size","speed","mass","bounciness","gravity_scale","ai_enabled","behavior_mode","luna_relation"]
func target_schema()->Dictionary:
	var tabs:Dictionary={}
	for tab:String in ["Общее","Физика","Разум","Поведение","Отношения"]:
		var keys:Array=[]
		match tab:
			"Общее":
				keys=["alive","max_health","asleep","pickable"]
				if species=="fox":keys.append("rideable")
			"Физика":keys=["size","speed","mass","bounciness","gravity_scale"]
			"Разум":keys=["ai_enabled"]
			"Поведение":keys=["behavior_mode"]
			"Отношения":keys=["luna_relation"]
		var fields:Array[Dictionary]=[]
		for key:String in keys:
			var field:Dictionary=parameters.get_spec(species,key).duplicate(true)
			field["value"]=get_parameter(key)
			if key=="size":field["label"]="SIZE"
			if key=="behavior_mode":
				for choice:Dictionary in field["choices"]:
					choice["name"]={"WANDER":"Гуляет","IDLE":"Стоит","FOLLOW":"Следует","CHASE":"Догоняет","ATTACK":"Атакует","FLEE":"Убегает","AUTO":"По ситуации"}.get(choice["value"],choice["name"])
			fields.append(field)
		tabs[tab]=fields
	var result:Dictionary={"title":species_label,"subtitle":"Луговая фауна","tabs":tabs,"can_copy":true,"can_delete":true,"omit_empty_tabs":true}
	var path:="res://fauna/"+species+"-portrait.png"
	if not path.is_empty() and ResourceLoader.exists(path):result["portrait"]=load(path)
	return result
func apply_changes(changes:Dictionary)->bool:
	if vortex_captured:return false
	if earth_encased or has_meta("alchemy_sink_active"):return false
	if stored or portal_in_transit or hand_carried or mounted or changes.is_empty():return false
	var normalized:Dictionary={}
	for raw in changes:
		var key:String=Params.storage_id(str(raw))
		if key not in EDITABLE or (key=="rideable" and species!="fox"):return false
		var check:Dictionary=parameters.normalize(species,key,changes[raw])
		if not check.get("ok",false):return false
		normalized[key]=check.value
	if normalized.has("size") and not can_place(global_position,float(normalized.size)):return false
	# All edits are validated before any real property is committed.
	if normalized.has("alive") and bool(normalized.alive)!=bool(record.get_parameter("alive")):local_history_epoch+=1
	if normalized.has("behavior_mode") and normalized.behavior_mode!=record.get_parameter("behavior_mode"):pursuit.clear()
	if (normalized.has("asleep") and not bool(normalized.asleep)) or (normalized.has("alive") and not bool(normalized.alive)) or normalized.get("luna_relation","")=="HOSTILE" or normalized.get("behavior_mode","") in ["CHASE","ATTACK"]:voluntary_nap_remaining=0.
	for key:String in normalized:
		record.set_parameter(key,normalized[key])
	if normalized.has("size"):size_goal=float(normalized.size)
	if normalized.has("max_health"):hp=mini(hp,int(normalized.max_health))
	if not bool(record.get_parameter("alive")):end_magic_stasis()
	elif normalized.has("alive"):life_suspended_remaining=0.
	_sync_physics()
	return true
func resume_suspended_life()->bool:
	if vortex_captured:return false
	if life_suspended_remaining<=0. or stored or portal_pending() or held or hand_carried or mounted:return false
	if not apply_changes({"alive":true}):return false
	life_suspended_remaining=0.
	return true
func can_voluntary_nap()->bool:
	return species=="fox" and grounded and not stored and not held and not hand_carried and not mounted and not portal_pending() and not freeze and not in_stasis() and not earth_encased and frozen<=0. and burned<=0. and hp>0 and bool(record.get_parameter("alive")) and bool(record.get_parameter("ai_enabled")) and record.get_parameter("control_source")=="NONE" and record.get_parameter("luna_relation") in ["NEUTRAL","FRIEND","LOVE"] and record.get_parameter("behavior_mode") not in ["CHASE","ATTACK"] and pursuit.phase.is_empty() and get_meta("alchemy_social","")!="RAGE" and not has_meta("alchemy_sink_active") and not has_meta("alchemy_ghost_active") and not has_meta("alchemy_rooted") and not has_meta("flora_rooted") and not has_meta("water_bubble")
func try_voluntary_nap(seconds:float)->bool:
	if vortex_captured:return false
	if not can_voluntary_nap() or not is_finite(seconds) or seconds<=0.:return false
	voluntary_nap_remaining=maxf(voluntary_nap_remaining,minf(seconds,30.));music_goal=Vector3.INF;illusion_goal=Vector3.INF;pursuit.clear()
	return true
func try_music_sleep(seconds:float)->bool:
	if vortex_captured:return false
	if stored or held or portal_pending() or in_stasis() or not grounded or not bool(record.get_parameter("alive")) or not is_finite(seconds) or seconds<=0.:return false
	music_sleep_remaining=maxf(music_sleep_remaining,minf(seconds,30.));music_goal=Vector3.INF
	return true
func begin_recolor(tint:Color,hue:float):
	if vortex_captured:return
	if is_instance_valid(rain_fx):rain_fx.finish()
	color_from=paint_color
	paint_color=tint
	remote_hue=hue
	color_progress=-.19
	model.set_color_wave(color_from,paint_color,0.)
func _step_recolor(dt:float):
	if color_progress>=1. or is_instance_valid(rain_fx):return
	color_progress=minf(1.,color_progress+dt/1.12)
	model.set_color_wave(color_from,paint_color,clampf(color_progress,0.,1.))
func take_comic_nudge(impulse:Vector3)->bool:
	if vortex_captured:return false
	if stored or held or portal_pending() or in_stasis() or freeze or not bool(record.get_parameter("alive")) or not impulse.is_finite():return false
	hp=maxi(1,hp-1)
	comic_nudge_grace=.30
	sim_impulse(impulse)
	return true
func take_window_jolt(dv:Vector3)->bool:
	if vortex_captured:return false
	if not dv.is_finite() or dv.is_zero_approx() or stored or held or hand_carried or mounted or portal_pending() or in_stasis() or freeze or earth_encased or frozen>0. or has_meta("flora_rooted") or has_meta("alchemy_rooted") or has_meta("water_bubble") or not bool(record.get_parameter("alive")):return false
	var owner:Node=get_parent()
	if is_instance_valid(owner) and is_instance_valid(owner.world):window_knockdown.add_shear(dv,self,model,owner.world.stage)
	if not window_knockdown.active():return false
	sleeping=false;sim_impulse(dv*mass)
	comic_nudge_grace=maxf(comic_nudge_grace,.30)
	window_brace=(window_brace+dv).limit_length(2.8)
	return true
func heal_body(value:int)->bool:
	if vortex_captured:return false
	# Handheld care can heal while the same living body is stowed.
	# No possible care action resurrects a zero-HP or deleted body.
	if value<=0 or hp<=0 or not bool(record.get_parameter("alive")):return false
	var previous_hp:=hp
	hp=mini(int(record.get_parameter("max_health")),hp+value)
	if hp==previous_hp:return false
	record.set_parameter("health",hp)
	return true

func damage(value:int):
	if vortex_captured:return
	if stored or portal_in_transit or not bool(record.get_parameter("alive")):return
	if value>0:voluntary_nap_remaining=0.
	hp=maxi(0,hp-value)
	if hp==0:
		window_knockdown.clear();window_brace=Vector3.ZERO
		local_history_epoch+=1;record.set_parameter("alive",false);end_magic_stasis()
func spell_contact(spell:int,axis:Vector3):
	if vortex_captured:return
	if portal_in_transit:return
	voluntary_nap_remaining=0.
	match spell:
		0:
			damage(8)
			if has_meta("alchemy_ice_active"):set_meta("alchemy_ice_thaw",true);return
			# A single real thermal status, never two simultaneous fire ticks.
			if has_meta("alchemy_wet_active"):return
			if has_meta("alchemy_burn_active"):set_meta("alchemy_burn_extend",2.2)
			else:burned=2.2;burn_clock=.62
		1:
			if has_meta("alchemy_ice_active"):set_meta("alchemy_ice_extend",3.)
			else:frozen=3.0
		2:damage(8);sim_impulse(axis.normalized()*.20)
		3:sim_impulse(axis.normalized()*2.2+Vector3.UP*.34)
		12:
			if stored or hp<=0 or not bool(record.get_parameter("alive")) or get_parameter("asleep"):return
			if not is_instance_valid(joy_fx):
				joy_fx=preload("res://mechanics/element_love_3d.gd").new()
				add_child(joy_fx)
				joy_fx.setup_art(get_viewport().get_camera_3d())
				joy_fx.set_process(false)
			joy_fx.age=0.

func _end_joy():
	if not is_instance_valid(joy_fx):return
	joy_fx.hide()
	joy_fx.queue_free()
	joy_fx=null
	model.position.y=.021

func _present_joy(dt:float):
	if not is_instance_valid(joy_fx):return
	joy_fx.age+=dt
	var t:float=joy_fx.age
	if t>=JOY_SECONDS or hp<=0 or not bool(record.get_parameter("alive")) or get_parameter("asleep"):
		_end_joy()
		return
	# The creature keeps its true velocity, scale, behaviour and collider.
	var strength:=1.-smoothstep(.85,1.35,t)
	var bounce:=absf(sin(t*PI/.36))*strength
	model.position.y=.021+.105*size_current*bounce
	if strength>0.:model.present_joy(t,strength)
	joy_fx.joy_hearts(collider.shape.height+.105*size_current*bounce,size_current,JOY_SECONDS)

func wind_short_contact(axis:Vector3):
	if vortex_captured:return
	if stored or portal_in_transit or in_stasis() or earth_encased:return
	spell_contact(3,axis)
	wind_spin_elapsed=0.
	wind_spin_base=model.rotation.y
	wind_spin_axis=Vector3(axis.x,0.,axis.z).normalized()
	if wind_spin_axis.is_zero_approx():wind_spin_axis=Vector3.RIGHT
func capture():
	if vortex_captured:return
	if stored or portal_in_transit or in_stasis() or earth_encased or hand_carried or mounted:return
	_end_joy()
	voluntary_nap_remaining=0.
	local_history_epoch+=1;stored=true
	StopMotion.discard(self)
	window_brace=Vector3.ZERO;window_knockdown.clear()
	wind_spin_elapsed=WIND_SPIN_SECONDS
	_portal_pending.clear()
	held=false
	linear_velocity=Vector3.ZERO;angular_velocity=Vector3.ZERO
	freeze=true
	collision_layer=0;collision_mask=0
	hide()
func release_at(point:Vector3)->bool:
	if not stored or not can_place(point,size_current):return false
	global_position=point+Vector3.UP*.03
	previous=global_position
	linear_velocity=Vector3.ZERO
	local_history_epoch+=1;stored=false
	collision_layer=4;collision_mask=1|2|4|8
	freeze=false
	StopMotion.discard(self)
	if time_pace<=0.:StopMotion.hold(self,1.)
	show()
	model.reset_motion()
	return true
# RigidBody teleports are committed in the physics integration callback:
# setting position from a render frame can be reverted by Godot's solver.
func portal_pending()->bool:return portal_in_transit or not _portal_pending.is_empty() or _local_pending.is_finite()
func begin_portal_route():
	if vortex_captured:return
	if stored or portal_in_transit or in_stasis() or earth_encased or mounted:return
	window_brace=Vector3.ZERO;window_knockdown.clear()
	voluntary_nap_remaining=0.
	local_history_epoch+=1;portal_in_transit=true;_portal_layer=collision_layer;_portal_mask=collision_mask
	collision_layer=0;collision_mask=0
	linear_velocity=Vector3.ZERO;angular_velocity=Vector3.ZERO
	freeze=true;hide()
func finish_portal_route(at:Vector3,v:Vector3):
	if vortex_captured:return
	if not portal_in_transit:return
	_portal_pending={"position":at,"velocity":v}
	# Actual transform and ejection velocity must be committed by the
	# solver; never unhide at the obsolete entry position.
	freeze=false
func relocate_local(at:Vector3):
	if vortex_captured:return
	if earth_encased:return
	window_brace=Vector3.ZERO;window_knockdown.clear()
	_local_pending=at
	global_position=at;previous=at;linear_velocity=Vector3.ZERO;angular_velocity=Vector3.ZERO
	PhysicsServer3D.body_set_state(get_rid(),PhysicsServer3D.BODY_STATE_TRANSFORM,global_transform)
	reset_physics_interpolation();model.reset_motion();sleeping=false

func _integrate_forces(state:PhysicsDirectBodyState3D):
	if vortex_captured:return
	if not _world_restore_pending.is_empty():
		var tr:=state.transform;tr.origin=_world_restore_pending.position;state.transform=tr
		state.linear_velocity=_world_restore_pending.velocity;state.angular_velocity=_world_restore_pending.angular
		previous=tr.origin;_world_restore_pending.clear();return
	if _stasis_release_pending:
		state.linear_velocity=stasis_velocity*time_pace;state.angular_velocity=stasis_angular_velocity*time_pace
		_stasis_release_pending=false;return
	if _local_pending.is_finite():
		var pose:=state.transform;pose.origin=_local_pending;state.transform=pose
		state.linear_velocity=Vector3.ZERO;state.angular_velocity=Vector3.ZERO;previous=_local_pending;_local_pending=Vector3.INF
	if _portal_pending.is_empty():return
	if not stored:
		var tr:=state.transform;tr.origin=_portal_pending.position
		state.transform=tr;state.linear_velocity=(_portal_pending.velocity as Vector3)*time_pace
		previous=tr.origin;_portal_grace=.35
		collision_layer=_portal_layer;collision_mask=_portal_mask
		portal_in_transit=false;show();model.reset_motion()
	_portal_pending.clear()

func _physics_process(real_dt:float):
	if vortex_captured:return
	if time_pace<=0. or has_meta("alchemy_sink_active"):return
	if not collision_ready or stored or portal_in_transit or in_stasis() or earth_encased:
		if stored or portal_in_transit or earth_encased:window_brace=Vector3.ZERO;window_knockdown.clear()
		pursuit.clear()
		if is_instance_valid(model) and model.has_method("present_aggression"):model.present_aggression(false,"")
		return
	var dt:=real_dt*time_pace
	if life_suspended_remaining>0.:
		if bool(record.get_parameter("alive")):life_suspended_remaining=0.
		elif life_suspended_remaining<=dt:resume_suspended_life()
		else:life_suspended_remaining-=dt
	phase_time+=dt
	pursuit.social_shove_cooldown=maxf(0.,pursuit.social_shove_cooldown-dt)
	music_sleep_remaining=maxf(0.,music_sleep_remaining-dt)
	voluntary_nap_remaining=maxf(0.,voluntary_nap_remaining-dt)
	if voluntary_nap_remaining>0. and not can_voluntary_nap():voluntary_nap_remaining=0.
	_portal_grace=maxf(0.,_portal_grace-real_dt)
	comic_nudge_grace=maxf(0.,comic_nudge_grace-dt)
	window_knockdown.tick(dt)
	window_brace*=exp(-dt*9.)
	if window_brace.length_squared()<.0001:window_brace=Vector3.ZERO
	gravity_scale=float(record.get_parameter("gravity_scale"))*gravity_multiplier*time_pace*time_pace*(.24 if glide_air() else 1.)
	# A critically near-damped spring with a small overshoot. Every visible
	# step is also the actual capsule; growth never enters occupied geometry.
	if absf(size_current-size_goal)>.001 or absf(size_velocity)>.005:
		size_velocity+=(size_goal-size_current)*175.*dt
		size_velocity*=exp(-dt*15.0)
		var limits:Dictionary=parameters.get_spec(species,"size")
		var next:=clampf(size_current+size_velocity*dt,float(limits.min),float(limits.max))
		if can_place(global_position,next) or next<size_current:_write_size(next)
		else:
			size_velocity=0.
			# Overshoot may be blocked even though the committed goal fits.
			if can_place(global_position,size_goal):_write_size(size_goal)
			else:
				size_goal=size_current
				if not has_meta("alchemy_size_active"):record.set_parameter("size",size_current)
	elif size_current!=size_goal:
		size_velocity=0.;_write_size(size_goal)
	if not has_meta("alchemy_ice_active"):frozen=maxf(0.,frozen-dt)
	if burned>0.:
		burned=maxf(0.,burned-dt);burn_clock-=dt
		if burn_clock<=0.:damage(2);burn_clock=.62
	_step_recolor(dt)
	var query:=PhysicsRayQueryParameters3D.create(global_position+Vector3.UP*.09,global_position-Vector3.UP*.13,1)
	query.exclude=[get_rid()]
	var contact:=get_world_3d().direct_space_state.intersect_ray(query)
	var canonical:=sim_velocity()
	if has_meta(&"temporal_discrete"):
		linear_velocity=Vector3.ZERO;angular_velocity=Vector3.ZERO;canonical=Vector3.ZERO;previous=global_position
	if glide_air():sim_force(Vector3.DOWN*canonical.y*4.*mass)
	grounded=not contact.is_empty() and absf(canonical.y)<.8
	var travel:=Vector2(canonical.x,canonical.z)
	if not has_meta(&"temporal_discrete") and _portal_grace<=0. and comic_nudge_grace<=0. and not window_knockdown.active() and not held and not has_meta("lake_birth_active") and not has_meta("flora_rooted") and not has_meta("alchemy_rooted") and not has_meta("water_bubble") and bool(record.get_parameter("alive")) and bool(record.get_parameter("ai_enabled")) and not bool(get_parameter("asleep")) and grounded:
		var mode:=str(record.get_parameter("behavior_mode"))
		var social:=str(get_meta("alchemy_social",""))
		if mode=="AUTO":
			mode={"FRIEND":"FOLLOW","LOVE":"FOLLOW","HOSTILE":"CHASE","AFRAID":"FLEE"}.get(record.get_parameter("luna_relation"),"WANDER")
		var desired:=Vector3.ZERO
		var speed:=drive_speed()
		var angel:Node3D=pursuit.angel_target()
		if is_instance_valid(angel) and not illusion_goal.is_finite() and not music_goal.is_finite():desired=pursuit.angel_follow(angel,speed)
		elif (has_meta("alchemy_wet_active") or pursuit.garden_calm()) and (social=="RAGE" or mode in ["CHASE","ATTACK"]):pursuit.clear()
		elif social in ["CHARM","RAGE"] and not illusion_goal.is_finite() and not music_goal.is_finite():
			desired=pursuit.alchemy_social(social,dt,speed)
		elif mode=="WANDER":
			pursuit.clear()
			wander_timer-=dt
			if wander_timer<=0.:
				wander_timer=rng.randf_range(.8,2.4)
				var angle:=rng.randf()*TAU
				wander_dir=Vector3(cos(angle),0.,sin(angle)) if rng.randf()>.22 else Vector3.ZERO
			desired=pursuit.steer(wander_dir)*speed*.78
		elif is_instance_valid(brain) and mode in ["FOLLOW","CHASE","FLEE","ATTACK"]:
			desired=pursuit.pursuit(mode,dt,speed)
		else:pursuit.clear()
		if illusion_goal.is_finite() or music_goal.is_finite():
			pursuit.clear()
			var lure:Vector3=(illusion_goal if illusion_goal.is_finite() else music_goal)-global_position;lure.y=0.
			desired=lure.normalized()*speed*.78 if lure.length()>.30 else Vector3.ZERO
		if frozen>0.:desired=Vector3.ZERO;pursuit.clear()
		var error:=desired-Vector3(canonical.x,0.,canonical.z)
		var gain:=26. if illusion_goal.is_finite() or music_goal.is_finite() else 40. if mode=="ATTACK" else 28. if mode in ["CHASE","FOLLOW","FLEE"] else 24. if species in ["fox","cat"] else 12.
		var drive_force:=error.limit_length(3.)*mass*gain
		# Half drive must not become a fake full freeze because the reduced
		# force no longer overcomes the unchanged real Coulomb friction.
		# Compensate only the suppressed fraction of ordinary static drag,
		# keeping the target, mass, collider and surface friction intact.
		var drive_ratio:float=(2. if has_meta("alchemy_energy_active") else 1.)*(.5 if has_meta("alchemy_chill_active") else 1.)*(.52 if has_meta("alchemy_titan_active") else 1.)
		if drive_ratio<1. and desired.length_squared()>.0001:
			var normal_load:=mass*float(ProjectSettings.get_setting("physics/3d/default_gravity",19.))*absf(float(record.get_parameter("gravity_scale"))*gravity_multiplier)
			drive_force+=desired.normalized()*normal_load*physics_material_override.friction*(1.-drive_ratio)
		sim_force(drive_force)
	else:
		pursuit.clear()
		if (frozen>0. or bool(get_parameter("asleep")) or has_meta("flora_rooted") or has_meta("alchemy_rooted")) and grounded:sim_force(-Vector3(canonical.x,0.,canonical.z)*mass*7.)
	if not has_meta("alchemy_ice_active"):
		if window_knockdown.active():model.rotation.y=window_knockdown.yaw
		elif hand_carried:
			model.rotation.y=lerp_angle(model.rotation.y,hand_yaw,1.-exp(-dt*12.))
		elif wind_spin_elapsed<WIND_SPIN_SECONDS:
			wind_spin_elapsed=minf(WIND_SPIN_SECONDS,wind_spin_elapsed+dt)
			var t:=wind_spin_elapsed/WIND_SPIN_SECONDS
			var turn:=TAU*2.*smoothstep(0.,1.,t)
			model.rotation.y=wind_spin_base+turn
			var tangent:=wind_spin_axis.rotated(Vector3.UP,turn+PI*.5)
			sim_force(tangent*5.8*sin(PI*t))
		elif pursuit.angry and pursuit.heading.length_squared()>.01:
			var yaw:=atan2(pursuit.heading.x,pursuit.heading.z)
			model.rotation.y=lerp_angle(model.rotation.y,yaw,1.-exp(-dt*12.))
		elif travel.length()>.07:
			var yaw:=atan2(travel.x,travel.y)
			model.rotation.y=lerp_angle(model.rotation.y,yaw,1.-exp(-dt*9.))
		var moved:float=Vector2(global_position.x-previous.x,global_position.z-previous.z).length()
		phase=fposmod(phase+moved/maxf(.16,.36*size_current),1.)
		previous=global_position
		var strength:=clampf(travel.length()/1.25,0.,1.)
		if hand_carried:model.motion_pose(phase,0.,phase_time,0.,1.,0.,dt,Vector3.ZERO,false)
		else:model.motion_pose(phase,strength,phase_time,clampf((travel.length()-1.1)/2.,0.,1.),0. if grounded else 1.,clampf(canonical.y/4.,-1.,1.),dt,canonical,grounded)
		if not window_knockdown.active() and not hand_carried and model.has_method("present_window_brace") and not window_brace.is_zero_approx():model.present_window_brace(window_brace)
		if (bool(get_parameter("asleep")) or not bool(record.get_parameter("alive"))) and model.has_method("present_sleep"):model.present_sleep()
		if model.has_method("present_aggression"):model.present_aggression(pursuit.angry, pursuit.phase)
		_present_joy(dt)
		if window_knockdown.active() and not hand_carried and model.has_method("present_knockdown"):model.present_knockdown(window_knockdown,global_position.y)
