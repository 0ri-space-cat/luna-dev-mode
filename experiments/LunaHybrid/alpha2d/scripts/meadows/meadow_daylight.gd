extends Node
## A continuous palette cycle driven only by the actual game clock.
## Each key is [minute, ambient sRGB, moonlight grade, warm palette grade].
## UTC/system time, camera, HUD and the authored sprite color codes do not change.
const GRADE = preload("res://alpha2d/assets/meadows_slice/world/daylight_palette.gdshader")
const LUNA_PALETTE = preload("res://alpha2d/assets/meadows_slice/characters/luna/canonical_palette.gdshader")
const LUNA_FALL = preload("res://alpha2d/assets/meadows_slice/characters/knockdown/luna_pose_palette.gdshader")
const CAVE_AMBIENT := Color("#d3e4fa") # the luminous lake softly fills the cavern
const KEYS := [
	[0.0,Color("#8298df"),.82,0.0],
	[280.0,Color("#8298df"),.82,0.0],
	[325.0,Color("#b2ade1"),.61,.12],
	[360.0,Color("#ffe6c9"),.0,.48],
	[420.0,Color("#fff0d9"),0.0,.27],
	[540.0,Color.WHITE,0.0,0.0],
	[1010.0,Color.WHITE,0.0,0.0],
	[1080.0,Color("#ffe8c9"),0.0,.32],
	[1140.0,Color("#ffd0ab"),.015,.60],
	[1200.0,Color("#b7adf0"),.59,.12],
	[1320.0,Color("#8298df"),.82,0.0],
	[1440.0,Color("#8298df"),.82,0.0],
]
var view: Node
var ambient := CanvasModulate.new()
var paint := ShaderMaterial.new()
var falls := ShaderMaterial.new()
var night_mix := 0.0
var warmth := 0.0

func setup(world: Node, backgrounds: Array[Sprite2D], waterfall: Array[Sprite2D]) -> void:
	view = world
	ambient.name = "WorldDaylight"
	ambient.color = Color.WHITE
	world.add_child(ambient)
	paint.shader = GRADE
	falls.shader = GRADE
	falls.set_shader_parameter("waterfall",true)
	for art: Sprite2D in backgrounds:
		art.material = paint
	for art: Sprite2D in waterfall:
		art.material = falls
	present()

static func at_minute(minute: float) -> Dictionary:
	var time := fposmod(minute,1440.0)
	for i: int in range(1,KEYS.size()):
		var end: Array = KEYS[i]
		if time <= float(end[0]):
			var start: Array = KEYS[i-1]
			var t := smoothstep(0.0,1.0,inverse_lerp(float(start[0]),float(end[0]),time))
			var a: Color = start[1]
			var b: Color = end[1]
			return {"ambient":a.lerp(b,t),"night":lerpf(float(start[2]),float(end[2]),t),
				"warmth":lerpf(float(start[3]),float(end[3]),t)}
	return {"ambient":Color.WHITE,"night":0.0,"warmth":0.0}

func present() -> void:
	if not is_instance_valid(view): return
	var cave: bool = is_instance_valid(view.duplication_lake) and view.duplication_lake.inside()
	var sample := at_minute(0.0 if cave else view.world_clock.precise_minute_of_day())
	# The test interior is a separate blank space, not the outdoor sky.
	var interior: bool = is_instance_valid(view.luna_door) and view.luna_door.in_room
	var shade: Color = Color.WHITE if interior else (CAVE_AMBIENT if cave else sample.ambient)
	night_mix = 0.0 if interior else sample.night
	warmth = 0.0 if interior else sample.warmth
	ambient.color = shade
	for m: ShaderMaterial in [paint,falls]:
		m.set_shader_parameter("night_mix",night_mix)
		m.set_shader_parameter("warmth",warmth)
	# Luna's source-palette shaders intentionally don't receive generic point
	# lights. The shared actual local-light predicate therefore restores
	# bounded own illumination through the existing ambient uniform.
	# Apply ambient to every physical Luna, not just the current observer.
	# Each hero owns its palette material; switching observers cannot change
	# which bodies are illuminated or leave a copy at the default daylight.
	if is_instance_valid(view.duplication_lake) and not view.duplication_lake.hero_art.is_empty():
		for id in view.duplication_lake.hero_art:
			var body: Node = view.entities.get_entity(id)
			if is_instance_valid(body):
				_shade_hero(view.duplication_lake.hero_art[id],body,shade)
	else:
		_shade_hero(view.moon,view.actor,shade)

func _shade_hero(visual: Node,body: Node,shade: Color) -> void:
	if not is_instance_valid(visual) or not is_instance_valid(body) or not is_instance_valid(visual._sprite):return
	var material := visual._sprite.material as ShaderMaterial
	if material != null and material.shader in [LUNA_PALETTE,LUNA_FALL]:
		var hero_shade := Color.WHITE if body.stowed else shade
		# Same night activation curve as the ordinary bearer/world glow pass.
		# Recover a portion of the source palette, not additive white pixels:
		# the hand-painted hues, ink, alpha and normal daylight stay intact.
		if not body.stowed and body.emits_local_light():
			hero_shade=hero_shade.lerp(Color.WHITE,.94*smoothstep(.03,.82,night_mix))
		material.set_shader_parameter("meadow_ambient",Vector3(hero_shade.r,hero_shade.g,hero_shade.b))
