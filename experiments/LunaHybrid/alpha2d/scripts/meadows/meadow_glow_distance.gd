extends RefCounted
## Cached distance-to-alpha fields for arbitrary authored Sprite2D cels.
## A separable exact Euclidean transform makes a continuous optical falloff;
## no repeated offset silhouettes, no per-frame CPU blur.
const Baked = preload("res://alpha2d/scripts/meadows/meadow_glow_baked.gd")
const MAX_AXIS := 128
const PAD := 96
const LIMIT := 128.0
const INF_DISTANCE := 10000000.0
const MAX_CACHE := 96
static var _cache := {}

static func for_pose(texture: Texture2D, region: Rect2) -> Dictionary:
	var key := str(texture.get_instance_id()) + ":" + str(region)
	if _cache.has(key): return _cache[key]
	# Normal animation cels are prebaked, so the first step/breath/turn
	# never has to calculate a CPU field in the middle of gameplay.
	if region.is_equal_approx(Rect2(Vector2.ZERO,texture.get_size())) and Baked.MAPS.has(texture.resource_path):
		var baked: Texture2D=Baked.MAPS[texture.resource_path]
		var scaled := Vector2i(baked.get_size())-Vector2i(PAD*2,PAD*2)
		return _remember(key,_entry(baked,scaled))
	var image := texture.get_image()
	if image == null or image.is_empty(): return {}
	if image.is_compressed() and image.decompress()!=OK: return {}
	var rect := Rect2i(region).intersection(Rect2i(Vector2i.ZERO,image.get_size()))
	if not rect.has_area(): return {}
	if rect.size != image.get_size() or rect.position != Vector2i.ZERO:
		image=image.get_region(rect)
	var ratio := minf(1.0,float(MAX_AXIS)/maxf(image.get_width(),image.get_height()))
	var scaled := Vector2i(maxi(1,roundi(image.get_width()*ratio)),maxi(1,roundi(image.get_height()*ratio)))
	image.resize(scaled.x,scaled.y,Image.INTERPOLATE_BILINEAR)
	var width := scaled.x+2*PAD
	var height := scaled.y+2*PAD
	var field := PackedFloat32Array()
	field.resize(width*height)
	field.fill(INF_DISTANCE)
	for y: int in scaled.y:
		for x: int in scaled.x:
			if image.get_pixel(x,y).a>.32:
				field[(y+PAD)*width+x+PAD]=0.0
	# Column then row transforms of squared Euclidean distance in field pixels.
	var line := PackedFloat32Array()
	line.resize(height)
	for x: int in width:
		for y: int in height: line[y]=field[y*width+x]
		var column := _edt(line)
		for y: int in height: field[y*width+x]=column[y]
	line.resize(width)
	var bytes := PackedByteArray()
	bytes.resize(width*height)
	for y: int in height:
		for x: int in width: line[x]=field[y*width+x]
		var row := _edt(line)
		for x: int in width:
			bytes[y*width+x]=clampi(roundi(sqrt(maxf(0.0,row[x]))*255.0/LIMIT),0,255)
	var distance_image := Image.create_from_data(width,height,false,Image.FORMAT_R8,bytes)
	return _remember(key,_entry(ImageTexture.create_from_image(distance_image),scaled))

static func _entry(field: Texture2D, scaled: Vector2i) -> Dictionary:
	var extent:=field.get_size()
	return {"texture":field,
		"uv_rect":Vector4(PAD/extent.x,PAD/extent.y,scaled.x/extent.x,scaled.y/extent.y),
		"source_size":Vector2(scaled),"distance_limit":LIMIT}

static func _remember(key: String,result: Dictionary) -> Dictionary:
	if _cache.size() >= MAX_CACHE:
		_cache.erase(_cache.keys()[0])
	_cache[key]=result
	return result

# Lower envelope of parabolas. A finite sentinel allows fully empty rows
# without NaN. Each sample is visited a bounded number of times.
static func _edt(input: PackedFloat32Array) -> PackedFloat32Array:
	var n := input.size()
	var v := PackedInt32Array()
	var z := PackedFloat32Array()
	var output := PackedFloat32Array()
	v.resize(n)
	z.resize(n+1)
	output.resize(n)
	var k := 0
	v[0]=0
	z[0]=-INF_DISTANCE
	z[1]=INF_DISTANCE
	for q: int in range(1,n):
		var p: int=v[k]
		var cross: float=((input[q]+q*q)-(input[p]+p*p))/(2.0*float(q-p))
		while k>0 and cross<=z[k]:
			k-=1
			p=v[k]
			cross=((input[q]+q*q)-(input[p]+p*p))/(2.0*float(q-p))
		k+=1
		v[k]=q
		z[k]=cross
		z[k+1]=INF_DISTANCE
	k=0
	for q: int in n:
		while z[k+1]<float(q): k+=1
		var dx:=q-v[k]
		output[q]=float(dx*dx)+input[v[k]]
	return output
