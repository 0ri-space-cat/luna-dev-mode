extends RefCounted
## Data only: four palettes, sharing one set of registered zone maps.
const MASKS: Array[Texture2D] = [
	preload("res://assets/meadows_slice/characters/turtle/coat-mask-0.png"),
	preload("res://assets/meadows_slice/characters/turtle/coat-mask-1.png"),
	preload("res://assets/meadows_slice/characters/turtle/coat-mask-2.png"),
	preload("res://assets/meadows_slice/characters/turtle/coat-mask-3.png"),
]
# Skin, shell plates, rim; each is shadow / middle / light.
const PALETTES := {
	&"emerald": ["#1c6753", "#4cad81", "#a9ebbf",
		"#0c574f", "#198d65", "#74e2a2", "#2c7762", "#51b58c", "#bbeccd"],
	&"snow_blue": ["#367ca7", "#76c6e8", "#d4f4ff",
		"#2559a0", "#4e9be3", "#a5eaff", "#366fbb", "#80bafa", "#ebf5ff"],
	&"violet": ["#63459f", "#a279dc", "#e7d3ff",
		"#4c2b9c", "#8153d6", "#d2a9fa", "#7749aa", "#b786e9", "#f0d6ff"],
	&"pink": ["#a7437b", "#e687b9", "#ffe0f0",
		"#a02d7a", "#db52a3", "#ffa6da", "#b84884", "#ef84bf", "#ffe0ed"],
}
