extends CanvasLayer
## A transient P06 visit. The meadow and its inventory stay frozen at departure.
const Drift = preload("res://alpha2d/scripts/runtime2d/vortex_drift.gd")
const Effect = preload("res://alpha2d/assets/meadows_slice/fx/bag_vortex.gdshader")
const Profile = preload("res://alpha2d/scripts/runtime2d/consumable_profile_2d.gd")
const Palette = preload("res://alpha2d/scripts/meadows/luna_palette.gd")
const POSES = preload("res://alpha2d/assets/meadows_slice/characters/luna/interactions/bag-vortex.webp")
const ENTRY := 2.15
const LAND := 1.04
const RETURN := ENTRY + LAND
# Torso anchors in flight, then the common sole line for both crouches and standing.
const PIVOT := [Vector2(117,143),Vector2(93,143),Vector2(93,143),
	Vector2(98,290),Vector2(98,290),Vector2(98,290)]
var palette := Palette.new()
var contact := Sprite2D.new()
var duration := float(Profile.RECIPES["ALC-R42"][0].value)
var elapsed := 0.0
var drift := Vector2.ZERO
var travel := Vector2.ZERO
var home
var previous_mode: int
var start := Vector2.ZERO
var start_size := Vector2.ZERO
var cutout := Sprite2D.new()
var screen := ColorRect.new()
var fx := ShaderMaterial.new()
var foot := Vector2.ZERO
var was_open := false

func begin(scene) -> void:
	home = scene
	layer = 12
	process_mode = Node.PROCESS_MODE_ALWAYS
	home.add_child(self)
	var sprite: Sprite2D = home.moon._sprite
	var rect := sprite.get_global_transform_with_canvas() * sprite.get_rect()
	var view := get_viewport().get_visible_rect().size
	start = rect.get_center() / view
	start_size = rect.size / view.y
	foot = home.moon.get_global_transform_with_canvas().origin / view
	cutout.texture = POSES
	cutout.hframes = 3
	cutout.vframes = 2
	cutout.centered = false
	cutout.material = palette.pose_material
	palette.pose_material.set_shader_parameter("vortex_hair",true)
	contact.texture = home.moon._shadow
	cutout.modulate = sprite.modulate * home.moon.modulate
	cutout.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	home.moon.hide()
	previous_mode = home.process_mode
	home.process_mode = Node.PROCESS_MODE_DISABLED
	was_open = home.hud.bag_open
	home.hud.bag_open = true
	fx.shader = Effect
	screen.material = fx
	screen.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(screen)
	add_child(contact)
	add_child(cutout)
	_render(view)

func _input(_event: InputEvent) -> void:
	get_viewport().set_input_as_handled()

func _process(dt: float) -> void:
	elapsed += dt
	if elapsed >= ENTRY + duration + RETURN:
		home._bag_capacity = "0"
		home.hud.show()
		home.hud.bag_open = was_open
		home.moon.show()
		home.process_mode = previous_mode
		home.vortex = null
		queue_free()
		return
	if elapsed >= ENTRY and elapsed < ENTRY + duration:
		var drive: Vector2 = home._route_input if home._driven else home._keyboard_movement()
		drift = Drift.advance(drift,drive,Input.is_physical_key_pressed(KEY_SPACE),dt)
		travel += drift * dt * .34
	_render(get_viewport().get_visible_rect().size)

func _pose(frame: int, anchor: Vector2, height: float, angle: float) -> void:
	cutout.frame = frame
	palette.select("interactions/bag-vortex", frame)
	cutout.offset = -PIVOT[frame] * 2.0
	cutout.position = anchor
	cutout.rotation = angle
	cutout.scale = Vector2.ONE * (maxf(height,.01) / 564.0)
	cutout.visible = height > 1.0

func _render(view: Vector2) -> void:
	screen.size = view
	var t := elapsed
	var back := t - ENTRY - duration
	# Run the exact same aperture curve and spiral backwards into the open bag.
	var phase := clampf(ENTRY - maxf(0.,back),0.,minf(t,ENTRY))
	var bag: TextureRect = home.hud._bag_art
	home.hud._layout_bag()
	bag.position += Vector2(sin(phase*81.),cos(phase*57.))*3.*sin(PI*clampf(phase/1.45,0.,1.))
	var mouth := bag.position + bag.size*Vector2(.5,.31)
	var expansion := smoothstep(1.33, ENTRY, phase)
	var extent := 2.3 * Vector2(view.x/view.y,1.28).length()
	var radius := .085*smoothstep(.12,.62,phase)+extent*expansion*expansion
	fx.set_shader_parameter("age",t)
	fx.set_shader_parameter("spin",phase)
	fx.set_shader_parameter("center",mouth/view)
	fx.set_shader_parameter("radius",radius)
	fx.set_shader_parameter("travel",travel)
	home.hud.visible = phase < ENTRY
	var h := view.y * start_size.y
	var ground := foot * view
	var rest := ground - Vector2(0,h*.50)
	var land_time := back - ENTRY + .32
	contact.position = ground
	contact.scale = Vector2.ONE * h*.30/contact.texture.get_width()
	contact.modulate.a = .65 * maxf(1.-smoothstep(.06,.48,t),smoothstep(-.24,0.,land_time))
	if land_time >= 0.:
		var frame := 3 if land_time < .47 else (4 if land_time < .97 else 5)
		_pose(frame,ground,h,0.)
	elif t < 1.44:
		var pull := smoothstep(.32,1.42,t)
		var center := rest.lerp(mouth,pull)
		center.y -= .11*view.y*sin(PI*pull)
		_pose(0 if t < .47 else 1,center,h*(1.-pull*pull),-.55*sin(PI*pull)+2.25*pull*pull)
	elif back > .71:
		var launch := clampf((back-.71)/(ENTRY-.32-.71),0.,1.)
		var arc := mouth.lerp(rest,1.-pow(1.-launch,2.))
		arc.y -= view.y*.17*4.*launch*(1.-launch)
		_pose(2 if launch < .62 else 0,arc,h*smoothstep(0.,.70,launch),-.8*(1.-launch))
	else:
		var bob := sin(3.0*t)
		var float_at := Vector2(.5,.5)+Vector2(tanh(travel.x)*.31,tanh(travel.y)*.25+.026*bob)
		var emerge := smoothstep(1.75,2.35,t)*(1.-smoothstep(.05,.70,back))
		var frame := 1 if bob < 0. else 2
		_pose(frame,float_at*view,h*.57*emerge,.17*sin(t*1.44)+drift.x*.24)
