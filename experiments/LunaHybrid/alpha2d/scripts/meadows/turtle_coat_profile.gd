extends RefCounted
## Data only: spectrum swatches sharing one set of registered zone maps.
const MASKS: Array[Texture2D] = [
	preload("res://alpha2d/assets/meadows_slice/characters/turtle/coat-mask-0.png"),
	preload("res://alpha2d/assets/meadows_slice/characters/turtle/coat-mask-1.png"),
	preload("res://alpha2d/assets/meadows_slice/characters/turtle/coat-mask-2.png"),
	preload("res://alpha2d/assets/meadows_slice/characters/turtle/coat-mask-3.png"),
]
# Skin, shell plates, rim; each is shadow / middle / light.
const SPECTRUM: Array[StringName] = [&"red", &"orange", &"yellow", &"green", &"emerald",
	&"turquoise", &"snow_blue", &"blue", &"violet", &"pink", &"red"]
const LABELS := {
	&"original": "Исходный", &"red": "Красный", &"orange": "Оранжевый",
	&"yellow": "Жёлтый", &"green": "Зелёный", &"emerald": "Изумрудный",
	&"turquoise": "Бирюзовый", &"snow_blue": "Снежно-голубой", &"blue": "Синий",
	&"violet": "Лилово-фиолетовый", &"pink": "Розовый",
}
const PALETTES := {
	&"red": ["#a94650", "#ed8590", "#ffcbcb",
		"#941c36", "#e43d50", "#ff8e86", "#b1324a", "#f57774", "#ffd9bc"],
	&"orange": ["#ae593d", "#ec9463", "#ffd6ad",
		"#a24521", "#e97831", "#ffc268", "#bd6231", "#f59951", "#ffe4a8"],
	&"yellow": ["#98762b", "#d9b746", "#fff2aa",
		"#a6781e", "#ebba34", "#ffed83", "#aa842a", "#f8ca53", "#fff4b1"],
	&"green": ["#477732", "#8cc663", "#daefaa",
		"#286026", "#62a83b", "#b7e871", "#4b7836", "#9dce69", "#e8f5b5"],
	&"emerald": ["#1c6753", "#4cad81", "#a9ebbf",
		"#0c574f", "#198d65", "#74e2a2", "#2c7762", "#51b58c", "#bbeccd"],
	&"turquoise": ["#237c77", "#5ccfbe", "#b9f4e3",
		"#086166", "#1aabba", "#7fe6e2", "#2c8e8d", "#63ceca", "#d4fff1"],
	&"snow_blue": ["#367ca7", "#76c6e8", "#d4f4ff",
		"#2559a0", "#4e9be3", "#a5eaff", "#366fbb", "#80bafa", "#ebf5ff"],
	&"blue": ["#3c5aab", "#7799e6", "#c8ddff",
		"#283b9c", "#4664d8", "#91b5ff", "#4c59b4", "#8796eb", "#dce3ff"],
	&"violet": ["#63459f", "#a279dc", "#e7d3ff",
		"#4c2b9c", "#8153d6", "#d2a9fa", "#7749aa", "#b786e9", "#f0d6ff"],
	&"pink": ["#a7437b", "#e687b9", "#ffe0f0",
		"#a02d7a", "#db52a3", "#ffa6da", "#b84884", "#ef84bf", "#ffe0ed"],
}


# 0..1 walks neighbouring authored swatches in hue order, closing on red.
static func spectrum_at(value: float) -> Dictionary:
	if not is_finite(value):
		return {}
	var position := clampf(value, 0.0, 1.0) * (SPECTRUM.size() - 1)
	var index := mini(floori(position),SPECTRUM.size() - 2)
	return {"from": SPECTRUM[index], "to": SPECTRUM[index+1], "t": position - index}


static func swatches_at(value: float) -> Array[Color]:
	var stop := spectrum_at(value)
	var output: Array[Color] = []
	if stop.is_empty():
		return output
	var from_colors: Array = PALETTES[stop["from"]]
	var to_colors: Array = PALETTES[stop["to"]]
	for i in from_colors.size():
		var t := float(stop["t"])
		if t <= .000001 or t >= .999999:
			output.append(Color(from_colors[i] if t < .5 else to_colors[i]))
		else:
			output.append(Color(from_colors[i]).lerp(Color(to_colors[i]),t))
	return output
