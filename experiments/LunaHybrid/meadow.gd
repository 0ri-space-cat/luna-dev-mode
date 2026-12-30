extends Node3D
const Stage=preload("res://world/painted_stage.gd")
const LunaModel=preload("res://luna/luna.gd")
const SHADOW=preload("res://world/shadow.gdshader")
const START_PIXEL:=Vector2(638,515)
const WALK:=1.75
const RUN:=3.35
const GRAVITY:=19.0
const JUMP:=6.65
const ACCEL:=22.
const STOP:=29.
var stage:Node3D
var camera:Camera3D
var player:CharacterBody3D
var girl:Node3D
var shadow:MeshInstance3D
var shadow_mat:ShaderMaterial
var clock:=0.
var phase:=0.
var amount:=0.
var sprint:=0.
var air:=0.
var start_pos:Vector3
var last_floor:=0.
var last_input:=Vector2.ZERO
var jump_queued:=false
var steps:=0
var reset_count:=0
var physical_size:=1.0
var collider:CollisionShape3D
var view_ratio:=1.0
var camera_ratio:=1.0
var camera_pan:=Vector2.ZERO

func _ready():
	_setup_actions()
	camera=Camera3D.new()
	camera.name="ReferenceCamera"
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=Stage.HEIGHT
	camera.rotation=Vector3(-Stage.PITCH,0,0)
	camera.position=Stage.FOCUS+camera.basis.z*Stage.DISTANCE
	camera.near=.1
	camera.far=100.
	add_child(camera)
	camera.current=true
	stage=Stage.new()
	stage.name="PaintedWorld"
	add_child(stage)
	stage.setup(camera)
	player=CharacterBody3D.new()
	player.name="LunaBody"
	player.collision_layer=2
	player.collision_mask=1
	player.floor_snap_length=.15
	player.floor_max_angle=deg_to_rad(52.)
	player.safe_margin=.025
	add_child(player)
	collider=CollisionShape3D.new()
	collider.name="PhysicalBody"
	var capsule:=CapsuleShape3D.new()
	capsule.radius=.21
	capsule.height=1.42
	collider.shape=capsule
	collider.position.y=.71
	player.add_child(collider)
	girl=LunaModel.new()
	girl.name="Luna"
	girl.scale=Vector3.ONE*1.05
	player.add_child(girl)
	girl.rotation.y=.35
	shadow_mat=ShaderMaterial.new()
	shadow_mat.shader=SHADOW
	shadow=MeshInstance3D.new()
	shadow.name="ContactShadow"
	var q:=PlaneMesh.new()
	q.size=Vector2(1.05,.82)
	shadow.mesh=q
	shadow.material_override=shadow_mat
	shadow.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shadow)
	start_pos=Stage.ground_point(START_PIXEL)+Vector3.UP*.10
	reset_player()

func _setup_actions():
	var bindings:Dictionary={
		"walk_left":[KEY_A,KEY_LEFT],"walk_right":[KEY_D,KEY_RIGHT],
		"walk_forward":[KEY_W,KEY_UP],"walk_back":[KEY_S,KEY_DOWN],
		"sprint":[KEY_SHIFT],"jump":[KEY_SPACE],"reset_meadow":[KEY_R],
		"camera_wide":[KEY_1],"camera_close":[KEY_2]
	}
	for a:String in bindings:
		if not InputMap.has_action(a):InputMap.add_action(a)
		for code:Key in bindings[a]:
			var e:=InputEventKey.new()
			e.physical_keycode=code
			if not InputMap.action_has_event(a,e):InputMap.action_add_event(a,e)

func set_body_size(value:float)->bool:
	if not is_finite(value) or value<.55 or value>1.55:return false
	physical_size=value
	girl.scale=Vector3.ONE*(1.05*value)
	var capsule:=collider.shape as CapsuleShape3D
	capsule.radius=.21*value
	capsule.height=1.42*value
	collider.position.y=.71*value
	girl.reset_motion()
	return true

func set_fabric_color(value:Color,strength:float):
	var material:ShaderMaterial=girl.rig.get_node("body").material_override
	material.set_shader_parameter("fabric_tint",value)
	material.set_shader_parameter("recolor_strength",clampf(strength,0.,1.))

func reset_player():
	player.position=start_pos
	player.velocity=Vector3.ZERO
	amount=0.
	air=0.
	phase=0.
	sprint=0.
	last_floor=0.
	last_input=Vector2.ZERO
	jump_queued=false
	reset_count+=1
	if is_instance_valid(girl):
		reset_visual_motion()

func reset_visual_motion():
	girl.rotation.y=.35
	girl.reset_motion()

func _unhandled_key_input(e:InputEvent):
	if e.is_action_pressed("jump") and not e.is_echo():jump_queued=true
	if e.is_action_pressed("reset_meadow") and not e.is_echo():reset_player()
	if e.is_action_pressed("camera_wide") and not e.is_echo():view_ratio=1.0
	if e.is_action_pressed("camera_close") and not e.is_echo():view_ratio=.72

func _physics_process(dt:float):
	if not is_instance_valid(player):return
	steps+=1
	clock+=dt
	var input:=Input.get_vector("walk_left","walk_right","walk_forward","walk_back")
	last_input=input
	var dir:=Vector3(input.x,0,input.y)
	var active:=input.length_squared()>.001
	sprint=move_toward(sprint,1. if active and Input.is_action_pressed("sprint") else 0.,dt*5.5)
	var speed:=lerpf(WALK,RUN,sprint)
	var planar:=Vector2(player.velocity.x,player.velocity.z).move_toward(input*speed,dt*(ACCEL if active else STOP))
	player.velocity.x=planar.x
	player.velocity.z=planar.y
	if player.is_on_floor():
		player.velocity.y=0.
		if jump_queued:player.velocity.y=JUMP
	else:player.velocity.y-=GRAVITY*dt
	jump_queued=false
	var prev:=player.position
	player.move_and_slide()
	if player.position.y<-2.:
		reset_player()
		return
	var real_velocity:Vector3=(player.position-prev)/maxf(.001,dt)
	var travel:=Vector2(real_velocity.x,real_velocity.z)
	if travel.length()>.12:
		# The BODY follows the physical travel direction. A mild neck
		# turn preserves the expressive 3/4 face without lateral skating.
		var yaw:=atan2(travel.x,travel.y)
		girl.rotation.y=lerp_angle(girl.rotation.y,yaw,1.-exp(-dt*12.))
	var moved:=Vector2(player.position.x-prev.x,player.position.z-prev.z).length()
	var effect:=clampf(moved/maxf(.001,dt*speed),0.,1.)
	amount=move_toward(amount,effect,dt*9.)
	var cycle:=LunaModel.Gait.cycle(sprint)*girl.scale.x
	if player.is_on_floor():phase=fposmod(phase+moved/cycle,1.)
	air=move_toward(air,0. if player.is_on_floor() else 1.,dt*11.)
	var rising:=clampf(player.velocity.y/JUMP,-1.,1.)
	girl.motion_pose(phase,amount,clock,sprint,air,rising,dt,real_velocity,player.is_on_floor())
	var ray:=PhysicsRayQueryParameters3D.create(player.position+Vector3.UP*.21,player.position-Vector3.UP*6.,1)
	ray.exclude=[player.get_rid()]
	var contact:=get_world_3d().direct_space_state.intersect_ray(ray)
	if not contact.is_empty():
		shadow.visible=true
		var point:Vector3=contact.position
		last_floor=point.y
		var altitude:=maxf(0.,player.position.y-point.y)
		shadow.position=point+Vector3.UP*.008
		shadow.scale=Vector3.ONE*physical_size*(1.+.26*altitude)
		shadow_mat.set_shader_parameter("height",altitude)
	else:shadow.visible=false
	stage.animate(clock)
	_update_camera(dt)

func _update_camera(dt:float):
	# Orthographic dolly within the painted field: neither changes the
	# projection angle nor reveals the back of a decorative matte.
	camera_ratio=move_toward(camera_ratio,view_ratio,dt*.72)
	var centre:=player.position+Vector3.UP*.85
	var ref:=Vector2(centre.x,centre.z*Stage.S-(centre.y-Stage.FOCUS.y)*Stage.C)/Stage.UNIT
	var foot:=Vector2(player.position.x,player.position.z*Stage.S-(player.position.y-Stage.FOCUS.y)*Stage.C)/Stage.UNIT
	var half:Vector2=Stage.VIEW*.5*camera_ratio
	var low:Vector2=Stage.ART_BOUNDS.position-Stage.VIEW*.5+half
	var high:Vector2=Stage.ART_BOUNDS.end-Stage.VIEW*.5-half
	# The normal wide composition stays still. At a real elevated ledge
	# or a jump near an edge, frame the entire body using the approved
	# camera reserve. The close camera follows within the same bounds.
	var room:=Vector2(90.,245.)*physical_size
	var need_low:=Vector2(foot.x+room.x-half.x,foot.y+25.-half.y)
	var need_high:=Vector2(foot.x-room.x+half.x,foot.y-room.y+half.y)
	var desired:=Vector2.ZERO.lerp(ref,(1.-smoothstep(.72,1.,camera_ratio)))
	var target:=desired.clamp(need_low,need_high).clamp(low,high)
	camera_pan=camera_pan.lerp(target,1.-exp(-dt*9.)).clamp(need_low,need_high).clamp(low,high)
	if camera_pan.length()<.05 and target.is_zero_approx():camera_pan=Vector2.ZERO
	camera.size=Stage.HEIGHT*camera_ratio
	camera.position=Stage.FOCUS+camera.basis.z*Stage.DISTANCE+(Vector3.RIGHT*camera_pan.x-Vector3(0,Stage.C,-Stage.S)*camera_pan.y)*Stage.UNIT
