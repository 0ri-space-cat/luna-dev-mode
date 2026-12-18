extends RefCounted
## Keep the authored pixels, add the missing area-filtered levels used when
## an item is much smaller on screen. Cache by source across bag/world/drag.
static var _mipped: Dictionary = {}


static func sampling_texture(source: Texture2D) -> Texture2D:
	if source == null:
		return null
	var key := source.get_instance_id()
	if _mipped.has(key):
		return _mipped[key][1]
	var image := source.get_image()
	if image == null or image.is_empty() or image.has_mipmaps():
		return source
	image = image.duplicate() as Image
	if image.is_compressed() and image.decompress() != OK:
		return source
	if image.generate_mipmaps() != OK:
		return source
	var filtered := ImageTexture.create_from_image(image)
	_mipped[key] = [source,filtered]
	return filtered
