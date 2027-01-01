extends RefCounted
## Orthogonal attachment slots; each module is authored art, not a finished portrait.
const Joint = preload("res://alpha2d/scripts/meadows/meadow_tama_joint.gd")
const Legacy = preload("res://alpha2d/scripts/meadows/meadow_tama_legacy.gd")

const DATA = preload("res://alpha2d/scripts/meadows/meadow_tama_parts.gd")
const SLOTS := ["head","ears","body","tail","legs","horns"]
const TABS := ["Голова","Уши","Тело","Хвост","Лапы","Рога","Цвет"]
const PARTS := {
	"head":["Кошка","Оленёнок","Мишка","Лисёнок","Кролик","Аксолотль"],
	"ears":["Кошачьи","Круглые","Заячьи","Вислоухие","Оленьи","Летучие"],
	"body":["Кошачье","Пухлое","Длинное","Круглое","Стройное","Приземистое"],
	"tail":["Кошачий","Пушистый","Помпон","Калачик","Олений","Выдры"],
	"legs":["Кошачьи","Медвежьи","Заячьи","Копытца","Перепонки","Пушистые"],
	"horns":["Без рогов","Оленьи","Лосиные","Бараньи","Драконьи","Спиральные","Лесные"],
}
const DEFAULT := {"rig":2,"name":"Плюш","head":0,"ears":0,"body":0,"tail":0,"legs":0,"horns":0,"paint":"d19ddb"}
const PRESET_COLORS := ["d19ddb","eca388","edc775","9ccca0","80c8cf","94a9e3","e39db9","bbc3cb"]
const PRESET_NAMES := ["Сирень","Абрикос","Мёд","Мята","Лагуна","Сумерки","Роза","Иней"]
# Registered anatomy in pixels at the compositor's nominal 440 px scale.
# A common shoulder, neck seam, and grounding line works with each body profile.
const TORSO := [Vector2i(154,95),Vector2i(166,112),Vector2i(186,78),
	Vector2i(144,111),Vector2i(171,88),Vector2i(179,71)]
const HEAD := [Vector2i(138,113),Vector2i(127,121),Vector2i(132,115),
	Vector2i(141,109),Vector2i(137,113),Vector2i(146,102)]
const LEGS := [Vector2i(41,76),Vector2i(52,70),Vector2i(47,64),
	Vector2i(32,99),Vector2i(50,58),Vector2i(49,72)]
const TAIL := [Vector2i(99,131),Vector2i(138,146),Vector2i(65,64),
	Vector2i(94,103),Vector2i(74,77),Vector2i(139,89)]
const EAR_HEIGHT := [67,51,101,70,65,68]
const HORN_HEIGHT := [0,83,99,65,68,99,91]
const BASELINE := 377
static var _pixels := {}


static func clean(raw: Variant) -> Dictionary:
	if not raw is Dictionary: return {}
	if not raw.has("rig"): return Legacy.clean(raw)
	if raw.get("rig") != 2: return {}
	var pet_name: Variant = raw.get("name")
	if not pet_name is String: return {}
	pet_name = pet_name.strip_edges()
	if pet_name.is_empty() or pet_name.length() > 20 or pet_name.contains("\n") or pet_name.contains("\r") or pet_name.contains("\t"):
		return {}
	var paint: Variant = raw.get("paint")
	if not paint is String or paint.length() != 6 or not Color.html_is_valid(paint):
		return {}
	var out := {"rig":2,"name":pet_name,"paint":paint.to_lower()}
	for key in SLOTS:
		var value: Variant = raw.get(key)
		if typeof(value) not in [TYPE_INT,TYPE_FLOAT] or value < 0 or value >= PARTS[key].size() or floorf(value) != value:
			return {}
		out[key] = int(value)
	return out


static func _regions(key: String) -> Array:
	return DATA.REGIONS[key]


static func _atlas(key: String) -> Texture2D:
	return DATA.ATLASES[key]


static func _rect(area: Array) -> Rect2i:
	return Rect2i(int(area[0]),int(area[1]),int(area[2]),int(area[3]))


static func thumbnail(key: String, index: int) -> Texture2D:
	if key == "horns" and index == 0: return null
	var part := _regions(key)[index-1 if key == "horns" else index] as Array
	var tex := AtlasTexture.new()
	tex.atlas = _atlas(key)
	tex.region = Rect2(_rect(part[0]))
	tex.filter_clip = true
	return tex


static func composite(choice: Dictionary) -> Texture2D:
	if not choice.has("rig"): return Legacy.composite(choice)
	var pixels := geometry(choice)
	dye(pixels,Color.html(choice.paint))
	return ImageTexture.create_from_image(pixels)


static func geometry(choice: Dictionary) -> Image:
	var canvas := Image.create_empty(500,393,false,Image.FORMAT_RGBA8)
	var torso: Vector2i = TORSO[choice.body]
	var legs: Vector2i = LEGS[choice.legs]
	var head: Vector2i = HEAD[choice.head]
	var tail: Vector2i = TAIL[choice.tail]
	var body_at := Vector2i(299-torso.x,BASELINE-legs.y-torso.y+25)
	var shoulder := body_at + Vector2i(torso.x-40,29)
	var head_at := shoulder-Vector2i(52,head.y-37)
	var tail_at := body_at + Vector2i(27-tail.x,torso.y/2-tail.y+22)
	_put(canvas,"tail",choice.tail,tail_at,tail)
	var hind_x := body_at.x+torso.x*24/100
	var front_x := body_at.x+torso.x*75/100
	# The far legs stay behind the silhouette. The near limbs blend into the
	# flank in front, using the same grounding line, with the far feet staggered.
	_put(canvas,"legs",choice.legs,Vector2i(hind_x+18-legs.x/2,BASELINE-legs.y-7),legs,Color("#dec7e6"))
	_put(canvas,"legs",choice.legs,Vector2i(front_x+13-legs.x/2,BASELINE-legs.y-5),legs,Color("#e2cce9"))
	_put(canvas,"body",choice.body,body_at,torso)
	_put(canvas,"legs",choice.legs,Vector2i(hind_x-legs.x/2-3,BASELINE-legs.y),legs,Color.WHITE,0,Joint.THIGH)
	_put(canvas,"legs",choice.legs,Vector2i(front_x-legs.x/2-1,BASELINE-legs.y),legs,Color.WHITE,0,Joint.THIGH)
	if choice.horns > 0:
		var hz: int = HORN_HEIGHT[choice.horns] + 14
		_pair(canvas,"horns",choice.horns-1,Vector2i(head_at.x+head.x/7,head_at.y+11),head.x*3/4,hz)
	var ez: int = EAR_HEIGHT[choice.ears]
	var floppy: bool = choice.ears == 3
	var ear_low := head_at.y+(61 if floppy else 30)
	_pair(canvas,"ears",choice.ears,Vector2i(head_at.x+head.x/15,ear_low),head.x*3/4,ez)
	_put(canvas,"head",choice.head,head_at,head,Color.WHITE,0,Joint.HEAD)
	var used := canvas.get_used_rect()
	# All parts are still projected at one nominal scale; keep the baseline on the stage.
	return canvas.get_region(Rect2i(used.position.x,used.position.y,used.size.x,BASELINE-used.position.y))


static func _pair(canvas: Image, slot: String, index: int, anchor: Vector2i, width: int, height: int) -> void:
	var record: Array = _regions(slot)[index]
	if record.size() >= 3:
		var wide := int(width*.60 if slot == "ears" else width*.58)
		var rear := int(height*.88)
		_put(canvas,slot,index,anchor+Vector2i(width-wide,-rear-6),Vector2i(wide,rear),Color.WHITE,2)
		_put(canvas,slot,index,anchor+Vector2i(0,-height),Vector2i(wide,height),Color.WHITE,1)
	else:
		_put(canvas,slot,index,anchor+Vector2i(0,-height),Vector2i(width,height))


static func _put(canvas: Image, slot: String, index: int, at: Vector2i, extent: Vector2i,
		shade := Color.WHITE, sub := 0, joint := Joint.NONE) -> void:
	var area := _rect(_regions(slot)[index][sub])
	if not _pixels.has(slot):
		_pixels[slot] = _atlas(slot).get_image()
	var raster: Image = _pixels[slot]
	var cel := raster.get_region(area)
	cel.convert(Image.FORMAT_RGBA8)
	cel.resize(extent.x,extent.y,Image.INTERPOLATE_LANCZOS)
	if shade != Color.WHITE:
		for y in cel.get_height():
			for x in cel.get_width():
				var c := cel.get_pixel(x,y)
				if c.a > 0.0: cel.set_pixel(x,y,c*shade)
	if joint != Joint.NONE: Joint.stitch(cel,canvas,at,joint)
	canvas.blend_rect(cel,Rect2i(Vector2i.ZERO,extent),at)


static func dye(canvas: Image, paint: Color) -> void:
	for y in canvas.get_height():
		for x in canvas.get_width():
			var c := canvas.get_pixel(x,y)
			# One shared pigment; the authored ink, eye lights and muzzle stay legible.
			if c.a < .04: continue
			var weight := smoothstep(.60,.74,c.h)*(1.0-smoothstep(.91,.99,c.h))*smoothstep(.05,.16,c.s)*smoothstep(.36,.57,c.v)
			var cream := smoothstep(.035,.07,c.h)*(1.0-smoothstep(.12,.19,c.h))*smoothstep(.035,.09,c.s)*smoothstep(.66,.93,c.v)
			if maxf(weight,cream) < .02: continue
			var target := Color.from_hsv(paint.h,clampf(c.s*.58+paint.s*.63,0.0,.91),clampf(c.v*paint.v/.86,.28,1.0),c.a)
			if weight > cream*.28:
				canvas.set_pixel(x,y,c.lerp(target,weight))
			else:
				var wash := Color.from_hsv(paint.h,paint.s*.6,lerpf(.72,1.0,paint.v),c.a)
				canvas.set_pixel(x,y,c.lerp(wash,cream*.28))
