extends RefCounted
const FULL = preload("res://assets/meadows_slice/ui/tools/showcase/tamagotchi.webp")
const FOX = preload("res://assets/meadows_slice/characters/fox/fox-0.webp")
const TURTLE = preload("res://assets/meadows_slice/characters/turtle/turtle-0.webp")

static var _art := []


static func texture(full: bool) -> Texture2D:
	if _art.is_empty():
		var occupied := FULL.get_image()
		occupied.convert(Image.FORMAT_RGBA8)
		# Keep the original hand-painted hardware in both states. Rendering
		# selects its warm button pigment; no separate painted shell can drift.
		for y in range(227,280):
			for x in range(197,252):
				var c := occupied.get_pixel(x,y)
				if c.a > .02 and c.h > .18 and c.h < .44 and c.s > .075:
					var target := Color.from_hsv(lerpf(.10,.145,smoothstep(.28,.94,c.v)),c.s,c.v,c.a)
					occupied.set_pixel(x,y,target)
		var empty := occupied.duplicate() as Image
		# Runtime mask around the rim of the projector. The cat is only the
		# overlay; leave the lens, lower housing and contact edge untouched.
		for y in range(0,196):
			for x in empty.get_width():
				var c := empty.get_pixel(x,y)
				var dx := float(x-153)
				var rim := 157.0 + dx*dx*.0029
				var coverage := smoothstep(rim-.8,rim+.8,y)
				if coverage < .001:
					if c.a > 0.0: empty.set_pixel(x,y,Color.TRANSPARENT)
					continue
				# The hologram overlaps the rear arc of the lens in the
				# source cel. At that joint, extend the lens' existing gold.
				if x > 101 and x < 202 and y < 177:
					var xfade := smoothstep(101.0,114.0,x)*(1.0-smoothstep(187.0,202.0,x))
					var blend := xfade*(1.0-smoothstep(173.0,178.0,y))
					var pigment := occupied.get_pixel(x,clampi(y+12,177,184))
					c = c.lerp(Color(pigment,c.a),blend)
				c.a *= coverage
				empty.set_pixel(x,y,c)
		_art = [ImageTexture.create_from_image(empty),ImageTexture.create_from_image(occupied)]
	return _art[1 if full else 0]


static func portrait(body: Node, visual: Sprite2D = null) -> Texture2D:
	if is_instance_valid(visual) and visual.texture != null: return visual.texture
	for child in body.get_children():
		if child is Sprite2D and child.texture != null and child.visible and not child.show_behind_parent:
			return child.texture
	match body.record.category:
		"fox","glitch_fox": return FOX
		"turtle": return TURTLE
	return null
