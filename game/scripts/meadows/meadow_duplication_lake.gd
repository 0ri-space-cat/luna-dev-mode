extends Node
## F6 only: a physical cave, one stable identity per copy, and two independent
## physical wand settings. Inventory and unique module tokens are never cloned.
const Geometry = preload("res://scripts/meadows/meadow_lake_geometry.gd")
const Pair = preload("res://scripts/skeleton/wand_pair_2d.gd")
const Field = preload("res://scripts/runtime2d/projection_field_2d.gd")
const Body = preload("res://scripts/skeleton/entity_body_2d.gd")
const HeroArt = preload("res://scripts/meadows/luna_stroll_visual.gd")
const Flora = preload("res://scripts/meadows/meadow_fox_visual.gd")
const Access = preload("res://scripts/runtime2d/access_state_2d.gd")
const LUNA_COPY := "LUNA_LAKE_COPY"
const COPY_PREFIX := "LAKE_COPY_"
const MAX_COPY := 12
const HOLD := 3.2
var view: Node
var modes := {Pair.ORIGINAL: Access.PLAYFUL}
var other_art := Sprite2D.new()
var plate := Sprite2D.new()
var hero_art := {}
var touching := {}
var copy_serial := 0
var dual := false
var other_hold := -1.0
var hold_id := ""
var hold_point := Vector2.INF
var _outside_camera := {}
var _presenting_cave := false

func setup(owner: Node) -> void:
	view=owner
	plate.texture=load("res://assets/meadows_slice/world/duplication_lake.webp")
	plate.centered=false
	plate.position=Geometry.ART.position
	plate.scale=Geometry.ART.size/plate.texture.get_size()
	plate.z_index=-20
	var lake_material := ShaderMaterial.new()
	lake_material.shader=preload("res://assets/meadows_slice/world/duplication_lake.gdshader")
	plate.material=lake_material
	view.add_child(plate)
	view.layer.add_child(other_art)
	other_art.hide()
	hero_art[view.actor.entity_id]=view.moon

func inside() -> bool:
	return is_instance_valid(view.actor) and Geometry.ART.has_point(view.actor.position)

func remember_mode() -> void:
	if is_instance_valid(view.wand_pair): modes[view.wand_pair.retained]=view.access.wand_mode

func update_camera() -> void:
	var entering:=not _presenting_cave
	if entering:
		_outside_camera={"left":view.cam.limit_left,"right":view.cam.limit_right,"top":view.cam.limit_top,"bottom":view.cam.limit_bottom,"zoom":view.cam.zoom}
		_presenting_cave=true
	view.cam.limit_left=int(Geometry.ART.position.x)
	view.cam.limit_right=int(Geometry.ART.end.x)
	view.cam.limit_top=int(Geometry.ART.position.y)
	view.cam.limit_bottom=int(Geometry.ART.end.y)
	var fit: Vector2 = view.get_viewport_rect().size/Geometry.ART.size
	# Bring Luna closer through the viewport only; the physical body and
	# generated illustration stay at their native world scale. Follow the
	# selected observer and clamp to the real painted reserve.
	view.cam.zoom=Vector2.ONE*maxf(fit.x,fit.y)*1.14
	var half: Vector2=view.get_viewport_rect().size/view.cam.zoom*.5
	var anchor: Vector2=view.actor.position.lerp(Geometry.ART.get_center(),.22)-Vector2(0,170)
	view.cam.position=anchor.clamp(Geometry.ART.position+half,Geometry.ART.end-half)
	if entering:view.cam.reset_smoothing()

func _leave_camera() -> void:
	if not _presenting_cave:return
	_presenting_cave=false
	view.cam.limit_left=_outside_camera.left
	view.cam.limit_right=_outside_camera.right
	view.cam.limit_top=_outside_camera.top
	view.cam.limit_bottom=_outside_camera.bottom
	view.cam.zoom=_outside_camera.zoom
	view._update_camera()
	view.cam.reset_smoothing()

func _valid_travel() -> bool:
	return view._can_use_scene_controls() and not view.get_tree().paused and not view.actor.stowed and not view.actor.is_attached() and not view.actor.has_passenger() and not view.hud.bag_open and view._drag_id.is_empty() and not view.utility_artifacts.portals.takes_input() and not view.utility_artifacts.capsule.busy()

func interact(together: bool=false) -> bool:
	if not _valid_travel():return false
	var p: Vector2=view.actor.position
	if inside() and p.distance_to(Geometry.CAVE_GATE)<=85.0:
		return travel(false)
	if not inside() and p.distance_to(Geometry.MEADOW_GATE)<=85.0:
		return travel(true)
	if exchange_nearby():return true
	var other: Body = view.entities.get_entity(LUNA_COPY if view.actor.entity_id != LUNA_COPY else view.ENTITY_ID)
	if is_instance_valid(other) and not other.stowed and other.location_id==view.actor.location_id and other.position.distance_to(p)<105.0:
		return select_body(other.entity_id,together)
	return false

func travel(to_cave: bool) -> bool:
	if not _valid_travel() or inside()==to_cave:return false
	var destination := Geometry.ENTRY if to_cave else Geometry.MEADOW_RETURN
	if not _place_safe(view.actor,destination):return false
	view.fire.cancel_windup()
	view._clear_target_preview()
	view._cancel_pointer_gesture()
	view.utility_artifacts.rewind_motion.discard_interval()
	view.utility_artifacts.portals.reset_traveler_trace()
	view.utility_artifacts.camera_locked=false
	var old: Vector2=view.actor.position
	var old_location: String=view.actor.location_id
	_move_body(view.actor,destination)
	# Carried inventory is one shared set; no per-body replica. A dual-controlled
	# companion travels only if it was beside the selected body at the gate.
	var companion: Body = view.entities.get_entity(LUNA_COPY if view.actor.entity_id!=LUNA_COPY else view.ENTITY_ID)
	if dual and is_instance_valid(companion) and companion.location_id==old_location:
		if companion.position.distance_to(old)<100.0:
			var next := _free_shore(companion,destination+Vector2(70,0),false)
			if next.is_finite():_move_body(companion,next)
		else:
			companion.set_parameter("control_source","NONE")
			dual=false
	view._prev=destination
	view._tool_last_player_position=destination
	if to_cave:
		update_camera()
	else:
		_leave_camera()
	return true

func _move_body(body: Body,point: Vector2) -> void:
	body.position=point
	body.location_id=view._entity_location(point)
	body.motion.reset_on_surface(point,0.0)
	body.emergency_anchor=Vector3(point.x,point.y,0)
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body.direction=Vector2.ZERO
	body._sync_projection()

func _place_safe(source: Body,point: Vector2) -> bool:
	if not point.is_finite() or not view.Ground.contains(point) or not source.motion._has_support(point,0.0,view._decks,true) or not source._is_dry(point,0.0) or not source.fits_walls_at(point,0.0,source.foot_radius()):return false
	for id in view.entities.list_ids():
		var b: Body=view.entities.get_entity(id)
		if b!=source and not b.stowed and b.position.distance_to(point)<b.foot_radius()+source.foot_radius()+4.0:return false
	return true

func _free_shore(source: Body, near: Vector2, use_shore:=true) -> Vector2:
	var start := Geometry.shore(near) if use_shore else near
	var distance := maxf(68.0,source.foot_radius()*2.0+12.0)
	for offset in [Vector2.ZERO,Vector2(distance,0),Vector2(-distance,0),Vector2(0,distance),Vector2(distance,distance),Vector2(-distance,distance),Vector2(0,distance*2.0)]:
		var point: Vector2=start+offset
		if source.position.distance_to(point)>source.foot_radius()*2.0+4.0 and _place_safe(source,point):return point
	return Vector2.INF

func _eligible_body(body: Body) -> bool:
	if not is_instance_valid(body) or body.entity_id in ["MAP",view.utility_artifacts.reality_stamp.LAMP_ID] or body.is_attached() or body.has_passenger() or body.is_queued_for_deletion():return false
	if body.record.category in ["player","fox","turtle"]:return body.get_parameter("alive")
	return body.record.category in ["food","drink","prop"] and view._inventory_bodies.has(body.entity_id) and body.get_parameter("pickable")

func copy_body(source: Body,contact: Vector2,from_dip:=false) -> Body:
	if not from_dip and (not is_instance_valid(source) or source.position.distance_to(contact)>0.1 or source._is_dry(contact,source.motion.elevation)):return null
	if not Geometry.wet(contact) or not _eligible_body(source) or view.entities.count_live()>=view._entity_limit():return null
	var kind: String=source.record.category
	var id := LUNA_COPY if kind=="player" else COPY_PREFIX+str(copy_serial+1)
	if view.entities.get_entity(id)!=null or (kind!="player" and copy_serial>=MAX_COPY):return null
	var point := _free_shore(source,contact)
	if not point.is_finite():return null
	var copy: Body=view.spawn_entity({"id":id,"category":kind,"label":source.record.display_name,"material":source.get_parameter("material")},point,0.0)
	if not is_instance_valid(copy):return null
	if not copy.set_parameter("size",source.get_parameter("size")):
		view.entities.unregister_entity(id)
		copy.free()
		return null
	for key in ["mass","gravity_scale","bounciness","speed","color","pickable","rideable","max_health","health","see_invisible","ai_enabled","behavior_mode","luna_relation","edible","portions"]:
		if copy.can_edit_parameter(key) and source.can_edit_parameter(key):copy.set_parameter(key,source.get_parameter(key))
	# Never copy an existing identity's unique tokens, companion ownership,
	# scripts, mirror-control edges, inventory contents, or timers.
	copy.reparent(view.layer,true)
	if kind=="player":
		copy.set_parameter("control_source","NONE")
		copy.set_parameter("ai_enabled",false)
		mount_hero(copy)
	elif kind in ["fox","turtle"]:
		copy._marker.hide()
		copy.self_modulate.a=0.0
		var shadow: Sprite2D=view._soft_contact(copy,Vector2(50,14))
		shadow.position=Vector2(0,1.0)
		copy.set_meta(&"meadow_ground_contact",shadow)
		var visual: Sprite2D=view._add_fauna_visual(copy,kind)
		var old: Sprite2D=view._visual_for_target(source.entity_id)
		if old is Flora and visual is Flora:
			visual.coat_palettes=old.coat_palettes.duplicate(true)
			visual.coat_cooling=old.coat_cooling.duplicate()
			var palette=old.coat_palette
			if palette==&"blend":
				var material:=old.material as ShaderMaterial
				var swatches: Array[Color]=[]
				for i in (9 if old.coat_mask_has_trim else 6):swatches.append(material.get_shader_parameter(Flora.COAT_SLOTS[i]))
				visual.coat_palettes[palette]=swatches
				visual.coat_cooling[palette]=material.get_shader_parameter(&"cream_cooling")
			visual.set_coat_palette(palette)
		copy.set_parameter("behavior_mode","IDLE")
		view.fire.track_body(copy,visual)
	else:
		if kind in ["food","drink"]:copy.food_effects.assign(source.food_effects)
		var art := Sprite2D.new()
		var old: Sprite2D=view._visual_for_target(source.entity_id)
		art.texture=old.texture
		art.position=old.position
		art.scale=old.scale
		copy.add_child(art)
		copy._marker.hide()
		view._register_loose_item_art(copy,art)
		for key in ["mass","bounciness"]: copy.set_parameter(key,source.get_parameter(key))
		view._inventory_bodies[id]=copy
		if kind in ["food","drink"]:view._consumables[id]=copy.record
		view.hud.instance_item_art[id]=view.hud.instance_item_art.get(source.entity_id,view.Hud.ITEM_ART.get(source.entity_id,"donut" if kind=="food" else "potion"))
	if kind in ["player","fox","turtle"]: copy.record.set_parameter("health",source.get_parameter("health"))
	if kind!="player":copy_serial+=1
	return copy

func mount_hero(body: Body) -> void:
	var visual:=HeroArt.new()
	body._marker.hide()
	body.self_modulate.a=0.0
	body.add_child(visual)
	hero_art[body.entity_id]=visual
	visual.body_visual_size=float(body.get_parameter("size"))
	visual._sprite.modulate=body.get_parameter("color")

func visual_for(id: String) -> Sprite2D:
	if is_wand_id(id):return other_art if is_instance_valid(view.wand_pair) and id!=view.wand_pair.retained and other_art.visible else null
	if hero_art.has(id) and is_instance_valid(hero_art[id]):
		var visual: HeroArt=hero_art[id]
		return visual._sprite
	return null

func select_body(id: String,together:=false,restoring:=false) -> bool:
	var target: Body=view.entities.get_entity(id)
	if not is_instance_valid(target) or not hero_art.has(id) or not is_instance_valid(hero_art[id]) or target.stowed or not target.get_parameter("alive") or target.is_attached() or target.has_passenger():return false
	var previous: Body=view.actor
	if together and (previous.location_id!=target.location_id or previous.position.distance_to(target.position)>180.0):return false
	if not restoring and target!=previous and view.projection.carried:
		# The old hand leaves its actual wand on dry support; ownership does
		# not teleport when the observer changes bodies.
		if not previous.motion.grounded or not previous._is_dry(previous.position,previous.motion.elevation):return false
		if not view.projection.drop_at(previous.position,previous.location_id):return false
		view.wand_pair.held=""
		view._wand_drop_motion.reset_on_surface(previous.position,previous.motion.elevation)
		view._ground_wand.position=previous.position-Vector2(0,previous.motion.elevation+5.0)
		view._ground_wand.show()
		view.fire.cancel_windup()
	if not target.set_parameter("ai_enabled",false) or not target.set_parameter("control_source","PLAYER"):return false
	if target!=previous and not together:
		previous.set_parameter("control_source","NONE")
		previous.direction=Vector2.ZERO
	dual=together and previous!=target
	if not dual:
		for hero_id in hero_art:
			if hero_id==id:continue
			var b: Body=view.entities.get_entity(hero_id)
			if is_instance_valid(b):b.set_parameter("control_source","NONE")
	# Switch the actual observer/caster, never move either body.
	view.actor=target
	view.moon=hero_art[id]
	view._luna_tint=target.get_parameter("color")
	view._prev=target.position
	view._tool_last_player_position=target.position
	view.utility_artifacts.portals.reset_traveler_trace()
	view.utility_artifacts.rewind_motion.discard_interval()
	view.set_luna_eyes(view.observer.luna_eyes_open)
	if inside():update_camera()
	else:_leave_camera()
	return true

func recover_original() -> void:
	if is_instance_valid(view.actor) and (view.actor.entity_id!=view.ENTITY_ID or dual):select_body(view.ENTITY_ID,false)

func dip_item(body: Body,contact: Vector2) -> bool:
	if not inside() or not Geometry.wet(contact) or view.actor.position.distance_to(contact)>view.WandPolicy.REACH_PX or not _eligible_body(body) or body.record.category not in ["food","drink","prop"]:return false
	var shore := _free_shore(body,contact)
	if not shore.is_finite():return false
	# Commit physical contact before the ordinary item returns to the bank.
	# If there is no safe copy location, the original is still safely returned.
	body.set_stowed(false)
	_move_body(body,shore)
	copy_body(body,contact,true)
	return true

func is_wand_id(id: String) -> bool:
	return id in [Pair.ORIGINAL,Pair.DUPLICATE]

func dip_wand(contact: Vector2) -> bool:
	if not inside() or not Geometry.wet(contact) or view.actor.position.distance_to(contact)>view.WandPolicy.REACH_PX or not view.projection.carried:return false
	if view.wand_pair.duplicate!=null:return false
	var point := _free_shore(view.actor,contact)
	if not point.is_finite():return false
	remember_mode()
	view.wand_pair.held=view.wand_pair.retained
	if not view.wand_pair.duplicate_in_water(point,Geometry.ID):return false
	modes[Pair.DUPLICATE]=modes[Pair.ORIGINAL]
	view.magic.sync_pair(view.wand_pair.retained,true)
	_refresh_wands()
	return true

func _refresh_wands() -> void:
	var other: Field=view.wand_pair.other()
	if other==null or other.carried:
		other_art.hide()
		return
	other_art.texture=view.hud.wand_sampling_art()
	other_art.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	other_art.scale=Vector2.ONE*(46.0/maxf(other_art.texture.get_width(),other_art.texture.get_height()))
	other_art.position=other.ground_position-Vector2(0,5)
	other_art.rotation=-.50
	other_art.show()

func exchange_nearby() -> bool:
	if not view.projection.carried and view.projection.ground_location_id==view.actor.location_id and view.projection.ground_position.distance_to(view.actor.position)<=Pair.REACH and view._wand_drop_motion.grounded:
		if view.projection.pick_up_from(view.actor.position,Pair.REACH,view.actor.location_id):
			view.wand_pair.held=view.wand_pair.retained
			view._ground_wand.hide()
			view.hud.activate_tool("wand")
			return true
	if view.wand_pair.duplicate==null:return false
	var other: Field=view.wand_pair.other()
	if other==null or other.carried or other.ground_location_id!=view.actor.location_id or other.ground_position.distance_to(view.actor.position)>Pair.REACH:return false
	if not view.actor.motion.grounded or not view.actor._is_dry(view.actor.position,view.actor.motion.elevation):return false
	remember_mode()
	view.wand_pair.held=view.wand_pair.retained if view.projection.carried else ""
	if not view.wand_pair.exchange(view.actor.position,view.actor.location_id):return false
	view.projection=view.wand_pair.active()
	view.access.set_wand_mode(modes[view.wand_pair.retained])
	view.magic.sync_pair(view.wand_pair.retained,true)
	view._ground_wand.hide()
	view.hud.activate_tool("wand")
	view.fire.cancel_windup()
	_refresh_wands()
	if is_instance_valid(view.meta_host):view.meta_host.refresh_cursor_limit()
	return true

func other_at(screen: Vector2) -> String:
	if not view.projection.carried or view.hud.active_tool()!="wand" or view.access.wand_mode==Access.ORDINARY or not other_art.visible or not screen.is_finite() or not view.hud.hit(screen).is_empty():return ""
	var other: Field=view.wand_pair.other()
	if other==null or other.carried or other.ground_location_id!=view.actor.location_id or other.ground_position.distance_to(view.actor.position)>view.MEADOW_HACK_CLICK_REACH:return ""
	if not view.actor._clear_step(other.ground_position,0.0):return ""
	return (Pair.DUPLICATE if view.wand_pair.retained==Pair.ORIGINAL else Pair.ORIGINAL) if other_art.get_rect().grow(12).has_point(other_art.get_global_transform_with_canvas().affine_inverse()*screen) else ""

func open_other(screen: Vector2) -> bool:
	var id:=other_at(screen)
	if id.is_empty() or view.access.wand_mode!=Access.DEVELOPER or not view._can_use_scene_controls():return false
	if not view.pause_world.begin(view.Pause.EDITOR,view.layer,view.actor):return false
	view.fire.cancel_windup()
	view._target=id
	view._ordinary_target=false
	var level: Dictionary=view.parameters.get_spec("wand","access_level")
	level.id="ACCESS_LEVEL"
	level.value=modes[id]
	var spells: Array[Dictionary]=[]
	for i in range(4):
		spells.append({"id":"SPELL_POWER_"+str(i),"label":view.Magic.SPELLS[i].id,"kind":"int","value":view.magic.loadouts[id].powers[i],"min":1,"max":view.Magic.POWER_LIMITS[i],"step":1})
	view.set_hack_backdrop(true)
	view._open_window(id,{"title":"Палочка","portrait":other_art.texture,"tabs":{"Общее":[level,{"id":"ACCESS_LEVEL_CODE","kind":"hidden_code","code_for":"ACCESS_LEVEL","value":"ACCESS_LEVEL = "+modes[id]}],"Поведение":spells}},screen)
	return true

func commit_other(id: String,values: Dictionary) -> bool:
	if view._target!=id or view.pause_world.mode!=view.Pause.EDITOR or view.access.wand_mode!=Access.DEVELOPER or id==view.wand_pair.retained or not view.projection.carried or not modes.has(id) or values.is_empty():return false
	var other: Field=view.wand_pair.other()
	if other==null or other.carried or other.ground_location_id!=view.actor.location_id or other.ground_position.distance_to(view.actor.position)>view.MEADOW_HACK_CLICK_REACH:return false
	var new_mode: String=modes[id]
	var powers := {}
	for field in values:
		if field=="ACCESS_LEVEL" or field=="ACCESS_LEVEL_CODE":
			if values.has("ACCESS_LEVEL") and values.has("ACCESS_LEVEL_CODE"):return false
			var parsed: Dictionary=view.parameters.hidden_assignment("wand","access_level",values[field]) if field=="ACCESS_LEVEL_CODE" else view.parameters.normalize("wand","access_level",values[field])
			if not parsed.get("ok",false):return false
			new_mode=parsed.value
		elif field.begins_with("SPELL_POWER_") and field.trim_prefix("SPELL_POWER_").is_valid_int():
			var index:=int(field.trim_prefix("SPELL_POWER_"))
			var value: Variant=values[field]
			if index<0 or index>=4 or not value is int or value<1 or value>view.Magic.POWER_LIMITS[index]:return false
			powers[index]=value
		else:return false
	modes[id]=new_mode
	for i in powers: view.magic.set_power(id,i,powers[i])
	view.close_target()
	return true

func start_other_hold(screen: Vector2) -> bool:
	var id:=other_at(screen)
	if id.is_empty() or not view._can_use_scene_controls() or not view.observer.luna_eyes_open:return false
	if view.access.wand_mode==Access.DEVELOPER:return open_other(screen)
	if view.access.wand_mode!=Access.PLAYFUL:return false
	other_hold=0.0
	hold_id=id
	hold_point=screen
	return true

func cancel_other_hold() -> void:
	other_hold=-1.0
	hold_id=""

func step_other_hold(dt: float) -> bool:
	if other_hold<0.0:return false
	if not view._can_use_scene_controls() or not view.observer.luna_eyes_open or not view._aim_pointer.is_finite() or view._aim_pointer.distance_to(hold_point)>16.0 or other_at(view._aim_pointer)!=hold_id:
		cancel_other_hold()
		return false
	other_hold+=dt
	if other_hold>=HOLD:
		# The held source stays PLAYFUL. Only the physically aimed other wand
		# changes, regardless of which one was originally copied.
		modes[hold_id]=Access.DEVELOPER
		cancel_other_hold()
	return true

func tick(_dt: float) -> void:
	if not is_instance_valid(view.wand_pair) or view.get_tree().paused or not view.pause_world.mode.is_empty():return
	remember_mode()
	view.wand_pair.held=view.wand_pair.retained if view.projection.carried else ""
	_refresh_wands()
	if not inside() and _presenting_cave:_leave_camera()
	# The physical water surface detects an actual entry once, not every frame.
	for id in view.entities.list_ids():
		var body: Body=view.entities.get_entity(id)
		var wet:=is_instance_valid(body) and not body.stowed and Geometry.wet(body.position) and body.motion.elevation<=8.0 and not body._is_dry(body.position,body.motion.elevation)
		if wet and not touching.has(id):
			touching[id]=true
			copy_body(body,body.position)
		elif not wet:touching.erase(id)
	for id in hero_art:
		var body: Body=view.entities.get_entity(id)
		if not is_instance_valid(body) or body==view.actor:continue
		var visual: HeroArt=hero_art[id]
		visual.body_visual_size=float(body.get_parameter("size"))
		visual.show_pose(body.direction,body.velocity.length()*_dt,body.sprinting,body.motion.elevation)
		visual.advance_idle(_dt,body.velocity.length_squared()<.04)

func snapshot() -> Dictionary:
	remember_mode()
	view.wand_pair.held=view.wand_pair.retained if view.projection.carried else ""
	return {"base":view.wand_pair.original.snapshot(),"pair":view.wand_pair.snapshot(),"modes":modes.duplicate(),"active_body":view.actor.entity_id,"dual":dual,"serial":copy_serial,"wet":touching.keys(),"sight":hero_sight()}

func hero_sight() -> Dictionary:
	var state := {}
	for id in hero_art:
		var b: Body=view.entities.get_entity(id)
		if is_instance_valid(b):state[id]=b.get_parameter("see_invisible")
	return state

func restore(value: Dictionary) -> bool:
	if value.is_empty():
		view.wand_pair.original=view.projection
		modes={Pair.ORIGINAL:view.access.wand_mode}
		return true
	if not value.get("base") is Dictionary or not value.get("pair") is Dictionary or not value.get("modes") is Dictionary or not value.get("dual") is bool or not value.get("wet") is Array or not value.get("active_body") in [view.ENTITY_ID,LUNA_COPY] or not (value.get("serial") is int or value.get("serial") is float) or int(value.serial)!=float(value.serial) or int(value.serial)<0 or int(value.serial)>MAX_COPY:return false
	var base:=Field.new()
	if not base.restore(value.base) or not view.wand_pair.restore(base,value.pair):return false
	var expected := [Pair.ORIGINAL] if view.wand_pair.duplicate==null else [Pair.ORIGINAL,Pair.DUPLICATE]
	if value.modes.size()!=expected.size() or not value.modes.keys().all(func(id):return id in expected and value.modes[id] in [Access.ORDINARY,Access.PLAYFUL,Access.DEVELOPER]):return false
	for field in [view.wand_pair.original,view.wand_pair.duplicate]:
		if field!=null and not field.carried and (not view.Ground.contains(field.ground_position) or view._entity_location(field.ground_position)!=field.ground_location_id):return false
	if view.wand_pair.active().snapshot()!=view.projection.snapshot():return false
	view.projection=view.wand_pair.active()
	modes=value.modes.duplicate()
	if modes[view.wand_pair.retained]!=view.access.wand_mode:return false
	view.magic.sync_pair(view.wand_pair.retained,view.wand_pair.duplicate!=null)
	copy_serial=int(value.serial)
	for id in view.entities.list_ids():
		if id.begins_with(COPY_PREFIX) and (not id.trim_prefix(COPY_PREFIX).is_valid_int() or int(id.trim_prefix(COPY_PREFIX))>copy_serial):return false
	touching.clear()
	for id in value.wet:
		var b: Body=view.entities.get_entity(id)
		if not is_instance_valid(b) or not Geometry.wet(b.position):return false
		touching[id]=true
	var original: Body=view.entities.get_entity(view.ENTITY_ID)
	hero_art[view.ENTITY_ID]=view.moon
	var clone: Body=view.entities.get_entity(LUNA_COPY)
	if is_instance_valid(clone) and not hero_art.has(LUNA_COPY):mount_hero(clone)
	if not value.get("sight",{}) is Dictionary: return false
	for id in value.get("sight",{}):
		var b: Body=view.entities.get_entity(id)
		if id not in [view.ENTITY_ID,LUNA_COPY] or not is_instance_valid(b) or not value.sight[id] is bool or not b.set_parameter("see_invisible",value.sight[id]):return false
	if value.active_body==LUNA_COPY:
		if not select_body(LUNA_COPY,value.dual,true):return false
	elif value.dual:
		if not is_instance_valid(clone) or not clone.set_parameter("control_source","PLAYER"):return false
		dual=true
	if inside():update_camera()
	_refresh_wands()
	return true
