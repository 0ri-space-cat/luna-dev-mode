extends Node2D
## A visual cause for the existing physical moving support. One persistent
## assembly, no extra Entity, auxiliary mass, collision or saved pose.
const EMOT_ART=preload("res://alpha2d/assets/meadows_slice/world/antimemetic/emot.webp")
const IRIDESCENCE=preload("res://alpha2d/assets/meadows_slice/world/antimemetic/emot_iridescence.gdshader")
const GAP:=4.0
const DEFAULT_EMOT_HEIGHT:=66.0
var surface:Dictionary
var location:String
var plate:Sprite2D
var supporters:Array[Sprite2D]=[]
var anchors:Array[Vector2]=[]
var emot_height:=DEFAULT_EMOT_HEIGHT
var supporter_drop:=GAP
var _presented_height:=INF
static var _art_bounds:Dictionary={}

static func _number(value:Variant,low:float,high:float)->bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value)>=low and float(value)<=high

static func _uv(value:Variant)->Vector2:
	if not value is Array or value.size()!=2 or not _number(value[0],0.,1.) or not _number(value[1],0.,1.):return Vector2.INF
	return Vector2(value[0],value[1])

# A new platform may opt into its own approved art and hidden supporters.
# The same parser is used by catalog and manually exported scene specs.
static func parse(raw:Variant,bounds:Rect2,minimum:float)->Dictionary:
	if not raw is Dictionary or not raw.keys().all(func(k):return k in ["plate","contact","emots","emot_height"]):return {}
	var path:Variant=raw.get("plate")
	var contact:=_uv(raw.get("contact"))
	var positions:Variant=raw.get("emots",[])
	var size:Variant=raw.get("emot_height",DEFAULT_EMOT_HEIGHT)
	if not path is String or not path.begins_with("res://alpha2d/assets/") or ".." in path or not ResourceLoader.exists(path,"Texture2D") or not contact.is_finite():return {}
	if not positions is Array or positions.size()>4 or not _number(size,24.,90.) or (positions.is_empty() and raw.has("emot_height")):return {}
	var width:float=float(size)*EMOT_ART.get_width()/EMOT_ART.get_height()
	var anchors:Array[Vector2]=[]
	for value in positions:
		var uv:=_uv(value)
		if not uv.is_finite():return {}
		var at:=bounds.position+uv*bounds.size
		if at.x-bounds.position.x<width*.5 or bounds.end.x-at.x<width*.5:return {}
		if anchors.any(func(other):return at.distance_to(other)<maxf(width,float(size))+GAP):return {}
		anchors.append(at)
	var texture:=load(path) as Texture2D
	if texture==null:return {}
	var used:Rect2=_used_alpha_bounds(texture)
	if not used.has_area():return {}
	# The top of the supporter meets the actual painted underside,
	# not an arbitrary offset that could hide it completely inside a
	# thick rock. Preserve room below the deck over the full stroke.
	var drop:=maxf(GAP,used.size.y*(1.0-contact.y)*bounds.size.x/used.size.x)
	if not positions.is_empty() and drop+float(size)>minimum:return {}
	return {"texture":texture,"used":used,"contact":contact,"anchors":anchors,"emot_height":float(size),"supporter_drop":drop}

# Art cropping is derived once per resource, not once for every level,
# profile preflight or history reconstruction sharing the same plate.
static func _used_alpha_bounds(texture:Texture2D)->Rect2:
	var id:=texture.get_instance_id()
	if _art_bounds.has(id) and _art_bounds[id].texture.get_ref()==texture:return _art_bounds[id].bounds
	var pixels:=texture.get_image()
	if pixels==null or pixels.is_empty():return Rect2()
	if pixels.is_compressed() and pixels.decompress()!=OK:return Rect2()
	var used:=Rect2(pixels.get_used_rect())
	if _art_bounds.size()>=128:_art_bounds.erase(_art_bounds.keys()[0])
	_art_bounds[id]={"texture":weakref(texture),"bounds":used}
	return used

func mount(row:Dictionary,data:Dictionary)->void:
	surface=row.surface
	location=row.location
	position=surface.bounds.get_center()
	emot_height=data.emot_height
	supporter_drop=data.supporter_drop
	anchors.assign(data.anchors)
	plate=Sprite2D.new()
	plate.name="PlatformPlate"
	plate.texture=data.texture
	plate.centered=false
	plate.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	# Fit actual opaque width, preserve aspect ratio and use an explicit
	# contact in the source art rather than stretching a sprite to a deck.
	var used:Rect2=data.used
	plate.scale=Vector2.ONE*(surface.bounds.size.x/used.size.x)
	plate.offset=-(used.position+used.size*Vector2(data.contact))
	add_child(plate)
	for i in anchors.size():
		var art:=Sprite2D.new()
		art.name="HiddenSupporter_%d"%i
		art.texture=EMOT_ART
		art.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
		art.scale=Vector2.ONE*(emot_height/EMOT_ART.get_height())
		art.modulate.a=.92
		# Behind the plate itself, without adding a separate sorted body.
		art.z_index=-1
		var material:=ShaderMaterial.new()
		material.shader=IRIDESCENCE
		art.material=material
		add_child(art)
		art.hide()
		supporters.append(art)
	sync_height()

func emitter_height()->float:
	return float(surface.height)-supporter_drop-emot_height*.5

func sync_height()->void:
	var height:float=surface.height
	if _presented_height==height:return
	_presented_height=height
	plate.position=Vector2(0,-height)
	for i in supporters.size():
		supporters[i].position=anchors[i]-position-Vector2(0,emitter_height())

func present(ecology:Node,enabled:bool,age:float)->void:
	sync_height()
	for i in supporters.size():
		var art:=supporters[i]
		art.visible=enabled and ecology.can_perceive_point(location,anchors[i],emitter_height())
		if art.visible:(art.material as ShaderMaterial).set_shader_parameter(&"phase",age*.7+float(i)*.27)
