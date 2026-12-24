extends RefCounted
## The template belongs to STAMP_SLOT; temporary grants never enter ABILITY_SET.
const Properties = preload("res://ui/meadows_slice/meadow_scanner_properties.gd")
const DURATION := 90.0
const LAMP_ID := "MEADOWS_LAMP_DONOR"
const NIGHT_BEARER_MASK := 2
const LAMP_ART = preload("res://assets/meadows_slice/world/stamp-lamp.webp")
const Body = preload("res://scripts/skeleton/entity_body_2d.gd")
const GlowContour = preload("res://scripts/meadows/meadow_target_preview.gd")
var view: Node
var bank
var marks := {}
var lamp: Body
var _lamp_light: PointLight2D
var _lamp_emission: Sprite2D
var _lamp_art: Sprite2D
var _lamp_base_size := 1.0

func _init(owner: Node, service) -> void:
	view = owner
	bank = service

func setup_lamp() -> void:
	# A physical scene donor, not preloaded QA inventory.
	for point in [Vector2(385,326),Vector2(442,350),Vector2(375,430)]:
		lamp = view.spawn_entity({"id":LAMP_ID,"category":"prop","label":"Фонарный столб","material":"METAL"},point,0.0)
		if is_instance_valid(lamp): break
	if not is_instance_valid(lamp): return
	lamp.set_parameter("pickable",false)
	lamp.record.set_component("ABILITY_SET",{"instances":{"MEADOWS_LAMP_GLOW":{"ability_id":"GLOW","enabled":true,"protected":false}}})
	lamp.reparent(view.layer,true)
	mount_lamp(lamp)

func mount_lamp(body: Body) -> void:
	lamp = body
	lamp._marker.hide()
	lamp.self_modulate.a = 0.0
	var shadow: Sprite2D = view._soft_contact(lamp,Vector2(40,12))
	shadow.position = Vector2(0,0)
	var art := Sprite2D.new()
	art.texture = LAMP_ART
	art.scale = Vector2.ONE * (180.0 / LAMP_ART.get_height())
	# The foot of the crook is left of the texture center.
	art.position = Vector2(18,-90)
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	lamp.add_child(art)
	_lamp_art = art
	_lamp_base_size = 1.0
	lamp.set_meta(&"loose_art",art)
	_lamp_light = PointLight2D.new()
	_lamp_light.texture = view.utility_artifacts._halo()
	_lamp_light.color = Color("#ffeeab")
	_lamp_light.energy = .85
	_lamp_light.position = Vector2(32,-128)
	lamp.add_child(_lamp_light)
	_lamp_emission = Sprite2D.new()
	_lamp_emission.texture = _lamp_light.texture
	_lamp_emission.position = _lamp_light.position
	_lamp_emission.scale = Vector2(.27,.38)
	_lamp_emission.self_modulate = Color(1,.83,.31,.8)
	var blend := CanvasItemMaterial.new()
	blend.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_lamp_emission.material = blend
	lamp.add_child(_lamp_emission)

func current() -> Dictionary:
	var slot: Dictionary = view.actor.record.get_component("STAMP_SLOT").get("instances",{})
	if slot.is_empty(): return {}
	var token: String = slot.keys()[0]
	var row: Dictionary = slot[token].duplicate(true)
	row.id = token
	return row

func rows() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var stock: Dictionary = view.actor.record.get_component("ABILITY_BANK").get("instances",{})
	for token: String in stock:
		var row: Dictionary = stock[token].duplicate(true)
		row.id = token
		row.available = row.enabled and not row.protected and row.ability_id in ["FLY","GLOW"]
		result.append(row)
	return result

func load_template(token: String) -> bool:
	return current().is_empty() and bank.stamp_transfer(view.actor.entity_id,token,true)

func unload_template() -> bool:
	var row := current()
	return marks.is_empty() and not row.is_empty() and bank.stamp_transfer(view.actor.entity_id,row.id,false)

func target_at(screen: Vector2, scanner: bool) -> Body:
	if not screen.is_finite() or not view.hud.hit(screen).is_empty(): return null
	var row := current()
	if not scanner and row.is_empty(): return null
	var best: Body
	var distance := INF
	for id: String in view.entities.list_ids():
		var b := view.entities.get_entity(id) as Body
		if not is_instance_valid(b) or b == view.actor: continue
		var fauna: bool = b.record.category in ["fox","cat","turtle"] and b.get_parameter("alive")
		if not fauna and not (scanner and id == LAMP_ID): continue
		if not scanner and (marks.has(id) or not b.temporary_ability.is_empty() or b.has_active_ability(row.ability_id)): continue
		if not view._hack_body_reachable(b): continue
		var art: Sprite2D = view._visual_for_target(id)
		if not is_instance_valid(art) or not art.visible: continue
		var rect: Rect2 = art.get_global_transform_with_canvas() * art.get_rect() if id == LAMP_ID else view._hack_pick_rect(b)
		var gap := rect.get_center().distance_to(screen)
		if rect.has_point(screen) and gap < distance:
			best = b
			distance = gap
	return best

func apply(body: Body) -> bool:
	var row := current()
	if row.is_empty() or not view.tool_is_carried("stamp") or view.hud.active_tool() != "stamp" or not view._can_use_scene_controls(): return false
	if not is_instance_valid(body) or body.record.category not in ["fox","cat","turtle"] or not body.get_parameter("alive") or not view._hack_body_reachable(body): return false
	if marks.has(body.entity_id) or not body.temporary_ability.is_empty() or body.has_active_ability(row.ability_id): return false
	if row.ability_id not in ["FLY","GLOW"] or not row.enabled or row.protected: return false
	body.temporary_ability = row.ability_id
	var badge := Sprite2D.new()
	badge.texture = Properties.icon(row.ability_id)
	badge.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	badge.scale = Vector2.ZERO
	badge.z_index = 9
	body.add_child(badge)
	var bounce := badge.create_tween()
	bounce.tween_property(badge,"scale",Vector2.ONE*.27,.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	marks[body.entity_id] = {"body":weakref(body),"badge":weakref(badge),"remaining":DURATION,"token":row.id,"ability":row.ability_id}
	_tick_mark(body,badge,DURATION)
	return true

func _tick_mark(body: Body, badge: Sprite2D, remaining: float) -> void:
	badge.position = Vector2(body.foot_radius()*.68,-body.motion.elevation-body.body_height()-10)
	badge.self_modulate.a = clampf(remaining/3.0,.14,1.0)
	badge.visible = not body.stowed

func tick(dt: float) -> void:
	var row := current()
	for id: String in marks.keys():
		var mark: Dictionary = marks[id]
		var body := mark.body.get_ref() as Body
		var badge := mark.badge.get_ref() as Sprite2D
		mark.remaining = maxf(0.0,mark.remaining-dt)
		if not is_instance_valid(body) or not body.get_parameter("alive") or mark.remaining <= 0.0 or row.get("id","") != mark.token or body.temporary_ability != mark.ability:
			if is_instance_valid(body) and body.temporary_ability == mark.ability: body.temporary_ability = ""
			if is_instance_valid(badge): badge.queue_free()
			marks.erase(id)
		elif is_instance_valid(badge): _tick_mark(body,badge,mark.remaining)
	if is_instance_valid(lamp):
		var ratio := float(lamp.body_size)/_lamp_base_size
		var elevation := Vector2(0,lamp.motion.elevation)
		_lamp_art.position = Vector2(18,-90)*ratio-elevation
		_lamp_art.scale = Vector2.ONE*(180.0/LAMP_ART.get_height())*ratio
		_lamp_light.position = Vector2(32,-128)*ratio-elevation
		_lamp_light.texture_scale = ratio
		_lamp_emission.position = _lamp_light.position
		_lamp_emission.scale = Vector2(.27,.38)*ratio
		var lit := lamp.has_active_ability("GLOW")
		_lamp_light.enabled = lit
		_lamp_emission.visible = lit
	present_glow()


func present_glow() -> void:
	for id: String in view.entities.list_ids():
		var body := view.entities.get_entity(id) as Body
		if not is_instance_valid(body): continue
		var emits: bool = body.emits_local_light()
		if not emits and not body.has_meta(&"meadow_ability_rim") and not is_instance_valid(body._ability_glow): continue
		var art: Sprite2D = view._visual_for_target(id)
		var darkness: float = view.daylight.night_mix if is_instance_valid(view.daylight) else 0.0
		# The shared runtime still owns the ability and semantic light source;
		# on authored Meadows sprites, do not cast that generic RGB-additive
		# light onto the owner or the daylight ground. The lamp has its own lamp
		# presentation and is deliberately not outlined.
		if is_instance_valid(body._ability_glow) and (is_instance_valid(art) or id == LAMP_ID):
			if body._ability_glow.get_parent() == body._marker: body._ability_glow.reparent(body,false)
			body._ability_glow.range_item_cull_mask = 0
		var rim: GlowContour = body.get_meta(&"meadow_ability_rim") as GlowContour if body.has_meta(&"meadow_ability_rim") else null
		var bloom: GlowContour = body.get_meta(&"meadow_ability_bloom") as GlowContour if body.has_meta(&"meadow_ability_bloom") else null
		var active: bool = id != LAMP_ID and emits and not body.stowed \
			and is_instance_valid(art) and art.is_visible_in_tree()
		if is_instance_valid(art):
			art.light_mask = art.light_mask | NIGHT_BEARER_MASK if active and darkness > .03 else art.light_mask & ~NIGHT_BEARER_MASK
		if not active:
			if is_instance_valid(rim): rim.hide()
			if is_instance_valid(bloom): bloom.hide()
			continue
		if darkness > .03 and is_instance_valid(body._ability_glow):
			var source: PointLight2D = body._ability_glow
			source.range_item_cull_mask = NIGHT_BEARER_MASK
			source.energy = .24 * smoothstep(.03,.82,darkness)
			# The light hits only the marked creature art, not the ground.
			source.position = body.to_local(art.to_global(art.get_rect().get_center()))
			var extent: Vector2 = art.get_rect().size * art.scale.abs()
			source.texture_scale = maxf(.5, maxf(extent.x,extent.y)/source.texture.get_width()*1.7)
		if not is_instance_valid(bloom):
			bloom = GlowContour.new()
			bloom.name = "AbilityGlowBloom"
			art.add_child(bloom)
			art.move_child(bloom,0)
			body.set_meta(&"meadow_ability_bloom",bloom)
		bloom.present_bloom(art,view._shown_body_size(body),darkness)
		if not is_instance_valid(rim):
			rim = GlowContour.new()
			rim.name = "AbilityGlowContour"
			art.add_child(rim)
			body.set_meta(&"meadow_ability_rim",rim)
		rim.present_glow(art,view._shown_body_size(body))

func restore_marks(saved: Dictionary) -> bool:
	var row := current()
	for id in saved:
		var mark: Variant = saved[id]
		var body := view.entities.get_entity(id) as Body
		if not mark is Dictionary or row.is_empty() or mark.get("token")!=row.id or mark.get("ability")!=row.ability_id or not is_instance_valid(body) or not body.get_parameter("alive") or body.record.category not in ["fox","cat","turtle"]: return false
		var time: Variant=mark.get("remaining")
		if not (time is int or time is float) or not is_finite(float(time)) or time<=0 or time>DURATION or body.has_active_ability(row.ability_id): return false
		body.temporary_ability=row.ability_id
		var badge:=Sprite2D.new()
		badge.texture=Properties.icon(row.ability_id)
		badge.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
		badge.scale=Vector2.ONE*.27
		badge.z_index=9
		body.add_child(badge)
		marks[id]={"body":weakref(body),"badge":weakref(badge),"remaining":float(time),"token":row.id,"ability":row.ability_id}
		_tick_mark(body,badge,float(time))
	return true
