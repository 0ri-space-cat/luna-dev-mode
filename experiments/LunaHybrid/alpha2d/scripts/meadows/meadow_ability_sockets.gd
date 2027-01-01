extends RefCounted
## Shared sockets for all future detached body effects: tongue, breath, water,
## impact, glow or attachments. Coordinates follow painted frame bounds.
const MAX_FRAME_BOUNDS:=128
static var _frame_bounds:Dictionary={}
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
# Anchors are ordinary texture-relative sockets. No alternate species art or
# mouth animation is required. Future sprites can supply a normalized socket
# via `ability_mouth_uv` (unmirrored, within their visible alpha bounds).
static func mouth(world:Node,body:Body)->Vector2:
	var art:Sprite2D=world._visual_for_target(body.entity_id)
	var aim:Vector2=body.get_meta(&"module_aim",Vector2.RIGHT)
	if not is_instance_valid(art) or art.texture==null:
		return body.global_position-Vector2(0,body.motion.elevation+body.body_height()*.58)+Vector2(signf(aim.x)*body.foot_radius()*.45,0)
	var uv:=Vector2(.26 if (aim.x<0)!=art.flip_h else .74,.40)
	match body.record.category:
		"fox":uv=Vector2(.89,.57)
		"cat":uv=Vector2(.34,.52)
		"turtle":uv=Vector2(.89,.43)
		"player","luna":
			var dir:StringName=art.get_parent().get("direction") if art.get_parent().get("direction")!=null else &"south"
			match dir:
				&"east",&"west":uv=Vector2(.72,.35)
				&"south_east",&"south_west":uv=Vector2(.65,.36)
				&"north_east",&"north_west":uv=Vector2(.73,.38)
				&"north":uv=Vector2(.53,.37)
				_:uv=Vector2(.55,.36)
			# Some mirrored Luna frames have separately drawn directional art.
			if dir in [&"west",&"south_west",&"north_west"] and not art.flip_h:uv.x=1.0-uv.x
	return art_pin(art,"mouth",uv)

static func center(world:Node,body:Body)->Vector2:
	var art:Sprite2D=world._visual_for_target(body.entity_id)
	if is_instance_valid(art) and art.texture!=null:return art_pin(art,"center",Vector2(.5,.53))
	return body.global_position-Vector2(0,body.motion.elevation+body.body_height()*.45)

# All effects may use their own named socket. An author may specify a
# different anchor per visual or per cel without editing any ability code.
static func art_pin(art:Sprite2D,name:String,fallback:Vector2)->Vector2:
	var uv:=_authored_uv(art,name,fallback)
	if art.flip_h:uv.x=1.0-uv.x
	if art.flip_v:uv.y=1.0-uv.y
	var bounds:=visible_bounds(art)
	return art.to_global(bounds.position+bounds.size*uv)

# Optional authored metadata applies to new species/cels without new poses.
static func _authored_uv(art:Sprite2D,name:String,fallback:Vector2)->Vector2:
	var sockets:Variant=art.get_meta(&"ability_sockets",{})
	var value:Variant=sockets.get(name,fallback) if sockets is Dictionary else fallback
	if name=="mouth" and art.has_meta(&"ability_mouth_uv"):value=art.get_meta(&"ability_mouth_uv")
	return value.clamp(Vector2.ZERO,Vector2.ONE) if value is Vector2 and value.is_finite() else fallback

static func visible_bounds(art: Sprite2D) -> Rect2:
	var tex := art.texture
	var region := Rect2(Vector2.ZERO,tex.get_size())
	if art.region_enabled:
		region=art.region_rect
	elif art.hframes>1 or art.vframes>1:
		var frame_size:=region.size/Vector2(art.hframes,art.vframes)
		region=Rect2(Vector2(art.frame_coords)*frame_size,frame_size)
	var key:=str(tex.get_instance_id())+":"+str(region)
	if not _frame_bounds.has(key):
		var uv:=Rect2(Vector2.ZERO,Vector2.ONE)
		var image:=tex.get_image()
		if image!=null and not image.is_empty():
			if image.is_compressed(): image.decompress()
			var r:=Rect2i(region).intersection(Rect2i(Vector2i.ZERO,image.get_size()))
			if r.has_area():
				var crop:=image.get_region(r)
				var used:=crop.get_used_rect()
				if used.has_area(): uv=Rect2(Vector2(used.position)/Vector2(r.size),Vector2(used.size)/Vector2(r.size))
		if _frame_bounds.size()>=MAX_FRAME_BOUNDS: _frame_bounds.erase(_frame_bounds.keys()[0])
		_frame_bounds[key]=uv
	var uv: Rect2=_frame_bounds[key]
	if art.flip_h: uv.position.x=1.0-uv.end.x
	if art.flip_v: uv.position.y=1.0-uv.end.y
	var bounds:=art.get_rect()
	return Rect2(bounds.position+uv.position*bounds.size,uv.size*bounds.size)
