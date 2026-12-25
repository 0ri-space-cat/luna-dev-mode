extends RefCounted
## The template belongs to STAMP_SLOT; temporary grants never enter ABILITY_SET.
const Properties = preload("res://ui/meadows_slice/meadow_scanner_properties.gd")
const DURATION := 90.0
const SELF_HOLD := 3.2
const SELF_SLOP := 16.0
const SELF_FLIGHT_HEIGHT := 144.0
const SelfHolo = preload("res://scripts/meadows/meadow_self_stamp_holo.gd")
const LAMP_ID := "MEADOWS_LAMP_DONOR"
const NIGHT_BEARER_MASK := 2
const Runtime=preload("res://scripts/meadows/meadow_module_runtime.gd")
const WORLD_GLOW_MASK := 4
const MAX_LIGHT_POSES := 128
const WORLD_GLOW_MIN_DIAMETER := 79.2
const WORLD_GLOW_MAX_DIAMETER := 2400.0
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
var _world_light_texture: GradientTexture2D
var _light_poses := {}
var _self_hold := -1.0
var _self_origin := Vector2.INF
var _self_subject := ""
var _self_token := ""
var _flight_pressed := false
var _flight_subject := ""
var _hud_plate: StyleBoxFlat

func _init(owner: Node, service) -> void:
	view = owner
	bank = service
	_hud_plate=StyleBoxFlat.new()
	_hud_plate.bg_color=Color("#53376d")
	_hud_plate.border_color=Color("#b8e4ef")
	_hud_plate.set_border_width_all(1)
	_hud_plate.set_corner_radius_all(12)
	# All outdoor painted scenery can receive the same real Godot light.
	# Keep layer 1 for the ordinary lamp.
	for art: Sprite2D in view._daylight_backgrounds + view._fall_frames:
		art.light_mask |= WORLD_GLOW_MASK
	if is_instance_valid(view.tree_visual):
		view.tree_visual.light_mask |= WORLD_GLOW_MASK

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
	lamp.set_meta(&"meadow_ground_contact",shadow)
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
	_lamp_light.add_to_group(&"surface_illumination")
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
	var slot: Dictionary = view.ability_owner().record.get_component("STAMP_SLOT").get("instances",{})
	if slot.is_empty(): return {}
	var token: String = slot.keys()[0]
	var row: Dictionary = slot[token].duplicate(true)
	row.id = token
	return row

func rows() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var stock: Dictionary = view.ability_owner().record.get_component("ABILITY_BANK").get("instances",{})
	for token: String in stock:
		var row: Dictionary = stock[token].duplicate(true)
		row.id = token
		row.available = row.enabled and not row.protected and Runtime.supports(row.ability_id)
		result.append(row)
	return result

func load_template(token: String) -> bool:
	return current().is_empty() and bank.stamp_transfer(view.ENTITY_ID,token,true)

func unload_template() -> bool:
	var row := current()
	return marks.is_empty() and not row.is_empty() and bank.stamp_transfer(view.ENTITY_ID,row.id,false)

func target_at(screen: Vector2, scanner: bool) -> Body:
	if not screen.is_finite() or not view.hud.hit(screen).is_empty(): return null
	var row := current()
	if not scanner and row.is_empty(): return null
	var best: Body
	var distance := INF
	for id: String in view.entities.list_ids():
		var b := view.entities.get_entity(id) as Body
		if not is_instance_valid(b) or b.record.category in ["player","luna"]: continue
		var fauna: bool = Runtime.living(b)
		if not fauna and not (scanner and id == LAMP_ID): continue
		if not scanner and (not Runtime.compatible(b,row.ability_id,true) or marks.has(id) or not b.temporary_ability.is_empty() or b.uses_module(row.ability_id)): continue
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
	if not is_instance_valid(body) or body.record.category in ["player","luna"] or not Runtime.living(body) or not view._hack_body_reachable(body): return false
	return _apply_mark(body,row,false)

func _apply_mark(body: Body,row: Dictionary,self_mark: bool) -> bool:
	if marks.has(body.entity_id) or not body.temporary_ability.is_empty() or body.uses_module(row.ability_id): return false
	if not Runtime.compatible(body,row.ability_id,true) or not row.enabled or row.protected: return false
	if self_mark:
		for id in marks:
			var other: Body=marks[id].body.get_ref()
			if is_instance_valid(other) and other.record.category=="player":return false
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
	if self_mark:
		_attach_holo(body,marks[body.entity_id])
	_tick_mark(body,badge,DURATION)
	if self_mark:_present_holo(body,marks[body.entity_id],0.0)
	return true

func _attach_holo(body: Body,mark: Dictionary) -> void:
	var holo:=SelfHolo.new()
	body.add_child(holo)
	mark.holo=weakref(holo)
	var badge:=mark.badge.get_ref() as Sprite2D
	if is_instance_valid(badge):
		badge.z_index=13
		var unlit:=CanvasItemMaterial.new()
		unlit.light_mode=CanvasItemMaterial.LIGHT_MODE_UNSHADED
		badge.material=unlit
	_present_holo(body,mark,0.0)

func _present_holo(body: Body,mark: Dictionary,dt: float) -> void:
	if not mark.has("holo"):return
	var holo=mark.holo.get_ref()
	if not is_instance_valid(holo):return
	var art: Sprite2D=view._visual_for_target(body.entity_id)
	var bounds:=_visible_light_bounds(art) if is_instance_valid(art) and art.texture!=null else Rect2()
	holo.present(body,art,bounds,mark.remaining,dt)
	var badge:=mark.badge.get_ref() as Sprite2D
	if is_instance_valid(badge):
		badge.visible=holo.visible
		badge.position=holo.badge_offset

func _can_self_hold(point: Vector2) -> bool:
	if not point.is_finite() or not view._can_use_scene_controls() or not view.observer.luna_eyes_open or view._underside_figure_active or not view._drag_id.is_empty() or view._selected_pocket():
		return false
	if view.hud.active_tool()!="stamp" or not view.tool_is_carried("stamp") or view.hud.hit(point)!="" or not view.get_viewport_rect().has_point(point):
		return false
	var body: Body=view.actor
	if not is_instance_valid(body) or body.record.category!="player" or not body.get_parameter("alive") or body.stowed or body.is_attached() or body.has_passenger():return false
	var row:=current()
	if row.is_empty() or not row.enabled or row.protected or not Runtime.supports(row.ability_id) or not body.temporary_ability.is_empty() or body.uses_module(row.ability_id):return false
	for id in marks:
		var other: Body=marks[id].body.get_ref()
		if is_instance_valid(other) and other.record.category=="player":return false
	return view._hack_pick_rect(body).has_point(point)

func start_self_hold(point: Vector2) -> bool:
	cancel_self_hold()
	if not _can_self_hold(point):return false
	_self_hold=0.0
	_self_origin=point
	_self_subject=view.actor.entity_id
	_self_token=current().id
	return true

func cancel_self_hold() -> void:
	_self_hold=-1.0
	_self_origin=Vector2.INF
	_self_subject=""
	_self_token=""

func step_self_hold(dt: float) -> bool:
	if _self_hold<0.0:return false
	if not _can_self_hold(view._aim_pointer) or view._aim_pointer.distance_to(_self_origin)>SELF_SLOP or view.actor.entity_id!=_self_subject or current().get("id","")!=_self_token:
		cancel_self_hold()
		return false
	_self_hold+=maxf(0.0,dt)
	if _self_hold>=SELF_HOLD:
		cancel_self_hold()
		_apply_mark(view.actor,current(),true)
	return true

func flight_key(event: InputEventKey) -> bool:
	if view._event_key(event)!=KEY_SPACE:return false
	if not event.pressed:
		var was_pressed:=_flight_pressed
		cancel_flight_input()
		return was_pressed
	if event.echo:return _flight_pressed
	if not _hero_flying(view.actor) or not view._can_use_scene_controls(true) or view.actor.is_attached():return false
	_flight_pressed=true
	_flight_subject=view.actor.entity_id
	return true

func _hero_flying(body: Body) -> bool:
	return is_instance_valid(body) and body.record.category=="player" and marks.has(body.entity_id) and body.temporary_ability=="FLY"

func cancel_flight_input() -> void:
	if not _flight_subject.is_empty():
		var body:=view.entities.get_entity(_flight_subject) as Body
		if is_instance_valid(body):body.thrust_requested=false
	_flight_pressed=false
	_flight_subject=""

func _tick_flight() -> void:
	if not _flight_pressed:return
	var body:=view.entities.get_entity(_flight_subject) as Body
	if not _hero_flying(body) or body!=view.actor or body.stowed or not body.get_parameter("alive") or not view._can_use_scene_controls(true) or body.is_attached():
		cancel_flight_input()
		return
	# Existing elevation physics applies true thrust. Brake by anticipating
	# upward momentum rather than snapping to an artificial altitude cap.
	var above: float=body.motion.elevation-body.motion._safe_elevation
	var predicted: float=above+pow(maxf(body.motion.vertical_speed,0.0),2.0)/(2.0*body.GRAVITY)
	body.thrust_requested=predicted<SELF_FLIGHT_HEIGHT

func _remove_mark(id: String,mark: Dictionary) -> void:
	var body:=mark.body.get_ref() as Body
	if is_instance_valid(body) and body.temporary_ability==mark.ability:
		body.temporary_ability=""
		body._sync_ability_glow()
		if mark.ability=="FLY" and body.record.category=="player":
			if _flight_subject==id:cancel_flight_input()
			body.thrust_requested=false
			# Flight expiry never teleports, and no invulnerable/permanent flight
			# is awarded. Existing glide physics supplies a brief safe descent.
			if body.get_parameter("alive") and not body.motion.grounded and not body.is_attached() and not body.can_fly():
				body.motion.vertical_speed=minf(body.motion.vertical_speed,0.0)
				body.start_glide(4.0)
	var badge:=mark.badge.get_ref() as Sprite2D
	if is_instance_valid(badge):badge.queue_free()
	if mark.has("holo"):
		var holo=mark.holo.get_ref()
		if is_instance_valid(holo):holo.queue_free()
	marks.erase(id)

func draw_self_status(hud: Control) -> void:
	var body: Body=view.actor
	if not is_instance_valid(body) or body.record.category!="player" or not marks.has(body.entity_id):return
	var mark: Dictionary=marks[body.entity_id]
	var remaining:=ceili(mark.remaining)
	var caption:="%d:%02d" % [remaining/60,remaining%60]
	var rect:=Rect2(126,107,86,32)
	hud.draw_style_box(_hud_plate,rect)
	hud.draw_texture_rect(Properties.icon(mark.ability),Rect2(130,110,26,26),false,Color("#d9faff"))
	var ink:=Color("#fff5e0") if remaining>5 else Color("#ffcf9f")
	hud.draw_string(ThemeDB.fallback_font,Vector2(161,129),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,16,ink)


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
		if not is_instance_valid(body) or not body.get_parameter("alive") or mark.remaining <= 0.0 or row.get("id","") != mark.token or not row.get("enabled",false) or row.get("protected",true) or row.get("ability_id","") != mark.ability or body.temporary_ability != mark.ability:
			_remove_mark(id,mark)
		elif is_instance_valid(badge):
			_tick_mark(body,badge,mark.remaining)
			_present_holo(body,mark,dt)
	_tick_flight()
	if is_instance_valid(view.hud):view.hud.queue_redraw()
	if is_instance_valid(lamp):
		var ratio := float(lamp.body_size)/_lamp_base_size
		var elevation := Vector2(0,lamp.motion.elevation)
		_lamp_art.position = Vector2(18,-90)*ratio-elevation
		_lamp_art.scale = Vector2.ONE*(180.0/LAMP_ART.get_height())*ratio
		_lamp_light.position = Vector2(32,-128)*ratio-elevation
		_lamp_light.texture_scale = ratio
		_lamp_emission.position = _lamp_light.position
		_lamp_emission.scale = Vector2(.27,.38)*ratio
		var lit := not lamp.stowed and lamp.has_active_ability("GLOW")
		# During the overlapping days the street light follows the calendar.
		# Its property/power token is never removed or re-granted by time.
		if view.world_clock.superposition_active():
			lit=lit and view.world_clock.phase() in [view.world_clock.Phase.NIGHT,view.world_clock.Phase.EVENING]
		_lamp_light.enabled = lit
		_lamp_emission.visible = lit
	present_glow()


# Frame-specific alpha bounds keep the emitter in the creature's real painted
# body, not at its collision foot, transparent padding or ground contact.
func _visible_light_bounds(art: Sprite2D) -> Rect2:
	var tex := art.texture
	var region := Rect2(Vector2.ZERO,tex.get_size())
	if art.region_enabled:
		region=art.region_rect
	elif art.hframes>1 or art.vframes>1:
		var frame_size:=region.size/Vector2(art.hframes,art.vframes)
		region=Rect2(Vector2(art.frame_coords)*frame_size,frame_size)
	var key:=str(tex.get_instance_id())+":"+str(region)
	if not _light_poses.has(key):
		var uv:=Rect2(Vector2.ZERO,Vector2.ONE)
		var image:=tex.get_image()
		if image!=null and not image.is_empty():
			if image.is_compressed(): image.decompress()
			var r:=Rect2i(region).intersection(Rect2i(Vector2i.ZERO,image.get_size()))
			if r.has_area():
				var crop:=image.get_region(r)
				var used:=crop.get_used_rect()
				if used.has_area(): uv=Rect2(Vector2(used.position)/Vector2(r.size),Vector2(used.size)/Vector2(r.size))
		if _light_poses.size()>=MAX_LIGHT_POSES: _light_poses.erase(_light_poses.keys()[0])
		_light_poses[key]=uv
	var uv: Rect2=_light_poses[key]
	if art.flip_h: uv.position.x=1.0-uv.end.x
	if art.flip_v: uv.position.y=1.0-uv.end.y
	var bounds:=art.get_rect()
	return Rect2(bounds.position+uv.position*bounds.size,uv.size*bounds.size)


func present_glow() -> void:
	var darkness: float = view.daylight.night_mix if is_instance_valid(view.daylight) else 0.0
	var night := smoothstep(.03,.82,darkness)
	for id: String in view.entities.list_ids():
		var body := view.entities.get_entity(id) as Body
		if not is_instance_valid(body): continue
		var art: Sprite2D = view._visual_for_target(id)
		var emits: bool = body.emits_local_light()
		var active: bool = id != LAMP_ID and emits and not body.stowed \
			and is_instance_valid(art) and art.texture!=null and art.is_visible_in_tree()
		# Separate masks allow the scene light to fall on the terrain and
		# other bodies, never on its own pigments. Self-light is bounded.
		if is_instance_valid(art):
			art.light_mask = (art.light_mask | NIGHT_BEARER_MASK) & ~WORLD_GLOW_MASK if active \
				else (art.light_mask | WORLD_GLOW_MASK) & ~NIGHT_BEARER_MASK
		if is_instance_valid(body._ability_glow) and (is_instance_valid(art) or id == LAMP_ID):
			if body._ability_glow.get_parent() == body._marker: body._ability_glow.reparent(body,false)
			body._ability_glow.range_item_cull_mask = 0
		var rim: GlowContour = body.get_meta(&"meadow_ability_rim") as GlowContour if body.has_meta(&"meadow_ability_rim") else null
		var light: PointLight2D = body.get_meta(&"meadow_world_glow") as PointLight2D if body.has_meta(&"meadow_world_glow") else null
		if not active:
			if is_instance_valid(rim): rim.hide()
			if is_instance_valid(light): light.enabled=false
			continue
		var bounds:=_visible_light_bounds(art)
		# The head/ears raise the painted bounds well above the visual torso.
		# Place the source near the center of the mass, not high on the back.
		var center:=bounds.position+bounds.size*Vector2(.5,.58)
		var anchor:=body.to_local(art.to_global(center))
		var extent: Vector2=bounds.size*art.scale.abs()
		var diameter:=maxf(extent.x,extent.y)
		if is_instance_valid(body._ability_glow) and night>.001:
			var source: PointLight2D = body._ability_glow
			source.range_item_cull_mask = NIGHT_BEARER_MASK
			# Broader, gently lifted self-light reaches the paws and tail, rather
			# than only brightening the center. Counter the blue night ambient
			# with a restrained warm tint; the world-light and rim are unchanged.
			source.energy = .49 * night
			source.color = Color(1.0,.96,.58)
			source.position = anchor
			source.texture_scale = maxf(.5,diameter/source.texture.get_width()*2.8)
		if not is_instance_valid(light):
			if _world_light_texture==null: _world_light_texture=view.utility_artifacts._halo()
			light=PointLight2D.new()
			light.name="CreatureWorldLight"
			light.texture=_world_light_texture
			light.color=Color("#ffeeab")
			light.range_item_cull_mask=WORLD_GLOW_MASK
			body.add_child(light)
			light.add_to_group(&"surface_illumination")
			body.set_meta(&"meadow_world_glow",light)
		light.enabled=true
		light.position=anchor
		# Same soft radial falloff as the approved lamp; scale and emission
		# power follow the real body. No opaque disk, no screen-space bloom.
		# Keep enough lit scenery outside the silhouette even at giant size.
		# The old 3.8 texture-scale cap flattened the range at 669 world px.
		# Grow with the actual spring-animated art, not the unbounded editor value.
		var giant_mix := smoothstep(2.0,5.0,view._shown_body_size(body))
		var light_diameter := clampf(diameter*lerpf(2.55,2.7,giant_mix),WORLD_GLOW_MIN_DIAMETER,WORLD_GLOW_MAX_DIAMETER)
		light.texture_scale=light_diameter/float(light.texture.get_width())
		light.energy=lerpf(.035,1.05,night)
		if not is_instance_valid(rim):
			rim = GlowContour.new()
			rim.name = "AbilityGlowContour"
			art.add_child(rim)
			body.set_meta(&"meadow_ability_rim",rim)
		rim.present_glow(art,view._shown_body_size(body),night)

func restore_marks(saved: Dictionary) -> bool:
	var row := current()
	var hero_count:=0
	# Validate everything before changing the new scene's transient effects.
	for id in saved:
		var mark: Variant = saved[id]
		var body := view.entities.get_entity(id) as Body
		if not mark is Dictionary or row.is_empty() or mark.get("token")!=row.id or mark.get("ability")!=row.ability_id or not is_instance_valid(body) or not body.get_parameter("alive") or not Runtime.compatible(body,row.ability_id,true) or not row.enabled or row.protected: return false
		var time: Variant=mark.get("remaining")
		if not (time is int or time is float) or not is_finite(float(time)) or time<=0 or time>DURATION or body.uses_module(row.ability_id): return false
		if body.record.category=="player":
			hero_count+=1
			if hero_count>1:return false
	cancel_self_hold()
	cancel_flight_input()
	for id in marks.keys(): _remove_mark(id,marks[id])
	for id in saved:
		var body:=view.entities.get_entity(id) as Body
		var time: float=float(saved[id].remaining)
		body.temporary_ability=row.ability_id
		var badge:=Sprite2D.new()
		badge.texture=Properties.icon(row.ability_id)
		badge.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
		badge.scale=Vector2.ONE*.27
		badge.z_index=9
		body.add_child(badge)
		marks[id]={"body":weakref(body),"badge":weakref(badge),"remaining":float(time),"token":row.id,"ability":row.ability_id}
		_tick_mark(body,badge,float(time))
		if body.record.category=="player": _attach_holo(body,marks[id])
	return true
