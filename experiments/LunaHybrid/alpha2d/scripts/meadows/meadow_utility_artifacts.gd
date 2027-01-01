extends Node
## Thin alpha adapters. Progress, secret reveals and time rewind remain separate.
const Bestiary = preload("res://alpha2d/ui/meadows_slice/meadow_bestiary_panel.gd")
const PortalPair = preload("res://alpha2d/scripts/meadows/meadow_portal_pair.gd")
const Stamp = preload("res://alpha2d/ui/meadows_slice/meadow_stamp_picker.gd")
const Mountain = preload("res://alpha2d/scripts/skeleton/mountain_layout.gd")
const GRAVITY_LABELS := ["Обычная","Слабее","Едва тянет","Сильнее","Невесомость","Перегрузка"]
const PullFX = preload("res://alpha2d/scripts/meadows/meadow_pull_fx.gd")
const Body = preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const MotionRewind = preload("res://alpha2d/scripts/meadows/meadow_motion_rewind.gd")
const Glass = preload("res://alpha2d/ui/meadows_slice/meadow_hourglass_panel.gd")
const Scanner = preload("res://alpha2d/ui/meadows_slice/meadow_scanner_panel.gd")
const Tama = preload("res://alpha2d/ui/meadows_slice/meadow_tamagotchi_shell.gd")
const CatalogSummon = preload("res://alpha2d/scripts/meadows/meadow_catalog_summon.gd")
const Catalog = preload("res://alpha2d/ui/meadows_slice/meadow_ori_catalog_panel.gd")
const TamaCreation = preload("res://alpha2d/ui/meadows_slice/meadow_tama_creation.gd")
# The handheld keeps the previous care screen, without the old decay or
# world penalties. These values belong to the creature, not to the tool slot.
const TAMA_CARE := &"handheld_care"
const TAMA_CARED := &"handheld_cared_pet"
const TAMA_FEED_HEAL := 10
const TAMA_WASH_ENERGY := .15
const TAMA_SLEEP_ENERGY := .55
const TAMA_PLAY_MOOD := .30
const ToolColors = preload("res://alpha2d/scripts/meadows/meadow_tool_colors.gd")
const CapsuleArt = preload("res://alpha2d/scripts/meadows/leia_capsule_art.gd")
const Capsule = preload("res://alpha2d/scripts/meadows/meadow_leia_capsule.gd")
const CareModel = preload("res://alpha2d/scripts/skeleton/tamagotchi_care_2d.gd")
const Brewing = preload("res://alpha2d/scripts/meadows/meadow_mia_brewing.gd")
const Lab = preload("res://alpha2d/ui/meadows_slice/meadow_mia_lab_panel.gd")
const Recipes = preload("res://alpha2d/scripts/runtime2d/alchemy_recipes_2d.gd")
const Vial = preload("res://alpha2d/assets/meadows_slice/ui/inventory/items/potion.webp")
const Tools = preload("res://alpha2d/scripts/meadows/meadow_tool_showcase.gd")
const Icons = preload("res://alpha2d/scripts/meadows/yuki_icons.gd")
var view: Node
var clock_panel := Glass.new()
const RadialValue = preload("res://alpha2d/ui/meadows_slice/meadow_radial_value.gd")
var hourglass_dragging := false
var _hourglass_edge := 0
var scanner_panel := Scanner.new()
const ModuleBank = preload("res://alpha2d/scripts/meadows/meadow_ability_bank.gd")
var module_bank: ModuleBank
const ScannerSession = preload("res://alpha2d/scripts/meadows/meadow_scanner_session.gd")
var scanner_session: ScannerSession
var tama_shell := Tama.new()
var tama_creation := TamaCreation.new()
var capsule := Capsule.new()
var tool_colors := ToolColors.new()
var catalog_panel := Catalog.new()
var summons := CatalogSummon.new()
var _catalog_open := false
var _catalog_hud_visible := true
var lab_panel := Lab.new()
var brewing := Brewing.new()
var _lab_open := false
var _lab_hud_visible := true
var stamp_panel := Stamp.new()
const RealityStamp = preload("res://alpha2d/scripts/meadows/meadow_reality_stamp.gd")
var reality_stamp: RealityStamp
var _stamp_open := false
var _scanner_open := false
var _stamp_hud_visible := true
var field_guide := Bestiary.new()
var portals := PortalPair.new()
var _encountered := {}
var _tama_open := false
var _tama_hud_visible := true
var _tama_review_care: CareModel
var _tama_review_health := 0
const Antimemetic = preload("res://alpha2d/scripts/meadows/meadow_antimemetic.gd")
var antimemetic := Antimemetic.new()
var rewind_motion := MotionRewind.new()
var time_forward:=preload("res://alpha2d/scripts/meadows/meadow_time_forward.gd").new()
var time_direction:="REWIND"
var _locked_zoom := 0.0
var camera_locked := false:
	set(value):
		camera_locked = value
		if not value:_locked_zoom = 0.0
var camera_target := ""
# Only restore autonomy that the camera itself changed. Explicit multi-body
# assignments remain independent of observation.
var camera_released_luna := false

func _camera_candidate(id:String)->Body:
	var body:=view.entities.get_entity(id) as Body
	if not is_instance_valid(body) or body==view.actor or body.stowed or body.is_queued_for_deletion() or not body.get_parameter("alive") or not view._hack_body_visible(body):return null
	if body.get_world_location_id()!=view.actor.get_world_location_id():return null
	return body

func camera_choices()->Array:
	var choices:Array=[{"name":"Луна","value":""}]
	for id:String in view.entities.list_ids():
		var body:=_camera_candidate(id)
		if body==null:continue
		if id!=camera_target and not view.external_camera_observes(Rect2(body.position-Vector2.ONE*body.foot_radius(),Vector2.ONE*body.foot_radius()*2.),body.motion.elevation):continue
		choices.append({"name":body.record.display_name+" · "+id,"value":id})
	return choices

func _restore_camera_control()->void:
	if camera_released_luna and is_instance_valid(view.actor):
		view.actor.set_parameter("ai_enabled",false)
	camera_released_luna=false

func _reconcile_camera_control()->void:
	if camera_locked or camera_target.is_empty():
		_restore_camera_control()
		return
	if camera_released_luna or not view.actor.accepts_player_input():return
	for id:String in view.entities.list_ids():
		var body:=view.entities.get_entity(id) as Body
		if is_instance_valid(body) and body!=view.actor and body.accepts_player_input():return
	camera_released_luna=view.actor.set_parameter("ai_enabled",true)
	view.actor.direction=Vector2.ZERO

func camera_subject()->Body:
	if camera_target.is_empty():return view.actor
	var body:=_camera_candidate(camera_target)
	if body==null:
		camera_target=""
		_restore_camera_control()
		return view.actor
	return body

func configure_camera(mode:Variant,target:Variant)->bool:
	if not mode is String or mode not in ["FOLLOW","LOCKED"] or not target is String:return false
	if not camera_choices().any(func(choice):return choice.value==target):return false
	if mode=="LOCKED" and not camera_locked:
		view.cam.force_update_scroll()
		view.cam.position=view.cam.get_screen_center_position()
		view._clear_fox_tremor()
	camera_locked=mode=="LOCKED"
	camera_target=target
	_reconcile_camera_control()
	if is_instance_valid(view.meta_host):view.meta_host.invalidate_frame_crossing()
	view._update_camera()
	view.cam.reset_smoothing()
	return true

func clear_camera_target()->void:
	camera_target=""
	_restore_camera_control()

# Preserve the four existing save indices. Extremes require crossing the rail.
const FIELD_STRENGTHS := [1.0, 0.5, 0.25, 1.5, 0.0, 5.0]
const GravityFall = preload("res://alpha2d/scripts/meadows/meadow_knockdown.gd")
var gravity_index := 0
var compass_dragging := false
var _compass_start := 0
# Mutually exclusive physical categories; the current player's body has
# priority, awakened objects follow their actual living state.
const GRAVITY_GROUPS := {"AFFECTS_LUNA":true,"AFFECTS_CREATURES":true,"AFFECTS_OBJECTS":true}
var gravity_groups:Dictionary=GRAVITY_GROUPS.duplicate()

static func valid_gravity_groups(value:Variant)->bool:
	if not value is Dictionary or value.size()!=GRAVITY_GROUPS.size():return false
	for key in GRAVITY_GROUPS:
		if not value.get(key) is bool:return false
	return true

func gravity_for(group:String,point:=Vector2.INF,height:=0.)->float:
	if not gravity_groups.get(group,false):return 1.
	if view.rift.compass_field(point,height):
		return view.rift.compass_multiplier()
	return float(FIELD_STRENGTHS[gravity_index]) if view.tool_is_carried("compass") else 1.

func gravity_group(body:AlphaSkeletonElevationBody2D)->String:
	if body==view.actor:return "AFFECTS_LUNA"
	if body is Body and bool(body.get_parameter("alive")):return "AFFECTS_CREATURES"
	return "AFFECTS_OBJECTS"
var compass_feedback := 0.0
var camera_change := 0.0
const DEFAULT_REVERSE_THRESHOLD:=3.0
var reverse_pull_threshold:=DEFAULT_REVERSE_THRESHOLD
var _pull_cooldown := 0.0
# The hold is a transient input lease, never another entity or stored tool.
var _pull_body: Body
var _pull_actor: Body
var _pull_room := ""
var _pull_reverse := false
var _pull_pointer := Vector2.ZERO
var _pull_age := 0.0
var _pull_fx_timer := 0.0
var _scanner_hud_visible := true
var _qa_preview := ""


func setup(owner: Node, overlay: CanvasLayer) -> void:
	view = owner
	time_forward.setup(view)
	add_child(antimemetic)
	antimemetic.setup(view)
	tool_colors.load_preferences()
	module_bank = ModuleBank.new(view.entities, view.commands)
	scanner_session = ScannerSession.new(module_bank, scanner_panel, view.actor.entity_id)
	reality_stamp = RealityStamp.new(view,module_bank)
	add_child(summons)
	summons.view = view
	summons.bank = module_bank
	capsule.view = view
	add_child(capsule)
	overlay.add_child(clock_panel)
	overlay.add_child(scanner_panel)
	overlay.add_child(tama_shell)
	overlay.add_child(tama_creation)
	overlay.add_child(catalog_panel)
	overlay.add_child(lab_panel)
	add_child(brewing)
	brewing.panel = lab_panel
	brewing.view = view
	brewing.prepared.connect(_dismiss_lab)
	overlay.add_child(stamp_panel)
	overlay.add_child(field_guide)
	view.layer.add_child(portals)
	portals.setup(view)
	stamp_panel.dismissed.connect(_dismiss_stamp)
	stamp_panel.template_requested.connect(_load_stamp)
	stamp_panel.return_requested.connect(_unload_stamp)
	tama_shell.care_requested.connect(_tama_action)
	tama_shell.color_chosen.connect(_tama_choose_color)
	catalog_panel.dismissed.connect(_dismiss_catalog)
	catalog_panel.summon_requested.connect(_summon_from_catalog)
	lab_panel.dismissed.connect(_dismiss_lab)
	lab_panel.recipe_changed.connect(_refresh_lab)
	lab_panel.brew_requested.connect(_brew_lab)
	clock_panel.pace_requested.connect(_pick_pace)
	view.world_clock.mode_changed.connect(clock_panel.set_pace)
	scanner_panel.canceled.connect(_dismiss_scanner)
	tama_shell.dismissed.connect(_dismiss_tama)
	tama_creation.dismissed.connect(_close_preview)
	var switches := OS.get_cmdline_user_args()
	if "--qa-awaken-sight" in switches and view.developer_demo:
		antimemetic.awaken_sight_from_toffi.call_deferred()
	if "--qa-scanner-ui" in switches and view.developer_demo:
		_open_scanner_review.call_deferred()
	elif "--qa-tamagotchi-create" in switches:
		preview.call_deferred("tamagotchi_create")
	elif "--qa-tamagotchi-ui" in switches:
		preview.call_deferred("tamagotchi")
	elif "--qa-catalog-ui" in switches:
		preview.call_deferred("catalog")
	elif "--qa-lab-ui" in switches:
		preview.call_deferred("lab")
	elif "--qa-stamp-ui" in switches:
		preview.call_deferred("stamp")


func has_window() -> bool:
	return _stamp_open or _scanner_open or _tama_open or clock_panel.visible or field_guide.visible or _catalog_open or _lab_open or not _qa_preview.is_empty()


func route(event: InputEvent) -> bool:
	if _route_compass(event):
		view.get_viewport().set_input_as_handled()
		return true
	if route_hourglass(event):return true
	if not has_window():
		return false
	if event is InputEventKey and event.pressed and not event.echo \
			and view._event_key(event) in [KEY_ESCAPE,KEY_ENTER,KEY_KP_ENTER]:
		if _tama_open:
			if view._event_key(event) != KEY_ESCAPE or not tama_shell.close_palette():
				_dismiss_tama()
		elif _stamp_open: _dismiss_stamp()
		elif _scanner_open: _dismiss_scanner()
		elif not _qa_preview.is_empty(): _close_preview()
		elif _catalog_open:
			var escape: bool = view._event_key(event) == KEY_ESCAPE
			if not escape and catalog_panel._search.has_focus():
				catalog_panel._search.release_focus()
			elif escape and catalog_panel.return_to_deck():
				pass
			elif not escape and catalog_panel.open_record():
				pass
			else:
				_dismiss_catalog()
		elif _lab_open: _dismiss_lab()
		elif field_guide.visible: field_guide.hide()
		else: clock_panel.hide()
		view.get_viewport().set_input_as_handled()
	return true # UI still receives mouse input. No fall-through to spells, drag or TAB.


func open_hourglass() -> bool:
	# The real circular slider is in the HUD; no redundant standard window.
	return view.hud.hourglass_arc_visible() and view._can_use_scene_controls(true)


func cancel_hourglass_drag() -> void:
	hourglass_dragging=false
	_hourglass_edge=0
	if is_instance_valid(view): view.hud.queue_redraw()


func _hourglass_allowed() -> bool:
	return view.hud.hourglass_arc_visible() and view._can_use_scene_controls(true) \
		and view._drag_id.is_empty() and not view.get_tree().paused \
		and (not is_instance_valid(view.notebook) or not view.notebook.has_focus_mode()) \
		and (not is_instance_valid(view.remote) or not view.remote.has_focus_mode())


func _set_hourglass_position(point:Vector2, allow_secret:bool) -> void:
	var fraction:float=view.hud.hourglass_arc_fraction(point)
	var overshoot:int=view.hud.hourglass_overpull(point)
	# A secret requires a captured drag that first reaches the appropriate
	# ordinary endpoint, then deliberately exceeds its elastic travel.
	if overshoot!=0 and _hourglass_edge==overshoot and allow_secret:
		if overshoot<0:view.world_clock.set_pace_scale(0.0)
		else:view.world_clock.enter_superposition()
	elif overshoot==0 or view.hud.hourglass_secret_side()!=overshoot:
		var value:=RadialValue.speed_from_fraction(fraction,view.world_clock.MAX_PACE_SCALE)
		view.world_clock.set_pace_scale(roundf(value*100.0)/100.0)
		# Do not arm an endpoint merely by jumping the cursor far off the track.
		if overshoot==0:
			_hourglass_edge=-1 if fraction<=.025 else (1 if fraction>=.975 else 0)
	view.hud.queue_redraw()


func committed_gravity_index() -> int:
	return _compass_start if compass_dragging else gravity_index


func cancel_compass_drag() -> void:
	if not compass_dragging:return
	gravity_index = _compass_start
	compass_dragging = false


func _route_compass(event:InputEvent) -> bool:
	var pinned:bool = gravity_index == 5 and GravityFall.active(view.actor)
	if has_window() or view.get_tree().paused or not view.pause_world.mode.is_empty() or view.hud.map_large or view.hud.wheel_open or view.hud.catalog_open or view.hud.surveying or not view._drag_id.is_empty() or not view.tool_is_carried("compass"):
		cancel_compass_drag()
		return false
	if (is_instance_valid(view.notebook) and view.notebook.has_focus_mode()) or (is_instance_valid(view.remote) and view.remote.has_focus_mode()):
		cancel_compass_drag()
		return false
	if pinned and event is InputEventKey and event.pressed and not event.echo and view._event_key(event)==preload("res://alpha2d/ui/meadows_slice/meadow_controls.gd").ITEM:
		gravity_index = 0
		compass_dragging = false
		return true
	if view._selected_pocket():
		cancel_compass_drag()
		return false
	if view.hud.active_tool()!="compass" or (not compass_dragging and not pinned and not view._can_use_scene_controls(true)):
		cancel_compass_drag()
		return false
	if compass_dragging:
		# Stay captured while Luna gets up from overload. Only a real LMB
		# release commits the preview, even if focus changed outside F6.
		if event is InputEventKey and event.pressed and view._event_key(event)==KEY_ESCAPE:
			cancel_compass_drag()
			return true
		if event is InputEventMouseMotion and not (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
			cancel_compass_drag()
			return false
		if event is InputEventMouseButton:
			if event.button_index!=MOUSE_BUTTON_LEFT:return true
			if event.canceled:
				cancel_compass_drag()
				return true
	if not (event is InputEventMouseButton or event is InputEventMouseMotion):return false
	var local:Vector2 = (event.position-view.hud.tool_center())/view.hud.compass_scale()
	var offset:float = local.y-view.hud.COMPASS_CENTER.y
	if not compass_dragging:
		if not (event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT):return false
		if absf(local.x-view.hud.COMPASS_CENTER.x)>18.0 or absf(offset)>66.0:return false
		_compass_start = gravity_index
		compass_dragging = true
		view.click_walk.cancel()
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
		compass_dragging = false
	if offset < -56.0:gravity_index = 4
	elif offset > 56.0:gravity_index = 5
	elif offset < -30.0:gravity_index = 2
	elif offset < -10.0:gravity_index = 1
	elif offset > 20.0:gravity_index = 3
	else:gravity_index = 0
	return true


func route_hourglass(event:InputEvent) -> bool:
	if hourglass_dragging:
		if not _hourglass_allowed():
			cancel_hourglass_drag()
			return false
		if event is InputEventMouseMotion:
			if not (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
				cancel_hourglass_drag()
				return false
			_set_hourglass_position(event.position,true)
			view.get_viewport().set_input_as_handled()
			return true
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
			if not event.canceled:
				_set_hourglass_position(event.position,true)
			cancel_hourglass_drag()
			view.get_viewport().set_input_as_handled()
			return true
		if event is InputEventKey and event.pressed and not event.echo and view._event_key(event)==KEY_ESCAPE:
			cancel_hourglass_drag()
			view.get_viewport().set_input_as_handled()
			return true
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		if _hourglass_allowed() and view.hud.hourglass_arc_hit(event.position):
			view.fire.cancel_windup()
			hourglass_dragging=true
			_hourglass_edge=view.hud.hourglass_secret_side()
			_set_hourglass_position(event.position,false)
			view.get_viewport().set_input_as_handled()
			return true
	return false


func _pick_pace(mode: String) -> void:
	if clock_panel.visible and view.hud.active_tool() == "hourglass" and view.tool_is_carried("hourglass"):
		view.world_clock.set_mode(mode)
	clock_panel.set_pace(view.world_clock.mode)


func preferred_zoom() -> float:
	return _locked_zoom if _locked_zoom>0.0 else view.cam.zoom.x


func fit_locked_meadow(saved_zoom := 0.0) -> void:
	# Remember the actual shot, not the temporary crop required by a bigger
	# viewport. Other regions have their own framing and camera limits.
	if not camera_locked or view.cam.limit_top!=view.CAMERA_ART.position.y or view.cam.limit_left!=view.CAMERA_ART.position.x:
		return
	_locked_zoom = saved_zoom if saved_zoom>0.0 else preferred_zoom()
	var minimum: Vector2 = view.get_viewport_rect().size / Vector2(view.CAMERA_ART.size)
	view.cam.zoom = Vector2.ONE * maxf(_locked_zoom,maxf(minimum.x,minimum.y))


func resize() -> void:
	fit_locked_meadow()
	if clock_panel.visible:
		clock_panel.place_near(view.hud.tool_center(),view.get_viewport_rect().size)


func physics_tick(dt: float) -> void:
	compass_feedback = maxf(0.0,compass_feedback-dt)
	_pull_cooldown = maxf(0.0,_pull_cooldown-dt)
	camera_change = maxf(0.0,camera_change-dt)
	if view.qa_legacy_rewind_motion:rewind_motion.tick(view,dt,not view.actor.stowed and view.tool_is_carried("time-button"))
	reality_stamp.tick(maxf(0.0,view.world_clock.sim_delta(dt)))
	var pace:float=view.world_clock.scale()
	antimemetic.tick_dinosaurs(view.world_clock.sim_delta(dt))
	var luna_pace:float=view.world_clock.luna_scale()
	# An active corrupted field is the ONLY spatial variation of compass
	# gravity. Ordinary gravity is one global choice and three groups.
	# Snapshot that choice once, but preserve per-body field tests when
	# the actual corrupted compass is live (held or physically dropped).
	var field_active:bool=view.rift.compass_field()
	var ordinary_gravity:float=float(FIELD_STRENGTHS[gravity_index]) if view.tool_is_carried("compass") else 1.
	for candidate:Node in view.entities.live_entities_in_order():
		var body:=candidate as AlphaSkeletonElevationBody2D
		if body != null:
			body.world_motion_scale=luna_pace if body==view.actor else pace
			if field_active:
				body.world_gravity_multiplier=gravity_for(gravity_group(body),body.position,body.motion.elevation)
			elif ordinary_gravity==1.:
				body.world_gravity_multiplier=1.
			else:
				body.world_gravity_multiplier=ordinary_gravity if gravity_groups.get(gravity_group(body),false) else 1.
			# The compass setting may be changed in STOP, but its physical
			# knockdown belongs to the body's own advancing clock. Starting
			# a stagger at zero time locks Luna out of the tool wheel with
			# no way to resume the Hourglass, even after resetting gravity.
			if body.world_motion_scale>0.0 and body.world_gravity_multiplier >= 5.0 and body.motion.grounded and body is Body and body.magic_stasis_remaining<=0. and gravity_group(body)!="AFFECTS_OBJECTS":
				if GravityFall.active(body):
					GravityFall.prolong(body,GravityFall.RISE + .12)
				else:
					GravityFall.start(body,1.0,GravityFall.FALL_END + GravityFall.RISE)
	_tick_pull(dt)


func open_field_guide() -> bool:
	if view.hud.active_tool() != "bestiary" or not view.tool_is_carried("bestiary") \
			or not view._can_use_scene_controls() or has_window():
		return false
	view.fire.cancel_windup()
	view.apply_player_input(Vector2.ZERO)
	view._cancel_bag_drag()
	_observe_fauna()
	field_guide.present(_encountered.values(),false)
	return true


func open_lab() -> bool:
	if not brewing.held() or not view._can_use_scene_controls() or has_window():
		return false
	view.fire.cancel_windup()
	view.apply_player_input(Vector2.ZERO)
	if not view.pause_world.begin(view.Pause.EDITOR,view.layer,view.actor):
		return false
	view._cancel_bag_drag()
	_lab_open = true
	_lab_hud_visible=view.hud.visible
	view.hud.hide()
	brewing.present()
	return true


func _refresh_lab(elements: Array[String]) -> void:
	if _lab_open: brewing.refresh(elements)
	else: _preview_lab_recipe(elements)


func _brew_lab(elements: Array[String]) -> void:
	if _lab_open: brewing.request(elements)


func _dismiss_lab() -> void:
	if not _lab_open:
		_close_preview()
		return
	_lab_open = false
	brewing.cancel()
	view.hud.visible=_lab_hud_visible
	lab_panel.hide()
	view.pause_world.finish()


func recipe_brewed(id: String) -> bool:
	return brewing.learned.has(id)


func open_catalog() -> bool:
	if not summons.held() or is_instance_valid(summons.pending) or not view._can_use_scene_controls() or has_window():
		return false
	view.fire.cancel_windup()
	view.apply_player_input(Vector2.ZERO)
	_observe_fauna()
	if not view.pause_world.begin(view.Pause.EDITOR,view.layer,view.actor):
		return false
	view._cancel_bag_drag()
	_catalog_open = true
	_catalog_hud_visible = view.hud.visible
	view.hud.hide()
	catalog_panel.present(summons.forms(_encountered),_catalog_bank_rows(),summons.allowed())
	return true


func _dismiss_catalog() -> void:
	if _catalog_open:
		_catalog_open = false
		view.hud.visible = _catalog_hud_visible
		catalog_panel.hide()
		view.pause_world.finish()
	else:
		_close_preview()


func _catalog_bank_rows() -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var stock: Dictionary = view.ability_owner().record.get_component("ABILITY_BANK").get("instances",{})
	for token: String in stock:
		var module: Dictionary = stock[token]
		var ability: String = module.ability_id
		if not ScannerSession.Properties.ROWS.has(ability):
			continue
		var copy: Array = ScannerSession.Properties.ROWS[ability]
		rows.append({"id":token,"ability_id":ability,"label":copy[0],"description":copy[1],
			"icon":ScannerSession.Properties.icon(ability),
			"available":module.enabled and not module.protected and module_bank.Runtime.supports(ability)})
	return rows


func _summon_from_catalog(kind: String,color: String,tokens: Array[String],settings: Dictionary = {}) -> void:
	if not _catalog_open or not summons.allowed():
		return
	if module_bank.catalog_selection(view.ENTITY_ID,tokens).size() != tokens.size():
		catalog_panel.set_hint("Свойство недоступно")
		return
	var forms := summons.forms(_encountered)
	var index := forms.find_custom(func(form): return form.get("id") == kind)
	if index < 0: return
	var point := summons.find_support(float(settings.get("size",forms[index].get("default_size",1.0))))
	if point.is_finite() and summons.begin(forms[index],color,point,settings,tokens):
		_dismiss_catalog()
	else:
		catalog_panel.set_hint("Здесь тесно")


func _observe_fauna() -> void:
	if view.actor.stowed or not view.observer.luna_eyes_open:
		return
	if not is_instance_valid(view.actor) or view.hud.map_large or view.hud.catalog_open 			or field_guide.visible or _catalog_open or _lab_open or not _qa_preview.is_empty() or view.editor.visible:
		return
	var from := Vector3(view.actor.position.x,view.actor.position.y,view.actor.motion.elevation+30.0)
	for id: String in view.entities.list_ids():
		var body := view.entities.get_entity(id) as Body
		if body == null or body.stowed or not body.is_visible_in_tree() or not body.get_parameter("alive") \
				or body.get_world_location_id() != view.actor.get_world_location_id():
			continue
		var kind: String = body.record.category
		if kind not in ["fox","turtle","cat","deerfox","emot"] or not view.species_available(kind) or _encountered.has(kind):
			continue # No entries are inferred from the art bank.
		var art: Sprite2D = view._visual_for_target(id)
		if art == null or art.texture == null or not art.is_visible_in_tree() \
				or not view.get_viewport_rect().has_point((art.get_global_transform_with_canvas()*art.get_rect()).get_center()):
			continue
		var sight := Vector3(body.position.x,body.position.y,body.motion.elevation+16.0)
		if not Body.segment_clears_walls(from,sight,view._walls):
			continue
		_encountered[kind] = {"id":kind,"label":body.record.display_name,"encountered":true,
			"icon":Icons.species(kind),"portrait":art.texture,
			"description":{"fox":"На прогулке часто останавливается принюхаться.",
				"turtle":"Неторопливо обходит поляну и отдыхает у берега.",
				"deerfox":"Редкий зверёк Больших Лугов, связанный со звёздами.","emot":"Эфирное существо. Оно всегда здесь, даже когда его невозможно увидеть."}.get(kind,""),
			"traits":["Звёздный мост"] if kind == "deerfox" else []}


func place_portal(screen: Vector2, slot: int) -> bool:
	if not portals._aim_active() or not view.hud.hit(screen).is_empty():
		return false
	if portals.place_at_screen(screen,slot):
		var aim:Vector2=(view.get_viewport().get_canvas_transform().affine_inverse()*screen)-view.actor.position
		view.face_tool_target(view.actor.position+aim)
		view.show_tool_use_pose("portal-gun",aim)
	return true


func clear_portals() -> bool:
	if view.hud.active_tool() != "portal-gun" or not view.tool_is_carried("portal-gun") \
			or not view._can_use_scene_controls(true) or has_window() or view.hud.bag_open:
		return false
	portals.clear_pair()
	return true


func cycle_compass() -> bool:
	if view.hud.active_tool() != "compass" or not view.tool_is_carried("compass") \
			or not view._can_use_scene_controls(true) or has_window():
		return false
	var changed:=_cycle_compass_effect()
	if changed:view.show_tool_use_pose("compass")
	return changed

func corrupt_compass(source:Dictionary,choice:int)->bool:
	if source.get("id")!="compass" or not view.rift.source_live(source) or choice<0 or choice>=Mountain.STRENGTHS.size() or choice==gravity_index:return false
	compass_dragging=false
	gravity_index=choice
	compass_feedback=1.25
	return true

func _cycle_compass_effect()->bool:
	cancel_compass_drag()
	gravity_index = 0 if gravity_index>=4 else (gravity_index+1) % Mountain.STRENGTHS.size()
	compass_feedback = 1.25
	return true


func compass_caption() -> String:
	return GRAVITY_LABELS[gravity_index]


func toggle_camera() -> bool:
	if view.hud.active_tool() != "camera" or not view.tool_is_carried("camera") \
			or not view._can_use_scene_controls() or has_window():
		return false
	var changed:=_toggle_camera_effect()
	if changed:view.show_tool_use_pose("camera")
	return changed

func corrupt_camera(source:Dictionary)->bool:
	return source.get("id")=="camera" and view.rift.source_live(source) and _toggle_camera_effect()

func _toggle_camera_effect()->bool:
	camera_locked = not camera_locked
	_reconcile_camera_control()
	if is_instance_valid(view.meta_host):view.meta_host.invalidate_frame_crossing()
	camera_change = .36
	if camera_locked:
		view._clear_fox_tremor()
		view.cam.force_update_scroll()
		view.cam.position = view.cam.get_screen_center_position()
	else:
		view._update_camera()
	view.cam.reset_smoothing()
	return true


func return_camera() -> void:
	clear_camera_target()
	if is_instance_valid(view.meta_host):view.meta_host.invalidate_frame_crossing()
	camera_locked = false
	camera_change = 0.0
	view._update_camera()
	view.cam.reset_smoothing()


func set_reverse_pull_threshold(value:Variant)->bool:
	if not (value is int or value is float) or not is_finite(float(value)) or float(value)<0.0 or float(value)>10.0:return false
	reverse_pull_threshold=float(value)
	return true


func _pull_target(screen:Vector2,actor:Body)->Body:
	# Gravity acts on actual visible world bodies, independently of bag access.
	var closest:Body
	var best:=INF
	for id:String in view.entities.list_ids():
		var body:=view.entities.get_entity(id) as Body
		if not view._hack_body_visible(body) or body.get_world_location_id()!=actor.get_world_location_id():continue
		var art:Sprite2D=view._visual_for_target(id)
		if not is_instance_valid(art) or not art.is_visible_in_tree() or art.texture==null:continue
		var rect:Rect2=art.get_global_transform_with_canvas()*preload("res://alpha2d/scripts/meadows/meadow_ability_sockets.gd").visible_bounds(art)
		if not rect.has_point(screen):continue
		var distance:=screen.distance_squared_to(rect.get_center())
		if distance<best:
			best=distance
			closest=body
	return closest


var _pull_key_latched := false

func pull_held() -> bool:
	return is_instance_valid(_pull_body)


func cancel_pull() -> void:
	_pull_key_latched = false
	_pull_body = null
	_pull_actor = null
	_pull_room = ""
	_pull_age = 0.0
	_pull_fx_timer = 0.0


# Losing the physical pointer capture is not the same as toggling the
# intentional keyboard latch. Full modal/focus loss still cancels both.
func cancel_pointer_pull() -> void:
	if not _pull_key_latched:cancel_pull()


func pull_pointer(event: InputEvent) -> bool:
	if not pull_held(): return false
	if event is InputEventMouseMotion:
		# A release outside the viewport may never deliver a button event.
		if not _pull_key_latched and not (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
			cancel_pull()
			return false
		_pull_pointer = event.position
	elif not _pull_key_latched and event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		cancel_pull()
		return true
	elif not _pull_key_latched and event is InputEventMouseButton and event.pressed:
		cancel_pull()
	return false


func toggle_pull(screen: Vector2) -> bool:
	if pull_held():
		cancel_pull()
		return true
	return pull_item(screen,true,true)


func _pullable(body: Body, actor: Body) -> bool:
	return view._hack_body_visible(body) and not body.is_queued_for_deletion() \
		and view.entities.get_entity(body.entity_id) == body \
		and not body.is_attached() and not body.has_passenger() and not body.vortex_captured \
		and body.magic_stasis_remaining <= 0.0 and body.sink_remaining <= 0.0 and not body.is_alchemically_frozen() \
		and not body.has_meta(&"temporal_discrete") and body.get_world_location_id() == actor.get_world_location_id()


func _pull_line(body: Body, actor: Body) -> bool:
	return Body.segment_clears_walls(Vector3(body.position.x,body.position.y,body.motion.elevation+10.0),
		Vector3(actor.position.x,actor.position.y,actor.motion.elevation+26.0),view._walls)


func reconcile_pull() -> void:
	if not pull_held():
		cancel_pull()
		return
	var actor := view.actor as Body
	if not is_instance_valid(actor) or actor != _pull_actor or actor.get_world_location_id() != _pull_room \
		or view.get_tree().paused or not view._can_use_scene_controls(true) or view.hud.active_tool() != "gravity-gun" \
		or not view.tool_is_carried("gravity-gun") or not view._drag_id.is_empty() \
		or view.hud.catalog_open or view._selected_pocket() or not view.observer.luna_eyes_open \
		or actor.is_attached() or actor.has_passenger() or actor.stowed \
		or view.world_clock.scale() <= 0.0 or view.world_clock.luna_scale() <= 0.0 \
		or not _pull_pointer.is_finite() or not view.get_viewport_rect().has_point(_pull_pointer) \
		or not _pullable(_pull_body,actor) or actor.position.distance_to(_pull_body.position) > 200.0 \
		or absf(actor.motion.elevation-_pull_body.motion.elevation) > 110.0 or not _pull_line(_pull_body,actor):
		cancel_pull()
		return
	var reverse := _pull_body._total_mass()/actor._total_mass() > reverse_pull_threshold
	if reverse != _pull_reverse or (reverse and not _pull_body.motion.grounded):
		cancel_pull()


func _tick_pull(dt: float) -> void:
	reconcile_pull()
	if not pull_held(): return
	_pull_age += dt
	# A quick tap preserves the established impulse. Holding is continuous
	# bounded acceleration, not a reparented body or a repeated click.
	if _pull_age < .14: return
	var body := _pull_body
	var actor := _pull_actor
	var moving := actor if _pull_reverse else body
	var gap := actor.position.distance_to(body.position)
	var min_gap := actor.foot_radius()+body.foot_radius()+8.0
	var goal:Vector2
	var height:float
	if _pull_reverse:
		goal = body.position + body.position.direction_to(actor.position)*minf(gap,min_gap)
		height = body.motion.elevation
		# Clear the lip before reaching a higher support; settle close to
		# the anchor rather than endlessly hovering above its floor.
		if gap>min_gap+12.0 and height>actor.motion.elevation+2.0:
			height+=12.0
	else:
		var world_point:Vector2 = view.layer.to_local(view.get_viewport().get_canvas_transform().affine_inverse()*_pull_pointer)
		var offset := world_point-actor.position+Vector2(0,actor.motion.elevation)
		if offset.length() < .01:offset=actor.position.direction_to(body.position)*min_gap
		if offset.length() < .01:offset=Vector2.RIGHT*min_gap
		goal = actor.position + offset.normalized()*clampf(offset.length(),min_gap,maxf(min_gap,100.0))
		height = actor.motion.elevation+28.0
	# Apply a damped spring through the same physical impulse solver as
	# wind, impacts and portals; collisions, mass and time remain real.
	var accel := ((goal-moving.position)*28.0-moving.velocity*9.0).limit_length(900.0)
	var dz := height-moving.motion.elevation
	var gravity := moving.GRAVITY*moving.gravity_scale*moving.world_gravity_multiplier
	var az := clampf(dz*38.0-moving.motion.vertical_speed*11.0+gravity,-1200.0,1600.0)
	if _pull_reverse and dz <= 2.0 and moving.motion.grounded:az=0.0
	var step := clampf(dt*moving.motion_time_scale(),0.0,.05)
	if step <= 0.0: return
	var mass := moving._total_mass()
	if not moving.apply_impulse(accel*step*mass,az*step*mass):
		cancel_pull()
		return
	_pull_fx_timer-=dt
	if _pull_fx_timer<=0.0:
		_pull_fx_timer=.25
		_show_pull_fx(body,actor,_pull_reverse)


func _show_pull_fx(body:Body,actor:Body,reverse:bool)->void:
	var cue := PullFX.new()
	view.layer.add_child(cue)
	var item_point := body.global_position-Vector2(0,body.motion.elevation+10.0)
	var hand_point := actor.global_position-Vector2(0,actor.motion.elevation+26.0)
	if reverse:cue.play_at(hand_point,item_point)
	else:cue.play_at(item_point,hand_point)


func pull_item(screen: Vector2, hold:=false, latch:=false) -> bool:
	if view._selected_pocket() or view.hud.active_tool() != "gravity-gun" or not view.tool_is_carried("gravity-gun") \
			or not view._can_use_scene_controls() or has_window() or not view._drag_id.is_empty():
		return false
	if get_tree().paused or _pull_cooldown > 0.0 or not screen.is_finite() or not view.get_viewport_rect().has_point(screen) or not view.hud.hit(screen).is_empty():
		return true
	var actor := view.actor as Body
	if not view.observer.luna_eyes_open or actor.is_attached() or actor.has_passenger() or view.world_clock.scale()<=0.0 or view.world_clock.luna_scale()<=0.0:return true
	var body := _pull_target(screen,actor)
	if body == null:return false
	if not _pullable(body,actor):
		return true
	var delta := actor.position - body.position
	var mass := body._total_mass()
	var reverse:=mass/actor._total_mass()>reverse_pull_threshold
	var height_gap := absf(body.motion.elevation-actor.motion.elevation)
	if delta.length() < actor.foot_radius()+body.foot_radius()+4.0 \
			or Vector3(delta.x,delta.y,height_gap).length() > 190.0 or height_gap > (100.0 if reverse else 35.0):
		return true
	var start := Vector3(body.position.x,body.position.y,body.motion.elevation+10.0)
	var end := Vector3(actor.position.x,actor.position.y,actor.motion.elevation+26.0)
	if not Body.segment_clears_walls(start,end,view._walls):
		return true
	var dir := delta.normalized()
	# A heavy flying body is not a stable anchor. No deferred force or warp.
	if reverse and not body.motion.grounded:return true
	var pulled := actor.apply_impulse(-dir*145.0,18.0) if reverse \
		else body.apply_impulse(dir*115.0*mass,20.0)
	if pulled:
		_pull_cooldown = .30
		_show_pull_fx(body,actor,reverse)
		if hold:
			_pull_key_latched=latch
			_pull_body=body
			_pull_actor=actor
			_pull_room=actor.get_world_location_id()
			_pull_reverse=reverse
			_pull_pointer=screen
			_pull_age=0.0
			_pull_fx_timer=.25
	return true


func press_time_button() -> bool:
	if view.hud.active_tool() != "time-button" or not view.tool_is_carried("time-button") \
			or not view._can_use_scene_controls(time_direction=="REWIND") or has_window():
		return false
	if time_direction=="FORWARD":
		if time_forward.begin():view.show_tool_use_pose("time-button")
		return true
	if view.request_history_jump():view.show_tool_use_pose("time-button")
	return true # No fake/local rewind when the actual preceding hour is unavailable.


func step(dt := 0.0) -> void:
	if compass_dragging and (view.hud.active_tool()!="compass" or not view.tool_is_carried("compass")):cancel_compass_drag()
	if hourglass_dragging and not _hourglass_allowed():cancel_hourglass_drag()
	reality_stamp.present_glow()
	if clock_panel.visible and (view.hud.active_tool() != "hourglass" or not view.tool_is_carried("hourglass")):
		clock_panel.hide()
	antimemetic.present(dt)
	reality_stamp.present_statuses()
	_observe_fauna()


func _halo() -> GradientTexture2D:
	var falloff := Gradient.new()
	falloff.offsets = PackedFloat32Array([0.0,.42,1.0])
	falloff.colors = PackedColorArray([Color(1,1,1,.95),Color(1,1,1,.25),Color(1,1,1,0)])
	var texture := GradientTexture2D.new()
	texture.gradient = falloff
	texture.width = 176
	texture.height = 176
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(.5,.5)
	texture.fill_to = Vector2(1,.5)
	return texture


func _open_scanner_review() -> void:
	if not view.developer_demo:
		return
	if view.ability_owner().record.get_component("ABILITY_BANK").is_empty():
		if not view.ability_owner().record.set_component("ABILITY_BANK",ScannerSession.Properties.review_bank()):
			return
	preview("scanner")


## These panels are visually reviewable without inventing abilities or a creature.
func preview(which: String) -> bool:
	if not view.developer_demo or which not in ["scanner","tamagotchi","tamagotchi_create","catalog","lab","stamp"] or not view._can_use_scene_controls() or has_window():
		return false
	view.apply_player_input(Vector2.ZERO)
	if not view.pause_world.begin(view.Pause.EDITOR,view.layer,view.actor):
		return false
	_qa_preview = which
	match which:
		"scanner":
			_scanner_hud_visible = view.hud.visible
			view.hud.hide()
			scanner_session.present(view._fox,"Лисичка",_preview_fox_art())
		"tamagotchi":
			_present_tama_example()
		"tamagotchi_create":
			tama_creation.present()
		"catalog":
			_catalog_hud_visible = view.hud.visible
			view.hud.hide()
			_present_catalog_review()
		"stamp":
			stamp_panel.present([])
		"lab":
			_lab_hud_visible=view.hud.visible
			view.hud.hide()
			var elements: Array[Dictionary] = []
			for id: String in Recipes.ELEMENTS:
				elements.append({"id":id,"label":id})
			lab_panel.present(elements,["Geo"])
	return true


func _preview_lab_recipe(elements: Array[String]) -> void:
	var id := Recipes.resolve(elements)
	# Only the common reference formula is revealed by this visual fixture.
	lab_panel.set_result(Recipes.NAMES[id] if id == "ALC-R01" else "",Vial if id == "ALC-R01" else null,false)


func _present_catalog_review() -> void:
	var forms: Array = summons.forms({
		"fox":{"id":"fox","label":"Лисичка"},
		"turtle":{"id":"turtle","label":"Черепашка"}
	})
	for form: Dictionary in forms:
		form["slots"] = 4
	forms.append_array([
		{"id":"chibi_luna","label":"Чиби-Луна","portrait":preload("res://alpha2d/assets/dialogue/stickers-large/luna-chibi.png"),
			"description":"Луна в маленькой чиби-форме.","studied":true,"slots":4},
		{"id":"toffi","label":"Тоффи","portrait":preload("res://alpha2d/assets/dialogue/stickers-large/toffi.png"),
			"description":"Тоффи в своём полосатом свитере.","studied":true,"slots":4},
		{"id":"leya","label":"Лея","portrait":preload("res://alpha2d/assets/dialogue/stickers-large/leya.png"),
			"description":"Лея с изумрудными глазами.","studied":true,"slots":4},
	])
	var samples: Array[Dictionary] = []
	for id: String in ScannerSession.Properties.ROWS:
		samples.append({"id":"REVIEW_"+id,"label":ScannerSession.Properties.ROWS[id][0],
			"description":ScannerSession.Properties.ROWS[id][1],
			"icon":ScannerSession.Properties.icon(id),"available":true})
	catalog_panel.present(forms,samples,false)


func _preview_fox_art() -> Texture2D:
	return preload("res://alpha2d/assets/meadows_slice/characters/fox/fox-0.webp")


func _tama_linked() -> bool:
	return view.tool_is_carried("tamagotchi")


func _tama_pet() -> Body:
	return capsule.body if _tama_linked() and capsule.occupied() else null


func open_tamagotchi() -> bool:
	if view.hud.active_tool() != "tamagotchi-care" or not view.tool_is_carried("tamagotchi-care") \
			or capsule.busy() or not view._can_use_scene_controls() or has_window():
		return false
	view.fire.cancel_windup()
	view.apply_player_input(Vector2.ZERO)
	if not view.pause_world.begin(view.Pause.EDITOR,view.layer,view.actor):
		return false
	view._cancel_bag_drag()
	_tama_open = true
	_tama_hud_visible = view.hud.visible
	view._clear_target_preview()
	view.hud.hide()
	var pet := _tama_pet()
	if pet == null:
		tama_shell.present_linked_pet("",null,0.0,0.0,0.0,_tama_linked())
	else:
		var art: Sprite2D = view._visual_for_target(pet.entity_id)
		var portrait := CapsuleArt.portrait(pet,art)
		var tint := art.modulate * art.self_modulate if is_instance_valid(art) else Color.WHITE
		var skin: Material = art.material.duplicate() if is_instance_valid(art) and art.material != null else null
		if skin is ShaderMaterial and skin.shader != null:
			for uniform: Dictionary in skin.shader.get_shader_uniform_list():
				if uniform.name == "ink_match":
					skin.set_shader_parameter("ink_match",0.0)
		var care := _tama_meters(pet)
		tama_shell.present_linked_pet(pet.record.display_name,portrait,_tama_health(pet),
			care.x,care.y,true,skin,tint)
		var installed: Dictionary = pet.record.get_component("ABILITY_SET")
		tama_shell.set_pet_properties(installed,pet.body_size,is_instance_valid(art) and art.flip_h,
			is_instance_valid(art) and art.flip_v)
	tama_shell.set_tool_colors(tool_colors)
	return true


func _tama_health(pet: Body) -> float:
	return float(pet.get_parameter("health")) / maxf(1.0,float(pet.get_parameter("max_health")))


func _tama_meters(pet: Body) -> Vector2:
	return pet.get_meta(TAMA_CARE,Vector2(.55,.66))


func _tama_action(action: String) -> void:
	if not _tama_open:
		_tama_review_action(action)
		return
	if not tama_shell.visible or tama_shell.palette_open() or view.hud.active_tool() != "tamagotchi-care" \
			or not view.tool_is_carried("tamagotchi-care") or capsule.busy():
		return
	apply_pet_care(action)
	if is_instance_valid(_tama_pet()) and _tama_pet().get_parameter("alive") and int(_tama_pet().get_parameter("health"))>0 and action in ["treat","wash","sleep","play"]:
		var pet:=_tama_pet()
		var care:=_tama_meters(pet)
		tama_shell.update_meters(_tama_health(pet),care.x,care.y)
		tama_shell.react_to_care(action)


# Shared care action for the real handheld and non-modal rift pulses.
func apply_pet_care(action:String,source:Dictionary={})->bool:
	if capsule.busy():return false
	if source.is_empty():
		if view.hud.active_tool()!="tamagotchi-care" or not view.tool_is_carried("tamagotchi-care"):return false
	elif source.get("id")!="tamagotchi-care" or not view.rift.source_live(source):return false
	# Both devices may independently be on the ground; the link exists
	# only to the same actual capsule/pet in this screen.
	var ground_ball:Dictionary=view._showcase_ground.get("tamagotchi",{})
	var linked:bool=_tama_linked() or (not source.is_empty() and not ground_ball.is_empty() and view._entity_location(ground_ball.point)==source.location)
	var pet:Body=capsule.body if linked and capsule.occupied() else null
	if pet == null or not pet.get_parameter("alive") or int(pet.get_parameter("health")) <= 0:return false
	var care := _tama_meters(pet)
	var before:=care
	var hp:=int(pet.get_parameter("health"))
	match action:
		"treat": pet.heal_body(TAMA_FEED_HEAL)
		"wash": care.x = minf(1.0,care.x + TAMA_WASH_ENERGY)
		"sleep": care.x = minf(1.0,care.x + TAMA_SLEEP_ENERGY)
		"play": care.y = minf(1.0,care.y + TAMA_PLAY_MOOD)
		_: return false
	pet.set_meta(TAMA_CARE,care)
	# A real accepted care interaction identifies this particular pet.
	# It does not overwrite its ordinary relationship card.
	pet.set_meta(TAMA_CARED,true)
	return before!=care or hp!=int(pet.get_parameter("health"))


func _tama_choose_color(part: String, palette: String) -> void:
	if not _tama_open or not tama_shell.palette_open():
		return
	if tool_colors.choose(part,palette):
		refresh_tool_appearance()
	tama_shell.set_tool_colors(tool_colors)


func refresh_tool_appearance() -> void:
	for id: String in ["tamagotchi","tamagotchi-care"]:
		if view._showcase_ground.has(id):
			var art: Sprite2D = view._showcase_ground[id]["icon"]
			art.texture = view.hud.showcase_tool_art(id)
	view.hud.queue_redraw()


func _dismiss_tama() -> void:
	if not _tama_open:
		_close_preview()
		return
	_tama_open = false
	tama_shell.hide()
	view.hud.visible = _tama_hud_visible
	view.pause_world.finish()


func _present_tama_example() -> void:
	# The Meadows fixture exercises the care UI without exposing any world entity to changes.
	_tama_review_care = CareModel.new()
	_tama_review_care.hunger_remaining = CareModel.FED_SECONDS*.76
	_tama_review_care.mood = .66
	_tama_review_health = 72
	tama_shell.present("Лисичка",_preview_fox_art(),.76,.66,false,
		["treat","wash","play","sleep"],false,.72)


func _tama_review_action(action: String) -> void:
	if _qa_preview != "tamagotchi" or not tama_shell.visible or _tama_review_care == null:
		return
	if not _tama_review_care.interact(action):
		return
	if action == "treat":
		_tama_review_health = mini(100,_tama_review_health+CareModel.FEED_HEAL)
	tama_shell.update_meters(_tama_review_health/100.0,
		_tama_review_care.hunger_remaining/CareModel.FED_SECONDS,_tama_review_care.mood)


func _close_preview() -> void:
	if _qa_preview.is_empty():
		return
	if _qa_preview == "scanner":
		view.hud.visible = _scanner_hud_visible
	elif _qa_preview == "catalog":
		view.hud.visible = _catalog_hud_visible
	elif _qa_preview == "lab":
		view.hud.visible=_lab_hud_visible
	_qa_preview = ""
	scanner_session.clear()
	scanner_panel.hide()
	tama_shell.hide()
	tama_creation.hide()
	catalog_panel.hide()
	lab_panel.hide()
	stamp_panel.hide()
	view.pause_world.finish()

func open_stamp() -> bool:
	if view.hud.active_tool() != "stamp" or not view.tool_is_carried("stamp") or not view._can_use_scene_controls() or has_window(): return false
	view.fire.cancel_windup()
	view.apply_player_input(Vector2.ZERO)
	if not view.pause_world.begin(view.Pause.EDITOR,view.layer,view.actor): return false
	view._cancel_bag_drag()
	_stamp_open = true
	_stamp_hud_visible = view.hud.visible
	view.hud.hide()
	_refresh_stamp()
	return true

func _refresh_stamp() -> void:
	stamp_panel.present(reality_stamp.rows(),reality_stamp.current(),reality_stamp.marks.is_empty())

func _load_stamp(token: String) -> void:
	if _stamp_open and reality_stamp.load_template(token): _refresh_stamp()

func _unload_stamp() -> void:
	if _stamp_open and reality_stamp.unload_template(): _refresh_stamp()

func _dismiss_stamp() -> void:
	if not _stamp_open:
		_close_preview()
		return
	_stamp_open = false
	stamp_panel.hide()
	view.hud.visible = _stamp_hud_visible
	view.pause_world.finish()

func open_scanner(body: Body) -> bool:
	if view.hud.active_tool() != "scanner" or not view.tool_is_carried("scanner") or not view._can_use_scene_controls() or has_window() or not view._hack_body_reachable(body): return false
	var art: Sprite2D = view._visual_for_target(body.entity_id)
	if not is_instance_valid(art): return false
	view.fire.cancel_windup()
	view.apply_player_input(Vector2.ZERO)
	if not view.pause_world.begin(view.Pause.EDITOR,view.layer,view.actor): return false
	view.face_tool_target(body.position)
	_scanner_open = true
	_scanner_hud_visible = view.hud.visible
	view.hud.hide()
	var portrait: Texture2D = _preview_fox_art() if body.record.category == "fox" else art.texture
	scanner_session.present(body,body.record.display_name,portrait)
	return true

func _dismiss_scanner() -> void:
	if not _scanner_open:
		_close_preview()
		return
	_scanner_open = false
	scanner_session.clear()
	scanner_panel.hide()
	view.hud.visible = _scanner_hud_visible
	view.pause_world.finish()
