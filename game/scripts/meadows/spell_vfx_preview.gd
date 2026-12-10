extends "res://scripts/meadows/stroll_entry.gd"
## Art review fixture. This is intentionally not an entry into the campaign or
## an implementation of spells/targets. Starts automatically for comparison.
const Effect = preload("res://scripts/meadows/element_vfx.gd")
const CastAtlas = preload("res://assets/meadows_slice/characters/luna/wand/cast/east.webp")
const Fox = preload("res://assets/meadows_slice/ui/minimap/stickers/fox.svg")
const LabelArt = preload("res://assets/meadows_slice/ui/font/Pixel.ttf")
const FOOT := Vector2(365,496)
const HELD_TIP := FOOT+Vector2(45,-167)
const TIP := FOOT+Vector2(94,-151)
const ROCK_GROUND := Vector2(814,448)
const ROCK_POINTS := [Vector2(-56,-10),Vector2(-65,-25),Vector2(-58,-69),Vector2(-34,-90),Vector2(24,-96),Vector2(57,-75),Vector2(64,-26),Vector2(53,-9),Vector2(3,0)]
const FOX_POINTS := [Vector2(-43,-8),Vector2(-51,-26),Vector2(-45,-55),Vector2(-48,-81),Vector2(-19,-66),Vector2(18,-66),Vector2(50,-82),Vector2(48,-55),Vector2(54,-30),Vector2(43,-8),Vector2(3,4)]
const KINDS := [0,1,1,2,3]
const NAMES := ["ОГОНЬ", "ЛЁД", "ЛЁД", "МОЛНИЯ", "ВЕТЕР"]
const CAPTIONS := ["Лента → комета", "Кристаллы на месте удара", "Кристаллы вокруг цели", "Копьё → контур цели", "Спирали и волна по траве"]
const SEGMENT := 3.04
const PRE := .56
const FLIGHT := [.65,.55,.55,.32,.78]

var elapsed := -.38
var fx := Effect.new()
var caster := Sprite2D.new()
var label_ui := Label.new()
var caption_ui := Label.new()
var target_label := 0

func _ready() -> void:
	super._ready()
	if not is_instance_valid(actor):return
	set_test_input(Vector2.ZERO)
	actor.position = FOOT
	_prev = FOOT
	moon.hide()
	caster.texture = CastAtlas
	caster.hframes = 2
	caster.vframes = 2
	caster.position = FOOT
	caster.centered = false
	caster.offset = Vector2(-147,-192.5)
	caster.scale = Vector2.ONE*1.38
	layer.add_child(caster)
	cam.zoom = Vector2.ONE*1.43
	cam.position = Vector2(630,382)
	cam.position_smoothing_enabled = false
	fx.z_index = 5
	add_child(fx)
	var view_hud := CanvasLayer.new()
	add_child(view_hud)
	var chip := Panel.new()
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("#302046de")
	bg.border_color = Color("#cba0f4")
	bg.set_border_width_all(2)
	bg.set_corner_radius_all(13)
	chip.add_theme_stylebox_override("panel",bg)
	chip.position = Vector2(24,22)
	chip.size = Vector2(340,81)
	view_hud.add_child(chip)
	chip.add_child(label_ui)
	label_ui.position = Vector2(16,6)
	label_ui.add_theme_font_override("font",LabelArt)
	label_ui.add_theme_font_size_override("font_size",19)
	label_ui.add_theme_color_override("font_color",Color("#ffddfb"))
	chip.add_child(caption_ui)
	caption_ui.position = Vector2(16,41)
	caption_ui.add_theme_font_size_override("font_size",15)
	caption_ui.add_theme_color_override("font_color",Color("#f8eef9"))
	_preview(0,0.)

func _update_camera() -> void:
	if cam.is_inside_tree():cam.position=Vector2(630,382)

func _process(dt: float) -> void:
	if not is_instance_valid(actor):return
	elapsed += dt
	var sequence := fposmod(maxf(0.,elapsed),KINDS.size()*SEGMENT)
	_preview(floori(sequence/SEGMENT),fmod(sequence,SEGMENT))

func _preview(i: int,t: float) -> void:
	target_label=i
	label_ui.text=NAMES[i]
	caption_ui.text=CAPTIONS[i]
	caster.frame = 0 if t<PRE else (1 if t<PRE+.16 else 2)
	var kind: int=KINDS[i]
	var end := ROCK_GROUND+Vector2(-52,-41)
	if i==1:end=Vector2(741,466)
	if i==2:end=ROCK_GROUND+Vector2(-41,-46)
	if kind==Effect.Element.WIND:end=Vector2(850,415)
	fx.target_outline = _outline(FOX_POINTS if i==2 else ROCK_POINTS) if i in [2,3] else PackedVector2Array()
	fx.target_ground = ROCK_GROUND
	fx.grass.clear()
	if kind==Effect.Element.WIND:
		for j in 17:
			fx.grass.append(Vector2(495.+j*20.+9.*sin(j*3.2),486.+35.*pow(sin(j*1.7),2.)))
	var u := clampf((t-PRE)/FLIGHT[i],0.,1.)
	if t<.24 and kind!=Effect.Element.WIND:
		fx.clear()
	else:
		fx.present(kind,HELD_TIP if t<PRE else TIP,end,clampf((t-.24)/(PRE-.24),0.,1.),u,t-PRE-FLIGHT[i] if u>=1. else -1.)
	queue_redraw()

func _outline(points: Array) -> PackedVector2Array:
	var polygon := PackedVector2Array()
	for v in points:polygon.append(ROCK_GROUND+v)
	return polygon

func _draw() -> void:
	if target_label in [1,4]:return
	if target_label==2:
		draw_texture_rect(Fox,Rect2(ROCK_GROUND+Vector2(-65,-95),Vector2(130,100)),false)
		return
	var a := _outline(ROCK_POINTS)
	draw_colored_polygon(a,Color("#8057a2"))
	draw_colored_polygon(PackedVector2Array([a[2],a[3],a[4],a[5],a[5]+Vector2(-37,27),a[2]+Vector2(23,18)]),Color("#c095d4"))
	draw_colored_polygon(PackedVector2Array([a[5],a[6],a[7],a[8],a[5]+Vector2(-37,27)]),Color("#684286"))
	a.append(a[0])
	draw_polyline(a,Color("#4c305d"),4.,true)
