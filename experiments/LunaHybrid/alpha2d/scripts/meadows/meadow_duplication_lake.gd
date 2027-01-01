extends Node
## F6 only: a physical cave, one stable identity per copy, and two independent
## physical wand settings. Inventory and unique module tokens are never cloned.
const Geometry = preload("res://alpha2d/scripts/meadows/meadow_lake_geometry.gd")
const Pair = preload("res://alpha2d/scripts/skeleton/wand_pair_2d.gd")
const Field = preload("res://alpha2d/scripts/runtime2d/projection_field_2d.gd")
const Body = preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Fauna = preload("res://alpha2d/scripts/skeleton/fauna_body_2d.gd")
const HeroArt = preload("res://alpha2d/scripts/meadows/luna_stroll_visual.gd")
const Flora = preload("res://alpha2d/scripts/meadows/meadow_fox_visual.gd")
const Access = preload("res://alpha2d/scripts/runtime2d/access_state_2d.gd")
const CopyFX = preload("res://alpha2d/scripts/meadows/meadow_lake_copy_fx.gd")
const WandContactFX=preload("res://alpha2d/scripts/meadows/meadow_wand_contact_fx.gd")
const Wading = preload("res://alpha2d/scripts/meadows/meadow_lake_wading.gd")
const GroundItemPose = preload("res://alpha2d/scripts/meadows/meadow_ground_item_pose.gd")
const LooseTools = preload("res://alpha2d/scripts/meadows/meadow_loose_tools.gd")
const Travel = preload("res://alpha2d/scripts/meadows/meadow_travel.gd")
const GATE_TO_LAKE:="MEADOWS_LAKE_GATE"
const GATE_TO_MEADOW:="LAKE_MEADOWS_GATE"
const LUNA_COPY := "LUNA_LAKE_COPY" # Legacy first clone ID.
const MAX_LUNA_COPIES := 8
const COPY_INTERVAL := 5.0
const GLOBAL_COPY_INTERVAL := 2.0
const LAKE_DENSITY_BUDGET := 12.0
const RETRY_DELAY := 1.0
const MAX_SERIAL := 1000000
const COPY_PREFIX := "LAKE_COPY_"
const PropForms=preload("res://alpha2d/scripts/meadows/meadow_prop_forms.gd")
const MAX_COPY := 12
const HOLD := 3.2
const RISE_SECONDS := .85
var view: Node
var modes := {Pair.ORIGINAL: Access.PLAYFUL}
var other_art := Sprite2D.new()
var other_contact: Sprite2D
var other_pose: GroundItemPose
var other_motion := LooseTools.new_motion()
var _presented_wand:Field
var plate := Sprite2D.new()
var _surface_time := 0.0
var hero_art := {}
var touching := {}
var surface_contacts := {}
var wading: Wading
var copy_serial := 0
var lake_cooldown := 0.0
var source_cooldowns := {}
var clone_serial := 0
var first_clone_seen := false
var clone_acts := {}
var birth_egress := {}
var last_birth_points := {}
signal first_luna_copy_encounter(source_id: String, copy_id: String)
signal clone_behavior_event(copy_id: String, phase: String)
var dual := false
var wand_contact_fx: WandContactFX
var _hold_actor: Body
var _hold_source: Field
var _hold_target: Field
var other_hold := -1.0
var hold_id := ""
var hold_point := Vector2.INF
var _outside_camera := {}
var _presenting_cave := false

func setup(owner: Node) -> void:
	view=owner
	plate.texture=load("res://alpha2d/assets/meadows_slice/world/duplication_lake.webp")
	plate.centered=false
	plate.position=Geometry.ART.position
	plate.scale=Geometry.ART.size/plate.texture.get_size()
	plate.z_index=-20
	var lake_material := ShaderMaterial.new()
	lake_material.shader=preload("res://alpha2d/assets/meadows_slice/world/duplication_lake.gdshader")
	plate.material=lake_material
	view.add_child(plate)
	other_contact=view._soft_contact(view.layer,view.WAND_GROUND_CONTACT)
	other_contact.hide()
	view.layer.add_child(other_art)
	wand_contact_fx=WandContactFX.new()
	view.layer.add_child(wand_contact_fx)
	wading=Wading.new()
	view.layer.add_child(wading)
	other_art.hide()
	hero_art[view.actor.entity_id]=view.moon

static func clone_id(index: int) -> String:
	return LUNA_COPY if index==1 else LUNA_COPY+"_"+str(index)

static func is_clone_id(id: String) -> bool:
	if id==LUNA_COPY:return true
	if not id.begins_with(LUNA_COPY+"_"):return false
	var suffix:=id.trim_prefix(LUNA_COPY+"_")
	return suffix.is_valid_int() and int(suffix)>=2 and int(suffix)<=MAX_SERIAL and str(int(suffix))==suffix

static func clone_number(id: String) -> int:
	return 1 if id==LUNA_COPY else int(id.trim_prefix(LUNA_COPY+"_"))

func _next_clone_id() -> String:
	var count:=0
	for id in view.entities.list_ids():
		if is_clone_id(id):count+=1
	return clone_id(clone_serial+1) if count<MAX_LUNA_COPIES and clone_serial<MAX_SERIAL else ""

func _controlled_count() -> int:
	var count:=0
	for id in hero_art:
		var b: Body=view.entities.get_entity(id)
		if is_instance_valid(b) and b.accepts_player_input():count+=1
	return count

func _live_ordinary_copies() -> int:
	var count:=0
	for id in view.entities.list_ids():
		if id.begins_with(COPY_PREFIX):count+=1
	return count

func _density_cost(body: Body) -> float:
	# One normal-sized resident = one unit; small objects take less room,
	# giant bodies consume disproportionately more of the usable bank.
	return clampf(pow(maxf(.1,body.body_size),1.35),.30,LAKE_DENSITY_BUDGET)

func lake_density() -> float:
	var density:=0.0
	for id in view.entities.list_ids():
		var b: Body=view.entities.get_entity(id)
		if is_instance_valid(b) and not b.stowed and b.location_id==Geometry.ID and Geometry.ART.has_point(b.position):
			density+=_density_cost(b)
	return density

func _regular_copy_available(source: Body) -> bool:
	return lake_cooldown<=0.0 and float(source_cooldowns.get(source.entity_id,0.0))<=0.0 and lake_density()+_density_cost(source)<=LAKE_DENSITY_BUDGET+.001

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
	var anchor: Vector2=view.camera_subject().position.lerp(Geometry.ART.get_center(),.22)-Vector2(0,170)
	# Camera lock belongs to the actual viewport even in this room.
	# Establish a valid frame on entering, then never silently follow.
	if entering or not view.utility_artifacts.camera_locked:
		view.cam.position=Vector2(view._camera_axis(anchor.x,half.x,Geometry.ART.position.x,Geometry.ART.end.x),
			view._camera_axis(anchor.y,half.y,Geometry.ART.position.y,Geometry.ART.end.y))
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

func can_interact_body(other:Body)->bool:
	return _valid_travel() and is_instance_valid(other) and other!=view.actor and hero_art.has(other.entity_id) and not other.stowed and other.get_parameter("alive") and other.accepts_player_input() and other.location_id==view.actor.location_id and other.position.distance_to(view.actor.position)<105.0 and not other.is_attached() and not other.has_passenger()

func interaction_candidate()->String:
	if not _valid_travel():return ""
	var p:Vector2=view.actor.position
	var gate:Dictionary=view.spatial.gate_near(view.actor.location_id,p,85.0,view.actor.motion.elevation)
	if inside() and gate.get("door")==GATE_TO_MEADOW:return "EXIT_LAKE"
	if not inside() and gate.get("door")==GATE_TO_LAKE:return "ENTER_LAKE"
	if _exchange_available():return "EXCHANGE_WAND"
	var best:Body
	var near:=105.0
	for id in hero_art:
		var other:Body=view.entities.get_entity(id)
		if not is_instance_valid(other) or other==view.actor or other.stowed or not other.accepts_player_input() or other.location_id!=view.actor.location_id:continue
		var d:=other.position.distance_to(p)
		if d<near:
			near=d
			best=other
	return best.entity_id if is_instance_valid(best) else ""


func interact(together: bool=false) -> bool:
	var candidate:=interaction_candidate()
	match candidate:
		"EXIT_LAKE":return travel(false)
		"ENTER_LAKE":return travel(true)
		"EXCHANGE_WAND":return exchange_nearby()
		"":return false
		_:return select_body(candidate,together)

func travel(to_cave: bool) -> bool:
	if not is_instance_valid(view.actor):return false
	if view.actor.is_attached() or view.actor.has_passenger():
		return inside()!=to_cave and Travel.use_attached_gate(view,GATE_TO_LAKE if to_cave else GATE_TO_MEADOW)
	if not _valid_travel() or not is_zero_approx(view.actor.motion.elevation) or inside()==to_cave:return false
	# Both gates use the same authored address registry as other levels.
	# Do not invent a room or accept an address with mismatched geometry.
	var gate:=GATE_TO_LAKE if to_cave else GATE_TO_MEADOW
	var passport:Dictionary=view.spatial.gate_by_id(view.actor.location_id,gate)
	if passport.is_empty():return false
	var resolved:Dictionary=view.route.resolve_door(gate,view.access.avatar_access_level,passport.entry)
	var expected: String=Geometry.ID if to_cave else view.LevelID
	if not resolved.get("ok",false) or resolved.address!=expected:return false
	var entry:Dictionary=view.spatial.resolve_entry(view.route,resolved.address,view.access.avatar_access_level,passport.entry)
	if not entry.get("ok",false) or not is_zero_approx(float(entry.height)):return false
	var destination:Vector2=entry.position
	if view._entity_location(destination)!=expected or not _place_safe(view.actor,destination):return false
	view.fire.cancel_windup()
	view._clear_target_preview()
	view._cancel_pointer_gesture()
	view.utility_artifacts.rewind_motion.discard_interval()
	view.utility_artifacts.portals.reset_traveler_trace()
	view.utility_artifacts.camera_locked=false
	var old: Vector2=view.actor.position
	var old_location: String=view.actor.location_id
	_move_body(view.actor,destination)
	follow_nearby(old_location,old,destination,[view.actor])
	view.reset_player_travel_trace()
	if not to_cave:_leave_camera()
	view.reset_camera_for_location()
	return true

# Carried inventory is one shared set; no per-body replica. A nearby
# dual-controlled companion follows only with its whole real group.
func follow_nearby(old_location:String,old_point:Vector2,destination:Vector2,already:Array)->void:
	var seen:Array=already.duplicate()
	for id in hero_art:
		var companion:Body=view.entities.get_entity(id)
		if not is_instance_valid(companion) or companion in seen or companion.location_id!=old_location or companion.position.distance_to(old_point)>=100.:continue
		var root:=Travel.physical_root(view,companion)
		if not is_instance_valid(root) or root in seen:continue
		var group:=root.map_travelers()
		var start:=destination+Vector2(70,0)
		if root.has_passenger():
			var distance:=maxf(68.,root.group_foot_radius()*2.+12.)
			for offset in [Vector2.ZERO,Vector2(distance,0),Vector2(-distance,0),Vector2(0,distance),Vector2(distance,distance),Vector2(-distance,distance),Vector2(0,distance*2.)]:
				var at:Vector2=start+offset
				if Travel.place_group(view,root,at,0.,view.actor.location_id):
					seen.append_array(group)
					break
		else:
			var at:=_free_shore(companion,start,false)
			if at.is_finite():
				_move_body(companion,at)
				seen.append(companion)
	dual=_controlled_count()>1

func _move_body(body: Body,point: Vector2) -> void:
	body.position=point
	body.location_id=view._entity_location(point)
	body.motion.reset_on_surface(point,0.0)
	body.emergency_anchor=Vector3(point.x,point.y,0)
	view.sync_location_recovery(body)
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body.direction=Vector2.ZERO
	body._sync_projection()

func _place_safe(source: Body,point: Vector2) -> bool:
	if not point.is_finite() or not view.spatial.contains(point) or not source.motion._has_support(point,0.0,view._decks,true) or not source._is_dry(point,0.0) or not source.fits_walls_at(point,0.0,source.foot_radius()):return false
	for id in view.entities.list_ids():
		var b: Body=view.entities.get_entity(id)
		if b!=source and not b.stowed and b.position.distance_to(point)<b.foot_radius()+source.foot_radius()+4.0:return false
	return true

func _free_shore(source: Body, near: Vector2, use_shore:=true, for_wand:=false) -> Vector2:
	var start := Geometry.shore(near) if use_shore else near
	var distance := maxf(68.0,source.foot_radius()*2.0+12.0)
	for offset in [Vector2.ZERO,Vector2(distance,0),Vector2(-distance,0),Vector2(0,distance),Vector2(distance,distance),Vector2(-distance,distance),Vector2(0,distance*2.0)]:
		var point: Vector2=start+offset
		if source.position.distance_to(point)>source.foot_radius()*2.0+4.0 and _place_safe(source,point):
			if for_wand and (not view.loose_tools.anchor_valid(view,point,0.) or not view._clear_of_ground_tools("wand-other",point)):continue
			return point
	return Vector2.INF

func _wet_birth_safe(source: Body,point: Vector2) -> bool:
	if Geometry.depth_at(point)<Geometry.BIRTH_MIN_DEPTH-.01 or not source.motion._has_support(point,0.0,view._decks,true) or source._is_dry(point,0.0) or not source.fits_walls_at(point,0.0,source.foot_radius()):return false
	for id in view.entities.list_ids():
		var other: Body=view.entities.get_entity(id)
		if is_instance_valid(other) and not other.stowed and other.position.distance_to(point)<other.foot_radius()+source.foot_radius()+4.0:return false
	return true

func _living_birth(source: Body,contact: Vector2) -> Dictionary:
	# A fresh body needs actual water beneath it and a clear dry destination;
	# never create a visually disconnected twin right on top of its source.
	var visual_gap := 120.0 if source.record.category=="player" else 86.0
	var distance := maxf(visual_gap*source.body_size,source.foot_radius()*2.0+12.0)
	# Seed each new identity independently. Births scatter in X and depth
	# around the source, not a single spawn marker or predictable left/right
	# alternation. Validation always wins over a random draw.
	var rng:=RandomNumberGenerator.new()
	rng.seed=absi(("%s:%d:%d" % [source.entity_id,clone_serial+1,copy_serial+1]).hash())
	var candidates: Array[Vector2]=[]
	for i in 16:
		var side:=1.0 if rng.randf()<.5 else -1.0
		var x:=clampf(contact.x+distance*side*rng.randf_range(.84,1.55),Geometry.BANK.position.x+source.foot_radius()+6.0,Geometry.BANK.end.x-source.foot_radius()-6.0)
		if absf(x-contact.x)>=distance*.65:candidates.append(Vector2(x,Geometry.sampled_shore_y(x)-rng.randf_range(Geometry.BIRTH_MIN_DEPTH,Geometry.BIRTH_MAX_DEPTH)))
	for direction in [1.0,-1.0,1.5,-1.5,.75,-.75]:
		var x:=clampf(contact.x+distance*direction,Geometry.BANK.position.x+source.foot_radius()+6.0,Geometry.BANK.end.x-source.foot_radius()-6.0)
		if absf(x-contact.x)<distance*.65:continue
		for depth in [98.0,86.0,76.0]:
			candidates.append(Vector2(x,Geometry.sampled_shore_y(x)-depth))
	var previous: Vector2=last_birth_points.get(source.entity_id,Vector2.INF)
	for allow_repeat in [false,true]:
		for point in candidates:
			if not allow_repeat and previous.is_finite() and previous.distance_to(point)<maxf(38.0,30.0*source.body_size):continue
			var shore:=Geometry.shore(point)
			if _wet_birth_safe(source,point) and _place_safe(source,shore):
				return {"point":point,"exit":shore}
	return {}

func _birth_approach(body: Body) -> bool:
	return is_instance_valid(body) and not body.stowed and body.location_id==Geometry.ID and Geometry.BANK.has_point(body.position) and body.position.y<Geometry.sampled_shore_y(body.position.x)+18.0

func _start_birth(body: Body,exit: Vector2) -> void:
	birth_egress[body.entity_id]={"age":0.0,"exit":[exit.x,exit.y]}
	body.set_meta(&"meadow_lake_birth_drive",Vector2.ZERO)
	# Suppress ordinary autonomous motion until water releases the copy.
	_copy_fx(Wading.surface_point(body))
	if is_instance_valid(wading):wading.present(view,0.0)

func _finish_birth(id: String,body: Body) -> void:
	birth_egress.erase(id)
	if is_instance_valid(body):
		body.remove_meta(&"meadow_lake_birth_drive")
		# Species whose ordinary routes are relative to birth now live on land.
		if body is Fauna and body.motion.grounded and body._is_dry(body.position,body.motion.elevation):
			body.birth_point=body.position

func _tick_births(dt: float) -> void:
	for id in birth_egress.keys():
		var body: Body=view.entities.get_entity(id)
		if not is_instance_valid(body):
			birth_egress.erase(id)
			continue
		if not _birth_approach(body):
			_finish_birth(id,body)
			continue
		var state: Dictionary=birth_egress[id]
		state.age=minf(RISE_SECONDS,float(state.age)+dt)
		# A controlled/intercepted duplicate is never forcibly moved, but
		# stays sterile until it actually leaves the water.
		if body.accepts_player_input() or body.is_attached() or not body.get_parameter("alive") or body.get_parameter("asleep"):
			body.remove_meta(&"meadow_lake_birth_drive")
			continue
		var goal:=Vector2(state.exit[0],state.exit[1])
		if not _place_safe(body,goal):
			var alternate:=_free_shore(body,body.position)
			if alternate.is_finite():goal=alternate;state.exit=[goal.x,goal.y]
		var heading:=body.position.direction_to(goal) if float(state.age)>=RISE_SECONDS else Vector2.ZERO
		body.set_meta(&"meadow_lake_birth_drive",heading)

func _eligible_body(body: Body) -> bool:
	if not is_instance_valid(body) or (body.entity_id=="MAP" or PropForms.is_lamp(body)) or body.is_attached() or body.has_passenger() or body.is_queued_for_deletion():return false
	if body.record.category in ["player","fox","turtle","emot"]:return body.get_parameter("alive")
	if not body.record.category in ["food","drink","prop"] or not view._inventory_bodies.has(body.entity_id) or not body.get_parameter("pickable"):return false
	var art: Sprite2D=view._visual_for_target(body.entity_id)
	return is_instance_valid(art) and art.texture!=null

func copy_body(source: Body,contact: Vector2,from_dip:=false) -> Body:
	if not from_dip and (not is_instance_valid(source) or source.position.distance_to(contact)>0.1 or source._is_dry(contact,source.motion.elevation)):return null
	if not _eligible_body(source) or birth_egress.has(source.entity_id) or not Geometry.wet(contact) or view.entities.count_live()>=view._entity_limit() or not _regular_copy_available(source):return null
	var kind: String=source.record.category
	var id := _next_clone_id() if kind=="player" else COPY_PREFIX+str(copy_serial+1)
	if id.is_empty() or view.entities.get_entity(id)!=null or (kind!="player" and (_live_ordinary_copies()>=MAX_COPY or copy_serial>=MAX_SERIAL)):return null
	var living: bool=kind in ["player","fox","turtle","emot"]
	var birth: Dictionary=_living_birth(source,contact) if living else {}
	if living and birth.is_empty():return null
	var point: Vector2=birth.point if living else _free_shore(source,contact)
	if not point.is_finite():return null
	var definition:={"id":id,"category":kind,"label":source.record.display_name,"material":source.get_parameter("material")}
	var copy: Body=view.spawn_lake_birth(definition,point) if living else view.spawn_entity(definition,point,0.0)
	if not is_instance_valid(copy):return null
	# The saddle is ordinary form geometry, not a unique transferable
	# module. Copy its actual dimensions/protection but never its rider.
	if (kind!="player" and not copy.load_seat(source.seat_snapshot())) or not copy.set_parameter("size",source.get_parameter("size")):
		view.entities.unregister_entity(id)
		copy.free()
		return null
	for key in ["mass","gravity_scale","bounciness","speed","color","pickable","rideable","max_health","health","see_invisible","ai_enabled","behavior_mode","luna_relation","edible","portions","run_up_distance","pounce_power","follow_distance","target_group","sense_range"]:
		if copy.can_edit_parameter(key) and source.can_edit_parameter(key):copy.set_parameter(key,source.get_parameter(key))
	# Never copy an existing identity's unique tokens, companion ownership,
	# scripts, mirror-control edges, inventory contents, or timers.
	copy.reparent(view.layer,true)
	if kind=="player":
		# A first-generation full-size copy is an autonomous living Luna,
		# not a second player controller. Deliberately hacked clone behavior
		# is inherited by subsequent copies under the same general rule.
		var autonomous: bool=source.entity_id==view.ENTITY_ID or bool(source.get_parameter("ai_enabled"))
		copy.set_parameter("control_source","NONE")
		copy.set_parameter("ai_enabled",autonomous)
		if source.entity_id==view.ENTITY_ID:
			copy.set_parameter("behavior_mode","WANDER")
		elif not autonomous and source.get_parameter("control_source")=="PLAYER":
			copy.set_parameter("control_source","PLAYER")
		mount_hero(copy)
		clone_serial=clone_number(copy.entity_id)
		_register_clone_encounter(source,copy)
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
		if not source.get_parameter("ai_enabled") and source.get_parameter("control_source")=="PLAYER":
			copy.set_parameter("control_source","PLAYER")
		view.fire.track_body(copy,visual)
	elif kind=="prop" and not PropForms.form(source).is_empty():
		if not PropForms.mount_ordinary(view,copy,PropForms.form(source)):
			view.entities.unregister_entity(copy.entity_id)
			copy.free()
			return null
		for field:String in ["mass","bounciness"]:copy.set_parameter(field,source.get_parameter(field))
	elif kind=="emot":
		view.utility_artifacts.antimemetic.mount(copy)
		# Hidden fauna use the same own perception law, not visibility copied from a screenshot.
		view.utility_artifacts.antimemetic.present(0.0)
	else:
		if kind in ["food","drink"]:copy.food_effects.assign(source.food_effects)
		var art := Sprite2D.new()
		var old: Sprite2D=view._visual_for_target(source.entity_id)
		art.texture=old.texture
		# Preserve the unscaled authored art; a hacked/stowed object's current
		# screen transform is not the source of its future visual proportions.
		art.position=old.get_meta(&"base_offset",old.position)
		art.scale=old.get_meta(&"base_scale",old.scale)
		copy.add_child(art)
		copy._marker.hide()
		view._register_loose_item_art(copy,art)
		art.set_meta(&"base_size",float(old.get_meta(&"base_size",source.body_size)))
		for key in ["mass","bounciness"]: copy.set_parameter(key,source.get_parameter(key))
		view._inventory_bodies[id]=copy
		if kind in ["food","drink"]:view._consumables[id]=copy.record
		view.hud.instance_item_art[id]=view.hud.instance_item_art.get(source.entity_id,view.Hud.ITEM_ART.get(source.entity_id,"donut" if kind=="food" else "potion"))
	if kind in ["player","fox","turtle","emot"]: copy.record.set_parameter("health",source.get_parameter("health"))
	if is_instance_valid(view.remote):view.remote.copy_paint(source,copy)
	preload("res://alpha2d/scripts/meadows/meadow_color_states.gd").copy_state(view,source,copy)
	if kind!="player":copy_serial+=1
	lake_cooldown=GLOBAL_COPY_INTERVAL
	source_cooldowns[source.entity_id]=COPY_INTERVAL
	if living:
		last_birth_points[source.entity_id]=point
		_start_birth(copy,birth.exit)
		_copy_fx(Wading.surface_point(source))
	else:_copy_fx(contact,copy.position,view._visual_for_target(copy.entity_id))
	return copy

func _copy_fx(contact: Vector2,birth:=Vector2.INF,art: Sprite2D=null) -> void:
	var effect:=CopyFX.new()
	view.layer.add_child(effect)
	effect.begin(contact,birth,art)

func mount_hero(body: Body) -> void:
	var visual:=HeroArt.new()
	body._marker.hide()
	body.self_modulate.a=0.0
	body.add_child(visual)
	hero_art[body.entity_id]=visual
	if is_instance_valid(view.daylight):view.daylight.present()
	visual.body_visual_size=body.body_size
	visual._sprite.modulate=view.PlayerProfile.visual_tint(body.get_parameter("color"))
	# Stable per-instance variation; independently seeded wandering brains,
	# even when several copies wake up in the same frame after loading.
	var seed:=absi(body.entity_id.hash())
	body.brain._wander_direction=Vector2.from_angle(float(seed%1000)/1000.0*TAU)
	body.brain._wander_timer=.35+float(seed%110)/100.0

func _register_clone_encounter(source: Body,copy: Body) -> void:
	var kind:="FIRST" if not first_clone_seen else ("CURIOUS" if clone_serial%5==3 else "FLEE")
	if not first_clone_seen:
		first_clone_seen=true
		first_luna_copy_encounter.emit(source.entity_id,copy.entity_id)
	# Hacked replicas inherit normal entity control instead of being forced
	# into the encounter choreography again.
	if not copy.get_parameter("ai_enabled") or copy.get_parameter("behavior_mode")!="WANDER":return
	clone_acts[copy.entity_id]=_new_clone_act(copy,kind)
	clone_behavior_event.emit(copy.entity_id,clone_acts[copy.entity_id].phase)

func _cancel_clone_act(id: String,body: Body) -> void:
	clone_acts.erase(id)
	if is_instance_valid(body):
		body.autonomous_destination=Vector2.INF
		body.set_meta(&"lake_flee_sprint",false)
		body.remove_meta(&"meadow_lake_clone_pace")
		body.sprinting=false

func _clone_phase(id: String,act: Dictionary,phase: String) -> void:
	if act.phase!=phase:
		act.phase=phase
		clone_behavior_event.emit(id,phase)

func _may_depart(body: Body) -> bool:
	return body!=view.actor and not body.accepts_player_input() and not body.stowed and not body.is_attached() and not body.has_passenger() and body.companion_owner.is_empty() and body.record.get_components().is_empty() and not view.utility_artifacts.reality_stamp.marks.has(body.entity_id)

func _depart_clone(id: String,body: Body) -> void:
	if not _may_depart(body):
		_cancel_clone_act(id,body)
		return
	# Cross the same physical exit as the player. If the destination is
	# occupied the clone waits; never retire a body in the observed room.
	var destination:=_free_shore(body,Geometry.MEADOW_RETURN,false)
	if not destination.is_finite():return
	clone_behavior_event.emit(id,"DEPARTED")
	_move_body(body,destination)
	_cancel_clone_act(id,body)
	if body.location_id==view.actor.location_id:return
	hero_art.erase(id)
	birth_egress.erase(id)
	touching.erase(id)
	source_cooldowns.erase(id)
	view.fire.untrack_body(body)
	view.entities.unregister_entity(id)
	body.queue_free()

# Every decision belongs to this identity and its saved decision counter.
# The generated gait is transient; the hackable MOVE_SPEED remains intact.
func _clone_rng(id: String,turn: int) -> RandomNumberGenerator:
	var rng:=RandomNumberGenerator.new()
	rng.seed=absi((id+":"+str(turn)+":lake").hash())
	return rng

func _new_clone_act(body: Body,kind: String) -> Dictionary:
	var rng:=_clone_rng(body.entity_id,0)
	var fast:=kind=="FIRST" or (kind!="CURIOUS" and clone_number(body.entity_id)%7==1)
	return {"kind":kind,"age":0.0,"phase":"SURPRISE" if kind=="FIRST" else ("WATCH" if kind=="CURIOUS" else ("FLEE" if fast else "ROAM")),"sample":0.0,"goal":[body.position.x,body.position.y],"turn":0,"until":0.0,"linger":1.25 if kind=="FIRST" else (0.0 if fast else rng.randf_range(40.0,54.0)),"pace":rng.randf_range(.66,.96),"face":[0.0,1.0]}

func _clone_drive(body: Body,act: Dictionary,goal: Vector2,pace: float,sprint: bool) -> void:
	body.autonomous_destination=goal
	body.sprinting=sprint and body.motion.grounded
	body.set_meta(&"lake_flee_sprint",sprint)
	body.set_meta(&"meadow_lake_clone_pace",pace)

func _choose_roam(id: String,body: Body,act: Dictionary) -> void:
	act.turn=int(act.turn)+1
	var rng:=_clone_rng(id,int(act.turn))
	var heading:=Vector2.from_angle(rng.randf_range(-.12,PI+.12))
	# First dry moves deliberately fan out instead of all heading at the gate.
	if int(act.turn)==1:
		heading=[Vector2.LEFT,Vector2.DOWN,Vector2.RIGHT][clone_number(id)%3]
	var idle:=int(act.turn)>1 and rng.randf()<.31
	var radius: float=body.foot_radius()
	var goal:=body.position
	if not idle:
		for attempt in 8:
			var path: Vector2=heading.rotated(rng.randf_range(-.24,.24) if attempt==0 else rng.randf_range(-PI,PI))
			var x:=clampf(body.position.x+path.x*rng.randf_range(95.0,280.0),Geometry.BANK.position.x+radius+35.0,Geometry.BANK.end.x-radius-22.0)
			var y:=clampf(body.position.y+path.y*rng.randf_range(90.0,195.0),Geometry.shore_y(x)+radius+33.0,Geometry.BANK.end.y-radius-15.0)
			var candidate:=Vector2(x,y)
			if candidate.distance_to(body.position)>55.0 and _place_safe(body,candidate):
				goal=candidate
				break
	if goal==body.position:
		_clone_phase(id,act,"LOOK" if rng.randf()<.5 else "HESITATE")
		act.until=float(act.age)+rng.randf_range(.35,2.1)
		var face:=Vector2.from_angle(rng.randf_range(0.0,TAU))
		act.face=[face.x,face.y]
		act.pace=.45
	else:
		_clone_phase(id,act,"ROAM")
		act.until=float(act.age)+rng.randf_range(1.0,3.8)
		act.pace=rng.randf_range(.46,1.0)
	act.goal=[goal.x,goal.y]

func _tick_clone_acts(dt: float) -> void:
	for id in clone_acts.keys():
		var body: Body=view.entities.get_entity(id)
		if not is_instance_valid(body):
			clone_acts.erase(id)
			continue
		# Player commands win over flavor AI. Never force a controlled or
		# otherwise reprogrammed creature through an exit or remove its modules.
		if not _may_depart(body) or not body.get_parameter("alive") or not body.get_parameter("ai_enabled") or body.get_parameter("behavior_mode")!="WANDER" or body.location_id!=Geometry.ID:
			_cancel_clone_act(id,body)
			continue
		if body.get_parameter("asleep") or birth_egress.has(id):continue
		var act: Dictionary=clone_acts[id]
		act.age=float(act.age)+dt
		if act.kind=="FIRST" and act.age<1.25:
			_clone_phase(id,act,"SURPRISE")
			_clone_drive(body,act,body.position,.5,false)
			continue
		if act.kind=="CURIOUS" and act.age<2.1:
			_clone_phase(id,act,"WATCH")
			_clone_drive(body,act,body.position,.5,false)
			continue
		if act.kind=="CURIOUS" and act.age<6.4 and view.actor.location_id==Geometry.ID:
			_clone_phase(id,act,"IMITATE")
			act.sample=float(act.sample)-dt
			if act.sample<=0.0:
				act.sample=.7
				var gap:=maxf(112.0*body.body_size,body.foot_radius()+view.actor.foot_radius()+12.0)
				var offset:=Vector2(gap if clone_number(id)%2 else -gap,12.0)
				var goal: Vector2=view.actor.position+offset
				if not _place_safe(body,goal):goal=body.position
				act.goal=[goal.x,goal.y]
			_clone_drive(body,act,Vector2(act.goal[0],act.goal[1]),.74,false)
			continue
		if act.age<float(act.linger):
			var goal:=Vector2(act.goal[0],act.goal[1])
			if act.phase not in ["ROAM","LOOK","HESITATE"] or float(act.age)>=float(act.until) or (act.phase=="ROAM" and body.position.distance_to(goal)<12.0):
				_choose_roam(id,body,act)
				goal=Vector2(act.goal[0],act.goal[1])
			_clone_drive(body,act,goal,float(act.pace),act.phase=="ROAM" and float(act.pace)>.84)
			continue
		_clone_phase(id,act,"FLEE")
		# The real cave exit is the only retirement boundary; no visible timed removal.
		var radius: float=body.foot_radius()
		var x:=clampf(body.position.x,Geometry.BANK.position.x+radius+7,Geometry.BANK.end.x-radius-7)
		var gate:Vector2=view.spatial.gate_by_id(Geometry.ID,GATE_TO_MEADOW).point
		var lane:=clampf(gate.y,Geometry.shore_y(x)+radius+12,Geometry.BANK.end.y-radius-8)
		var goal:=Vector2(x,lane) if absf(body.position.y-lane)>20.0 else gate
		if body.position.distance_to(gate)<12.0:
			_depart_clone(id,body)
			continue
		_clone_drive(body,act,goal,maxf(.74,float(act.pace)),true)

func visual_for(id: String) -> Sprite2D:
	if is_wand_id(id):return other_art if is_instance_valid(view.wand_pair) and id!=view.wand_pair.retained and other_art.visible else null
	if hero_art.has(id) and is_instance_valid(hero_art[id]):
		var visual: HeroArt=hero_art[id]
		return visual._sprite
	return null

func select_body(id: String,together:=false,restoring:=false) -> bool:
	var target: Body=view.entities.get_entity(id)
	if not is_instance_valid(target) or not hero_art.has(id) or not is_instance_valid(hero_art[id]) or target.stowed or not target.get_parameter("alive"):return false
	# A live switch remains forbidden while attached; restore merely
	# reinstates the already validated controlled body and attachment graph.
	if not restoring and (target.is_attached() or target.has_passenger()):return false
	var previous: Body=view.actor
	var location_changed:bool=previous.get_world_location_id()!=target.get_world_location_id()
	if together and not restoring and (previous.location_id!=target.location_id or previous.position.distance_to(target.position)>180.0):return false
	if not restoring and target!=previous and view.projection.carried:
		# The old hand leaves its actual wand on dry support; ownership does
		# not teleport when the observer changes bodies.
		if not previous.motion.grounded or not is_finite(view.loose_tools.contact_anchor(view,previous.position,previous.motion.elevation)) or not view._clear_of_ground_tools("wand",previous.position):return false
		if not view.projection.drop_at(previous.position,previous.location_id):return false
		view.wand_pair.held=""
		view._restore_ground_wand(previous.position,previous.motion.elevation)
		view.fire.cancel_windup()
	if not restoring:
		if target!=previous:view.utility_artifacts.clear_camera_target()
		if clone_acts.has(id):_cancel_clone_act(id,target)
		if not target.set_parameter("ai_enabled",false) or not target.set_parameter("control_source","PLAYER"):return false
		if not together:
			for hero_id in hero_art:
				if hero_id==id:continue
				var b: Body=view.entities.get_entity(hero_id)
				if is_instance_valid(b) and b.accepts_player_input():
					b.set_parameter("control_source","NONE")
					b.direction=Vector2.ZERO
					if is_clone_id(hero_id):b.set_parameter("ai_enabled",true)
	dual=_controlled_count()>1
	# Switch the actual observer/caster, never move either body.
	view.actor=target
	view.moon=hero_art[id]
	view._luna_tint=view.PlayerProfile.visual_tint(target.get_parameter("color"))
	view.reset_player_travel_trace()
	view.utility_artifacts.portals.reset_traveler_trace()
	view.utility_artifacts.rewind_motion.discard_interval()
	view.set_luna_eyes(view.observer.luna_eyes_open)
	if not inside():_leave_camera()
	if location_changed and not restoring:view.reset_camera_for_location()
	elif inside():update_camera()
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
	if copy_body(body,contact,true)==null:_copy_fx(contact)
	return true

func is_wand_id(id: String) -> bool:
	return id in [Pair.ORIGINAL,Pair.DUPLICATE]

func dip_wand(contact: Vector2) -> bool:
	if not inside() or not Geometry.wet(contact) or view.actor.position.distance_to(contact)>view.WandPolicy.REACH_PX or not view.projection.carried:return false
	if view.wand_pair.duplicate!=null:return false
	var point := _free_shore(view.actor,contact,true,true)
	if not point.is_finite():return false
	remember_mode()
	view.wand_pair.held=view.wand_pair.retained
	if not view.wand_pair.duplicate_in_water(point,Geometry.ID):return false
	modes[Pair.DUPLICATE]=modes[Pair.ORIGINAL]
	view.magic.sync_pair(view.wand_pair.retained,true)
	_refresh_wands()
	_copy_fx(contact,point,other_art)
	if is_instance_valid(view.diary) and view.observer.luna_eyes_open: view.diary.note("LAKE_WAND_DUPLICATED")
	return true

func _refresh_wands(initial_height:=0.) -> void:
	var other: Field=view.wand_pair.other()
	if other==null or other.carried:
		other_art.hide()
		other_contact.hide()
		_presented_wand=null
		return
	if other_pose == null:
		view._configure_ground_wand_sprite(other_art)
		other_pose = view._new_ground_wand_pose(other_art,other_contact)
	if _presented_wand!=other:
		_presented_wand=other
		if not view.loose_tools.reset_contact(view,other_motion,other.ground_position,initial_height):other_motion.reset_on_surface(other.ground_position,initial_height)
		other_motion.landing_contact=Vector3.INF
		other_pose.reset()
	other_art.show()
	other_pose.present(other.ground_position,other.ground_position,other_motion,view._surfaces)

# The second wand obeys the very same vertical drop as the retained one.
# Presentation never resets the trajectory, even when the actor is away.
func step_other_wand(dt:float)->void:
	var other:Field=view.wand_pair.other()
	if other==null or other.carried or _presented_wand!=other or other_pose==null:return
	var point:=other.ground_position
	other_motion.step(point,point,dt,-view.ElevationBody.GRAVITY*view._loose_gravity(point,other_motion.elevation),view._surfaces,view.WAND_REBOUND,view._solid_slabs,view.TOOL_FOOT_RADIUS,12.)
	other_pose.step(dt,other_motion)
	other_pose.present(point,point,other_motion,view._surfaces)


func _retained_available()->bool:
	return not view.projection.carried and view.projection.ground_location_id==view.actor.location_id and view.projection.ground_position.distance_to(view.actor.position)<=Pair.REACH and view._wand_drop_motion.grounded and absf(view._wand_drop_motion.elevation-view.actor.motion.elevation)<=view.TOOL_FOOT_RADIUS and view._ground_tool_reachable(view.projection.ground_position,view._wand_drop_motion.elevation)


func _exchange_available()->bool:
	if view.wand_custody.active():return false
	if _retained_available():return true
	if view.wand_pair.duplicate==null:return false
	var other: Field=view.wand_pair.other()
	if other==null or other.carried or not other_motion.grounded or other.ground_location_id!=view.actor.location_id or other.ground_position.distance_to(view.actor.position)>Pair.REACH:return false
	if not view.projection.carried and not view._wand_drop_motion.grounded:return false
	if absf(other_motion.elevation-view.actor.motion.elevation)>view.TOOL_FOOT_RADIUS:return false
	if not view.actor.motion.grounded or not view.actor._is_dry(view.actor.position,view.actor.motion.elevation):return false
	if not view._ground_tool_reachable(other.ground_position,other_motion.elevation):return false
	if view.projection.carried and (not is_finite(view.loose_tools.contact_anchor(view,view.actor.position,view.actor.motion.elevation)) or not view._clear_of_ground_tools("wand-other",view.actor.position)):return false
	return true


func exchange_nearby() -> bool:
	if not _exchange_available():return false
	if _retained_available():
		if view.projection.pick_up_from(view.actor.position,Pair.REACH,view.actor.location_id):
			view.wand_pair.held=view.wand_pair.retained
			view.loose_tools.velocities.erase(view.loose_tools.wand_identity(view))
			view._ground_wand.hide()
			view.hud.activate_tool("wand")
			return true
		return false
	remember_mode()
	view.wand_pair.held=view.wand_pair.retained if view.projection.carried else ""
	var old_height:float=view.actor.motion.elevation if view.projection.carried else view._wand_drop_motion.elevation
	if not view.wand_pair.exchange(view.actor.position,view.actor.location_id):return false
	# Exchange is an explicit pickup/drop transaction, not an impulse transfer.
	view.loose_tools.velocities.erase("wand")
	view.loose_tools.velocities.erase("wand-copy")
	view.projection=view.wand_pair.active()
	view.access.set_wand_mode(modes[view.wand_pair.retained])
	view.magic.sync_pair(view.wand_pair.retained,true)
	view._ground_wand.hide()
	view.hud.activate_tool("wand")
	view.fire.cancel_windup()
	_refresh_wands(old_height)
	if is_instance_valid(view.meta_host):view.meta_host.refresh_cursor_limit()
	return true

func _other_reachable(other: Field) -> bool:
	if other==null or other.carried or not other_motion.grounded or not is_instance_valid(view.actor) or other.ground_location_id!=view.actor.location_id:return false
	var delta:Vector2=other.ground_position-view.actor.position
	if Vector3(delta.x,delta.y,view.actor.motion.elevation-other_motion.elevation).length()>view.MEADOW_HACK_CLICK_REACH:return false
	return view.actor._clear_step(other.ground_position,minf(view.actor.motion.elevation,other_motion.elevation))

func other_at(screen: Vector2) -> String:
	if not view.projection.carried or view.hud.active_tool()!="wand" or view.access.wand_mode==Access.ORDINARY or not other_art.visible or not screen.is_finite() or not view.get_viewport_rect().has_point(screen) or not view.hud.hit(screen).is_empty():return ""
	var other: Field=view.wand_pair.other()
	if not _other_reachable(other):return ""
	# Margin is nine screen pixels, independent of large source texture or
	# camera magnification. This remains a physical target, not a room hitbox.
	var transform:=other_art.get_global_transform_with_canvas()
	var margin:=9.0/maxf(.001,minf(transform.x.length(),transform.y.length()))
	return (Pair.DUPLICATE if view.wand_pair.retained==Pair.ORIGINAL else Pair.ORIGINAL) if other_art.get_rect().grow(margin).has_point(transform.affine_inverse()*screen) else ""

const CASTABLE_SPELLS:=[0,1,2,3,12,10,4,5,6,7,8,9,11]

func open_other(screen: Vector2) -> bool:
	var id:=other_at(screen)
	if id.is_empty() or view.access.wand_mode!=Access.DEVELOPER or not view._can_use_scene_controls() or not view.observer.luna_eyes_open or view._selected_pocket():return false
	if not view.pause_world.begin(view.Pause.EDITOR,view.layer,view.actor):return false
	view.fire.cancel_windup()
	view._target=id
	view._ordinary_target=false
	var level: Dictionary=view.parameters.get_spec("wand","access_level")
	level.id="ACCESS_LEVEL"
	level.value=modes[id]
	var spells: Array[Dictionary]=[{"id":"SPELL_CATEGORY_ELEMENTS","label":"Элементальные","kind":"group"}]
	for i in CASTABLE_SPELLS:
		if i==view.Magic.HACK:continue
		if i==4:spells.append({"id":"SPELL_CATEGORY_SPACE_TIME","label":"Пространственно-временные","kind":"group"})
		if i==view.Magic.SUPERNOVA:spells.append({"id":"SUPERNOVA_WARNING","label":"Нестабильное заклинание.","kind":"warning","value":"Рекомендуем не включать до отладки."})
		spells.append({"id":"SPELL_ENABLED_"+str(i),"label":view.magic.catalogue()[i].name,"kind":"bool","value":view.magic.loadouts[id].slots.has(i)})
		if i==view.Magic.LOVE:continue # visual-only until its effect is authored
		spells.append({"id":"SPELL_POWER_"+str(i),"label":view.magic.catalogue()[i].id,"kind":"int","value":view.magic.loadouts[id].powers[i],"min":1,"max":view.magic.catalogue_limits()[i],"step":1})
	spells.append({"id":"SPELL_CATEGORY_UNKNOWN","label":"???","kind":"group"})
	spells.append({"id":"SPELL_ENABLED_"+str(view.Magic.HACK),"label":view.Magic.SPELLS[view.Magic.HACK].name,"glitch":true,"kind":"bool","value":view.magic.loadouts[id].slots.has(view.Magic.HACK)})
	view.set_hack_backdrop(true)
	view._open_window(id,{"title":"Палочка","portrait":other_art.texture,"tabs":{"Общее":[level,{"id":"ACCESS_LEVEL_CODE","kind":"hidden_code","code_for":"ACCESS_LEVEL","value":"ACCESS_LEVEL = "+modes[id]}],"Заклинания":spells}},screen)
	return true

func commit_other(id: String,values: Dictionary) -> bool:
	if view._target!=id or view.pause_world.mode!=view.Pause.EDITOR or view.access.wand_mode!=Access.DEVELOPER or id==view.wand_pair.retained or not view.projection.carried or not modes.has(id) or values.is_empty():return false
	var other: Field=view.wand_pair.other()
	if not _other_reachable(other) or not view.observer.luna_eyes_open or view.hud.active_tool()!="wand" or view._selected_pocket():return false
	var new_mode: String=modes[id]
	var powers := {}
	var enabled := {}
	for field in values:
		if field=="ACCESS_LEVEL" or field=="ACCESS_LEVEL_CODE":
			if values.has("ACCESS_LEVEL") and values.has("ACCESS_LEVEL_CODE"):return false
			var parsed: Dictionary=view.parameters.hidden_assignment("wand","access_level",values[field]) if field=="ACCESS_LEVEL_CODE" else view.parameters.normalize("wand","access_level",values[field])
			if not parsed.get("ok",false):return false
			new_mode=parsed.value
		elif field.begins_with("SPELL_POWER_") and field.trim_prefix("SPELL_POWER_").is_valid_int():
			var index:=int(field.trim_prefix("SPELL_POWER_"))
			var value: Variant=values[field]
			if index not in CASTABLE_SPELLS or index in [view.Magic.HACK,view.Magic.LOVE] or not value is int or value<1 or value>view.magic.catalogue_limits()[index]:return false
			powers[index]=value
		elif field.begins_with("SPELL_ENABLED_") and field.trim_prefix("SPELL_ENABLED_").is_valid_int():
			var index:=int(field.trim_prefix("SPELL_ENABLED_"))
			if index not in CASTABLE_SPELLS or not values[field] is bool:return false
			enabled[index]=values[field]
		else:return false
	# Stage the actual shared slot validator. Release slots first so the
	# transaction is independent of click/dictionary ordering; a rejected
	# fifth slot never partially changes mode or spell power.
	var staged: RefCounted=view.Magic.new(true)
	staged.loadouts[id]=view.magic.loadouts[id].duplicate(true)
	for i in enabled:
		if not enabled[i] and not staged.set_enabled(id,i,false):return false
	for i in enabled:
		if enabled[i] and not staged.set_enabled(id,i,true):
			view.editor.reject_value("SPELL_ENABLED_"+str(i),"Сначала освободи один из четырёх слотов.")
			return false
	for i in powers:
		if not staged.set_power(id,i,powers[i]):return false
	var mode_changed: bool = modes[id]!=new_mode
	modes[id]=new_mode
	if mode_changed and is_instance_valid(view.diary): view.diary.note("LAKE_WAND_HACKED")
	view.magic.loadouts[id]=staged.loadouts[id]
	view.close_target()
	return true

func _hold_controls() -> bool:
	return view._can_use_scene_controls() and not view.get_tree().paused and view.observer.luna_eyes_open and not view._underside_figure_active and not view.hud.catalog_open and view._drag_id.is_empty() and not view._pane_motion.dragging and not view._selected_pocket()

func start_other_hold(screen: Vector2) -> bool:
	var id:=other_at(screen)
	if id.is_empty() or not _hold_controls():return false
	if view.access.wand_mode==Access.DEVELOPER:return open_other(screen)
	if view.access.wand_mode!=Access.PLAYFUL:return false
	# A previously upgraded target is not another escalation event.
	if modes[id]==Access.DEVELOPER:return true
	other_hold=0.0
	hold_id=id
	hold_point=screen
	_hold_actor=view.actor
	_hold_source=view.wand_pair.active()
	_hold_target=view.wand_pair.other()
	wand_contact_fx.charge(other_art.position,0.0,HOLD)
	return true

func cancel_other_hold() -> void:
	other_hold=-1.0
	hold_id=""
	hold_point=Vector2.INF
	_hold_actor=null
	_hold_source=null
	_hold_target=null
	if is_instance_valid(wand_contact_fx):wand_contact_fx.cancel_charge()

func step_other_hold(dt: float) -> bool:
	if other_hold<0.0:return false
	if not _hold_controls() or view.access.wand_mode!=Access.PLAYFUL or _hold_actor!=view.actor or _hold_source!=view.wand_pair.active() or _hold_target!=view.wand_pair.other() or not view._aim_pointer.is_finite() or view._aim_pointer.distance_to(hold_point)>16.0 or other_at(view._aim_pointer)!=hold_id:
		cancel_other_hold()
		return false
	other_hold+=dt
	wand_contact_fx.charge(other_art.position,other_hold,HOLD)
	if other_hold>=HOLD:
		# Only the genuinely held source/target pair can grant this one new right.
		var point:=other_art.position
		var first_upgrade: bool=modes[hold_id]!=Access.DEVELOPER
		modes[hold_id]=Access.DEVELOPER
		if first_upgrade and is_instance_valid(view.diary): view.diary.note("LAKE_WAND_HACKED")
		cancel_other_hold()
		if first_upgrade:wand_contact_fx.succeed(point)
	return true

func present_wading(dt: float) -> void:
	if is_instance_valid(wading):wading.present(view,dt)

func tick(_dt: float) -> void:
	if not is_instance_valid(view.wand_pair) or view.get_tree().paused or not view.pause_world.mode.is_empty():return
	remember_mode()
	view.wand_pair.held=view.wand_pair.retained if view.projection.carried else ""
	_refresh_wands()
	if not inside() and _presenting_cave:_leave_camera()
	if _dt <= 0.0: return
	_surface_time += _dt
	plate.material.set_shader_parameter("world_time",_surface_time)
	# Living bodies can copy repeatedly while remaining in the water; a
	# shared lake cooldown prevents cascades from firing in the same frame.
	lake_cooldown=maxf(0.0,lake_cooldown-maxf(0.0,_dt))
	for old_id in last_birth_points.keys():
		if not is_instance_valid(view.entities.get_entity(old_id)):last_birth_points.erase(old_id)
	for old_id in source_cooldowns.keys():
		var remaining:=float(source_cooldowns[old_id])-maxf(0.0,_dt)
		if remaining<=0.0 or not is_instance_valid(view.entities.get_entity(old_id)):source_cooldowns.erase(old_id)
		else:source_cooldowns[old_id]=remaining
	for old_id in touching.keys():
		if not is_instance_valid(view.entities.get_entity(old_id)):touching.erase(old_id)
	_tick_births(maxf(0.0,_dt))
	var ready: Array[String]=[]
	var newly_wet: Array[String]=[]
	for old_id in surface_contacts.keys():
		if not is_instance_valid(view.entities.get_entity(old_id)):surface_contacts.erase(old_id)
	for id in view.entities.list_ids():
		var body: Body=view.entities.get_entity(id)
		var surface:=is_instance_valid(body) and not body.stowed and Geometry.water_touch(body.position) and body.motion.elevation<=3.5 and not body._is_dry(body.position,body.motion.elevation)
		if surface and not surface_contacts.has(id):
			surface_contacts[id]=true
			newly_wet.append(id)
		elif not surface:surface_contacts.erase(id)
		var wet:=surface and Geometry.wet(body.position) and not birth_egress.has(id)
		if not wet:
			touching.erase(id)
			continue
		if not touching.has(id):
			touching[id]=COPY_INTERVAL
		else:touching[id]=minf(COPY_INTERVAL,float(touching[id])+maxf(0.0,_dt))
		if touching[id]>=COPY_INTERVAL:ready.append(id)
	var copied_id:=""
	if lake_cooldown<=0.0:
		# Sorted registry order is deterministic; unsuccessful sources retry
		# after one second rather than consuming every subsequent frame.
		for id in ready:
			var body: Body=view.entities.get_entity(id)
			if not _eligible_body(body):
				touching[id]=COPY_INTERVAL-RETRY_DELAY
				continue
			if is_instance_valid(copy_body(body,body.position)):
				touching[id]=0.0
				copied_id=id
				break
			touching[id]=COPY_INTERVAL-RETRY_DELAY
	for id in newly_wet:
		if id!=copied_id:
			var body: Body=view.entities.get_entity(id)
			if is_instance_valid(body):_copy_fx(Wading.surface_point(body) if body.record.category in ["player","fox","turtle","emot"] else body.position)
	_tick_clone_acts(maxf(0.0,_dt))
	dual=_controlled_count()>1
	for id in hero_art:
		var body: Body=view.entities.get_entity(id)
		if not is_instance_valid(body) or body==view.actor:continue
		var visual: HeroArt=hero_art[id]
		visual.body_visual_size=body.body_size
		visual._sprite.modulate=view.PlayerProfile.visual_tint(body.get_parameter("color"))
		var facing:=Vector2.ZERO
		if body.has_meta(&"temporal_facing"):
			facing=body.get_meta(&"temporal_facing")
		elif clone_acts.has(id) and clone_acts[id].phase in ["SURPRISE","WATCH"] and view.actor.location_id==body.location_id:
			facing=(view.actor.position-body.position).normalized()
		elif clone_acts.has(id) and clone_acts[id].phase in ["LOOK","HESITATE"]:
			var face: Array=clone_acts[id].face
			facing=Vector2(face[0],face[1])
		if body.has_meta(&"module_aim"):
			facing=body.get_meta(&"module_aim")
			if facing.y<-.25 and absf(facing.y)>=absf(facing.x)*.5:facing=Vector2.RIGHT if facing.x>=0 else Vector2.LEFT
		visual.show_pose(body.direction,body.velocity.length()*_dt,body.sprinting,body.motion.elevation,facing)
		var superposed:bool=view.world_clock.superposition_active()
		var idle_rate:float=view.world_clock.SUPERPOSITION_IDLE_RATE if superposed else 1.0
		var idle_dt:float=_dt*idle_rate/view.world_clock.scale() if superposed else _dt
		visual.advance_idle(idle_dt,body.velocity.length_squared()<.04,idle_rate)

func snapshot() -> Dictionary:
	remember_mode()
	view.wand_pair.held=view.wand_pair.retained if view.projection.carried else ""
	# A save taken just after a movement/transition cannot resurrect stale wet contacts.
	var snapshot_wet := {}
	for id in touching:
		var b: Body=view.entities.get_entity(id)
		if is_instance_valid(b) and not b.stowed and Geometry.wet(b.position):snapshot_wet[id]=touching[id]
	var snapshot_cooldowns := {}
	for id in source_cooldowns:
		if is_instance_valid(view.entities.get_entity(id)):snapshot_cooldowns[id]=source_cooldowns[id]
	var births: Dictionary={}
	for id in birth_egress:
		var b: Body=view.entities.get_entity(id)
		if _birth_approach(b):births[id]=birth_egress[id].duplicate(true)
	return {"shore_revision":2,"birth_egress":births,"base":view.wand_pair.original.snapshot(),"pair":view.wand_pair.snapshot(),"modes":modes.duplicate(),"active_body":view.actor.entity_id,"dual":_controlled_count()>1,"serial":copy_serial,"wet":snapshot_wet.keys(),"wet_elapsed":snapshot_wet,"cooldown":lake_cooldown,"source_cooldowns":snapshot_cooldowns,"clone_serial":clone_serial,"first_clone_seen":first_clone_seen,"clone_acts":clone_acts.duplicate(true),"sight":hero_sight()}

func hero_sight() -> Dictionary:
	var state := {}
	for id in hero_art:
		var b: Body=view.entities.get_entity(id)
		if is_instance_valid(b):state[id]=b.get_parameter("see_invisible")
	return state

func restore(value: Dictionary) -> bool:
	for config in view.magic.loadouts.values():
		if not config.slots.all(func(spell):return spell==-1 or spell in CASTABLE_SPELLS):return false
	if value.is_empty():
		if view.magic.retained!=Pair.ORIGINAL or view.magic.loadouts.size()!=1:return false
		view.wand_pair.original=view.projection
		modes={Pair.ORIGINAL:view.access.wand_mode}
		return true
	if not value.get("base") is Dictionary or not value.get("pair") is Dictionary or not value.get("modes") is Dictionary or not value.get("dual") is bool or not value.get("wet") is Array or not (value.get("active_body")==view.ENTITY_ID or (value.get("active_body") is String and is_clone_id(value.active_body))) or not (value.get("serial") is int or value.get("serial") is float) or int(value.serial)!=float(value.serial) or int(value.serial)<0 or int(value.serial)>MAX_SERIAL:return false
	var base:=Field.new()
	if not base.restore(value.base) or not view.wand_pair.restore(base,value.pair):return false
	var expected := [Pair.ORIGINAL] if view.wand_pair.duplicate==null else [Pair.ORIGINAL,Pair.DUPLICATE]
	if view.magic.retained!=view.wand_pair.retained or view.magic.loadouts.size()!=expected.size() or not expected.all(func(id):return view.magic.loadouts.has(id)):return false
	if value.modes.size()!=expected.size() or not value.modes.keys().all(func(id):return id in expected and value.modes[id] in [Access.ORDINARY,Access.PLAYFUL,Access.DEVELOPER]):return false
	for field in [view.wand_pair.original,view.wand_pair.duplicate]:
		if field!=null and not field.carried and (not view.spatial.contains(field.ground_position) or view._entity_location(field.ground_position)!=field.ground_location_id):return false
	if view.wand_pair.active().snapshot()!=view.projection.snapshot():return false
	view.projection=view.wand_pair.active()
	modes=value.modes.duplicate()
	if modes[view.wand_pair.retained]!=view.access.wand_mode:return false
	view.magic.sync_pair(view.wand_pair.retained,view.wand_pair.duplicate!=null)
	var saved_cooldown: Variant=value.get("cooldown",0.0)
	if not (saved_cooldown is int or saved_cooldown is float) or not is_finite(float(saved_cooldown)) or saved_cooldown<0 or saved_cooldown>GLOBAL_COPY_INTERVAL:return false
	lake_cooldown=float(saved_cooldown)
	var saved_sources: Variant=value.get("source_cooldowns",{})
	if not saved_sources is Dictionary:return false
	source_cooldowns.clear()
	for id in saved_sources:
		var rem: Variant=saved_sources[id]
		if not is_instance_valid(view.entities.get_entity(id)) or not (rem is float or rem is int) or not is_finite(float(rem)) or rem<=0 or rem>COPY_INTERVAL:return false
		source_cooldowns[id]=float(rem)
	copy_serial=int(value.serial)
	for id in view.entities.list_ids():
		if id.begins_with(COPY_PREFIX) and (not id.trim_prefix(COPY_PREFIX).is_valid_int() or int(id.trim_prefix(COPY_PREFIX))>copy_serial):return false
	if _live_ordinary_copies()>MAX_COPY:return false
	touching.clear()
	var saved_elapsed: Variant=value.get("wet_elapsed",{})
	if not saved_elapsed is Dictionary:return false
	var revision: Variant=value.get("shore_revision",1)
	if not (revision is int or revision is float) or float(revision) not in [1.0,2.0]:return false
	var seen_wet: Dictionary={}
	for id in value.wet:
		var b: Body=view.entities.get_entity(id)
		if not is_instance_valid(b) or seen_wet.has(id):return false
		var legacy: bool=int(revision)==1 and Geometry.BANK.has_point(b.position) and absf(Geometry.sampled_shore_y(b.position.x)-b.position.y)<=14.0
		if not Geometry.wet(b.position) and not legacy:return false
		seen_wet[id]=true
		var elapsed: Variant=saved_elapsed.get(id,0.0)
		if not (elapsed is int or elapsed is float) or not is_finite(float(elapsed)) or elapsed<0 or elapsed>COPY_INTERVAL:return false
		if Geometry.wet(b.position):touching[id]=float(elapsed)
	if not saved_elapsed.keys().all(func(id):return seen_wet.has(id)):return false
	birth_egress.clear()
	var births: Variant=value.get("birth_egress",{})
	if not births is Dictionary:return false
	for id in births:
		var body: Body=view.entities.get_entity(id)
		var state: Variant=births[id]
		if not is_instance_valid(body) or not (is_clone_id(id) or id.begins_with(COPY_PREFIX)) or not body.record.category in ["player","fox","turtle","emot"] or not state is Dictionary:return false
		var age: Variant=state.get("age")
		var aim: Variant=state.get("exit")
		if not (age is int or age is float) or not is_finite(float(age)) or age<0 or age>RISE_SECONDS or not aim is Array or aim.size()!=2:return false
		if not aim.all(func(n):return (n is int or n is float) and is_finite(float(n))):return false
		var goal:=Vector2(aim[0],aim[1])
		if not Geometry.supports(goal) or Geometry.water_touch(goal):return false
		if _birth_approach(body):
			birth_egress[id]={"age":float(age),"exit":[goal.x,goal.y]}
			touching.erase(id)
			body.set_meta(&"meadow_lake_birth_drive",Vector2.ZERO)
	surface_contacts.clear()
	hero_art[view.ENTITY_ID]=view.moon
	for id in view.entities.list_ids():
		var b: Body=view.entities.get_entity(id)
		if b.record.category=="player" and id!=view.ENTITY_ID:
			if not is_clone_id(id):return false
			if not hero_art.has(id):mount_hero(b)
	var largest:=0
	var clone_count:=0
	for id in hero_art:
		if is_clone_id(id):
			largest=maxi(largest,clone_number(id))
			clone_count+=1
	if clone_count>MAX_LUNA_COPIES:return false
	var saved_serial: Variant=value.get("clone_serial",largest)
	if not (saved_serial is int or saved_serial is float) or not is_finite(float(saved_serial)) or int(saved_serial)!=float(saved_serial) or saved_serial<largest or saved_serial>MAX_SERIAL:return false
	clone_serial=int(saved_serial)
	var first: Variant=value.get("first_clone_seen",clone_serial>0)
	if not first is bool or (clone_serial>0 and not first):return false
	first_clone_seen=first
	var acts: Variant=value.get("clone_acts",{})
	if not acts is Dictionary:return false
	clone_acts.clear()
	for id in acts:
		var b: Body=view.entities.get_entity(id)
		var act: Variant=acts[id]
		if not is_clone_id(id) or not is_instance_valid(b) or not act is Dictionary or not act.get("kind") in ["FIRST","CURIOUS","FLEE"] or not act.get("phase") in ["SURPRISE","WATCH","IMITATE","FLEE","ROAM","LOOK","HESITATE"]:return false
		for k in ["age","sample"]:
			if not (act.get(k) is float or act.get(k) is int) or not is_finite(float(act[k])) or float(act[k]) < -10.0 or float(act[k])>100000.0:return false
		if not act.get("goal") is Array or act.goal.size()!=2 or not act.goal.all(func(n):return (n is float or n is int) and is_finite(float(n)) and absf(float(n))<10000):return false
		var migrated:=_new_clone_act(b,act.kind)
		for k in ["turn","until","linger","pace"]:
			var n: Variant=act.get(k,migrated[k])
			if not (n is float or n is int) or not is_finite(float(n)) or n<0 or n>100000.0:return false
			if k=="pace" and (n<.3 or n>1.0):return false
			if k=="turn" and int(n)!=float(n):return false
		var face: Variant=act.get("face",migrated.face)
		if not face is Array or face.size()!=2 or not face.all(func(n):return (n is int or n is float) and is_finite(float(n)) and absf(float(n))<=1.0):return false
		migrated.merge(act,true)
		clone_acts[id]=migrated
	if not value.get("sight",{}) is Dictionary:return false
	for id in value.get("sight",{}):
		var b: Body=view.entities.get_entity(id)
		if not hero_art.has(id) or not is_instance_valid(b) or not value.sight[id] is bool or not b.set_parameter("see_invisible",value.sight[id]):return false
	if not select_body(value.active_body,value.dual,true):return false
	dual=_controlled_count()>1
	if inside():update_camera()
	_refresh_wands()
	return true
