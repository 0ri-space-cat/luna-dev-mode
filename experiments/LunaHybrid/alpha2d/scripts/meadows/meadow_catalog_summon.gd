extends Node
## Encounter-gated authored forms. Only explicitly selected real bank instances install.
const Dial = preload("res://alpha2d/scripts/meadows/meadow_arcade_dial.gd")
const Body = preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Fauna = preload("res://alpha2d/scripts/meadows/meadow_fox_visual.gd")
const Hue = preload("res://alpha2d/scripts/meadows/remote_fox_palette.gd")
const Turtle = preload("res://alpha2d/scripts/meadows/turtle_coat_profile.gd")
const CatSprite = preload("res://alpha2d/scripts/meadows/meadow_cat_visual.gd")
const PRINT = preload("res://alpha2d/assets/meadows_slice/fx/catalog_rain.gdshader")
const Rain = preload("res://alpha2d/scripts/meadows/pink_rain.gd")
const MAX_CATALOG_SIZE := 3.0
const FOX_IDLE = preload("res://alpha2d/assets/meadows_slice/characters/fox/fox-0.webp")
var view: Node
const Bank = preload("res://alpha2d/scripts/meadows/meadow_ability_bank.gd")
var bank: Bank
var live_id := ""
var serial := 0
var pending: Sprite2D


func forms(encounters: Dictionary) -> Array:
	var result := []
	for id: String in encounters:
		if id not in ["fox","turtle","cat"] or not view.species_available(id): continue
		var form: Dictionary = encounters[id].duplicate()
		form.merge({"group":"Луговая фауна","studied":true,"available":true,"slots":4,
			"default_size":.8 if id == "turtle" else 1.0,
			"max_size":minf(MAX_CATALOG_SIZE,float(view.parameters.get_spec(id,"size").get("max",2.0))),
			"default_speed":.9 if id == "fox" else (.4 if id == "turtle" else 2.0)},true)
		if id == "cat":
			form["portrait"] = CatSprite.Art.SPAWN_CAT
		else:
			var fox := id == "fox"
			form["portrait"] = FOX_IDLE if fox else view.TURTLE_CELS[0]
			form["coat_mask"] = Fauna.COAT_MASKS[0] if fox else Turtle.MASKS[0]
			var colors := [{"id":"original","label":"Исходный","tint":Color("#d89d64" if fox else "#90a465")}]
			for i: int in Hue.SWATCHES.size():
				var preset: StringName = Hue.palette_id(i) if fox else Turtle.SPECTRUM[i]
				var swatches: Array = Hue.SWATCHES[i] if fox else Turtle.PALETTES[preset]
				colors.append({"id":String(preset),"label":Hue.NAMES[i] if fox else Turtle.LABELS[preset],
					"tint":Color(swatches[1 if fox else 4]),"swatches":swatches,"cooling":1.0 if fox else 0.0})
			form["colors"] = colors
		result.append(form)
	return result


func find_support(body_size: float = 1.0, anchor:Body=null) -> Vector2:
	if anchor==null:anchor=view.actor
	var canvas: Transform2D = view.get_viewport().get_canvas_transform()
	var visible: Rect2 = view.get_viewport_rect().grow(-46)
	var facing: float = (canvas.affine_inverse() * view.get_viewport().get_mouse_position()-anchor.position).angle()
	# A pass with lateral clearance keeps the new silhouette off Luna's face.
	# In a small nook still allow a valid point if the preferred one is blocked.
	var fallback := Vector2.INF
	var open_side := Vector2.INF
	for radius: float in [108.0,96.0,76.0]:
		for i: int in 12:
			var bias := (float((i+1) >> 1) if i % 2 else -float(i >> 1))
			var offset := Vector2.from_angle(facing+bias*TAU/12)*radius
			var point: Vector2 = anchor.position+offset
			if (anchor==view.actor and not visible.has_point(canvas*(point-Vector2(0,30)))) or not _safe(point,body_size,anchor):
				continue
			if absf(offset.x) >= 92.0 or offset.y >= 88.0:
				if _clear_silhouette(point,body_size):
					return point
				if not open_side.is_finite():
					open_side = point
			if not fallback.is_finite():
				fallback = point
	return open_side if open_side.is_finite() else fallback


func _clear_silhouette(point: Vector2,body_size: float=1.0) -> bool:
	for id: String in view.entities.list_ids():
		var body := view.entities.get_entity(id) as Body
		if body == null or body == view.actor or body.stowed or not body.visible or not body.record.has_role("CREATURE"):
			continue
		var offset := body.position-Vector2(0,body.motion.elevation)-point
		var scale := .5*(body_size+body.body_size)
		if absf(offset.x) < 83.0*scale and absf(offset.y) < 75.0*scale:
			return false
	return true


func held() -> bool:
	return is_instance_valid(view.actor) and view.tool_is_carried("catalog") 		and view.hud.active_tool() == "catalog"


func allowed(source:Dictionary={}) -> bool:
	return (held() if source.is_empty() else source.get("id")=="catalog" and view.rift.source_live(source)) and not is_instance_valid(pending) 		and view.entities.count_live() < view._entity_limit()


func find_ground_support(source:Dictionary,body_size:float,row:Dictionary)->Vector2:
	for i in 36:
		var point:Vector2=view.rift._screen_world_point(row,0.)
		if _safe(point,body_size,null,source):return point
	return Vector2.INF

func _safe(point: Vector2, body_size: float = 1.0, anchor:Body=null,source:Dictionary={}) -> bool:
	if not source.is_empty():
		if not view.rift.ground_drop_safe(source,point,0.,160.,body_size):return false
		return view.actor.fits_walls_at(point,0.,Body.FOOT_RADIUS*body_size)
	if anchor==null:anchor=view.actor
	if not view._can_drop_at(anchor,point,0.0,view.WandPolicy.REACH_PX,anchor) or view._spawn_is_occupied(point,0.0) \
			or view._entity_location(point) != view.actor.get_world_location_id():
		return false
	var radius := Body.FOOT_RADIUS*body_size
	var support := Body.ElevationMotion.new()
	support.safe_margin = 14.0*body_size
	if not support._has_support(point,0.0,view.actor.surfaces,true) or not view.actor.fits_walls_at(point,0.0,radius):
		return false
	for id: String in view.entities.list_ids():
		var other := view.entities.get_entity(id) as Body
		if other != null and not other.stowed and 0.0 < other.motion.elevation+other.body_height() and other.motion.elevation < Body.BODY_HEIGHT*body_size \
				and other.position.distance_to(point) < radius+other.foot_radius():
			return false
	return true


func begin(form: Dictionary, color_id: String, point: Vector2, settings: Dictionary = {}, tokens: Array[String] = [],source:Dictionary={}) -> bool:
	var child_size := float(settings.get("size",form.get("default_size",1.0)))
	var child_speed := float(settings.get("speed",form.get("default_speed",2.0)))
	if not is_finite(child_size) or not is_finite(child_speed):
		return false
	var kind := str(form.get("id",""))
	if kind not in ["fox","turtle","cat"] or not view.species_available(kind):return false
	var maximum := minf(MAX_CATALOG_SIZE,float(view.parameters.get_spec(kind,"size").get("max",2.0)))
	if child_size < .5 or child_size > maximum or not view.parameters.normalize(kind,"size",child_size).get("ok",false):return false
	child_size = snappedf(child_size,.1)
	child_speed = snappedf(clampf(child_speed,0.0,5.0),.1)
	if not allowed(source) or not point.is_finite() or not _safe(point,child_size,null,source) or not form.get("studied",false):
		return false
	var selected: Dictionary = bank.catalog_selection(view.ENTITY_ID,tokens)
	if selected.size() != tokens.size():
		return false
	var owner: String = view.actor.entity_id
	if not form.get("available",false) or form.get("boss",false):
		return false
	var coat := &"original"
	var chosen := {}
	if not color_id.is_empty() and color_id != "original":
		for value: Dictionary in form.get("colors",[]):
			if value.get("id") == color_id: chosen = value
		if chosen.is_empty(): return false
		coat = StringName(color_id)
	var print_material := ShaderMaterial.new()
	print_material.shader = PRINT
	if not chosen.is_empty():
		var swatches: Array = chosen.get("swatches",[])
		print_material.set_shader_parameter("coat_mask",form.get("coat_mask"))
		Fauna.configure_coat(print_material,swatches,float(chosen.get("cooling",0.0)),kind=="fox",swatches.size()==9)
	pending = Sprite2D.new()
	pending.texture = form["portrait"]
	pending.material = print_material
	view.layer.add_child(pending)
	pending.position = point
	if kind == "cat":
		pending.scale = Vector2.ONE * CatSprite.BASE_SCALE * child_size
		pending.position.y -= CatSprite.FOOT_Y * child_size
		pending.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	else:
		var crop := Rect2(pending.texture.get_image().get_used_rect())
		pending.offset = pending.texture.get_size()*.5 - crop.position - Vector2(.51,.97)*crop.size
		pending.scale = Vector2.ONE*(76.0 if kind == "fox" else 81.0)*child_size/crop.size.y
	var rain := Rain.new()
	rain.playback_speed = 1.75
	rain.catalog_print = print_material
	rain.bind_sprite(pending)
	rain.finished.connect(_materialize.bind(form,coat,point,child_size,child_speed,owner,selected,source.duplicate(true)),CONNECT_ONE_SHOT)
	rain.tree_exited.connect(pending.queue_free,CONNECT_DEFERRED | CONNECT_ONE_SHOT)
	pending.add_child(rain)
	return true


func _materialize(form: Dictionary, coat: StringName, point: Vector2,
		child_size: float, child_speed: float, owner: String, selected: Dictionary,source:Dictionary={}) -> void:
	var tokens: Array[String] = []
	tokens.assign(selected.keys())
	if view.actor.entity_id != owner or not (view.tool_is_carried("catalog") if source.is_empty() else view.rift.source_live(source)) or not _safe(point,child_size,null,source) \
			or view.entities.count_live() >= view._entity_limit() or bank.catalog_selection(view.ENTITY_ID,tokens) != selected:
		return
	var kind: String = form["id"]
	var body:=_create(kind,form["label"],point,child_size,child_speed,coat,source)
	if body==null:return
	if not bank.catalog_install(view.ENTITY_ID,body.entity_id,selected):
		_discard(body)
		return
	pending.hide()
	live_id=body.entity_id
	if not source.is_empty():view.rift.affected_body(body.entity_id)


## A damaged catalog has no stable preview/confirmation stage. It commits
## real creatures immediately, with the shared glitch presentation. Their
## lifetime is ordinary world state, not tied to the source or its lease.
func rift_print(form:Dictionary,color_id:String,point:Vector2,settings:Dictionary,tokens:Array[String],source:Dictionary)->bool:
	if source.is_empty() or source.get("id")!="catalog" or not view.rift.source_live(source) or not allowed(source):return false
	var kind:=str(form.get("id",""))
	if kind not in ["fox","turtle","cat"] or not view.species_available(kind) or not form.get("studied",false) or not form.get("available",false) or form.get("boss",false):return false
	var size:=snappedf(clampf(float(settings.get("size",1.)),.5,2.),.1)
	var speed:=snappedf(clampf(float(settings.get("speed",1.)),0.,5.),.1)
	if not point.is_finite() or not _safe(point,size,null,source):return false
	var selected:Dictionary=bank.catalog_selection(view.ENTITY_ID,tokens)
	if selected.size()!=tokens.size():return false
	# Keep a bounded population of real corruption prints per region, even
	# when the user repeatedly dips the tool.
	var printed:=0
	for identity:String in view.entities.list_ids():
		var other:=view.entities.get_entity(identity) as Body
		if identity.begins_with("CATALOG_") and is_instance_valid(other) and other.location_id==source.location:printed+=1
	if printed>=20:return false
	var body:=_create(kind,form["label"],point,size,speed,StringName(color_id),source)
	if body==null:return false
	if not bank.catalog_install(view.ENTITY_ID,body.entity_id,selected):
		_discard(body)
		return false
	live_id=body.entity_id
	view.rift.affected_body(body.entity_id)
	return true

func _discard(body:Body)->void:
	view._ambient_patrols.erase(body.entity_id)
	view.fire.untrack_body(body)
	view.entities.unregister_entity(body.entity_id)
	body.hide()
	body.process_mode=Node.PROCESS_MODE_DISABLED
	body.queue_free()


# Common ordinary fauna materializer. The catalog owns its printing ID
# and placement policy; other real ecological arrivals supply their own
# identity, support and checked patrol. No module/bank transaction here.
func create_ordinary(kind:String,label:String,id:String,path:Array,height:float,child_size:float,child_speed:float,coat:StringName)->Body:
	if not view.species_available(kind) or kind not in ["fox","turtle","cat"] or path.size()!=3:return null
	var point:Vector2=path[0]
	var body:Body
	if kind=="cat":
		body=view.spawn_entity({"id":id,"category":kind,"label":label,"material":"FABRIC"},point,height)
		if body==null:return null
		body.reparent(view.layer,true)
		if not body.set_parameter("size",child_size):
			_discard(body)
			return null
		view._add_cat_visual(body)
	else:
		body=view._spawn_demo_fauna(id,kind,label,path,.9,1.3,height)
		if body==null:return null
		if not body.set_parameter("size",child_size):
			_discard(body)
			return null
		body.birth_point=point
		var art:Fauna=view._add_fauna_visual(body,kind)
		if kind=="fox":Hue.install(art)
		if not art.set_coat_palette(coat):
			_discard(body)
			return null
		view.fire.track_body(body,art)
	if not body.set_parameter("speed",child_speed):
		_discard(body)
		return null
	return body


func _create(kind:String,label:String,point:Vector2,child_size:float,child_speed:float,coat:StringName,source:Dictionary={})->Body:
	if serial>=1000000:return null
	serial+=1
	var path:Array=[point,point+Vector2(40,0),point+Vector2(16,28)]
	if kind!="cat":
		for i:int in range(1,path.size()):
			if not _safe(path[i],child_size,null,source):path[i]=point
	return create_ordinary(kind,label,"CATALOG_%s_%d"%[kind.to_upper(),serial],path,0.,child_size,child_speed,coat)


# Two actual Ori bodies know their own catalogue. This is a separate
# author-approved autonomous use: no player inventory, discovery, modules,
# preview, or last selected entity is changed. Share the real materializer
# and serial allocator, and choose support relative to the pair, not Luna.
func print_for_named_pair(a:Body,b:Body)->String:
	if not is_instance_valid(a) or not is_instance_valid(b) or a==b or a.record.category!="hero_ori" or b.record.category!="hero_ori":return ""
	if a.location_id!=b.location_id or not a.motion.grounded or not b.motion.grounded or not is_zero_approx(a.motion.elevation) or not is_zero_approx(b.motion.elevation):return ""
	if not view.species_available("fox") or view.entities.count_live()>=view._entity_limit() or serial>=1000000:return ""
	var center:=(a.position+b.position)*.5
	for offset:Vector2 in [Vector2(0,90),Vector2(0,-90),Vector2(12,75),Vector2(-12,75),Vector2(12,-75),Vector2(-12,-75),Vector2(0,62),Vector2(0,-62)]:
		var point:=center+offset
		if view._entity_location(point)!=a.location_id or not _named_print_safe(a,b,point):continue
		var path:Array=[point,point+Vector2(40,0),point+Vector2(16,28)]
		for i:int in range(1,path.size()):
			if not _named_print_safe(a,b,path[i]):path[i]=point
		var identity:="CATALOG_FOX_%d"%(serial+1)
		if is_instance_valid(view.entities.get_entity(identity)):return ""
		var body:=create_ordinary("fox","Лисичка",identity,path,0.,1.,.9,&"original")
		if body==null:continue
		serial+=1
		return body.entity_id
	return ""

func _named_print_safe(a:Body,b:Body,point:Vector2)->bool:
	return view._entity_location(point)==a.location_id and not view._spawn_is_occupied(point,0.) and view._can_drop_at(a,point,0.,view.WandPolicy.REACH_PX,a) and view._can_drop_at(b,point,0.,view.WandPolicy.REACH_PX,b)


# The terminal creates an ordinary body with no donor, bank transaction
# or discovery requirement. Keep the catalog's preview and live_id intact.
func spawn_plain(kind:String,count:int,defaults:Dictionary,anchor:Body=null)->int:
	if anchor==null:anchor=view.actor
	if not is_zero_approx(anchor.motion.elevation):return 0
	if kind not in ["fox","turtle","cat"] or not view.species_available(kind) or is_instance_valid(pending):return 0
	if count<1 or count>20 or not view.actor.motion.grounded or view.actor.is_attached() or view.actor.has_passenger():return 0
	var values:={"size":.8 if kind=="turtle" else 1.0,"speed":{"fox":.9,"turtle":.4,"cat":2.0}[kind]}
	for key in defaults.get(kind,{}):
		var policy:=Dial.rule(view.parameters.get_spec(kind,key))
		var raw:Variant=defaults[kind][key]
		if policy.is_empty():
			if not view.parameters.normalize(kind,key,raw).get("ok",false):return 0
			values[key]=raw
		else:
			values[key]=Dial.response(raw,policy)
	var created:=0
	for i in count:
		if view.entities.count_live()>=view._entity_limit():break
		var point:=find_support(values["size"],anchor)
		if not point.is_finite():break
		var body:=_create(kind,{"fox":"Лисичка","turtle":"Черепашка","cat":"Кошка"}[kind],point,values["size"],values.speed,&"original")
		if body==null:break
		var applied:=true
		var dials:Dictionary={}
		for key in defaults.get(kind,{}):
			if key not in ["size","speed"] and not body.set_parameter(key,values[key]):
				applied=false
				break
			if not Dial.rule(view.parameters.get_spec(kind,key)).is_empty():
				dials[key]={"dial":String.num(float(defaults[kind][key]),4),"actual":body.get_parameter(key)}
		if not applied:
			_discard(body)
			break
		body.set_meta(&"meadow_arcade_dials",dials)
		created+=1
	return created
