extends Node
## A temporal projection is presentation only: no bodies, collisions, AI,
## inventories or clone IDs. Every echo comes from a registered visible sprite.
const EchoShader=preload("res://assets/meadows_slice/fx/temporal_echo.gdshader")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Ground=preload("res://scripts/meadows/meadow_ground_contour.gd")
const MAX_SUBJECTS:=28
const ECHOS_PER_SUBJECT:=3
const COLORS:=[Color("#a8e7ff"),Color("#e4c9ff"),Color("#ffe6b4")]
const ESCAPE_DURATION:=.82
const ESCAPE_ARRIVAL:=.50
var view:Node
var echoes:Dictionary={}
var clock_age:=0.0
var _rng:=RandomNumberGenerator.new()
var _subjects:Dictionary={}
var escape_age:=-1.0
var escape_direction:=Vector2.ZERO
var escape_sprite:Sprite2D
var escape_trail:Array[Sprite2D]=[]
var veil:ColorRect
var exit_layer:CanvasLayer
var escape_finished:=false

func setup(world:Node) -> void:
	view=world
	_rng.randomize()
	exit_layer=CanvasLayer.new()
	exit_layer.layer=71
	add_child(exit_layer)
	veil=ColorRect.new()
	veil.color=Color(0.055,0.03,0.10,0.0)
	veil.mouse_filter=Control.MOUSE_FILTER_IGNORE
	exit_layer.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	veil.hide()

func escaping() -> bool:return escape_age>=0.0

func _copy_geometry(target:Sprite2D,source:Sprite2D) -> void:
	target.texture=source.texture
	target.centered=source.centered
	target.offset=source.offset
	target.hframes=source.hframes
	target.vframes=source.vframes
	target.frame=source.frame
	target.region_enabled=source.region_enabled
	target.region_rect=source.region_rect
	target.flip_h=source.flip_h
	target.flip_v=source.flip_v
	target.texture_filter=source.texture_filter

func _make_echoes(id:String) -> Array:
	var result:Array=[]
	for i in ECHOS_PER_SUBJECT:
		var sprite:=Sprite2D.new()
		sprite.name="TimeEcho"
		var material:=ShaderMaterial.new()
		material.shader=EchoShader
		sprite.material=material
		view.layer.add_child(sprite)
		sprite.z_index=0
		sprite.hide()
		result.append(sprite)
	echoes[id]=result
	return result

func clear() -> void:
	for id in echoes.keys():_remove(id)
	for id in _subjects.keys():_release_subject(id)

func _release_subject(id:String) -> void:
	var body:Body=view.entities.get_entity(id)
	if is_instance_valid(body):
		body.remove_meta(&"temporal_discrete")
		body.remove_meta(&"temporal_facing")
	_subjects.erase(id)

func _remove(id:String) -> void:
	for sprite in echoes.get(id,[]):
		if is_instance_valid(sprite):
			sprite.hide()
			sprite.queue_free()
	echoes.erase(id)

func _eligible(body:Body) -> bool:
	if not is_instance_valid(body) or body==view.actor or body.stowed or not body.is_visible_in_tree() or not body.get_parameter("alive"):return false
	if body.record.category in ["prop","item","tool","consumable","food","drink","potion","monolith","tree"]:return false
	if not body.get_parameter("ai_enabled") or body.get_parameter("asleep") or not body.motion.grounded or body.is_attached() or body.has_passenger() or not body._can_act():return false
	if body.has_meta(&"antimemetic_physical") and not view.utility_artifacts.antimemetic.can_perceive(body):return false
	if body.get_world_location_id()!=view.actor.get_world_location_id():return false
	var screen:Vector2=view.get_viewport().get_canvas_transform()*body.global_position
	return view.get_viewport_rect().grow(60.0).has_point(screen)

func _safe(body:Body,p:Vector2) -> bool:
	if view._entity_location(p)!=body.get_world_location_id():return false
	if Ground.contains(body.position) and not Ground.contains(p):return false
	if not body.motion._has_support(p,body.motion.elevation,body.surfaces,true) or not body.fits_walls_at(p,body.motion.elevation,body.foot_radius()) or not body._is_dry(p,body.motion.elevation):return false
	if not view.get_viewport_rect().grow(-30.0).has_point(view.get_viewport().get_canvas_transform()*p):return false
	for id in view.entities.list_ids():
		var other:Body=view.entities.get_entity(id)
		if is_instance_valid(other) and other!=body and not other.stowed and other.get_world_location_id()==body.get_world_location_id() and p.distance_to(other.position)<other.foot_radius()+body.foot_radius()+10.0:return false
	return true

func _candidate(body:Body,origin:Vector2,others:Array) -> Vector2:
	# Several independently sampled, plausible occupations of the same
	# local space. No collinear velocity trail or invented extra actor.
	for attempt:int in 28:
		var p:=origin+Vector2.from_angle(_rng.randf_range(0.0,TAU))*_rng.randf_range(115.0,350.0)
		if not _safe(body,p):continue
		var spaced:=true
		for other:Vector2 in others:
			if p.distance_to(other)<85.0:spaced=false
		if spaced:return p
	return Vector2.INF

func _jump(body:Body,state:Dictionary) -> void:
	var previous:Vector2=body.position
	var candidates:Array=[previous]
	for i in 3:
		var p:=_candidate(body,previous,candidates)
		if p.is_finite():candidates.append(p)
	if candidates.size()<2:return
	var chosen:Vector2=candidates.pop_at(_rng.randi_range(1,candidates.size()-1))
	# Orientation is another sampled state, not the displacement vector.
	# Side-facing creatures retain their authored cels; directional heroes
	# can use every existing facing. Never keep one side for >2 jumps.
	var old:Vector2=state.get("facing",Vector2.ZERO)
	var side:float=-1.0 if _rng.randf()<.5 else 1.0
	if not old.is_zero_approx() and signf(old.x)==side and int(state.get("same_side",0))>=1:side=-side
	state.same_side=int(state.get("same_side",0))+1 if signf(old.x)==side else 0
	var facing:=Vector2(side,0.0)
	if body.record.category=="player":
		facing=Vector2(side,float(_rng.randi_range(-1,1))).normalized()
	state.facing=facing
	body.set_meta(&"temporal_facing",facing)
	var alternatives:Array=[]
	for i in candidates.size():alternatives.append(_rng.randf()<.5)
	state.alternative_left=alternatives
	# Actual entity moves; collision/AI identity and data remain unchanged.
	body.position=chosen
	body.motion.reset_on_surface(chosen,body.motion.elevation)
	body.direction=Vector2.ZERO
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body._sync_projection()
	state.positions=candidates
	state.jumps=int(state.jumps)+1

func physics_tick(dt:float) -> void:
	if not is_instance_valid(view):return
	if not view.world_clock.superposition_active() or escaping() or view.actor.stowed or not view.pause_world.mode.is_empty():
		for id in _subjects.keys():_release_subject(id)
		return
	var keep:Dictionary={}
	for id in view.entities.list_ids():
		if keep.size()>=MAX_SUBJECTS:break
		var body:Body=view.entities.get_entity(id)
		if not _eligible(body):continue
		keep[id]=true
		if not _subjects.has(id):
			_subjects[id]={"left":0.0,"positions":[],"jumps":0}
			body.set_meta(&"temporal_discrete",true)
		var state:Dictionary=_subjects[id]
		state.left=float(state.left)-dt
		if state.left<=0.0:
			_jump(body,state)
			state.left=_rng.randf_range(.13,.25)
	for id in _subjects.keys():
		if not keep.has(id):_release_subject(id)

func present(dt:float) -> void:
	if not is_instance_valid(view):return
	var active:bool=view.world_clock.superposition_active() and not escaping() and not view.actor.stowed and view.observer.luna_eyes_open and not view._underside_figure_active and view.pause_world.mode.is_empty()
	if not active:
		for id in echoes.keys():_remove(id)
		return
	clock_age+=dt
	var keep:Dictionary={}
	for id in view.entities.list_ids():
		if keep.size()>=MAX_SUBJECTS:break
		var b:Body=view.entities.get_entity(id)
		if not _eligible(b):continue
		var art:Sprite2D=view._visual_for_target(id)
		if not is_instance_valid(art) or not art.is_visible_in_tree() or art.texture==null:continue
		keep[id]=true
		var group:Array=echoes[id] if echoes.has(id) else _make_echoes(id)
		var sampled:Vector2=b.get_meta(&"temporal_facing",Vector2.ZERO)
		# Body-bound fauna and hero cels own their offsets and pose; simple
		# sprite species use the same facing sample through this fallback.
		if not sampled.is_zero_approx() and b.record.category!="player" and not art.has_method("_update_cel"):
			var flip_left:=sampled.x<0.0
			if art.flip_h!=flip_left:
				art.flip_h=flip_left
				art.offset.x=-art.offset.x
		var seed:float=float(absi(id.hash())%71)/71.0
		for i in ECHOS_PER_SUBJECT:
			var ghost:Sprite2D=group[i]
			var phase:=fposmod(clock_age*1.35+float(i)/3.0+seed,1.0)
			var positions:Array=_subjects.get(id,{}).get("positions",[])
			var candidate:Vector2=positions[i] if i<positions.size() else Vector2.INF
			var offset:Vector2=candidate-b.position if candidate.is_finite() else Vector2.ZERO
			_copy_geometry(ghost,art)
			var alternative:Array=_subjects.get(id,{}).get("alternative_left",[])
			if b.record.category!="player" and i<alternative.size() and ghost.flip_h!=bool(alternative[i]):
				ghost.flip_h=bool(alternative[i])
				ghost.offset.x=-ghost.offset.x
			ghost.global_transform=art.global_transform
			ghost.global_position+=offset
			# Asynchronous overlapping pulses, not rapid flashing.
			var alpha:=pow(sin(phase*PI),1.4)*.43
			ghost.material.set_shader_parameter("echo_tint",Color(COLORS[i],alpha))
			ghost.visible=offset.length()>35.0 and alpha>.025
	for id in echoes.keys():
		if not keep.has(id):_remove(id)

func try_escape(movement:Vector2) -> bool:
	if escaping() or not view.world_clock.superposition_active() or not view.world_clock.affects_luna or movement.length_squared()<.04:return false
	if not view._can_use_scene_controls(true) or view.actor.stowed or view.actor.is_attached() or view.actor.has_passenger():return false
	if (is_instance_valid(view.notebook) and view.notebook.has_focus_mode()) or (is_instance_valid(view.remote) and view.remote.has_focus_mode()):return false
	var source:Sprite2D=view.moon._sprite
	if not is_instance_valid(source) or source.texture==null:return false
	clear()
	escape_finished=false
	view.fire.cancel_windup()
	view._cancel_pointer_gesture()
	view.apply_player_input(Vector2.ZERO)
	view.moon.show_pose(movement,12.0,true,view.actor.motion.elevation)
	escape_direction=movement.normalized()
	escape_sprite=Sprite2D.new()
	exit_layer.add_child(escape_sprite)
	_copy_geometry(escape_sprite,source)
	escape_sprite.transform=source.get_global_transform_with_canvas()
	escape_sprite.z_index=1
	for i in 3:
		var afterimage:=Sprite2D.new()
		exit_layer.add_child(afterimage)
		_copy_geometry(afterimage,source)
		afterimage.transform=escape_sprite.transform
		var m:=ShaderMaterial.new()
		m.shader=EchoShader
		m.set_shader_parameter("echo_tint",Color(COLORS[i],.26-.06*i))
		afterimage.material=m
		afterimage.hide()
		escape_trail.append(afterimage)
	view.actor.hide()
	view.actor.set_physics_process(false)
	view.hud.hide()
	veil.show()
	veil.z_index=2
	escape_age=0.0
	return true

func tick_escape(dt:float) -> void:
	if not escaping():return
	escape_age+=dt
	# Keep the camera fixed: Luna really passes beyond the visible frame.
	escape_sprite.position+=escape_direction*dt*(2200.0+escape_age*2500.0)
	for i in escape_trail.size():
		var echo:Sprite2D=escape_trail[i]
		echo.position=escape_sprite.position-escape_direction*minf(escape_age*900.0,(i+1)*82.0)
		echo.visible=not escape_finished and escape_age>.04*(i+1)
	veil.color=Color(1.0,1.0,1.0,smoothstep(.24,ESCAPE_ARRIVAL,escape_age))
	if escape_age>=ESCAPE_ARRIVAL and not escape_finished:
		escape_finished=true
		view.white_void.enter()
		escape_sprite.hide()
		for echo in escape_trail:echo.hide()
	if escape_finished:veil.color.a=1.0-smoothstep(ESCAPE_ARRIVAL,ESCAPE_DURATION,escape_age)
	if escape_age>=ESCAPE_DURATION:
		veil.hide()
		escape_sprite.queue_free()
		for echo in escape_trail:echo.queue_free()
		escape_trail.clear()
		escape_age=-1.0
