extends RefCounted
## Stitch an authored part into one shared silhouette. Work only on covered
## attachment zones; the unoccluded silhouette, face and toe lines are not ink fills.
enum { NONE, THIGH, HEAD }
const FILL_LOW := .64
const RAYS := [Vector2i(1,0),Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1),
	Vector2i(1,1),Vector2i(-1,-1),Vector2i(1,-1),Vector2i(-1,1)]


static func stitch(part: Image, body: Image, at: Vector2i, joint: int) -> void:
	var width := part.get_width()
	var height := part.get_height()
	var src := part.duplicate() as Image
	var target_box := Rect2i(Vector2i.ZERO,body.get_size())
	for y in height:
		var v := float(y)/float(height-1)
		for x in width:
			var u := float(x)/float(width-1)
			var weight := _window(joint,u,v)
			if weight <= .01: continue
			var pt := at + Vector2i(x,y)
			if not target_box.has_point(pt): continue
			var c := src.get_pixel(x,y)
			if c.a < .04: continue
			var behind := body.get_pixelv(pt)
			var overlap := smoothstep(.12,.93,behind.a)
			if overlap < .02: continue
			var result := c
			var local := Vector2i(x,y)
			var visible_edge := _near_union_edge(src,body,local,at,target_box)
			if visible_edge: continue
			var at_edge := _near_edge(src,local,9)
			var strength := smoothstep(.10,.38,weight)*overlap
			# Replace the full antialiased boundary band, not just the
			# darkest pixels, so a pale ghost of the old edge cannot remain.
			if at_edge:
				var fill := _nearby(src,local,width,height)
				if fill.a > .5:
					if joint == HEAD and behind.v > FILL_LOW and c.a < .7:
						fill = fill.lerp(behind,.22)
					result = c.lerp(Color(fill,maxf(c.a,strength)),strength)
			if joint == THIGH and v < .45:
				var base := behind if behind.v >= FILL_LOW else _nearby(body,pt,body.get_width(),body.get_height())
				if base.a > .5:
					result = Color(base,result.a).lerp(result,smoothstep(.04,.46,v))
				if v < .16:
					result.a *= lerpf(1.0,smoothstep(.01,.15,v),overlap)
			part.set_pixel(x,y,result)


static func _window(joint: int, u: float, v: float) -> float:
	match joint:
		THIGH:
			return 1.0-smoothstep(.30,.61,v)
		HEAD:
			return (1.0-smoothstep(.65,.87,u))*smoothstep(.40,.62,v)
	return 0.0


static func _near_edge(src: Image, p: Vector2i, reach: int) -> bool:
	var bounds := Rect2i(Vector2i.ZERO,src.get_size())
	for ray: Vector2i in RAYS:
		var q := p + ray*reach
		if not bounds.has_point(q) or src.get_pixelv(q).a < .15:
			return true
	return false


static func _near_union_edge(src: Image, body: Image, p: Vector2i, at: Vector2i, bounds: Rect2i) -> bool:
	var local := Rect2i(Vector2i.ZERO,src.get_size())
	for ray: Vector2i in RAYS:
		var q := p + ray*2
		var bq := q + at
		if (not local.has_point(q) or src.get_pixelv(q).a < .35) \
				and (not bounds.has_point(bq) or body.get_pixelv(bq).a < .35):
			return true
	return false


static func _nearby(src: Image, p: Vector2i, width: int, height: int) -> Color:
	for radius in [2,4,6,9,13,17]:
		var sum := Color(0.0,0.0,0.0,0.0)
		var n := 0
		for ray: Vector2i in RAYS:
			var q: Vector2i = p+ray*int(radius)
			if q.x < 0 or q.x >= width or q.y < 0 or q.y >= height: continue
			var px := src.get_pixelv(q)
			if px.a < .91 or px.v < FILL_LOW: continue
			sum += px
			n += 1
		if n > 0: return sum/float(n)
	return Color.TRANSPARENT
