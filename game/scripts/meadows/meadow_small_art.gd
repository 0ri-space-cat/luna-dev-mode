extends RefCounted
## Downsampling for painted icons: protect fine contours after averaging.
## The source image and its full-size level are never changed.
const MAX_CACHE := 96
static var _mipped: Dictionary = {}


# The comparison build needs mutable copies to cycle A/B/C on the fly.
static var compare_items := false


static func item_texture(source: Texture2D) -> Texture2D:
	return sampling_texture(source) if compare_items else source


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
	var filtered := ImageTexture.create_from_image(_recover_edges(image))
	if _mipped.size() >= MAX_CACHE:
		_mipped.erase(_mipped.keys()[0])
	_mipped[key] = [source,filtered]
	return filtered


static func _recover_edges(image: Image) -> Image:
	# Leave full-scale artwork alone. Only edit the small LOD levels, and
	# never generate a darker/lighter color outside a local opaque neighborhood.
	if image.get_format() != Image.FORMAT_RGBA8:
		return image
	var base := image.get_data()
	var composed := base.duplicate()
	for lod in range(1,image.get_mipmap_count()+1):
		var width := maxi(1,image.get_width() >> lod)
		var height := maxi(1,image.get_height() >> lod)
		if mini(width,height)<8 or maxi(width,height)>120:
			continue
		var offset := image.get_mipmap_offset(lod)
		for y in range(1,height-1):
			for x in range(1,width-1):
				var center := offset+4*(y*width+x)
				var alpha: float = base[center+3]
				if alpha<24.0:
					continue
				var sides := [center-4,center+4,center-4*width,center+4*width]
				var weight := 0.0
				var color_sum := Vector3.ZERO
				var mid := Vector3(base[center],base[center+1],base[center+2])
				var lo := mid
				var hi := mid
				for at: int in sides:
					var op: float = base[at+3]
					if op < 96.0:
						continue
					var color := Vector3(base[at],base[at+1],base[at+2])
					color_sum += color*op
					weight += op
					lo = lo.min(color)
					hi = hi.max(color)
				if weight > 0.0 and alpha>96.0:
					var detail := (mid-color_sum/weight).clamp(Vector3.ONE*-38.0,Vector3.ONE*38.0)*.62
					var restored := (mid+detail).clamp(lo,hi).round()
					composed[center] = int(restored.x)
					composed[center+1] = int(restored.y)
					composed[center+2] = int(restored.z)
				if alpha>50.0 and alpha<219.0:
					# Small local contrast adjustment only on an existing edge;
					# zero-coverage pixels remain transparent, not a boosted halo.
					var mean := .25*(base[sides[0]+3]+base[sides[1]+3]+base[sides[2]+3]+base[sides[3]+3])
					composed[center+3] = roundi(clampf(alpha+clampf((alpha-mean)*.22,-16.0,16.0),0.0,255.0))
	return Image.create_from_data(image.get_width(),image.get_height(),true,Image.FORMAT_RGBA8,composed)
