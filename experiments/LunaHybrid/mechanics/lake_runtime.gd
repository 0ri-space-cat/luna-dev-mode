extends Node3D
const Lake=preload("res://world/lake_stage.gd")
const Stage=preload("res://world/hybrid_stage.gd")
const Egress=preload("res://mechanics/lake_fauna_egress_3d.gd")
const ItemBirth=preload("res://mechanics/lake_item_birth_3d.gd")
var item_birth=ItemBirth.new()
const Clone=preload("res://mechanics/luna_clone.gd")
const Params=preload("res://scripts/skeleton/entity_parameters_2d.gd")
const MEADOW_GATE:=Vector2(1160,335)
const MEADOW_RETURN:=Vector2(1110,345)
const COPY_INTERVAL:=5.
const GLOBAL_INTERVAL:=2.
const MAX_LUNA:=8
const MAX_FAUNA:=12
const DENSITY_BUDGET:=12.
var world:Node3D
var meadow:Node3D
var cave:Node3D
var inside:=false
var clones:Dictionary={}
# Inactive control foundation, installed only in native QA.
var control_foundation:RefCounted
const GroupGate=preload("res://mechanics/luna_group_gate_3d.gd")
var _group_gate:RefCounted
var pending_departures:Array[CharacterBody3D]=[]
func private_autonomous_exit(subject:CharacterBody3D,at:Vector3)->bool:
	return private_group_enabled() and private_group_gate().autonomous_exit(subject,at)
func queue_unobserved_departure(subject:CharacterBody3D):
	if private_group_enabled() and is_instance_valid(subject) and control_foundation.body(subject.entity_id)==subject and subject!=world.player and subject.region=="MEADOWS" and inside and subject not in pending_departures:pending_departures.append(subject)
func _finish_unobserved_departures():
	for subject:CharacterBody3D in pending_departures:
		if not is_instance_valid(subject) or subject==world.player or clones.get(subject.entity_id)!=subject or not inside or subject.region!="MEADOWS":continue
		var id:String=subject.entity_id
		world.gameplay.alchemy._clear(subject);world.gameplay.alchemy.state.erase(subject.get_instance_id())
		world.gameplay.portals.locks.erase(subject.get_instance_id())
		births.erase(id);cooldowns.erase(id);clones.erase(id)
		subject.collision_layer=0;subject.collision_mask=0;subject.hide();subject.queue_free()
	pending_departures.clear()
func private_group_enabled()->bool:return control_foundation!=null and control_foundation.selection_enabled
func private_group_gate()->RefCounted:
	if _group_gate==null:
		_group_gate=GroupGate.new();_group_gate.setup(self)
	return _group_gate
var serial:=0
var portal_serial:=0
var fauna_count:=0
var global_cooldown:=0.
var cooldowns:Dictionary={}
var births:Dictionary={}
var label:Label3D
var rng:=RandomNumberGenerator.new()
func setup(owner:Node3D):
	world=owner;meadow=owner.stage;item_birth.setup(self)
	cave=Lake.new();cave.name="DuplicationLakeWorld";world.add_child(cave);cave.setup(world.camera)
	label=Label3D.new();label.name="ContextualGate";label.billboard=BaseMaterial3D.BILLBOARD_ENABLED;label.font_size=34;label.pixel_size=.005;label.outline_size=7;label.modulate=Color("#eaf9ff");add_child(label);label.hide()
	rng.seed=23847
func gate_point()->Vector3:return Lake.ground_point(Lake.GATE) if inside else Stage.ground_point(MEADOW_GATE)
func near_gate()->bool:
	if private_group_enabled():return private_group_gate().near_entry()
	return not world.player_outside and world.player.position.distance_to(gate_point())<1.15 and world.player.is_on_floor()
func travel():
	if private_group_enabled():return private_group_gate().travel()
	if world.player.has_meta("alchemy_ice_active") or world.player.has_meta("alchemy_sink_active"):return false
	if is_instance_valid(world.gameplay.ride) and world.gameplay.ride.busy():return false
	if not near_gate():return false
	world.gameplay.cancel_pointer()
	world.gameplay.click_goal=Vector3.INF
	inside=not inside
	world.stage=cave if inside else meadow
	world.start_pos=Lake.ground_point(Lake.ENTRY)+Vector3.UP*.1 if inside else Stage.ground_point(MEADOW_RETURN)+Vector3.UP*.1
	world.reset_player()
	world.camera_pan=Vector2.ZERO
	if inside:
		world.camera.size=Stage.HEIGHT
		world.camera.position=Lake.FOCUS+world.camera.basis.z*Stage.DISTANCE
	else:
		world.camera.size=Stage.HEIGHT*world.camera_ratio
		world.camera.position=Stage.FOCUS+world.camera.basis.z*Stage.DISTANCE
	if world.gameplay.hud.has_method("set_location"):
		world.gameplay.hud.set_location("DUPLICATION_LAKE" if inside else "MEADOWS")
	return true
# Keep the real player and momentum: unlike the ordinary gate, portal
# travel changes region framing without resetting or recreating Luna.
func arrive_via_portal(destination:Node3D):
	inside=destination==cave
	world.stage=destination
	if private_group_enabled() and world.player!=world.canonical_luna:world.player.region="DUPLICATION_LAKE" if inside else "MEADOWS"
	world.start_pos=Lake.ground_point(Lake.ENTRY)+Vector3.UP*.1 if inside else Stage.ground_point(MEADOW_RETURN)+Vector3.UP*.1
	world.camera_pan=Vector2.ZERO
	world.camera.size=Stage.HEIGHT if inside else Stage.HEIGHT*world.camera_ratio
	world.camera.position=(Lake.FOCUS if inside else Stage.FOCUS)+world.camera.basis.z*Stage.DISTANCE
	world.gameplay.hud.set_location("DUPLICATION_LAKE" if inside else "MEADOWS")

func _input(e:InputEvent):
	if is_instance_valid(world) and is_instance_valid(world.temporal_realm) and world.temporal_realm.busy():return
	if is_instance_valid(world) and is_instance_valid(world.gameplay) and is_instance_valid(world.gameplay.time_forward) and world.gameplay.time_forward.active():get_viewport().set_input_as_handled();return
	if is_instance_valid(world) and is_instance_valid(world.gameplay) and is_instance_valid(world.gameplay.ride) and world.gameplay.ride.busy() and not private_group_enabled():return
	if is_instance_valid(world) and is_instance_valid(world.gameplay.phantom_wand) and world.gameplay.phantom_wand.route(e):get_viewport().set_input_as_handled();return
	if is_instance_valid(world) and is_instance_valid(world.gameplay.camera_runtime) and world.gameplay.camera_runtime.released_luna:return
	if not is_instance_valid(world) or world.gameplay.modal() or world.gameplay.portals.player_transit.active():return
	if is_instance_valid(world.gameplay.door_runtime) and world.gameplay.door_runtime.busy():get_viewport().set_input_as_handled();return
	if e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode==KEY_HOME and control_foundation!=null and control_foundation.selection_enabled:
			if control_foundation.select_local("LUNA",false,true):get_viewport().set_input_as_handled()
			return
		if e.physical_keycode!=KEY_E:return
		if is_instance_valid(world.gameplay.stamp_runtime) and world.gameplay.stamp_runtime.route_key(e):get_viewport().set_input_as_handled();return
		var portal_context:Dictionary=world.gameplay.portal_e_context(world.gameplay.mouse_pos)
		var attached_gate:bool=private_group_enabled() and private_group_gate().attached() and near_gate()
		if not portal_context.is_empty() and portal_context.get("kind")!="LAKE" and not (attached_gate and portal_context.get("kind")=="DEFER"):return
		if private_group_enabled():
			if world.gameplay.pockets.selected() or world.gameplay.pockets.busy():return
			if near_gate():
				travel();get_viewport().set_input_as_handled();return
			var selected:String=control_foundation.candidate(world.gameplay.mouse_pos)
			if not selected.is_empty():
				control_foundation.select_local(selected,e.shift_pressed)
				get_viewport().set_input_as_handled();return
		if travel():get_viewport().set_input_as_handled();return
func clone_spec(b:Node3D)->Dictionary:
	var params:=Params.new();var fields:Array[Dictionary]=[]
	var keys:Array[String]=["size","speed","gravity_scale","ai_enabled"]
	if private_group_enabled() and b!=world.player:keys.append("control_source")
	for k in keys:
		var f:Dictionary=params.get_spec("player",k)
		if f.is_empty():continue
		f["value"]={"size":b.body_size,"speed":b.speed,"gravity_scale":b.gravity_scale_value,"ai_enabled":b.ai_enabled,"control_source":b.control_source}[k]
		if k=="size":f["min"]=.55;f["max"]=1.55
		fields.append(f)
	var physical:Array[Dictionary]=[]
	var mind:Array[Dictionary]=[]
	for f in fields:
		if f.id in ["ai_enabled","control_source"]:mind.append(f)
		else:physical.append(f)
	return {"title":"Луна","portrait":preload("res://assets/meadows_slice/ui/vitals/portrait-luna-clean-v1.webp"),"tabs":{"Физика":physical,"Разум":mind},"omit_empty_tabs":true,"can_copy":false,"can_delete":false}
func owns_clone(id:String)->bool:return clones.has(id)
func apply_hack(id:String,values:Dictionary):
	var b:Node3D=clones.get(id)
	var lease:Node=world.gameplay.hidden_hack
	var leased:bool=is_instance_valid(lease) and lease.owns_editor(id)
	var direct:Node=world.gameplay.direct_hack
	var direct_leased:bool=is_instance_valid(direct) and direct.owns_editor(id)
	var valid_reach:bool=lease.lease_valid(b) if leased else direct.body_lease_valid(b) if direct_leased else world.gameplay.ordinary_hack_reachable(b)
	if not world.gameplay.self_hack.authority() or not is_instance_valid(b) or b.portal_in_transit or not valid_reach:return
	var p:=Params.new();var valid:Dictionary={}
	for k:String in values:
		if k not in ["size","speed","gravity_scale"] and (leased or k!="ai_enabled" and not (k=="control_source" and private_group_enabled() and direct_leased and b!=world.player)):return
		var c:Dictionary=p.normalize("player",k,values[k])
		if not c.get("ok",false):return
		if k=="size" and (float(c.value)<.55 or float(c.value)>1.55):return
		valid[k]=c.value
	if private_group_enabled() and (valid.has("ai_enabled") or valid.has("control_source")) and (not direct_leased or b==world.player or b.action=="BIRTH"):return
	if valid.has("size"):
		var v:float=valid.size
		var sh:=CapsuleShape3D.new();sh.radius=.21*.70/1.05*v;sh.height=1.42*.70/1.05*v
		var query:=PhysicsShapeQueryParameters3D.new();query.shape=sh;query.transform=Transform3D(Basis.IDENTITY,b.position+Vector3.UP*(sh.height*.5+.053));query.exclude=[b.get_rid()];query.collision_mask=1|2|4|8
		if v>b.body_size and not world.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():return
		b.resize(v)
	if valid.has("speed"):b.speed=valid.speed
	if valid.has("gravity_scale"):b.gravity_scale_value=valid.gravity_scale
	if private_group_enabled() and (valid.has("ai_enabled") or valid.has("control_source")):
		if not control_foundation.assign_clone(id,bool(valid.get("ai_enabled",b.ai_enabled)),str(valid.get("control_source",b.control_source))):return
	elif valid.has("ai_enabled"):b.ai_enabled=valid.ai_enabled
	world.gameplay.hud.close_hack()
func _candidate(source:Vector3,size_value:float,fauna_shape:CapsuleShape3D=null)->Dictionary:
	var px:=Lake.source_point(source)
	var birth_budget:Dictionary={"left":Egress.MAX_BIRTH_PROBES}
	for i in 28:
		if fauna_shape!=null and int(birth_budget.left)<=0:return {}
		var x:=clampf(px.x+(-1. if i%2==0 else 1.)*rng.randf_range(110,190)*size_value,220.,1060.)
		var birth:=Lake.ground_point(Vector2(x,Lake.shore_y(x)-rng.randf_range(76,105)))
		var exit:=Lake.ground_point(Vector2(x,Lake.shore_y(x)+48.))
		if absf(x-px.x)<80.*size_value or not cave.is_walkable(birth) or not cave.is_walkable(exit):continue
		if fauna_shape!=null:
			var exclusions:Array[RID]=[]
			var route:=Egress.route(cave,birth,exit,fauna_shape,exclusions,birth_budget)
			if route.is_empty() or not cave.copy_water(route.front()):continue
			return {"birth":route.front(),"exit":route.back(),"route":route}
		var shape:=CapsuleShape3D.new();shape.radius=.22*size_value;shape.height=.97*size_value
		var q:=PhysicsShapeQueryParameters3D.new();q.shape=shape;q.collision_mask=2|4|8
		q.transform=Transform3D(Basis.IDENTITY,birth+Vector3.UP*(shape.height*.5+.05))
		if not world.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty():continue
		q.transform.origin=exit+Vector3.UP*(shape.height*.5+.05)
		if not world.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty():continue
		return {"birth":birth,"exit":exit}
	return {}
func _density_cost(value:float)->float:return clampf(pow(maxf(.1,value),1.35),.30,DENSITY_BUDGET)
func _density()->float:
	var amount:float=_density_cost(world.physical_size) if inside else 0.
	if private_group_enabled():
		# The selected copy is a real registered body, not another original.
		# Count the canonical actual original by its own physical location.
		amount=_density_cost(world.canonical_luna_state.physical_size) if world.canonical_luna.position.x>20. and world.canonical_luna.visible and not world.canonical_luna_state.passive_portal_in_transit and not (world.player==world.canonical_luna and world.gameplay.portals.player_transit.active()) else 0.
	for c in clones.values():
		if private_group_enabled():
			if c==world.player and world.gameplay.portals.player_transit.active():continue
			if is_instance_valid(c) and c.visible and not c.portal_in_transit and c.position.x>20.:amount+=_density_cost(c.body_size)
		elif is_instance_valid(c) and not c.portal_in_transit and c.region=="DUPLICATION_LAKE":amount+=_density_cost(c.body_size)
	for b in world.gameplay.foxes.values():
		if is_instance_valid(b) and b.position.x>20. and not b.stored and not b.portal_pending():amount+=_density_cost(b.size_current)
	return amount+item_birth.density()
# The existing independent CharacterBody registry is shared by lake
# copies and genuine interrupted-portal doubles. No new player, inventory
# or visual-only identity is introduced. Capacity remains bounded.
func spawn_portal_clone(at:Vector3,size_value:float,outgoing:Vector3,yaw:float,source:Vector3,stage:Node3D)->Node3D:
	if stage not in [meadow,cave] or not at.is_finite() or not outgoing.is_finite() or not is_finite(yaw) or size_value<.55 or size_value>1.55 or clones.size()>=MAX_LUNA:return null
	if stage==cave and _density()+_density_cost(size_value)>DENSITY_BUDGET:return null
	if not stage.is_walkable(at) or stage.in_water(at):return null
	var pair:Node=world.gameplay.portals
	var shape:=CapsuleShape3D.new();shape.radius=.21*.70/1.05*size_value;shape.height=1.42*.70/1.05*size_value
	if not pair._clear_position(at,stage,shape,world.player):return null
	var away:=Vector3(at.x-source.x,0.,at.z-source.z).normalized()
	if away.is_zero_approx():away=Vector3.RIGHT
	var flee:=Vector3.INF
	for dist:float in [2.4,1.8,1.2,.8]:
		if flee.is_finite():break
		for angle:float in [0.,.4,-.4,.8,-.8,1.2,-1.2]:
			var p:=at+away.rotated(Vector3.UP,angle)*dist
			p.y=stage.height_at(Vector2(p.x,p.z),-99.)
			if p.y< -4. or stage.in_water(p):continue
			p.y+=.065
			if pair._clear_position(p,stage,shape,world.player):flee=p;break
	if not world.gameplay.script_recovery.permit_population_spawn():return null
	portal_serial+=1
	var id:="LUNA_PORTAL_COPY_%d"%portal_serial
	var mat:ShaderMaterial=world.girl.rig.get_node("body").material_override
	var props:Dictionary={"speed":world.gameplay.luna_speed,"gravity":world.gameplay.luna_gravity,"color":mat.get_shader_parameter("fabric_tint"),"strength":mat.get_shader_parameter("recolor_strength")}
	if private_group_enabled():props.health=world.active_luna_state().health;props.max_health=world.active_luna_state().max_health
	var b:=Clone.new();b.setup(id,at,at,size_value,props)
	b.region="DUPLICATION_LAKE" if stage==cave else "MEADOWS"
	b.action="PORTAL_SURPRISE";b.portal_origin=true;b.portal_flee_goal=flee
	world.add_child(b);clones[id]=b
	b.velocity=outgoing;b.portal_flight=.73;b.girl.rotation.y=yaw;b.girl.reset_motion()
	# It has truly just arrived, not appeared inside another active mouth.
	pair.locks[b.get_instance_id()]=b
	return b

func _copy_luna(source:Node3D,id:String,size_value:float)->bool:
	if clones.size()>=MAX_LUNA or _density()+_density_cost(size_value)>DENSITY_BUDGET:return false
	var p:=_candidate(source.position,size_value)
	if p.is_empty():return false
	serial+=1
	var clone_id:="LUNA_LAKE_COPY" if serial==1 else "LUNA_LAKE_COPY_%d"%serial
	var source_state:RefCounted=world.body_state_for(source)
	var mat:ShaderMaterial=source_state.model_for(source).rig.get_node("body").material_override
	var props:Dictionary={"speed":source_state.speed,"gravity":source_state.gravity_scale,"color":mat.get_shader_parameter("fabric_tint"),"strength":mat.get_shader_parameter("recolor_strength")}
	if control_foundation!=null and control_foundation.selection_enabled:
		props.health=source_state.health;props.max_health=source_state.max_health
		if id!="LUNA":props.ai=source.ai_enabled;props.control_source=source.control_source if not source.ai_enabled else "NONE"
	var b:=Clone.new();b.setup(clone_id,p.birth+Vector3.UP*.05,p.exit,size_value,props)
	world.add_child(b);clones[clone_id]=b
	births[clone_id]=true
	return true
func _copy_fauna(b:RigidBody3D)->bool:
	# The factory copies the actual parameter record, not a transient
	# rendering/resize lease of its parent. Preflight that newborn capsule.
	var birth_size:=float(b.record.get_parameter("size"))
	if not is_finite(birth_size) or birth_size<=0. or fauna_count>=MAX_FAUNA or item_birth.live_fauna_copies()+item_birth.live_copies()>=MAX_FAUNA or _density()+_density_cost(birth_size)>DENSITY_BUDGET:return false
	var p:=_candidate(b.position,birth_size,b.shape_at(birth_size))
	if p.is_empty():
		# A blocked shore is not a birth. Retry bounded planning shortly,
		# instead of expensive full geometry searches on every physics tick.
		cooldowns[b.entity_id]=maxf(float(cooldowns.get(b.entity_id,0.)),.4);return false
	var previous:Node3D=world.stage;world.stage=cave
	var newborn:RigidBody3D
	var species:Variant=b.get("species")
	if species is String:newborn=world.gameplay.call("spawn_fox",p.birth,b.record.parameters.duplicate(true),b.paint_color,b.remote_hue,species)
	else:newborn=world.gameplay.spawn_fox(p.birth,b.record.parameters.duplicate(true),b.paint_color,b.remote_hue)
	world.stage=previous
	if not is_instance_valid(newborn):return false
	newborn.hp=b.hp;fauna_count+=1
	# Physical birth provenance is committed only after the actual Lake
	# duplication succeeds, never inferred from a similar-looking creature.
	newborn.set_meta(&"profile_spawn_origin","lake_copy")
	newborn.set_meta(&"profile_spawn_parent",b.entity_id)
	newborn.set_meta(&"profile_lake_copy_index",fauna_count)
	newborn.set_meta(&"lake_history_birth",[str(b.get_instance_id()),fauna_count,world.gameplay.serial])
	newborn.set_meta(&"lake_birth_active",true)
	births[newborn.entity_id]={"body":newborn,"exit":p.exit,"age":0.,"route":p.route,"index":0,"retry":0.,"probe_due":0.,"stall":0.}
	return true
func tick(real_dt:float,pace:=1.):
	var dt:=real_dt*pace
	label.visible=near_gate() and not world.gameplay.modal()
	if label.visible:
		var portal_context:Dictionary=world.gameplay.portal_e_context(world.gameplay.mouse_pos)
		if not portal_context.is_empty() and portal_context.get("kind")!="LAKE" and not (private_group_enabled() and private_group_gate().attached() and portal_context.get("kind")=="DEFER"):label.hide()
	label.position=gate_point()+Vector3.UP*2.15
	label.text="Большие луга · E" if inside else "Озеро дубликатов · E"
	var private_selected:bool=control_foundation!=null and control_foundation.selection_enabled
	var water_bodies:Array=clones.values()+world.gameplay.foxes.values()
	if private_selected and world.player!=world.canonical_luna:
		water_bodies.erase(world.player);water_bodies.append(world.canonical_luna)
	cave.water_bodies(water_bodies.filter(func(b):return is_instance_valid(b) and b.visible))
	if pace<=0. or world.gameplay.modal():return
	global_cooldown=maxf(0.,global_cooldown-dt)
	for id in cooldowns.keys():cooldowns[id]=maxf(0.,float(cooldowns[id])-dt)
	if private_selected:control_foundation.advance_passive_original(real_dt,pace*world.gameplay.alchemy.local_scale(world.canonical_luna))
	for id in clones:
		var b:Node3D=clones[id]
		if private_selected and b==world.player:continue
		# Cursor reservation holds the same actual CharacterBody and collider
		# at its source until a checked drop. Its own AI and physics tick
		# cannot move it out from under the preview.
		if world.gameplay.direct_hack.dragging_subject(b):continue
		var shared:Dictionary=control_foundation.frame_for(b) if control_foundation!=null else {}
		b.advance(real_dt,world.player,Lake.ground_point(Lake.GATE),Stage.ground_point(MEADOW_RETURN),pace*world.gameplay.alchemy.local_scale(b) if private_selected else pace,not world.player_outside,shared)
		if births.has(id) and not cave.in_water(b.position):births.erase(id)
	_finish_unobserved_departures()
	# Physical fauna move out of their birthing water before they may copy.
	for id in births.keys():
		var state=births[id]
		if not state is Dictionary:continue
		var b:RigidBody3D=state.body
		if is_instance_valid(b) and b.portal_pending():continue
		if not is_instance_valid(b) or b.stored or not Egress.wet_support(cave,b.position):
			if is_instance_valid(b):b.remove_meta(&"lake_birth_active")
			births.erase(id);continue
		state.age+=dt
		if Egress.intercepted(b,world.gameplay):
			# An intercepted body remains sterile while wet; no autonomous
			# forces or stale route are imposed on the user's actual motion.
			state.route=[];state.index=0;state.stall=0.;state.probe_due=0.;continue
		if state.age>.85:Egress.drive(cave,state,b,dt)
	if global_cooldown>0.:return
	var original:CharacterBody3D=world.canonical_luna
	var original_active:bool=world.player==original
	var original_available:bool=(inside and not world.player_outside and not (is_instance_valid(world.gameplay.ride) and world.gameplay.ride.busy()) and not world.gameplay.portals.player_transit.active()) if original_active else private_selected and original.position.x>20. and original.visible and not world.canonical_luna_state.passive_portal_in_transit
	if original_available and cave.copy_water(original.position) and original.is_on_floor() and float(cooldowns.get("LUNA",0.))<=0.:
		if _copy_luna(original,"LUNA",world.canonical_luna_state.physical_size):
			global_cooldown=GLOBAL_INTERVAL;cooldowns["LUNA"]=COPY_INTERVAL;return
	for id in clones:
		var b:Node3D=clones[id]
		if private_selected and b==world.player and (world.player_outside or world.gameplay.portals.player_transit.active() or world.gameplay.ride.busy()):continue
		if not world.gameplay.direct_hack.dragging_subject(b) and not b.portal_in_transit and not b.in_stasis() and not births.has(id) and b.region=="DUPLICATION_LAKE" and cave.copy_water(b.position) and float(cooldowns.get(id,0.))<=0.:
			if _copy_luna(b,id,b.body_size):
				global_cooldown=GLOBAL_INTERVAL;cooldowns[id]=COPY_INTERVAL;return
	for b in world.gameplay.foxes.values():
		if is_instance_valid(b) and not b.stored and not b.portal_pending() and not b.in_stasis() and b.hp>0 and not births.has(b.entity_id) and cave.copy_water(b.position) and float(cooldowns.get(b.entity_id,0.))<=0.:
			if _copy_fauna(b):
				global_cooldown=GLOBAL_INTERVAL;cooldowns[b.entity_id]=COPY_INTERVAL;return
	item_birth.tick()
