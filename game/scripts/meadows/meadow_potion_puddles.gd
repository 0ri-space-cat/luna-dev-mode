extends Node2D
## Physical ground contact with an actual spilled dose. The puddle is not an
## inventory entity; its finite liquid lifetime and per-body contact ledger are
## saved alongside the other world effects and restored by the same timeline.
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
const Motion=preload("res://scripts/skeleton/elevation_motion_2d.gd")
const Colors=preload("res://scripts/meadows/meadow_color_states.gd")
const LIMIT:=12
const LIFETIME:=8.5
const RADIUS:=62.0
const ELONGATION:=.61
const SHATTER_META:=&"meadow_spill_on_landing"
const CATEGORIES:=["player","fox","turtle","emot"]
var world:Node
var rows:Dictionary={}
var _outlines:Dictionary={}

func setup(owner:Node)->void:
	world=owner
	z_index=-1 # above painted ground; below feet and all character cels

static func number(value:Variant,lo:float,hi:float)->bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value)>=lo and float(value)<=hi

static func point(value:Variant)->Vector2:
	if not value is Array or value.size()!=2 or not value.all(func(v):return number(v,-10000.,10000.)):return Vector2.INF
	return Vector2(float(value[0]),float(value[1]))

func _supported(at:Vector2,height:float,location:String)->bool:
	if not at.is_finite() or not world.spatial.contains(at) or world._entity_location(at)!=location:return false
	return world.actor.motion._has_support(at,height,world._decks,true) and world.actor._is_dry(at,height) and Body.clears_walls(at,height,1.,world._walls)

static func supported_effects(effects:Variant)->bool:
	return Colors.valid_effects(effects,false) and not effects.is_empty() and effects.all(func(e):return e.get("id") in ["COLOR","RAINBOW","HEAL","REGEN"])

func valid_state(raw:Variant,ids:Dictionary)->bool:
	if not raw is Dictionary or raw.size()>LIMIT:return false
	for key:Variant in raw:
		var row:Variant=raw[key]
		if not key is String or not key.is_valid_identifier() or not key.begins_with("PUDDLE_") or key.length()>96 or ids.has(key.trim_prefix("PUDDLE_")):return false
		if not row is Dictionary or row.size()!=7 or not row.get("location") is String or not world.route.locations.has(row.location):return false
		if not number(row.get("height"),0.,180.) or not number(row.get("remaining"),.000001,LIFETIME) or not number(row.get("radius"),40.,RADIUS+12.):return false
		var at:=point(row.get("point"))
		if not at.is_finite() or not world.spatial.contains(at) or world._entity_location(at)!=row.location or not supported_effects(row.get("effects")):return false
		if not row.get("hit") is Array or row.hit.size()>world._entity_limit():return false
		var seen:Dictionary={}
		for id in row.hit:
			if not id is String or seen.has(id) or not ids.has(id) or ids[id].category not in CATEGORIES:return false
			seen[id]=true
	return true

func snapshot()->Dictionary:
	var result:=rows.duplicate(true)
	for row:Dictionary in result.values():
		row.hit=row.hit.filter(func(id):return is_instance_valid(world.entities.get_entity(id)))
	return result

func restore(raw:Dictionary)->bool:
	for row:Dictionary in raw.values():
		if not _supported(point(row.point),row.height,row.location):return false
	rows=raw.duplicate(true)
	_outlines.clear()
	for key:String in rows:_outlines[key]=_outline(key,rows[key])
	queue_redraw()
	return true

func capacity_available()->bool:return rows.size()<LIMIT

## Called only on the actual grounded landing, before the original vial is
## removed. No detached/held vial can mysteriously leave a puddle.
func spill(body:Body)->bool:
	if not is_instance_valid(body) or body.stowed or body.record.category!="drink" or (not body.motion.grounded and not body.motion.landing_contact.is_finite()) or not supported_effects(body.food_effects) or not capacity_available():return false
	var contact:Vector3=body.motion.landing_contact
	var at:=Vector2(contact.x,contact.y) if contact.is_finite() else body.position
	var height:float=contact.z if contact.is_finite() else body.motion.elevation
	var location:String=world._entity_location(at)
	if not _supported(at,height,location):return false
	return _add_pool("PUDDLE_"+body.entity_id,body.food_effects,at,height,location)


# A deliberately thrown dose owns an independent liquid contact ledger even
# when its source bottle still has portions. The directly hit body has already
# received this dose, so it cannot receive it a second time from the splash.
func spill_throw(source:String,effects:Array,at:Vector2,height:float,location:String,receiver:Body=null)->bool:
	if not capacity_available() or not supported_effects(effects) or not _supported(at,height,location):return false
	var stem:="PUDDLE_THROW_%08x_"%abs(source.hash())
	var id:=""
	for i in range(LIMIT+1):
		var candidate:=stem+str(i)
		if not rows.has(candidate) and not is_instance_valid(world.entities.get_entity(candidate.trim_prefix("PUDDLE_"))):
			id=candidate;break
	if id.is_empty():return false
	var hit:Array=[]
	if is_instance_valid(receiver) and receiver.record.category in CATEGORIES:hit.append(receiver.entity_id)
	return _add_pool(id,effects,at,height,location,hit)


func _add_pool(id:String,effects:Array,at:Vector2,height:float,location:String,hit:Array=[])->bool:
	if rows.has(id):return false
	var radius:=RADIUS+float(abs(id.hash())%9)
	var row:Dictionary={"point":[at.x,at.y],"height":height,"location":location,"remaining":LIFETIME,"radius":radius,"effects":effects.duplicate(true),"hit":hit.duplicate()}
	rows[id]=row
	_outlines[id]=_outline(id,row)
	queue_redraw()
	return true

func _outline(id:String,row:Dictionary)->PackedVector2Array:
	var result:=PackedVector2Array()
	var center:=point(row.point)
	var seed:=float(abs(id.hash())%101)
	var radii:=PackedFloat32Array()
	var vectors:=PackedVector2Array()
	for i in 60:
		var theta:=TAU*float(i)/60.
		var wave:=1.+sin(theta*3.+seed)*.075+cos(theta*5.+seed*.51)*.055+sin(theta*8.+seed*.3)*.032
		var v:=Vector2(cos(theta),sin(theta)*ELONGATION)*float(row.radius)*wave
		# Liquid stays on this same dry surface and never crosses a wall.
		vectors.append(v)
		for scale_factor:float in [1.0,.94,.88,.82,.76,.70,.64,.58,.52,.46,.40,.34,.28,.22,.16,.10,0.]:
			var end:=center+v*scale_factor
			if _supported(end,row.height,row.location) and Body.segment_clears_walls(Vector3(center.x,center.y,row.height+2.),Vector3(end.x,end.y,row.height+2.),world._walls):
				radii.append(scale_factor)
				break
	# Smooth only inward: preserve every support constraint while removing
	# the sharp radial teeth a hard clipping boundary would produce.
	for i in 60:
		var factor:=float(radii[i])
		for j in range(-12,13):factor=minf(factor,float(radii[posmod(i+j,60)])+absf(float(j))*.035)
		result.append(vectors[i]*factor)
	return result

func _touches(id:String,row:Dictionary,body:Body)->bool:
	if not is_instance_valid(body) or body.stowed or not body.get_parameter("alive") or body.record.category not in CATEGORIES or body.ghost_phased or not body.motion.grounded or body.location_id!=row.location or not is_equal_approx(body.motion.elevation,float(row.height)):return false
	var center:=point(row.point)
	var delta:=body.position-center
	if Vector2(delta.x,delta.y/ELONGATION).length()>float(row.radius)+body.foot_radius():return false
	var gain:=maxf(.10,smoothstep(0.,.25,LIFETIME-float(row.remaining)))
	var outline:PackedVector2Array=_outlines.get(id,PackedVector2Array())
	var local:=delta/gain
	var contact:=Geometry2D.is_point_in_polygon(local,outline)
	if not contact:
		for i in outline.size():
			if local.distance_to(Geometry2D.get_closest_point_to_segment(local,outline[i],outline[(i+1)%outline.size()]))*gain<=body.foot_radius()*.7:
				contact=true
				break
	if not contact:return false
	return body._is_dry(body.position,row.height) and Body.segment_clears_walls(Vector3(center.x,center.y,row.height+2.),Vector3(body.position.x,body.position.y,row.height+2.),world._walls)

func tick(dt:float)->void:
	if rows.is_empty() or dt<=0.:return
	for id:String in rows.keys():
		var row:Dictionary=rows[id]
		row.remaining=maxf(0.,float(row.remaining)-dt)
		if row.remaining<=.00001 or not _supported(point(row.point),row.height,row.location):
			rows.erase(id)
			_outlines.erase(id)
			continue
		for identity:String in world.entities.list_ids():
			if identity in row.hit:continue
			var body:=world.entities.get_entity(identity) as Body
			if not _touches(id,row,body):continue
			row.hit.append(identity)
			world._apply_meadow_dose(body,row.effects,id)
			# A contacted creature retains its own colors during digital jitter;
			# any actual potion pigment is independently applied by the dose.
			if not id.begins_with("PUDDLE_THROW_"):world.rift.affected_body(identity)
	queue_redraw()

func _pigment(row:Dictionary,age:float)->Color:
	for e:Dictionary in row.effects:
		if e.id=="RAINBOW":return Color.from_hsv(fposmod(age*.36,1.),.70,.99)
		if e.id=="COLOR":return Color.from_hsv(float(e.hue),.67,.98)
	return Color("#f4a7df")

func _draw()->void:
	for id:String in rows:
		var row:Dictionary=rows[id]
		var outline:PackedVector2Array=_outlines.get(id,PackedVector2Array())
		if outline.size()<3:continue
		var center:=point(row.point)-Vector2(0,row.height)
		var age:=LIFETIME-float(row.remaining)
		var gain:=smoothstep(0.,.25,age)
		if age<.25:gain=maxf(.10,gain)
		var fade:=smoothstep(0.,.9,float(row.remaining))
		var ink:=_pigment(row,age)
		# Ordinary bottles carry their actual ingredient color. The earlier
		# corrupted-rift pool is deliberately left at its established matte.
		# Stronger pigment makes the finite liquid legible on yellow grass.
		var direct:=id.begins_with("PUDDLE_THROW_")
		if direct and not row.effects.any(func(e):return e.id in ["COLOR","RAINBOW"]):ink=Color("#ef63b1")
		var shape:=PackedVector2Array()
		for p:Vector2 in outline:shape.append(center+p*gain)
		draw_colored_polygon(shape,Color(ink.darkened(.23),(.39 if direct else .27)*fade))
		var inner:=PackedVector2Array()
		for p:Vector2 in outline:inner.append(center+p*gain*.91)
		draw_colored_polygon(inner,Color(ink,(.44 if direct else .29)*fade))
		# Translucent liquid has a softly doubled meniscus, not a flat marker.
		var sheen:=PackedVector2Array()
		for p:Vector2 in outline:sheen.append(center+p*gain*.70+Vector2(-2.,-3.)*gain)
		draw_colored_polygon(sheen,Color(ink.lightened(.17),.10*fade))
		shape.append(shape[0])
		draw_polyline(shape,Color(ink.darkened(.25),.38*fade),1.25,true)
		var highlight:=PackedVector2Array()
		for i in range(31,45):highlight.append(center+outline[i]*gain*.72)
		draw_polyline(highlight,Color(ink.lightened(.80),.58*fade),1.5,true)
		var thin:=PackedVector2Array()
		for i in range(18,25):thin.append(center+outline[i]*gain*.61)
		draw_polyline(thin,Color(ink.lightened(.88),.36*fade),1.0,true)
		for i in [32,38,46]:
			var glint:=center+outline[i]*gain*.62
			draw_circle(glint,1.2*gain,Color(ink.lightened(.9),.68*fade),true,-1,true)
		# A genuinely impacted vial has a short splash/ripple and tiny broken
		# glass flecks. The contact shape is the settled liquid, not the flash.
		if age<.52:
			var t:=clampf(age/.52,0.,1.)
			for i in 7:
				var angle:=float(i)*TAU/7.+float(abs(id.hash())%12)
				var d:=Vector2(cos(angle),sin(angle)*.70)*float(row.radius)*(.30+.78*t)
				var splash:=center+d-Vector2(0,sin(PI*t)*18.)
				draw_circle(splash,maxf(1.2,3.5*(1.-t)),Color(ink.lightened(.44),(1.-t)*.92),true,-1,true)
				if i%2==0:
					var direction:=Vector2.from_angle(angle+t*4.)
					draw_colored_polygon(PackedVector2Array([splash+direction*4.,splash-direction*2.+direction.orthogonal()*2.4,splash-direction*1.5-direction.orthogonal()*2.]),Color("#defbff",.82*(1.-t)))
			var ring:=PackedVector2Array()
			for i in 41:
				var theta:=TAU*float(i)/40.
				ring.append(center+Vector2(cos(theta),sin(theta)*ELONGATION)*float(row.radius)*t)
			draw_polyline(ring,Color.WHITE*Color(1,1,1,(1.-t)*.54),1.8,true)
