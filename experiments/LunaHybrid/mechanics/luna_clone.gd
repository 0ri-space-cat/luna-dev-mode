extends CharacterBody3D
const Model=preload("res://luna/luna.gd")
const Stage=preload("res://world/lake_stage.gd")
const LunaBodyRuntime=preload("res://mechanics/luna_body_runtime_3d.gd")
var body_state:=LunaBodyRuntime.new()
var entity_id:=""
var girl:Node3D
var collider:CollisionShape3D
var body_size:float:
	get:return body_state.physical_size
	set(value):body_state.physical_size=value
var size_goal:float:
	get:return body_state.size_goal
	set(value):body_state.size_goal=value
var size_velocity:float:
	get:return body_state.size_velocity
	set(value):body_state.size_velocity=value
var speed:float:
	get:return body_state.speed
	set(value):body_state.speed=value
var gravity_scale_value:float:
	get:return body_state.gravity_scale
	set(value):body_state.gravity_scale=value
var local_history_epoch:int:
	get:return body_state.body_history_epoch
	set(value):body_state.body_history_epoch=value
var magic_stasis_remaining:=0.
var stasis_velocity:=Vector3.ZERO
func in_stasis()->bool:return magic_stasis_remaining>0.
func begin_magic_stasis(seconds:float)->bool:
	if in_stasis() or portal_in_transit or action=="BIRTH" or not is_finite(seconds) or seconds<1. or seconds>5.:return false
	stasis_velocity=velocity;window_slide.clear(self,true);velocity=Vector3.ZERO;magic_stasis_remaining=seconds
	return true
func end_magic_stasis():
	if not in_stasis():return
	magic_stasis_remaining=0.;velocity=stasis_velocity;portal_flight=maxf(portal_flight,.12)
var portal_flight:float:
	get:return body_state.portal_flight
	set(value):body_state.portal_flight=value
const BodyWindowSlide=preload("res://mechanics/window_slide_3d.gd")
var window_slide:BodyWindowSlide:
	get:return body_state.window_slide
var portal_in_transit:bool:
	get:return body_state.passive_portal_in_transit
	set(value):body_state.passive_portal_in_transit=value
var _portal_layer:int:
	get:return body_state.passive_portal_layer
	set(value):body_state.passive_portal_layer=value
var _portal_mask:int:
	get:return body_state.passive_portal_mask
	set(value):body_state.passive_portal_mask=value
var ai_enabled:=true
# F6 source membership is separate from temporary ability to act.
# This foundation is dormant unless a registered shared frame is supplied.
var control_source:="NONE"
var control_sprint:float:
	get:return body_state.sprint
	set(value):body_state.sprint=value
var control_air:float:
	get:return body_state.air
	set(value):body_state.air=value
func accepts_player_input()->bool:
	return not ai_enabled and control_source=="PLAYER" and visible and not portal_in_transit and not in_stasis() and action!="BIRTH"
func configure_control(next_ai:bool,source:String)->bool:
	if source not in ["NONE","PLAYER"] or portal_in_transit or action=="BIRTH":return false
	ai_enabled=next_ai;control_source=source
	if not ai_enabled and source=="PLAYER":
		# Cancel authored autonomous choreography, never the body's identity,
		# collider, position, momentum, scale, effects or custody.
		action="ROAM";roaming_goal=Vector3.INF;turn_time=0.
	control_sprint=0.;control_air=0.
	return true

var age:=0.
var phase:float:
	get:return body_state.phase
	set(value):body_state.phase=value
var amount:float:
	get:return body_state.amount
	set(value):body_state.amount=value
var birth_exit:=Vector3.INF
var roaming_goal:=Vector3.INF
var first:=false
var curious:=false
var linger:=0.
var region:=""
var rng:=RandomNumberGenerator.new()
var turn_time:=0.
var action:="BIRTH"
var portal_origin:=false
var portal_flee_goal:=Vector3.INF
var visual_color:=Color.WHITE
var color_strength:=0.
func setup(id:String,at:Vector3,exit:Vector3,scale_value:float,palette:Dictionary):
	entity_id=id;name=id;position=at;birth_exit=exit;body_size=scale_value
	speed=float(palette.get("speed",1.25));gravity_scale_value=float(palette.get("gravity",1.))
	body_state.max_health=float(palette.get("max_health",100.));body_state.health=float(palette.get("health",100.))
	ai_enabled=bool(palette.get("ai",true));control_source=str(palette.get("control_source","NONE")) if not ai_enabled else "NONE"
	var color:Variant=palette.get("color");visual_color=color if color is Color else Color.WHITE
	var strength:Variant=palette.get("strength");color_strength=float(strength) if strength!=null else 0.
	rng.seed=absi(id.hash())
	first=id=="LUNA_LAKE_COPY"
	curious=not first and id.get_slice("_",3).to_int()%5==3
	linger=1.25 if first else rng.randf_range(40.,54.)
	region="DUPLICATION_LAKE"
func _ready():
	collision_layer=4;collision_mask=1|2|4|8;floor_snap_length=.15;safe_margin=.025
	_portal_layer=collision_layer;_portal_mask=collision_mask
	collider=CollisionShape3D.new();add_child(collider)
	girl=Model.new();add_child(girl)
	var bound:=body_state.bind_native(self,girl,collider)
	assert(bound)
	size_goal=body_size
	_write_size(body_size)
	var mat:ShaderMaterial=girl.rig.get_node("body").material_override
	mat.set_shader_parameter("fabric_tint",visual_color);mat.set_shader_parameter("recolor_strength",color_strength)
func resize(value:float):
	size_goal=clampf(value,.55,1.55)
func _write_size(value:float):
	body_size=value
	var s:=collider.shape as CapsuleShape3D
	if s==null:s=CapsuleShape3D.new();collider.shape=s
	s.radius=.21*.70/1.05*value;s.height=1.42*.70/1.05*value
	collider.position.y=s.height*.5;girl.scale=Vector3.ONE*.70*value
func _fits_size(value:float)->bool:
	var shape:=CapsuleShape3D.new();shape.radius=.21*.70/1.05*value;shape.height=1.42*.70/1.05*value
	var q:=PhysicsShapeQueryParameters3D.new();q.shape=shape;q.transform=Transform3D(Basis.IDENTITY,global_position+Vector3.UP*(shape.height*.5+.053));q.exclude=[get_rid()];q.collision_mask=1|2|4|8
	return get_world_3d().direct_space_state.intersect_shape(q,1).is_empty()
func _step_size(dt:float):
	if absf(body_size-size_goal)<.001 and absf(size_velocity)<.005:
		if body_size!=size_goal:_write_size(size_goal)
		size_velocity=0.;return
	size_velocity+=(size_goal-body_size)*175.*dt;size_velocity*=exp(-dt*15.)
	var next:=clampf(body_size+size_velocity*dt,.55,1.55)
	if next<=body_size or _fits_size(next):_write_size(next)
	else:
		size_velocity=0.
		if size_goal<=body_size or _fits_size(size_goal):_write_size(size_goal)
		else:size_goal=body_size
func begin_portal_route():
	if in_stasis():return
	window_slide.clear(self,true);local_history_epoch+=1;portal_in_transit=true;_portal_layer=collision_layer;_portal_mask=collision_mask
	collision_layer=0;collision_mask=0;velocity=Vector3.ZERO;hide()
func finish_portal_route(at:Vector3,v:Vector3):
	window_slide.clear(self,true);global_position=at;velocity=v
	collision_layer=_portal_layer;collision_mask=_portal_mask;portal_in_transit=false
	portal_flight=.34 if not v.is_zero_approx() else 0.
	region="DUPLICATION_LAKE" if position.x>20. else "MEADOWS"
	action="ROAM";roaming_goal=Vector3.INF;girl.reset_motion();show()
func advance(real_dt:float,player:CharacterBody3D,gate:Vector3,meadow_exit:Vector3,pace:=1.,player_present:=true,shared_input:Dictionary={}):
	if pace<=0. or portal_in_transit or in_stasis():return
	var dt:=real_dt*pace
	age+=dt
	_step_size(dt)
	if has_meta(&"temporal_discrete"):
		velocity=Vector3.ZERO;girl.motion_pose(phase,0.,age,0.,0.,0.,dt,Vector3.ZERO,true);return
	var controlled:=bool(shared_input.get("authorized",false)) and accepts_player_input()
	var input:=Vector2.ZERO
	if controlled and shared_input.get("axis") is Vector2:
		var candidate:Vector2=shared_input.axis
		if candidate.is_finite():input=candidate.limit_length()
	var dest:=Vector3.INF
	var running:=false
	var rooted:=has_meta("alchemy_rooted")
	if window_slide.knockdown.active() or rooted:pass
	elif controlled:
		running=bool(shared_input.get("sprint",false))
	elif action=="BIRTH":
		if age>=.85:dest=birth_exit
		if position.distance_to(birth_exit)<.20:
			action="SURPRISE" if first else "WATCH" if curious else "ROAM"
			age=0.
	elif action in ["PORTAL_SURPRISE","PORTAL_FLEE"]:
		# A real interrupted double first clears the aperture ballistically,
		# then looks back and runs away through actual collision. It remains
		# a normal registered clone afterwards, never a disappearing prop.
		if not ai_enabled:
			action="ROAM";age=0.;roaming_goal=Vector3.INF;turn_time=0.
		elif portal_flight>0. or age<.90:
			action="PORTAL_SURPRISE"
			if player_present and is_on_floor():_face(player.global_position-global_position,dt)
		elif age<3.6 and portal_flee_goal.is_finite() and global_position.distance_to(portal_flee_goal)>.20:
			action="PORTAL_FLEE";dest=portal_flee_goal;running=true
		else:
			action="ROAM";age=0.;roaming_goal=Vector3.INF;turn_time=0.
	elif ai_enabled and region=="DUPLICATION_LAKE":
		if player_present and first and age<1.25:
			action="SURPRISE";_face(player.position-position,dt)
		elif player_present and curious and age<6.4 and player.position.x>20.:
			action="WATCH" if age<1.4 else "IMITATE"
			if age<1.4:_face(player.position-position,dt)
			else:
				var p:=player.position+Vector3(.9,0,.4)
				if Stage.BANK.has_point(Stage.source_point(p)) and Stage.depth_at(Stage.source_point(p))<1.:dest=p
		elif age<linger:
			action="ROAM"
			turn_time-=dt
			if turn_time<=0. or position.distance_to(roaming_goal)<.25:
				var px:=Stage.source_point(position)
				var x:=clampf(px.x+rng.randf_range(-120,120),Stage.BANK.position.x+45,Stage.BANK.end.x-45)
				roaming_goal=Stage.ground_point(Vector2(x,clampf(Stage.shore_y(x)+rng.randf_range(48,170),300,700)))
				turn_time=rng.randf_range(2.,5.)
			dest=roaming_goal
		else:
			action="FLEE";running=true
			var p:=Stage.source_point(position)
			dest=Stage.ground_point(Vector2(p.x,680)) if p.y<655. else gate
			if position.distance_to(gate)<.33:
				var owner:Node=get_parent()
				if is_instance_valid(owner) and owner.lake.private_group_enabled():
					if owner.lake.private_autonomous_exit(self,meadow_exit):return
				else:
					window_slide.clear(self,true);local_history_epoch+=1;position=meadow_exit+Vector3.UP*.1;velocity=Vector3.ZERO;region="MEADOWS";action="ROAM";age=0.;roaming_goal=position;girl.reset_motion()
	elif ai_enabled:
		turn_time-=dt
		if turn_time<=0. or position.distance_to(roaming_goal)<.2:
			var p:=Vector2(1110,345)+Vector2(rng.randf_range(-100,-15),rng.randf_range(-20,75))
			roaming_goal=preload("res://world/hybrid_stage.gd").ground_point(p)
			turn_time=rng.randf_range(3.,7.)
		dest=roaming_goal
	var direction:=Vector3.ZERO
	if dest.is_finite():direction=position.direction_to(Vector3(dest.x,position.y,dest.z))
	if controlled:direction=Vector3(input.x,0.,input.y)
	elif not ai_enabled and action!="BIRTH":direction=Vector3.ZERO
	var fallen_before:=window_slide.knockdown.active()
	var effect_speed:float=(2. if has_meta("alchemy_energy_active") else 1.)*(.5 if has_meta("alchemy_chill_active") else 1.)*(.52 if has_meta("alchemy_titan_active") else 1.)
	var target:=Vector3.ZERO if fallen_before else direction*speed*effect_speed*(1.9 if running else .75)
	var w:Node=get_parent()
	if controlled:
		control_sprint=move_toward(control_sprint,1. if running and not direction.is_zero_approx() else 0.,dt*5.5)
		var stage:Node=w.lake.cave if region=="DUPLICATION_LAKE" else w.lake.meadow
		var wet:bool=stage.liquid_contact(position) if stage.has_method("liquid_contact") else stage.in_water(position)
		target=direction*speed*effect_speed*lerpf(1.,2.45/1.25,control_sprint)*(.58 if wet else 1.)
		if fallen_before or rooted:target=Vector3.ZERO
	portal_flight=maxf(0.,portal_flight-dt)
	window_slide.before_drive(self,dt)
	if portal_flight<=0.:
		var accel:=29. if controlled and target.is_zero_approx() else 22.
		if controlled:
			var planar:=Vector2(velocity.x,velocity.z).move_toward(Vector2(target.x,target.z),dt*accel)
			velocity.x=planar.x;velocity.z=planar.y
		else:
			velocity.x=move_toward(velocity.x,target.x,dt*accel)
			velocity.z=move_toward(velocity.z,target.z,dt*accel)
	elif controlled and not direction.is_zero_approx() and not fallen_before and not rooted:
		var planar:=Vector2(velocity.x,velocity.z).move_toward(Vector2(target.x,target.z),dt*4.5)
		velocity.x=planar.x;velocity.z=planar.y
	if is_on_floor() and (portal_flight<=0. or velocity.y<=0.):
		velocity.y=4.10 if controlled and bool(shared_input.get("jump",false)) and not rooted and not fallen_before else 0.
	else:
		var field:float=w.gameplay.gravity_for("AFFECTS_CREATURES") if is_instance_valid(w.gameplay) else 1.
		velocity.y-=19.*gravity_scale_value*field*dt
	window_slide.add_to_body(self)
	if rooted:velocity.x=0.;velocity.z=0.
	var previous:=position
	var incoming:=velocity
	velocity*=pace
	move_and_slide()
	velocity/=pace
	window_slide.after_sweep(self)
	if is_instance_valid(w.gameplay) and w.gameplay.portals.step_clone(self,previous,incoming):window_slide.clear(self,true);return
	var actual:Vector3=(position-previous)/maxf(dt,.001)
	var distance:=Vector2(actual.x,actual.z).length()*dt
	if window_slide.knockdown.active():girl.rotation.y=window_slide.knockdown.yaw
	elif distance>.001:_face(actual,dt)
	amount=move_toward(amount,clampf(distance/maxf(dt*speed,.001),0.,1.),dt*9.)
	var gait:=control_sprint if controlled else 1. if running else 0.
	if is_on_floor():phase=fposmod(phase+distance/(Model.Gait.cycle(gait)*girl.scale.x),1.)
	if controlled:
		control_air=move_toward(control_air,0. if is_on_floor() else 1.,dt*10.)
		girl.motion_pose(phase,amount,age,gait,control_air,clampf(actual.y/4.,-1.,1.),dt,actual,is_on_floor())
	else:girl.motion_pose(phase,amount,age,gait,0. if is_on_floor() else 1.,0.,dt,actual,is_on_floor())
	if window_slide.knockdown.active():girl.present_knockdown(window_slide.knockdown)
	else:girl.present_window_brace(window_slide.velocity)
	if fallen_before and not window_slide.knockdown.active():girl.reset_motion()
func _face(direction:Vector3,dt:float):
	if Vector2(direction.x,direction.z).length()>.01:girl.rotation.y=lerp_angle(girl.rotation.y,atan2(direction.x,direction.z),1.-exp(-dt*12.))
