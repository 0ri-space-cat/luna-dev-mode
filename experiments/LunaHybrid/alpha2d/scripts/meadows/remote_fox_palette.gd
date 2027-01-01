extends RefCounted
## Six authored paint channels. The snow anchor is the existing approved glacier.
const Visual = preload("res://alpha2d/scripts/meadows/meadow_fox_visual.gd")
const NAMES := ["Красный", "Оранжевый", "Жёлтый", "Зелёный", "Изумрудный", "Бирюзовый",
	"Снежно-голубой", "Синий", "Лиловый", "Розовый", "Красный"]
const COLORS := ["#e2647b", "#e99b69", "#eac866", "#a3c963", "#69c183", "#61c5b7",
	"#8dbfff", "#718ee2", "#ac83e4", "#e18fc5", "#e2647b"]
const SWATCHES := [
	["#9c4961","#e2647b","#ffb5a7","#875379","#bb779d","#f0b2c6"],
	["#a25562","#e99b69","#ffd2a0","#8d5c74","#c78b9d","#f4c6ca"],
	["#938052","#eac866","#ffefac","#806675","#baa28e","#f4daba"],
	["#5e845b","#a3c963","#e2f5ac","#667990","#9db9a4","#dcebc5"],
	["#4e7e73","#69c183","#b1f5b2","#5c768d","#8fbfb8","#d2f3dc"],
	["#49868c","#61c5b7","#aaf4dc","#627f9e","#9bbfd1","#d7f0f3"],
	["#5989b9","#8dbfff","#caecff","#8067ae","#b99bde","#eddafd"],
	["#515c9d","#718ee2","#bacdfd","#7963a7","#ae9cdb","#e9d8fa"],
	["#745d9f","#ac83e4","#e3c9ff","#856394","#c597d5","#f3d9fa"],
	["#a26498","#e18fc5","#ffd3e8","#8d658e","#c98bb7","#f7d8ed"],
]
static func palette_id(i: int) -> StringName:
	return &"glacier" if i == 6 else StringName("remote_%d" % (i % SWATCHES.size()))

static func install(visual: Visual) -> void:
	visual.coat_palettes = Visual.COAT_PALETTES.duplicate()
	visual.coat_cooling = Visual.COAT_CREAM_COOLING.duplicate()
	for i in SWATCHES.size():
		var id := palette_id(i)
		visual.coat_palettes[id] = SWATCHES[i]
		visual.coat_cooling[id] = 1.0

static func sample(value: float) -> Dictionary:
	var step := clampf(value, 0, 1) * float(SWATCHES.size())
	var first := mini(floori(step), SWATCHES.size()-1)
	var next := (first + 1) % SWATCHES.size()
	var mix := step - float(first)
	var colors: Array[Color] = []
	for i in 6:
		colors.append(Color(SWATCHES[first][i]).lerp(Color(SWATCHES[next][i]),mix))
	return {"from":palette_id(first),"to":palette_id(next),"mix":mix,"colors":colors,
		"label":NAMES[roundi(step)]}

static func apply(art: Visual, value: float) -> bool:
	if value < 0:
		return art.set_coat_palette(&"original")
	var sw := sample(value)
	return art.set_coat_palette_mix(sw["from"],sw["to"],sw["mix"])
