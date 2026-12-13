extends RefCounted
## Data only: two palettes, sharing one set of registered zone maps.
const MASKS: Array[Texture2D] = [
	preload("res://assets/meadows_slice/characters/turtle/coat-mask-0.png"),
	preload("res://assets/meadows_slice/characters/turtle/coat-mask-1.png"),
	preload("res://assets/meadows_slice/characters/turtle/coat-mask-2.png"),
	preload("res://assets/meadows_slice/characters/turtle/coat-mask-3.png"),
]
# Skin, shell plates, rim; each is shadow / middle / light.
const PALETTES := {
	&"lagoon": ["#347070", "#6dbda7", "#b4e5cf",
		"#384d88", "#608cce", "#c5e0ff", "#6d639d", "#a893ca", "#ece0ff"],
	&"orchard": ["#586a42", "#a1c372", "#e4e6ab",
		"#7b4163", "#ba6c8c", "#ffcda8", "#8d5a48", "#cf965f", "#ffdf89"],
}
