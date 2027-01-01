extends Node2D
## Grounded magic threshold, independent of the persistent tool point and
## the interior/session state. The original sprite rises without distortion.
const WORLD_HEIGHT := 230.0 # small clearance above the normal Luna sprite
const WIDTH_FACTOR := 1.0
const DURATION := .70
const RISE_SHADER = preload("res://alpha2d/assets/meadows_slice/fx/luna_door_rise.gdshader")
const LILAC := Color("#d797ff")
const MINT := Color("#aaf7ed")
const CREAM := Color("#fff9d8")

var progress := 1.0
var age := DURATION
var clock := 0.0
var radius := 83.0
var icon: Sprite2D
var _material: ShaderMaterial
var _light: GradientTexture2D
var _dragging := false

func _ready() -> void:
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0,.38,.72,1.0])
	ramp.colors = PackedColorArray([Color(1,1,1,.65),Color(1,1,1,.30),Color(1,1,1,.08),Color(1,1,1,0)])
	_light = GradientTexture2D.new()
	_light.gradient = ramp
	_light.fill = GradientTexture2D.FILL_RADIAL
	_light.fill_from = Vector2(.5,.5)
	_light.fill_to = Vector2(1,.5)
	_light.width = 128
	_light.height = 128

static func open_scale(texture:Texture2D)->Vector2:
	return Vector2(WIDTH_FACTOR,1.)*(WORLD_HEIGHT/float(texture.get_height()))

func bind_sprite(sprite: Sprite2D, settled: bool) -> void:
	icon = sprite
	radius = sprite.texture.get_width()*sprite.scale.x*.59
	_material = ShaderMaterial.new()
	_material.shader = RISE_SHADER
	icon.material = _material
	begin(settled)

func begin(settled := false) -> void:
	age = DURATION if settled else 0.0
	progress = 1.0 if settled else 0.0
	_apply()

func ready_to_use() -> bool:
	return age >= DURATION

func tick(delta: float, dragging := false) -> void:
	clock += maxf(0.0,delta)
	age = minf(DURATION,age+maxf(0.0,delta))
	_dragging = dragging
	# A brief ground-light lead-in, then one continuous rise at fixed scale.
	var q := clampf((age-.075)/(DURATION-.075),0.0,1.0)
	progress = smoothstep(0.0,1.0,q)
	_apply()

func _apply() -> void:
	if is_instance_valid(icon) and _material != null:
		_material.set_shader_parameter("reveal",progress)
		icon.position = Vector2(0,-WORLD_HEIGHT*.5+WORLD_HEIGHT*(1.0-progress))
		icon.rotation = 0.0
		icon.visible = progress>.001
	queue_redraw()

func _ring(rx: float,ry: float,color: Color,width: float) -> void:
	var points := PackedVector2Array()
	for i in 65:
		var theta := TAU*float(i)/64.0
		points.append(Vector2(cos(theta)*rx,sin(theta)*ry+2.0))
	draw_polyline(points,color,width,true)

func _star(at: Vector2,extent: float,color: Color) -> void:
	var points := PackedVector2Array()
	for i in 8:
		var theta := TAU*float(i)/8.0-PI*.5
		var r := extent if i%2==0 else extent*.27
		points.append(at+Vector2.from_angle(theta)*r)
	draw_colored_polygon(points,color)

func _draw() -> void:
	if _dragging or _light == null: return
	var onset := smoothstep(0.0,.17,age)
	if onset<=.001: return
	var pulse := .90+.10*sin(clock*3.1)
	var rx := radius*onset
	draw_texture_rect(_light,Rect2(-rx*1.35,-22.0,rx*2.7,44.0),false,Color(LILAC,.47*onset*pulse))
	draw_texture_rect(_light,Rect2(-rx*.95,-13.0,rx*1.9,26.0),false,Color(MINT,.37*onset))
	_ring(rx,12.5*onset,Color(LILAC,.92*onset*pulse),2.1)
	_ring(rx*.82,9.0*onset,Color(MINT,.78*onset),1.25)
	for i in 6:
		var theta := TAU*float(i)/6.0+clock*.33
		_star(Vector2(cos(theta)*rx*.94,sin(theta)*11.5*onset+2.0),2.75*onset,Color(CREAM,.80*onset))
	if not ready_to_use():
		# A luminous veil obscures the exact emergence edge without blurring
		# the rest of the crisp sprite.
		var flash := sin(progress*PI)
		draw_texture_rect(_light,Rect2(-rx*.95,-14,rx*1.9,25),false,Color(CREAM,.70*flash))
	for i in 6:
		var f := fposmod(clock*.53+float(i)/6.0,1.0)
		var side := -1.0 if i%2==0 else 1.0
		var at := Vector2(side*(radius*.87+sin(f*3.2+i)*6.0),-6.0-f*WORLD_HEIGHT*.88)
		_star(at,1.65+float(i%3)*.65,Color(MINT if i%2==0 else CREAM,sin(f*PI)*.65*onset))
