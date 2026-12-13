extends RefCounted
## Reuse the game's own item art, actor portraits and parameter glyphs.
## Cache only small static previews. Dynamic sprites stay on their live texture.
var _cache := {}


func entity(world: Node, id: String) -> Texture2D:
	var item: String = world.hud.item_art_key(id)
	if not item.is_empty():
		return badge(world.hud.art("inventory/items/" + item))
	if id == world.actor.entity_id or id == "LUNA":
		return badge(world.editor.VALUE_PORTRAIT)
	if id == world.FOX_ID:
		return badge(world.FOX_PORTRAIT)
	var sprite: Sprite2D = world._visual_for_target(id)
	if not is_instance_valid(sprite) or not sprite.texture:
		return null
	var thumbnail := AtlasTexture.new()
	thumbnail.atlas = sprite.texture
	var region := sprite.region_rect if sprite.region_enabled else Rect2(Vector2.ZERO,sprite.texture.get_size())
	var cell := region.size / Vector2(sprite.hframes,sprite.vframes)
	thumbnail.region = Rect2(region.position + Vector2(sprite.frame_coords) * cell,cell)
	thumbnail.filter_clip = true
	return thumbnail


func parameter(world: Node, key: String) -> Texture2D:
	if not _cache.has(key):
		var glyph: AtlasTexture = world.editor._parameter_icon(key)
		_cache[key] = badge(glyph,true)
	return _cache[key]


func badge(texture: Texture2D, ink := false) -> Texture2D:
	if _cache.has(texture):
		return _cache[texture]
	var image := texture.get_image()
	if image == null:
		return texture
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	var mark := image.get_region(image.get_used_rect())
	var fit := (56.0 if ink else 67.0) / maxf(mark.get_width(),mark.get_height())
	mark.resize(maxi(1,roundi(mark.get_width()*fit)),maxi(1,roundi(mark.get_height()*fit)),Image.INTERPOLATE_LANCZOS)
	if ink:
		for y in mark.get_height():
			for x in mark.get_width():
				var color := Color("#77487f")
				color.a = mark.get_pixel(x,y).a
				mark.set_pixel(x,y,color)
	var plate := Image.create_empty(96,96,false,Image.FORMAT_RGBA8)
	for y in 96:
		for x in 96:
			var radius := Vector2(x-47.5,y-47.5).length()
			if radius < 46:
				plate.set_pixel(x,y,Color("#c787a8") if radius >= 43 else Color("#fff5fa"))
	plate.blend_rect(mark,Rect2i(Vector2i.ZERO,mark.get_size()),(plate.get_size()-mark.get_size())/2)
	_cache[texture] = ImageTexture.create_from_image(plate)
	return _cache[texture]
