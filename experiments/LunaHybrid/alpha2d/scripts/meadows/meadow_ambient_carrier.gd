extends Node2D
## Passive distant ecology. An island and its unseen bearer have one
## transform and one calendar phase; seeing the bearer changes no gameplay.
## Views of the same stable identity share the same phase in every address.
const Alpha=preload("res://alpha2d/scripts/meadows/meadow_carrier_presentation.gd")
const MAX_VIEWS:=16
const MAX_IDENTITIES:=8
var spec:Dictionary
var island:Sprite2D
var bearer:Sprite2D
var phase:=-1.

static func _number(v:Variant,lo:float,hi:float)->bool:
	return (v is int or v is float) and is_finite(float(v)) and float(v)>=lo and float(v)<=hi

static func _point(v:Variant,lo:float=-9900.,hi:float=9900.)->Vector2:
	if not v is Array or v.size()!=2 or not _number(v[0],lo,hi) or not _number(v[1],lo,hi):return Vector2.INF
	return Vector2(v[0],v[1])

static func _art(row:Variant)->Dictionary:
	if not row is Dictionary or row.size()!=3:return {}
	var source:Variant=row.get("texture")
	var width:Variant=row.get("width")
	var contact:=_point(row.get("contact"),0.,1.)
	if not source is String or not source.begins_with("res://alpha2d/assets/") or ".." in source or not ResourceLoader.exists(source,"Texture2D") or not _number(width,32.,1400.) or not contact.is_finite():return {}
	var tex:=load(source) as Texture2D
	if tex==null:return {}
	var used:=Alpha._used_alpha_bounds(tex)
	if not used.has_area():return {}
	var scale_factor:=float(width)/used.size.x
	var size:=used.size*scale_factor
	return {"texture":tex,"used":used,"contact":contact,"scale":scale_factor,"extent":Rect2(-size*contact,size)}

static func parse(raw:Variant,region:Dictionary,address:String)->Dictionary:
	if not raw is Dictionary or not raw.keys().all(func(k):return k in ["id","kind","period","phase","sky_band","lookout","path","sway","island","bearer"]):return {}
	var identity:Variant=raw.get("id")
	var kind:Variant=raw.get("kind")
	var period:Variant=raw.get("period")
	var start:Variant=raw.get("phase",0)
	if not identity is String or not identity.begins_with("AM_BG_") or identity.length()<=6 or identity.length()>96 or not identity.is_valid_identifier() or kind not in ["MANTA","WALKER"]:return {}
	# Whole calendar divisions make the pose continuous at midnight.
	if not _number(period,12.,1440.) or float(period)!=int(period) or 1440%int(period)!=0 or not _number(start,0.,float(period)-1.):return {}
	var rect:Variant=raw.get("sky_band")
	if not rect is Array or rect.size()!=4:return {}
	var pos:=_point(rect.slice(0,2))
	var size:=_point(rect.slice(2,4),16.,4096.)
	if not pos.is_finite() or not size.is_finite():return {}
	var band:=Rect2(pos,size)
	if not region.bounds.encloses(band):return {}
	var sky_polygon:=PackedVector2Array([band.position,Vector2(band.end.x,band.position.y),band.end,Vector2(band.position.x,band.end.y)])
	# Never obscure or move real playable terrain. The level artist
	# reserves a sky portion of the painted backdrop for the projection.
	if not Geometry2D.intersect_polygons(region.deck.outline,sky_polygon).is_empty():return {}
	var lookout:Variant=raw.get("lookout")
	if not lookout is Array or lookout.size()!=3 or not _number(lookout[2],0.,180.):return {}
	var point:=_point(lookout.slice(0,2))
	if not point.is_finite():return {}
	var picture:=_art(raw.get("island"))
	var animal:=_art(raw.get("bearer"))
	if picture.is_empty() or animal.is_empty() or picture.texture==animal.texture:return {}
	var raw_path:Variant=raw.get("path")
	var sway:=_point(raw.get("sway",[0,0]),0.,80.)
	if not raw_path is Array or raw_path.is_empty() or raw_path.size()>8 or not sway.is_finite():return {}
	if kind=="WALKER" and raw_path.size()<2:return {}
	var path:Array[Vector2]=[]
	var extent:Rect2=picture.extent.merge(animal.extent)
	for item:Variant in raw_path:
		var at:=_point(item)
		if not at.is_finite() or at in path:return {}
		var swept:=Rect2(at+extent.position-sway,extent.size+sway*2.)
		if not band.encloses(swept):return {}
		path.append(at)
	if path.size()==1 and sway.is_zero_approx():return {}
	return {"id":identity,"kind":kind,"period":int(period),"phase_offset":float(start),"location":address,"lookout":Vector3(point.x,point.y,float(lookout[2])),"path":path,"sway":sway,"island":picture,"bearer":animal}

static func valid_set(regions:Dictionary)->bool:
	var identities:Dictionary={}
	var count:=0
	for region:Dictionary in regions.values():
		var seen:Dictionary={}
		for row:Dictionary in region.get("ambient_carriers",[]):
			count+=1
			if count>MAX_VIEWS or seen.has(row.id):return false
			seen[row.id]=true
			var shared:Dictionary={"kind":row.kind,"period":row.period,"phase":row.phase_offset}
			if identities.has(row.id) and identities[row.id]!=shared:return false
			identities[row.id]=shared
			if identities.size()>MAX_IDENTITIES:return false
	return true

static func phase_at(row:Dictionary,minute:float)->float:
	return fposmod(minute+float(row.phase_offset),float(row.period))/float(row.period)

static func position_at(row:Dictionary,normalized:float)->Vector2:
	var points:Array=row.path
	var progress:=normalized*points.size()
	var leg:=floori(progress)%points.size()
	var f:=smoothstep(0.,1.,fposmod(progress,1.))
	var base:Vector2=points[leg].lerp(points[(leg+1)%points.size()],f)
	return base+row.sway*Vector2(sin(normalized*TAU),cos(normalized*TAU))

func mount(row:Dictionary)->void:
	spec=row
	name="AmbientCarrier_"+str(row.id)+"_"+str(row.location)
	# Behind all interactive bodies, in a validated non-playable sky
	# band on top of the opaque painted backdrop.
	z_index=-18
	bearer=_sprite(row.bearer,"HiddenBearer")
	add_child(bearer)
	island=_sprite(row.island,"Island")
	add_child(island)
	bearer.hide()
	# Never spend even the first frame at the world origin. The owner
	# binds the actual loaded calendar before its first draw.
	sync_motion(0.)

static func _sprite(art:Dictionary,label:String)->Sprite2D:
	var sprite:=Sprite2D.new()
	sprite.name=label
	sprite.centered=false
	sprite.texture=art.texture
	sprite.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	sprite.scale=Vector2.ONE*art.scale
	sprite.offset=-(art.used.position+art.used.size*art.contact)
	return sprite

func sync_motion(minute:float)->void:
	var wanted:=phase_at(spec,minute)
	if wanted==phase:return
	phase=wanted
	position=position_at(spec,phase)

func present(ecology:Node,minute:float,ordinary_view:bool)->void:
	sync_motion(minute)
	var lookout:Vector3=spec.lookout
	bearer.visible=ordinary_view and ecology.can_perceive_point(spec.location,Vector2(lookout.x,lookout.y),lookout.z)
