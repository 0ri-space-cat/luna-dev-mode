extends RefCounted
## Foot-level perimeter traced from the 1280×720 meadow painting. The main
## bank is continuous; the falls, water, foreground foliage and drop stay out.
const LakeGeometry = preload("res://alpha2d/scripts/meadows/meadow_lake_geometry.gd")
const LIMIT := Rect2(0,0,1280,720)
const TEST_BAND := 8.0
const WALL_HEIGHT := 250.0

const RIM := [
	Vector2(145,348), Vector2(214,316), Vector2(258,289), Vector2(262,269),
	Vector2(243,238), Vector2(217,222), Vector2(231,192), Vector2(282,181),
	Vector2(355,167), Vector2(410,187), Vector2(470,186), Vector2(532,177),
	Vector2(568,159), Vector2(629,148), Vector2(695,132), Vector2(746,126),
	Vector2(805,135), Vector2(850,148), Vector2(917,152), Vector2(983,159),
	Vector2(1045,177), Vector2(1102,191), Vector2(1157,212), Vector2(1228,246),
	Vector2(1253,273), Vector2(1268,317), Vector2(1251,354), Vector2(1223,381),
	Vector2(1178,397), Vector2(1149,425), Vector2(1112,449), Vector2(1072,484),
	Vector2(1029,513), Vector2(983,532), Vector2(944,549), Vector2(901,541),
	Vector2(869,520), Vector2(827,505), Vector2(787,507), Vector2(751,517),
	Vector2(719,544), Vector2(703,567), Vector2(650,586), Vector2(603,608),
	Vector2(555,634), Vector2(503,662), Vector2(459,674), Vector2(402,686),
	Vector2(341,686), Vector2(297,674), Vector2(238,656), Vector2(194,637),
	Vector2(151,619), Vector2(116,592), Vector2(92,557), Vector2(57,540),
	Vector2(31,516), Vector2(16,495), Vector2(69,468), Vector2(113,445),
	Vector2(133,420), Vector2(141,385)
]


static func contains(point: Vector2) -> bool:
	return Geometry2D.is_point_in_polygon(point, PackedVector2Array(RIM)) or LakeGeometry.supports(point)


static func contact_segments() -> PackedVector2Array:
	return segments_for(PackedVector2Array(RIM))


static func segments_for(outline:PackedVector2Array)->PackedVector2Array:
	var segments:=PackedVector2Array()
	for i in outline.size():
		segments.append(outline[i])
		segments.append(outline[(i+1)%outline.size()])
	return segments


# The unchanged ray/resize/placement APIs accept rectangular solid regions.
# Sample the same outline into thin outside bands; actual walking collision
# uses the smooth segments rather than the staircase approximating these tests.
static func outside_bands() -> Array[Dictionary]:
	return outside_bands_for(LIMIT,PackedVector2Array(RIM),42.0)


static func outside_bands_for(bounds:Rect2,outline:PackedVector2Array,padding:=0.0)->Array[Dictionary]:
	var result: Array[Dictionary] = []
	for row in range(ceili(bounds.size.y / TEST_BAND)):
		var y := bounds.position.y+row*TEST_BAND
		var h := minf(TEST_BAND, bounds.end.y - y)
		var scan := y + h * .5
		var crossings: Array[float] = []
		for i in outline.size():
			var a: Vector2 = outline[i]
			var b: Vector2 = outline[(i+1) % outline.size()]
			if (a.y > scan) != (b.y > scan):
				crossings.append(lerpf(a.x,b.x,(scan-a.y)/(b.y-a.y)))
		crossings.sort()
		var left := bounds.position.x-padding
		for i in range(0,crossings.size(),2):
			_append_band(result,left,crossings[i],y,h)
			left = crossings[i+1]
		_append_band(result,left,bounds.end.x+padding,y,h)
	return result


static func _append_band(result: Array[Dictionary], left: float, right: float, y: float, h: float) -> void:
	if right > left:
		result.append({"bounds":Rect2(left,y,right-left,h),"height":WALL_HEIGHT,"layer":1})

# Open an explicitly authored cliff corridor in the exact walking boundary.
# The same rectangle clips the analytic placement/raycast bands and the
# native segments, leaving the true absence of base support untouched.
static func _segment_interval(a:Vector2,b:Vector2,zone:Rect2)->Vector2:
	var delta:=b-a
	var lo:=0.0
	var hi:=1.0
	for axis in 2:
		if absf(delta[axis])<.000001:
			if a[axis]<zone.position[axis] or a[axis]>zone.end[axis]:return Vector2(1,0)
			continue
		var m:= (zone.position[axis]-a[axis])/delta[axis]
		var n:= (zone.end[axis]-a[axis])/delta[axis]
		lo=maxf(lo,minf(m,n))
		hi=minf(hi,maxf(m,n))
		if lo>=hi:return Vector2(1,0)
	return Vector2(lo,hi)


static func open_cliff_segments(source:PackedVector2Array,zones:Array[Rect2])->PackedVector2Array:
	var segments:=source.duplicate()
	for zone:Rect2 in zones:
		var next:=PackedVector2Array()
		for i in range(0,segments.size(),2):
			var a:=segments[i]
			var b:=segments[i+1]
			var cut:=_segment_interval(a,b,zone)
			if cut.x>=cut.y:
				next.append(a)
				next.append(b)
				continue
			if cut.x>.00001:
				next.append(a)
				next.append(a.lerp(b,cut.x))
			if cut.y<.99999:
				next.append(a.lerp(b,cut.y))
				next.append(b)
		segments=next
	return segments


static func open_cliff_bands(source:Array[Dictionary],zones:Array[Rect2])->Array[Dictionary]:
	var bands:=source.duplicate(true)
	for zone:Rect2 in zones:
		var next:Array[Dictionary]=[]
		for wall:Dictionary in bands:
			var r:Rect2=wall.bounds
			var overlap:=r.intersection(zone)
			if not overlap.has_area():
				next.append(wall)
				continue
			for piece:Rect2 in [
				Rect2(r.position,Vector2(r.size.x,overlap.position.y-r.position.y)),
				Rect2(Vector2(r.position.x,overlap.end.y),Vector2(r.size.x,r.end.y-overlap.end.y)),
				Rect2(Vector2(r.position.x,overlap.position.y),Vector2(overlap.position.x-r.position.x,overlap.size.y)),
				Rect2(Vector2(overlap.end.x,overlap.position.y),Vector2(r.end.x-overlap.end.x,overlap.size.y))]:
				if piece.size.x>.001 and piece.size.y>.001:
					var item:=wall.duplicate()
					item.bounds=piece
					next.append(item)
		bands=next
	return bands
