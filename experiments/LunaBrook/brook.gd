extends Node3D
const Land = preload("res://grove/relief.gd")
const Luna = preload("res://luna/luna.gd")
const START = Vector3(.105,0,2.21)
const FINISH = Vector3(3.43,0,-2.14)
const FOCUS = Vector3(0,.77,0)

var camera:Camera3D
var girl:Node3D
var world:Node3D
var clock := 0.
var walk := false
var travel := 0.
var walking_weight := 0.
var fluids = []
var lawn:ShaderMaterial
var leaves:ShaderMaterial
var route := Curve3D.new()
var view := 1

func _ready():
	RenderingServer.set_default_clear_color(Color("89ccf7"))
	if has_node("Brook"):
		world = $Brook
		camera = $Camera
		girl = $Luna
	else:
		camera=Camera3D.new()
		camera.name="Camera"
		add_child(camera)
		world=Node3D.new()
		world.name="Brook"
		add_child(world)
		Land.new().build(world)
		preload("res://grove/spray.gd").new().build(world)
		preload("res://grove/scenery.gd").new().build(world)
		girl = Luna.new()
		girl.name="Luna"
		add_child(girl)
	camera.current = true
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	for n in ["Waterfall","Pool","Foam"]:
		fluids.append(world.get_node(n).mesh.surface_get_material(0))
	lawn=world.get_node("Clearing").mesh.surface_get_material(0)
	leaves=world.get_node("Grasses").mesh.surface_get_material(0)
	route.bake_interval=.027
	route.add_point(START,Vector3.ZERO,Vector3(1.96,0,-.4))
	route.add_point(FINISH,Vector3(-.83,0,1.78))
	reset()

func reset():
	travel = 0.
	walk = false
	walking_weight = 0.
	view = 1
	girl.rotation.y = .35
	_process(0.)

func _unhandled_key_input(e):
	if not e.pressed or e.echo: return
	match e.physical_keycode:
		KEY_1,KEY_2,KEY_3: view = 1+e.physical_keycode-KEY_1
		KEY_SPACE: walk = not walk
		KEY_R: reset()
		KEY_4: get_tree().change_scene_to_file("res://studio.tscn")

func _process(delta):
	clock += delta
	walking_weight=move_toward(walking_weight,1. if walk else 0.,delta*3.35)
	# A presentation loop only. Ease out and back over the same bank.
	travel+=delta*walking_weight
	var length=route.get_baked_length()
	var half_trip=length/.856+.58
	var u=fposmod(travel/half_trip,2.)
	var t=1.-absf(1.-u)
	var ramp=.58/half_trip
	var q=minf(t,1.-t)
	var portion=(q*q/(2.*ramp) if q<ramp else q-.5*ramp)/(1.-ramp)
	var s=length*(portion if t<.5 else 1.-portion)
	var path_length=2.*length*floor(travel/(2.*half_trip))+(s if u<1. else 2.*length-s)
	var ground_point=route.sample_baked(s,true)
	var direction=route.sample_baked(minf(length,s+.03))-route.sample_baked(maxf(0.,s-.03))
	if u>=1.: direction=-direction
	if walk:
		var facing=atan2(direction.x,direction.z)
		girl.rotation.y=lerp_angle(girl.rotation.y,facing,1.-exp(-delta*8.6))
	var x=ground_point.x
	var z=ground_point.z
	girl.position=Vector3(x,Land.ground(x,z),z)
	girl.pose(path_length/Luna.CYCLE_DISTANCE,walking_weight*smoothstep(0.,ramp,q),clock)
	lawn.set_shader_parameter("feet",Vector2(x,z))
	leaves.set_shader_parameter("wind",clock)
	leaves.next_pass.set_shader_parameter("wind",clock)
	for fluid in fluids: fluid.set_shader_parameter("flow_time",clock)
	var aim=FOCUS
	var rot=Vector3(-.45559867,0,0)
	var height=8.28
	if view==2:
		aim=girl.position+Vector3(-.84,1.23,-.15)
		rot=Vector3(-.385,-.107,0)
		height=5.28
	if view==3:
		aim=Vector3(-1.70,.64,-.93)
		rot=Vector3(-.57,.32,0)
		height=7.65
	camera.rotation=rot
	camera.size=height
	camera.position=aim+camera.basis.z*32.
