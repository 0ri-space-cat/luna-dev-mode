extends RefCounted
## F6 color doses are independent leases, not permanent appearance edits.
## Items and living bodies use the same pigment pass and their own world clock.
const Paint=preload("res://alpha2d/scripts/meadows/meadow_remote_paint.gd")
const Consumables=preload("res://alpha2d/scripts/runtime2d/consumable_profile_2d.gd")
const META:=&"meadow_color_states"
const MAX_SECONDS:=60
const CYCLE_SECONDS:=1.44
# Visible red → orange → yellow → green → cyan → blue → violet → magenta.
# No tween: phase changes select an authored step, never a grey intermediate.
const DISCO_HUES:=[.0,.075,.155,.325,.50,.625,.755,.9]
const RIFT_RAINBOW:=[{"id":"RAINBOW","value":3}]

static func rainbow_hue(phase:float)->float:
	return DISCO_HUES[clampi(floori(fposmod(phase,1.)*float(DISCO_HUES.size())),0,DISCO_HUES.size()-1)]
const RAINBOW_DONUT:=[{"id":"RAINBOW","value":12}]

static func _number(value:Variant,lo:float,hi:float)->bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value)>=lo and float(value)<=hi

static func valid_effects(effects:Variant,food:bool)->bool:
	if not effects is Array or effects.size()>Consumables.MAX_EFFECTS:return false
	var ordinary:Array=[]
	var special:Dictionary={}
	for e in effects:
		if not e is Dictionary:return false
		var id:Variant=e.get("id")
		if id not in ["COLOR","RAINBOW"]:
			ordinary.append(e)
			continue
		if special.has(id) or not Consumables.whole_in_range(e.get("value"),1,MAX_SECONDS):return false
		if id=="COLOR":
			if e.size()!=3 or not _number(e.get("hue"),0.,1.):return false
		elif e.size()!=2:return false
		special[id]=true
	if not special.is_empty() and ordinary.any(func(e):return e.get("id") in ["VORTEX","MORI"]):return false
	return Consumables.valid_effects(ordinary,food)

static func state(body:Node)->Dictionary:
	return body.get_meta(META,{})

static func valid_state(row:Variant,category:String)->bool:
	if not row is Dictionary or not row.keys().all(func(k):return k in ["static","rainbow","item_phase"]):return false
	if row.is_empty():return true
	if category in ["food","drink"]:
		return row.size()==1 and _number(row.get("item_phase"),0.,1.)
	if category not in ["player","fox","turtle","emot"] or row.has("item_phase"):return false
	for key in row:
		var lease:Variant=row[key]
		if not lease is Dictionary or lease.size()!=3 or not _number(lease.get("remaining"),0.000001,MAX_SECONDS) or not lease.get("source") is String or not lease.source.is_valid_identifier() or lease.source.length()>96:return false
		if not _number(lease.get("hue" if key=="static" else "phase"),0.,1.):return false
	return true

static func _write(body:Node,value:Dictionary)->void:
	if value.is_empty():
		if body.has_meta(META):body.remove_meta(META)
	else:body.set_meta(META,value)

static func restore(body:Node,row:Variant)->bool:
	if not valid_state(row,body.record.category):return false
	_write(body,row.duplicate(true))
	return true

static func apply_dose(world:Node,body:Node,effects:Array,source:String)->void:
	if not is_instance_valid(body) or not body.get_parameter("alive") or body.record.category not in ["player","fox","turtle","emot"]:return
	if not source.is_valid_identifier() or source.length()>96 or not effects.any(func(e):return e is Dictionary and e.get("id") in ["COLOR","RAINBOW"]):return
	var art:Sprite2D=world._visual_for_target(body.entity_id)
	if Paint.kind(body,art).is_empty():return
	var current:=state(body)
	for e in effects:
		if not valid_effects([e],false):continue
		if e.id=="COLOR":current.static={"remaining":float(e.value),"hue":float(e.hue),"source":source}
		elif e.id=="RAINBOW":current.rainbow={"remaining":float(e.value),"phase":0.0,"source":source}
	_write(body,current)
	present(world,body)

static func apply_rift_rainbow(world:Node,body:Node,source:String)->void:
	# A paint pulse must not shorten or reset a stronger existing food lease.
	if not is_instance_valid(body) or state(body).has("rainbow"):return
	apply_dose(world,body,RIFT_RAINBOW,source)

static func _item_color(body:Node)->Dictionary:
	if body.record.category not in ["food","drink"]:return {}
	var static_hue:float=-1.
	for e in body.food_effects:
		if e.get("id")=="RAINBOW":return {"rainbow":true}
		if e.get("id")=="COLOR":static_hue=float(e.hue)
	return {"hue":static_hue} if static_hue>=0. else {}

static func _display_hue(current:Dictionary)->float:
	if current.has("rainbow"):return rainbow_hue(float(current.rainbow.phase))
	if current.has("static"):return float(current.static.hue)
	return -1.

# Static recipe pigment is presented on the recipe edit; it has no clock.
# Check live recipe contents, not a cached classification, so a newly added
# rainbow or a removed rainbow with a pending phase is observed immediately.
static func needs_tick(body:Node)->bool:
	if body.has_meta(META):return true
	if body.record.category not in ["food","drink"]:return false
	for e in body.food_effects:
		if e.get("id")=="RAINBOW":return true
	return false

static func tick(world:Node,body:Node,elapsed:float)->void:
	var current:=state(body)
	var item:=_item_color(body)
	if item.get("rainbow",false):
		var had_phase:=current.has("item_phase")
		var previous:=float(current.get("item_phase",0.))
		current.item_phase=fposmod(previous+elapsed/CYCLE_SECONDS,1.)
		# Metadata dictionaries are reference values; subsequent phase edits
		# update the same persisted state without reattaching it each tick.
		if not had_phase:_write(body,current)
		if not had_phase or rainbow_hue(previous)!=rainbow_hue(current.item_phase):present(world,body)
		return
	if current.has("item_phase"):
		# A recipe can be edited in place. Drop the old rainbow phase and pigment.
		current.erase("item_phase")
		_write(body,current)
		present(world,body,true)
		return
	if current.is_empty():return
	var before:=_display_hue(current)
	var before_rainbow:=current.has("rainbow")
	for key in ["static","rainbow"]:
		if not current.has(key):continue
		var lease:Dictionary=current[key]
		lease.remaining=maxf(0.,float(lease.remaining)-elapsed)
		if lease.remaining<=.000001 or not body.get_parameter("alive"):
			current.erase(key)
		elif key=="rainbow":
			lease.phase=fposmod(float(lease.phase)+elapsed/CYCLE_SECONDS,1.)
	if current.is_empty():_write(body,current)
	if before!=_display_hue(current) or before_rainbow!=current.has("rainbow"):present(world,body,true)

static func present(world:Node,body:Node,force_clear:=false)->void:
	var current:=state(body)
	var item:=_item_color(body)
	var hue:float=-1.
	if current.has("rainbow"):hue=float(current.rainbow.phase)
	elif current.has("static"):hue=float(current.static.hue)
	elif item.get("rainbow",false):hue=float(current.get("item_phase",0.))
	elif item.has("hue"):hue=float(item.hue)
	if hue<0. and not force_clear:return
	var art:Sprite2D=world._visual_for_target(body.entity_id)
	if not Paint.prepare(body,art):return
	var enabled:=hue>=0.
	var disco:bool=current.has("rainbow") or item.get("rainbow",false)
	var angle:=rainbow_hue(hue) if disco and enabled else maxf(0.,hue)
	match Paint.kind(body,art):
		"hero":art.get_parent().set_temporary_pigment(enabled,angle,disco)
		"fox","turtle":art.set_temporary_pigment(enabled,angle,disco)
		"emot","pigment":configure(art.material as ShaderMaterial,enabled,angle,disco)

static func configure(material:ShaderMaterial,enabled:bool,hue:float,vivid:=false)->void:
	material.set_shader_parameter("temporary_pigment_enabled",enabled)
	material.set_shader_parameter("temporary_pigment_hue",hue)
	material.set_shader_parameter("temporary_pigment_vivid",vivid)

static func copy_state(world:Node,from:Node,to:Node)->void:
	_write(to,state(from).duplicate(true))
	present(world,to)
