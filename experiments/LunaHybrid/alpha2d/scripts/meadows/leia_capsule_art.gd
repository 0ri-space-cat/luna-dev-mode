extends RefCounted
## The approved solar sprite is shared by empty and occupied states.
const BODY = preload("res://alpha2d/assets/meadows_slice/ui/tools/showcase/pokeball-source.webp")
const FOX = preload("res://alpha2d/assets/meadows_slice/characters/fox/fox-0.webp")
const TURTLE = preload("res://alpha2d/assets/meadows_slice/characters/turtle/turtle-0.webp")
static var _art: Texture2D


static func texture(_full: bool) -> Texture2D:
	if _art == null: _build()
	return _art


static func _build() -> void:
	var original := BODY.get_image()
	original.convert(Image.FORMAT_RGBA8)
	var painted := original.duplicate() as Image
	# Work in reference coordinates independently of the imported texture size.
	var ratio := 1254.0 / float(original.get_width())
	for y in original.get_height():
		for x in original.get_width():
			var source := original.get_pixel(x,y)
			if source.a <= .001: continue
			var point := Vector2(x,y)*ratio
			var ink := 1.0-smoothstep(.35,.55,source.v)
			var upper := 1.0-smoothstep(620.0,720.0,point.y)
			var pigment := smoothstep(.14,.30,source.s)
			var sunset := smoothstep(342.0,671.0,point.y)*upper
			var sun := Color.from_hsv(lerpf(.068,.126,smoothstep(.35,.98,source.v))-.037*sunset,
				clampf(source.s*1.28+.24*upper,0.0,.92),lerpf(source.v*.88,minf(1.0,source.v*1.12),upper*pigment),source.a)
			var cream := Color.from_hsv(.115,clampf(source.s*.78+.055,0.03,.23),source.v,source.a)
			var golden := cream.lerp(sun,maxf(ink,pigment))
			painted.set_pixel(x,y,golden)
	var source_bounds := Rect2i(Vector2i(62,48),Vector2i(355,375))
	_art = ImageTexture.create_from_image(painted.get_region(source_bounds))



static func portrait(body: Node, visual: Sprite2D = null) -> Texture2D:
	if is_instance_valid(visual) and visual.texture != null: return visual.texture
	for child in body.get_children():
		if child is Sprite2D and child.texture != null and child.visible and not child.show_behind_parent:
			return child.texture
	match body.record.category:
		"fox","glitch_fox": return FOX
		"turtle": return TURTLE
	return null
