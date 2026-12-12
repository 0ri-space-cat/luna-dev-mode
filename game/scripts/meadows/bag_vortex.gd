extends CanvasLayer
## A transient P06 visit. The meadow and its inventory stay frozen at departure.
const Drift = preload("res://scripts/runtime2d/vortex_drift.gd")
const Effect = preload("res://assets/meadows_slice/fx/bag_vortex.gdshader")
const Profile = preload("res://scripts/runtime2d/consumable_profile_2d.gd")
const ENTRY := 1.65
const RETURN := .85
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
var idle_phase := 0.0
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
	cutout.texture = sprite.texture
	cutout.flip_h = sprite.flip_h
	# Keep the existing hair and fabric animation moving while the world is paused.
	if sprite.material is ShaderMaterial:
		cutout.material = sprite.material.duplicate()
		idle_phase = home.moon.idle_time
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

func _render(view: Vector2) -> void:
	screen.size = view
	var t := elapsed
	var pull := smoothstep(.35,1.47,t)
	var arrive := smoothstep(1.41,2.04,t)
	var out := smoothstep(ENTRY+duration,ENTRY+duration+RETURN,t)
	var fade := smoothstep(1.30,1.65,t) * (1.-out)
	var bag: TextureRect = home.hud._bag_art
	if cutout.material is ShaderMaterial:
		cutout.material.set_shader_parameter("idle_phase",idle_phase+t+pull*1.6)
	home.hud._layout_bag()
	bag.position += Vector2(sin(t*81.),cos(t*57.))*3.*sin(PI*clampf(t/1.45,0.,1.))
	home.hud.visible = fade < .99
	var aperture := (bag.position + bag.size*Vector2(.5,.31))/view
	fx.set_shader_parameter("age",t)
	fx.set_shader_parameter("center",aperture)
	fx.set_shader_parameter("radius",(.085*smoothstep(.14,.66,t)+2.7*smoothstep(1.36,1.68,t))*(1.-arrive))
	fx.set_shader_parameter("void_mix",fade)
	fx.set_shader_parameter("travel",travel)
	var center := start.lerp(aperture,pull)
	center.y -= .10*sin(PI*pull)
	var factor := 1.0-pow(pull,2.0)
	var angle := -.56*sin(PI*pull)+2.3*pull*pull
	if t >= 1.47:
		var float_at := Vector2(.5,.5)+Vector2(tanh(travel.x)*.31,tanh(travel.y)*.25+.026*sin(t*1.7))
		center = float_at.lerp(start,out)
		factor = lerpf(.55*arrive,1.,out)
		angle = (.17*sin(t*1.44)+drift.x*.24)*(1.-out)
	cutout.position = center * view
	cutout.scale = start_size * view.y * maxf(.001,factor) / cutout.texture.get_size()
	cutout.rotation = angle
