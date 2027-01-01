extends RefCounted

const ART = preload("res://alpha2d/assets/meadows_slice/ui/tamagotchi/companion-kit.webp")
const BODY := Rect2i(49,62,450,429)
const EAR_PARTS := [[Rect2i(580,159,181,173),Rect2i(778,159,179,174)],
	[Rect2i(1058,171,214,195),Rect2i(1290,171,210,195)]]
const TAIL_PARTS := [Rect2i(65,586,351,387),Rect2i(575,631,311,321)]
const EAR_NAMES := ["Круглые","Вислоухие"]
const TAIL_NAMES := ["Пушистый","Калачик"]
const COLORS := [Color("#dca1d1"),Color("#e4a67e"),Color("#a1c8cc")]
const COLOR_NAMES := ["Сирень","Абрикос","Мята"]
const DEFAULT := {"name":"Плюш","ears":0,"tail":0,"coat":0}


static func clean(raw: Variant) -> Dictionary:
	if not raw is Dictionary: return {}
	var pet_name: Variant = raw.get("name")
	if not pet_name is String: return {}
	pet_name = pet_name.strip_edges()
	if pet_name.is_empty() or pet_name.length() > 20 or pet_name.contains("\n") or pet_name.contains("\r") or pet_name.contains("\t"):
		return {}
	var out := {"name":pet_name}
	for key in ["ears","tail","coat"]:
		var value: Variant = raw.get(key)
		var count := COLORS.size() if key == "coat" else 2
		if typeof(value) not in [TYPE_INT,TYPE_FLOAT] or value < 0 or value >= count or floorf(value) != value:
			return {}
		out[key] = int(value)
	return out


static func thumbnail(ears: bool, index: int) -> Texture2D:
	var texture := AtlasTexture.new()
	texture.atlas = ART
	texture.region = EAR_PARTS[index][0].merge(EAR_PARTS[index][1]) if ears else TAIL_PARTS[index]
	texture.filter_clip = true
	return texture


static func composite(choice: Dictionary) -> Texture2D:
	var source := ART.get_image()
	var canvas := Image.create_empty(560,500,false,Image.FORMAT_RGBA8)
	var tail: int = choice.tail
	var ears: int = choice.ears
	var floppy := ears == 1
	_put(canvas,source,TAIL_PARTS[tail],Vector2i(37,111) if tail == 0 else Vector2i(52,172),
		Vector2i(209,235) if tail == 0 else Vector2i(187,188))
	_put(canvas,source,EAR_PARTS[ears][1],Vector2i(369,65) if floppy else Vector2i(386,54),
		Vector2i(120,103) if floppy else Vector2i(102,99))
	_put(canvas,source,EAR_PARTS[ears][0],Vector2i(252,66) if floppy else Vector2i(267,56),
		Vector2i(142,123) if floppy else Vector2i(112,108))
	_put(canvas,source,BODY,Vector2i(149,100),Vector2i(383,365))
	if int(choice.coat) != 0:
		_recolor(canvas,COLORS[int(choice.coat)])
	return ImageTexture.create_from_image(canvas.get_region(canvas.get_used_rect()))


static func _put(canvas: Image, source: Image, crop: Rect2i, anchor: Vector2i, extent: Vector2i) -> void:
	var part := source.get_region(crop)
	part.convert(Image.FORMAT_RGBA8)
	part.resize(extent.x,extent.y,Image.INTERPOLATE_LANCZOS)
	canvas.blend_rect(part,Rect2i(Vector2i.ZERO,extent),anchor)


static func _recolor(canvas: Image, target: Color) -> void:
	for y in canvas.get_height():
		for x in canvas.get_width():
			var c := canvas.get_pixel(x,y)
			# Preserve the dark ink, cream cheeks and peach ear interiors.
			if c.a < .05 or c.v < .42 or c.h < .69 or c.h > .94 or c.s < .08:
				continue
			var next := Color.from_hsv(target.h,clampf(c.s * .82,.09,.38),c.v,c.a)
			canvas.set_pixel(x,y,c.lerp(next,.91))
