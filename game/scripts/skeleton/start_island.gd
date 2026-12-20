extends "res://scripts/skeleton/entity_fixture.gd"
## Continuous P9-03 graybox. The island and meadows share the simulation and camera.

signal frost_cast(active_seconds: float)
signal fauna_respawned(identity: String)
signal fauna_death_started(identity: String)
signal help_completed(outcome: String, identity: String)
signal forest_bank_interacted
signal forest_bank_left

const NpcPortraitDialogue = preload("res://ui/dialogue/npc_portrait_dialogue.gd")
const ForestBank = preload("res://scripts/skeleton/forest_bank_2d.gd")
const ForestDepths = preload("res://scripts/skeleton/forest_depths_2d.gd")
const ForestUnderside = preload("res://scripts/skeleton/forest_underside_2d.gd")
const MusicPavilion = preload("res://scripts/skeleton/music_pavilion_2d.gd")
const WaterfallGuardian = preload("res://scripts/skeleton/waterfall_guardian_2d.gd")
const AxolotlGuard = preload("res://scripts/skeleton/axolotl_guard_2d.gd")
const Axolotl = preload("res://scripts/skeleton/axolotl_body_2d.gd")
var _initial_axolotls: Array[Dictionary] = []
var _axolotl_contact := 0.0
var _axolotl_pair := ""
var _axolotl_rivalry := false
var _axolotl_sample := 0.0
const FairyMap = preload("res://scripts/skeleton/fairy_realm_layout.gd")
const FairyRealm = preload("res://scripts/skeleton/fairy_realm_2d.gd")
const MeadowWell = preload("res://scripts/skeleton/meadow_well_2d.gd")
const FairyFox = preload("res://scripts/skeleton/fairy_slime_fox_2d.gd")
const CanopyResident = preload("res://scripts/skeleton/fairy_canopy_resident_2d.gd")
const FairyBranch = preload("res://scripts/skeleton/fairy_branch_layout.gd")
const FOREST_BANK_SCENE = preload("res://scenes/skeleton/forest_bank.tscn")
const AncientConsole = preload("res://scripts/skeleton/ancient_console_2d.gd")
const CONSOLE_FOX := {"category": "fox", "label": "Лисичка", "material": "FABRIC"}
const CONSOLE_SPAWN_OFFSETS := [Vector2(-48, 26), Vector2(48, 26), Vector2(-72, -5),
	Vector2(72, -5), Vector2(-48, -35), Vector2(48, -35), Vector2(0, 60)]
const MEADOW_SIDE_CLEARING := Rect2(1416, -22, 307, 205)
const MEADOW_CLEARING_PATH := Rect2(1643, 130, 105, 125)
const SystemPause = preload("res://scripts/runtime2d/system_pause_2d.gd")
const Administrator = preload("res://scripts/skeleton/administrator_body_2d.gd")
const Fauna = preload("res://scripts/skeleton/fauna_body_2d.gd")
const AbilityBank = preload("res://scripts/core/ability_bank_service.gd")
const FOX_START := Vector2(1684, 414)
const TROLLIK_START := Vector2(1870, 325)
# Retired Adventure test entities, recognized only when reading old saves.
const RETIRED_ADVENTURE_IDS := [
	"DEV_POOL_FISH_A", "DEV_POOL_FISH_B", "DEV_POOL_FISH_C",
	"DEV_ECOLOGY_CATALOG", "DEV_FRIDGE_A", "DEV_FRIDGE_B", "DEV_FRIDGE_C",
	"DEV_FRIDGE_D", "DEV_FRIDGE_E", "DEV_FRIDGE_F",
]
const MIRROR_SNAIL := "W7_MIRROR_SNAIL"
const MIRROR_BIRTH := Vector2(3000, 465)
const DUPLICATE_MODULE_ID := "DUPLICATE_W7_MIRROR_SNAIL"
const DUPLICATE_MODULE := {"ability_id": "DUPLICATE", "enabled": true, "protected": false}
const DUPLICATE_INTERVAL := 12.0
const DUPLICATE_LIMIT := 4
const DUPLICATE_PREFIX := "DUPLICATE_W7_COPY_"
const DUPLICATE_CATEGORIES := ["mirror_snail", "fox", "trollik"]
const Lake = preload("res://scripts/skeleton/duplicate_lake_layout.gd")
const Valley = preload("res://scripts/skeleton/valley_dry_layout.gd")
const RareDirector = preload("res://scripts/runtime2d/rare_encounter_director_2d.gd")
const RarePresentation = preload("res://scripts/skeleton/rare_encounter_presentation_2d.gd")
const RARE_REFLECTION_BANK := Rect2(2044, 385, 32, 64)
const RARE_HAND_POINT := Vector2(1850, 420)
var rare_kind := ""
var rare_anchor := Vector2.ZERO
var rare_elapsed := 0.0
var rare_body_scale := 1.0
var rare_tint := Color.WHITE
const Coast = preload("res://scripts/skeleton/coast_layout.gd")
const CoastUnderside = preload("res://scripts/skeleton/coast_underside_2d.gd")
const ADDRESS_SCHEMA := 22
const CAVE_CLEARANCE_SCHEMA := 21
var _restoring_legacy_cave := false
const Runes = preload("res://scripts/runtime2d/latin_runes_2d.gd")
const RuneRoom = preload("res://scripts/skeleton/rune_room_layout.gd")
const QuietRegions = preload("res://scripts/skeleton/quiet_regions_layout.gd")
const SootHouse = preload("res://scripts/skeleton/soot_house_layout.gd")
const SOOT_TRUST_SECONDS := 2.4
const SOOT_TRUST_COUNT := 4
const SquareFrog = preload("res://scripts/skeleton/square_frog_2d.gd")
const SecretFinds = preload("res://scripts/skeleton/secret_finds_layout.gd")
const FriendRoutes = preload("res://scripts/skeleton/friend_routes_2d.gd")
const Edge = preload("res://scripts/skeleton/forgotten_edge_layout.gd")
const EdgeState = preload("res://scripts/runtime2d/forgotten_edge_state.gd")
const CycleSpan = preload("res://scripts/skeleton/cycle_span_2d.gd")
var edge_span := CycleSpan.new()
var edge := EdgeState.new()
const Anomaly = preload("res://scripts/runtime2d/edge_anomaly_2d.gd")
var anomalies := Anomaly.new()
var _initial_anomaly_states: Array[Dictionary] = []
const TimeRuin = preload("res://scripts/skeleton/time_ruin_2d.gd")
var _time_ruin: TimeRuin
const TimeHistory = preload("res://scripts/runtime2d/world_timeline_2d.gd")
const PositionHistory = preload("res://scripts/runtime2d/position_history_2d.gd")
var _phase_history := PositionHistory.new()
var _time_history := TimeHistory.new()
var _time_address := ""
var _forward_remaining := 0.0
var _forward_behavior := ""
var ghost_ride_requested: Callable
var meta_merged: Callable
var ghost_offer := ""
const Mountain = preload("res://scripts/skeleton/mountain_layout.gd")
const MountainH7 = preload("res://scripts/skeleton/mountain_h7_2d.gd")
const LumaUnderside = preload("res://scripts/skeleton/luma_underside_2d.gd")
const LumaObservation = preload("res://scripts/skeleton/luma_observation_2d.gd")
const LunaClone = preload("res://scripts/skeleton/luna_clone_2d.gd")
const CAMERA_TARGET_ID := "OBSERVATION_CAMERA"
const PORTAL_SETTINGS_ID := "PORTAL_GUN_SETTINGS"
const SELF_TARGET_ID := "LUNA_SELF"
const COURT_TARGET_ID := "LUNA_COURT_MODIFIER"
const CourtJournal = preload("res://scripts/runtime2d/administrator_court_journal_2d.gd")
const SELF_FIELDS := ["gravity_scale", "speed", "color", "ai_enabled", "control_source"]
const Highland = preload("res://scripts/runtime2d/highland_artifacts_2d.gd")
var highland := Highland.new()
var _editor_luna: EntityBody
var _return_control: Button
var _initial_highland_states: Array[Dictionary] = []
var _mountain_echo := 0.0
const CityInfrastructure = preload("res://scripts/skeleton/city_infrastructure_2d.gd")
const LiftEmot = preload("res://scripts/skeleton/lift_emot_2d.gd")
var _city_infrastructure: CityInfrastructure
const WindEmot = preload("res://scripts/skeleton/wind_emot_2d.gd")
const AM = preload("res://scripts/runtime2d/antimemetic_2d.gd")
var antimemetic := AM.new()
var _initial_am_states: Array[Dictionary] = []
var _am_definitions: Array = []
var forest_underside: ForestUnderside
var coast_underside: CoastUnderside
var mountain_h7: MountainH7
var luma_underside: LumaUnderside
var luma_observation: LumaObservation
var _coast_wash: WaterVolume
var _am_tracks: Dictionary = {}
var _am_audio: AudioStreamPlayer2D
var _am_stomp: AudioStreamWAV
var _am_echo_id := ""
var _am_echo_remaining := 0.0
const City = preload("res://scripts/skeleton/luma_city_layout.gd")
const LunaDoor = preload("res://scripts/skeleton/luna_door_2d.gd")
const Social = preload("res://scripts/runtime2d/friend_progress_2d.gd")
const HeroProfile = preload("res://scripts/skeleton/hero_profile_2d.gd")
const HeroProfilePanel = preload("res://scripts/skeleton/hero_profile_panel_2d.gd")
var hero_profile := HeroProfile.new()
var _profile_panel: HeroProfilePanel
const Music = preload("res://scripts/runtime2d/flute_2d.gd")
const Visits = preload("res://scripts/skeleton/oni_music_layout.gd")
const ATTRACTION_SECONDS := 14.0
const Life = preload("res://scripts/skeleton/coastal_life_layout.gd")
const ShellCollection = preload("res://scripts/skeleton/shell_collection_2d.gd")
var shell_collection_ready := false
var shell_collection_delivered := false
const ICE_DURATION_LIMIT := float(ConsumableProfile.ICE_LIMIT)
const CoastExtra = preload("res://scripts/skeleton/coast_observation_layout.gd")
const LAKE_CHIBI_PREFIX := "W6_CHIBI_"
const LAKE_PROP_PREFIX := "W6_PROP_COPY_"
const LAKE_CHIBI_LIMIT := 3
const LAKE_PROP_LIMIT := 3
const LAKE_INTERVAL := 5.0
const LAKE_STONE_ID := "W6_SHORE_STONE"
const Crystal = preload("res://scripts/skeleton/crystal_observation_layout.gd")
const W8 = preload("res://scripts/skeleton/underside_refuge_layout.gd")
const BackdropRoute = preload("res://scripts/skeleton/interior_backdrop_2d.gd")
const StaticRoomView = preload("res://scripts/skeleton/static_room_view_2d.gd")
const Gaze = preload("res://scripts/runtime2d/observer_query_2d.gd")
const Solidity = preload("res://scripts/runtime2d/observation_body_2d.gd")
const Tunnel = preload("res://scripts/skeleton/waterfall_tunnel_layout.gd")
const BUBBLE_SECONDS := float(ConsumableProfile.SWIM_LIMIT)
const MiaLab = preload("res://scripts/skeleton/mia_lab_layout.gd")
const AlchemyPanel = preload("res://scripts/skeleton/alchemy_panel_2d.gd")
const GLOW_SECONDS := float(ConsumableProfile.GLOW_LIMIT)
const WandPair = preload("res://scripts/skeleton/wand_pair_2d.gd")
const WAND_HOLD_SECONDS := 3.0
const Meadows = preload("res://scripts/skeleton/meadows_layout.gd")
const WorldClock = preload("res://scripts/runtime2d/world_clock_2d.gd")
const PortalJourney = preload("res://scripts/skeleton/portal_journey_2d.gd")
const EterniaMap = preload("res://scripts/skeleton/eternia_map_2d.gd")
const ActiveDuration = preload("res://scripts/runtime2d/active_duration_2d.gd")
const ISLAND_ID := "ET_START_ISLAND"
const AREA_LABELS := {
	ISLAND_ID: "Стартовый остров", Meadows.LOCATION_ID: "Большие луга",
	Lake.LOCATION_ID: "Озеро Дубликатов", ForestBank.LOCATION_ID: "Лес",
	AncientConsole.LOCATION_ID: "Лесная поляна", Valley.LOCATION_ID: "Долина водопадов",
	FairyMap.ID: "Мир фей", ForestDepths.ID: "Повреждённый лес", WaterfallGuardian.PLACE: "За водопадом",
	MusicPavilion.ID: "Музыкальный павильон",
	Valley.CRYSTAL_ID: "Кристальные пещеры", Coast.LOCATION_ID: "Побережье",
	W8.PASSAGE: "Кристальные пещеры", W8.REFUGE: "Малое убежище",
	Coast.HOUSE_ID: "Дом вечерних окон", Coast.GROTTO_ID: "Морской грот",
	Valley.TOWER_ID: "Башня отражений", Tunnel.LOCATION_ID: "Подводный тоннель",
	City.CITY_ID: "Люма", City.CAFE_ID: "Кафе", City.HOME_ID: "Комната Луны",
	Mountain.MOUNTAIN: "Горы", Mountain.UPDRAFT: "Долина восходящего ветра", Mountain.SKY: "Небесные острова", Mountain.ORACLE: "Обзор Оракула",
	Edge.ID: "Забытый край", Edge.SERVICE: "Служебный карман", Edge.BANK: "Скрытый берег", Edge.REFUGE: "Убежище",
}
const MAP_LANDMARKS := EterniaMap.LANDMARKS
const MAP_ROUTES := EterniaMap.ROUTES
var _mini_map: EterniaMap
var _world_map: EterniaMap
const Backpack = preload("res://scripts/skeleton/backpack_2d.gd")
var backpack: Backpack
var _cell_editor_layer: CanvasLayer
var _dragged_slot := -1
var _backpack_editor_slot := -1
const CURSOR_ID := "PLAYER_CURSOR"
const CURSOR_REACH := 36.0
const CURSOR_FIELDS := ["DIRECT_HACK", "DRAG_ENTITIES", "MAP_INTERACTION", "DRAG_PLAYER"]
var _cursor_flags: Dictionary = {}
var _map_drag: EterniaMap
var _body_drag: EntityBody
var _body_drag_scene := ""
var _body_drag_position := Vector2.INF
var _profile_direct_mode := false
var _portal_journey: PortalJourney
var _portal_travelers: Dictionary = {}
const FRIDGE_ID := "START_FRIDGE"
const BRIDGE_YETI_ID := "START_YETI"
const SPAWN := Vector2(320, 374)
const FRIDGE_SPOT := Vector2(320, 222)
const RIFT_SPOT := Vector2(320, 524)
const BRIDGE_SPOT := Vector2(740, 374)
const YETI_RETREAT := [Vector2(975, 374), Vector2(975, 482)]
const INTERACT_REACH := 64.0
const DONUT_REFILL_SECONDS := 8.0
const SAVE_PATH := "user://luna_start_island.json"
const CAMP_REACH := 40.0
const PHASE_LABELS := {
	WorldClock.Phase.MORNING: "Утро", WorldClock.Phase.DAY: "День",
	WorldClock.Phase.EVENING: "Вечер", WorldClock.Phase.NIGHT: "Ночь",
}
const PHASE_TINTS := {
	WorldClock.Phase.MORNING: Color("e8dcef"), WorldClock.Phase.DAY: Color.WHITE,
	WorldClock.Phase.EVENING: Color("e9b8a8"), WorldClock.Phase.NIGHT: Color("8194c6"),
}
const ISLAND_DECKS: Array[Dictionary] = [
	{"bounds": Rect2(95, 142, 565, 456), "height": 0.0},
	{"bounds": Rect2(623, 344, 261, 60), "height": 0.0},
	{"bounds": Rect2(850, 244, 350, 306), "height": 0.0},
]
const BRIDGE_RAILS: Array[Dictionary] = [
	{"bounds": Rect2(656, 326, 199, 18), "height": 92.0, "layer": 1, "reflects_projectiles": true},
	{"bounds": Rect2(656, 404, 199, 18), "height": 92.0, "layer": 1, "reflects_projectiles": true},
]

@export var ecology_fixture := false
@export var observation_fixture := false
@export var ancient_console_enabled := false
var forest_bank: ForestBank
var ancient_console: AncientConsole
var _was_at_bank := false
var ability_bank := AbilityBank.new(entities, commands)
var _initial_mirror_state: Dictionary = {}
var _duplicate_elapsed := 0.0
var _lake_elapsed := 0.0
var _lake_entered := false
var _initial_valley_stones: Array[Dictionary] = []
var hourglass_owned := false
var flask_state := 0 # 0 Mia, 1 loan, 2 gift. One original.
var flask_effect := ""
var flask_override: Variant = null
var _consumable_editor: PanelContainer
var _consumable_target := ""
var mist: AlchemyMist
var gust: AlchemyGust
var spatial_shift: SpatialShift
var electro: ElectricDischarge
var _flask_hold := -1.0
var _flask_portion: FlaskPortion
var _wand_shot: FlaskPortion
var wand_magic := WandMagic.new()
const AlchemyVortex = preload("res://scripts/skeleton/alchemy_vortex_2d.gd")
var alchemy_vortex: AlchemyVortex
var vortex_visit_requested: Callable
const AlchemySupports = preload("res://scripts/skeleton/alchemy_supports_2d.gd")
var alchemy_supports: AlchemySupports
const AlchemyGarden = preload("res://scripts/skeleton/alchemy_garden_2d.gd")
var garden: AlchemyGarden
const AlchemyMist = preload("res://scripts/skeleton/alchemy_mist_2d.gd")
const AlchemyGust = preload("res://scripts/skeleton/alchemy_gust_2d.gd")
const SpatialShift = preload("res://scripts/skeleton/spatial_shift_2d.gd")
const FlaskPortion = preload("res://scripts/skeleton/flask_portion_2d.gd")
const WandMagic = preload("res://scripts/skeleton/wand_magic_2d.gd")
const WandSpatial = preload("res://scripts/skeleton/wand_spatial_magic_2d.gd")
var wand_spatial: WandSpatial
const FLASK_AIM_SECONDS := 0.33
const SELF_SLEEP_LIMIT := 4.0
var mia_experienced := false
var mia_route_step := 0
enum MiaCaveExperience { ARRIVAL, WATER, ICE, CRYSTALS }
var mia_cave_experience := MiaCaveExperience.ARRIVAL
var _lab_ice := ActiveDuration.new(ICE_DURATION_LIMIT)
var _pool_water: WaterVolume
var _initial_life_states: Array[Dictionary] = []
var social := Social.new()
var oni_route_index := 0
var _initial_oni: Dictionary = {}
var _initial_city_states: Array[Dictionary] = []
var _c6_facade: Node2D
var public_ride_requested: Callable
var musical_buffer_requested: Callable
var desktop_requested: Callable
# Only an author-designated room may configure this. Default Adventure has none.
var backdrop_route: BackdropRoute
var _room_view: StaticRoomView
@export var music_pavilion_enabled := false
var music_pavilion: MusicPavilion
@export var waterfall_guardian_enabled := false
var waterfall_guardian: WaterfallGuardian
@export var forest_depths_enabled := false
var forest_depths: ForestDepths
@export var fairy_realm_enabled := false
var fairy_realm: FairyRealm
var meadow_well: MeadowWell
var _outdoor_camera_zoom := Vector2(1.25, 1.25)
const WindowFrame = preload("res://scripts/skeleton/window_frame_2d.gd")
var game_mode := "FULLSCREEN"
var game_frame_solid := true
var _window_frame: WindowFrame
var _frame_panel: PanelContainer
var _frame_switch: CheckButton
var _frame_previous := Vector2.INF
var _frame_crossing := false
var city_bench_active := true
var city_bench_step := 0
var city_bench_observed := false
var city_ray_settled := false
var flute_owned := false
var prism_active := false
var music_focus := false
var music := Music.new()
var _note_audio: AudioStreamPlayer
var _songbird_audio: AudioStreamPlayer2D
var _songbird_rest := 1.5
var _songbird_note_length := 0.0
var _songbird_note := -1
var _songbird_pending_sleep := false
var _portal_voice: Dictionary = {}
var _tones: Dictionary = {}
var _attraction := ActiveDuration.new(ATTRACTION_SECONDS)
var _music_original_scale := 0.0
var wand_pair := WandPair.new()
var wand_mode_requested: Callable
var frost_cast_allowed: Callable
var supernova_work_requested: Callable
var supernova_pressure: Callable
const HACK_IMPACT_REACH := 260.0
var _hack_editor_body: EntityBody
var court_effect: Callable
var dismiss_court_effect: Callable
var restriction_text: Callable
var system_pause: SystemPause
var administrator: Administrator
var managed_save := false
var _wand_hold := 0.0
var _wand_tab_pending := false
var _wand_editor_target := ""
var has_donut := false
var donut_refill := 0.0
var retreat_step := -1
const WORLD_HASTE_FACTOR := 2.0
var world_clock := WorldClock.new()
var _world_haste := ActiveDuration.new(ConsumableProfile.WORLD_HASTE_LIMIT)
var coast_house_phase: int = WorldClock.Phase.EVENING
var _alchemy_panel: PanelContainer
var _alchemy_glow := ActiveDuration.new(GLOW_SECONDS)
var _alchemy_bubble := ActiveDuration.new(BUBBLE_SECONDS)
var _bubble_started := false
var crystal_observer := Gaze.new()
var _crystal_door: StaticBody2D
var _w8_wall: StaticBody2D
var _w8_open := false
var _crystal_door_solid := false
var _alchemy_light: PointLight2D
var _mia_niche_illuminated := false
var _w4_crystal_illuminated := false
var _mia_fern: Node2D
var _great_tree: Node2D
var _great_tree_camera_revealed := false
var _coast_m06_visible := false
var _coast_tide: WaterVolume
var _ice_duration := ActiveDuration.new(ICE_DURATION_LIMIT)
var ice_remaining: float:
	get:
		return _ice_duration.remaining
const RESOURCE_MAX := 100.0
const MANA_REGEN := 4.0
const FROST_MANA_COST := 8.0
const RUN_COST := 18.0
const STAMINA_REGEN := 14.0
var player_mana := RESOURCE_MAX
var player_stamina := RESOURCE_MAX
var sprint_requested := false
var _sprint_exhausted := false

# Legacy bare-island fixtures retain their frost toggle. Adventure derives
# it from the actual selected instrument and slot, never a second flag.
var _legacy_freeze_selected := false
var freeze_selected: bool:
	get:
		return (_active_city_tool == "wand" and wand_magic.selected == 1) if observation_fixture else _legacy_freeze_selected
	set(value):
		if not observation_fixture:
			_legacy_freeze_selected = value
		elif value:
			if wand_magic.select_spell(1):
				_active_city_tool = "wand"
		elif _active_city_tool == "wand" and wand_magic.selected == 1:
			_active_city_tool = ""
var _initial_meadow_states: Array[Dictionary] = []
var _initial_quiet_states: Array[Dictionary] = []
var _initial_quiet_region_states: Array[Dictionary] = []
var soot_gift_position := Vector2.INF
# A pending gift is a real carried entity; only the safe origin is stored.
var soot_delivery_origin := Vector2.INF
var _soot_trust_time := 0.0
var _initial_f2_food_states: Array[Dictionary] = []
const CAFE_SNACK := "C2_CAFE_SNACK"
const FAIRY_POLLEN := "F2_FAIRY_POLLEN"
const ConsumableEditor = preload("res://scripts/skeleton/consumable_editor_2d.gd")
const WAND_COPY_PREFIX := "WAND_COPY_"
const WAND_COPY_LIMIT := 32
var _secret_find_visibility := Vector2i(-1, -1)
var _plank_surface := {}
var _store := SaveStore.new()

@onready var _camera: Camera2D = $Camera
@onready var _status: Label = $Interface/Status
@onready var _prompt: Label = $Interface/Prompt
@onready var _world_light: CanvasModulate = $WorldLight


func _location_id() -> String:
	return ISLAND_ID


func _entity_location(point: Vector2) -> String:
	if observation_fixture and Edge.R07_RETREAT.has_point(point):
		return Coast.LOCATION_ID
	if observation_fixture and TimeRuin.owns(point):
		return Mountain.MOUNTAIN
	if music_pavilion_enabled and MusicPavilion.ROOM.has_point(point):
		return MusicPavilion.ID
	if waterfall_guardian_enabled and WaterfallGuardian.owns(point):
		return WaterfallGuardian.PLACE
	if forest_depths_enabled:
		if ForestDepths.is_dream(point):
			return ForestDepths.ID
		if ForestDepths.is_garden_walk(point) or ForestDepths.is_root_hollow(point) or ForestUnderside.owns(point):
			return ForestBank.LOCATION_ID
	if fairy_realm_enabled and FairyMap.owns(point):
		return FairyMap.ID
	if observation_fixture:
		if LumaUnderside.owns(point) or LumaObservation.owns(point):
			return City.CITY_ID
		if MountainH7.on_overlook(point):
			return Mountain.MOUNTAIN
		if MountainH7.owns(point):
			return Mountain.SKY
		if CoastUnderside.owns(point):
			return Coast.LOCATION_ID
		var underside_address := W8.address(point)
		if not underside_address.is_empty():
			return underside_address
	if observation_fixture and (ShellCollection.COVE.has_point(point) or ShellCollection.PATH.has_point(point)):
		return Coast.LOCATION_ID
	if observation_fixture and FairyBranch.ROOM.has_point(point):
		return FairyBranch.ID
	if observation_fixture and RuneRoom.contains(point):
		return ForestBank.LOCATION_ID
	return _entity_location_v19(point)


func _entity_location_v19(point: Vector2) -> String:
	if observation_fixture:
		var quiet_address := QuietRegions.address(point)
		if not quiet_address.is_empty():
			return quiet_address
		var edge_address := Edge.address(point)
		if not edge_address.is_empty():
			return edge_address
	return _entity_location_v15(point)


func _entity_location_v18(point: Vector2) -> String:
	if observation_fixture:
		var quiet_address := QuietRegions.address(point)
		if not quiet_address.is_empty():
			return quiet_address
	return _entity_location_v16(point)


func _entity_location_v17(point: Vector2) -> String:
	if observation_fixture:
		var quiet_address := QuietRegions.address(point, false)
		if not quiet_address.is_empty():
			return quiet_address
	return _entity_location_v16(point)


func _entity_location_v16(point: Vector2) -> String:
	if observation_fixture:
		var edge_address := Edge.address_v18(point)
		if not edge_address.is_empty():
			return edge_address
	return _entity_location_v15(point)


func _entity_location_v15(point: Vector2) -> String:
	if observation_fixture:
		var mountain_address := Mountain.address(point)
		if not mountain_address.is_empty():
			return mountain_address
	return _entity_location_v13(point)


func _entity_location_v13(point: Vector2) -> String:
	if observation_fixture:
		var city_address := City.location_at(point)
		if not city_address.is_empty():
			return city_address
	return _entity_location_v11(point)


func _entity_location_v12(point: Vector2) -> String:
	if observation_fixture:
		var city_address := City.location_at(point, false)
		if not city_address.is_empty():
			return city_address
	return _entity_location_v11(point)


func _entity_location_v11(point: Vector2) -> String:
	if observation_fixture:
		if CoastExtra.grotto_contains(point):
			return Coast.GROTTO_ID
		if CoastExtra.shelf_contains(point):
			return Coast.LOCATION_ID
	return _entity_location_v10(point)


func _entity_location_v10(point: Vector2) -> String:
	if observation_fixture and Crystal.contains(point):
		return Valley.CRYSTAL_ID
	return _entity_location_v9(point)


func _entity_location_v9(point: Vector2) -> String:
	if observation_fixture and Tunnel.contains(point):
		return Tunnel.LOCATION_ID
	return _entity_location_v8(point)


func _entity_location_v8(point: Vector2) -> String:
	if observation_fixture and MiaLab.contains(point):
		return Valley.LOCATION_ID
	return _entity_location_v7(point)


func _entity_location_v7(point: Vector2) -> String:
	if observation_fixture:
		if Coast.HOUSE_ROOM.has_point(point):
			return Coast.HOUSE_ID
		if Coast.grotto_contains(point):
			return Coast.GROTTO_ID
		if Coast.contains(point):
			return Coast.LOCATION_ID
		var extension := Valley.location_at(point)
		if not extension.is_empty():
			return extension
	return _legacy_entity_location(point)


# M3.84 partition before the reflection tower.
func _entity_location_v6(point: Vector2) -> String:
	if observation_fixture:
		if Coast.HOUSE_ROOM.has_point(point):
			return Coast.HOUSE_ID
		if Coast.grotto_contains(point):
			return Coast.GROTTO_ID
		if Coast.contains(point):
			return Coast.LOCATION_ID
		var extension := Valley.location_at_v6(point)
		if not extension.is_empty():
			return extension
	return _legacy_entity_location(point)


# M3.83b partition before the grotto and headland.
func _entity_location_v5(point: Vector2) -> String:
	if observation_fixture:
		if Coast.HOUSE_ROOM.has_point(point):
			return Coast.HOUSE_ID
		if Coast.contains_v5(point):
			return Coast.LOCATION_ID
		var extension := Valley.location_at_v6(point)
		if not extension.is_empty():
			return extension
	return _legacy_entity_location(point)


# M3.82 partition before the veranda and separate house interior.
func _entity_location_v4(point: Vector2) -> String:
	if observation_fixture:
		if Coast.contains_v4(point):
			return Coast.LOCATION_ID
		var extension := Valley.location_at_v6(point)
		if not extension.is_empty():
			return extension
	return _legacy_entity_location(point)


# M3.74d partition before the river and coast extension.
func _entity_location_v3(point: Vector2) -> String:
	if observation_fixture:
		var extension := Valley.location_at_v3(point)
		if not extension.is_empty():
			return extension
	return _legacy_entity_location(point)


# M3.74b partition before the crystal approach.
func _entity_location_v2(point: Vector2) -> String:
	if observation_fixture:
		var extension := Valley.location_at_v2(point)
		if not extension.is_empty():
			return extension
	return _legacy_entity_location(point)


# M3.73 partition before the W1 expansion.
func _entity_location_v1(point: Vector2) -> String:
	if observation_fixture:
		var extension := Valley.location_at_v1(point)
		if not extension.is_empty():
			return extension
	return _legacy_entity_location(point)


# The pre-M3.73 spatial partition, with the lake alias normalized.
func _legacy_entity_location(point: Vector2) -> String:
	if ancient_console_enabled and AncientConsole.CLEARING.has_point(point):
		return AncientConsole.LOCATION_ID
	if observation_fixture and ForestBank.FOREST.has_point(point):
		return ForestBank.LOCATION_ID
	if point.x >= Lake.BOUNDARY:
		return Lake.LOCATION_ID
	return Meadows.LOCATION_ID if point.x >= Meadows.WEST_BOUNDARY else ISLAND_ID


func _entity_limit() -> int:
	# The adventure now contains multiple authored regions; small fixtures
	# keep their original limit. Individual copy systems remain capped.
	if not observation_fixture:
		return super._entity_limit()
	return 82 + QuietRegions.FAUNA.size() + WAND_COPY_LIMIT + ShellCollection.REQUIRED \
		+ (2 if fairy_realm_enabled else 0) + (2 if waterfall_guardian_enabled else 0) + 1 \
		+ 1 + AM.CITY_WORKERS.size() + CityInfrastructure.CUPS.size() + Valley.AXOLOTLS.size() \
		+ 1 + (1 if forest_depths_enabled else 0)


func _starts_alive(category: String) -> bool:
	return category in [Axolotl.SPECIES, AxolotlGuard.CATEGORY, "octopus", "fairy", "fox", "trollik", "mirror_snail", "chibi_luna", "mia", "crab", "turtle", "frog", "oni", "cat", "ray", "toffi", "yuki", "ori", "lizard", "resident", "mouse", "leia", "emot", "emot_giant", "oracle", "glitch_fox", "return_cat", "double_rabbit", "soot_sprite"] or super._starts_alive(category)


func _editor_parent() -> Node:
	return _cell_editor_layer if is_inside_backpack() else $Interface


func is_inside_backpack() -> bool:
	return backpack != null and backpack.active_slot >= 0


func _ready() -> void:
	_setup_window_frame()
	if observation_fixture:
		_room_view = StaticRoomView.new()
		_room_view.camera = _camera
		_room_view.hide()
		$Interface.add_child(_room_view)
		$Interface.move_child(_room_view, 0)
	_setup_profile_panel()
	_setup_eternia_maps()
	if observation_fixture:
		_wand_hud = WandHud.new()
		_wand_hud.spell_selected.connect(_choose_hud_spell)
		$Interface.add_child(_wand_hud)
		backpack = Backpack.new()
		backpack.setup(self, $Interface)
		_cell_editor_layer = CanvasLayer.new()
		_cell_editor_layer.layer = 7
		add_child(_cell_editor_layer)
	_return_control = Button.new()
	_return_control.text = "Вернуть управление Луне"
	_return_control.pressed.connect(return_to_luna)
	$Interface.add_child(_return_control)
	_return_control.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_return_control.offset_left = -105.0
	_return_control.offset_right = 105.0
	_return_control.offset_top = 100.0
	_return_control.hide()
	var portal_view := CanvasLayer.new()
	portal_view.layer = 8
	add_child(portal_view)
	_portal_journey = PortalJourney.new()
	portal_view.add_child(_portal_journey)
	_portal_journey.hide()
	wand_pair.original = projection
	world_clock.minute_changed.connect(_update_world_light)
	_ice_duration.active_changed.connect(_update_ice_support)
	_lab_ice.active_changed.connect(_update_lab_ice)
	_update_world_light()
	_decks.assign(ISLAND_DECKS)
	var ground := Meadows.DECKS + Lake.DECKS
	if observation_fixture:
		ground.append_array(ForestBank.DECKS + [MEADOW_SIDE_CLEARING, MEADOW_CLEARING_PATH])
		ground.append_array(QuietRegions.decks())
		ground.append_array(MeadowWell.GROUND)
		ground.append(TimeRuin.APPROACH)
		ground.append_array([RuneRoom.KEY_PATH, RuneRoom.KEY_ROOM, FairyBranch.ROOM])
		ground.append_array(ShellCollection.DECKS)
		ground.append_array([W8.APPROACH, W8.LANDING, W8.ROOM])
		ground.append_array(Valley.DECKS + Coast.DECKS + MiaLab.DECKS + Tunnel.DECKS + Crystal.DECKS + [CoastExtra.LANDING] + City.DECKS + Mountain.GROUND + Edge.GROUND)
		_water_volumes.append(WaterVolume.new(ForestBank.RIVER, -110.0, 0.0, Vector2(12, 0), 1.3))
	if ancient_console_enabled:
		ground.append_array(AncientConsole.DECKS)
	if fairy_realm_enabled:
		ground.append_array(FairyMap.decks())
	if forest_depths_enabled:
		ground.append_array(ForestDepths.decks())
		ground.append(ForestUnderside.APPROACH)
		_water_volumes.append(WaterVolume.new(ForestDepths.LOWLAND_WATER, 0.0, ForestDepths.LOWLAND_DEPTH, Vector2.ZERO, 1.2))
	if waterfall_guardian_enabled:
		ground.append_array(WaterfallGuardian.DECKS)
	if music_pavilion_enabled:
		ground.append(MusicPavilion.ROOM)
	for bounds in ground:
		_decks.append({"bounds": bounds, "height": 0.0})
	if observation_fixture:
		for bounds: Rect2 in [CoastUnderside.APPROACH, CoastUnderside.NICHE, CoastUnderside.INSIDE,
				MountainH7.OVERLOOK_PATH, MountainH7.OVERLOOK] + MountainH7.DECKS + LumaUnderside.DECKS:
			_decks.append({"bounds": bounds, "height": 0.0, "draw_default": false})
		_decks.append_array(MountainH7.RISE)
		_decks.append_array(MountainH7.WIND_RISE)
		_decks.append_array(LumaUnderside.RISE)
		_decks.append_array(LumaObservation.DECKS)
		_decks.append_array(LumaObservation.ROOF_STEPS)
		_decks.append_array(Edge.CYCLE_RETREAT_STEPS)
	if forest_depths_enabled:
		_decks.append_array(ForestDepths.LEAF_BANKS)
	if waterfall_guardian_enabled:
		_decks.append_array(WaterfallGuardian.NICHE_STEPS)
	if observation_fixture:
		for tread in Coast.ESCAPE_DECKS + Valley.TOWER_DECKS + MiaLab.ELEVATED + CoastExtra.SHELF_STEPS + [City.TABLE] + Mountain.STAIRS + Edge.WORKSHOP_DECKS + Edge.LOWER_STEPS + [Edge.LOWER] + SecretFinds.GRAVITY_STEPS + SecretFinds.FLUTE_STEPS + FairyBranch.STEPS:
			_decks.append(tread.duplicate())
	if observation_fixture:
		_decks.append(MeadowWell.FLOOR)
	_surfaces.assign(_decks)
	if forest_depths_enabled:
		_surfaces.append({"bounds": ForestDepths.LEAF_BRIDGE, "height": ForestDepths.LEAF_HEIGHT,
			"safe": false, "feature_id": ForestDepths.LEAF_BRIDGE_ID})
		_surfaces.append_array(ForestUnderside.LANDINGS)
	if waterfall_guardian_enabled:
		_surfaces.append(WaterfallGuardian.BED)
		_water_volumes.append(WaterVolume.new(WaterfallGuardian.POOL, -36.0, 0.0, Vector2.ZERO, 1.8))
	if fairy_realm_enabled:
		_surfaces.append(FairyMap.CANOPY_LOWER)
	if observation_fixture:
		_surfaces.append({"bounds": MountainH7.LOWER, "height": -24.0})
		_surfaces.append({"bounds": MountainH7.WIND_LOWER, "height": -24.0})
		_surfaces.append({"bounds": LumaUnderside.LOWER, "height": -24.0, "safe": false})
		_surfaces.append(Edge.R07_LOWER)
		_surfaces.append_array(Edge.R07_STEPS)
		_surfaces.append({"bounds": Edge.WATER, "height": -48.0, "safe": false})
		_water_volumes.append(WaterVolume.new(Edge.WATER, -48.0, -5.0, Vector2(0, -230), 3.0))
		edge_span.update_support(_surfaces)
		_surfaces.append(Crystal.LOWER)
		_surfaces.append(CoastExtra.LOWER)
		_surfaces.append(Lake.SHALLOW_SURFACE)
		for surface in Tunnel.WATER_SURFACES:
			_surfaces.append(surface.duplicate())
		_water_volumes.append(WaterVolume.new(Tunnel.WATER, Tunnel.BED, 0.0, Vector2.ZERO, 1.2))
		for water in MiaLab.WATER:
			_surfaces.append(water.duplicate())
			var volume := WaterVolume.new(water["bounds"], water["height"], 0.0, Vector2.ZERO, 1.2)
			volume.conductive_body = MiaLab.WATER_BODY
			_water_volumes.append(volume)
		_surfaces.append({"bounds": Coast.FOAM_BRIDGE, "height": 0.0, "safe": false, "feature_id": Coast.FOAM_BRIDGE_ID})
		_surfaces.append({"bounds": Coast.TIDAL_MOUTH, "height": 0.0, "safe": false})
		_coast_tide = WaterVolume.new(Coast.TIDAL_MOUTH, 0.0, Coast.tide_height(world_clock.minute_of_day()), Vector2(-60, 0), 2.0)
		_water_volumes.append(_coast_tide)
		_pool_water = WaterVolume.new(Life.POOL, 0.0, Coast.tide_height(world_clock.minute_of_day()) * 8.0 / 30.0, Vector2(28, 0), 2.0)
		_pool_water.ground_hold_mass = 4.0
		_water_volumes.append(_pool_water)
		_coast_wash = WaterVolume.new(CoastUnderside.WASH, 0.0, 0.0, Vector2(0, 16), 1.8)
		_water_volumes.append(_coast_wash)
		_surfaces.append({"bounds": Valley.RAIN_BRIDGE, "height": 0.0, "safe": false, "feature_id": Valley.RAIN_BRIDGE_ID})
		_surfaces.append({"bounds": Coast.SEA, "height": Coast.SEA_BED, "safe": false})
		_water_volumes.append(WaterVolume.new(Coast.SEA, Coast.SEA_BED, 0.0, Vector2(8, 0), 1.2))
		_surfaces.append({"bounds": Valley.ORDINARY_POOL, "height": Valley.ORDINARY_BED, "safe": false})
		_water_volumes.append(WaterVolume.new(Valley.ORDINARY_POOL, Valley.ORDINARY_BED, 0.0, Vector2.ZERO, 1.2))
	_surfaces.append({"bounds": Lake.POOL, "height": Lake.BED_HEIGHT, "safe": false})
	_water_volumes.append(WaterVolume.new(Lake.POOL, Lake.BED_HEIGHT, 0.0, Vector2.ZERO, 1.2))
	_water_volumes.append(WaterVolume.new(Meadows.CREEK, Meadows.CREEK_BED, 0.0,
		Vector2(0, 18), 1.5))
	_walls.assign(BRIDGE_RAILS)
	if observation_fixture:
		_walls.append({"bounds": ForestBank.REST_SPOT, "height": 96.0, "layer": 2})
		_walls.append({"bounds": Coast.HOUSE_SHELL, "height": 96.0, "layer": 2})
		for wall in City.WALLS:
			_walls.append(wall)
		_walls.append(AM.MONUMENT)
		_walls.append_array(Mountain.ROOT_WALLS)
		_walls.append_array(RuneRoom.WALLS)
		_walls.append(Mountain.ANCHOR_WALL)
		_walls.append_array(MeadowWell.RIM)
		_walls.append(MiaLab.NICHE_WALL)
		_walls.append_array(SootHouse.WALLS)
	if ancient_console_enabled:
		_walls.append({"bounds": AncientConsole.CONSOLE_BODY, "height": 92.0, "layer": 2})
	if fairy_realm_enabled:
		_walls.append_array(FairyMap.ROOT_WALLS)
	if forest_depths_enabled:
		_walls.append(ForestDepths.ROOT)
	if waterfall_guardian_enabled:
		_walls.append(WaterfallGuardian.ANCHOR_WALL)
	for wall in _walls:
		_build_wall(wall)
	if observation_fixture:
		_surfaces.append(SootHouse.NORTH_LINTEL)
	commands.configure_world(entities)
	access.set_wand_mode(AccessState.ORDINARY)
	actor = spawn_entity(PLAYER_DEFINITION, SPAWN, 0.0)
	var fridge := spawn_entity({
		"id": FRIDGE_ID, "category": "fridge", "label": "Холодильник", "material": "METAL",
	}, FRIDGE_SPOT, 0.0)
	var yeti := spawn_entity({
		"id": BRIDGE_YETI_ID, "category": "yeti", "label": "Йетти", "material": "FABRIC",
	}, BRIDGE_SPOT, 0.0)
	if actor == null or fridge == null or yeti == null:
		set_physics_process(false)
		push_error("Could not place the start island entities")
		return
	yeti.set_parameter("size", 2.0)
	yeti.set_parameter("behavior_mode", "IDLE")
	_connect_bridge_body()
	_spawn_meadow_entities()
	_spawn_quiet_meadow_fauna()
	if observation_fixture:
		forest_bank = FOREST_BANK_SCENE.instantiate()
		add_child(forest_bank)
		_setup_alchemy()
		_setup_crystal_observation()
		_setup_w8()
		_mia_fern = MiaLab.create_fern()
		add_child(_mia_fern)
		_great_tree = Meadows.create_great_tree()
		add_child(_great_tree)
		mountain_h7 = MountainH7.new()
		add_child(mountain_h7)
		mountain_h7.mount(self)
		luma_underside = LumaUnderside.new()
		add_child(luma_underside)
		luma_underside.mount(self)
		luma_observation = LumaObservation.new()
		add_child(luma_observation)
		luma_observation.mount(self)
		if ecology_fixture:
			_spawn_mirror_snail()
		_spawn_valley_stones()
		_spawn_coastal_life()
		coast_underside = CoastUnderside.new()
		add_child(coast_underside)
		coast_underside.mount(self)
		_spawn_oni()
		_spawn_city()
		_setup_city_tools()
		_setup_friend_extra()
		_setup_yuki()
		if ecology_fixture:
			_setup_ori()
		_setup_flute()
		_setup_antimemetic()
		_setup_highland()
		_time_ruin = TimeRuin.new()
		_time_ruin.setup(self)
		_setup_anomalies()
		_spawn_quiet_region_fauna()
		_spawn_axolotls()
		_setup_f2_food()
		meadow_well = MeadowWell.new()
		add_child(meadow_well)
		meadow_well.mount(self)
	if ancient_console_enabled:
		ancient_console = AncientConsole.new()
		add_child(ancient_console)
		ancient_console.attach_interface($Interface)
	_camera.position = actor.position
	if fairy_realm_enabled:
		fairy_realm = FairyRealm.new()
		add_child(fairy_realm)
		fairy_realm.mount(self)
	if forest_depths_enabled:
		forest_depths = ForestDepths.new()
		add_child(forest_depths)
		forest_depths.mount(self)
		forest_underside = ForestUnderside.new()
		add_child(forest_underside)
		forest_underside.mount(self)
	if waterfall_guardian_enabled:
		waterfall_guardian = WaterfallGuardian.new()
		add_child(waterfall_guardian)
		waterfall_guardian.mount(self)
	if music_pavilion_enabled:
		music_pavilion = MusicPavilion.new()
		music_pavilion.home = self
		add_child(music_pavilion)


func _setup_crystal_observation() -> void:
	_crystal_door = StaticBody2D.new()
	_crystal_door.collision_mask = 0
	_crystal_door.collision_layer = 0
	_crystal_door.disable_mode = CollisionObject2D.DISABLE_MODE_KEEP_ACTIVE
	var bounds: Rect2 = Crystal.DOOR["bounds"]
	_crystal_door.position = bounds.get_center()
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = bounds.size
	collider.shape = shape
	_crystal_door.add_child(collider)
	add_child(_crystal_door)
	_sync_crystal_observation()


func _setup_w8() -> void:
	_w8_wall = StaticBody2D.new()
	_w8_wall.collision_mask = 0
	_w8_wall.disable_mode = CollisionObject2D.DISABLE_MODE_KEEP_ACTIVE
	var bounds: Rect2 = W8.SEAM["bounds"]
	_w8_wall.position = bounds.get_center()
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = bounds.size
	collider.shape = shape
	_w8_wall.add_child(collider)
	add_child(_w8_wall)
	_set_w8_open(false)


func _set_w8_open(open: bool) -> void:
	if not is_instance_valid(_w8_wall):
		return
	_w8_open = open
	if open:
		if not _surfaces.has(W8.BRIDGE):
			_surfaces.append(W8.BRIDGE)
		_walls.erase(W8.SEAM)
		_w8_wall.collision_layer = 0
	else:
		_surfaces.erase(W8.BRIDGE)
		if not _walls.has(W8.SEAM):
			_walls.append(W8.SEAM)
		_w8_wall.collision_layer = int(W8.SEAM["layer"])
	queue_redraw()


func _sync_w8() -> void:
	if not observation_fixture or not is_instance_valid(_w8_wall):
		return
	var outside := wand_pair.outside_all_on_plane(actor.position)
	# When a field returns while a body overlaps the seam, do not crush it.
	# The bridge itself still follows the field immediately.
	if not outside:
		_surfaces.erase(W8.BRIDGE)
		var bounds: Rect2 = W8.SEAM["bounds"]
		for id in entities.list_ids():
			var body := entities.get_entity(id) as EntityBody
			if body != null and body.motion.elevation < float(W8.SEAM["height"]) and bounds.grow(body.foot_radius()).has_point(body.position):
				_w8_open = false
				_walls.erase(W8.SEAM)
				_w8_wall.collision_layer = 0
				queue_redraw()
				return
	if outside != _w8_open or (not outside and not _walls.has(W8.SEAM)):
		_set_w8_open(outside)


func _w8_action() -> String:
	if not observation_fixture or not actor.motion.grounded or actor.is_attached() or actor.has_passenger():
		return ""
	if W8.ROOM.has_point(actor.position):
		# All three targets may overlap within wand reach. Choose the real
		# nearest reachable object/body rather than hiding Oni behind the note.
		var nearest := INF
		var action := ""
		if _within_reach(W8.NOTE):
			nearest = actor.position.distance_squared_to(W8.NOTE)
			action = "Рассмотреть старую запись"
		if _within_reach(W8.ENTRY):
			var entry_distance: float = actor.position.distance_squared_to(W8.ENTRY)
			if entry_distance < nearest:
				nearest = entry_distance
				action = "Выйти из малого убежища"
		if _oni_w8_near():
			var oni := entities.get_entity(Visits.ONI_ID) as EntityBody
			var offset := Vector3(actor.position.x - oni.position.x, actor.position.y - oni.position.y, actor.motion.elevation - oni.motion.elevation)
			if offset.length_squared() < nearest:
				action = "Поговорить с Они в убежище"
		return action
	elif _w8_open and W8.LANDING.has_point(actor.position) and _within_reach(W8.FAR):
		return "Войти в малое убежище"
	return ""


func _interact_w8() -> bool:
	match _w8_action():
		"Войти в малое убежище":
			if not _ordinary_arrival_is_safe(W8.REFUGE, W8.ENTRY):
				return false
			_move_home_travelers(W8.ENTRY, W8.REFUGE)
		"Выйти из малого убежища":
			# If the field has been restored, the same return has a safe shore.
			var point := W8.FAR if wand_pair.outside_all_on_plane(W8.FAR) else W8.NEAR
			if not _ordinary_arrival_is_safe(W8.PASSAGE, point):
				return false
			_move_home_travelers(point, W8.PASSAGE)
		"Рассмотреть старую запись":
			$Interface/SaveNotice.text = "Два рисунка одного камня: один цельный, у другого линии продолжаются за краем. Кто-то долго сравнивал их."
		"Поговорить с Они в убежище":
			if not _oni_w8_near():
				return false
			if social.complete_oni_deep():
				$Interface/SaveNotice.text = "Они: Ты тоже нашла этот проход? Здесь линии продолжаются там, где их не должно быть."
			else:
				$Interface/SaveNotice.text = "Они: Мне всё ещё интересно, что скрывается за этими линиями."
		_:
			return false
	_sync_w8()
	return true


func set_luna_eyes(open: bool) -> void:
	crystal_observer.luna_eyes_open = open
	_sync_crystal_observation()
	if fairy_realm != null:
		fairy_realm.sync_observation()
	queue_redraw()


func _set_crystal_door(solid: bool) -> void:
	if _crystal_door == null or _crystal_door_solid == solid:
		return
	_crystal_door_solid = solid
	if solid:
		_walls.append(Crystal.DOOR)
	else:
		_walls.erase(Crystal.DOOR)
	_crystal_door.collision_layer = int(Crystal.DOOR["layer"]) if solid else 0
	queue_redraw()


func _door_occupied() -> bool:
	var bounds: Rect2 = Crystal.DOOR["bounds"]
	for identity in entities.list_ids():
		var body := entities.get_entity(identity) as EntityBody
		if body.motion.elevation < float(Crystal.DOOR["height"]) \
				and bounds.grow(body.foot_radius()).has_point(body.position):
			return true
	return false


func _sync_crystal_observation() -> void:
	if _crystal_door == null:
		return
	var bridge_bounds: Rect2 = Crystal.BRIDGE["bounds"]
	var state := crystal_observer.evaluate(actor, null, bridge_bounds.get_center())
	# The same observer law as the standalone fixture. No camera dependency.
	var solid := Solidity.solid_for(Solidity.WHEN_UNOBSERVED, Solidity.LUNA, state)
	if solid and not _surfaces.has(Crystal.BRIDGE):
		_surfaces.append(Crystal.BRIDGE)
	elif not solid:
		_surfaces.erase(Crystal.BRIDGE)
	var coast_bounds: Rect2 = CoastExtra.BRIDGE["bounds"]
	var coast_state := crystal_observer.evaluate(actor, null, coast_bounds.get_center())
	var coast_solid := Solidity.solid_for(Solidity.WHEN_UNOBSERVED, Solidity.LUNA, coast_state)
	if coast_solid and not _surfaces.has(CoastExtra.BRIDGE):
		_surfaces.append(CoastExtra.BRIDGE)
	elif not coast_solid:
		_surfaces.erase(CoastExtra.BRIDGE)
	# Reclose only after the actual body clears the doorway, never crush it.
	_set_crystal_door(crystal_observer.luna_eyes_open and not _door_occupied())
	if mountain_h7 != null:
		mountain_h7.sync_gaze()
	if luma_observation != null:
		luma_observation.sync_gaze()


# The notebook and its physical experimental carrier share the regular world.
const YukiProgram = preload("res://scripts/runtime2d/yuki_program_2d.gd")
const YukiPanel = preload("res://scripts/skeleton/yuki_panel_2d.gd")
const YUKI_FRIDGE := "C4_YUKI_FRIDGE"
const YUKI_CAT_PREFIX := "YUKI_CAT_"
const YUKI_FRIDGE_POINT := Vector2(5625, 600)
const YUKI_CAT_POINTS := [Vector2(5775, 650), Vector2(5110, 420), Vector2(1330, 430), Vector2(5270, 470), Vector2(5635, 655), Vector2(4605, 400), Vector2(1285, 435), Vector2(5185, 550)]
var yuki := YukiProgram.new()
var _yuki_panel: PanelContainer
var _initial_yuki_fridge: Dictionary = {}


func _setup_yuki() -> void:
	var fridge := spawn_entity({"id": YUKI_FRIDGE, "category": "fridge", "label": "Холодильник Юки", "material": "METAL"}, YUKI_FRIDGE_POINT, 0.0)
	if fridge == null:
		push_error("Could not place Yuki's fridge")
	else:
		fridge.set_parameter("pickable", true)
		fridge.set_parameter("mass", 1.0)
		for entry in make_snapshot()["entities"]:
			if entry["id"] == YUKI_FRIDGE:
				_initial_yuki_fridge = entry
	var panel := YukiPanel.new()
	$Interface.add_child(panel)
	_yuki_panel = panel


func _near_yuki() -> bool:
	var friend_body := entities.get_entity(City.YUKI) as EntityBody
	return observation_fixture and friend_body != null and City.WORKSHOP.has_point(actor.position) and City.WORKSHOP.has_point(friend_body.position) and friend_body.get_parameter("alive") and _within_reach(friend_body.position, friend_body.motion.elevation) and (actor as EntityBody).accepts_player_input()


func _yuki_action() -> String:
	if not _near_yuki():
		return ""
	if yuki.ownership == 0:
		return "Одолжить ноутбук Юки"
	if yuki.ownership == 1 and yuki.observed:
		return "Обсудить эксперимент с Юки"
	return ""


func _interact_yuki() -> bool:
	match _yuki_action():
		"Одолжить ноутбук Юки":
			yuki.ownership = 1
			return true
		"Обсудить эксперимент с Юки":
			yuki.ownership = 2
			social.complete("YUKI")
			return true
	return false


func return_yuki_loan() -> bool:
	if yuki.ownership != 1 or not _near_yuki():
		return false
	yuki.ownership = 0
	return true


func _yuki_host_allowed(body: EntityBody) -> bool:
	return body != null and not body.stowed \
		and body.record.category in ["fridge", "prop", "cat", "fox", "ray", "trollik", "crab", "turtle", "mirror_snail"]


func yuki_nearby_hosts() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for identity in entities.list_ids():
		var body := entities.get_entity(identity) as EntityBody
		if _yuki_host_allowed(body) and body.location_id == _entity_location(actor.position) and _within_reach(body.position, body.motion.elevation):
			result.append({"id": identity, "label": body.record.display_name + "  (" + identity + ")"})
	return result


func install_yuki_rule(host: String, source: String) -> bool:
	if not observation_fixture or yuki.ownership == 0 or not (actor as EntityBody).accepts_player_input():
		return false
	if not host.is_empty() and not yuki_nearby_hosts().any(func(item): return item["id"] == host):
		return false
	return yuki.install(host, source)


func set_yuki_running(enabled: bool) -> bool:
	if yuki.ownership == 0:
		return false
	yuki.running = enabled
	return true


func _execute_yuki_rule(rule: Dictionary) -> bool:
	var host: String = rule["host"]
	var body := entities.get_entity(host) as EntityBody
	if not host.is_empty() and not _yuki_host_allowed(body):
		return false
	if rule["action"] == "SPAWN_CAT":
		return _yuki_spawn_cat()
	if body == null:
		return false
	var key: String = {"SET_SPEED": "speed", "SET_ALIVE": "alive", "SET_AI": "ai_enabled"}.get(rule["action"], "")
	var applied := not key.is_empty() and commands.execute_set(body, key, rule["value"], ENTITY_ID, "yuki:rule")
	if applied and yuki.ownership == 1 and body.location_id == _entity_location(actor.position) and _within_reach(body.position, body.motion.elevation):
		yuki.observed = true
	return applied


func _yuki_spawn_cat() -> bool:
	# Shared world capacity, not a separate narrative ceiling for cats.
	if entities.count_live() >= _entity_limit() or yuki.spawn_serial >= 999999:
		return false
	var id := YUKI_CAT_PREFIX + str(yuki.spawn_serial + 1)
	for index in YUKI_CAT_POINTS.size():
		var point: Vector2 = YUKI_CAT_POINTS[(yuki.spawn_serial + index) % YUKI_CAT_POINTS.size()]
		var cat := spawn_entity({"id": id, "category": "cat", "label": "Котик", "material": "FABRIC"}, point, 0.0)
		if cat != null:
			yuki.spawn_serial += 1
			# New bodies use the ordinary size parameter and physical checks.
			cat.set_parameter("size", [0.5, 0.8, 1.2, 1.6][randi_range(0, 3)])
			city_tools.cat_sizes[id] = cat.get_parameter("size")
			return true
	return false


func _tick_yuki(delta: float) -> void:
	if not observation_fixture:
		return
	yuki.advance(delta * WorldClock.MINUTES_PER_SIM_SECOND, _execute_yuki_rule, _yuki_host_time_scale)
	_tick_mouse(delta)
	_cleanup_yuki_cats(delta)
	if yuki.ownership != 1 or yuki.observed:
		return
	for identity in entities.list_ids():
		if identity.begins_with(YUKI_CAT_PREFIX):
			var cat := entities.get_entity(identity) as EntityBody
			if cat.visible and not cat.stowed and cat.location_id == _entity_location(actor.position) and _within_reach(cat.position, cat.motion.elevation):
				yuki.observed = true
				return


func _yuki_host_time_scale(identity: String) -> float:
	var body := entities.get_entity(identity) as EntityBody
	return (0.0 if body.magic_stasis_remaining > 0.0 else body.local_time_scale()) if body != null else 1.0


func _open_yuki() -> bool:
	if yuki.ownership == 0 or not is_instance_valid(_yuki_panel) or not (actor as EntityBody).accepts_player_input() or is_instance_valid(_debug_editor):
		return false
	_active_city_tool = "yuki"
	_yuki_panel.open_for(self)
	apply_player_input(Vector2.ZERO)
	return true


const OriCatalog = preload("res://scripts/runtime2d/ori_catalog_2d.gd")
const OriPanel = preload("res://scripts/skeleton/ori_panel_2d.gd")
const ORI_GLOW_DONOR := "C3_GLOW_LIZARD"
const ORI_FLY_DONOR := "C3_FLY_RAY"
const ORI_CUSTOMER := "C3_CUSTOMER"
const ORI_GLOW_INSTANCE := "GLOW_C3_LIZARD"
const ORI_FLY_INSTANCE := "FLY_C3_RAY"
const ORI_MODULES := {ORI_GLOW_INSTANCE: "GLOW", ORI_FLY_INSTANCE: "FLY", Mountain.FLY_INSTANCE: "FLY"}
const ORI_CREATED_PREFIX := "ORI_CREATED_"
var ori := OriCatalog.new()
var _ori_panel: PanelContainer
var _initial_ori_states: Array[Dictionary] = []
var _active_city_tool := "wand"
const WandHud = preload("res://scripts/skeleton/wand_hud_2d.gd")
var _wand_hud: WandHud


func _setup_ori() -> void:
	for definition in [
		{"id": ORI_GLOW_DONOR, "category": "lizard", "label": "Неоновая ящерка", "material": "FABRIC", "point": Vector2(5950, 590), "module": ORI_GLOW_INSTANCE},
		{"id": ORI_FLY_DONOR, "category": "ray", "label": "Скат", "material": "FABRIC", "point": Vector2(6125, 595), "module": ORI_FLY_INSTANCE},
		{"id": ORI_CUSTOMER, "category": "resident", "label": "Посетитель", "material": "FABRIC", "point": Vector2(6110, 675), "module": ""}
	]:
		var resident := spawn_entity(definition, definition["point"], 0.0)
		if resident == null:
			push_error("Could not place Ori shop resident " + definition["id"])
			continue
		resident.set_parameter("behavior_mode", "IDLE")
		if not definition["module"].is_empty():
			resident.record.set_component("ABILITY_SET", {"instances": {definition["module"]: {"ability_id": ORI_MODULES[definition["module"]], "enabled": true, "protected": false}}})
	for state in make_snapshot()["entities"]:
		if state["id"] in [ORI_GLOW_DONOR, ORI_FLY_DONOR, ORI_CUSTOMER]:
			_initial_ori_states.append(state)
	var panel := OriPanel.new()
	$Interface.add_child(panel)
	_ori_panel = panel


func _near_ori() -> bool:
	var friend_body := entities.get_entity(City.ORI) as EntityBody
	return observation_fixture and ecology_fixture and friend_body != null and City.SHOP.has_point(actor.position) and City.SHOP.has_point(friend_body.position) and friend_body.get_parameter("alive") and _within_reach(friend_body.position, friend_body.motion.elevation) and (actor as EntityBody).accepts_player_input()


# Ordinary optional remarks are derived from currently present entities.
# RE38: the already created cat's actual size and placement matter.
func _ori_large_cat_line() -> String:
	if not _near_ori() or not actor.motion.grounded or actor.is_attached() or actor.has_passenger():
		return ""
	var ori_body := entities.get_entity(City.ORI) as EntityBody
	if not _friend_available(ori_body) or not ori_body._can_act():
		return ""
	for identity in entities.list_ids():
		if not identity.begins_with(ORI_CREATED_PREFIX):
			continue
		var pet := entities.get_entity(identity) as EntityBody
		if pet == null or pet.record.category != "cat" or not pet.visible or not pet.get_parameter("alive") \
				or pet.stowed or pet.vortex_captured or pet.is_attached() or not pet.motion.grounded \
				or not City.SHOP.has_point(pet.position) or pet.body_size < 1.6:
			continue
		if pet.position.distance_to(ori_body.position) <= 100.0 and absf(pet.motion.elevation - ori_body.motion.elevation) < 12.0:
			return "Ори: Кажется, этому котику скоро понадобится собственное кресло."
	return ""


# RE22: Mia comments on effects still present in the lab or on the water.
func _mia_experiment_line() -> String:
	if not observation_fixture or not actor.motion.grounded or actor.is_attached() or actor.has_passenger():
		return ""
	var mia := entities.get_entity(Life.MIA_ID) as EntityBody
	if not _friend_available(mia) or not mia._can_act() or _friend_at_cafe(Life.MIA_ID) \
			or not MiaLab.contains(mia.position) or not MiaLab.contains(actor.position) \
			or _entity_location(mia.position) != _entity_location(actor.position) or not _within_reach(mia.position, mia.motion.elevation):
		return ""
	for identity in entities.list_ids():
		var item := entities.get_entity(identity) as EntityBody
		if item == null or item.record.category not in ["prop", "fridge"] or not item.visible \
				or item.stowed or item.vortex_captured or item.is_attached() or not MiaLab.contains(item.position):
			continue
		if item.position.distance_to(mia.position) > 100.0 or absf(item.motion.elevation - mia.motion.elevation) > 12.0:
			continue
		if item.emits_local_light():
			return "Мия: С таким светом здесь даже опыты выглядят иначе."
	if _mia_niche_illuminated and mia.position.distance_to(MiaLab.NICHE_CRYSTAL) <= 100.0:
		return "Мия: Смотри, как свет играет на мокрых кристаллах!"
	if _lab_ice.remaining > 0.0:
		var ice_bounds: Rect2 = Life.ICE[0]["bounds"]
		var closest_ice := mia.position.clamp(ice_bounds.position, ice_bounds.end)
		if mia.position.distance_to(closest_ice) <= 160.0:
			return "Мия: Вода уже замёрзла. Посмотри, какая получилась поверхность."
	return ""


func _ori_action() -> String:
	if not _near_ori():
		return ""
	if ori.ownership == 0:
		return "Одолжить Каталог Ори"
	if ori.ownership == 1 and ori.serial >= 2:
		return "Поделиться с Ори своими созданиями"
	return "Поговорить о котике" if not _ori_large_cat_line().is_empty() else ""


func _interact_ori() -> bool:
	match _ori_action():
		"Одолжить Каталог Ори":
			ori.ownership = 1
			_tick_ori()
			return true
		"Поделиться с Ори своими созданиями":
			ori.ownership = 2
			city_tools.ori_stage = 3
			social.complete("ORI")
			$Interface/SaveNotice.text = "Ори: Когда наиграешься, приходи ещё. Каталог твой!"
			return true
		"Поговорить о котике":
			$Interface/SaveNotice.text = _ori_large_cat_line()
			return true
	return false


func return_ori_loan() -> bool:
	if ori.ownership != 1 or not _near_ori():
		return false
	ori.ownership = 0
	return true


func _tick_ori() -> void:
	if not observation_fixture or not ecology_fixture:
		return
	var location := _entity_location(actor.position)
	var customer := entities.get_entity(ORI_CUSTOMER) as EntityBody
	for identity in entities.list_ids():
		var body := entities.get_entity(identity) as EntityBody
		if body == null or body.location_id != location or not body.visible or not body.get_parameter("alive"):
			continue
		if _within_reach(body.position, body.motion.elevation):
			ori.discover(body.record.category)
		if ori.order_id.is_empty() and ori.ownership > 0 and identity.begins_with(ORI_CREATED_PREFIX) and _ori_order_contact(customer, body):
			ori.order_id = identity
			social.complete("ORI")
			$Interface/SaveNotice.text = "Ори: А кого бы ты придумала для себя?"


# The optional example only counts a real, currently possible meeting.
# Do not grant progress for a disabled customer or a cat on another Z plane.
func _ori_order_contact(customer: EntityBody, cat: EntityBody) -> bool:
	if not _friend_available(customer) or customer.record.category != "resident" or not actor.motion.grounded or actor.is_attached() or actor.has_passenger():
		return false
	if not City.SHOP.has_point(actor.position) or not City.SHOP.has_point(customer.position) or not City.SHOP.has_point(cat.position):
		return false
	if cat.record.category != "cat" or not cat.get_parameter("alive") or not cat.visible or cat.get_parameter("luna_relation") != "FRIEND" or not cat.has_active_ability("GLOW"):
		return false
	if not cat.motion.grounded or cat.is_attached() or cat.has_passenger():
		return false
	var offset := cat.position - customer.position
	var separation := Vector3(offset.x, offset.y, cat.motion.elevation - customer.motion.elevation)
	return separation.length_squared() <= 50.0 * 50.0 and _within_reach(customer.position, customer.motion.elevation)


func _can_extract_ori(target: EntityBody) -> bool:
	return _bank_open() and target != null and target != actor and target.get_parameter("alive") and target.visible and target.location_id == _entity_location(actor.position) and _within_reach(target.position, target.motion.elevation) and wand_policy.authorize(actor, target, _entity_location(actor.position), projection, access, parameters, "mass")


func request_extract_ori(target_id: String, instance_id: String) -> bool:
	var target := entities.get_entity(target_id) as EntityBody
	return ORI_MODULES.has(instance_id) and _can_extract_ori(target) and ability_bank.move_instance(ENTITY_ID, target_id, instance_id, true)


func catalog_create(data: Dictionary) -> String:
	if ori.ownership == 0 or not ecology_fixture or not (actor as EntityBody).accepts_player_input() or not actor.motion.grounded or not ori.valid_template(data) or ori.serial >= OriCatalog.MAX_SERIAL or entities.count_live() >= _entity_limit():
		return ""
	var identity := ORI_CREATED_PREFIX + str(ori.serial + 1)
	var form: String = data["form"]
	var location := _entity_location(actor.position)
	for offset in [Vector2(42, 0), Vector2(-42, 0), Vector2(0, 42), Vector2(0, -42), Vector2(50, 45), Vector2(-50, 45)]:
		var point: Vector2 = actor.position + offset
		# The four ordinary city interiors share the city ID but not geometry.
		if _entity_location(point) != location:
			continue
		var creature := spawn_entity({"id": identity, "category": form, "label": OriCatalog.FORMS[form], "material": "FABRIC"}, point, actor.motion.elevation)
		if creature == null:
			continue
		ori.serial += 1
		ori.template = data.duplicate(true)
		creature.set_parameter("size", float(data["size"]))
		creature.set_parameter("luna_relation", data["relation"])
		if data["relation"] == "FRIEND":
			creature.set_parameter("behavior_mode", "FOLLOW")
		_install_banked_ability(creature, data["ability"])
		return identity
	return ""


func catalog_editable_targets() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if ori.ownership == 0:
		return result
	var duplicate_available := ability_bank.amount(ENTITY_ID, "DUPLICATE") > 0
	for id in entities.list_ids():
		var target := entities.get_entity(id) as EntityBody
		if not _near_live_artifact_target(target):
			continue
		if _catalog_can_change_form(target) or (duplicate_available and target.record.category in DUPLICATE_CATEGORIES):
			result.append({"id": id, "label": target.record.display_name + " (" + id + ")"})
	return result


func _catalog_can_change_form(target: EntityBody) -> bool:
	var identity := target.entity_id
	return (identity == City.CAT or identity.begins_with(ORI_CREATED_PREFIX)) and target.record.category in OriCatalog.FORMS


func catalog_change_form(id: String, form: String) -> bool:
	if ori.ownership == 0 or form not in ori.known or not catalog_editable_targets().any(func(item): return item["id"] == id):
		return false
	var target := entities.get_entity(id) as EntityBody
	if not _catalog_can_change_form(target) or target.is_attached() or target.has_passenger() \
			or (target.record.get_component("ABILITY_SET").get("instances", {}).has(DUPLICATE_MODULE_ID) \
				and form not in DUPLICATE_CATEGORIES):
		return false
	# Same Node, ID, body size, relationship, behavior, attachments and components.
	target.record.category = form
	target.record.display_name = OriCatalog.FORMS[form]
	entities.unregister_entity(id)
	entities.register_entity(id, target, _target_group(target))
	target.refresh_form_marker()
	return true


func catalog_install_existing(id: String, ability: String) -> bool:
	if ori.ownership == 0 or ability not in OriCatalog.MODULES or ability.is_empty() or not catalog_editable_targets().any(func(item): return item["id"] == id):
		return false
	var target := entities.get_entity(id) as EntityBody
	if not _catalog_can_change_form(target) and ability != "DUPLICATE":
		return false
	return _install_banked_ability(target, ability)


func _install_banked_ability(target: EntityBody, ability: String) -> bool:
	if ability == "DUPLICATE":
		return target.record.category in DUPLICATE_CATEGORIES \
			and ability_bank.move_instance(ENTITY_ID, target.entity_id, DUPLICATE_MODULE_ID, false)
	if ability not in ["GLOW", "FLY"]:
		return false
	for instance_id in actor.record.get_component("ABILITY_BANK").get("instances", {}):
		if ORI_MODULES.get(instance_id, "") == ability and ability_bank.move_instance(ENTITY_ID, target.entity_id, instance_id, false):
			if ability == "FLY":
				target.set_parameter("rideable", true)
			return true
	return false


func catalog_repeat() -> String:
	return catalog_create(ori.template)


func _open_ori() -> bool:
	if ori.ownership == 0 or not is_instance_valid(_ori_panel) or not (actor as EntityBody).accepts_player_input() or is_instance_valid(_debug_editor):
		return false
	_active_city_tool = "ori"
	_ori_panel.open_for(self)
	apply_player_input(Vector2.ZERO)
	return true


const CityTools = preload("res://scripts/runtime2d/city_tools_2d.gd")
const PASSERBY := "C1_PASSERBY"
const TOOL_POINTS := {"BESTIARY": Vector2(5960, 650), "REALITY_STAMP": Vector2(6160, 660), "GRAVITY_GUN": SecretFinds.GRAVITY_POINT}
const TOOL_NAMES := {"BESTIARY": "Бестиарий", "REALITY_STAMP": "Штамп реальности", "GRAVITY_GUN": "Гравипушка", "LUNA_ROOM_DOOR": "Дверь Луны"}
const ORI_PLAZA := Vector2(5170, 525)
const ORI_EXIT := Vector2(5930, 685)
var city_tools := CityTools.new()
var _initial_passerby: Dictionary = {}
var _city_tool_panel: PanelContainer
var _stamp_choice := "GLOW"
var luna_door_session: Dictionary = {}
var _initial_luna_door: Dictionary = {}


func _setup_city_tools() -> void:
	var original := spawn_entity({"id": LunaDoor.ID, "category": "prop", "label": "Дверь Луны", "material": "WOOD"}, LunaDoor.HOME_POINT, 0.0)
	if original == null:
		push_error("Could not place the original Luna room door")
	else:
		original.set_parameter("pickable", false)
		for entry in make_snapshot()["entities"]:
			if entry["id"] == LunaDoor.ID:
				_initial_luna_door = entry
	var passerby := spawn_entity({"id": PASSERBY, "category": "resident", "label": "Прохожий", "material": "FABRIC"}, Vector2(5260, 375), 0.0)
	if passerby != null:
		passerby.set_parameter("behavior_mode", "IDLE")
		for entry in make_snapshot()["entities"]:
			if entry["id"] == PASSERBY:
				_initial_passerby = entry
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left = -220
	panel.offset_right = 220
	panel.offset_top = -160
	panel.offset_bottom = 160
	$Interface.add_child(panel)
	panel.hide()
	_city_tool_panel = panel


func _door_source(data: Variant) -> Dictionary:
	if not data is Dictionary or data.is_empty():
		return {}
	if data.size() != 3 or not data.get("address") is String or data["address"] not in _ordinary_public_addresses() or data["address"] == City.HOME_ID:
		return {}
	if not CityTools.number(data.get("x"), -10000.0, 10000.0) or not CityTools.number(data.get("y"), -10000.0, 10000.0):
		return {}
	var point := Vector2(float(data["x"]), float(data["y"]))
	if _entity_location(point) != data["address"] or not can_return_traveler(point, 0.0) or not actor._is_dry(point, 0.0):
		return {}
	return data.duplicate(true)


func _door_return_point() -> Dictionary:
	if not _door_session_is_live():
		return {}
	var point := Vector2(float(luna_door_session["x"]), float(luna_door_session["y"]))
	var address: String = luna_door_session["address"]
	for offset in [Vector2.ZERO, Vector2(32, 0), Vector2(-32, 0), Vector2(0, 32), Vector2(0, -32)]:
		var candidate: Vector2 = point + offset
		if _ordinary_arrival_is_safe(address, candidate):
			return {"point": candidate, "address": address, "label": "Вернуться через Дверь Луны"}
	return {}


func _door_body() -> LunaDoor:
	return entities.get_entity(LunaDoor.ID) as LunaDoor


func _door_session_is_live() -> bool:
	var door := _door_body()
	if door == null or luna_door_session.is_empty():
		return false
	var point := Vector2(float(luna_door_session["x"]), float(luna_door_session["y"]))
	return door.is_placed_at(point) and _entity_location(door.position) == luna_door_session["address"]


func _door_at_source() -> bool:
	var door := _door_body()
	return door != null and not door.is_attached() and door.motion.grounded and is_zero_approx(door.motion.elevation) and _entity_location(door.position) == _entity_location(actor.position) and _within_reach(door.position)


func _can_use_placed_luna_door() -> bool:
	return observation_fixture and actor.motion.grounded and not actor.is_attached() and not actor.has_passenger() and is_zero_approx(actor.motion.elevation) and _entity_location(actor.position) != City.HOME_ID and city_tools.owned.has(LunaDoor.TOOL_KEY) and _door_at_source()


func interact_with_attachment(target_id: String = "") -> bool:
	var result := super.interact_with_attachment(target_id)
	var door := _door_body()
	if result and door != null and actor.has_passenger() and actor._rider == door:
		city_tools.acquire(LunaDoor.TOOL_KEY)
		luna_door_session.clear()
		queue_redraw()
	return result


func use_luna_door() -> bool:
	if not observation_fixture or not (actor as EntityBody).accepts_player_input() or actor.is_attached() or not actor.motion.grounded or not is_zero_approx(actor.motion.elevation):
		return false
	var address := _entity_location(actor.position)
	if address == City.HOME_ID:
		if not _within_reach(Vector2(5930, 390)):
			return false
		var back := _door_return_point()
		if back.is_empty():
			return false
		_move_home_travelers(back["point"], back["address"])
		return true
	if not _can_use_placed_luna_door():
		return false
	var door := _door_body()
	var source := _door_source({"address": address, "x": door.position.x, "y": door.position.y})
	if source.is_empty():
		return false
	for point in _ordinary_arrival_points(City.HOME_ID):
		if _ordinary_arrival_is_safe(City.HOME_ID, point):
			luna_door_session = source
			_move_home_travelers(point, City.HOME_ID)
			queue_redraw()
			return true
	return false

func close_luna_door() -> bool:
	if luna_door_session.is_empty() or not (actor as EntityBody).accepts_player_input():
		return false
	var source := Vector2(float(luna_door_session["x"]), float(luna_door_session["y"]))
	if not ((_entity_location(actor.position) == City.HOME_ID and _within_reach(Vector2(5930, 390))) or (_entity_location(actor.position) == luna_door_session["address"] and _within_reach(source))):
		return false
	luna_door_session.clear()
	queue_redraw()
	return true


func _city_tool_action() -> String:
	if not observation_fixture or not actor.motion.grounded or actor.is_attached():
		return ""
	for key in TOOL_POINTS:
		if key in city_tools.owned or _entity_location(TOOL_POINTS[key]) != _entity_location(actor.position):
			continue
		if key == "GRAVITY_GUN":
			if SecretFinds.can_reach(actor.position, actor.motion.elevation, SecretFinds.GRAVITY_POINT, SecretFinds.GRAVITY_HEIGHT):
				return key
		elif _within_reach(TOOL_POINTS[key]):
			return key
	return ""


func _take_city_tool(key: String) -> bool:
	if key != _city_tool_action() or not city_tools.acquire(key):
		return false
	$Interface/SaveNotice.text = "Получено: " + TOOL_NAMES[key]
	queue_redraw()
	return true


func _ordinary_public_addresses() -> Array[String]:
	return [ISLAND_ID, Meadows.LOCATION_ID, ForestBank.LOCATION_ID, Valley.LOCATION_ID, Lake.LOCATION_ID, Valley.CRYSTAL_ID, Coast.LOCATION_ID, City.CITY_ID, City.CAFE_ID, City.HOME_ID, Mountain.MOUNTAIN, Mountain.UPDRAFT, Mountain.SKY, Mountain.ORACLE]


func beyond_recovery_ground() -> bool:
	if actor.motion.elevation >= -18.0 or not actor._is_dry(actor.position, actor.motion.elevation):
		return false
	# Falling through an opening onto another loaded floor is not an exit.
	for deck: Dictionary in _decks:
		var bounds: Rect2 = deck["bounds"]
		if bounds.grow(16.0).has_point(actor.position):
			return false
	return true


func close_recovery_overlays() -> void:
	_cancel_cursor_drag()
	_end_portal_journey()
	_world_map.hide()
	_set_music_focus(false)
	if is_instance_valid(_note_audio):
		_note_audio.stop()


func _setup_eternia_maps() -> void:
	_mini_map = EterniaMap.new()
	_mini_map.miniature = true
	_world_map = EterniaMap.new()
	for map_view in [_mini_map, _world_map]:
		map_view.landmarks = MAP_LANDMARKS
		map_view.routes = MAP_ROUTES
		map_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
		$Interface.add_child(map_view)
	_mini_map.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_mini_map.offset_left = -200
	_mini_map.offset_right = -16
	_mini_map.offset_top = 18
	_mini_map.offset_bottom = 135
	_world_map.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_world_map.offset_left = -290
	_world_map.offset_right = 290
	_world_map.offset_top = -180
	_world_map.offset_bottom = 180
	_world_map.hide()
	_mini_map.show_places([ISLAND_ID], ISLAND_ID)
	_world_map.show_places([ISLAND_ID], ISLAND_ID)


func _refresh_eternia_maps() -> void:
	var here := _entity_location(actor.position)
	var current := here if MAP_LANDMARKS.has(here) else ""
	var known: Array[String] = [ISLAND_ID]
	for region in city_tools.visited:
		if MAP_LANDMARKS.has(region) and region not in known:
			known.append(region)
	if not current.is_empty() and current not in known:
		known.append(current)
	_mini_map.show_places(known, current)
	_world_map.show_places(known, current)


func _cursor_rights() -> bool:
	return visible and actor.accepts_player_input() and actor.get_parameter("alive") \
		and access.wand_mode == AccessState.DEVELOPER and projection.carried \
		and _portal_journey.stage == PortalJourney.Stage.IDLE and not forest_dream_active()


func _cursor_is_near_luna(pointer: Vector2) -> bool:
	var caster := to_global(actor.position - Vector2(0, actor.motion.elevation + 12.0))
	return get_viewport_rect().has_point(pointer) \
		and caster.distance_squared_to(get_canvas_transform().affine_inverse() * pointer) <= CURSOR_REACH * CURSOR_REACH


func _try_open_cursor_editor(pointer: Vector2) -> bool:
	if is_instance_valid(_debug_editor) or not _cursor_rights() or not _cursor_is_near_luna(pointer):
		return false
	_toggle_debug_editor(CURSOR_ID)
	return is_instance_valid(_debug_editor)


func _cancel_cursor_drag() -> void:
	_dragged_slot = -1
	if backpack != null:
		backpack.show_drag(Vector2.INF)
	if is_instance_valid(_map_drag):
		_map_drag.show_drag(Vector2.INF)
	_map_drag = null
	_body_drag = null
	_body_drag_scene = ""
	_body_drag_position = Vector2.INF
	queue_redraw()


func _cursor_can_use_map() -> bool:
	return _cursor_flags.get("MAP_INTERACTION", false) \
		and _mini_map.current == _entity_location(actor.position) and actor.motion.grounded and not actor.is_attached()


func _unhandled_input(event: InputEvent) -> void:
	if not keyboard or not event is InputEventMouse:
		return
	if _selecting_world_pet:
		if event is InputEventMouseButton and event.pressed:
			if event.button_index == MOUSE_BUTTON_LEFT:
				var pointer: Vector2 = get_global_transform_with_canvas().affine_inverse() * event.position
				var body := _world_pet_at(pointer)
				if body != null and tamagotchi_bind(body.entity_id):
					_finish_world_pet_selection()
			elif event.button_index == MOUSE_BUTTON_RIGHT:
				_finish_world_pet_selection()
		get_viewport().set_input_as_handled()
		return
	if phantom_active():
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(_debug_editor) or _cursor_modal_open() or not actor.accepts_player_input() \
			or _portal_journey.stage != PortalJourney.Stage.IDLE or forest_dream_active() \
			or not get_viewport_rect().has_point(event.position):
		if is_instance_valid(_map_drag) or is_instance_valid(_body_drag) or _dragged_slot >= 0:
			_cancel_cursor_drag()
		return
	if not _world_map.visible and backpack != null and _handle_backpack_mouse(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed \
			and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] \
			and _handle_context_wheel(event.position, 1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1):
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(_wand_hud) and _wand_hud.contains_controls(event.position):
		if event is InputEventMouseButton and not event.pressed:
			_cancel_cursor_drag()
		return
	if _cursor_rights() and _cursor_can_use_map() and _handle_cursor_map(event):
		get_viewport().set_input_as_handled()
	elif _world_map.visible or _mini_map.get_global_rect().has_point(event.position):
		if is_instance_valid(_body_drag):
			_cancel_cursor_drag()
	elif (backpack != null or _cursor_rights()) and _handle_cursor_world(event):
		get_viewport().set_input_as_handled()


func _context_tools() -> Array[String]:
	var available: Array[String] = []
	if projection.carried:
		available.append("wand")
	if flask_state > 0:
		available.append("")
	if yuki.ownership > 0:
		available.append("yuki")
	if ori.ownership > 0:
		available.append("ori")
	if tamagotchi_owned:
		available.append("tamagotchi")
	return available


func _handle_context_wheel(point: Vector2, step: int) -> bool:
	if _world_map.visible or _mini_map.get_global_rect().has_point(point) \
			or (backpack != null and backpack.opened and Rect2(Vector2.ZERO, backpack.size).has_point(backpack.screen_local(point))):
		return false
	if is_instance_valid(_wand_hud) and _wand_hud.tool_at(point):
		var tools := _context_tools()
		if not tools.is_empty():
			var current := tools.find(_active_city_tool)
			_active_city_tool = tools.front() if current == -1 else tools[posmod(current + step, tools.size())]
			_flask_hold = -1.0
			_refresh_wand_hud()
		return true
	if _active_city_tool == "wand" and select_wand_spell(wand_magic.cycle_slot(step)):
		_refresh_wand_hud()
		return true
	return false


func _choose_hud_spell(index: int) -> void:
	select_wand_spell(index)
	_refresh_wand_hud()


func _refresh_wand_hud() -> void:
	if not is_instance_valid(_wand_hud):
		return
	if not visible or is_instance_valid(_debug_editor) or _cursor_modal_open() or _world_map.visible \
			or not actor.accepts_player_input() or _portal_journey.stage != PortalJourney.Stage.IDLE \
			or forest_dream_active() or is_inside_backpack() or phantom_active():
		_wand_hud.hide()
	else:
		_wand_hud.refresh(_active_city_tool, _context_tools(), wand_magic, _capsule_is_full())


func _handle_backpack_mouse(event: InputEventMouse) -> bool:
	if event is InputEventMouseMotion and _dragged_slot >= 0:
		var body := entities.get_entity(backpack.items[_dragged_slot]) as EntityBody
		if body != null:
			backpack.show_drag(event.position, body.get_parameter("color"))
		return true
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return false
	var index := backpack.slot_at(event.position)
	if event.pressed:
		if index >= 0:
			if event.double_click and _cursor_rights() and _cursor_flags.get("DIRECT_HACK", false):
				_toggle_debug_editor(Backpack.SLOT_PREFIX + str(index))
			elif not backpack.items[index].is_empty():
				_dragged_slot = index
			return true
		return backpack.click_header(event.position)
	if _dragged_slot >= 0:
		_drop_backpack_item(_dragged_slot, index, event.position)
		_cancel_cursor_drag()
		return true
	if index >= 0:
		if is_instance_valid(_body_drag) and _body_drag_position.is_finite() and _cursor_body_allowed(_body_drag):
			_put_in_backpack(_body_drag, index)
		_cancel_cursor_drag()
		return true
	if backpack.opened and Rect2(Vector2.ZERO, backpack.size).has_point(backpack.screen_local(event.position)):
		_cancel_cursor_drag()
		return true
	return false


func _ordinary_backpack_prop(body: EntityBody) -> bool:
	return body.record.category in ["prop", "food", "drink"] and body._allows_pickup() \
		and body.entity_id != LunaDoor.ID


func _backpack_snapshot_item(entry: Dictionary) -> bool:
	var identity: String = entry["id"]
	var category: Variant = entry.get("category")
	var attachment: Variant = entry.get("attachment")
	if identity in [ENTITY_ID, LunaDoor.ID, PASSERBY, BRIDGE_YETI_ID] \
			or not attachment is Dictionary or attachment.get("carrier_id") != "":
		return false
	var life: Variant = entry.get("life")
	var living: bool = life is Dictionary and life.get("alive") == true
	return (category in ["prop", "food", "drink"] and attachment.get("pickable") == true) \
		or (living and (category in HeroProfile.ANIMALS or AM.SPECIES.has(category)))


func _put_in_backpack(body: EntityBody, index: int) -> bool:
	if not backpack.items[index].is_empty() or _phase_scene(body.position) != _body_drag_scene:
		return false
	if body == actor:
		return _cursor_rights() and _cursor_flags.get("DRAG_PLAYER", false) and backpack.enter(index, body)
	if body.has_passenger() or body.entity_id in [_created_pet_id, BRIDGE_YETI_ID] \
			or body.entity_id == _world_pet_id \
			or not body.motion._has_support(body.position, body.motion.elevation, _decks, true) \
			or not body._is_dry(body.position, body.motion.elevation):
		return false
	if not backpack.slot_solid(index):
		return _drop_beside_luna(body)
	backpack.items[index] = body.entity_id
	body.set_stowed(true)
	_phase_history.forget(body.entity_id)
	backpack.queue_redraw()
	return true


func _drop_backpack_item(source: int, destination: int, screen: Vector2) -> void:
	var body := entities.get_entity(backpack.items[source]) as EntityBody
	if body == null or source == destination:
		return
	if destination >= 0 and backpack.slot_solid(destination):
		if backpack.items[destination].is_empty():
			backpack.items[destination] = body.entity_id
		else:
			return
	elif destination >= 0:
		if not _drop_beside_luna(body):
			return
	else:
		if _mini_map.get_global_rect().has_point(screen):
			return
		var point := get_global_transform_with_canvas().affine_inverse() * screen + Vector2(0, actor.motion.elevation)
		if not _drop_inventory_body(body, point):
			return
	backpack.items[source] = ""
	backpack.queue_redraw()


func _drop_beside_luna(body: EntityBody) -> bool:
	var radius: float = actor.foot_radius() + body.foot_radius() + 8.0
	for direction: Vector2 in [Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT, Vector2.UP]:
		if _drop_inventory_body(body, actor.position + direction * radius):
			return true
	return false


func _drop_inventory_body(body: EntityBody, point: Vector2) -> bool:
	var height: float = actor.motion.elevation
	if not _within_reach(point, height) or _phase_scene(point) != _phase_scene(actor.position) \
			or not body.motion._has_support(point, height, _decks, true) or not body._is_dry(point, height) \
			or not body.fits_walls_at(point, height, body.foot_radius()) or not actor._clear_step(point, height):
		return false
	for identity in entities.list_ids():
		var other := entities.get_entity(identity) as EntityBody
		if _placement_overlaps(body, point, height, other):
			return false
	body.position = point
	body.location_id = _entity_location(point)
	body.motion.reset_on_surface(point, height)
	body.set_stowed(false)
	if _am_is_hidden(body):
		body.visible = _am_revealed(body)
	body._sync_projection()
	_phase_history.forget(body.entity_id)
	return true


func _backpack_edit_permission() -> bool:
	return backpack != null and backpack.opened and _cursor_rights()


func _backpack_slot_id(target: String) -> int:
	if not target.begins_with(Backpack.SLOT_PREFIX):
		return -1
	var suffix := target.trim_prefix(Backpack.SLOT_PREFIX)
	return int(suffix) if suffix.is_valid_int() else -1


func _cursor_modal_open() -> bool:
	return _profile_panel.visible or _frame_panel.visible or music_focus \
		or (_city_tool_panel != null and _city_tool_panel.visible) \
		or (_yuki_panel != null and _yuki_panel.visible) \
		or (_ori_panel != null and _ori_panel.visible) \
		or (_tamagotchi_panel != null and _tamagotchi_panel.visible) \
		or (is_instance_valid(_leia_capsule_panel) and _leia_capsule_panel.visible) \
		or (_alchemy_panel != null and _alchemy_panel.visible) \
		or (_consumable_editor != null and _consumable_editor.visible) \
		or (_evening_panel != null and _evening_panel.visible) \
		or (ancient_console != null and ancient_console.is_open())


func _handle_cursor_map(event: InputEventMouse) -> bool:
	var map_view := _world_map if _world_map.visible else _mini_map
	var pointer := map_view.get_global_transform_with_canvas().affine_inverse() * event.position
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and Rect2(Vector2.ZERO, map_view.size).has_point(pointer) \
				and pointer.distance_to(map_view.point_for(map_view.current)) <= 12.0:
			_map_drag = map_view
			_map_drag.show_drag(pointer)
			return true
		if not event.pressed and is_instance_valid(_map_drag):
			var address := map_view.region_at(pointer) if map_view == _map_drag else ""
			_cancel_cursor_drag()
			if not address.is_empty() and address != map_view.current:
				for point in _ordinary_arrival_points(address):
					if _ordinary_arrival_is_safe(address, point):
						_frame_previous = Vector2.INF
						_move_home_travelers(point, address)
						_refresh_eternia_maps()
						break
			return true
	if event is InputEventMouseMotion and _map_drag == map_view:
		_map_drag.show_drag(pointer)
		return true
	return false


func _handle_cursor_world(event: InputEventMouse) -> bool:
	var pointer := get_global_transform_with_canvas().affine_inverse() * event.position
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if not event.pressed and is_instance_valid(_body_drag):
			_finish_cursor_body_drag(pointer)
			return true
		if not event.pressed:
			return false
		if event.double_click and _cursor_rights() and _cursor_flags.get("DIRECT_HACK", false) \
				and $Interface/ProfilePortrait.get_global_rect().has_point(event.position):
			return _open_profile_panel(true)
		_body_drag = _cursor_body_at(pointer)
		if is_instance_valid(_body_drag):
			_body_drag_scene = _phase_scene(_body_drag.position)
			return true
	elif event is InputEventMouseMotion and is_instance_valid(_body_drag):
		_body_drag_position = pointer
		queue_redraw()
		return true
	return false


func _cursor_body_allowed(body: EntityBody) -> bool:
	if body == null or not body.visible or body.stowed or body.is_attached() \
			or body.vortex_captured or not body.motion.grounded:
		return false
	if backpack != null and _ordinary_backpack_prop(body) and _within_reach(body.position, body.motion.elevation):
		return true
	if not _cursor_rights() or not body.get_parameter("alive"):
		return false
	if body == actor:
		return _cursor_flags.get("DRAG_PLAYER", false)
	return _cursor_flags.get("DRAG_ENTITIES", false) and body.entity_id != PASSERBY and not body.has_passenger() \
		and (body.record.category in HeroProfile.ANIMALS or _am_is_hidden(body)) and _wand_target(body.entity_id) == body


func _cursor_body_at(pointer: Vector2) -> EntityBody:
	var closest: EntityBody
	var best := INF
	var scene := _phase_scene(actor.position)
	for identity in entities.list_ids():
		var body := entities.get_entity(identity) as EntityBody
		if not _cursor_body_allowed(body) or _phase_scene(body.position) != scene:
			continue
		var center := body.position - Vector2(0.0, body.motion.elevation + body.body_height() * 0.35)
		var distance := center.distance_squared_to(pointer)
		if distance <= pow(maxf(12.0, body.foot_radius()), 2.0) and distance < best:
			closest = body
			best = distance
	return closest


func _finish_cursor_body_drag(pointer: Vector2) -> void:
	var body := _body_drag
	var scene := _body_drag_scene
	var moved := _body_drag_position.is_finite()
	_cancel_cursor_drag()
	if not moved or not _cursor_body_allowed(body) or _phase_scene(body.position) != scene:
		return
	var height := body.motion.elevation
	var destination := pointer + Vector2(0.0, height + body.body_height() * 0.35)
	if _phase_scene(destination) != scene or not body.motion._has_support(destination, height, _decks, true) \
			or not body._is_dry(destination, height) or not body._clear_step(destination, height):
		return
	if body == actor:
		if game_mode == "WINDOWED" and highland.camera_mode == "LOCKED" \
				and not _frame_world_bounds().has_point(destination - Vector2(0, height)):
			return
		var address := _entity_location(destination)
		if _ordinary_arrival_is_safe(address, destination, height):
			_frame_previous = Vector2.INF
			_move_home_travelers(destination, address, height)
	elif body.fits_walls_at(destination, height, body.foot_radius()):
		for identity in entities.list_ids():
			var other := entities.get_entity(identity) as EntityBody
			if _placement_overlaps(body, destination, height, other):
				return
		body.position = destination
		body.motion.reset_on_surface(destination, height)
		body._sync_projection()


func _observe_city_tools() -> void:
	if not observation_fixture:
		return
	var address := _entity_location(actor.position)
	if address in _ordinary_public_addresses() and address not in city_tools.visited:
		city_tools.visited.append(address)
	for identity in entities.list_ids():
		var target := entities.get_entity(identity) as EntityBody
		if target != null and target.visible and target.get_parameter("alive") and target.location_id == address and _within_reach(target.position, target.motion.elevation):
			city_tools.observe(target.record.category)


func _show_city_tool(key: String) -> bool:
	if key not in city_tools.owned or not is_instance_valid(_city_tool_panel) or not (actor as EntityBody).accepts_player_input() or is_instance_valid(_debug_editor):
		return false
	for child in _city_tool_panel.get_children():
		_city_tool_panel.remove_child(child)
		child.queue_free()
	var content := VBoxContainer.new()
	_city_tool_panel.add_child(content)
	var heading := Label.new()
	heading.text = TOOL_NAMES[key]
	content.add_child(heading)
	match key:
		"BESTIARY":
			var discoveries := Label.new()
			var lines: PackedStringArray = []
			for species in city_tools.seen:
				lines.append(CityTools.SPECIES[species])
			discoveries.text = "\n".join(lines) if not lines.is_empty() else "Пока нет встреченных видов"
			content.add_child(discoveries)
			if not antimemetic.seen.is_empty():
				var hidden_heading := Label.new()
				hidden_heading.text = "Эмоты"
				content.add_child(hidden_heading)
				var hidden_entries := Label.new()
				var names: PackedStringArray = []
				for species in antimemetic.seen:
					names.append(AM.SPECIES[species])
				hidden_entries.text = "\n".join(names)
				content.add_child(hidden_entries)
		"REALITY_STAMP":
			for ability in ["GLOW", "FLY"]:
				var button := Button.new()
				button.text = ability + " · доступно %d" % ability_bank.amount(ENTITY_ID, ability)
				button.pressed.connect(_select_stamp.bind(ability))
				content.add_child(button)
			var hint := Label.new()
			hint.text = "T: нанести выбранный временный эффект на ближайшее существо."
			content.add_child(hint)
		"GRAVITY_GUN":
			var hint := Label.new()
			hint.text = "U: притянуть ближайший груз или подтянуться к тяжёлой опоре."
			content.add_child(hint)
	var close := Button.new()
	close.text = "Закрыть"
	close.pressed.connect(_city_tool_panel.hide)
	content.add_child(close)
	_city_tool_panel.show()
	apply_player_input(Vector2.ZERO)
	return true


func _select_stamp(ability: String) -> void:
	_stamp_choice = ability
	_city_tool_panel.hide()


func _bank_open() -> bool:
	return ori.ownership > 0 or tamagotchi_owned or "REALITY_STAMP" in city_tools.owned


func _near_live_artifact_target(target: EntityBody) -> bool:
	return target != null and target.get_parameter("alive") and target.visible and not target.stowed \
		and not target.is_carried() and target.location_id == _entity_location(actor.position) \
		and _within_reach(target.position, target.motion.elevation)


func _stamp_target_allowed(target: EntityBody) -> bool:
	return _near_live_artifact_target(target) and target.record.category in OriCatalog.FORMS


func stamp_ability(target_id: String, ability: String) -> bool:
	if "REALITY_STAMP" not in city_tools.owned or ability not in ["GLOW", "FLY"] or ability_bank.amount(ENTITY_ID, ability) < 1 or not (actor as EntityBody).accepts_player_input():
		return false
	var target := entities.get_entity(target_id) as EntityBody
	if not _stamp_target_allowed(target) or (not city_tools.stamped.has(target_id) and city_tools.stamped.size() >= 12):
		return false
	city_tools.stamped[target_id] = {"ability": ability, "remaining": CityTools.STAMP_SECONDS}
	target.temporary_ability = ability
	return true


func _stamp_nearest() -> bool:
	for id in entities.list_ids():
		if stamp_ability(id, _stamp_choice):
			return true
	return false


func _tick_stamps(delta: float) -> void:
	for id in city_tools.stamped.keys():
		var target := entities.get_entity(id) as EntityBody
		var grant: Dictionary = city_tools.stamped[id]
		grant["remaining"] = maxf(0.0, float(grant["remaining"]) - delta * (target.local_time_scale() if target != null else 1.0))
		if target == null or grant["remaining"] <= 0.0:
			if target != null:
				target.temporary_ability = ""
			city_tools.stamped.erase(id)
		else:
			target.temporary_ability = grant["ability"]


func gravity_pull(target_id: String = "") -> bool:
	if "GRAVITY_GUN" not in city_tools.owned or not (actor as EntityBody).accepts_player_input() or actor.is_attached():
		return false
	var closest: EntityBody
	var distance := 190.0
	for id in entities.list_ids():
		var target := entities.get_entity(id) as EntityBody
		if target == null or target.stowed or target == actor or target.is_attached() or target.has_passenger() or target.location_id != _entity_location(actor.position) or target.record.category not in ["prop", "fridge"] or (not target_id.is_empty() and target_id != id):
			continue
		if id in [Meadows.PLANK_ID, City.BENCH, LAKE_STONE_ID, BRIDGE_YETI_ID]:
			continue
		var gap: float = target.position.distance_to(actor.position)
		if gap < distance and gap > target.foot_radius() + actor.foot_radius() + 3.0 and absf(target.motion.elevation - actor.motion.elevation) <= 35.0:
			closest = target
			distance = gap
	if closest == null:
		if not target_id.is_empty():
			return false
		return (waterfall_guardian != null and waterfall_guardian.pull_to_anchor()) or _mountain_anchor_pull()
	var direction_to_actor: Vector2 = (actor.position - closest.position).normalized()
	var mass := closest._total_mass()
	if mass > 3.0:
		return actor.apply_impulse(-direction_to_actor * 145.0, 18.0)
	return closest.apply_impulse(direction_to_actor * 115.0 * mass, 20.0)


func _machine_on_plaza() -> bool:
	var fridge := entities.get_entity(YUKI_FRIDGE) as EntityBody
	if fridge == null or fridge.is_attached() or not City.PLAZA.has_point(fridge.position) or not yuki.running:
		return false
	for rule in yuki.rules:
		if rule["enabled"] and rule["action"] == "SPAWN_CAT" and rule["host"] == YUKI_FRIDGE:
			return true
	return false


func _tick_mouse(delta: float) -> void:
	var person := entities.get_entity(PASSERBY) as EntityBody
	if person == null:
		return
	if _machine_on_plaza() and City.PLAZA.has_point(person.position) and person.record.category == "resident" and not person.is_attached() and not person.has_passenger() and person.get_parameter("alive"):
		var size: float = person.get_parameter("size")
		if person.set_parameter("size", 0.55):
			city_tools.mouse_size = size
			city_tools.mouse_time = 0.0
			person.record.category = "mouse"
			person.refresh_form_marker()
	if person.record.category != "mouse":
		return
	if _machine_on_plaza():
		city_tools.mouse_time = 0.0
		return
	city_tools.mouse_time = minf(10.0, city_tools.mouse_time + delta)
	if city_tools.mouse_time < 5.0 or person.is_attached() or person.has_passenger():
		return
	if is_equal_approx(float(person.get_parameter("size")), 0.55) and not person.set_parameter("size", city_tools.mouse_size):
		return
	person.record.category = "resident"
	person.refresh_form_marker()
	city_tools.mouse_size = 0.0
	city_tools.mouse_time = 0.0


func _cleanup_yuki_cats(delta: float) -> void:
	if yuki.has_active_cat_rule():
		city_tools.cleanup = 0.0
		return
	city_tools.cleanup = minf(10.0, city_tools.cleanup + delta)
	if city_tools.cleanup < 1.0:
		return
	city_tools.cleanup = 0.0
	for id in city_tools.cat_sizes.keys():
		var cat := entities.get_entity(id) as EntityBody
		if cat == null:
			city_tools.cat_sizes.erase(id)
			continue
		# Deliberate edits, installed scripts, attachments or permanent modules
		# protect this individual from mass normalization.
		var untouched: bool = cat.record.category == "cat" and is_equal_approx(float(cat.get_parameter("size")), float(city_tools.cat_sizes[id])) and cat.get_parameter("speed") == 2.0 and cat.get_parameter("luna_relation") == "NEUTRAL" and cat.get_parameter("behavior_mode") == "WANDER" and cat.get_parameter("ai_enabled") and cat.get_parameter("control_source") == "NONE" and cat.get_parameter("color") == Color("b790dd") and is_equal_approx(float(cat.get_parameter("mass")), 1.0) and is_zero_approx(float(cat.get_parameter("bounciness"))) and is_equal_approx(float(cat.get_parameter("gravity_scale")), 1.0) and not cat.get_parameter("pickable") and not cat.get_parameter("rideable") and cat.record.get_components().is_empty() and not city_tools.stamped.has(id) and not cat.is_attached() and not cat.has_passenger() and not yuki.rules.any(func(rule): return rule["host"] == id)
		city_tools.cat_sizes.erase(id)
		if untouched:
			entities.unregister_entity(id)
			cat.queue_free()
		return


func _tick_ori_helper() -> void:
	if _friend_at_cafe(City.ORI):
		return
	if ori.ownership != 1 or city_tools.ori_stage == 0 or city_tools.ori_stage == 3:
		return
	var friend_body := entities.get_entity(City.ORI) as EntityBody
	if friend_body == null or friend_body.is_attached() or friend_body.has_passenger() or not friend_body.get_parameter("ai_enabled") or not friend_body.get_parameter("alive"):
		return
	if city_tools.ori_stage == 1:
		if City.SHOP.has_point(friend_body.position):
			friend_body.autonomous_destination = ORI_EXIT
			if friend_body.position.distance_to(ORI_EXIT) < 8.0 and not _spawn_is_occupied(Vector2(5165, 630), 0.0):
				friend_body.position = Vector2(5165, 630)
				friend_body.motion.reset_on_surface(friend_body.position, 0.0)
				friend_body.location_id = City.CITY_ID
		elif City.SOUTH.has_point(friend_body.position) or City.PLAZA.has_point(friend_body.position):
			friend_body.autonomous_destination = ORI_PLAZA
			if friend_body.position.distance_to(ORI_PLAZA) < 8.0:
				friend_body.autonomous_destination = Vector2.INF
				city_tools.ori_stage = 2
	if city_tools.ori_stage != 2 or not City.PLAZA.has_point(friend_body.position):
		return
	if actor.is_riding() and City.PLAZA.has_point(actor.position) and actor.position.distance_to(friend_body.position) < 160.0:
		var carrier := actor._carrier as EntityBody
		if carrier != null and carrier.entity_id.begins_with(ORI_CREATED_PREFIX) and carrier.has_active_ability("FLY") and carrier.motion.elevation > 18.0:
			city_tools.ori_stage = 3
			ori.ownership = 2
			social.complete("ORI")
			$Interface/SaveNotice.text = "Ори: Он правда умеет летать! Каталог теперь твой."


const LEIA_ID := "F1_LEIA"
const LEIA_START := Vector2(1955, -28)
const LEIA_EXIT := Vector2(2058, -28)
const LEIA_TURTLE := "F1_TURTLE"
const LEIA_SEAT := Vector2(1910, -28)
const FRIEND_EXTRA := [
	{"id": LEIA_ID, "category": "leia", "label": "Лея", "material": "FABRIC", "point": LEIA_START},
	{"id": LEIA_TURTLE, "category": "turtle", "label": "Черепашка", "material": "FABRIC", "point": Vector2(1855, -28)},
	{"id": "F1_FOX", "category": "fox", "label": "Лисёнок", "material": "FABRIC", "point": Vector2(1990, -28)},
	{"id": "F1_TROLLIK", "category": "trollik", "label": "Троллик", "material": "FABRIC", "point": Vector2(2026, -28)},
]
const CAFE_TALK := Vector2(5620, 365)
# RE11: temporary shelter on the existing cafe floor, beyond the table edge.
const CAFE_BREAD_HIDE_POINT := Vector2(5720, 352)
const CAFE_BREAD_ESCAPE := Rect2(5680, 330, 92, 48)
const CAFE_SEATS := [Vector2(5645, 280), Vector2(5645, 330), Vector2(5690, 370), Vector2(5750, 370), Vector2(5795, 330), Vector2(5795, 280), Vector2(5690, 255), Vector2(5750, 255)]
const CAFE_GATHER_SECONDS := 1.8
const CAFE_SEATING_GRACE := 3.0
var leia_turtle_seen := false
var leia_free := false
var tamagotchi_owned := false
const TAMAGOTCHI_PET := EntityBody.COMPOSED_PET_ID
const TamagotchiCare = preload("res://scripts/skeleton/tamagotchi_care_2d.gd")
var _tamagotchi_care := TamagotchiCare.new()
const TAMAGOTCHI_FORMS := {"cat": "Котик", "fox": "Лисичка"}
const TamagotchiPanel = preload("res://scripts/skeleton/tamagotchi_panel_2d.gd")
var _tamagotchi_panel: PanelContainer
const LeiaCapsuleCare = preload("res://scripts/skeleton/leia_capsule_care.gd")
var _leia_care := LeiaCapsuleCare.new()
const LeiaCapsulePanel = preload("res://ui/meadows_slice/meadow_tamagotchi_shell.gd")
const LeiaCapsuleArt = preload("res://scripts/meadows/leia_capsule_art.gd")
var _leia_capsule_panel: LeiaCapsulePanel
var _leia_capsule_arc: Sprite2D
# A recalled entity is absent from the live registry; its complete record travels in saves.
# Slot identity is separate from the durable identity of a created animal.
var _created_pet_id := ""
var _created_pet_serial := 0
var _world_pet_id := ""
var _selecting_world_pet := false
var evening_stage := 0
var evening_origins: Dictionary = {}
var _evening_delay := 0.0
var _evening_panel: PanelContainer
var _initial_friend_extra: Array[Dictionary] = []


func _friend_ids() -> Array[String]:
	return [City.YUKI, City.ORI, Life.MIA_ID, LEIA_ID, City.TOFFI, Visits.ONI_ID]


func _setup_friend_extra() -> void:
	for definition in FRIEND_EXTRA:
		var body := spawn_entity(definition, definition["point"], 0.0)
		if body == null:
			push_error("Could not place " + definition["id"])
			continue
		body.set_parameter("behavior_mode", "IDLE")
		body.set_parameter("speed", 1.0)
		if definition["id"] != LEIA_ID:
			body.set_parameter("size", 0.65)
	for state in make_snapshot()["entities"]:
		if FRIEND_EXTRA.any(func(definition): return definition["id"] == state["id"]):
			_initial_friend_extra.append(state.duplicate(true))
	_evening_panel = PanelContainer.new()
	_evening_panel.position = Vector2(40, 80)
	$Interface.add_child(_evening_panel)
	_evening_panel.hide()
	_tamagotchi_panel = TamagotchiPanel.new()
	$Interface.add_child(_tamagotchi_panel)
	_leia_capsule_panel = LeiaCapsulePanel.new()
	$Interface.add_child(_leia_capsule_panel)
	_leia_capsule_panel.dismissed.connect(_leia_capsule_panel.hide)
	_leia_capsule_panel.care_requested.connect(_leia_capsule_care)


func _tick_leia() -> void:
	if not observation_fixture or _friend_at_cafe(LEIA_ID):
		return
	var leia := entities.get_entity(LEIA_ID) as EntityBody
	var turtle := entities.get_entity(LEIA_TURTLE) as EntityBody
	if leia == null or turtle == null:
		return
	var evening := world_clock.phase() in [WorldClock.Phase.EVENING, WorldClock.Phase.NIGHT]
	# RE13: after the original crowd has physically dispersed, the same turtle
	# has its own walk. Music and edited AI retain precedence.
	turtle.autonomous_destination = Vector2.INF
	if _attraction.remaining <= 0.0 and _schedule_available(turtle) and turtle._can_act() \
			and turtle.root_remaining <= 0.0 and turtle.sink_remaining <= 0.0:
		if leia_free:
			turtle.autonomous_destination = FriendRoutes.next_point(turtle.position, FriendRoutes.LEIA_TURTLE_PATH, evening)
		elif not leia_turtle_seen and turtle.position.distance_to(LEIA_SEAT) >= 8.0:
			turtle.autonomous_destination = LEIA_SEAT
		if not leia_turtle_seen and turtle.position.distance_to(LEIA_SEAT) < 8.0 \
				and actor.position.distance_to(leia.position) < 90.0 and actor.position.distance_to(turtle.position) < 110.0:
			leia_turtle_seen = true
	if not _schedule_available(leia):
		leia.autonomous_destination = Vector2.INF
		return
	if leia_free:
		leia.autonomous_destination = FriendRoutes.next_point(leia.position, FriendRoutes.LEIA_PATH, world_clock.phase() in [WorldClock.Phase.EVENING, WorldClock.Phase.NIGHT])
		return
	# The original crowd blocks the root only while physically occupying
	# Leia's route. Music, illusion, carrying and size/elevation edits all
	# use the same test and let Leia reach the exit under her own movement.
	var blocked := _leia_crowd_blocks(leia, "F1_FOX") or _leia_crowd_blocks(leia, "F1_TROLLIK")
	leia.autonomous_destination = Vector2.INF if blocked else LEIA_EXIT
	if leia.position.distance_to(LEIA_EXIT) < 8.0 and leia.motion.grounded:
		leia_free = true
		leia.autonomous_destination = Vector2.INF


func _leia_crowd_blocks(leia: EntityBody, identity: String) -> bool:
	var animal := entities.get_entity(identity) as EntityBody
	if animal == null or not animal.visible or animal.stowed or animal.vortex_captured or not animal.get_parameter("alive"):
		return false
	var height := animal.motion.elevation - leia.motion.elevation
	if height >= leia.body_height() or height + animal.body_height() <= 0.0:
		return false
	var nearest := Geometry2D.get_closest_point_to_segment(animal.position, leia.position, LEIA_EXIT)
	return nearest.distance_to(animal.position) < leia.foot_radius() + animal.foot_radius() + 5.0


func _sync_leia_pose() -> void:
	if not observation_fixture:
		return
	var leia := entities.get_entity(LEIA_ID) as EntityBody
	if leia == null or not is_instance_valid(leia._marker):
		return
	# Placeholder silhouette only. Collision, size and color are unchanged.
	var buried := not leia_free and not _friend_at_cafe(LEIA_ID) and leia.position.distance_to(LEIA_START) < 25.0
	leia._marker.polygon = PackedVector2Array([Vector2(-12, 0), Vector2(-12, -16), Vector2(-4, -16), Vector2(-4, -5), Vector2(4, -5), Vector2(4, -19), Vector2(12, -19), Vector2(12, 0)]) if buried else PackedVector2Array([Vector2(-12, 0), Vector2(-12, -18), Vector2(0, -32), Vector2(12, -18), Vector2(12, 0)])


# RE13: recognition depends on the original bodies meeting in F3, rather
# than a spawned animal, a reward, or a remembered player quest.
func _leia_reunion_line() -> String:
	if not observation_fixture or _friend_at_cafe(LEIA_ID):
		return ""
	var leia := entities.get_entity(LEIA_ID) as EntityBody
	var turtle := entities.get_entity(LEIA_TURTLE) as EntityBody
	if not _friend_available(leia) or not leia._can_act() or turtle == null or not turtle.visible \
			or not turtle.get_parameter("alive") or turtle.stowed or turtle.vortex_captured or turtle.is_attached() \
			or not turtle.motion.grounded or not QuietRegions.FOREST.has_point(leia.position) \
			or not QuietRegions.FOREST.has_point(turtle.position):
		return ""
	if leia.position.distance_to(turtle.position) > 85.0 or absf(leia.motion.elevation - turtle.motion.elevation) > 12.0:
		return ""
	return "Лея: О, это же наша черепашка! И ты сюда добралась."


func _leia_action() -> String:
	if not observation_fixture or not actor.motion.grounded:
		return ""
	var leia := entities.get_entity(LEIA_ID) as EntityBody
	if not _friend_available(leia) or actor.is_attached() or _entity_location(actor.position) != _entity_location(leia.position) or not _within_reach(leia.position, leia.motion.elevation) or _friend_at_cafe(LEIA_ID):
		return ""
	if not _leia_reunion_line().is_empty():
		return "Поговорить о черепашке"
	if leia_free and not tamagotchi_owned:
		return "Поговорить с освободившейся Леей"
	if not social.meetings.has("LEIA"):
		return "Посмотреть на черепашку с Леей" if leia_turtle_seen else "Поговорить с Леей"
	return ""


func _interact_leia() -> bool:
	var action := _leia_action()
	if action.is_empty():
		return false
	var reunion := _leia_reunion_line()
	if action == "Поговорить о черепашке":
		social.complete("LEIA")
		$Interface/SaveNotice.text = reunion
		return true
	if action == "Поговорить с Леей":
		$Interface/SaveNotice.text = "Лея: Привет! Видишь черепашку? Давай дадим ей немного места."
		return true
	social.complete("LEIA")
	if action == "Поговорить с освободившейся Леей":
		tamagotchi_owned = true
		_active_city_tool = "tamagotchi"
		$Interface/SaveNotice.text = "Лея: Я их обожаю. Но иногда хотелось бы иметь хотя бы полметра личного пространства. Получено: Покебол."
	else:
		$Interface/SaveNotice.text = "Лея: Смотри, черепашка добралась!"
	return true



func spawn_entity(definition: Dictionary, point: Vector2, height: float) -> EntityBody:
	if str(definition.get("id", "")).begins_with(TAMAGOTCHI_PET):
		return null
	return super.spawn_entity(definition, point, height)


func _created_pet_identity(serial: int) -> String:
	return TAMAGOTCHI_PET if serial == 1 else "%s_%d" % [TAMAGOTCHI_PET, serial]


func _created_pet_generation(identity: String) -> int:
	if identity == TAMAGOTCHI_PET:
		return 1
	var prefix := TAMAGOTCHI_PET + "_"
	if not identity.begins_with(prefix):
		return 0
	var suffix := identity.trim_prefix(prefix)
	if not suffix.is_valid_int():
		return 0
	var generation := int(suffix)
	return generation if generation >= 2 and generation <= 999999 and str(generation) == suffix else 0


func _created_pet() -> EntityBody:
	return entities.get_entity(_created_pet_id) as EntityBody if not _created_pet_id.is_empty() else null


func pet_configuration() -> Dictionary:
	var companion := _world_pet()
	if companion != null:
		return {"form": companion.record.category, "color": companion.get_parameter("color"),
			"size": companion.get_parameter("size"), "name": companion.record.display_name,
			"stowed": companion.stowed, "alive": companion.get_parameter("alive"), "suspended": companion.life_suspended_remaining > 0.0}
	var pet := _created_pet()
	if pet != null:
		return {"form": pet.record.category, "color": pet.get_parameter("color"), "size": pet.get_parameter("size"),
			"stowed": pet.stowed, "alive": pet.get_parameter("alive"), "suspended": pet.life_suspended_remaining > 0.0}
	return {"form": "cat", "color": Color("b790dd"), "size": 0.8}


func _pet_tool_available() -> bool:
	return observation_fixture and ecology_fixture and tamagotchi_owned and (actor as EntityBody).accepts_player_input() \
		and not is_instance_valid(_debug_editor) and not forest_dream_active() and not is_inside_backpack() \
		and _portal_journey.stage == PortalJourney.Stage.IDLE and visible


func _world_pet() -> EntityBody:
	return entities.get_entity(_world_pet_id) as EntityBody if not _world_pet_id.is_empty() else null


func has_tamagotchi_pet() -> bool:
	return not _world_pet_id.is_empty() or not _created_pet_id.is_empty()


func _world_pet_species(identity: String, category: String) -> bool:
	return identity not in [BRIDGE_YETI_ID, PASSERBY, City.RAY] \
		and (identity == WaterfallGuardian.ID and category == AxolotlGuard.CATEGORY \
		or category in HeroProfile.ANIMALS and category not in ["glitch_fox", "return_cat", "double_rabbit"])


func _tamagotchi_can_bind(body: EntityBody) -> bool:
	if body == null or not _world_pet_species(body.entity_id, body.record.category) or body != _wand_target(body.entity_id) \
			or not body.visible or not body.get_parameter("alive") or body.stowed or body.vortex_captured \
			or body.magic_stasis_remaining > 0.0 or not body.motion.grounded or body.is_attached() or body.has_passenger() \
			or _phase_scene(body.position) != _phase_scene(actor.position) or not _within_reach(body.position, body.motion.elevation):
		return false
	if body.get_parameter("asleep"):
		return true
	if body is AxolotlGuard:
		return not waterfall_guardian._is_hostile(body)
	return body.get_parameter("luna_relation") != "HOSTILE" and body.alchemy_social_mode() != "RAGE" \
		and (body.get_parameter("behavior_mode") != "CHASE" or body.get_parameter("target_group") != "LUNA")


func _world_pet_at(pointer: Vector2) -> EntityBody:
	var closest: EntityBody
	var best := INF
	for identity in entities.list_ids():
		var body := entities.get_entity(identity) as EntityBody
		if not _tamagotchi_can_bind(body):
			continue
		var center := body.position - Vector2(0, body.motion.elevation + body.body_height() * 0.35)
		var distance := pointer.distance_squared_to(center)
		if distance < best and distance <= pow(maxf(12.0, body.foot_radius()), 2.0):
			closest = body
			best = distance
	return closest


func begin_world_pet_selection() -> bool:
	if not _pet_tool_available() or has_tamagotchi_pet():
		return false
	_selecting_world_pet = true
	_tamagotchi_panel.hide()
	_cancel_cursor_drag()
	apply_player_input(Vector2.ZERO)
	$Interface/SaveNotice.text = "Выбери существо рядом с Луной · Esc — отмена"
	return true


func _finish_world_pet_selection() -> void:
	_selecting_world_pet = false
	$Interface/SaveNotice.text = ""
	_open_tamagotchi()


func tamagotchi_bind(identity: String) -> bool:
	var body := entities.get_entity(identity) as EntityBody
	if not _pet_tool_available() or has_tamagotchi_pet() or not _tamagotchi_can_bind(body):
		return false
	_world_pet_id = identity
	_tamagotchi_care = TamagotchiCare.new()
	body.companion_owner = ENTITY_ID
	body.companion_mood = _tamagotchi_care.mood
	return true


func _active_companion() -> EntityBody:
	return _world_pet() if not _world_pet_id.is_empty() else _created_pet()


func tamagotchi_release() -> bool:
	var body := _active_companion()
	if not _pet_tool_available() or body == null or not body.get_parameter("alive"):
		return false
	if body.stowed:
		if not _toggle_companion(body):
			return false
	elif not _can_recall_companion(body) or not _companion_nearby(body):
		return false
	body.companion_owner = ""
	body.companion_mood = 1.0
	_world_pet_id = ""
	_created_pet_id = ""
	_tamagotchi_care = TamagotchiCare.new()
	return true


func _companion_nearby(body: EntityBody) -> bool:
	return _phase_scene(body.position) == _phase_scene(actor.position) and _within_reach(body.position, body.motion.elevation)


func _can_recall_companion(body: EntityBody) -> bool:
	return body.get_parameter("alive") and body.motion.grounded and not body.is_attached() and not body.has_passenger() \
		and not body.vortex_captured and body.magic_stasis_remaining <= 0.0 \
		and body._is_dry(body.position, body.motion.elevation) \
		and body.motion._has_support(body.position, body.motion.elevation, _decks, true) \
		and not city_tools.stamped.has(body.entity_id) and not yuki.rules.any(func(rule): return rule["host"] == body.entity_id)


func _toggle_companion(body: EntityBody) -> bool:
	if body.stowed:
		if not actor.motion.grounded or actor.is_attached():
			return false
		var point := _pet_spawn_point(body)
		var height: float = actor.motion.elevation
		if not point.is_finite() or not body.motion.start_on_safe_support(point, height, body.surfaces):
			return false
		_place_friend(body, point, height)
		body.set_stowed(false)
		return true
	if not _can_recall_companion(body) or not _companion_storage_is_safe(body):
		return false
	# Hidden bodies use permanent support for snapshots even when the district
	# of recall later changes. Their next real placement happens on summon.
	_place_friend(body, SPAWN, 0.0)
	body.set_stowed(true)
	_phase_history.forget(body.entity_id)
	commands.clear_history()
	return true


func _companion_storage_is_safe(body: EntityBody) -> bool:
	return body.motion._has_support(SPAWN, 0.0, _decks, true) \
		and body.fits_walls_at(SPAWN, 0.0, body.foot_radius()) and body._is_dry(SPAWN, 0.0)


func _pet_spawn_point(body: EntityBody) -> Vector2:
	var height: float = actor.motion.elevation
	for offset in [Vector2(42, 0), Vector2(-42, 0), Vector2(0, 42), Vector2(0, -42), Vector2(58, 48), Vector2(-58, 48), Vector2(58, -48), Vector2(-58, -48)]:
		var point: Vector2 = actor.position + offset
		if _phase_scene(point) != _phase_scene(actor.position) or not _friend_safe(body, point, height):
			continue
		return point
	return Vector2.INF


func tamagotchi_configure(form: String, color: Color, size: float) -> bool:
	if not _pet_tool_available() or not _world_pet_id.is_empty() or not TAMAGOTCHI_FORMS.has(form) or not parameters.normalize(form, "color", color)["ok"] or not parameters.normalize(form, "size", size)["ok"]:
		return false
	var pet := _created_pet()
	if pet != null:
		return false # Existing companions are never reconfigured by the device.
	if not actor.motion.grounded or actor.is_attached() or entities.count_live() >= _entity_limit():
		return false
	if not _created_pet_id.is_empty() or _created_pet_serial >= 999999:
		return false
	var next_serial := _created_pet_serial + 1
	var identity := _created_pet_identity(next_serial)
	if entities.get_entity(identity) != null or entities.was_deleted(identity):
		return false
	pet = _build_entity({"id": identity, "category": form, "label": "Питомец Луны", "material": "FABRIC"})
	if pet == null:
		return false
	pet.set_parameter("luna_relation", "FRIEND")
	pet.set_parameter("behavior_mode", "FOLLOW")
	pet.set_parameter("target_group", "LUNA")
	pet.set_parameter("follow_distance", 1.0)
	if not pet.restore_movement({"size": size, "speed": pet.get_parameter("speed")}) or not pet.set_parameter("color", color):
		pet.free()
		return false
	var point := _pet_spawn_point(pet)
	if not point.is_finite() or not pet.motion.start_on_safe_support(point, actor.motion.elevation, pet.surfaces):
		pet.free()
		return false
	pet.position = point
	pet.location_id = _entity_location(point)
	if not entities.register_entity(pet.entity_id, pet, _target_group(pet)):
		pet.free()
		return false
	_created_pet_id = pet.entity_id
	_created_pet_serial = next_serial
	_tamagotchi_care = TamagotchiCare.new()
	pet.companion_owner = ENTITY_ID
	pet.companion_mood = _tamagotchi_care.mood
	add_child(pet)
	return true


func tamagotchi_care_status() -> Dictionary:
	var pet := _active_companion()
	if pet == null:
		return {}
	return {"health": float(pet.get_parameter("health")) / maxf(1.0, float(pet.get_parameter("max_health"))),
		"fullness": _tamagotchi_care.hunger_remaining / TamagotchiCare.FED_SECONDS,
		"mood": _tamagotchi_care.mood,
		"hungry": _tamagotchi_care.hunger_remaining <= TamagotchiCare.HUNGRY_WARNING_SECONDS}


func tamagotchi_care_action(action: String) -> bool:
	var pet := _active_companion()
	if not _pet_tool_available() or pet == null or not pet.get_parameter("alive") or not _tamagotchi_care.interact(action):
		return false
	if action == "treat":
		pet.heal_body(TamagotchiCare.FEED_HEAL)
	pet.companion_mood = _tamagotchi_care.mood
	return true


func _tick_tamagotchi_care(delta: float) -> void:
	if delta <= 0.0 or not visible:
		return
	var personal := entities.get_entity(_leia_care.personal_id) as EntityBody
	if is_instance_valid(personal) and personal.get_parameter("alive"):
		_leia_care.advance(delta)
		personal.set_capsule_care(true,_leia_care.energy,_leia_care.mood)
	var pet := _active_companion()
	if pet != null and pet.stowed and pet != personal and pet.get_parameter("alive"):
		_tamagotchi_care.advance(delta)
		pet.companion_mood = _tamagotchi_care.mood


func tamagotchi_install(ability: String) -> bool:
	if not _pet_tool_available() or ability not in ["GLOW", "FLY", "DUPLICATE"]:
		return false
	var pet := _active_companion()
	if pet == null or pet.stowed or not pet.get_parameter("alive") or not _companion_nearby(pet):
		return false
	return _install_banked_ability(pet, ability)


func toggle_tamagotchi() -> bool:
	if not _pet_tool_available():
		return false
	var pet := _active_companion()
	return _open_tamagotchi() if pet == null else _toggle_companion(pet)


func _open_tamagotchi() -> bool:
	if not _pet_tool_available() or not is_instance_valid(_tamagotchi_panel):
		return false
	_active_city_tool = "tamagotchi"
	_tamagotchi_panel.open_for(self)
	apply_player_input(Vector2.ZERO)
	return true


func _capsule_is_full() -> bool:
	var pet := _active_companion()
	return is_instance_valid(pet) and pet.stowed


func _open_leia_capsule() -> bool:
	if not _pet_tool_available() or not is_instance_valid(_leia_capsule_panel) or is_instance_valid(_leia_capsule_arc):
		return false
	_cancel_cursor_drag()
	_active_city_tool = "tamagotchi"
	apply_player_input(Vector2.ZERO)
	if not _capsule_is_full():
		_leia_capsule_panel.present_capsule("")
	else:
		var pet := _active_companion()
		_claim_capsule_pet(pet)
		_leia_capsule_panel.present_capsule(pet.record.display_name, LeiaCapsuleArt.portrait(pet),
			_leia_hp(pet),_leia_care.energy,_leia_care.mood)
	return true


func _leia_hp(pet: EntityBody) -> float:
	return float(pet.get_parameter("health"))/maxf(1.0,float(pet.get_parameter("max_health")))


func _claim_capsule_pet(pet: EntityBody) -> void:
	var previous := entities.get_entity(_leia_care.personal_id) as EntityBody
	if _leia_care.adopt(pet.entity_id) and is_instance_valid(previous) and previous != pet:
		previous.set_capsule_care(false)
	pet.set_capsule_care(true,_leia_care.energy,_leia_care.mood)


func _leia_capsule_care(action: String) -> void:
	if not _capsule_is_full() or not _pet_tool_available(): return
	var pet := _active_companion()
	if not pet.get_parameter("alive") or not _leia_care.interact(action): return
	if action == "treat": pet.heal_body(LeiaCapsuleCare.FEED_HEAL)
	pet.set_capsule_care(true,_leia_care.energy,_leia_care.mood)
	_leia_capsule_panel.update_meters(_leia_hp(pet),_leia_care.energy,_leia_care.mood)
	_leia_capsule_panel.react_to_care(action)


func _capsule_wildlife(identity: String, category: String) -> bool:
	# Story participants and transport anchors cannot be removed from their quest scene.
	return identity not in [ENTITY_ID,BRIDGE_YETI_ID,PASSERBY,City.RAY] \
		and category not in ["player","leia","yuki","mia","ori","oni","toffi","chibi_luna","oracle","resident","administrator","wand"]


func _capsule_capture_allowed(pet: EntityBody) -> bool:
	return is_instance_valid(pet) and _capsule_wildlife(pet.entity_id,pet.record.category) \
		and pet.record.has_role("CREATURE") and pet.visible and not pet.stowed \
		and not pet.accepts_player_input() and _companion_nearby(pet) and _can_recall_companion(pet) \
		and _companion_storage_is_safe(pet) and pet.entity_id not in backpack.items


func _capsule_pick(pointer: Vector2) -> EntityBody:
	var chosen: EntityBody
	var best := INF
	for identity: String in entities.list_ids():
		var pet := entities.get_entity(identity) as EntityBody
		if not _capsule_capture_allowed(pet): continue
		var gap := pointer-(pet.position-Vector2(0,pet.motion.elevation+pet.body_height()*.43))
		var radius := maxf(18.0,pet.foot_radius()*1.22)
		if gap.length_squared() < best and Vector2(gap.x/radius,gap.y/maxf(radius,pet.body_height()*.50)).length_squared() <= 1.0:
			chosen = pet
			best = gap.length_squared()
	return chosen


func apply_leia_capsule(pointer: Vector2) -> bool:
	if not _pet_tool_available() or not pointer.is_finite() or not actor.motion.grounded \
			or actor.is_attached() or is_instance_valid(_leia_capsule_arc) or _active_city_tool != "tamagotchi":
		return false
	var stored := _active_companion()
	if _capsule_is_full():
		var height: float = actor.motion.elevation
		var point := _capsule_land_point(stored,pointer+Vector2(0,height),height)
		if not point.is_finite(): return false
		return _throw_leia_capsule(point-Vector2(0,height),true,_capsule_release_at.bind(stored,point,height))
	var target := _capsule_pick(pointer)
	if target == null or (stored != null and stored != target): return false
	return _throw_leia_capsule(target.position-Vector2(0,target.motion.elevation+target.body_height()*.45),
		false,_capsule_capture.bind(target))


func _capsule_land_point(pet: EntityBody, aimed: Vector2, height: float) -> Vector2:
	for radius: float in [0.0,18.0,36.0,54.0]:
		for i in (1 if is_zero_approx(radius) else 8):
			var spot := aimed + Vector2.from_angle(i*TAU/8.0)*radius
			if _capsule_safe_landing(pet,spot,height): return spot
	return Vector2.INF


func _capsule_safe_landing(pet: EntityBody, point: Vector2, height: float) -> bool:
	return _phase_scene(point) == _phase_scene(actor.position) and _within_reach(point,height) \
		and point.distance_to(actor.position) >= actor.foot_radius()+pet.foot_radius()+5.0 \
		and _friend_safe(pet,point,height)


func _throw_leia_capsule(target: Vector2, full: bool, on_arrival: Callable) -> bool:
	var start: Vector2 = actor.position-Vector2(0,actor.motion.elevation+29)
	var arc := Sprite2D.new()
	_leia_capsule_arc = arc
	arc.texture = LeiaCapsuleArt.texture(full)
	arc.scale = Vector2.ONE*28.0/float(arc.texture.get_width())
	arc.z_index = 20
	arc.position = start
	add_child(arc)
	var toss := arc.create_tween()
	toss.tween_method(func(t: float):
		arc.position = start.lerp(target,t)-Vector2(0,sin(t*PI)*27.0)
		arc.rotation = sin(t*PI)*.4
	,0.0,1.0,.24)
	toss.tween_callback(func():
		arc.queue_free()
		_leia_capsule_arc = null
		if _pet_tool_available() and _active_city_tool == "tamagotchi": on_arrival.call()
	)
	return true


func _capsule_capture(pet: EntityBody) -> void:
	var old := _active_companion()
	if _capsule_is_full() or not _capsule_capture_allowed(pet) or (old != null and old != pet): return
	if old == null:
		_world_pet_id = pet.entity_id
		_tamagotchi_care = TamagotchiCare.new()
	_claim_capsule_pet(pet)
	_place_friend(pet,SPAWN,0.0)
	pet.set_stowed(true)
	_phase_history.forget(pet.entity_id)
	commands.clear_history()
	queue_redraw()


func _capsule_release_at(pet: EntityBody, point: Vector2, height: float) -> void:
	if not _capsule_is_full() or _active_companion() != pet or not _capsule_safe_landing(pet,point,height):
		return
	_place_friend(pet,point,height)
	pet.set_stowed(false)
	pet.companion_owner = ""
	pet.companion_mood = 1.0
	_world_pet_id = ""
	_created_pet_id = ""
	_tamagotchi_care = TamagotchiCare.new()


func _friend_at_cafe(id: String) -> bool:
	return evening_stage in [2, 3] or (evening_stage == 4 and evening_origins.has(id))


func _friend_available(body: EntityBody) -> bool:
	return body != null and body.magic_stasis_remaining <= 0.0 and body.visible and body.get_parameter("alive") and body.get_parameter("ai_enabled") and not body.is_attached() and not body.has_passenger() and body.motion.grounded


func _friend_safe(body: EntityBody, point: Vector2, height: float, ignore: Array = []) -> bool:
	if not body.motion._has_support(point, height, body.surfaces, true) or not body.fits_walls_at(point, height, body.foot_radius()) or not body._is_dry(point, height):
		return false
	for id in entities.list_ids():
		if id == body.entity_id or id in ignore:
			continue
		var other := entities.get_entity(id) as EntityBody
		if _placement_overlaps(body, point, height, other):
			return false
	return true


# Ordinary social contact with these three friends needs no tool, recipe,
# catalog order or scripted demonstration. Keep optional tool interactions.
func _ordinary_friend_target() -> String:
	if not observation_fixture or evening_stage in [1, 2, 3] or not actor.motion.grounded or actor.is_attached():
		return ""
	var choices := {City.YUKI: "YUKI", City.ORI: "ORI", Life.MIA_ID: "MIA", City.TOFFI: "TOFFI"}
	var closest := INF
	var result := ""
	for id in choices:
		var friend: String = choices[id]
		var body := entities.get_entity(id) as EntityBody
		if friend in social.meetings or not _friend_available(body) or _friend_at_cafe(id):
			continue
		if id == City.TOFFI and not Meadows.M2.has_point(body.position):
			continue
		if _entity_location(body.position) != _entity_location(actor.position) or not _within_reach(body.position, body.motion.elevation):
			continue
		var distance: float = actor.position.distance_squared_to(body.position)
		# The laboratory's physical controls remain accessible without being
		# intercepted by the nearby NPC.
		if id == Life.MIA_ID and _at_alchemy_station() and actor.position.distance_squared_to(MiaLab.STATION) < distance:
			continue
		if distance < closest:
			closest = distance
			result = friend
	return result


func _meet_ordinary_friend() -> bool:
	var friend := _ordinary_friend_target()
	if friend.is_empty() or not social.complete(friend):
		return false
	var names := {"YUKI": "Юки", "ORI": "Ори", "MIA": "Мия"}
	if friend == "TOFFI":
		$Interface/SaveNotice.text = "Тоффи вздыхает и продолжает играть."
	else:
		$Interface/SaveNotice.text = "Встреча: " + names[friend]
	return true


func _near_city_resident() -> bool:
	if not observation_fixture or not actor.motion.grounded or actor.is_attached() or actor.has_passenger():
		return false
	var resident := entities.get_entity(PASSERBY) as EntityBody
	return _friend_available(resident) and resident.record.category == "resident" and resident.location_id == City.CITY_ID and _entity_location(actor.position) == City.CITY_ID and _within_reach(resident.position, resident.motion.elevation)


# Only ordinary, visible and calm locations can host rare presentations.
func _rare_safe() -> bool:
	if phantom_active() or not observation_fixture or not visible or not is_instance_valid(actor) or not actor.accepts_player_input() or not actor.motion.grounded or actor.is_attached() or actor.has_passenger() or not is_zero_approx(float(actor.motion.elevation)):
		return false
	if evening_stage in [1, 2, 3] or music_focus or not crystal_observer.luna_eyes_open or is_instance_valid(_debug_editor) or is_instance_valid(administrator) or (ancient_console != null and ancient_console.is_open()):
		return false
	for panel in [_profile_panel, _frame_panel, _alchemy_panel, _consumable_editor, _yuki_panel, _ori_panel, _city_tool_panel, _tamagotchi_panel, _leia_capsule_panel, _evening_panel]:
		if is_instance_valid(panel) and panel.visible:
			return false
	return true


func _rare_point_visible(point: Vector2) -> bool:
	return get_viewport().get_visible_rect().grow(-24.0).has_point(get_global_transform_with_canvas() * point)


func rare_candidate() -> Dictionary:
	if not _rare_safe() or not _nearby_action().is_empty():
		return {}
	if RARE_REFLECTION_BANK.has_point(actor.position) and _entity_location(actor.position) == Valley.LOCATION_ID:
		var anchor := Vector2(2100, actor.position.y)
		if _rare_point_visible(anchor):
			return {"id": RareDirector.REFLECTION, "anchor": anchor}
	# A working post-introduction threshold, not a required story flag.
	var distance: float = actor.position.distance_to(RARE_HAND_POINT)
	if not (meta_merged.is_valid() and meta_merged.call()) and social.meetings.size() >= 3 and Meadows.M2.has_point(actor.position) and distance >= 40.0 and distance <= 100.0 and _rare_point_visible(RARE_HAND_POINT):
		return {"id": RareDirector.HAND, "anchor": RARE_HAND_POINT}
	return {}


func begin_rare_presentation(identity: String, anchor: Vector2) -> void:
	rare_kind = identity
	rare_anchor = anchor
	rare_elapsed = 0.0
	rare_body_scale = actor.body_size
	rare_tint = actor.get_parameter("color")
	queue_redraw()


func update_rare_presentation(elapsed: float) -> bool:
	if rare_kind.is_empty() or not _rare_safe() or not _nearby_action().is_empty() or not _rare_point_visible(rare_anchor):
		return false
	if rare_kind == RareDirector.REFLECTION and (not Valley.W1_WEST.grow(12.0).has_point(actor.position) or _entity_location(actor.position) != Valley.LOCATION_ID):
		return false
	if rare_kind == RareDirector.HAND and (not Meadows.M2.has_point(actor.position) or actor.position.distance_to(rare_anchor) > 150.0 or (meta_merged.is_valid() and meta_merged.call())):
		return false
	rare_elapsed = elapsed
	queue_redraw()
	return true


func clear_rare_presentation() -> void:
	if rare_kind.is_empty():
		return
	rare_kind = ""
	rare_elapsed = 0.0
	queue_redraw()


func _can_hint_previous_luna() -> bool:
	return hero_profile.active == HeroProfile.LUNA and not (meta_merged.is_valid() and meta_merged.call())


func _city_resident_line() -> String:
	# Small optional ordinary remark, not an unlock, tracked quest or marker.
	# The narrow time window is temporary staging, not a published schedule.
	if _can_hint_previous_luna() and world_clock.is_in_window(16 * 60 + 10, 16 * 60 + 25):
		return "Прохожий: Кажется, я тебя здесь уже видел. Ты что, подстриглась?"
	return "Прохожий: Сегодня на площади довольно спокойно."


func _near_ori_customer() -> bool:
	if not observation_fixture or not actor.motion.grounded or actor.is_attached() or actor.has_passenger() or not City.SHOP.has_point(actor.position):
		return false
	var customer := entities.get_entity(ORI_CUSTOMER) as EntityBody
	return _friend_available(customer) and customer.record.category == "resident" and City.SHOP.has_point(customer.position) and _within_reach(customer.position, customer.motion.elevation)


func _ori_customer_line() -> String:
	# A current observation, not a delivery order, reward or memory flag.
	var customer := entities.get_entity(ORI_CUSTOMER) as EntityBody
	if customer != null:
		for identity in entities.list_ids():
			if not identity.begins_with(ORI_CREATED_PREFIX):
				continue
			var creature := entities.get_entity(identity) as EntityBody
			if creature != null and creature.visible and creature.get_parameter("alive") and City.SHOP.has_point(creature.position) and creature.position.distance_to(customer.position) <= 100.0 and absf(creature.motion.elevation - customer.motion.elevation) <= 48.0 and creature.has_active_ability("GLOW"):
				return "Посетитель: Какая прелесть! С этим зверьком и ночник не нужен."
	return "Посетитель: Зашёл просто посмотреть. Тут каждый раз кто-нибудь новенький."


# Explicit ordinary invitations are independent of the artifact inventory.
func _friend_invitation_target() -> String:
	if not observation_fixture or evening_stage != 0 or not actor.motion.grounded or actor.is_attached():
		return ""
	var friend_by_entity := {
		City.YUKI: "YUKI", City.ORI: "ORI", Life.MIA_ID: "MIA",
		LEIA_ID: "LEIA", City.TOFFI: "TOFFI", Visits.ONI_ID: "ONI",
	}
	var closest := INF
	var result := ""
	for id in friend_by_entity:
		var friend: String = friend_by_entity[id]
		var body := entities.get_entity(id) as EntityBody
		if not social.can_invite(friend) or not _friend_available(body):
			continue
		if id == City.TOFFI and (City.HIDDEN_STREET.has_point(body.position) or AM.NICHE.has_point(body.position)):
			continue
		if _entity_location(body.position) != _entity_location(actor.position) or not _within_reach(body.position, body.motion.elevation):
			continue
		var distance: float = actor.position.distance_squared_to(body.position)
		if id == Life.MIA_ID and _at_alchemy_station() and actor.position.distance_squared_to(MiaLab.STATION) < distance:
			continue
		if distance < closest:
			closest = distance
			result = friend
	return result


func _invite_nearby_friend() -> bool:
	var friend := _friend_invitation_target()
	if friend.is_empty() or not social.invite(friend):
		return false
	var replies := {
		"YUKI": "Юки: Договорились! Загляну после работы.",
		"ORI": "Ори: Конечно, увидимся в кафе!",
		"MIA": "Мия: Отлично, посидим вместе.",
		"LEIA": "Лея: Давай! Я приду.",
		"TOFFI": "Тоффи: Ага, до встречи!",
		"ONI": "Они: С удовольствием.",
	}
	$Interface/SaveNotice.text = replies[friend]
	return true


func _cafe_plan() -> Dictionary:
	var result: Dictionary = {}
	var ids := _friend_ids()
	for id in ids:
		var body := entities.get_entity(id) as EntityBody
		if not _friend_available(body):
			return {}
		for point in CAFE_SEATS:
			if not _friend_safe(body, point, 0.0, ids):
				continue
			var occupied := false
			for other_id in result:
				var other := entities.get_entity(other_id) as EntityBody
				var other_point: Vector2 = result[other_id]
				if other_point.distance_to(point) < other.foot_radius() + body.foot_radius():
					occupied = true
			if not occupied:
				result[id] = point
				break
		if not result.has(id):
			return {}
	return result


func _place_friend(body: EntityBody, point: Vector2, height: float) -> void:
	body.finish_sink()
	body.position = point
	body.motion.reset_on_surface(point, height)
	body.location_id = _entity_location(point)
	body.autonomous_destination = Vector2.INF
	body.ambient_destination = Vector2.INF
	body.music_interest = Vector2.INF
	body.profile_interest = Vector2.INF
	body.profile_interest_gap = 0.0
	body.velocity = Vector2.ZERO
	body._sync_projection()


# RE11 uses the original toast and an ordinary visitor, never an anomaly roll.
# The same Entity crosses the actual table edge and lands using shared 2D+Z.
func _cafe_bread_visitor() -> EntityBody:
	if not observation_fixture or evening_stage in [1, 2, 3] or world_clock.phase() != WorldClock.Phase.NIGHT:
		return null
	var visitor := entities.get_entity(City.ORI) as EntityBody
	if not _schedule_available(visitor) or not visitor._can_act() or visitor.location_id != City.CAFE_ID:
		return null
	if visitor.position.distance_to(City.TABLE["bounds"].get_center()) > 145.0:
		return null
	return visitor


func _cafe_bread_available(bread: EntityBody) -> bool:
	return bread != null and bread.visible and bread._can_act() and bread.get_parameter("ai_enabled") \
		and bread.get_parameter("behavior_mode") == "WANDER" and bread.get_parameter("control_source") == "NONE" \
		and not bread.is_attached() and not bread.has_passenger() and bread.root_remaining <= 0.0 \
		and bread.sink_remaining <= 0.0 and bread.location_id == City.CAFE_ID


func _tick_cafe_bread() -> void:
	if not observation_fixture:
		return
	var bread := entities.get_entity(City.BREAD) as EntityBody
	if bread == null:
		return
	var table: Rect2 = City.TABLE["bounds"]
	# Stay local to the table and its shelter. Never recall a carried or
	# relocated toast, replace it, override an edited AI, or teleport it.
	var local := table.has_point(bread.position) or CAFE_BREAD_ESCAPE.has_point(bread.position)
	if _cafe_bread_available(bread) and local and bread.motion.elevation <= float(City.TABLE["height"]) + 0.1 \
			and _cafe_bread_visitor() != null and _friend_safe(bread, CAFE_BREAD_HIDE_POINT, 0.0):
		bread.autonomous_destination = CAFE_BREAD_HIDE_POINT
	elif bread.autonomous_destination == CAFE_BREAD_HIDE_POINT:
		bread.autonomous_destination = Vector2.INF


func _cafe_bread_action() -> String:
	if not observation_fixture or not actor.motion.grounded or actor.is_attached() or actor.has_passenger() \
			or _entity_location(actor.position) != City.CAFE_ID:
		return ""
	var visitor := _cafe_bread_visitor()
	var bread := entities.get_entity(City.BREAD) as EntityBody
	if visitor == null or not _within_reach(visitor.position, visitor.motion.elevation) or not _cafe_bread_available(bread):
		return ""
	if not bread.motion.grounded or not is_zero_approx(bread.motion.elevation) or not CAFE_BREAD_ESCAPE.has_point(bread.position):
		return ""
	return "Поговорить о хлебушке"


func _cafe_near() -> bool:
	return observation_fixture and _entity_location(actor.position) == City.CAFE_ID and actor.motion.grounded and not actor.is_attached() and _within_reach(CAFE_TALK)


func _cafe_action() -> String:
	if not _cafe_near():
		return ""
	match evening_stage:
		0: return "Предложить встретиться вечером" if social.can_gather() else ""
		1: return "Друзья собираются"
		2: return "Посидеть вместе"
		3: return "Продолжить вечер"
	return ""


func begin_cafe_evening() -> bool:
	if evening_stage != 0 or not _cafe_near() or not social.can_gather() or _cafe_plan().size() != 6:
		return false
	evening_stage = 1
	_evening_delay = CAFE_GATHER_SECONDS
	world_clock.set_time_of_day(WorldClock.EVENING_MINUTE + 30)
	_show_evening_panel()
	return true


func _tick_cafe(delta: float) -> void:
	if not observation_fixture:
		return
	if evening_stage == 1:
		_evening_delay -= delta
		if _evening_delay > 0.0:
			return
		var plan := _cafe_plan()
		if plan.size() != 6:
			if _evening_delay > -CAFE_SEATING_GRACE:
				return
			evening_stage = 0
			social.legacy_evening = false
			_evening_panel.hide()
			$Interface/SaveNotice.text = "Пока не все могут прийти. Попробуй позже."
			return
		for id in plan:
			var body := entities.get_entity(id) as EntityBody
			evening_origins[id] = [body.position.x, body.position.y, body.motion.elevation]
			_place_friend(body, plan[id], 0.0)
		evening_stage = 2
		_evening_panel.hide()
	elif evening_stage == 4:
		for id in evening_origins.keys():
			var body := entities.get_entity(id) as EntityBody
			var origin: Array = evening_origins[id]
			var point := Vector2(origin[0], origin[1])
			if not _friend_available(body):
				continue
			var height := float(origin[2])
			var return_point := _cafe_return_point(body, point, height)
			if return_point.is_finite():
				_place_friend(body, return_point, height)
				evening_origins.erase(id)


func _cafe_return_point(body: EntityBody, origin: Vector2, height: float) -> Vector2:
	# Preserve the exact origin whenever possible. A moved prop or Luna
	# standing there must not permanently suspend this friend's schedule.
	if _friend_safe(body, origin, height):
		return origin
	var origin_scene := _phase_scene(origin)
	for radius in [16.0, 32.0, 48.0, 64.0]:
		for sector in 8:
			var point := origin + Vector2.RIGHT.rotated(float(sector) * TAU / 8.0) * float(radius)
			if _phase_scene(point) == origin_scene and _friend_safe(body, point, height):
				return point
	# No passage through a wall, different room, or water. Retry later.
	return Vector2.INF


func finish_cafe_evening() -> bool:
	if evening_stage != 2 or not _cafe_near():
		return false
	for id in _friend_ids():
		var body := entities.get_entity(id) as EntityBody
		if body == null or _entity_location(body.position) != City.CAFE_ID:
			return false
	evening_stage = 3
	_show_evening_panel()
	return true


func _finish_ordinary_credits() -> void:
	if evening_stage == 3:
		evening_stage = 4
		_show_evening_panel()


func ordinary_finale_voice() -> String:
	# The same request plays in either order; after merging it is remembered
	# rather than a new unfinished call. No discovery, quest or access change.
	var line := "На мгновение всё замирает.\n\n…Луна… Помоги мне…\n\nГолос исчезает."
	if meta_merged.is_valid() and meta_merged.call():
		line += "\n\nЛуна узнаёт отголосок знакомого голоса."
	return line


func _cafe_evening_lines() -> Array[Dictionary]:
	# Dialogue content and conditions are unchanged; speaker IDs choose portraits.
	var lines: Array[Dictionary] = [
		{"speaker":"YUKI", "text":"Юки пододвигает к Луне последний пончик."},
		{"speaker":"ORI", "text":"Подожди, у этой зверушки на салфетке должны быть уши побольше."},
		{"speaker":"MIA", "text":"А по-моему, пончик был нарисован лучше."},
	]
	if leia_turtle_seen:
		lines.append({"speaker":"LEIA","text":"Всё вспоминаю, как черепашка шла. До чего же медленно!"})
	else:
		lines.append({"speaker":"LEIA","text":"Лея улыбается и придвигает свободную тарелку ближе к краю стола."})
	lines.append({"speaker":"TOFFI","text":"А завтра опять куда-нибудь?"})
	if social.oni_sites.has("W1"):
		lines.append({"speaker":"ONI","text":"Может, к озеру. Хочу ещё раз посмотреть на отражение башни."})
	elif social.oni_sites.has("K6"):
		lines.append({"speaker":"ONI","text":"Может, к морю. Там каждый раз другой берег."})
	else:
		lines.append({"speaker":"ONI","text":"Ага. Но сейчас давайте посидим."})
	return lines


func _cafe_evening_dialogue() -> String:
	# Keep the original text-only representation for narrative checks.
	var result: Array[String] = []
	for row: Dictionary in _cafe_evening_lines():
		var body := str(row["text"])
		var name := str(NpcPortraitDialogue.CAPTIONS[row["speaker"]])
		result.append(body if body.begins_with(name + " ") else name + ": " + body)
	return "\n\n".join(result)

func _show_evening_panel() -> void:
	for child in _evening_panel.get_children():
		_evening_panel.remove_child(child)
		child.queue_free()
	var box := VBoxContainer.new()
	_evening_panel.add_child(box)
	var label := Label.new()
	label.custom_minimum_size.x = 420.0
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(label)
	var button := Button.new()
	box.add_child(button)
	match evening_stage:
		0:
			label.text = "Давно мы все вместе не собирались. Может, сегодня?"
			button.text = "Начать вечер"
			button.pressed.connect(func(): begin_cafe_evening())
			var later := Button.new()
			later.text = "Позже"
			later.pressed.connect(_evening_panel.hide)
			box.add_child(later)
		1:
			label.text = "Лиловеет небо. Друзья собираются в кафе…"
			button.hide()
		2:
			label.hide()
			var illustrated := NpcPortraitDialogue.build(_cafe_evening_lines())
			box.add_child(illustrated)
			box.move_child(illustrated,0)
			button.text = "Завершить вечер"
			button.pressed.connect(func(): finish_cafe_evening())
		3:
			label.text = ordinary_finale_voice()
			button.text = "Далее"
			button.pressed.connect(_finish_ordinary_credits)
		4:
			label.text = "LUNA: Dev Mode\n\nОбычная история Этернии\n\nПутешествие продолжается."
			button.text = "Продолжить игру"
			button.pressed.connect(_evening_panel.hide)
	_evening_panel.show()
	apply_player_input(Vector2.ZERO)


func _evening_snapshot() -> Dictionary:
	return {"turtle_seen": leia_turtle_seen, "leia_free": leia_free, "tamagotchi": tamagotchi_owned, "stage": evening_stage, "origins": evening_origins.duplicate(true)}


func _valid_evening(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	for key in ["turtle_seen", "leia_free", "tamagotchi"]:
		if not data.get(key) is bool:
			return false
	if data["tamagotchi"] and not data["leia_free"]:
		return false
	var raw_stage: Variant = data.get("stage")
	# JSON numbers are floats; validate the value before canonicalizing to an int.
	if typeof(raw_stage) not in [TYPE_INT, TYPE_FLOAT] or float(raw_stage) not in [0.0, 1.0, 2.0, 3.0, 4.0]:
		return false
	var stage := int(raw_stage)
	var origins: Variant = data.get("origins")
	if not origins is Dictionary or origins.size() > 6 or (stage < 2 and not origins.is_empty()) or (stage in [2, 3] and origins.size() != 6):
		return false
	for id in origins:
		if id not in _friend_ids() or not origins[id] is Array or origins[id].size() != 3:
			return false
		for value in origins[id]:
			if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(value)) or absf(float(value)) > 10000.0:
				return false
	return true






func _setup_anomalies() -> void:
	for definition in Anomaly.DEFINITIONS:
		var body := spawn_entity(definition, definition["point"], 0.0)
		if body == null:
			push_error("Could not place anomalous resident " + definition["id"])
			continue
		body.set_parameter("size", definition["size"])
		body.set_parameter("speed", definition["speed"])
		body.set_parameter("color", Color(definition["color"]))
		body.set_parameter("behavior_mode", "IDLE")
	for entry in make_snapshot()["entities"]:
		if Anomaly.DEFINITIONS.any(func(definition): return definition["id"] == entry["id"]):
			_initial_anomaly_states.append(entry.duplicate(true))


func _anomaly_available(body: EntityBody, area: Rect2) -> bool:
	return body != null and body.get_parameter("alive") and body.get_parameter("ai_enabled") and body.get_parameter("control_source") == "NONE" and body.get_parameter("behavior_mode") in ["IDLE", "CHASE"] and not body.is_attached() and not body.has_passenger() and body.motion.grounded and area.has_point(body.position) and body.location_id == Edge.ID


func _anomaly_move(body: EntityBody, point: Vector2, area: Rect2) -> bool:
	if not area.has_point(point) or _entity_location(point) != Edge.ID or not _friend_safe(body, point, body.motion.elevation):
		return false
	body.position = point
	body.motion.reset_on_surface(point, body.motion.elevation)
	body.direction = Vector2.ZERO
	body.velocity = Vector2.ZERO
	body._impulse_velocity = Vector2.ZERO
	body._sync_projection()
	return true


func _tick_anomalies(delta: float) -> void:
	if not observation_fixture:
		return
	anomalies.fox_echo_time = maxf(0.0, anomalies.fox_echo_time - delta)
	var fox := entities.get_entity(Anomaly.FOX) as EntityBody
	if _anomaly_available(fox, Anomaly.FOX_BOUNDS):
		var hostile: bool = fox.get_parameter("luna_relation") == "HOSTILE" and not fox.alchemy_pauses_pursuit()
		var target: Vector2 = Anomaly.FOX_ROUTE[anomalies.fox_index]
		if hostile and Anomaly.FOX_BOUNDS.has_point(actor.position):
			var away: Vector2 = (fox.position - actor.position).normalized()
			if away.is_zero_approx():
				away = Vector2.RIGHT
			target = actor.position + away * 42.0
			if not Anomaly.FOX_BOUNDS.has_point(target):
				target = Anomaly.FOX_ROUTE[anomalies.fox_index]
		if fox.position.distance_to(target) <= 6.0:
			anomalies.fox_index = (anomalies.fox_index + 1) % Anomaly.FOX_ROUTE.size()
			target = Anomaly.FOX_ROUTE[anomalies.fox_index]
		if anomalies.blink:
			fox.autonomous_destination = Vector2.INF
			anomalies.fox_elapsed = minf(1.6, anomalies.fox_elapsed + delta * fox.local_time_scale())
			if anomalies.fox_elapsed >= 1.6:
				var prior: Vector2 = fox.position
				if _anomaly_move(fox, target, Anomaly.FOX_BOUNDS):
					anomalies.fox_echo = prior
					anomalies.fox_echo_time = 0.7
				anomalies.fox_index = (anomalies.fox_index + 1) % Anomaly.FOX_ROUTE.size()
				anomalies.fox_elapsed = 0.0
		else:
			fox.autonomous_destination = target if _friend_safe(fox, target, fox.motion.elevation) else Vector2.INF
	elif fox != null:
		fox.autonomous_destination = Vector2.INF
	var cat := entities.get_entity(Anomaly.CAT) as EntityBody
	if _anomaly_available(cat, Anomaly.CAT_BOUNDS):
		var target: Vector2 = Anomaly.CAT_ROUTE[anomalies.cat_index]
		if cat.position.distance_to(target) <= 7.0:
			anomalies.cat_index = (anomalies.cat_index + 1) % Anomaly.CAT_ROUTE.size()
			target = Anomaly.CAT_ROUTE[anomalies.cat_index]
		cat.autonomous_destination = target
		anomalies.cat_elapsed += delta * cat.local_time_scale()
		if anomalies.cat_elapsed >= 0.5:
			anomalies.cat_elapsed = 0.0
			anomalies.cat_history.append(cat.position)
			var capacity := anomalies.cat_delay * 2 + 1
			if anomalies.cat_history.size() >= capacity:
				var prior: Vector2 = anomalies.cat_history[0]
				if _anomaly_move(cat, prior, Anomaly.CAT_BOUNDS):
					anomalies.cat_history.clear()
				else:
					anomalies.cat_history.pop_front()
	else:
		anomalies.cat_history.clear()
		if cat != null:
			cat.autonomous_destination = Vector2.INF
	var rabbit := entities.get_entity(Anomaly.RABBIT) as EntityBody
	if _anomaly_available(rabbit, Anomaly.RABBIT_BOUNDS):
		var target: Vector2 = Anomaly.RABBIT_ROUTE[anomalies.rabbit_index]
		if rabbit.position.distance_to(target) <= 7.0:
			anomalies.rabbit_index = (anomalies.rabbit_index + 1) % Anomaly.RABBIT_ROUTE.size()
			target = Anomaly.RABBIT_ROUTE[anomalies.rabbit_index]
		rabbit.autonomous_destination = target
		anomalies.rabbit_elapsed += delta * rabbit.local_time_scale()
		if anomalies.rabbit_elapsed >= 0.35:
			anomalies.rabbit_elapsed = 0.0
			anomalies.rabbit_echo = rabbit.position
	else:
		anomalies.rabbit_echo = Vector2.INF
		if rabbit != null:
			rabbit.autonomous_destination = Vector2.INF
	if Edge.D2.merge(Edge.D3).grow(400.0).has_point(actor.position):
		queue_redraw()


func _edit_anomaly(target_id: String, key: String) -> bool:
	# Recheck existing wand authorization on invocation, including reach.
	if super.get_wand_editor_tabs(target_id).is_empty():
		return false
	var body := entities.get_entity(target_id) as EntityBody
	if body == null:
		return false
	if target_id == Anomaly.FOX:
		if key == "BLINK":
			anomalies.blink = not anomalies.blink
			return true
		if key == "NOTICE":
			var hostile: bool = body.get_parameter("luna_relation") != "HOSTILE"
			if not request_wand_parameter_edit(target_id, "size", 1.5 if hostile else 0.85):
				return false
			return request_wand_parameter_edit(target_id, "luna_relation", "HOSTILE" if hostile else "NEUTRAL")
	if target_id == Anomaly.CAT and key == "PAST":
		var next := (Anomaly.CAT_DELAYS.find(anomalies.cat_delay) + 1) % Anomaly.CAT_DELAYS.size()
		anomalies.cat_delay = Anomaly.CAT_DELAYS[next]
		anomalies.cat_history.clear()
		return true
	return false


func _draw_anomalies() -> void:
	if anomalies.fox_echo_time > 0.0 and anomalies.fox_echo.is_finite():
		draw_circle(anomalies.fox_echo - Vector2(0, 12), 9.0, Color(0.67, 0.53, 0.95, anomalies.fox_echo_time * 0.7))
	if anomalies.rabbit_echo.is_finite():
		draw_circle(anomalies.rabbit_echo - Vector2(0, 10), 7.0, Color(0.58, 0.81, 0.98, 0.28))


func _tick_local_time(delta: float) -> void:
	if not observation_fixture or not edge.time_owned:
		return
	if _forward_remaining > 0.0:
		_forward_remaining = maxf(0.0, _forward_remaining - delta)
		if _forward_remaining <= 0.0:
			_stop_time_forward()
	var address := _entity_location(actor.position)
	if address != _time_address:
		_time_address = address
		_time_history.reset(_time_button_snapshot())
	elif _time_history.tick(delta):
		_time_history.record(_time_button_snapshot())


func _time_button_snapshot() -> Dictionary:
	return _make_adventure_snapshot(false)


func rewind_local_time(seconds: float = 5.0) -> bool:
	if not is_finite(seconds) or seconds <= 0.0 or seconds > TimeHistory.MAX_REWIND_SECONDS:
		return false
	if not edge.time_owned or not (actor as EntityBody).accepts_player_input() or is_instance_valid(_debug_editor) or _forward_remaining > 0.0 or actor.is_attached() or actor.has_passenger() or _time_address != _entity_location(actor.position):
		return false
	if _time_ruin != null and not _time_ruin.standing and TimeRuin.THRESHOLD.has_point(actor.position):
		if not actor.motion.grounded or _time_history.cooldown_remaining > 0.0 or not _time_ruin.restore_history():
			return false
		_time_history.commit_rewind(_time_history.elapsed)
		_time_history.reset(_time_button_snapshot())
		return true
	var past := _time_history.preview(seconds)
	if past.is_empty():
		return false
	var candidate := make_snapshot()
	var previous: Dictionary = past["world"]
	var local := {}
	for entry in previous["entities"]:
		if entry["location_id"] == _time_address:
			local[entry["id"]] = entry
	var current_count := 0
	for index in candidate["entities"].size():
		var entry: Dictionary = candidate["entities"][index]
		if entry["location_id"] != _time_address:
			continue
		current_count += 1
		var old: Dictionary = local.get(entry["id"], {})
		# A body or finite module that crossed a boundary is never recreated.
		if old.is_empty() or old["category"] != entry["category"] or old.get("components", {}) != entry.get("components", {}) or old["attachment"] != entry["attachment"] or not entry["attachment"]["carrier_id"].is_empty():
			return false
		candidate["entities"][index] = old.duplicate(true)
	if current_count != local.size() or not local.has(ENTITY_ID):
		return false
	if _time_address == Edge.SERVICE:
		candidate["edge"]["elapsed"] = previous["edge"]["elapsed"]
	# Keep discoveries, artifacts, world clock, foreign bodies and profile journal.
	# Repositioning through REWIND is not a physical well jump.
	if candidate.has("meadow_well"):
		candidate["meadow_well"]["armed"] = false
	if not apply_snapshot(candidate):
		return false
	for identity in local:
		_phase_history.forget(identity)
	_time_address = _entity_location(actor.position)
	_time_history.commit_rewind(float(past["time"]))
	_time_history.reset(_time_button_snapshot())
	return true


func start_time_forward() -> bool:
	if not edge.time_owned or _forward_remaining > 0.0 or not (actor as EntityBody).accepts_player_input() or is_instance_valid(_debug_editor) or actor.is_attached() or actor.has_passenger():
		return false
	_forward_behavior = actor.get_parameter("behavior_mode")
	if not actor.set_parameter("behavior_mode", "WANDER"):
		return false
	actor.set_parameter("control_source", "NONE")
	actor.set_parameter("ai_enabled", true)
	_forward_remaining = 6.0
	return true


func _stop_time_forward() -> void:
	if not _forward_behavior.is_empty():
		actor.set_parameter("behavior_mode", _forward_behavior)
		actor.set_parameter("control_source", "PLAYER")
		actor.set_parameter("ai_enabled", false)
	_forward_remaining = 0.0
	_forward_behavior = ""


func _tick_edge(delta: float, pause_delta: float = 0.0) -> void:
	if not observation_fixture:
		return
	var was_intact := edge.elapsed < Edge.INTACT_SECONDS
	var cycle_delta := world_clock.sim_delta(delta)
	edge.elapsed = fposmod(edge.elapsed + cycle_delta, Edge.CYCLE_SECONDS)
	var intact := edge.elapsed < Edge.INTACT_SECONDS
	var previous_height := edge_span.motion.elevation
	var falling_delta := minf(cycle_delta, edge.elapsed - Edge.INTACT_SECONDS) if was_intact and not intact else cycle_delta
	edge_span.tick(intact, falling_delta, pause_delta)
	edge_span.update_support(_surfaces)
	if previous_height != edge_span.motion.elevation or was_intact != intact or (intact and Edge.collapse_progress(edge.elapsed) > 0.0):
		queue_redraw()
	if not ghost_offer.is_empty() and (world_clock.phase() != WorldClock.Phase.NIGHT or actor.position.distance_to(_ghost_point()) > 180.0):
		ghost_offer = ""
		queue_redraw()


func _ghost_point() -> Vector2:
	if ghost_offer == Meadows.LOCATION_ID:
		return City.MEADOWS_STATION + Vector2(42, 0)
	if ghost_offer == City.CITY_ID:
		return City.BOARD + Vector2(42, 0)
	return Vector2.INF


func _ghost_action() -> bool:
	return observation_fixture and ghost_ride_requested.is_valid() and not ghost_offer.is_empty() and world_clock.phase() == WorldClock.Phase.NIGHT and actor.motion.grounded and not actor.is_attached() and actor.position.distance_to(_ghost_point()) <= 20.0


func _refuge_note_runes() -> String:
	if not _tower_field_note_visible() or actor.position.distance_to(Edge.NOTE) > 90.0:
		return ""
	return Runes.encode(Edge.REFUGE_RUNE_SOURCE)


func _edge_action() -> String:
	if not observation_fixture or not actor.motion.grounded or actor.is_attached():
		return ""
	var address := _entity_location(actor.position)
	if address == Edge.ID and _within_reach(Edge.RETURN):
		return "Вернуться на побережье"
	if address == Edge.ID and _oni_edge_near():
		return "Поговорить с Они"
	if address == Edge.ID and _within_reach(Edge.ONI_RECORD):
		return "Рассмотреть рисунок"
	if address == Edge.REFUGE and crystal_observer.luna_eyes_open and _within_reach(Edge.NOTE):
		return "Прочесть личную запись"
	if address == Edge.SERVICE and _within_reach(Edge.DESK) and Edge.D4_DESK.has_point(actor.position) and not edge.time_owned:
		return "Взять Кнопку времени"
	if Edge.D8.has_point(actor.position):
		if is_zero_approx(actor.motion.elevation) and (actor.position.distance_to(Edge.PORTAL_A) <= 24.0 or actor.position.distance_to(_workshop_exit_mouth()) <= 24.0):
			return "Пройти через стационарный портал"
		if actor.position.distance_to(Edge.WORKSHOP_CONTROL) <= 23.0 and is_zero_approx(actor.motion.elevation):
			return Edge.WORKSHOP_RESET if edge.workshop_aimed else Edge.WORKSHOP_REAIM
		if not edge.portal_owned and is_equal_approx(actor.motion.elevation, Edge.WORKSHOP_SHELF["height"]) \
				and (Edge.WORKSHOP_SHELF["bounds"] as Rect2).has_point(actor.position) \
				and _within_reach(Edge.PORTAL_GUN, Edge.WORKSHOP_SHELF["height"]):
			return "Взять Портал-ган"
	if edge.portal_owned and is_zero_approx(actor.motion.elevation) and edge.portal_a.size() == 2 and edge.portal_b.size() == 2 and _near_portable_portal() >= 0:
		return "Пройти через переносной портал"
	return ""


func _portal_transfer(destination: Vector2, turn: float, body: EntityBody = null, arrival_checked: bool = false) -> bool:
	var traveler := body if body != null else actor as EntityBody
	var planar: Vector2 = traveler._impulse_velocity.rotated(turn)
	var drive: Vector2 = traveler.direction.rotated(turn)
	if traveler == actor:
		var address := _entity_location(destination)
		if not arrival_checked and not _ordinary_arrival_is_safe(address, destination):
			return false
		_move_home_travelers(destination, address)
	else:
		if not arrival_checked and not _friend_safe(traveler, destination, 0.0):
			return false
		_place_friend(traveler, destination, 0.0)
	traveler._impulse_velocity = planar
	traveler.direction = drive
	return true


func _workshop_exit_mouth() -> Vector2:
	return Edge.WORKSHOP_LAUNCH if edge.workshop_aimed else Edge.PORTAL_B


func _workshop_turn() -> float:
	return PI / 4.0 if edge.workshop_aimed else PI / 2.0


func _workshop_outbound(body: EntityBody = null) -> bool:
	var destination := Edge.WORKSHOP_LAUNCH if edge.workshop_aimed else Edge.PORTAL_B_EXIT
	return _portal_transfer(destination, _workshop_turn(), body)


func _body_fits_portal_mouth(body: EntityBody, radius: float = Edge.PORTAL_MOUTH_RADIUS) -> bool:
	return body.visible and not body.is_queued_for_deletion() and not body.is_attached() and not body.has_passenger() \
		and not body.vortex_captured and body.sink_remaining <= 0.0 and body.foot_radius() <= radius


func _can_feed_floor_portal(body: EntityBody) -> bool:
	return body != actor and not body.accepts_player_input() and body.motion.grounded and is_zero_approx(body.motion.elevation) \
		and body.velocity.length_squared() >= 1.0


func _approaches_portal_mouth(body: EntityBody, mouth: Vector2, radius: float = Edge.PORTAL_MOUTH_RADIUS) -> bool:
	var offset := mouth - body.position
	return offset.length_squared() <= radius * radius and offset.dot(body.velocity) > 0.0


func _tick_portable_portal_body(body: EntityBody, a: Vector2, b: Vector2) -> bool:
	if not _can_feed_floor_portal(body):
		return false
	var from_a := _approaches_portal_mouth(body, a, _portable_portal_radius(0))
	if not from_a and not _approaches_portal_mouth(body, b, _portable_portal_radius(1)):
		return false
	var which := 0 if from_a else 1
	var source := a if from_a else b
	var scene := _phase_scene(body.position)
	if not _body_fits_portal_mouth(body, _portable_portal_radius(which)) \
			or scene != _phase_scene(actor.position) or scene != _phase_scene(source) \
			or actor.position.distance_to(body.position) > PORTAL_AIM_REACH \
			or not EntityBody.segment_clears_walls(Vector3(body.position.x, body.position.y, 8.0),
				Vector3(source.x, source.y, 8.0), _walls):
		return false
	var destination := b if from_a else a
	var travelers: Array[SkeletonElevationBody2D] = [body]
	var sizes := _portable_arrival_sizes(travelers, destination, which)
	if sizes.is_empty():
		return false
	body.apply_precise_size(sizes[0])
	return _portal_transfer(destination, 0.0, body, true)


func _tick_stationary_portal(body: EntityBody, delta: float) -> void:
	if not _body_fits_portal_mouth(body):
		return
	var fall_speed := -body.motion.vertical_speed
	var mouth_height := maxf(9.0, fall_speed * delta * body.motion_time_scale() + 1.0)
	if edge.workshop_aimed and body.position.distance_to(Edge.PORTAL_A) <= Edge.PORTAL_MOUTH_RADIUS \
			and body.motion.elevation >= 0.0 and body.motion.elevation <= mouth_height and fall_speed > 40.0:
		_launch_from_workshop(body)
		return
	if not _can_feed_floor_portal(body):
		return
	if _approaches_portal_mouth(body, Edge.PORTAL_A):
		_workshop_outbound(body)
	elif _approaches_portal_mouth(body, _workshop_exit_mouth()):
		_portal_transfer(Edge.PORTAL_A_EXIT, -_workshop_turn(), body)


func _launch_from_workshop(body: EntityBody) -> void:
	# The outlet reorients the incoming 2D+Z velocity without adding speed.
	var speed := Vector3(body.velocity.x, body.velocity.y, body.motion.vertical_speed).length()
	if not _workshop_outbound(body):
		return
	body.direction = Vector2.ZERO
	body._impulse_velocity = Vector2.RIGHT * (speed * cos(Edge.WORKSHOP_PITCH))
	body.motion.add_impulse(speed * sin(Edge.WORKSHOP_PITCH))


func _interact_edge() -> bool:
	match _edge_action():
		"Вернуться на побережье":
			if not _ordinary_arrival_is_safe(Coast.LOCATION_ID, Edge.COAST_RETURN):
				return false
			_move_home_travelers(Edge.COAST_RETURN, Coast.LOCATION_ID)
			return true
		"Поговорить с Они":
			if not _oni_edge_near():
				return false
			var line := "Они: Я всё пытаюсь понять, почему здесь линии не сходятся."
			if _can_hint_previous_luna():
				line += " Мне казалось, ты уже была здесь… Ты раньше немного иначе выглядела."
			$Interface/SaveNotice.text = line
			return true
		"Рассмотреть рисунок":
			$Interface/SaveNotice.text = "Несколько линий сходятся к пустому месту. На полях — зачёркнутые варианты и вопросительный знак."
			return true
		"Прочесть личную запись":
			$Interface/SaveNotice.text = "На листе нарисовано окно. Цепочка следов обрывается у рамки и продолжается снаружи. За ней намечен угол какого-то стола."
			if not _refuge_note_runes().is_empty():
				$Interface/SaveNotice.text += " Под Призмой на полях проступают руны."
			queue_redraw()
			return true
		"Взять Кнопку времени":
			edge.time_owned = true
			queue_redraw()
			$Interface/SaveNotice.text = "Кнопка времени · F8: назад / F12: вперёд"
			return true
		Edge.WORKSHOP_REAIM, Edge.WORKSHOP_RESET:
			edge.workshop_aimed = not edge.workshop_aimed
			queue_redraw()
			return true
		"Взять Портал-ган":
			edge.portal_owned = true
			queue_redraw()
			$Interface/SaveNotice.text = "Портал-ган · F10 / F11 — у ног, Shift — по курсору, Ctrl+F11 — в небо, Delete — убрать оба"
			return true
		"Пройти через стационарный портал":
			return _workshop_outbound() if actor.position.distance_to(Edge.PORTAL_A) <= 24.0 else _portal_transfer(Edge.PORTAL_A_EXIT, -_workshop_turn())
		"Пройти через переносной портал":
			return _start_portal_journey(_near_portable_portal())
	return false


const PORTAL_AIM_REACH := 180.0
const SKY_PORTAL_REGIONS := [ISLAND_ID, Meadows.LOCATION_ID, City.CITY_ID, ForestBank.LOCATION_ID,
	Valley.LOCATION_ID, Coast.LOCATION_ID, Mountain.MOUNTAIN]


func sky_portal_active() -> bool:
	return _portal_journey != null and _portal_journey.stage in [
		PortalJourney.Stage.SKY_TRANSIT, PortalJourney.Stage.SKY_DESCENT, PortalJourney.Stage.SKY_LANDING]


func shoot_portal_at_sky() -> bool:
	if not _can_place_portable_portal() or not visible or _cursor_modal_open() \
			or forest_dream_active() or is_inside_backpack() or _world_map.visible:
		return false
	var destination := _choose_sky_portal_landing()
	if not destination.is_finite():
		return false
	_portal_journey.start(actor.position, destination, Vector2.ZERO)
	_portal_journey.stage = PortalJourney.Stage.SKY_TRANSIT
	_hold_portal_travelers()
	queue_redraw()
	return true


func _choose_sky_portal_landing() -> Vector2:
	# These are public exterior regions with physical ground underneath the sky.
	var candidates: Array[Vector2] = []
	for address in SKY_PORTAL_REGIONS:
		for point in _ordinary_arrival_points(address):
			if _sky_landing_is_safe(address, point):
				candidates.append(point)
	return candidates.pick_random() if not candidates.is_empty() else Vector2.INF


func _sky_landing_is_safe(address: String, point: Vector2) -> bool:
	if address not in SKY_PORTAL_REGIONS or _room_bounds_at(point).has_area() or not _ordinary_arrival_is_safe(address, point):
		return false
	for traveler in actor.map_travelers():
		var clearance: float = traveler.body_height()
		if traveler != actor:
			clearance += actor._attachment_height(traveler._carried)
		if not ElevationBody.clears_walls(point, PortalJourney.SKY_DROP_HEIGHT, traveler.foot_radius(), _walls):
			return false
		for surface: Dictionary in _surfaces:
			var height: float = surface["height"]
			var bounds: Rect2 = surface["bounds"]
			if height > 0.0 and height <= PortalJourney.SKY_DROP_HEIGHT + clearance \
					and bounds.grow(traveler.foot_radius()).has_point(point):
				return false
	return true


func _can_place_portable_portal() -> bool:
	return _portal_journey.stage == PortalJourney.Stage.IDLE and edge.portal_owned \
		and (actor as EntityBody).accepts_player_input() and not is_instance_valid(_debug_editor) \
		and not actor.is_attached() and actor.motion.grounded and is_zero_approx(actor.motion.elevation)


func place_portal(which: int, aim: Vector2 = Vector2.INF) -> bool:
	if which not in [0, 1] or not _can_place_portable_portal():
		return false
	var point: Vector2 = actor.position
	if aim != Vector2.INF:
		if not _portal_aim_reaches(aim):
			return false
		point = aim
	if not can_return_traveler(point, 0.0) or not actor._is_dry(point, 0.0):
		return false
	var other: Array = edge.portal_b if which == 0 else edge.portal_a
	if other.size() == 2 and point.distance_to(Vector2(other[0], other[1])) < 64.0:
		return false
	if which == 0:
		edge.portal_a = [point.x, point.y]
	else:
		edge.portal_b = [point.x, point.y]
	queue_redraw()
	return true


func _portal_aim_reaches(point: Vector2) -> bool:
	if spatial_shift == null or not point.is_finite() or actor.position.distance_to(point) > PORTAL_AIM_REACH \
			or _phase_scene(actor.position) != _phase_scene(point) or not spatial_shift.visible_world().has_point(point):
		return false
	var origin: Vector2 = actor.position
	return EntityBody.segment_clears_walls(Vector3(origin.x, origin.y, 8.0),
		Vector3(point.x, point.y, 8.0), _walls) and _ordinary_arrival_is_safe(_entity_location(point), point)


func _portable_portal_point(which: int) -> Vector2:
	var endpoint := edge.portal_a if which == 0 else edge.portal_b
	return Vector2(endpoint[0], endpoint[1]) if endpoint.size() == 2 else Vector2.INF


func _portable_portal_radius(which: int) -> float:
	return Edge.PORTAL_MOUTH_RADIUS * float(edge.portal_settings[which]["scale"])


func _near_portable_portal() -> int:
	for which in 2:
		if actor.position.distance_to(_portable_portal_point(which)) <= _portable_portal_radius(which) + 4.0:
			return which
	return -1


func _portal_settings_reachable(point: Vector2) -> bool:
	return point.is_finite() and _within_reach(point) and _phase_scene(point) == _phase_scene(actor.position) \
		and EntityBody.segment_clears_walls(Vector3(actor.position.x, actor.position.y, 8.0),
			Vector3(point.x, point.y, 8.0), _walls)


func _portal_settings_allowed() -> bool:
	return edge.portal_owned and _luna_self_rights() and active_luna_body() == actor and not is_inside_backpack() \
		and _portal_journey.stage == PortalJourney.Stage.IDLE \
		and (_portal_settings_reachable(_portable_portal_point(0)) or _portal_settings_reachable(_portable_portal_point(1)))


func _pointing_at_portable_portal(pointer: Vector2) -> bool:
	if not _portal_settings_allowed():
		return false
	for which in 2:
		var point := _portable_portal_point(which)
		var radius := _portable_portal_radius(which)
		if _portal_settings_reachable(point) and pointer.distance_to(point - Vector2(0, radius * 0.83)) <= radius + 4.0:
			return true
	return false


func _portal_settings_tabs() -> Dictionary:
	if not _portal_settings_allowed():
		return {}
	var swatches: Array[Dictionary] = []
	for index in EdgeState.PORTAL_COLORS.size():
		swatches.append({"name": EdgeState.PORTAL_COLOR_NAMES[index], "value": index})
	var fields: Array[Dictionary] = []
	for which in 2:
		var suffix := "A" if which == 0 else "B"
		fields.append({"id": "SIZE_" + suffix, "label": "Размер " + suffix, "kind": "float",
			"min": EdgeState.PORTAL_MIN_SCALE, "max": EdgeState.PORTAL_MAX_SCALE, "step": 0.05,
			"value": edge.portal_settings[which]["scale"]})
		fields.append({"id": "COLOR_" + suffix, "label": "Цвет " + suffix, "kind": "color",
			"value": edge.portal_settings[which]["color"], "choices": swatches})
	return {"Портал-ган": fields}


func _edit_portal_setting(key: String, value: Variant) -> bool:
	if not is_instance_valid(_debug_editor) or _wand_editor_target != PORTAL_SETTINGS_ID or not _portal_settings_allowed():
		return false
	var which := 0 if key.ends_with("_A") else 1
	match key:
		"SIZE_A", "SIZE_B":
			if not EdgeState.valid_portal_scale(value):
				return false
			edge.portal_settings[which]["scale"] = float(value)
		"COLOR_A", "COLOR_B":
			if not EdgeState.valid_portal_color(value):
				return false
			edge.portal_settings[which]["color"] = int(value)
		_:
			return false
	queue_redraw()
	return true


func _portable_arrival_sizes(travelers: Array[SkeletonElevationBody2D], destination: Vector2, from: int) -> Array[float]:
	var result: Array[float] = []
	if from not in [0, 1] or not destination.is_finite():
		return result
	var input_radius := _portable_portal_radius(from)
	var output_radius := _portable_portal_radius(1 - from)
	var ratio := output_radius / input_radius
	var carrier := travelers[0]
	var support := ElevationBody.ElevationMotion.new()
	support.safe_margin = carrier.motion.safe_margin * ratio
	if not support._has_support(destination, 0.0, _decks, true):
		return result
	for traveler: EntityBody in travelers:
		var proposed := snappedf(float(traveler.get_parameter("size")) * ratio, 0.000000001)
		var radius := traveler.foot_radius() * ratio
		var feet := 0.0 if traveler == carrier else carrier._attachment_height(traveler._carried) * ratio
		# A capped size effect cannot pass as a reversible change.
		if not traveler.valid_precise_size(proposed) or traveler.foot_radius() > input_radius + 0.001 \
				or radius > output_radius + 0.001 or not traveler.fits_walls_at(destination, feet, radius) \
				or not traveler._is_dry(destination, feet) \
				or not is_equal_approx(traveler._active_body_size(proposed), traveler.body_size * ratio):
			return []
		for identity in entities.list_ids():
			var other := entities.get_entity(identity) as EntityBody
			if other not in travelers and _placement_overlaps(traveler, destination, feet, other, ratio):
				return []
		result.append(proposed)
	return result


func _start_portal_journey(from: int) -> bool:
	if _portal_journey.stage != PortalJourney.Stage.IDLE or from not in [0, 1]:
		return false
	var destination := _portable_portal_point(1 - from)
	if _portable_arrival_sizes(actor.map_travelers(), destination, from).is_empty():
		return false
	_portal_journey.start(actor.position, destination, actor._impulse_velocity, from)
	_hold_portal_travelers()
	return true


func _hold_portal_travelers() -> void:
	for traveler in actor.map_travelers():
		_portal_travelers[traveler] = [traveler.process_mode, traveler.visible]
		traveler.process_mode = Node.PROCESS_MODE_DISABLED
		traveler.hide()
	actor.direction = Vector2.ZERO
	actor._impulse_velocity = Vector2.ZERO


func clear_portals() -> bool:
	if not edge.portal_owned or (edge.portal_a.is_empty() and edge.portal_b.is_empty()):
		return false
	edge.portal_a.clear()
	edge.portal_b.clear()
	_portal_journey.disconnect_portals()
	queue_redraw()
	return true


func _tick_portal_journey(delta: float) -> void:
	var journey := _portal_journey
	if journey.stage == PortalJourney.Stage.IDLE:
		return
	journey.elapsed += delta
	match journey.stage:
		PortalJourney.Stage.TRANSIT:
			if journey.elapsed >= PortalJourney.TRANSIT_SECONDS:
				var travelers := actor.map_travelers()
				var sizes := _portable_arrival_sizes(travelers, journey.destination, journey.source_portal)
				_end_portal_journey()
				if not sizes.is_empty():
					for index in travelers.size():
						(travelers[index] as EntityBody).apply_precise_size(sizes[index])
					_portal_transfer(journey.destination, 0.0, null, true)
					actor._impulse_velocity = journey.impulse
				else:
					_restore_portal_origin(journey.entry)
					$Interface/SaveNotice.text = "Портал не открылся."
		PortalJourney.Stage.DISCONNECTED:
			if journey.elapsed >= PortalJourney.WORLD_SECONDS:
				$Interface.hide()
				journey.begin_fall(not flute_owned)
		PortalJourney.Stage.FALL:
			journey.queue_redraw()
		PortalJourney.Stage.SKY_TRANSIT:
			queue_redraw()
			if journey.elapsed >= PortalJourney.SKY_FLASH_SECONDS:
				_arrive_from_sky_portal()
		PortalJourney.Stage.SKY_DESCENT:
			if actor.motion.grounded or journey.elapsed >= PortalJourney.SKY_DESCENT_LIMIT:
				_finish_sky_drop()
		PortalJourney.Stage.SKY_LANDING:
			queue_redraw()
			if journey.elapsed >= PortalJourney.SKY_LANDING_SECONDS:
				_end_portal_journey()


func _arrive_from_sky_portal() -> void:
	var destination := _portal_journey.destination
	if not _sky_landing_is_safe(_entity_location(destination), destination):
		destination = _choose_sky_portal_landing()
	if not destination.is_finite():
		_return_from_failed_sky_drop()
		return
	_release_portal_travelers()
	_portal_journey.destination = destination
	_move_home_travelers(destination, _entity_location(destination))
	actor.motion.elevation = PortalJourney.SKY_DROP_HEIGHT
	actor.motion.grounded = false
	actor._sync_projection()
	actor._update_rider_position()
	_portal_journey.stage = PortalJourney.Stage.SKY_DESCENT
	_portal_journey.elapsed = 0.0


func _finish_sky_drop() -> void:
	if not actor.motion.grounded or not is_zero_approx(actor.motion.elevation) \
			or not _sky_landing_is_safe(actor.location_id, actor.position):
		var replacement := _choose_sky_portal_landing()
		if not replacement.is_finite():
			_return_from_failed_sky_drop()
			return
		_move_home_travelers(replacement, _entity_location(replacement))
	_portal_journey.stage = PortalJourney.Stage.SKY_LANDING
	_portal_journey.elapsed = 0.0


func _return_from_failed_sky_drop() -> void:
	var entry := _portal_journey.entry
	_end_portal_journey()
	_restore_portal_origin(entry)


func _release_portal_travelers() -> void:
	for traveler in _portal_travelers:
		if is_instance_valid(traveler) and not traveler.is_queued_for_deletion():
			traveler.process_mode = _portal_travelers[traveler][0]
			traveler.visible = _portal_travelers[traveler][1]
	_portal_travelers.clear()


func _end_portal_journey() -> void:
	if _portal_journey.stage == PortalJourney.Stage.IDLE:
		return
	_release_portal_travelers()
	_portal_journey.reset()
	$Interface.show()
	queue_redraw()


# A transit can outlive a safe landing: the rest of the world keeps moving.
# Recover the same traveler group, not a second Luna or an invented route.
func _restore_portal_origin(entry: Vector2) -> bool:
	var address := _entity_location(entry)
	var scene := _phase_scene(entry)
	if _ordinary_arrival_is_safe(address, entry):
		_move_home_travelers(entry, address)
		return true
	for radius in [16.0, 32.0, 48.0, 64.0]:
		for sector in 8:
			var point: Vector2 = entry + Vector2.RIGHT.rotated(float(sector) * TAU / 8.0) * float(radius)
			if _phase_scene(point) == scene and _ordinary_arrival_is_safe(address, point):
				_move_home_travelers(point, address)
				return true
	var safe: Vector3 = actor.emergency_anchor
	var point := Vector2(safe.x, safe.y)
	if safe.is_finite() and _ordinary_arrival_is_safe(_entity_location(point), point, safe.z):
		_move_home_travelers(point, _entity_location(point), safe.z)
		return true
	# No artificial landing on an unsafe floor. The caller still restores
	# input and visibility so ordinary movement/recovery can resume.
	return false


func _portal_fall_note(letter: String) -> void:
	if _portal_journey.stage != PortalJourney.Stage.FALL:
		return
	var completed := _portal_journey.enter_note(letter)
	_note_audio.stream = _portal_voice[letter] if _portal_journey.singing else _tones[letter]
	_note_audio.play()
	if not completed:
		return
	if music_pavilion != null and music_pavilion.play():
		_end_portal_journey()
		return
	_restore_portal_origin(_portal_journey.entry)
	_end_portal_journey()
	$Interface/SaveNotice.text = "Музыкальный проход не открылся."


func _valid_edge_anchor(anchor: Array) -> bool:
	if anchor.is_empty():
		return true
	var point := Vector2(anchor[0], anchor[1])
	return actor.motion._has_support(point, 0.0, _decks, true) and actor.fits_walls_at(point, 0.0, actor.foot_radius()) and actor._is_dry(point, 0.0)


func _setup_highland() -> void:
	var oracle := spawn_entity({"id": Mountain.ORACLE_ID, "category": "oracle", "label": "Оракул", "material": "FABRIC"}, Mountain.ORACLE_POINT, 18.0)
	var ray := spawn_entity({"id": Mountain.RAY_ID, "category": "ray", "label": "Свободный скат", "material": "FABRIC"}, Mountain.RAY_POINT, 0.0)
	if oracle == null or ray == null:
		push_error("Could not place mountain residents")
		return
	oracle.set_parameter("behavior_mode", "IDLE")
	ray.set_parameter("behavior_mode", "IDLE")
	ray.set_parameter("size", 1.35)
	ray.set_parameter("rideable", true)
	ray.set_parameter("mass", Mountain.RAY_MASS)
	if ecology_fixture:
		ray.record.set_component("ABILITY_SET", {"instances": {Mountain.FLY_INSTANCE: {"ability_id": "FLY", "enabled": true, "protected": false}}})
	else:
		ray.flight_enabled = true
	for state in make_snapshot()["entities"]:
		if state["id"] in [Mountain.ORACLE_ID, Mountain.RAY_ID]:
			_initial_highland_states.append(state.duplicate(true))


# RE44: one ordinary Oracle, with a repeatable shrine window.
# Route progress is derived from the actual body position after reload or edits.
func _tick_oracle_route() -> void:
	if not observation_fixture:
		return
	var oracle := entities.get_entity(Mountain.ORACLE_ID) as EntityBody
	if oracle == null:
		return
	if not _schedule_available(oracle) or not oracle._can_act() or oracle.root_remaining > 0.0 or oracle.sink_remaining > 0.0:
		oracle.autonomous_destination = Vector2.INF
		return
	var visiting := world_clock.is_in_window(FriendRoutes.ORACLE_WALK_START, FriendRoutes.ORACLE_WALK_END)
	oracle.autonomous_destination = FriendRoutes.next_point(oracle.position, FriendRoutes.ORACLE_PATH, visiting)


func _tick_highland_ray() -> void:
	if not observation_fixture:
		return
	var ray := entities.get_entity(Mountain.RAY_ID) as EntityBody
	if ray == null:
		return
	ray.autonomous_flight_target = Vector3.INF
	# A local animal alternates between a resting window and ordinary flight.
	# Edited AI, loss of FLY, carried/ridden bodies and stasis retain precedence.
	if not ray._can_act() or not ray.get_parameter("ai_enabled") or ray.get_parameter("control_source") != "NONE" \
			or ray.get_parameter("behavior_mode") != "IDLE" or not ray.can_fly() or ray.is_attached() or ray.has_passenger() \
			or ray.root_remaining > 0.0 or not Mountain.H3.has_point(ray.position) \
			or actor.position.distance_to(Mountain.RAY_POINT) > 260.0:
		return
	# The same ray makes a short turn toward the shelf and descends back
	# to the lower resting stone. Boarding leaves steering to the rider.
	var minute := int(world_clock.minute_of_day()) % 8
	if minute >= 3 and minute < 6:
		ray.autonomous_flight_target = Vector3(Mountain.RAY_TURN.x, Mountain.RAY_TURN.y, 42.0)
	elif minute >= 6 or not ray.motion.grounded:
		var altitude := 42.0 if minute == 6 else 0.0
		ray.autonomous_flight_target = Vector3(Mountain.RAY_POINT.x, Mountain.RAY_POINT.y, altitude)
	else:
		ray.autonomous_destination = Mountain.RAY_POINT if ray.position.distance_to(Mountain.RAY_POINT) > 6.0 else Vector2.INF


func _highland_action() -> String:
	if not observation_fixture or not actor.motion.grounded or actor.is_attached() or actor.has_passenger():
		return ""
	if not highland.camera_owned and Mountain.TREE_POCKET.has_point(actor.position) and _within_reach(Mountain.CAMERA_POINT):
		return "Взять Камеру"
	var oracle := entities.get_entity(Mountain.ORACLE_ID) as EntityBody
	if _friend_available(oracle) and oracle.location_id == _entity_location(actor.position) and _within_reach(oracle.position, oracle.motion.elevation):
		return "Поговорить с Оракулом"
	if _time_ruin != null and _time_ruin.standing and TimeRuin.FLOOR["bounds"].has_point(actor.position) \
			and _within_reach(TimeRuin.RECORD):
		return "Рассмотреть каменную запись"
	if Mountain.H4.has_point(actor.position) and _within_reach(Mountain.H4_NOTE):
		return "Рассмотреть старые рисунки"
	return ""


func _interact_highland() -> bool:
	match _highland_action():
		"Взять Камеру":
			highland.camera_owned = true
			$Interface/SaveNotice.text = "Камера · F4: следовать за Луной / оставить кадр"
			queue_redraw()
			return true
		"Поговорить с Оракулом":
			$Interface/SaveNotice.text = "Оракул: Заметила, как лёгкие вещи подхватывает ветер? Тяжёлые иногда даже не шелохнутся."
			return true
		"Рассмотреть каменную запись":
			$Interface/SaveNotice.text = Music.arrows(Music.PHRASES["M07"]) if prism_active and crystal_observer.luna_eyes_open else "На камне сохранились выцветшие линии."
			return true
		"Рассмотреть старые рисунки":
			$Interface/SaveNotice.text = "На листе три рисунка одной скалы. Палочка рядом — разрыв. Палочка вдали — цельный контур. На третьем две перекрывающиеся области."
			return true
	return false


func cycle_compass() -> bool:
	if not highland.compass_owned or not (actor as EntityBody).accepts_player_input() or is_instance_valid(_debug_editor):
		return false
	highland.gravity_index = (highland.gravity_index + 1) % Mountain.STRENGTHS.size()
	_sync_highland_forces()
	return true


func _setup_profile_panel() -> void:
	_profile_panel = HeroProfilePanel.new()
	_profile_panel.position = Vector2(40, 85)
	$Interface.add_child(_profile_panel)
	_profile_panel.hide()


func _profile_edit_allowed(direct: bool = false) -> bool:
	var focus := active_luna_body()
	if not observation_fixture or not visible or not $Interface.visible or focus == null:
		return false
	if access.wand_mode != AccessState.DEVELOPER or wand_pair.held.is_empty() or not wand_pair.active().carried \
			or not focus.motion.grounded or not is_zero_approx(focus.motion.elevation) or focus.is_attached() \
			or focus.has_passenger() or is_instance_valid(_debug_editor):
		return false
	if direct:
		return _cursor_flags.get("DIRECT_HACK", false)
	return HeroProfile.within_projected_control(focus, _camera, $Interface/ProfilePortrait, 24.0)


func _completed_profile_branches() -> Dictionary:
	return HeroProfile.completed_branches(yuki.ownership, flask_state, ori.ownership, tamagotchi_owned, antimemetic.stage, social.oni_profile_unlocked())


func request_profile_change(profile_id: String) -> bool:
	var direct := _profile_direct_mode and _profile_panel.visible
	if not hero_profile.choose(profile_id, _completed_profile_branches(), _profile_edit_allowed(direct)):
		return false
	$Interface/ProfilePortrait.text = HeroProfile.NAMES[hero_profile.active]
	_sync_antimemetic_visibility()
	_tick_profile_attraction()
	queue_redraw()
	return true


func _open_profile_panel(direct: bool = false) -> bool:
	if not _profile_edit_allowed(direct) or not is_instance_valid(_profile_panel):
		return false
	_profile_direct_mode = direct
	_profile_panel.configure(hero_profile.available(_completed_profile_branches()), hero_profile.active, request_profile_change)
	apply_player_input(Vector2.ZERO)
	return true


func _setup_window_frame() -> void:
	_window_frame = WindowFrame.new()
	_window_frame.physics_tick = _tick_window_frame
	var layer := CanvasLayer.new()
	layer.layer = 1
	add_child(layer)
	layer.add_child(_window_frame)
	_frame_panel = PanelContainer.new()
	_frame_panel.position = Vector2(430, 340)
	_frame_panel.custom_minimum_size = Vector2(270, 56)
	_frame_switch = CheckButton.new()
	_frame_switch.text = "GAME_FRAME"
	_frame_switch.button_pressed = true
	_frame_switch.toggled.connect(_on_frame_switch)
	_frame_panel.add_child(_frame_switch)
	$Interface.add_child(_frame_panel)
	_frame_panel.hide()


func set_game_mode(mode: String) -> bool:
	if mode not in ["FULLSCREEN", "WINDOWED"] or not (actor as EntityBody).accepts_player_input():
		return false
	game_mode = mode
	_reset_window_frame()
	_update_window_visual()
	return true


func _reset_window_frame() -> void:
	game_frame_solid = true
	_frame_previous = Vector2.INF
	if is_instance_valid(_frame_panel):
		_frame_panel.hide()


func _update_window_visual() -> void:
	if is_instance_valid(_window_frame):
		_window_frame.active = game_mode == "WINDOWED"
		_window_frame.solid = game_frame_solid
		_window_frame.queue_redraw()


func _frame_world_bounds() -> Rect2:
	_camera.force_update_scroll()
	var extent := WindowFrame.logical_size(get_viewport().get_visible_rect().size) / _camera.zoom
	var center := highland.camera_lock if highland.camera_mode == "LOCKED" else _camera.position
	return Rect2(center - extent * (Vector2.ONE * 0.5 - WindowFrame.INSET), extent * (Vector2.ONE - WindowFrame.INSET * 2.0))


func _frame_edit_allowed() -> bool:
	if _room_view != null and _room_view.visible:
		return false
	if not desktop_requested.is_valid() or game_mode != "WINDOWED" or highland.camera_mode != "LOCKED" or not highland.camera_owned or access.wand_mode != AccessState.DEVELOPER or not actor.motion.grounded or actor.is_attached() or actor.has_passenger() or not (actor as EntityBody).accepts_player_input() or is_instance_valid(_debug_editor):
		return false
	var bounds := _frame_world_bounds()
	var point: Vector2 = actor.position - Vector2(0, actor.motion.elevation)
	return bounds.grow(2.0).has_point(point) and not bounds.grow(-actor.foot_radius() - 35.0).has_point(point)


func set_game_frame_solid(value: bool) -> bool:
	if not _frame_edit_allowed():
		return false
	game_frame_solid = value
	_update_window_visual()
	return true


func _on_frame_switch(value: bool) -> void:
	if set_game_frame_solid(value):
		_frame_panel.hide()
	else:
		_frame_switch.set_pressed_no_signal(game_frame_solid)


func _tick_window_frame() -> bool:
	_update_window_visual()
	if game_mode != "WINDOWED" or highland.camera_mode != "LOCKED" or not highland.camera_owned \
			or (_room_view != null and _room_view.visible):
		_frame_previous = Vector2.INF
		game_frame_solid = true
		return false
	if access.wand_mode != AccessState.DEVELOPER:
		game_frame_solid = true
	var bounds := _frame_world_bounds()
	var current: Vector2 = actor.position - Vector2(0, actor.motion.elevation)
	var previous := _frame_previous
	_frame_previous = current
	if previous == Vector2.INF or not bounds.has_point(previous) or previous.distance_to(current) > 64.0 or not actor.motion.grounded or actor.is_attached() or actor.has_passenger() or not (actor as EntityBody).accepts_player_input():
		return false
	if bounds.has_point(current):
		return false
	var inside := current.clamp(bounds.position + Vector2.ONE, bounds.end - Vector2.ONE)
	var safe := inside + Vector2(0, actor.motion.elevation)
	if not can_return_traveler(safe, actor.motion.elevation):
		# A border crossing cannot replace an existing safe return anchor with an unsafe one.
		safe = previous + Vector2(0, actor.motion.elevation)
		if not can_return_traveler(safe, actor.motion.elevation):
			return false
		inside = previous
	actor.position = safe
	actor.motion.reset_on_surface(safe, actor.motion.elevation)
	actor.location_id = _entity_location(safe)
	actor._sync_projection()
	_frame_previous = inside
	if not game_frame_solid and access.wand_mode == AccessState.DEVELOPER and desktop_requested.is_valid():
		_frame_crossing = true
		var crossed: bool = desktop_requested.call()
		_frame_crossing = false
		if crossed:
			_reset_window_frame()
			return true
	actor._impulse_velocity = Vector2.ZERO
	actor.velocity = Vector2.ZERO
	return false


func _camera_subject() -> EntityBody:
	var target := entities.get_entity(highland.camera_target) as EntityBody
	if target != null and target.get_parameter("alive") and target.visible:
		return target
	if not highland.camera_target.is_empty():
		highland.camera_target = ""
		if not actor.accepts_player_input():
			for identity in entities.list_ids():
				var candidate := entities.get_entity(identity) as EntityBody
				if candidate is LunaClone and candidate.accepts_player_input():
					highland.camera_target = candidate.entity_id
					return candidate
	return actor


func active_luna_body() -> EntityBody:
	var focus := _camera_subject() if highland.camera_mode == "FOLLOW" else actor
	if focus is LunaClone and focus.accepts_player_input():
		return focus
	return actor if actor.accepts_player_input() else null


func _wand_caster() -> EntityBody:
	return active_luna_body()


func _luna_self_rights() -> bool:
	return active_luna_body() != null and visible and projection.carried \
		and access.wand_mode == AccessState.DEVELOPER and not forest_dream_active()


func _camera_focus_options() -> Array[Dictionary]:
	var choices: Array[Dictionary] = [{"name": "Луна", "value": ""}]
	var extent := _camera.get_viewport_rect().size / _camera.zoom
	var bounds := Rect2(_camera.get_screen_center_position() - extent * 0.5, extent)
	for identity in entities.list_ids():
		var body := _wand_target(identity)
		if body == null or body == actor or not body.visible or not body.get_parameter("alive"):
			continue
		if identity != highland.camera_target and not bounds.has_point(body.position - Vector2(0, body.motion.elevation)):
			continue
		choices.append({"name": body.record.display_name + " · " + identity, "value": identity})
	return choices


func _set_camera_target(identity: Variant) -> bool:
	if not _luna_self_rights() or not highland.camera_owned or not identity is String:
		return false
	if not _camera_focus_options().any(func(choice): return choice["value"] == identity):
		return false
	highland.camera_target = identity
	_update_local_camera()
	_camera.reset_smoothing()
	_sync_mountain_bridge()
	return true


func _self_editor_fields() -> Array[Dictionary]:
	var focus := active_luna_body()
	var fields: Array[Dictionary] = []
	if focus is LunaClone:
		fields.append({"id": "LUNA_FORM", "label": "LUNA_FORM", "kind": "enum",
			"value": "CHIBI" if focus.get_parameter("size") < 0.75 else "CLASSIC",
			"choices": [{"name": "CHIBI", "value": "CHIBI"}, {"name": "CLASSIC", "value": "CLASSIC"}]})
	for key: String in SELF_FIELDS:
		var spec := parameters.get_spec(focus.record.category, key)
		if not spec.is_empty() and focus.can_edit_parameter(key):
			spec["value"] = focus.get_parameter(key)
			fields.append(spec)
	return fields


func _edit_active_luna(key: String, value: Variant) -> bool:
	var focus := _editor_luna
	if not is_instance_valid(focus) or not _luna_self_rights() or focus != active_luna_body():
		return false
	if key == "LUNA_FORM":
		return focus is LunaClone and value in ["CHIBI", "CLASSIC"] \
			and focus.set_parameter("size", 0.5 if value == "CHIBI" else 1.0)
	return key in SELF_FIELDS and focus.set_parameter(key, value)


func toggle_camera_lock() -> bool:
	if not highland.camera_owned or is_instance_valid(_debug_editor) or active_luna_body() == null:
		return false
	if highland.camera_mode == "FOLLOW":
		if _room_view != null and _room_view.visible:
			return false
		_update_local_camera()
		_camera.reset_smoothing()
		_camera.force_update_scroll()
		highland.camera_lock = _camera.position
		highland.camera_mode = "LOCKED"
	else:
		highland.camera_mode = "FOLLOW"
	_reset_window_frame()
	_update_local_camera()
	_camera.reset_smoothing()
	_sync_mountain_bridge()
	return true


func return_to_luna() -> bool:
	_stop_time_forward()
	if not super.return_to_luna():
		return false
	highland.camera_mode = "FOLLOW"
	highland.camera_target = ""
	_reset_window_frame()
	_update_local_camera()
	_camera.reset_smoothing()
	_sync_mountain_bridge()
	return true


func _has_valley_wind() -> bool:
	var source := entities.get_entity(AM.WIND_EMOT) as EntityBody
	return source != null and not source.stowed and source.get_parameter("alive") and source.get_parameter("asleep") \
		and source.motion.grounded and is_zero_approx(source.motion.elevation) \
		and not source.is_attached() and AM.WIND_NEST.has_point(source.position)


func _sync_highland_forces() -> void:
	if not observation_fixture:
		return
	var wind := _has_valley_wind()
	for id in entities.list_ids():
		var body := entities.get_entity(id) as EntityBody
		if body == null:
			continue
		body.environmental_wind = Mountain.wind_at(body.position, body.motion.elevation) if wind and id != AM.WIND_EMOT else Vector3.ZERO
		body.world_gravity_multiplier = float(Mountain.STRENGTHS[highland.gravity_index]) if highland.compass_owned else 1.0


func _sync_mountain_bridge() -> void:
	if not observation_fixture or phantom_active():
		return
	_camera.force_update_scroll()
	var extent := _camera.get_viewport_rect().size / _camera.zoom
	var view := Rect2(_camera.get_screen_center_position() - extent * 0.5, extent)
	for surface in [Mountain.CAMERA_BRIDGE, Edge.R07, Edge.BRIDGE, LumaObservation.ROOF_BRIDGE]:
		var bounds: Rect2 = surface["bounds"]
		var projected := Rect2(bounds.position - Vector2(0, float(surface["height"])), bounds.size)
		var solid := Solidity.solid_for(Solidity.WHEN_UNOBSERVED, Solidity.CAMERA, {"player_camera": view.intersects(projected)})
		if solid and not _surfaces.has(surface):
			_surfaces.append(surface)
		elif not solid:
			_surfaces.erase(surface)


func _mountain_music_response() -> bool:
	if not observation_fixture or actor.position.distance_to(Mountain.M07_SOURCE) > 160.0 or Mountain.SKY != _entity_location(actor.position) or not is_instance_valid(_am_audio):
		return false
	_mountain_echo = 3.0
	_am_audio.position = Mountain.M07_SOURCE
	_am_audio.stream = Music.tone("U")
	_am_audio.play()
	queue_redraw()
	return true


func _mountain_anchor_pull() -> bool:
	if Mountain.SKY != _entity_location(actor.position):
		return false
	var point := Vector2(Mountain.ANCHOR.x, Mountain.ANCHOR.y)
	var distance: float = actor.position.distance_to(point)
	if distance > 190.0 or distance < 24.0 or not _am_line_clear(point):
		return false
	return actor.apply_impulse((point - actor.position).normalized() * 160.0, 215.0)


func _setup_antimemetic() -> void:
	_am_definitions.assign(AM.DEFINITIONS)
	if forest_depths_enabled:
		_am_definitions.append(ForestUnderside.RESIDENT)
	for definition in _am_definitions:
		var body := spawn_entity(definition, definition["point"], 0.0)
		if body == null:
			push_error("Could not place permanent L1 entity " + definition["id"])
			continue
		body.set_parameter("size", definition["size"])
		body.set_parameter("speed", definition["speed"])
		body.set_parameter("behavior_mode", "IDLE" if definition["id"] in [AM.GIANT, AM.WIND_EMOT, ForestUnderside.GLADE_EMOT] or definition["id"] in AM.CITY_WORKERS else "WANDER")
		if definition["id"] == AM.WIND_EMOT:
			body.set_parameter("asleep", true)
		body.set_parameter("color", Color("87bfe8") if definition["id"] == AM.GIANT else Color("f49fc9"))
		body.hide()
	_city_infrastructure = CityInfrastructure.new()
	_city_infrastructure.setup(self)
	for state in make_snapshot()["entities"]:
		if CityInfrastructure.CUPS.has(state["id"]) or _am_definitions.any(func(definition): return definition["id"] == state["id"]):
			_initial_am_states.append(state.duplicate(true))
	_am_audio = AudioStreamPlayer2D.new()
	_am_audio.max_distance = 400.0
	_am_audio.volume_db = -10.0
	add_child(_am_audio)
	_am_stomp = AM.footfall()
	_connect_bridge_body()


func _am_is_hidden(body: EntityBody) -> bool:
	return body != null and AM.SPECIES.has(body.record.category)


func _am_line_clear(point: Vector2) -> bool:
	# Same physical authored walls as movement; avoid a reveal through room walls.
	var origin: Vector2 = actor.position
	for wall in _walls:
		if actor.motion.elevation >= float(wall["height"]):
			continue
		var bounds: Rect2 = wall["bounds"]
		if bounds.has_point(point):
			continue # A monument's own face is the observed surface.
		var corners := [bounds.position, Vector2(bounds.end.x, bounds.position.y), bounds.end, Vector2(bounds.position.x, bounds.end.y)]
		for index in range(4):
			if Geometry2D.segment_intersects_segment(origin, point, corners[index], corners[(index + 1) % 4]) != null:
				return false
	return true


func _am_revealed(body: EntityBody) -> bool:
	return ((antimemetic.stage > 0 and antimemetic.active) or hero_profile.sees_hidden_creatures()) and body != null and body.get_parameter("alive") and body.location_id == _entity_location(actor.position) and actor.position.distance_to(body.position) <= AM.REVEAL_RANGE and _am_line_clear(body.position)


func _am_gaze(body: EntityBody) -> bool:
	return body != null and body.location_id == _entity_location(actor.position) and bool(crystal_observer.evaluate(actor, null, body.global_position)["luna_eyes"]) and _am_line_clear(body.position)


func _sync_antimemetic_visibility(record_observations: bool = false) -> void:
	if not observation_fixture:
		return
	for definition in _am_definitions:
		var body := entities.get_entity(definition["id"]) as EntityBody
		if body == null:
			continue
		body.visible = not body.stowed and _am_revealed(body)
		if record_observations and body.visible and _am_gaze(body):
			antimemetic.observe(body.record.category)
			if body.entity_id == AM.GIANT and (City.HIDDEN_STREET.has_point(actor.position) or AM.NICHE.has_point(actor.position)):
				antimemetic.seen_giant = true


func toggle_lantern() -> bool:
	if antimemetic.stage == 0 or not observation_fixture or not (actor as EntityBody).accepts_player_input() or is_instance_valid(_debug_editor):
		return false
	antimemetic.active = not antimemetic.active
	_sync_antimemetic_visibility()
	queue_redraw()
	return true


func _schedule_available(body: EntityBody) -> bool:
	return _friend_available(body) and body.get_parameter("behavior_mode") == "IDLE" and body.get_parameter("control_source") == "NONE"


func _friend_threshold(body: EntityBody, source: Vector2, destination: Vector2) -> bool:
	if body.position.distance_to(source) >= 8.0 or not _friend_safe(body, destination, 0.0):
		return false
	_place_friend(body, destination, 0.0)
	body.direction = Vector2.ZERO
	return true


func _tick_city_friend_schedules() -> void:
	if not observation_fixture:
		return
	var evening := world_clock.phase() in [WorldClock.Phase.EVENING, WorldClock.Phase.NIGHT]
	for id in [City.YUKI, City.ORI]:
		if _friend_at_cafe(id) or (id == City.ORI and city_tools.ori_stage in [1, 2] and ori.ownership == 1):
			continue
		var body := entities.get_entity(id) as EntityBody
		if not _schedule_available(body):
			if body != null:
				body.autonomous_destination = Vector2.INF
			continue
		var room: Rect2 = City.WORKSHOP if id == City.YUKI else City.SHOP
		var inside: Array = FriendRoutes.YUKI_INSIDE if id == City.YUKI else FriendRoutes.ORI_INSIDE
		var outside: Array = FriendRoutes.YUKI_OUTSIDE if id == City.YUKI else FriendRoutes.ORI_OUTSIDE
		if room.has_point(body.position):
			if evening and _friend_threshold(body, inside[-1], outside[0]):
				continue
			body.autonomous_destination = FriendRoutes.next_point(body.position, inside, evening)
		elif id == City.ORI and City.CAFE.has_point(body.position):
			var night := world_clock.phase() == WorldClock.Phase.NIGHT
			if not night and _friend_threshold(body, FriendRoutes.ORI_CAFE_INSIDE[0], City.DOORS[0]["outside"]):
				continue
			body.autonomous_destination = FriendRoutes.next_point(body.position, FriendRoutes.ORI_CAFE_INSIDE, night)
		elif _entity_location(body.position) == City.CITY_ID:
			if not evening and _friend_threshold(body, outside[0], inside[-1]):
				continue
			if id == City.ORI:
				var night := world_clock.phase() == WorldClock.Phase.NIGHT
				if night and _friend_threshold(body, City.DOORS[0]["outside"], FriendRoutes.ORI_CAFE_INSIDE[0]):
					continue
				var goal := FriendRoutes.ORI_NIGHT_OUTSIDE.size() - 1 if night else (outside.size() - 1 if evening else 0)
				body.autonomous_destination = FriendRoutes.next_point_toward(body.position, FriendRoutes.ORI_NIGHT_OUTSIDE, goal)
			else:
				body.autonomous_destination = FriendRoutes.next_point(body.position, outside, evening)
		else:
			body.autonomous_destination = Vector2.INF


func _tick_toffi_route() -> void:
	var toffi := entities.get_entity(City.TOFFI) as EntityBody
	if toffi == null or _friend_at_cafe(City.TOFFI):
		return
	if not _schedule_available(toffi):
		toffi.autonomous_destination = Vector2.INF
		return
	var secret_visit := City.HIDDEN_STREET.has_point(actor.position) or AM.NICHE.has_point(actor.position)
	var meadow_time := FriendRoutes.toffi_meadow_time(world_clock.minute_of_day()) and not secret_visit
	var point := toffi.position
	# A secret approach never completes an ordinary meeting. The same Toffi
	# travels from the meadows, or exits Ori's shop, to the optional street.
	if _entity_location(point) == Meadows.LOCATION_ID:
		if meadow_time:
			var joy := entities.get_entity(AM.JOY) as EntityBody
			if point.distance_to(FriendRoutes.TOFFI_MEADOW) < 75.0 and joy != null and joy.get_parameter("alive") and Meadows.M2.has_point(joy.position):
				var play_point := (joy.position + Vector2(36, 0)).clamp(Meadows.M2.position + Vector2(20, 20), Meadows.M2.end - Vector2(20, 20))
				toffi.autonomous_destination = play_point if point.distance_to(play_point) > 8.0 else Vector2.INF
			else:
				toffi.autonomous_destination = FriendRoutes.next_point(point, FriendRoutes.MEADOW_PATH, false)
		elif not _friend_threshold(toffi, FriendRoutes.MEADOW_GATE, FriendRoutes.CITY_GATE):
			toffi.autonomous_destination = FriendRoutes.next_point(point, FriendRoutes.MEADOW_PATH, true)
		return
	if City.SHOP.has_point(point):
		if not meadow_time and not secret_visit:
			toffi.autonomous_destination = FriendRoutes.next_point(point, FriendRoutes.SHOP_PATH, true)
		elif not _friend_threshold(toffi, FriendRoutes.SHOP_INSIDE, FriendRoutes.SHOP_GATE):
			toffi.autonomous_destination = FriendRoutes.next_point(point, FriendRoutes.SHOP_PATH, false)
		return
	if _entity_location(point) != City.CITY_ID:
		toffi.autonomous_destination = Vector2.INF
		return
	# The secret branch rejoins the public plaza before leaving for another site.
	if point.y < 470.0 and point.x >= 5030.0:
		toffi.autonomous_destination = FriendRoutes.next_point(point, FriendRoutes.SECRET_PATH, secret_visit)
		return
	if secret_visit:
		if point.distance_to(FriendRoutes.PLAZA_TURN) < 8.0:
			toffi.autonomous_destination = FriendRoutes.SECRET_PATH[1]
		elif point.y >= 480.0 and point.x >= 5130.0:
			toffi.autonomous_destination = FriendRoutes.PLAZA_TURN
		else:
			toffi.autonomous_destination = FriendRoutes.next_point(point, FriendRoutes.CITY_PATH, true)
		return
	if meadow_time:
		if not _friend_threshold(toffi, FriendRoutes.CITY_GATE, FriendRoutes.MEADOW_GATE):
			toffi.autonomous_destination = FriendRoutes.next_point(point, FriendRoutes.CITY_PATH, false)
	elif not _friend_threshold(toffi, FriendRoutes.SHOP_GATE, FriendRoutes.SHOP_INSIDE):
		toffi.autonomous_destination = FriendRoutes.next_point(point, FriendRoutes.CITY_PATH, true)


func _toffi_secret_action() -> String:
	if not observation_fixture or not actor.motion.grounded or actor.is_attached() or not AM.NICHE.has_point(actor.position):
		return ""
	var toffi := entities.get_entity(City.TOFFI) as EntityBody
	var giant := entities.get_entity(AM.GIANT) as EntityBody
	if not _friend_available(toffi) or giant == null or not AM.NICHE.has_point(toffi.position) or not _within_reach(toffi.position, toffi.motion.elevation):
		return ""
	if antimemetic.stage == 0:
		return "Взять Фонарь у Тоффи"
	if antimemetic.stage == 1 and antimemetic.seen_giant and actor.position.distance_to(giant.position) >= 115.0 and not _am_gaze(giant):
		return "Вернуться к Тоффи"
	return ""


func _interact_toffi_secret() -> bool:
	match _toffi_secret_action():
		"Взять Фонарь у Тоффи":
			antimemetic.stage = 1
			antimemetic.active = true
			_sync_antimemetic_visibility()
			$Interface/SaveNotice.text = "Тоффи: Сюда! Только не стой посреди дороги!"
			return true
		"Вернуться к Тоффи":
			antimemetic.stage = 2
			$Interface/SaveNotice.text = "Тоффи: Они же никуда не исчезали. Ты просто забывала, на что смотрела. Получено: Фонарь."
			return true
	return false


func _tick_antimemetic(delta: float) -> void:
	if not observation_fixture:
		return
	_tick_toffi_route()
	var curious := entities.get_entity(AM.CURIOUS) as EntityBody
	if curious != null:
		var phase := int(world_clock.minute_of_day() / 4.0) % AM.F3_EMOT_WALK.size()
		curious.ambient_destination = AM.F3_EMOT_WALK[phase] \
			if AM.F3_EMOT_BANK.has_point(curious.position) and _ambient_walker(curious, false) else Vector2.INF
	var giant := entities.get_entity(AM.GIANT) as EntityBody
	if giant != null and giant.get_parameter("ai_enabled") and giant.get_parameter("behavior_mode") == "IDLE" and not giant.is_attached() and not giant.has_passenger():
		# The personal gaze is a stimulus even before the player can perceive the body.
		if (City.HIDDEN_STREET.has_point(actor.position) or AM.NICHE.has_point(actor.position)) and _am_gaze(giant):
			var point: Vector2 = actor.position.clamp(AM.GIANT_RANGE.position + Vector2(6, 6), AM.GIANT_RANGE.end - Vector2(6, 6))
			giant.autonomous_destination = point if giant.position.distance_to(point) > 5.0 else Vector2.INF
		else:
			giant.autonomous_destination = AM.DEFINITIONS[0]["point"] if giant.position.distance_to(AM.DEFINITIONS[0]["point"]) > 8.0 else Vector2.INF
	elif giant != null:
		giant.autonomous_destination = Vector2.INF
	var joy := entities.get_entity(AM.JOY) as EntityBody
	var fox := entities.get_entity(Meadows.FOX_ID) as EntityBody
	if joy != null:
		joy.autonomous_destination = Vector2.INF
		if fox != null and joy.get_parameter("ai_enabled") and joy.get_parameter("behavior_mode") == "WANDER" and Meadows.M2.has_point(fox.position) and Meadows.M2.has_point(joy.position) and joy.position.distance_to(fox.position) > 40.0 and joy.position.distance_to(fox.position) < 130.0:
			joy.autonomous_destination = fox.position + Vector2(26, 0)
	_sync_antimemetic_visibility(true)
	var redraw := antimemetic.visit(AM.MONUMENT_ZONE.has_point(actor.position))
	_am_echo_remaining = maxf(0.0, _am_echo_remaining - delta)
	for definition in _am_definitions:
		var body := entities.get_entity(definition["id"]) as EntityBody
		if body == null or body.stowed or not body.get_parameter("alive") \
				or body.location_id != _entity_location(actor.position) or body.position.distance_to(actor.position) > 330.0:
			continue
		var tracks: Array = _am_tracks.get(body.entity_id, [])
		if tracks.is_empty() or body.position.distance_to(tracks[-1]) > (22.0 if body.entity_id == AM.GIANT else 17.0):
			if not tracks.is_empty() and is_instance_valid(_am_audio):
				if body.entity_id == AM.GIANT:
					_play_am_sound(body.position, _am_stomp)
				elif body == curious and body.motion.grounded and not body.is_attached() \
						and not music_focus and _am_echo_remaining == 0.0 and body.position.distance_to(actor.position) < 120.0:
					_play_am_sound(body.position, _am_stomp, 2.2, -22.0)
			tracks.append(body.position)
			if tracks.size() > 4:
				tracks.pop_front()
			_am_tracks[body.entity_id] = tracks
		redraw = true
	if redraw or _am_echo_remaining > 0.0:
		queue_redraw()


func _monument_visible() -> bool:
	return observation_fixture and antimemetic.stage > 0 and antimemetic.active and _entity_location(actor.position) == ForestBank.LOCATION_ID and actor.position.distance_to(AM.MONUMENT_POINT) <= AM.REVEAL_RANGE and _am_line_clear(AM.MONUMENT_POINT)


func monument_read() -> String:
	if not _monument_visible() or not prism_active or not crystal_observer.luna_eyes_open or not _within_reach(AM.MONUMENT_POINT):
		return ""
	return Runes.encode(AM.COMMANDS[antimemetic.monument_index])


func _am_music_response() -> bool:
	var nearest: EntityBody
	var distance := 175.0
	for id in [AM.JOY, AM.CURIOUS, ForestUnderside.GLADE_EMOT]:
		var body := entities.get_entity(id) as EntityBody
		if body == null or body.stowed or not body.get_parameter("alive") \
				or body.location_id != _entity_location(actor.position) or not _am_line_clear(body.position):
			continue
		var gap: float = body.position.distance_to(actor.position)
		if gap < distance:
			distance = gap
			nearest = body
	if nearest == null or not is_instance_valid(_am_audio):
		return false
	_am_echo_id = nearest.entity_id
	_am_echo_remaining = 3.0
	_play_am_sound(nearest.position, Music.tone("L"))
	queue_redraw()
	return true


func _play_am_sound(point: Vector2, sample: AudioStreamWAV, pitch: float = 1.0, volume: float = -10.0) -> void:
	_am_audio.position = point
	_am_audio.stream = sample
	_am_audio.pitch_scale = pitch
	_am_audio.volume_db = volume
	_am_audio.play()


func _draw_antimemetic() -> void:
	for id in _am_tracks:
		var body := entities.get_entity(id) as EntityBody
		if body == null or body.location_id != _entity_location(actor.position):
			continue
		for point in _am_tracks[id]:
			draw_circle(point, 7.0 if id == AM.GIANT else 3.0, Color(0.31, 0.30, 0.40, 0.55))
	if _am_echo_remaining > 0.0:
		var body := entities.get_entity(_am_echo_id) as EntityBody
		if body != null and body.location_id == _entity_location(actor.position):
			draw_arc(body.position, 18.0 + (3.0 - _am_echo_remaining) * 7.0, 0.0, TAU, 24, Color(0.72, 0.82, 0.88, _am_echo_remaining / 3.0), 1.0)
	if _monument_visible():
		var bounds: Rect2 = AM.MONUMENT["bounds"]
		draw_rect(Rect2(bounds.position - Vector2(0, 58), bounds.size + Vector2(0, 58)), Color("606678"))
		draw_rect(Rect2(bounds.position - Vector2(-5, 53), Vector2(22, 42)), Color("8795a0"), false, 2.0)
		draw_circle(bounds.position + Vector2(6, -25), 3.0, Color("c7e5d6"))
		var reading := monument_read()
		if not reading.is_empty():
			Runes.draw_encoded(self, reading, AM.MONUMENT_POINT + Vector2(-75, -65), Color("f4d99d"), 0.85)
	draw_string(ThemeDB.fallback_font, Vector2(2110, 93), "↑ ↓ → ↓ ← ↑", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("c8c2d2"))


func _spawn_city() -> void:
	_c6_facade = City.create_c6_facade()
	add_child(_c6_facade)
	_sync_c6_facade()
	for definition in City.DEFINITIONS:
		var body := spawn_entity(definition, definition["point"], definition["height"])
		if body == null:
			push_error("Could not place city entity " + definition["id"])
			continue
		match body.entity_id:
			City.BREAD:
				body.set_parameter("size", 0.45)
				body.set_parameter("mass", 0.15)
				body.set_parameter("pickable", true)
				body.set_parameter("behavior_mode", "WANDER")
			City.BENCH:
				body.set_parameter("alive", true)
				body.set_parameter("behavior_mode", "IDLE")
				body.set_parameter("size", 1.3)
				body.set_parameter("speed", 0.6)
				body.set_parameter("mass", 4.0)
			City.CAT:
				body.set_parameter("size", 0.6)
				body.set_parameter("speed", 0.7)
			City.RAY:
				body.set_parameter("size", 0.65)
				body.set_parameter("speed", 0.75)
				body.set_parameter("behavior_mode", "IDLE")
			City.TOFFI, City.YUKI, City.ORI:
				body.set_parameter("behavior_mode", "IDLE")
			City.CRATE:
				body.set_parameter("mass", 1.3)
				body.set_parameter("pickable", true)
			City.UMBRELLA:
				body.set_parameter("alive", true)
				body.set_parameter("behavior_mode", "IDLE")
				body.set_parameter("size", 0.75)
	for entry in make_snapshot()["entities"]:
		for definition in City.DEFINITIONS:
			if entry["id"] == definition["id"]:
				_initial_city_states.append(entry)


func _sync_c6_facade() -> void:
	if luma_observation != null:
		luma_observation.sync_awning()
	if is_instance_valid(_c6_facade) and is_instance_valid(actor):
		_c6_facade.visible = not City.c6_behind_facade(actor.position, actor.motion.elevation)


func _tick_city() -> void:
	if not observation_fixture:
		return
	_sync_c6_facade()
	if not luna_door_session.is_empty() and not _door_session_is_live():
		luna_door_session.clear()
		queue_redraw()
	var bench := entities.get_entity(City.BENCH) as EntityBody
	if bench != null and city_bench_active and bench.get_parameter("alive") and bench.get_parameter("ai_enabled") \
			and not bench.is_attached() and City.PLAZA.merge(City.STREET).merge(City.STATION).has_point(bench.position):
		var target: Vector2 = City.BENCH_ROUTE[city_bench_step]
		if bench.position.distance_to(target) <= 5.0 and bench.motion.grounded:
			city_bench_step = (city_bench_step + 1) % City.BENCH_ROUTE.size() if city_bench_step != City.BENCH_ROUTE.size() - 1 else city_bench_step
			target = City.BENCH_ROUTE[city_bench_step]
		bench.autonomous_destination = target
		if City.STREET.merge(City.PLAZA).has_point(actor.position) and bench.position.distance_to(actor.position) <= 150.0 \
				and bench.direction.length_squared() > 0.05:
			city_bench_observed = true
	elif bench != null:
		bench.autonomous_destination = Vector2.INF
	var ray := entities.get_entity(City.RAY) as EntityBody
	if ray != null and not city_ray_settled and City.STATION.has_point(actor.position) and ray.get_parameter("ai_enabled") \
			and not ray.is_attached():
		if ray.position.distance_to(City.RAY_REST) <= 5.0 and ray.motion.grounded:
			city_ray_settled = true
			ray.autonomous_destination = Vector2.INF
		else:
			ray.autonomous_destination = City.RAY_REST


func _city_door_action() -> Dictionary:
	if not observation_fixture or not actor.motion.grounded or actor.is_attached():
		return {}
	for door in City.DOORS:
		var outside: Vector2 = door["outside"]
		var inside: Vector2 = door["inside"]
		if actor.position.distance_to(outside) <= 21.0 and absf(actor.motion.elevation) < 1.0:
			return {"point": inside, "address": door["address"], "label": "Войти: " + door["name"]}
		if actor.position.distance_to(inside) <= 21.0 and absf(actor.motion.elevation) < 1.0:
			if door["id"] == "room" and _door_session_is_live():
				var back := _door_return_point()
				if not back.is_empty():
					return back
			return {"point": outside, "address": City.CITY_ID, "label": "Выйти на улицу"}
	return {}


func _city_station_destination() -> String:
	if not observation_fixture or not public_ride_requested.is_valid() or not actor.motion.grounded or actor.is_attached():
		return ""
	if actor.position.distance_to(City.MEADOWS_STATION) <= 22.0 and is_zero_approx(actor.motion.elevation):
		return City.CITY_ID
	if actor.position.distance_to(City.BOARD) <= 22.0 and is_zero_approx(actor.motion.elevation):
		return Meadows.LOCATION_ID
	return ""


func _toffi_shop_chat() -> bool:
	if not observation_fixture or not actor.motion.grounded or actor.is_attached() or not City.SHOP.has_point(actor.position):
		return false
	var toffi := entities.get_entity(City.TOFFI) as EntityBody
	var ori_body := entities.get_entity(City.ORI) as EntityBody
	return _friend_available(toffi) and _friend_available(ori_body) and City.SHOP.has_point(toffi.position) and City.SHOP.has_point(ori_body.position) and toffi.position.distance_to(ori_body.position) < 100.0 and _within_reach(toffi.position, toffi.motion.elevation)


func _city_friend_action() -> String:
	if not observation_fixture or not actor.motion.grounded or actor.is_attached():
		return ""
	var yuki_body := entities.get_entity(City.YUKI) as EntityBody
	if yuki_body != null and City.WORKSHOP.has_point(actor.position) and City.WORKSHOP.has_point(yuki_body.position) \
			and yuki_body.get_parameter("alive") and _within_reach(yuki_body.position, yuki_body.motion.elevation) and city_bench_observed and city_bench_active:
		return "Обсудить скамейку с Юки"
	return ""


func _city_friend_interact(action: String) -> bool:
	if action != _city_friend_action():
		return false
	if action == "Обсудить скамейку с Юки":
		city_bench_active = false
		var bench := entities.get_entity(City.BENCH) as EntityBody
		if bench != null:
			bench.autonomous_destination = Vector2.INF
		social.complete("YUKI")
		$Interface/SaveNotice.text = "Юки: Кажется, скамейка решила дождаться рейса."
		return true
	return false


func _spawn_oni() -> void:
	var oni := spawn_entity({"id": Visits.ONI_ID, "category": "oni", "label": "Они", "material": "FABRIC"}, Visits.LAKE, 0.0)
	if oni == null:
		push_error("Could not place Oni")
		return
	oni.set_parameter("behavior_mode", "IDLE")
	oni.set_parameter("speed", 1.25)
	oni.set_parameter("color", Color("efb68e"))
	for entry in make_snapshot()["entities"]:
		if entry["id"] == Visits.ONI_ID:
			_initial_oni = entry


func _tick_oni() -> void:
	if _friend_at_cafe(Visits.ONI_ID):
		return
	var oni := entities.get_entity(Visits.ONI_ID) as EntityBody
	if not _schedule_available(oni):
		if oni != null:
			oni.autonomous_destination = Vector2.INF
		return
	var daytime := world_clock.phase() in [WorldClock.Phase.DAY, WorldClock.Phase.EVENING]
	var destination := Visits.destination_index(world_clock.minute_of_day(), daytime)
	var wants_refuge := _oni_wants_refuge()
	if oni_route_index >= Visits.W8_FIRST_INDEX:
		_tick_oni_refuge(oni, wants_refuge)
		return
	if wants_refuge:
		destination = Visits.W8_JUNCTION
	# If a camera-dependent span vanishes, actual physics owns recovery.
	# Reconcile a recovered body with its own shore, never snap it to the target.
	if oni_route_index in [Visits.BRIDGE_WEST_INDEX, Visits.BRIDGE_EAST_INDEX] and not _surfaces.has(Edge.R07):
		if Coast.CAPE.has_point(oni.position):
			oni_route_index = Visits.BRIDGE_WEST_INDEX
		elif Edge.D0.has_point(oni.position):
			oni_route_index = Visits.BRIDGE_EAST_INDEX
		else:
			oni.autonomous_destination = Vector2.INF
			return
	var target: Vector2 = Visits.ROUTE[oni_route_index]
	if oni.position.distance_to(target) < 5.0:
		if destination == oni_route_index:
			if wants_refuge and oni_route_index == Visits.W8_JUNCTION:
				oni_route_index = Visits.W8_FIRST_INDEX
				oni.autonomous_destination = Visits.ROUTE[oni_route_index]
			else:
				oni.autonomous_destination = Vector2.INF
			return
		var next := oni_route_index + (1 if destination > oni_route_index else -1)
		if mini(next, oni_route_index) == Visits.BRIDGE_WEST_INDEX and not _surfaces.has(Edge.R07):
			oni.autonomous_destination = Vector2.INF
			return
		oni_route_index = next
		target = Visits.ROUTE[oni_route_index]
	oni.autonomous_destination = target


func _oni_wants_refuge() -> bool:
	# She can investigate independently, and an already-open passage permits
	# the visit without making the player wait for a specific hour.
	return Visits.private_refuge_period(world_clock.minute_of_day()) or (
		_w8_open and _entity_location(actor.position) in [W8.PASSAGE, W8.REFUGE])


func _tick_oni_refuge(oni: EntityBody, wants_refuge: bool) -> void:
	# The same physical NPC walks the existing dry geometry. Only the real
	# W8 doorway permits a threshold transfer, under the same return rule as Luna.
	if not _w8_open and oni_route_index in [Visits.W8_NEAR_INDEX, Visits.W8_FAR_INDEX]:
		if oni.position.y < W8.SEAM["bounds"].position.y:
			oni_route_index = Visits.W8_NEAR_INDEX
		elif W8.LANDING.has_point(oni.position):
			oni.autonomous_destination = Vector2.INF
			return
		else:
			# If a support disappears underfoot, the ordinary motion system
			# handles falling and recovery; do not move across the closed seam.
			oni.autonomous_destination = Vector2.INF
			return
	var target: Vector2 = Visits.ROUTE[oni_route_index]
	if oni.position.distance_to(target) >= 5.0:
		oni.autonomous_destination = target
		return
	if wants_refuge:
		if oni_route_index == Visits.W8_STUDY_INDEX:
			oni.autonomous_destination = Vector2.INF
			return
		if oni_route_index == Visits.W8_NEAR_INDEX and not _w8_open:
			oni.autonomous_destination = Vector2.INF
			return
		if oni_route_index == Visits.W8_FAR_INDEX:
			oni.autonomous_destination = Vector2.INF
			if _w8_open and _friend_threshold(oni, W8.FAR, Visits.ROUTE[Visits.W8_ROOM_ENTRY_INDEX]):
				oni_route_index = Visits.W8_ROOM_ENTRY_INDEX
			return
		oni_route_index += 1
	else:
		if oni_route_index == Visits.W8_ROOM_ENTRY_INDEX:
			oni.autonomous_destination = Vector2.INF
			var shore := W8.FAR if _w8_open else W8.NEAR
			if _friend_threshold(oni, Visits.ROUTE[Visits.W8_ROOM_ENTRY_INDEX], shore):
				oni_route_index = Visits.W8_FAR_INDEX if _w8_open else Visits.W8_NEAR_INDEX
			return
		if oni_route_index == Visits.W8_FIRST_INDEX:
			oni_route_index = Visits.W8_JUNCTION
		else:
			oni_route_index -= 1
	oni.autonomous_destination = Visits.ROUTE[oni_route_index]


func _oni_w8_near() -> bool:
	if not observation_fixture or _friend_at_cafe(Visits.ONI_ID) or _entity_location(actor.position) != W8.REFUGE:
		return false
	var oni := entities.get_entity(Visits.ONI_ID) as EntityBody
	return _friend_available(oni) and _entity_location(oni.position) == W8.REFUGE and _within_reach(oni.position, oni.motion.elevation)


func _oni_edge_near() -> bool:
	if not observation_fixture or _friend_at_cafe(Visits.ONI_ID):
		return false
	var oni := entities.get_entity(Visits.ONI_ID) as EntityBody
	return _friend_available(oni) and _entity_location(oni.position) == Edge.ID and oni.position.distance_to(Visits.EDGE_SPOT) < 12.0 and _within_reach(oni.position, oni.motion.elevation)


func _oni_site() -> String:
	if not observation_fixture or not actor.motion.grounded or actor.is_attached():
		return ""
	var oni := entities.get_entity(Visits.ONI_ID) as EntityBody
	if not _friend_available(oni) or _friend_at_cafe(Visits.ONI_ID) or actor.has_passenger() or not _within_reach(oni.position, oni.motion.elevation):
		return ""
	if oni.position.distance_to(Visits.LAKE) <= 10.0 and _entity_location(actor.position) == Valley.LOCATION_ID:
		return "W1"
	if oni.position.distance_to(Visits.CAPE) <= 10.0 and Coast.CAPE.has_point(actor.position):
		return "K6"
	return ""


func _oni_observation_line(site: String) -> String:
	if site == "W1":
		if world_clock.phase() == WorldClock.Phase.EVENING:
			return "Они: Теперь башня и на берегу, и в воде. Красиво, правда?"
		return "Они: На берегу пусто, а в воде есть башня. Я всё пыталась поймать её краем глаза."
	if site == "K6":
		return "Они: Иногда мне кажется, море помнит, каким был берег. Сейчас " + ("отлив." if _coast_tide.surface < 1.0 else "вода поднялась.")
	return ""


func _observe_with_oni() -> bool:
	var site := _oni_site()
	if site.is_empty():
		return false
	var fresh := social.observe_with_oni(site)
	var line := _oni_observation_line(site)
	if fresh and social.oni_sites.size() == 2 and not social.prism_owned:
		social.prism_owned = true
		line += " Возьми эту Призму. Мне интересно, что ты обнаружишь."
	$Interface/SaveNotice.text = line
	return true


func _setup_flute() -> void:
	_note_audio = AudioStreamPlayer.new()
	add_child(_note_audio)
	for letter in Music.GLYPHS:
		_tones[letter] = Music.tone(letter)
		_portal_voice[letter] = Music.tone(letter, true)
	_songbird_audio = AudioStreamPlayer2D.new()
	_songbird_audio.position = SecretFinds.SONGBIRD - Vector2(0, 20)
	_songbird_audio.volume_db = -14.0
	_songbird_audio.max_distance = 145.0
	var sample := (_tones["U"] as AudioStreamWAV).duplicate() as AudioStreamWAV
	var phrase := PackedByteArray()
	var gap := PackedByteArray()
	gap.resize(int(sample.mix_rate * 0.06) * 2)
	_songbird_note_length = float(sample.data.size() + gap.size()) / (2.0 * sample.mix_rate)
	for letter in Music.PHRASES["M11"]:
		phrase.append_array(_tones[letter].data)
		phrase.append_array(gap)
	sample.data = phrase
	_songbird_audio.stream = sample
	_songbird_audio.finished.connect(_on_songbird_finished)
	add_child(_songbird_audio)


func _tick_songbird(delta: float) -> void:
	if not is_instance_valid(_songbird_audio) or delta <= 0.0:
		return
	var turtle := get_natural_fauna(QuietRegions.SONGBIRD_NEIGHBOR)
	var perch: Vector2 = SecretFinds.SONGBIRD
	if turtle != null:
		var home_bank := turtle.location_id == ForestBank.LOCATION_ID and turtle.position.distance_squared_to(perch) <= 100.0 ** 2
		var path := Vector2(10.0, -22.0) if int(world_clock.minute_of_day()) % 6 >= 3 else Vector2.ZERO
		turtle.ambient_destination = turtle.birth_point + path if home_bank else Vector2.INF
	if _songbird_pending_sleep:
		_songbird_pending_sleep = false
		_sing_lullaby(perch, SecretFinds.SONGBIRD_HEIGHT, 72.0, 6.0)
	var listening := _hears_lullaby(perch, SecretFinds.SONGBIRD_HEIGHT, actor, 118.0)
	_songbird_audio.volume_db = -14.0 if listening else -80.0
	var note := -1
	if listening and _songbird_audio.playing:
		note = mini(Music.PHRASES["M11"].length() - 1, int(_songbird_audio.get_playback_position() / _songbird_note_length))
	if note != _songbird_note:
		_songbird_note = note
		queue_redraw()
	if not listening or music_focus or _songbird_audio.playing:
		return
	_songbird_rest = maxf(0.0, _songbird_rest - delta)
	if _songbird_rest <= 0.0:
		_songbird_audio.play()
		_songbird_rest = 16.0


func _on_songbird_finished() -> void:
	# Audio completion can arrive between simulation steps. The world applies
	# sleep only when it is processing, following ordinary pause rules.
	_songbird_pending_sleep = true


func _stop_songbird() -> void:
	if is_instance_valid(_songbird_audio):
		_songbird_audio.stop()
	_songbird_note = -1
	_songbird_pending_sleep = false


func _can_take_flute() -> bool:
	return observation_fixture and not flute_owned and actor.motion.grounded \
		and _entity_location(actor.position) == ForestBank.LOCATION_ID \
		and SecretFinds.can_reach(actor.position, actor.motion.elevation, SecretFinds.FLUTE_POINT, SecretFinds.FLUTE_HEIGHT)


func _take_flute() -> bool:
	if not _can_take_flute():
		return false
	flute_owned = true
	queue_redraw()
	return true


func toggle_prism() -> bool:
	if forest_dream_active():
		return false
	if not social.prism_owned or is_instance_valid(_debug_editor):
		return false
	prism_active = not prism_active
	queue_redraw()
	return true


func _set_music_focus(active: bool) -> bool:
	if active and (not flute_owned or not (actor as EntityBody).accepts_player_input() or actor.is_attached() \
			or not actor.motion.grounded or is_instance_valid(_debug_editor)):
		return false
	music_focus = active
	music.clear()
	apply_player_input(Vector2.ZERO)
	return true


func _play_note(letter: String) -> bool:
	if not music_focus or not music.note(letter):
		return false
	if _note_audio != null:
		_note_audio.stream = _tones[letter]
		_note_audio.play()
	return true


func perform_music(phrase: String) -> bool:
	if phantom_active() or forest_dream_active() or not flute_owned or not (actor as EntityBody).accepts_player_input() \
			or actor.is_attached() or actor.has_passenger() or not actor.motion.grounded:
		return false
	var melody := Music.resolve(phrase)
	match melody:
		"M01":
			return music_pavilion != null and music_pavilion.play()
		"M05", "M10":
			return forest_depths != null and forest_depths.perform(melody, actor.position)
		"M02":
			_attraction.start()
			if world_clock.phase() == WorldClock.Phase.NIGHT and ghost_ride_requested.is_valid() and not _city_station_destination().is_empty():
				ghost_offer = _entity_location(actor.position)
				queue_redraw()
			return true
		"M03":
			if _music_original_scale > 0.0:
				return true
			var prior: float = actor.get_parameter("size")
			if not actor.set_parameter("size", minf(prior, 0.5)):
				return false
			_music_original_scale = prior
			return true
		"M04":
			if _music_original_scale <= 0.0 or not actor.set_parameter("size", _music_original_scale):
				return false
			_music_original_scale = 0.0
			return true
		"M07":
			return _mountain_music_response()
		"M08":
			return musical_buffer_requested.is_valid() and musical_buffer_requested.call()
		"M09":
			return _am_music_response()
		"M11":
			return _sing_lullaby(actor.position, actor.motion.elevation, 170.0, 30.0)
		"M06":
			for point in [CoastExtra.HIGH_VIEW, Vector2(2410, 818), Vector2(2430, 818)]:
				if _ordinary_arrival_is_safe(Coast.LOCATION_ID, point, 18.0):
					_move_home_travelers(point, Coast.LOCATION_ID, 18.0)
					return true
	return false


func _sing_lullaby(point: Vector2, height: float, reach: float, seconds: float) -> bool:
	var heard := false
	for id in entities.list_ids():
		var animal := entities.get_entity(id) as EntityBody
		if not (animal is Fauna or animal.record.category in HeroProfile.ANIMALS):
			continue
		if _hears_lullaby(point, height, animal, reach) and animal.try_fall_asleep(seconds):
			heard = true
	return heard


func _hears_lullaby(point: Vector2, height: float, listener: EntityBody, reach: float) -> bool:
	var origin := Vector3(point.x, point.y, height + 12.0)
	var ears := Vector3(listener.position.x, listener.position.y, listener.motion.elevation + 12.0)
	return origin.distance_squared_to(ears) <= reach * reach and _phase_scene(listener.position) == _phase_scene(point) \
		and EntityBody.segment_clears_walls(origin, ears, _walls)


func _tick_profile_attraction() -> void:
	# Attraction is sensed locally and cannot replace authored destinations,
	# forced behavior, rider input, vital swimming, or explicit AI disable.
	# Body size is used only for safe personal distance, never eligibility.
	var enabled: bool = observation_fixture and visible and hero_profile.attracts_animals() and is_instance_valid(actor) and actor.get_parameter("alive") == true
	var location := _entity_location(actor.position) if enabled else ""
	for id in entities.list_ids():
		var body := entities.get_entity(id) as EntityBody
		body.profile_interest = Vector2.INF
		body.profile_interest_gap = 0.0
		if not enabled or body == actor or id == _created_pet_id or body.record.category not in HeroProfile.ANIMALS:
			continue
		if not body.get_parameter("alive") or not body.get_parameter("ai_enabled") or not body.visible or body.is_attached() or body.has_passenger() or body.get_parameter("control_source") != "NONE" or body.autonomous_destination.is_finite():
			continue
		if body.get_parameter("behavior_mode") not in ["AUTO", "WANDER", "IDLE"] or body.location_id != location:
			continue
		var gap := body.foot_radius() + actor.foot_radius() + 12.0
		var range_px := maxf(80.0, float(body.get_parameter("sense_range")) * 80.0)
		if body.position.distance_to(actor.position) > range_px + gap or absf(body.motion.elevation - actor.motion.elevation) > 48.0:
			continue
		body.profile_interest = actor.position
		body.profile_interest_gap = gap


func _tick_music(delta: float) -> void:
	_attraction.tick(delta)
	for identity in entities.list_ids():
		var animal := entities.get_entity(identity) as EntityBody
		animal.music_interest = Vector2.INF
		if _attraction.remaining <= 0.0 or animal.record.category not in ["fox", "trollik", "crab", "turtle", "mirror_snail", Axolotl.SPECIES] \
				or animal.location_id != _entity_location(actor.position) or animal.position.distance_to(actor.position) > 160.0 \
				or not animal.get_parameter("alive") or not animal.visible:
			continue
		animal.music_interest = actor.position


func _tick_axolotls(delta: float) -> void:
	_axolotl_sample += delta
	if _axolotl_sample < 0.15:
		return
	var elapsed := _axolotl_sample
	_axolotl_sample = 0.0
	var local: Array[Axolotl] = []
	for identity: String in entities.query_ids({"category": Axolotl.SPECIES}):
		var animal := entities.get_entity(identity) as Axolotl
		if animal != null:
			local.append(animal)
	var guard := entities.get_entity(WaterfallGuardian.ID) as Axolotl
	if guard != null and not guard.stowed:
		local.append(guard)
	elif guard != null:
		guard.attention = null
		_axolotl_pair = ""
		_axolotl_rivalry = false
		_axolotl_contact = 0.0
	for body in local:
		var nearest: Axolotl
		var distance := Axolotl.MATE_REACH ** 2
		for other in local:
			if other == body or not body.can_court(other) or not other.can_court(body):
				continue
			var gap := body.position.distance_squared_to(other.position)
			if gap < distance:
				nearest = other
				distance = gap
		body.attention = nearest if body == guard or not body.loves_luna() else null
	for body in local:
		if body == guard:
			continue
		var other := body.attention as Axolotl
		var mutual := is_instance_valid(other) and other.attention == body and body.position.distance_to(other.position) <= 68.0
		body.cue("AFFECTION" if mutual else ("INTEREST" if other != null else ""))
		if body.location_id == Valley.LOCATION_ID and Valley.W1_EAST.grow(20.0).has_point(body.position):
			var at_bank: Vector2 = body.birth_point
			var swims := int(world_clock.minute_of_day()) % 8 >= 4
			body.ambient_destination = at_bank + Vector2(-24, -12) if swims else at_bank
		else:
			body.ambient_destination = Vector2.INF
	if guard == null or guard.stowed:
		return
	var other := guard.attention as Axolotl
	var key := other.entity_id if is_instance_valid(other) else ""
	var rivalry := not key.is_empty() and other.loves_luna()
	if key != _axolotl_pair or rivalry != _axolotl_rivalry:
		_axolotl_pair = key
		_axolotl_rivalry = rivalry
		_axolotl_contact = 0.0
	_axolotl_contact += elapsed if not key.is_empty() else 0.0
	if key.is_empty():
		guard.cue("")
	elif _axolotl_contact < Axolotl.CONTACT_SECONDS:
		guard.cue("INTEREST")
	elif rivalry:
		guard.cue("JEALOUS")
	else:
		guard.cue("AFFECTION" if other.attention == guard and guard.position.distance_to(other.position) <= 85.0 else "INTEREST")


func _tick_shell_collection() -> void:
	if not observation_fixture or shell_collection_ready or not ShellCollection.COVE.has_point(actor.position):
		return
	# Materialize the optional local population once, atomically. Until the
	# cove is visited, distant shell bodies do not add simulation cost.
	var added: Array[String] = []
	var octopus := spawn_entity({"id": ShellCollection.OCTOPUS, "category": "octopus", "label": "Осьминог", "material": "FABRIC"}, ShellCollection.OCTOPUS_POINT, 0.0)
	if octopus == null:
		return
	added.append(ShellCollection.OCTOPUS)
	octopus.set_parameter("behavior_mode", "IDLE")
	for index in range(1, ShellCollection.REQUIRED + 1):
		var identity := ShellCollection.natural_id(index)
		var shell := spawn_entity({"id": identity, "category": "prop", "label": ShellCollection.LABEL, "material": "STONE"}, ShellCollection.shell_point(index), 0.0)
		if shell == null:
			for created in added:
				var body := entities.get_entity(created) as EntityBody
				entities.unregister_entity(created)
				body.free()
			return
		added.append(identity)
		shell.set_parameter("size", 0.5)
		shell.set_parameter("mass", 0.25)
		shell.set_parameter("pickable", true)
	shell_collection_ready = true


func _octopus_action() -> bool:
	if not observation_fixture or not shell_collection_ready or not actor.motion.grounded or actor.is_attached():
		return false
	var octopus := entities.get_entity(ShellCollection.OCTOPUS) as EntityBody
	return octopus != null and octopus.get_parameter("alive") and _entity_location(actor.position) == octopus.location_id and _within_reach(octopus.position, octopus.motion.elevation)


func _talk_octopus() -> bool:
	if not _octopus_action():
		return false
	if shell_collection_delivered:
		$Interface/SaveNotice.text = "Осьминог: Тридцать одинаковых! Как ты это сделала?"
	elif ShellCollection.identical_count(entities) >= ShellCollection.REQUIRED:
		shell_collection_delivered = true
		$Interface/SaveNotice.text = "Осьминог: Все тридцать? И совершенно одинаковые?!"
	else:
		$Interface/SaveNotice.text = "Осьминог: Принеси тридцать одинаковых ракушек и положи их сюда."
	return true


func _spawn_coastal_life() -> void:
	var mia := spawn_entity({"id": Life.MIA_ID, "category": "mia", "label": "Мия", "material": "FABRIC"}, Life.MIA_START, 0.0)
	if mia != null:
		mia.set_parameter("behavior_mode", "IDLE")
		mia.set_parameter("speed", 1.0)
		mia.set_parameter("color", Color("8ed7bd"))
	for identity in Life.FAUNA:
		var category: String = Life.FAUNA_CATEGORY[identity]
		var animal := spawn_entity({"id": identity, "category": category,
			"label": "Краб" if category == "crab" else "Черепаха", "material": "FABRIC"}, Life.FAUNA[identity], 0.0)
		if animal != null:
			animal.set_parameter("size", 0.55 if category == "crab" else 0.7)
			animal.set_parameter("speed", 0.45 if category == "crab" else 0.24)
	# These are dry at low tide, wet at high tide. Spawn on real existing floor,
	# before reapplying water to the shallow basin.
	var water_level := _pool_water.surface
	_pool_water.surface = 0.0
	var shell := spawn_entity({"id": Life.SHELL_ID, "category": "prop", "label": "Пустая ракушка", "material": "STONE"}, Life.SHELL_START, 0.0)
	var stone := spawn_entity({"id": Life.STONE_ID, "category": "prop", "label": "Морской камень", "material": "STONE"}, Life.STONE_START, 0.0)
	_pool_water.surface = water_level
	if shell != null:
		shell.set_parameter("mass", 0.25)
		shell.set_parameter("size", 0.55)
		shell.set_parameter("pickable", true)
		shell.configure_water(1.2, false)
	if stone != null:
		stone.set_parameter("mass", 5.0)
		stone.set_parameter("size", 0.6)
	var washed_shell := spawn_entity({"id": CoastUnderside.SHELL_ID, "category": "prop", "label": "Пустая ракушка",
		"material": "STONE"}, CoastUnderside.SHELL_START, 0.0)
	if washed_shell != null:
		washed_shell.set_parameter("mass", 0.25)
		washed_shell.set_parameter("size", 0.55)
		washed_shell.set_parameter("pickable", true)
		washed_shell.configure_water(0.1, false)
	for entry in make_snapshot()["entities"]:
		if entry["id"] in [Life.MIA_ID, Life.SHELL_ID, Life.STONE_ID, CoastUnderside.SHELL_ID] or Life.FAUNA.has(entry["id"]):
			_initial_life_states.append(entry)


# RE23: the same coastal crab notices the displaced, ordinary shell.
# The shared tide and contacts move the shell, never this adapter.
func _tick_coastal_shell_interest() -> void:
	if not observation_fixture or _pool_water == null:
		return
	var crab := entities.get_entity(Life.CRAB_ID) as EntityBody
	if crab == null:
		return
	crab.autonomous_destination = Vector2.INF
	var shell := entities.get_entity(Life.SHELL_ID) as EntityBody
	if not _friend_available(crab) or not crab._can_act() or crab.get_parameter("behavior_mode") != "WANDER" \
			or crab.get_parameter("control_source") != "NONE" or crab.root_remaining > 0.0 or crab.sink_remaining > 0.0 \
			or crab.music_interest.is_finite() or crab.location_id != Coast.LOCATION_ID:
		return
	if shell == null or shell.stowed or shell.vortex_captured or not shell.visible or shell.is_attached() or shell.has_passenger() \
			or shell.location_id != Coast.LOCATION_ID or _pool_water.surface < 2.0 \
			or not Life.SHELL_INTEREST.has_point(shell.position) or shell.position.distance_to(Life.SHELL_START) < 16.0:
		return
	# A safe dry observation point follows the real position of the object.
	# Displaced crabs outside the local beach are never recalled here.
	if not Coast.BEACH.has_point(crab.position) or crab.position.distance_to(shell.position) > 260.0:
		return
	var point := Vector2(clampf(shell.position.x, 2658.0, 2748.0), Life.CRAB_BANK_Y)
	if absf(crab.motion.elevation) < 0.1 and crab._is_dry(crab.position, 0.0) and _friend_safe(crab, point, 0.0):
		crab.autonomous_destination = point


# RE19: after the water recedes, a different existing resident inspects
# the stranded shell from the dry south bank. Nothing moves the item here.
func _tick_coastal_turtle_interest() -> void:
	if not observation_fixture or _pool_water == null:
		return
	var turtle := entities.get_entity(Life.TURTLE_ID) as EntityBody
	if turtle == null:
		return
	turtle.autonomous_destination = Vector2.INF
	var shell := entities.get_entity(Life.SHELL_ID) as EntityBody
	if not _ambient_walker(turtle) or shell == null or not shell.visible or shell.stowed or shell.vortex_captured \
			or shell.is_attached() or shell.has_passenger() or _pool_water.surface > 0.1 \
			or shell.location_id != Coast.LOCATION_ID or not shell.motion.grounded \
			or not Life.SHELL_INTEREST.has_point(shell.position) or shell.position.distance_to(Life.SHELL_START) < 16.0:
		return
	if not Coast.BEACH.has_point(turtle.position) or turtle.position.distance_to(shell.position) > 185.0:
		return
	var point := Vector2(clampf(shell.position.x, 2658.0, 2748.0), Life.CRAB_BANK_Y + 18.0)
	if _friend_safe(turtle, point, 0.0):
		turtle.autonomous_destination = point


# Preserve explicit AI edits, ability influences and local ground.
func _ambient_walker(body: EntityBody, require_visible: bool = true) -> bool:
	return body != null and (body.visible or not require_visible) and body._can_act() \
		and body.get_parameter("ai_enabled") and body.motion.grounded and not body.is_attached() \
		and not body.has_passenger() and body.get_parameter("behavior_mode") == "WANDER" \
		and body.get_parameter("control_source") == "NONE" and body.get_parameter("luna_relation") == "NEUTRAL" \
		and body.root_remaining <= 0.0 and body.sink_remaining <= 0.0 and not body.music_interest.is_finite() \
		and not hero_profile.attracts_animals() and is_zero_approx(body.motion.elevation) and body._is_dry(body.position, 0.0)


# RE35: two actual foxes may fall into line behind a nearby ordinary turtle
# on the dry M1 bank. Their goals are recomputed from actual positions.
func _ambient_follow_point(follower: EntityBody, leader: EntityBody, bounds: Rect2) -> Vector2:
	if not _ambient_walker(follower) or not _ambient_walker(leader) \
			or follower.location_id != leader.location_id or not bounds.has_point(follower.position) or not bounds.has_point(leader.position):
		return Vector2.INF
	var distance := follower.position.distance_to(leader.position)
	if distance > 100.0:
		return Vector2.INF
	var gap := follower.foot_radius() + leader.foot_radius() + 10.0
	if distance <= gap:
		return follower.position
	var point := leader.position + leader.position.direction_to(follower.position) * gap
	if not bounds.has_point(point) or not _friend_safe(follower, point, 0.0):
		return Vector2.INF
	return point


func _tick_fox_procession() -> void:
	if not observation_fixture:
		return
	var first := entities.get_entity("M_QUIET_FOX_N") as EntityBody
	var second := entities.get_entity("M_QUIET_FOX_S") as EntityBody
	var turtle := entities.get_entity("M_QUIET_TURTLE_N") as EntityBody
	# Clear only this encounter's goals; other routes and scripted destinations
	# remain authoritative, including when a fox has been moved out of M1.
	if first != null:
		first.ambient_destination = Vector2.INF
	if second != null:
		second.ambient_destination = Vector2.INF
	if first == null or second == null or turtle == null:
		return
	if first.autonomous_destination.is_finite() or second.autonomous_destination.is_finite() \
			or not _ambient_walker(first) or not _ambient_walker(second):
		return
	# Restrict to one connected dry patch; no automatic reunion across regions.
	var bank := Meadows.M1_BANK
	var goal := _ambient_follow_point(first, turtle, bank)
	if not goal.is_finite():
		return
	var second_goal := _ambient_follow_point(second, first, bank)
	if not second_goal.is_finite():
		return
	first.ambient_destination = goal
	second.ambient_destination = second_goal


func _take_hourglass() -> bool:
	if hourglass_owned or not observation_fixture or _entity_location(actor.position) != Coast.HOUSE_ID \
			or not actor.motion.grounded or actor.position.distance_to(Life.HOURGLASS_POINT) > 20.0:
		return false
	hourglass_owned = true
	queue_redraw()
	return true


func cycle_hourglass() -> bool:
	if not hourglass_owned or is_instance_valid(_debug_editor):
		return false
	var modes := [WorldClock.SLOW, WorldClock.NORMAL, WorldClock.FAST]
	return world_clock.set_mode(modes[(modes.find(world_clock.mode) + 1) % modes.size()])


func _can_borrow_flask() -> bool:
	var mia := entities.get_entity(Life.MIA_ID) as EntityBody
	return flask_state == 0 and mia_experienced and _at_alchemy_station() and _friend_available(mia) and _within_reach(mia.position, mia.motion.elevation)


func _borrow_flask() -> bool:
	if not _can_borrow_flask():
		return false
	flask_state = 1
	mia_route_step = 0
	mia_cave_experience = MiaCaveExperience.ARRIVAL
	_alchemy_panel.configure_access(false, true, false)
	$Interface/SaveNotice.text = "Мия: Пойдём к верхнему уступу. Оттуда видно водопады!"
	queue_redraw()
	return true


func _mia_at_upper() -> bool:
	var mia := entities.get_entity(Life.MIA_ID) as EntityBody
	return flask_state == 1 and mia_route_step >= Life.MIA_ROUTE.size() and _friend_available(mia) \
		and MiaLab.UPPER.has_point(mia.position) and MiaLab.UPPER.has_point(actor.position) \
		and actor.motion.grounded and actor.motion.elevation >= 18.0 \
		and _within_reach(mia.position, mia.motion.elevation)


func _tick_mia() -> void:
	if not observation_fixture or _friend_at_cafe(Life.MIA_ID):
		return
	var mia := entities.get_entity(Life.MIA_ID) as EntityBody
	if not _schedule_available(mia):
		if mia != null:
			mia.autonomous_destination = Vector2.INF
		return
	if flask_state != 1:
		var daily_path := [Life.MIA_START] + Life.MIA_ROUTE
		mia.autonomous_destination = FriendRoutes.next_point(mia.position, daily_path, world_clock.phase() in [WorldClock.Phase.EVENING, WorldClock.Phase.NIGHT])
		return
	if mia_route_step >= Life.MIA_ROUTE.size():
		return
	var target: Vector2 = Life.MIA_ROUTE[mia_route_step]
	if mia.position.distance_to(target) < 5.0 and mia.motion.grounded:
		mia_route_step += 1
		if mia_route_step >= Life.MIA_ROUTE.size():
			mia.autonomous_destination = Vector2.INF
			return
		target = Life.MIA_ROUTE[mia_route_step]
	mia.autonomous_destination = target


func _remember_mia_cave_experience() -> void:
	if flask_state != 1 or actor.is_attached() or not MiaLab.contains(actor.position) \
			or not crystal_observer.luna_eyes_open or not actor.accepts_player_input() or phantom_active():
		return
	# Remember only what Luna actually experiences in this cave. An effect
	# can wear off before she reaches Mia. The conversation can still refer to it.
	if _mia_niche_illuminated and MiaLab.NICHE.has_point(actor.position) \
			and absf(actor.motion.elevation - 18.0) <= 16.0:
		var eyes := Vector3(actor.position.x, actor.position.y, actor.motion.elevation + 12.0)
		var crystal := Vector3(MiaLab.NICHE_CRYSTAL.x, MiaLab.NICHE_CRYSTAL.y, 26.0)
		if EntityBody.segment_clears_walls(eyes, crystal, _walls):
			mia_cave_experience = MiaCaveExperience.CRYSTALS
	if mia_cave_experience < MiaCaveExperience.ICE and actor.motion.grounded \
			and _ice_at(actor.position, actor.motion.elevation) == _lab_ice:
		mia_cave_experience = MiaCaveExperience.ICE
	if mia_cave_experience == MiaCaveExperience.ARRIVAL and actor.can_swim():
		var water := actor._current_water()
		if water != null and water.conductive_body == MiaLab.WATER_BODY:
			mia_cave_experience = MiaCaveExperience.WATER


func _gift_flask() -> bool:
	if not _mia_at_upper():
		return false
	flask_state = 2
	var line := "Вот ты и добралась! Отсюда хорошо видно водопады."
	match mia_cave_experience:
		MiaCaveExperience.CRYSTALS:
			line = "Заметила, как кристаллы переливаются от света? Из-за них я сюда и хожу."
		MiaCaveExperience.ICE:
			line = "Я видела лёд на заводи. Хорошая получилась опора, правда?"
		MiaCaveExperience.WATER:
			line = "Ты попробовала пройти через воду? У самого дна камни совсем другого цвета."
	$Interface/SaveNotice.text = "Мия: " + line + " Оставь склянку себе!"
	return true


func _fill_flask(effect_id: String) -> void:
	if flask_state > 0 and effect_id in AlchemyPanel.IMPLEMENTED:
		flask_effect = effect_id
		flask_override = null
		_active_city_tool = ""
		_alchemy_panel.hide()
		$Interface/SaveNotice.text = "Состав в склянке: " + AlchemyPanel.Recipes.NAMES[effect_id]


func _update_lab_ice(active: bool) -> void:
	for surface in Life.ICE:
		if active and not _surfaces.has(surface):
			_surfaces.append(surface)
		elif not active:
			_surfaces.erase(surface)
	queue_redraw()


func _near_lab_water(point: Vector2) -> bool:
	return observation_fixture and point.distance_to(MiaLab.SHALLOW.get_center()) <= 115.0


func _setup_alchemy() -> void:
	wand_spatial = WandSpatial.new()
	wand_spatial.home = self
	add_child(wand_spatial)
	electro = ElectricDischarge.new()
	electro.home = self
	add_child(electro)
	mist = AlchemyMist.new()
	mist.z_index = 8
	add_child(mist)
	garden = AlchemyGarden.new()
	garden.z_index = 2
	add_child(garden)
	alchemy_supports = AlchemySupports.new()
	alchemy_supports.home = self
	alchemy_supports.z_index = 2
	add_child(alchemy_supports)
	alchemy_vortex = AlchemyVortex.new()
	alchemy_vortex.home = self
	alchemy_vortex.z_index = 4
	add_child(alchemy_vortex)
	gust = AlchemyGust.new()
	gust.home = self
	gust.z_index = 8
	add_child(gust)
	spatial_shift = SpatialShift.new()
	spatial_shift.home = self
	spatial_shift.z_index = 8
	add_child(spatial_shift)
	var panel := AlchemyPanel.new()
	$Interface.add_child(panel)
	panel.try_effect.connect(_apply_lab_effect)
	panel.fill_effect.connect(_fill_flask)
	panel.borrow_requested.connect(_borrow_flask)
	panel.edit_profile_requested.connect(_open_flask_program)
	_alchemy_panel = panel
	_consumable_editor = ConsumableEditor.new()
	$Interface.add_child(_consumable_editor)
	_alchemy_light = PointLight2D.new()
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(1.0, 0.92, 0.65, 1.0), Color(1.0, 0.92, 0.65, 0.0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 256
	texture.height = 256
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	_alchemy_light.texture = texture
	_alchemy_light.energy = 1.1
	_alchemy_light.enabled = false
	add_child(_alchemy_light)


func _at_alchemy_station() -> bool:
	return observation_fixture and actor.motion.grounded and not actor.is_attached() \
		and MiaLab.LAB.has_point(actor.position) and _within_reach(MiaLab.STATION)


func _apply_lab_effect(effect_id: String) -> void:
	if not _at_alchemy_station():
		return
	if _apply_alchemy(effect_id):
		mia_experienced = true
		var mia := entities.get_entity(Life.MIA_ID) as EntityBody
		if mia != null and _within_reach(mia.position, mia.motion.elevation) and mia.get_parameter("alive"):
			social.complete("MIA")
			$Interface/SaveNotice.text = "Мия: Вот это да! Посмотри, что получилось."
		_alchemy_panel.configure_access(false, flask_state > 0, _can_borrow_flask())
		_alchemy_panel.hide()


func _flask_program() -> Array:
	if flask_override != null:
		return flask_override.duplicate(true)
	return ConsumableProfile.RECIPES.get(flask_effect, []).duplicate(true)


func _can_edit_flask_program() -> bool:
	return _consumable_editor != null and access.wand_mode == AccessState.DEVELOPER and projection.carried \
		and (actor as EntityBody).accepts_player_input() and not forest_dream_active() \
		and flask_state > 0 and not flask_effect.is_empty()


func _commit_flask_program(profile: Dictionary) -> bool:
	if not _can_edit_flask_program() or not ConsumableProfile.valid_profile(profile, false):
		return false
	flask_override = profile["effects"].duplicate(true)
	return true


func _open_flask_program() -> void:
	if not _can_edit_flask_program():
		return
	_alchemy_panel.hide()
	_consumable_target = ""
	_consumable_editor.open_profile("Склянка Мии", {"effects": _flask_program()}, false, _commit_flask_program)
	apply_player_input(Vector2.ZERO)


func _editable_food(target_id: String) -> EntityBody:
	if _consumable_editor == null or access.wand_mode != AccessState.DEVELOPER or forest_dream_active():
		return null
	var target := _wand_target(target_id)
	if target == null or target.record.category not in ["food", "drink"] or super.get_wand_editor_tabs(target_id).is_empty():
		return null
	return target


func _open_food_program(target_id: String) -> void:
	var item := _editable_food(target_id)
	if item == null:
		return
	if is_instance_valid(_debug_editor):
		_toggle_debug_editor()
	_consumable_target = target_id
	_consumable_editor.open_profile(item.record.display_name, {
		"edible": item.get_parameter("edible"), "portions": item.get_parameter("portions"),
		"effects": item.food_effects}, true, _commit_food_program.bind(target_id))
	apply_player_input(Vector2.ZERO)


func _commit_food_program(profile: Dictionary, target_id: String) -> bool:
	var item := _editable_food(target_id)
	if item == null or not ConsumableProfile.valid_profile(profile, true):
		return false
	item.set_parameter("edible", profile["edible"])
	item.set_parameter("portions", profile["portions"])
	item.food_effects = profile["effects"].duplicate(true)
	return true


func _can_use_flask() -> bool:
	return not phantom_active() and flask_state > 0 and not flask_effect.is_empty() and not forest_dream_active() \
		and (actor as EntityBody).accepts_player_input() and not is_instance_valid(_debug_editor) \
		and not (_alchemy_panel != null and _alchemy_panel.visible) \
		and not (_consumable_editor != null and _consumable_editor.visible)


func drink_flask() -> bool:
	return _can_use_flask() and _apply_consumable(_flask_program(), actor)


func _begin_flask_use() -> bool:
	if not _can_use_flask():
		return false
	_flask_hold = 0.0
	return true


func _release_flask_use(aim: Vector2) -> bool:
	if _flask_hold < 0.0:
		return false
	var held := _flask_hold
	_flask_hold = -1.0
	queue_redraw()
	return _throw_flask(aim) if held >= FLASK_AIM_SECONDS else drink_flask()


func _throw_flask(aim: Vector2) -> bool:
	if not _can_use_flask() or is_instance_valid(_flask_portion) or not aim.is_finite():
		return false
	var direction: Vector2 = (aim - actor.position).normalized()
	var effects := _flask_program()
	if direction.is_zero_approx() or effects.is_empty():
		return false
	var portion := _new_flask_portion()
	portion.effects = effects
	portion.launch(actor.position, actor.motion.elevation + actor.body_height() * 0.52,
		direction, actor.motion.snapshot()["anchor"])
	return true


# Elemental magic is available before the rift, not a flask or an access upgrade.
func select_wand_spell(index: int) -> bool:
	if phantom_active() or not observation_fixture or not projection.carried or _cursor_modal_open() \
			or is_instance_valid(_debug_editor) or not wand_magic.select(index):
		return false
	_active_city_tool = "wand"
	_flask_hold = -1.0
	return true


func phantom_active() -> bool:
	return is_instance_valid(wand_spatial) and wand_spatial.phantom_active()


func cast_wand_spell(aim: Vector2) -> bool:
	if phantom_active() or not observation_fixture or _active_city_tool != "wand" or not projection.carried \
			or active_luna_body() != actor or not actor.accepts_player_input() \
			or is_instance_valid(_debug_editor) or _cursor_modal_open() or _world_map.visible \
			or forest_dream_active() or is_inside_backpack() or _portal_journey.stage != PortalJourney.Stage.IDLE \
			or not aim.is_finite():
		return false
	var index: int = wand_magic.selected
	if index < 0:
		return false
	var spell: Dictionary = WandMagic.SPELLS[index]
	var power := wand_magic.power(index)
	var direction: Vector2 = (aim - actor.position).normalized()
	if ((index < 4 or index == WandMagic.HACK) and direction.is_zero_approx()) or wand_magic.cooldowns[index] > 0.0 \
			or (actor.energy_remaining <= 0.0 and player_mana < float(spell["mana"])):
		return false
	if index == 1 and frost_cast_allowed.is_valid() and not frost_cast_allowed.call():
		return false
	if (index < 3 or index == WandMagic.HACK) and is_instance_valid(_wand_shot):
		return false
	if index == WandMagic.SUPERNOVA:
		if gust == null or not supernova_work_requested.is_valid() or not supernova_work_requested.call():
			return false
		gust.release_radial(Vector3(actor.position.x, actor.position.y, actor.motion.elevation + 10.0), actor, power)
	elif index >= 4 and index != WandMagic.HACK:
		if wand_spatial == null or not wand_spatial.cast(index, aim, power):
			return false
	elif index == 3:
		if gust == null:
			return false
		gust.release_at(Vector3(actor.position.x, actor.position.y, actor.motion.elevation + 10.0),
			direction, actor, power)
	else:
		var portion := _new_wand_shot(index)
		portion.effects = [{"id": spell["effect"], "value": power}]
		portion.launch(actor.position, actor.motion.elevation + actor.body_height() * 0.52,
			direction, actor.motion.snapshot()["anchor"])
	if actor.energy_remaining <= 0.0:
		player_mana -= float(spell["mana"])
	wand_magic.cooldowns[index] = float(spell["cooldown"])
	if index == 1:
		frost_cast.emit(float(power))
	return true


func _new_wand_shot(index: int) -> FlaskPortion:
	var portion := FlaskPortion.new()
	portion.reflects = index == WandMagic.HACK
	portion.wall_reflection_only = portion.reflects
	portion.projectile_tint = WandMagic.SPELLS[index]["color"]
	portion.surfaces = _surfaces
	portion.walls = _walls
	portion.world_motion_scale = _world_motion_scale()
	portion.hit_body = _find_flask_contact
	portion.hit_water = _flask_water_contact
	portion.landed = _apply_hack_hit if index == WandMagic.HACK else _apply_consumable
	add_child(portion)
	_wand_shot = portion
	return portion


func _apply_hack_hit(_effects: Array, receiver: EntityBody, _impact: Vector2, _water: WaterVolume, _height: float, _heading: Vector2) -> bool:
	if is_instance_valid(receiver):
		_open_hack_impact.call_deferred(receiver.entity_id, receiver.get_instance_id())
	return true


func _open_hack_impact(identity: String, instance: int) -> void:
	if not visible or is_instance_valid(_debug_editor) or phantom_active() or _cursor_modal_open() or _world_map.visible \
			or not projection.carried or active_luna_body() != actor or forest_dream_active() or is_inside_backpack() \
			or _portal_journey.stage != PortalJourney.Stage.IDLE or (system_pause != null and not system_pause.mode.is_empty()):
		return
	var target := _wand_target(identity)
	if not is_instance_valid(target) or target.get_instance_id() != instance or not target.visible \
			or _phase_scene(target.position) != _phase_scene(actor.position):
		return
	if target == actor:
		if _luna_self_rights():
			_toggle_debug_editor(SELF_TARGET_ID)
		return
	# Only the actually struck entity gets the temporary extended reach. System
	# targets (including the Administrator) retain their ordinary permissions.
	if target.entity_id == Administrator.ID:
		return
	_hack_editor_body = target
	_toggle_debug_editor(identity)
	if not is_instance_valid(_debug_editor):
		_hack_editor_body = null


func _wand_edit_reach(target: EntityBody) -> float:
	if is_instance_valid(target) and is_instance_valid(_hack_editor_body) and target == _hack_editor_body \
			and target.visible and _phase_scene(target.position) == _phase_scene(actor.position):
		return HACK_IMPACT_REACH
	return super._wand_edit_reach(target)


func _restore_wand_shot(data: Dictionary) -> void:
	if is_instance_valid(_wand_shot):
		_wand_shot.free()
	if not data.is_empty():
		var portion := _new_wand_shot(WandMagic.projectile_index(data["effects"]))
		if not portion.restore(data):
			portion.free()


func _new_flask_portion() -> FlaskPortion:
	var portion := FlaskPortion.new()
	portion.surfaces = _surfaces
	portion.walls = _walls
	portion.world_motion_scale = _world_motion_scale()
	portion.hit_body = _find_flask_contact
	portion.hit_water = _flask_water_contact
	portion.landed = _apply_consumable
	add_child(portion)
	_flask_portion = portion
	return portion


func _find_flask_contact(from: Vector3, finish: Vector3, can_hit_thrower: bool, effects: Array) -> EntityBody:
	var best: EntityBody
	var first := INF
	for identity in entities.list_ids():
		var body := entities.get_entity(identity) as EntityBody
		if effects.size() == 1 and effects[0].get("id") == WandMagic.HACK_EFFECT \
				and (body.stowed or (_am_is_hidden(body) and not _am_revealed(body)) or _phase_scene(body.position) != _phase_scene(actor.position)):
			continue
		if not body.visible or (not body.get_parameter("alive") and body.life_suspended_remaining <= 0.0 \
				and not _accepts_inactive_flask(body, effects)) \
				or (body == actor and not can_hit_thrower):
			continue
		var distance := FlaskPortion.body_contact_distance(body, from, finish)
		if distance < first:
			best = body
			first = distance
	return best


func _flask_water_contact(effects: Array, from: Vector3, finish: Vector3) -> bool:
	var first: WaterVolume
	var earliest := INF
	var point := Vector2.INF
	for volume: WaterVolume in _water_volumes:
		var fraction := volume.segment_entry(from, finish)
		if fraction >= earliest:
			continue
		var position_3d := from.lerp(finish, fraction)
		var candidate := Vector2(position_3d.x, position_3d.y)
		if from.z >= volume.surface and _surfaces.any(func(surface):
				return surface["height"] >= volume.surface and surface["bounds"].has_point(candidate)):
			continue
		first = volume
		earliest = fraction
		point = candidate
	var heading := Vector2(finish.x - from.x, finish.y - from.y).normalized()
	return first != null and _apply_consumable(effects, null, point, first, first.surface, heading)


func _restore_flask_portion(data: Dictionary) -> void:
	if is_instance_valid(_flask_portion):
		_flask_portion.free()
	_flask_hold = -1.0
	if not data.is_empty():
		var portion := _new_flask_portion()
		if not portion.restore(data):
			portion.free()


func _apply_alchemy(effect_id: String) -> bool:
	return ConsumableProfile.RECIPES.has(effect_id) and _apply_consumable(ConsumableProfile.RECIPES[effect_id], actor)


func _accepts_inactive_flask(body: EntityBody, effects: Array) -> bool:
	if effects.size() != 1:
		return false
	var id: String = effects[0]["id"]
	return id == WandMagic.HACK_EFFECT or (id == "ELECTRO" and ElectricDischarge.is_conductor(body)) \
		or (id in ["WIND", "GHOST"] and AlchemyGust.eligible(body)) \
		or (id == "CLEAR" and (body.ghost_phased or body.consumable_glow_remaining > 0.0)) \
		or (id in ["TEMPO", "GLOW"] and body.record.category in ["prop", "fridge"]) \
		or (id in ["ANIMATE_COMPANION", "ANIMATE_UMBRELLA"] and body.supports_animated_item()) \
		or Thermal.accepts_inactive(body, id)


func _ice_area(point: Vector2) -> ActiveDuration:
	if Meadows.ICE_BOUNDS.has_point(point) and Meadows.CREEK.has_point(point):
		return _ice_duration
	if observation_fixture and (MiaLab.SHALLOW.has_point(point) or MiaLab.DEEP.has_point(point)):
		return _lab_ice
	return null


func _ice_at(point: Vector2, height: float) -> ActiveDuration:
	if not point.is_finite() or not is_zero_approx(height):
		return null
	var area := _ice_area(point)
	return area if area != null and area.remaining > 0.0 else null


func _near_ice_area(point: Vector2) -> ActiveDuration:
	if _near_lab_water(point):
		return _lab_ice
	var shore := point.clamp(Meadows.ICE_BOUNDS.position, Meadows.ICE_BOUNDS.end)
	if point.distance_squared_to(shore) <= Meadows.FREEZE_REACH * Meadows.FREEZE_REACH:
		return _ice_duration
	return null


func _apply_consumable(effects: Array, receiver: EntityBody, impact: Vector2 = Vector2.INF,
		water: WaterVolume = null, impact_height: float = INF, heading: Vector2 = Vector2.ZERO) -> bool:
	if receiver != null and receiver.stowed:
		return false
	if receiver != null and not receiver.get_parameter("alive"):
		var neutralizing := receiver.life_suspended_remaining > 0.0 and effects == [{"id": "CLEAR"}]
		if not neutralizing and not _accepts_inactive_flask(receiver, effects):
			return false
	var ice: ActiveDuration
	var cold_support: ActiveDuration
	if receiver != null and receiver._current_water() != null:
		cold_support = _ice_area(receiver.position)
	elif receiver != null and receiver.motion.grounded:
		cold_support = _ice_at(receiver.position, receiver.motion.elevation)
	elif receiver == null and (water != null or impact_height <= 0.0):
		cold_support = _ice_area(impact)
	var drink_near_water := receiver == actor and not impact.is_finite() and receiver.motion.grounded
	var ice_support := _near_ice_area(actor.position) if drink_near_water and cold_support == null else cold_support
	var can_chill := Thermal.can_chill(receiver)
	var size_effect := ""
	var support_plan := {}
	var vortex_center := Vector3.INF
	for effect in effects:
		match effect["id"]:
			"MIST", "WIND":
				if (mist == null if effect["id"] == "MIST" else gust == null) \
						or (receiver == null and not (impact.is_finite() and (water != null or is_finite(impact_height)))):
					return false
			"VORTEX":
				if not impact.is_finite():
					if receiver != actor or not vortex_visit_requested.is_valid():
						return false
				else:
					var center := receiver.position if receiver != null else impact
					var height := receiver.motion.elevation if receiver != null else impact_height
					if alchemy_vortex == null or alchemy_vortex.remaining > 0.0 or water != null \
							or not is_finite(height) or not alchemy_vortex.has_origin_support(center, height):
						return false
					vortex_center = Vector3(center.x, center.y, height)
			"MAGMA", "TREE_SUPPORT", "GRASS_BRIDGE":
				if alchemy_supports == null or (receiver != null and not receiver.motion.grounded) \
						or (water != null and effect["id"] != "GRASS_BRIDGE") \
						or (not impact.is_finite() and effect["id"] == "GRASS_BRIDGE"):
					return false
				var point := receiver.position if receiver != null else impact
				var height := receiver.motion.elevation if receiver != null else impact_height
				support_plan = alchemy_supports.plan(effect["id"], point, height, float(effect["value"]))
				if not alchemy_supports.can_place(support_plan):
					return false
			"GARDEN":
				if garden == null or water != null or (receiver != null and (not receiver.motion.grounded or receiver._current_water() != null)):
					return false
				var center := receiver.position if receiver != null else impact
				var height := receiver.motion.elevation if receiver != null else impact_height
				if not center.is_finite() or not is_finite(height) or not actor.motion._has_support(center, height, _surfaces, true):
					return false
			"ROOTS":
				if (receiver == null and (not impact.is_finite() or water != null or not is_finite(impact_height))) \
						or (not impact.is_finite() and receiver != null and not receiver.motion.grounded):
					return false
			"CHILL":
				if not can_chill and cold_support == null:
					return false
			"ICE":
				if not can_chill and ice_support == null:
					return false
			"HYDRO":
				if receiver == null:
					return false
			"PYRO":
				if receiver == null:
					ice = _ice_at(impact, impact_height)
					if ice == null:
						return false
				elif receiver.motion.grounded:
					ice = _ice_at(receiver.position, receiver.motion.elevation)
			"ELECTRO":
				if electro == null or not electro.can_start(receiver, water):
					return false
			"FREEZE_WATER":
				if impact.is_finite():
					if not MiaLab.SHALLOW.has_point(impact):
						return false
				elif receiver == null or not _near_lab_water(receiver.position):
					return false
			"HEAL", "REGEN", "ANGEL_AURA", "MAGNET", "ENERGY", "FLY", "JET", "GLIDE", "GLOW", "CLEAR", "TEMPO":
				if receiver == null:
					return false
			"SLEEP":
				if receiver == null or not receiver.can_fall_asleep() \
						or (receiver == actor and (not actor.motion.grounded \
							or not can_return_traveler(actor.position, actor.motion.elevation) \
							or not actor._is_dry(actor.position, actor.motion.elevation))):
					return false
			"ANIMATE_COMPANION", "ANIMATE_UMBRELLA":
				if receiver == null or not receiver.supports_animated_item():
					return false
			"SINK":
				if receiver == null or not receiver.can_sink():
					return false
			"GHOST":
				if receiver == null or receiver.is_attached() or receiver.has_passenger() \
						or (not receiver.get_parameter("alive") and not AlchemyGust.eligible(receiver)):
					return false
			"STONE":
				if receiver == null or receiver.is_attached():
					return false
			"COSMO", "SHRINK", "GROW", "TITAN":
				if receiver == null:
					return false
				size_effect = effect["id"]
				if size_effect == "COSMO":
					size_effect = "SHRINK" if randf() < 0.5 else "GROW"
				if not receiver.can_apply_size_potion(size_effect):
					if receiver == actor:
						$Interface/SaveNotice.text = "Для изменения размера нужно свободное место."
					return false
			"SHIFT", "PHASE_SHIFT":
				if spatial_shift == null or not SpatialShift.accepts(receiver) or receiver.sink_remaining > 0.0:
					return false
			"SWIM", "WORLD_HASTE":
				if receiver != actor:
					return false
			"CHARM", "RAGE":
				if receiver == null or not receiver.supports_alchemy_disposition():
					return false
			"MORI":
				if not _life_recipe_target(receiver) or receiver.has_temporary_life_only():
					return false
			"DORMANT":
				if receiver == null or receiver == actor or not receiver.can_suspend_life():
					return false
	for effect in effects:
		var amount: int = int(effect.get("value", 0))
		match effect["id"]:
			"MIST", "WIND":
				var point := receiver.position if receiver != null else impact
				var height := water.surface if water != null else impact_height
				if receiver != null:
					height = receiver.motion.elevation
				if effect["id"] == "MIST":
					mist.release_at(point, height, _entity_location(point), amount)
				else:
					var direction_on_release := crystal_observer.facing if heading.is_zero_approx() else heading
					var emitter := receiver if not impact.is_finite() else null
					gust.release_at(Vector3(point.x, point.y, height + 10.0), direction_on_release, emitter, amount)
			"VORTEX":
				if not vortex_center.is_finite():
					return vortex_visit_requested.call(float(amount))
				alchemy_vortex.open_at(Vector2(vortex_center.x, vortex_center.y), vortex_center.z, amount)
			"MAGMA", "TREE_SUPPORT", "GRASS_BRIDGE":
				alchemy_supports.place(support_plan)
			"GARDEN":
				var center := receiver.position if receiver != null else impact
				var height := receiver.motion.elevation if receiver != null else impact_height
				garden.grow_at(center, height, amount)
				_update_garden(entities.list_ids(), 0)
			"ROOTS":
				var center := receiver.position if receiver != null else impact
				var height := receiver.motion.elevation if receiver != null else impact_height
				_root_nearby(center, height, amount)
			"MAGNET":
				receiver.magnet_remaining = maxf(receiver.magnet_remaining, amount)
			"CHILL", "ICE":
				var support := cold_support if effect["id"] == "CHILL" else ice_support
				if support != null:
					support.restore(maxf(support.remaining, amount))
				if can_chill and not (effect["id"] == "ICE" and drink_near_water and support != null):
					Thermal.apply(receiver, effect["id"], amount)
			"HYDRO", "PYRO":
				if receiver != null:
					Thermal.apply(receiver, effect["id"], amount)
				if effect["id"] == "PYRO" and ice != null:
					ice.restore(0.0)
			"ELECTRO":
				var power := amount
				if impact.is_finite() and _court_effect_id() == CourtJournal.CRUELTY:
					power = maxi(1, roundi(float(power) * 0.85))
				electro.pulse(receiver, impact, water, power)
			"HEAL":
				receiver.heal_body(amount)
			"ENERGY":
				receiver.energy_remaining = maxf(receiver.energy_remaining, amount)
			"REGEN":
				receiver.alchemy_regen_remaining = maxf(receiver.alchemy_regen_remaining, amount)
			"ANGEL_AURA":
				receiver.angel_remaining = maxf(receiver.angel_remaining, amount)
			"FLY":
				receiver.consumable_flight_remaining = maxf(receiver.consumable_flight_remaining, amount)
			"JET":
				receiver.jet_remaining = maxf(receiver.jet_remaining, amount)
			"GLIDE":
				receiver.start_glide(amount)
			"TEMPO":
				receiver.start_tempo(amount)
			"SLEEP":
				var seconds := minf(float(amount), SELF_SLEEP_LIMIT) if receiver == actor else float(amount)
				if not receiver.try_fall_asleep(seconds):
					return false
			"ANIMATE_COMPANION":
				if not receiver.start_animated_item("COMPANION", actor.entity_id, amount):
					return false
			"ANIMATE_UMBRELLA":
				if not receiver.start_animated_item("UMBRELLA", actor.entity_id, amount):
					return false
			"WORLD_HASTE":
				_world_haste.restore(maxf(_world_haste.remaining, amount))
			"CHARM", "RAGE":
				receiver.start_alchemy_disposition(effect["id"], actor.entity_id, amount)
			"SINK":
				receiver.start_sink(amount)
			"GHOST":
				receiver.start_ghost(amount)
			"STONE":
				receiver.stone_remaining = maxf(receiver.stone_remaining, amount)
			"COSMO", "SHRINK", "GROW", "TITAN":
				receiver.apply_size_potion(size_effect, amount)
			"SHIFT":
				if not spatial_shift.shift(receiver) and receiver == actor:
					$Interface/SaveNotice.text = "В кадре нет безопасной точки для перемещения."
			"PHASE_SHIFT":
				var past := _phase_history.past_position(receiver.entity_id, receiver.get_instance_id(), _phase_scene(receiver.position))
				if not spatial_shift.phase_shift(receiver, past) and receiver == actor:
					$Interface/SaveNotice.text = "У прежней точки сейчас нет безопасной опоры." if past.is_finite() \
						else "Здесь ещё нет минутной истории движения."
			"GLOW":
				if receiver == actor:
					_alchemy_glow.restore(maxf(_alchemy_glow.remaining, amount))
				else:
					receiver.consumable_glow_remaining = maxf(receiver.consumable_glow_remaining, amount)
			"CLEAR":
				receiver.electric_charge = {}
				receiver.thermal_state = {}
				receiver.sleep_remaining = 0.0
				receiver.resume_suspended_life()
				if receiver == actor:
					_world_haste.restore(0.0)
					_alchemy_glow.restore(0.0)
					_clear_bubble()
					_lab_ice.restore(0.0)
				else:
					receiver.consumable_glow_remaining = 0.0
				receiver.clear_body_potions()
			"FREEZE_WATER":
				_lab_ice.restore(float(amount))
			"SWIM":
				_alchemy_bubble.restore(float(amount))
				_bubble_started = false
				receiver.temporary_swim = true
			"NIGHT":
				world_clock.set_time_of_day(WorldClock.NIGHT_MINUTE)
			"DORMANT":
				if not receiver.suspend_life(amount):
					return false
			"MORI":
				var changes: Array[Dictionary] = [{"kind": "parameter", "entity_id": receiver.entity_id,
					"parameter_id": "alive", "target": receiver, "before": true, "after": false}]
				return commands.execute_batch(changes, ENTITY_ID, "alchemy:mori")
	_update_alchemy_light()
	return true


func _life_recipe_target(target: EntityBody) -> bool:
	return target != null and target != actor and target.get_parameter("alive") \
		and target.supports_consumable_life()


func _clear_bubble() -> void:
	var was_active := _alchemy_bubble.remaining > 0.0 or actor.temporary_swim
	_alchemy_bubble.restore(0.0)
	_bubble_started = false
	actor.temporary_swim = false
	if was_active and not actor.is_attached() and not actor.can_swim() \
			and not actor._is_dry(actor.position, actor.motion.elevation):
		# The same previously reached dry anchor, never the far side of W5.
		actor._recover_after_carrier_loss()
		actor._update_rider_position()
		actor._sync_projection()
		for body in actor.map_travelers():
			(body as EntityBody).location_id = _entity_location(body.position)


func _tick_bubble(delta: float) -> void:
	if _alchemy_bubble.remaining <= 0.0:
		return
	actor.temporary_swim = true
	if not actor._is_dry(actor.position, actor.motion.elevation):
		_bubble_started = true
	if _bubble_started:
		_alchemy_bubble.tick(delta)
		if _alchemy_bubble.remaining <= 0.0:
			_clear_bubble()


# Shared geometric light query. Only actual visible local sources count;
# rooms, height and walls are part of the same world contract as Mia's niche.
func _active_local_lights() -> Array[EntityBody]:
	var lights: Array[EntityBody] = []
	for identity in entities.list_ids():
		var body := entities.get_entity(identity) as EntityBody
		if not body.visible or body.stowed or body.vortex_captured:
			continue
		if body.emits_local_light() or (body == actor and _alchemy_glow.remaining > 0.0):
			lights.append(body)
	return lights


func _nearest_local_light(point: Vector3, reach: float, lights: Array[EntityBody], excluded: EntityBody = null) -> EntityBody:
	var nearest: EntityBody
	var best := reach * reach
	var scene := _phase_scene(Vector2(point.x, point.y))
	for body in lights:
		if body == excluded:
			continue
		var source := Vector3(body.position.x, body.position.y, body.motion.elevation + 12.0)
		var distance := source.distance_squared_to(point)
		if distance > best or _phase_scene(body.position) != scene or not EntityBody.segment_clears_walls(source, point, _walls):
			continue
		best = distance
		nearest = body
	return nearest


func _mia_niche_has_light(lights: Variant = null) -> bool:
	if not observation_fixture:
		return false
	var crystal := Vector3(MiaLab.NICHE_CRYSTAL.x, MiaLab.NICHE_CRYSTAL.y, 26.0)
	var sources: Array[EntityBody] = _active_local_lights() if lights == null else lights
	return _nearest_local_light(crystal, MiaLab.NICHE_LIGHT_REACH, sources) != null


# W4 is an ordinary dry passage. This is a derived reflection, not a
# saved unlock, route condition, or additional source of magic light.
func _w4_crystal_has_light(lights: Variant = null) -> bool:
	if not observation_fixture:
		return false
	var crystal := Vector3(Valley.W4_CRYSTAL.x, Valley.W4_CRYSTAL.y, 18.0)
	var sources: Array[EntityBody] = _active_local_lights() if lights == null else lights
	return _nearest_local_light(crystal, Valley.W4_LIGHT_REACH, sources) != null


func _soot_can_choose(body: EntityBody) -> bool:
	# The donor's ordinary carry slot is occupied by the one genuine treat.
	# Any other passenger or edited/controlled body still overrides this AI.
	var gift_carrier: bool = body.has_passenger() and body._rider.entity_id == SootHouse.GIFT_ID and body._rider.is_carried_by(body)
	return body.visible and body.motion.grounded and not body.is_attached() and (not body.has_passenger() or gift_carrier) \
		and body.get_parameter("ai_enabled") and body._can_act() and not body.stowed and not body.vortex_captured \
		and body.get_parameter("behavior_mode") == "WANDER" and body.get_parameter("luna_relation") == "NEUTRAL" \
		and body.get_parameter("control_source") == "NONE" and body.companion_owner.is_empty() \
		and not body.autonomous_destination.is_finite() and not body.magic_illusion_target.is_finite() \
		and not body.music_interest.is_finite() and not body.profile_interest.is_finite() and body.alchemy_disposition.is_empty()


func _soot_route_step(body: EntityBody, target: Vector2) -> Vector2:
	return SootHouse.route_step(body.position, target, body.foot_radius(), body.motion.elevation)


func _soot_cover_step(body: EntityBody, eyes: Vector3, facing: Vector2) -> Vector2:
	if not SootHouse.ROOM.has_point(actor.position) or not is_zero_approx(body.motion.elevation):
		return Vector2.INF
	var best := INF
	var destination := Vector2.INF
	for rest: Vector2 in SootHouse.REST_POINTS:
		var offset: Vector2 = rest - actor.position
		var distance := body.position.distance_squared_to(rest)
		if distance >= best or distance > 180.0 ** 2 or offset.length_squared() > 190.0 ** 2 \
				or offset.normalized().dot(facing) <= 0.32 or not body.fits_walls_at(rest, 0.0, body.foot_radius()):
			continue
		var sample := Vector3(rest.x, rest.y, body.body_height() * 0.5)
		if EntityBody.segment_clears_walls(eyes, sample, _walls):
			continue
		var step := _soot_route_step(body, rest)
		if not step.is_finite() or (distance > 9.0 and body._approach_on_support(step, 3.0, true).is_zero_approx()):
			continue
		best = distance
		destination = step
	return destination


func _tick_soot_colony(delta: float, sources: Variant = null) -> void:
	if not observation_fixture:
		return
	var luna_in_house := SootHouse.ROOM.has_point(actor.position) and actor.motion.grounded \
		and not actor.is_attached() and not actor.has_passenger() and active_luna_body() == actor
	var calm: bool = luna_in_house and not crystal_observer.luna_eyes_open and actor.accepts_player_input() \
		and actor.direction.is_zero_approx() and actor.velocity.length_squared() < 25.0 and not phantom_active()
	var lights: Array[EntityBody] = _active_local_lights() if sources == null else sources
	var near_count := 0
	var donor: EntityBody
	var eyes := Vector3(actor.position.x, actor.position.y, actor.motion.elevation + 12.0)
	for identity in SootHouse.IDS:
		var body := entities.get_entity(identity) as EntityBody
		if body == null:
			continue
		body.soot_destination = Vector2.INF
		body.soot_avoidance_source = Vector2.INF
		if not _soot_can_choose(body):
			continue
		var shade: Vector2 = SootHouse.BIRTHS[identity]
		var inside := SootHouse.ROOM.has_point(body.position)
		if body.position.distance_to(shade) < 290.0 and _phase_scene(body.position) == _phase_scene(shade):
			body.soot_destination = shade if body.position.distance_squared_to(shade) <= 9.0 else _soot_route_step(body, shade)
		var sample := Vector3(body.position.x, body.position.y, body.motion.elevation + body.body_height() * 0.5)
		var light := _nearest_local_light(sample, 76.0, lights, body) if not lights.is_empty() else null
		if light != null:
			body.soot_avoidance_source = light.position
			continue
		var offset: Vector2 = body.position - actor.position
		var same_scene := offset.length_squared() <= 210.0 ** 2 and _phase_scene(body.position) == _phase_scene(actor.position)
		var gaze := same_scene and crystal_observer.luna_eyes_open and offset.normalized().dot(crystal_observer.facing) > 0.32
		# When the same gaze still points toward the real shelter, the body
		# can remain occluded instead of repeatedly emerging and retreating.
		if gaze and inside and identity in SootHouse.HOUSE_IDS:
			var cover := _soot_cover_step(body, eyes, crystal_observer.facing)
			if cover.is_finite():
				body.soot_destination = cover
				continue
		var seen := gaze and EntityBody.segment_clears_walls(eyes, sample, _walls)
		if seen:
			# Run toward a familiar dark corner if it lies farther from Luna;
			# otherwise take an ordinary safe step away from her gaze.
			if body.soot_destination.is_finite() and shade.distance_to(actor.position) >= offset.length():
				# At the familiar shade the animal may settle. If the route
				# there is obstructed, do not freeze facing Luna: fall back
				# to the ordinary safe retreat using actual support.
				if body.position.distance_to(shade) <= 3.0 or not body._approach_on_support(body.soot_destination, 3.0, true).is_zero_approx():
					continue
			body.soot_destination = Vector2.INF
			body.soot_avoidance_source = actor.position
			continue
		if not (luna_in_house and inside and identity in SootHouse.HOUSE_IDS):
			continue
		var index: int = SootHouse.HOUSE_IDS.find(identity)
		var angle := TAU * float(index) / float(SootHouse.HOUSE_IDS.size())
		var radius := (43.0 if calm else 90.0) + float(index % 2) * 15.0
		var target: Vector2 = actor.position + Vector2.RIGHT.rotated(angle) * radius
		if SootHouse.ROOM.grow(-18.0).has_point(target) and body.fits_walls_at(target, 0.0, body.foot_radius()):
			var step := _soot_route_step(body, target)
			if step.is_finite():
				body.soot_destination = step
		if calm and offset.length() <= 68.0 and absf(body.motion.elevation - actor.motion.elevation) <= 8.0 \
				and EntityBody.segment_clears_walls(eyes, sample, _walls):
			near_count += 1
			if donor == null or offset.length_squared() > donor.position.distance_squared_to(actor.position):
				donor = body
	if soot_delivery_origin.is_finite() and not soot_gift_position.is_finite():
		_tick_soot_delivery(calm)
		return
	if soot_gift_position.is_finite() or not calm or near_count < SOOT_TRUST_COUNT:
		_soot_trust_time = 0.0
		return
	_soot_trust_time = minf(SOOT_TRUST_SECONDS, _soot_trust_time + delta)
	if _soot_trust_time >= SOOT_TRUST_SECONDS and donor != null:
		_place_soot_gift(donor)


func _place_soot_gift(donor: EntityBody) -> void:
	if soot_gift_position.is_finite() or soot_delivery_origin.is_finite() or entities.get_entity(SootHouse.GIFT_ID) != null:
		return
	# Take a real treat from a clear nearby spot, then use the same physical
	# attachment as Luna's carried objects. A failed pickup leaves it intact.
	var outward: Vector2 = actor.position.direction_to(donor.position)
	for radius: float in [21.0, 25.0, 28.0]:
		for angle: float in [0.0, 0.65, -0.65, 1.3, -1.3, PI]:
			var point := donor.position + outward.rotated(angle) * radius
			if not SootHouse.ROOM.grow(-16.0).has_point(point):
				continue
			var treat := spawn_entity({"id": SootHouse.GIFT_ID, "category": "food", "label": "Угощение чернушек", "material": "FABRIC"}, point, 0.0)
			if treat == null:
				continue
			treat.set_parameter("size", 0.5)
			treat.set_parameter("mass", 0.2)
			treat.set_parameter("pickable", true)
			treat.set_parameter("portions", 1)
			treat.food_effects = [{"id": "HEAL", "value": 8}]
			soot_delivery_origin = point
			_soot_trust_time = 0.0
			if donor.try_pick_up(treat):
				return
			# No deletion/recreation, even when magic or a moved prop prevents pickup.
			_finish_soot_delivery(point)
			return


func _tick_soot_delivery(calm: bool) -> void:
	var treat := entities.get_entity(SootHouse.GIFT_ID) as EntityBody
	if treat == null:
		return
	var donor := treat._carrier as EntityBody if treat.is_carried() else null
	if donor == null or donor.entity_id not in SootHouse.HOUSE_IDS:
		# A broken/intercepted carry must never lose or duplicate earned knowledge.
		# If the treat was moved elsewhere, the note remains at its safe origin.
		_finish_soot_delivery(treat.position if treat.motion.grounded and SootHouse.ROOM.grow(-16.0).has_point(treat.position) else soot_delivery_origin)
		return
	if not calm or not _soot_can_choose(donor) or donor.soot_avoidance_source.is_finite() or not SootHouse.ROOM.has_point(donor.position):
		return
	var offset: Vector2 = actor.position.direction_to(donor.position)
	if offset.is_zero_approx():
		offset = Vector2.RIGHT
	var reach: float = maxf(25.0, actor.foot_radius() + donor.foot_radius() + 8.0)
	if donor.position.distance_to(actor.position) > reach + 7.0:
		for angle: float in [0.0, 0.5, -0.5, 1.0, -1.0]:
			var point: Vector2 = actor.position + offset.rotated(angle) * reach
			if not SootHouse.ROOM.grow(-16.0).has_point(point) or not donor.fits_walls_at(point, 0.0, donor.foot_radius()):
				continue
			var step := _soot_route_step(donor, point)
			if step.is_finite() and not donor._approach_on_support(step, 3.0, true).is_zero_approx():
				donor.soot_destination = step
				return
	# Deposit the exact carried food on nearby dry support. No second spawn.
	for radius: float in [25.0, 30.0, 34.0]:
		for angle: float in [0.0, 0.65, -0.65, 1.3, -1.3, PI]:
			var point: Vector2 = actor.position + offset.rotated(angle) * radius
			if donor.position.distance_to(point) > 24.0 or not SootHouse.ROOM.grow(-16.0).has_point(point):
				continue
			if not is_equal_approx(treat._dry_landing_height(point, 0.0), 0.0):
				continue
			if not EntityBody.segment_clears_walls(Vector3(donor.position.x, donor.position.y, donor.motion.elevation + 4.0),
					Vector3(point.x, point.y, 4.0), _walls):
				continue
			if donor.try_place_carried(point, 0.0):
				_finish_soot_delivery(point)
				return


func _finish_soot_delivery(point: Vector2) -> void:
	if soot_gift_position.is_finite():
		return
	soot_gift_position = point
	soot_delivery_origin = Vector2.INF
	_soot_trust_time = 0.0
	$Interface/SaveNotice.text = "Рядом тихонько зашуршала бумажка."
	queue_redraw()


func _soot_note_near() -> bool:
	return soot_gift_position.is_finite() and crystal_observer.luna_eyes_open and actor.motion.grounded \
		and not actor.is_attached() and SootHouse.ROOM.has_point(actor.position) \
		and actor.position.distance_to(soot_gift_position) <= 46.0 \
		and EntityBody.segment_clears_walls(Vector3(actor.position.x, actor.position.y, actor.motion.elevation + 12.0),
			Vector3(soot_gift_position.x, soot_gift_position.y, 4.0), _walls)


func _soot_note_text() -> String:
	return Music.arrows(Music.PHRASES["M01"]) if _soot_note_near() else ""


func _coast_m06_text() -> String:
	if not observation_fixture or actor.position.distance_squared_to(CoastExtra.M06_SHELL) > 48.0 ** 2 \
			or absf(actor.motion.elevation) > 6.0 or not social.prism_owned or not prism_active \
			or not crystal_observer.luna_eyes_open or _entity_location(actor.position) != Coast.LOCATION_ID:
		return ""
	return Music.arrows(Music.PHRASES["M06"])


# Ordinary scenic occlusion follows the scouting view, not a second
# observer. Physical interaction, bridges and gaze still use the real body.
func _great_tree_visual_point() -> Vector2:
	var point: Vector2 = actor.position
	var height: float = actor.motion.elevation
	if phantom_active():
		point = wand_spatial.phantom_position
		height = wand_spatial.phantom_height
	return point if absf(height) <= 6.0 else Vector2.INF


func _sync_local_clues() -> void:
	if is_instance_valid(_great_tree) and is_instance_valid(actor):
		var view_point := _great_tree_visual_point()
		_great_tree.visible = not Meadows.tree_revealed(view_point, 0.0)
		var reveal_camera := Mountain.TREE_POCKET.has_point(view_point) and not highland.camera_owned
		if reveal_camera != _great_tree_camera_revealed:
			_great_tree_camera_revealed = reveal_camera
			queue_redraw()
	if is_instance_valid(_mia_fern) and is_instance_valid(actor):
		var revealed := MiaLab.fern_revealed(actor.position, actor.motion.elevation)
		if _mia_fern.visible == revealed:
			_mia_fern.visible = not revealed
			queue_redraw()
	var visible_note := not _coast_m06_text().is_empty()
	if visible_note != _coast_m06_visible:
		_coast_m06_visible = visible_note
		queue_redraw()


func _update_alchemy_light(sources: Variant = null) -> void:
	if _alchemy_light != null:
		_alchemy_light.position = actor.position - Vector2(0, actor.motion.elevation + 12.0)
		_alchemy_light.enabled = _alchemy_glow.remaining > 0.0
	if not observation_fixture:
		return
	# Derive both reflections from one set of actual sources. Luna's position
	# is not a light switch: an independent carrier or locked camera may remain.
	var lights: Array[EntityBody] = _active_local_lights() if sources == null else sources
	var lit := _mia_niche_has_light(lights)
	if lit != _mia_niche_illuminated:
		_mia_niche_illuminated = lit
		queue_redraw()
	var w4_lit := _w4_crystal_has_light(lights)
	if w4_lit != _w4_crystal_illuminated:
		_w4_crystal_illuminated = w4_lit
		queue_redraw()


func _spawn_meadow_entities() -> void:
	var fox := spawn_entity({
		"id": Meadows.FOX_ID, "category": "fox", "label": "Лисичка", "material": "FABRIC",
	}, FOX_START, 0.0)
	var trollik := spawn_entity({
		"id": Meadows.TROLLIK_ID, "category": "trollik", "label": "Троллик", "material": "FABRIC",
	}, TROLLIK_START, 0.0)
	var plank := spawn_entity({
		"id": Meadows.PLANK_ID, "category": "prop", "label": "Упавшая ветвь", "material": "WOOD",
	}, Meadows.PLANK_START, 0.0)
	if fox == null or trollik == null or plank == null:
		push_error("Could not place the meadow entities")
		return
	fox.set_parameter("size", 0.7)
	fox.set_parameter("speed", 1.05)
	trollik.set_parameter("speed", 0.85)
	trollik.set_parameter("behavior_mode", "CHASE")
	trollik.set_parameter("target_group", "LUNA")
	trollik.set_parameter("sense_range", 1.7)
	plank.set_parameter("pickable", true)
	plank.set_parameter("mass", 0.8)
	plank.set_parameter("color", Color("efb68e"))
	_configure_plank_marker(plank)
	for entry in make_snapshot()["entities"]:
		if entry["id"] in [Meadows.FOX_ID, Meadows.TROLLIK_ID, Meadows.PLANK_ID]:
			_initial_meadow_states.append(entry)


func _spawn_quiet_meadow_fauna() -> void:
	for identity in Meadows.QUIET_FAUNA:
		var definition: Dictionary = Meadows.QUIET_FAUNA[identity]
		var body := spawn_entity({"id": identity, "category": definition["category"],
			"label": definition["label"], "material": "FABRIC"}, definition["point"], 0.0)
		if body == null:
			push_error("Could not place meadow resident " + identity)
			continue
		body.set_parameter("size", definition["size"])
		body.set_parameter("speed", definition["speed"])
		body.set_parameter("behavior_mode", "WANDER")
	for entry in make_snapshot()["entities"]:
		if Meadows.QUIET_FAUNA.has(entry["id"]):
			_initial_quiet_states.append(entry.duplicate(true))


func _setup_f2_food() -> void:
	var fairy := spawn_entity({"id": FairyBranch.RESIDENT, "category": "fairy", "label": "Фея", "material": "FABRIC"}, FairyBranch.RESIDENT_POINT, 0.0)
	if fairy != null:
		fairy.set_parameter("size", 0.5)
		fairy.set_parameter("speed", 0.5)
		fairy.set_parameter("behavior_mode", "IDLE")
	else:
		push_error("Could not spawn the F2 resident")
	var snack := spawn_entity({"id": CAFE_SNACK, "category": "food", "label": "Тарелка с пончиками", "material": "FABRIC"}, Vector2(5605, 320), 0.0)
	if snack != null:
		snack.set_parameter("size", 0.5)
		snack.set_parameter("mass", 0.2)
		snack.set_parameter("pickable", true)
		snack.set_parameter("portions", 2)
	else:
		push_error("Could not spawn cafe food")
	var pollen := spawn_entity({"id": FAIRY_POLLEN, "category": "food", "label": "Баночка пыльцы",
		"material": "ARCANE"}, Vector2(6377, 272), 0.0)
	if pollen != null:
		pollen.set_parameter("size", 0.5)
		pollen.set_parameter("pickable", true)
		pollen.set_parameter("portions", 2)
		pollen.food_effects = [{"id": "FLY", "value": 18}]
	for entry in make_snapshot()["entities"]:
		if entry["id"] in [FairyBranch.RESIDENT, CAFE_SNACK, FAIRY_POLLEN]:
			_initial_f2_food_states.append(entry.duplicate(true))


func _fairy_door_action() -> String:
	if not observation_fixture or not actor.motion.grounded or actor.is_attached() or actor.has_passenger():
		return ""
	if FairyBranch.ROOM.has_point(actor.position) and actor.position.distance_to(FairyBranch.INSIDE) <= 20.0:
		return "Выйти на ветвь"
	if FairyBranch.can_enter(actor.position, actor.motion.elevation, actor.body_size):
		return "Войти в домик феи"
	return ""


func _use_fairy_door() -> bool:
	var action := _fairy_door_action()
	if action == "Войти в домик феи" and _ordinary_arrival_is_safe(FairyBranch.ID, FairyBranch.INSIDE):
		_move_home_travelers(FairyBranch.INSIDE, FairyBranch.ID)
		return true
	if action == "Выйти на ветвь" and _ordinary_arrival_is_safe(ForestBank.LOCATION_ID, FairyBranch.DOOR, FairyBranch.HEIGHT):
		_move_home_travelers(FairyBranch.DOOR, ForestBank.LOCATION_ID, FairyBranch.HEIGHT)
		return true
	return false


func _nearby_food() -> EntityBody:
	if not observation_fixture or not actor.motion.grounded or actor.is_attached():
		return null
	var closest: EntityBody
	var scene := _phase_scene(actor.position)
	var distance := INF
	for identity in entities.list_ids():
		var target := entities.get_entity(identity) as EntityBody
		if target.stowed or not target.visible or target.record.category not in ["food", "drink"] or not target.get_parameter("edible") or int(target.get_parameter("portions")) <= 0:
			continue
		if _phase_scene(target.position) != scene or (target.is_attached() and not (actor.has_passenger() and actor._rider == target)):
			continue
		var gap := Vector3(target.position.x - actor.position.x, target.position.y - actor.position.y, target.motion.elevation - actor.motion.elevation).length()
		if gap <= 36.0 and gap < distance:
			closest = target
			distance = gap
	return closest


func _eat_nearby_food() -> bool:
	var food := _nearby_food()
	if food == null or not _apply_consumable(food.food_effects, actor):
		return false
	food.set_parameter("portions", int(food.get_parameter("portions")) - 1)
	$Interface/SaveNotice.text = "Съедена порция. Осталось: %d" % int(food.get_parameter("portions"))
	return true


func _ordinary_copy_source(target: EntityBody) -> bool:
	if target == null or target.record.category not in ["prop", "food"] or target.is_attached() or target.has_passenger() or not target.motion.grounded:
		return false
	# Explicit ordinary source set: no artifact, structural puzzle prop, NPC,
	# finite ability or special machine is silently made replicable.
	return target.entity_id in [City.CRATE, City.BREAD, CAFE_SNACK, LAKE_STONE_ID, WaterfallGuardian.COMPASS_ID] or target.entity_id.begins_with(WAND_COPY_PREFIX) or ShellCollection.is_shell(target.entity_id)


func request_wand_copy(target_id: String) -> String:
	if not observation_fixture or not (actor as EntityBody).accepts_player_input():
		return ""
	var source := _wand_target(target_id)
	if not _ordinary_copy_source(source) or not wand_policy.authorize(actor, source, _entity_location(actor.position), projection, access, parameters, "mass"):
		return ""
	if Vector3(actor.position.x - source.position.x, actor.position.y - source.position.y, actor.motion.elevation - source.motion.elevation).length() > WandPolicy.REACH_PX:
		return ""
	var identity := ""
	var shell_source := ShellCollection.is_shell(source.entity_id)
	for index in range(1, WAND_COPY_LIMIT + 1):
		if entities.get_entity(WAND_COPY_PREFIX + str(index)) == null and entities.get_entity(ShellCollection.COPY_PREFIX + str(index)) == null:
			identity = (ShellCollection.COPY_PREFIX if shell_source else WAND_COPY_PREFIX) + str(index)
			break
	if identity.is_empty():
		return ""
	var offsets: Array = ShellCollection.offsets() if shell_source else [Vector2(42, 0), Vector2(-42, 0), Vector2(0, 42), Vector2(0, -42), Vector2(42, 42), Vector2(-42, 42), Vector2(42, -42), Vector2(-42, -42)]
	if source.record.display_name == WaterfallGuardian.COMPASS_LABEL:
		# Two nearby positions on the existing elevated shelf. Copies still use
		# ordinary support and occupancy checks, with the same shared cap.
		offsets = [Vector2(28, 0), Vector2(-28, 0)] + offsets
	for offset in offsets:
		var point: Vector2 = source.position + offset
		if _entity_location(point) != _entity_location(source.position):
			continue
		var copy := spawn_entity({"id": identity, "category": source.record.category, "label": source.record.display_name, "material": source.get_parameter("material")}, point, source.motion.elevation)
		if copy == null:
			continue
		var ok := true
		for field in ["size", "mass", "bounciness", "gravity_scale", "speed", "color", "pickable"]:
			if not copy.set_parameter(field, source.get_parameter(field)):
				ok = false
				break
		if ok and source.record.category == "food":
			ok = copy.set_parameter("edible", source.get_parameter("edible")) and copy.set_parameter("portions", source.get_parameter("portions"))
			copy.food_effects = source.food_effects.duplicate(true)
		if not ok:
			entities.unregister_entity(identity)
			copy.free()
			continue
		# No component/ability bank, unique artifact, script or control lease is copied.
		return identity
	return ""


func _spawn_quiet_region_fauna() -> void:
	for identity in QuietRegions.FAUNA:
		var definition: Dictionary = QuietRegions.FAUNA[identity]
		var body := spawn_entity({"id": identity, "category": definition["category"],
			"label": definition["label"], "material": "FABRIC"}, definition["point"], 0.0)
		if body == null:
			push_error("Could not place quiet region resident " + identity)
			continue
		body.set_parameter("size", definition["size"])
		body.set_parameter("speed", definition["speed"])
		body.set_parameter("behavior_mode", definition.get("behavior", "WANDER"))
		if definition.has("color"):
			body.set_parameter("color", definition["color"])
	for entry in make_snapshot()["entities"]:
		if QuietRegions.FAUNA.has(entry["id"]):
			_initial_quiet_region_states.append(entry.duplicate(true))


func _spawn_axolotls() -> void:
	for identity: String in Valley.AXOLOTLS:
		var data: Dictionary = Valley.AXOLOTLS[identity]
		var body := spawn_entity({"id": identity, "category": Axolotl.SPECIES,
			"label": "Аксолотль", "material": "FABRIC"}, data["point"], 0.0) as Axolotl
		if body == null:
			push_error("Could not place " + identity)
			continue
		body.configure_water(0.0, true)
		body.set_parameter("size", 0.65)
		body.set_parameter("speed", 0.85)
		body.set_parameter("color", data["color"])
	for entry: Dictionary in make_snapshot()["entities"]:
		if Valley.AXOLOTLS.has(entry["id"]):
			_initial_axolotls.append(entry)


func _at_forest_bank() -> bool:
	return forest_bank != null and ForestBank.MEANDER.has_point(actor.position) \
		and ForestBank.FOREST.has_point(actor.position)


func at_ancient_console() -> bool:
	return ancient_console != null and not is_instance_valid(_debug_editor) \
		and is_instance_valid(actor) and (actor as EntityBody).accepts_player_input() and actor.motion.grounded \
		and not actor.is_attached() and ancient_console.can_interact(actor.position, actor.motion.elevation)


func spawn_console_species(species_id: String) -> bool:
	if species_id not in ["FOX", "CAT"]:
		return false
	var definition := CONSOLE_FOX.duplicate() if species_id == "FOX" else {"category": "cat", "label": "Котик", "material": "FABRIC"}
	for index in _entity_limit():
		var identity := "FOREST_CONSOLE_%s_%02d" % [species_id, index]
		if entities.get_entity(identity) == null:
			definition["id"] = identity
			break
	for offset in CONSOLE_SPAWN_OFFSETS:
		var point: Vector2 = actor.position + offset
		if AncientConsole.CLEARING.grow(-ElevationBody.FOOT_RADIUS).has_point(point):
			var fox := spawn_entity(definition, point, 0.0)
			if fox != null:
				fox.set_parameter("behavior_mode", "IDLE")
				return true
	return false


func _spawn_valley_stones() -> void:
	var starts := {Valley.RAIN_STONE_ID: Valley.RAIN_STONE_START, LAKE_STONE_ID: Lake.STONE_START}
	for identity: String in starts:
		var stone := spawn_entity({"id": identity, "category": "prop", "label": "Гладкий камень", "material": "STONE"},
			starts[identity], 0.0)
		if stone != null:
			stone.set_parameter("pickable", true)
			stone.set_parameter("size", 0.55)
			stone.set_parameter("mass", 0.7)
	for entry in make_snapshot()["entities"]:
		if starts.has(entry["id"]):
			_initial_valley_stones.append(entry)


func _lake_wet(body: EntityBody) -> bool:
	return Lake.POOL.has_point(body.position) and not body._is_dry(body.position, body.motion.elevation)


func _lake_place_point() -> Vector2:
	if not observation_fixture or not actor.has_passenger() or not actor.motion.grounded:
		return Vector2.INF
	var item := actor._rider as EntityBody
	if item == null or not item.is_carried() or item.record.category != "prop" or item.entity_id == LunaDoor.ID:
		return Vector2.INF
	var point := Vector2(2507, clampf(actor.position.y, 405.0, 445.0))
	if point.distance_to(actor.position) > 58.0 or not Lake.SHALLOW_SURFACE["bounds"].has_point(point):
		return Vector2.INF
	return point


func _lake_spawn(identity: String, category: String, label_text: String, material: String) -> EntityBody:
	for point in Lake.BIRTH_POINTS:
		var body := spawn_entity({"id": identity, "category": category, "label": label_text, "material": material}, point, 0.0)
		if body != null:
			return body
	return null


func _spawn_lake_chibi() -> bool:
	for index in range(1, LAKE_CHIBI_LIMIT + 1):
		var identity := LAKE_CHIBI_PREFIX + str(index)
		if entities.get_entity(identity) != null:
			continue
		var chibi := _lake_spawn(identity, "chibi_luna", "Чиби-Луна", "FABRIC")
		if chibi == null:
			return false
		chibi.set_parameter("size", 0.5)
		chibi.set_parameter("speed", 0.65)
		chibi.set_parameter("color", actor.get_parameter("color"))
		return true
	return false


func _copy_lake_prop(source: EntityBody) -> bool:
	if source == null or source.record.category != "prop" \
			or source.entity_id == LunaDoor.ID or source.entity_id.begins_with(LAKE_PROP_PREFIX) or source.is_attached() or not _lake_wet(source):
		return false
	var identity := LAKE_PROP_PREFIX + source.entity_id
	if identity.length() > 96 or entities.get_entity(identity) != null:
		return false
	var count := 0
	for existing in entities.list_ids():
		if existing.begins_with(LAKE_PROP_PREFIX):
			count += 1
	if count >= LAKE_PROP_LIMIT:
		return false
	var copy := _lake_spawn(identity, "prop", source.record.display_name, source.get_parameter("material"))
	if copy == null:
		return false
	for parameter in ["size", "mass", "color", "pickable"]:
		copy.set_parameter(parameter, source.get_parameter(parameter))
	return true


func _tick_lake(delta: float) -> void:
	if not observation_fixture:
		return
	if _lake_wet(actor):
		if not _lake_entered:
			if _spawn_lake_chibi():
				_lake_entered = true
			_lake_elapsed = 0.0
		else:
			_lake_elapsed = minf(LAKE_INTERVAL, _lake_elapsed + delta)
			if _lake_elapsed >= LAKE_INTERVAL and _spawn_lake_chibi():
				_lake_elapsed = 0.0
	else:
		_lake_entered = false
		_lake_elapsed = 0.0
	for identity in entities.list_ids():
		var body := entities.get_entity(identity) as EntityBody
		if body.record.category == "prop" and _lake_wet(body):
			_copy_lake_prop(body)


func _spawn_mirror_snail() -> void:
	var snail := spawn_entity({"id": MIRROR_SNAIL, "category": "mirror_snail",
		"label": "Зеркальная улитка", "material": "FABRIC"}, MIRROR_BIRTH, 0.0)
	if snail == null:
		push_error("Could not place the mirror snail")
		return
	snail.set_parameter("size", 0.55)
	snail.set_parameter("speed", 0.18)
	snail.set_parameter("color", Color("99c1d9"))
	snail.record.set_component("ABILITY_SET", {"instances": {DUPLICATE_MODULE_ID: DUPLICATE_MODULE}})
	for entry in make_snapshot()["entities"]:
		if entry["id"] == MIRROR_SNAIL:
			_initial_mirror_state = entry


func _duplicate_holder() -> EntityBody:
	for identity in entities.list_ids():
		var body := entities.get_entity(identity) as EntityBody
		var module: Dictionary = body.record.get_component("ABILITY_SET").get("instances", {}).get(DUPLICATE_MODULE_ID, {})
		if module.get("enabled") == true and module.get("ability_id") == "DUPLICATE":
			return body
	return null


func _tick_duplicate(delta: float) -> void:
	if not ecology_fixture or not observation_fixture:
		return
	var source := _duplicate_holder()
	if source == null or not source.get_parameter("alive") or not source.visible \
			or not source.motion.grounded or source.is_attached() or source.has_passenger():
		_duplicate_elapsed = 0.0
		return
	# Budget the nearby living world; an unseen region is not populated to its
	# cap before its first visit. The timer is independent of gaze and camera.
	if source.location_id != _entity_location(actor.position) or source.position.distance_to(actor.position) > Gaze.EYE_RANGE:
		return
	_duplicate_elapsed = minf(DUPLICATE_INTERVAL, _duplicate_elapsed + delta)
	if _duplicate_elapsed >= DUPLICATE_INTERVAL and _duplicate_self(source):
		_duplicate_elapsed = 0.0


func _duplicate_self(source: EntityBody) -> bool:
	if source == null or source.stowed or source != _duplicate_holder() or not source.get_parameter("alive") \
			or source.record.category not in DUPLICATE_CATEGORIES or not source.motion.grounded \
			or source.is_attached() or source.has_passenger():
		return false
	var new_id := ""
	for index in range(1, DUPLICATE_LIMIT + 1):
		var candidate_id := DUPLICATE_PREFIX + str(index)
		if entities.get_entity(candidate_id) == null:
			new_id = candidate_id
			break
	if new_id.is_empty():
		return false
	for offset in [Vector2(36, 0), Vector2(-36, 0), Vector2(0, 36), Vector2(0, -36),
			Vector2(30, 30), Vector2(-30, -30)]:
		var point: Vector2 = source.position + offset
		if _entity_location(point) != source.location_id:
			continue
		var copy := spawn_entity({"id": new_id, "category": source.record.category,
			"label": source.record.display_name, "material": source.get_parameter("material")},
			point, source.motion.elevation)
		if copy == null:
			continue
		# Copy ordinary body appearance and movement. No rare module, bank,
		# ownership, attachment, control assignment or death timer is copied.
		for parameter in ["size", "speed", "color", "behavior_mode", "luna_relation"]:
			copy.set_parameter(parameter, source.get_parameter(parameter))
		return true
	return false


func _can_transfer_duplicate(target: EntityBody) -> bool:
	if not ecology_fixture or not observation_fixture or target == null or not _bank_open() \
			or target.record.category not in DUPLICATE_CATEGORIES or not target.get_parameter("alive") \
			or not target.visible or target.location_id != _entity_location(actor.position):
		return false
	return wand_policy.authorize(actor, target, _entity_location(actor.position), projection, access, parameters, "mass")


func request_extract_duplicate(target_id: String) -> bool:
	var target := entities.get_entity(target_id) as EntityBody
	return _can_transfer_duplicate(target) \
		and ability_bank.move_instance(ENTITY_ID, target_id, DUPLICATE_MODULE_ID, true)


func _create_entity_body(identity: String, category: String) -> EntityBody:
	if identity == AM.CITY_LIFT and category == "emot":
		return LiftEmot.new()
	if identity == AM.WIND_EMOT and category == "emot":
		return WindEmot.new()
	if category == "chibi_luna" and identity.begins_with(LAKE_CHIBI_PREFIX):
		return LunaClone.new()
	if waterfall_guardian_enabled and identity == WaterfallGuardian.ID and category == AxolotlGuard.CATEGORY:
		var guard := AxolotlGuard.new()
		guard.birth_point = WaterfallGuardian.DEN
		guard.luna_id = ENTITY_ID
		return guard
	if observation_fixture and category == Axolotl.SPECIES:
		var amphibian := Axolotl.new()
		amphibian.birth_point = Valley.AXOLOTLS.get(identity, {}).get("point", Valley.W1_EAST.get_center())
		amphibian.luna_id = ENTITY_ID
		return _track_fauna(amphibian)
	if fairy_realm_enabled and identity == FairyMap.FOX_ID and category == "slime_fox":
		return FairyFox.new()
	if fairy_realm_enabled and identity == FairyMap.CANOPY_RESIDENT and category == "fairy":
		return CanopyResident.new()
	if observation_fixture and identity == LunaDoor.ID and category == "prop":
		return LunaDoor.new()
	if observation_fixture and QuietRegions.FAUNA.has(identity) and category == QuietRegions.FAUNA[identity]["category"]:
		var definition: Dictionary = QuietRegions.FAUNA[identity]
		var region_resident: Fauna
		if category == "frog":
			var frog := SquareFrog.new()
			frog.bank_point = definition["walk"]
			frog.listener_id = ENTITY_ID
			region_resident = frog
		else:
			region_resident = Fauna.new()
		region_resident.birth_point = definition["point"]
		return _track_fauna(region_resident)
	if Meadows.QUIET_FAUNA.has(identity) and category == Meadows.QUIET_FAUNA[identity]["category"]:
		var resident := Fauna.new()
		resident.birth_point = Meadows.QUIET_FAUNA[identity]["point"]
		return _track_fauna(resident)
	if observation_fixture and Life.FAUNA.has(identity) and category == Life.FAUNA_CATEGORY[identity]:
		var animal := Fauna.new()
		animal.birth_point = Life.FAUNA[identity]
		return _track_fauna(animal)
	if observation_fixture and ecology_fixture and identity == MIRROR_SNAIL and category == "mirror_snail":
		var snail := Fauna.new()
		snail.birth_point = MIRROR_BIRTH
		return _track_fauna(snail)
	if (identity == Meadows.FOX_ID and category == "fox") or (identity == Meadows.TROLLIK_ID and category == "trollik"):
		var animal := Fauna.new()
		animal.birth_point = FOX_START if identity == Meadows.FOX_ID else TROLLIK_START
		return _track_fauna(animal)
	if observation_fixture:
		# The original F1 animals are ordinary natural fauna. Only Leia herself
		# stays a protected story character; no replacement bodies are spawned.
		for definition in FRIEND_EXTRA:
			if identity == definition["id"] and category == definition["category"] and category in HeroProfile.ANIMALS:
				var animal := Fauna.new()
				animal.birth_point = definition["point"]
				return _track_fauna(animal)
	return super._create_entity_body(identity, category)


func _track_fauna(body: Fauna) -> Fauna:
	body.respawned.connect(fauna_respawned.emit)
	body.death_started.connect(fauna_death_started.emit)
	return body


func get_natural_fauna(identity: String) -> Fauna:
	if identity == WaterfallGuardian.ID:
		return null # A guardian fight is self-defense, not an ecology episode.
	return entities.get_entity(identity) as Fauna


func request_wand_parameter_edit(target_id: String, parameter_id: String, value: Variant) -> bool:
	if phantom_active():
		return false
	if target_id in [WandPair.ORIGINAL, WandPair.DUPLICATE]:
		return _edit_other_wand(target_id, parameter_id, value)
	if target_id == Administrator.ID and access.wand_mode != AccessState.DEVELOPER:
		return false
	if target_id == Backpack.CAPACITY_ID:
		return is_instance_valid(_debug_editor) and _backpack_edit_permission() \
			and parameter_id == "SLOT_CAPACITY" and value is int and backpack.set_capacity(value)
	var slot := _backpack_slot_id(target_id)
	if slot >= 0:
		return slot == _backpack_editor_slot and is_instance_valid(_debug_editor) and _backpack_edit_permission() \
			and parameter_id == "COLLISION" and value is bool and backpack.set_solid(slot, value)
	if target_id == CAMERA_TARGET_ID:
		return is_instance_valid(_debug_editor) and parameter_id == "FOLLOW_TARGET" and _set_camera_target(value)
	if target_id == PORTAL_SETTINGS_ID:
		return _edit_portal_setting(parameter_id, value)
	if target_id == SELF_TARGET_ID:
		return is_instance_valid(_debug_editor) and _edit_active_luna(parameter_id, value)
	if target_id == CURSOR_ID:
		if not is_instance_valid(_debug_editor) or not _cursor_rights() or parameter_id not in CURSOR_FIELDS or not value is bool:
			return false
		_cursor_flags[parameter_id] = value
		return true
	if forest_dream_active():
		return false
	return super.request_wand_parameter_edit(target_id, parameter_id, value)


func _configure_plank_marker(plank: EntityBody) -> void:
	var edge := Meadows.PLANK_SIZE / 2.0
	plank._marker.polygon = PackedVector2Array([
		# Reversible branch silhouette for graybox, not the final mossy sprite.
		Vector2(-edge.x, -edge.y * 0.8), Vector2(-edge.x * 0.35, -edge.y),
		Vector2(edge.x * 0.15, -edge.y * 0.85), Vector2(edge.x * 0.65, -edge.y),
		Vector2(edge.x, -edge.y * 0.85), Vector2(edge.x, edge.y * 0.9),
		Vector2(edge.x * 0.15, edge.y), Vector2(-edge.x * 0.4, edge.y * 0.85),
		Vector2(-edge.x, edge.y),
	])
	actor.z_index = 1


func _configure_body(body: ElevationBody, entity_id: String) -> void:
	super._configure_body(body, entity_id)
	body.emergency_anchor = Vector3(SPAWN.x, SPAWN.y, 0.0)
	if waterfall_guardian_enabled and entity_id == WaterfallGuardian.ID:
		body.emergency_anchor = Vector3(WaterfallGuardian.DEN.x, WaterfallGuardian.DEN.y, 0.0)
	if waterfall_guardian_enabled and entity_id == WaterfallGuardian.COMPASS_ID:
		body.emergency_anchor = Vector3(WaterfallGuardian.NICHE_SHELF.x, WaterfallGuardian.NICHE_SHELF.y, WaterfallGuardian.COMPASS_HEIGHT)
	if fairy_realm_enabled and entity_id == FairyMap.FOX_ID:
		body.emergency_anchor = Vector3(FairyMap.FOX_LATE.x, FairyMap.FOX_LATE.y, 0.0)


func set_home_active(active: bool) -> void:
	if is_instance_valid(_window_frame):
		_window_frame.visible = active
	if not active:
		_reset_window_frame()
		if is_instance_valid(_profile_panel):
			_profile_panel.hide()
	if not active and ancient_console != null:
		ancient_console.close()
	if not active and is_instance_valid(_yuki_panel):
		_yuki_panel.hide()
	if not active and is_instance_valid(_ori_panel):
		_ori_panel.hide()
	if not active and is_instance_valid(_city_tool_panel):
		_city_tool_panel.hide()
	if not active and is_instance_valid(_evening_panel):
		_evening_panel.hide()
	if not active and is_instance_valid(_tamagotchi_panel):
		_tamagotchi_panel.hide()
	if not active:
		_selecting_world_pet = false
		_cancel_cursor_drag()
		_world_map.hide()
		_stop_songbird()
	process_mode = Node.PROCESS_MODE_PAUSABLE if active else Node.PROCESS_MODE_DISABLED
	visible = active
	$Interface.visible = active
	_camera.enabled = active
	if not active:
		sprint_requested = false
		_sprint_exhausted = false
		for body in actor.map_travelers():
			if body is EntityBody:
				body.sprinting = false
			body.environmental_wind = Vector3.ZERO
			body.world_gravity_multiplier = 1.0
			body.world_motion_scale = 1.0
	if active:
		_update_local_camera()
		_camera.make_current()
		_camera.reset_smoothing()


func can_return_traveler(point: Vector2, height: float) -> bool:
	return actor.motion._has_support(point, height, _decks, true) \
		and ElevationBody.clears_walls(point, height, actor.foot_radius(), _walls)


# Only implemented ordinary locations have authored landing candidates.
# No address catalogue is exposed to the player, and a Feature ID is not a destination.
func _ordinary_arrival_points(address: String) -> Array[Vector2]:
	match address:
		Edge.ID:
			if observation_fixture:
				return [Edge.ENTRY, Edge.FALL_ENTRY]
		Mountain.MOUNTAIN:
			if observation_fixture:
				return [Mountain.ENTRY, Vector2(1590, 1460)]
		Mountain.UPDRAFT:
			if observation_fixture:
				return [Vector2(1500, 1600)]
		Mountain.SKY:
			if observation_fixture:
				return [Vector2(1840, 1780)]
		Mountain.ORACLE:
			if observation_fixture:
				return [Vector2(2050, 1660)]
		City.CITY_ID:
			if observation_fixture:
				return [City.ARRIVAL, Vector2(4590, 410)]
		City.CAFE_ID:
			if observation_fixture:
				return [Vector2(5590, 390), Vector2(5650, 375)]
		City.HOME_ID:
			if observation_fixture:
				return [Vector2(5930, 390), Vector2(5990, 375)]
		ISLAND_ID:
			return [SPAWN, Vector2(410, 374)]
		Meadows.LOCATION_ID:
			return [Vector2(1285, 375), Vector2(1320, 375)]
		ForestBank.LOCATION_ID:
			if observation_fixture:
				return [Vector2(1950, 52), Vector2(2010, 90)]
		AncientConsole.LOCATION_ID:
			if ancient_console_enabled:
				return [AncientConsole.RETURN_POINT, Vector2(2350, 110)]
		Valley.LOCATION_ID:
			if observation_fixture:
				return [Vector2(2135, 300), Vector2(2210, 305)]
		Lake.LOCATION_ID:
			return [Lake.SHORE, Vector2(2360, 435)]
		Valley.CRYSTAL_ID:
			if observation_fixture:
				return [Valley.W7_ENTRY, Vector2(3000, 420)]
		Coast.LOCATION_ID:
			if observation_fixture:
				return [Coast.ENTRY, Coast.BEACH_ENTRY]
		Coast.GROTTO_ID:
			if observation_fixture:
				return [Coast.GROTTO_ENTRY]
	return []


# Physical placement uses the same XY footprint and vertical body intervals
# for travel, inventory, cursor placement and autonomous return. A stowed
# body has no physical occupancy; visibility alone does not remove a body.
func _placement_overlaps(body: ElevationBody, point: Vector2, height: float, other: EntityBody, size_ratio: float = 1.0) -> bool:
	if other == null or other == body or other.stowed:
		return false
	var other_height: float = other.motion.elevation
	if height >= other_height + other.body_height() or other_height >= height + body.body_height() * size_ratio:
		return false
	return point.distance_to(other.position) < other.foot_radius() + body.foot_radius() * size_ratio


func _ordinary_arrival_is_safe(address: String, point: Vector2, height: float = 0.0) -> bool:
	if _entity_location(point) != address or not can_return_traveler(point, height) or not actor._is_dry(point, height):
		return false
	var travelers := actor.map_travelers()
	for identity in entities.list_ids():
		var other := entities.get_entity(identity) as EntityBody
		if other == null or other.stowed or other in travelers:
			continue
		for body in travelers:
			var feet: float = height if body == actor else height + actor._attachment_height(body._carried)
			if _placement_overlaps(body, point, feet, other):
				return false
	if actor.has_passenger():
		var rider := actor._rider
		var feet: float = height + actor._attachment_height(rider._carried)
		if not rider.fits_walls_at(point, feet, rider.foot_radius()):
			return false
	return true


func teleport_known_location(address: String) -> bool:
	if not at_ancient_console() or access.wand_mode == AccessState.ORDINARY:
		return false
	if forest_depths != null and address == ForestDepths.ID:
		return forest_depths.enter_awake()
	for point in _ordinary_arrival_points(address):
		if not _ordinary_arrival_is_safe(address, point):
			continue
		_move_home_travelers(point, address)
		return true
	return false


func _move_home_travelers(point: Vector2, address: String, height: float = 0.0) -> void:
	if meadow_well != null:
		meadow_well.on_travel(point, address)
	if spatial_shift != null and _phase_scene(actor.position) != _phase_scene(point):
		for traveler in actor.map_travelers():
			_phase_history.forget(traveler.entity_id)
	actor.finish_sink()
	actor.position = point
	actor.motion.reset_on_surface(point, height)
	actor.direction = Vector2.ZERO
	actor.velocity = Vector2.ZERO
	actor._impulse_velocity = Vector2.ZERO
	actor.thrust_requested = false
	actor.swim_intent = 0.0
	actor._update_rider_position()
	for body in actor.map_travelers():
		(body as EntityBody).location_id = address
		body._sync_projection()
	_update_local_camera()
	_camera.reset_smoothing()
	_update_world_light()


func return_traveler(point: Vector2, height: float) -> void:
	if meadow_well != null:
		meadow_well.on_travel(point, _entity_location(point))
	for body in actor.map_travelers():
		_phase_history.forget(body.entity_id)
		body.surfaces = _surfaces
		body.walls = _walls
		body.water_volumes = _water_volumes
		body.reparent_for_map(self)
		body.show()
		(body as EntityBody).location_id = _entity_location(point)
	actor.position = point
	actor.motion.reset_on_surface(point, height)
	actor.emergency_anchor = Vector3(SPAWN.x, SPAWN.y, 0.0)
	actor.gravity_scale = actor.get_parameter("gravity_scale")
	actor.direction = Vector2.ZERO
	actor.velocity = Vector2.ZERO
	actor._impulse_velocity = Vector2.ZERO
	actor._sync_projection()
	actor._update_rider_position()
	_connect_bridge_body()
	set_home_active(true)


func _connect_bridge_body() -> void:
	var yeti := entities.get_entity(BRIDGE_YETI_ID) as EntityBody
	yeti.set_body_obstacle(true)
	(actor as EntityBody).step_obstacle = yeti
	var giant := entities.get_entity(AM.GIANT) as EntityBody
	if giant != null:
		giant.set_body_obstacle(true)
	(actor as EntityBody).secondary_step_obstacle = giant


func forest_dream_active() -> bool:
	return forest_depths != null and forest_depths.asleep and ForestDepths.is_dream(actor.position)


func _world_motion_scale() -> float:
	return WORLD_HASTE_FACTOR if _world_haste.remaining > 0.0 else 1.0


func _update_garden(bodies: Array[String], healing_ticks: int) -> void:
	if garden == null:
		return
	var active := garden.time.remaining > 0.0
	var room := _phase_scene(garden.center) if active else ""
	for identity in bodies:
		var body := entities.get_entity(identity) as EntityBody
		body.garden_calm = false
		if not active or not body.get_parameter("alive") or not body.visible \
				or absf(body.motion.elevation - garden.height) > AlchemyGarden.HEIGHT \
				or body.position.distance_squared_to(garden.center) > AlchemyGarden.RADIUS * AlchemyGarden.RADIUS \
				or _phase_scene(body.position) != room:
			continue
		if body != actor and not (body is Fauna or body.supports_alchemy_disposition()):
			continue
		var from := Vector3(garden.center.x, garden.center.y, garden.height + 8.0)
		var to := Vector3(body.position.x, body.position.y, body.motion.elevation + 8.0)
		if EntityBody.segment_clears_walls(from, to, _walls):
			body.garden_calm = true
			if healing_ticks > 0:
				body.heal_body(healing_ticks * 2)


func _root_nearby(center: Vector2, height: float, duration: float) -> void:
	var room := _phase_scene(center)
	for identity in entities.list_ids():
		var body := entities.get_entity(identity) as EntityBody
		if not AlchemyGust.eligible(body) or not body.motion.grounded or absf(body.motion.elevation - height) > 12.0 \
				or center.distance_squared_to(body.position) > 72.0 * 72.0 or _phase_scene(body.position) != room:
			continue
		if EntityBody.segment_clears_walls(Vector3(center.x, center.y, height + 6.0),
				Vector3(body.position.x, body.position.y, body.motion.elevation + 6.0), _walls):
			body.root_remaining = maxf(body.root_remaining, duration)


func _pull_magnetic_neighbors(source: EntityBody, bodies: Array[String], delta: float) -> void:
	if delta <= 0.0 or source.is_attached():
		return
	var room := _phase_scene(source.position)
	var center := Vector3(source.position.x, source.position.y, source.motion.elevation + source.body_height() * 0.5)
	for identity in bodies:
		var body := entities.get_entity(identity) as EntityBody
		if body == source or not AlchemyGust.eligible(body) or body.root_remaining > 0.0:
			continue
		var offset := source.position - body.position
		var distance := offset.length()
		if distance <= body.foot_radius() + source.foot_radius() + 8.0 or distance > 150.0 \
				or absf(body.motion.elevation - source.motion.elevation) > 28.0 \
				or _phase_scene(body.position) != room:
			continue
		var target := Vector3(body.position.x, body.position.y, body.motion.elevation + body.body_height() * 0.5)
		if not EntityBody.segment_clears_walls(center, target, _walls):
			continue
		var heading := offset / distance
		var speed_along_pull := body._impulse_velocity.dot(heading)
		var force := minf(180.0 * delta, maxf(0.0, 115.0 - speed_along_pull) * body._total_mass())
		if force > 0.0:
			body.apply_impulse(heading * force)


func _update_angel_attraction(bodies: Array[String], sources: Array[EntityBody]) -> void:
	for identity in bodies:
		var body := entities.get_entity(identity) as EntityBody
		body.angel_source = null
		if sources.is_empty() or not body.supports_alchemy_disposition():
			continue
		var best := EntityBody.ALCHEMY_DISPOSITION_RANGE ** 2
		for source in sources:
			var distance := body.position.distance_squared_to(source.position)
			if distance >= best or not body._can_sense_social_target(source) \
					or _phase_scene(body.position) != _phase_scene(source.position):
				continue
			best = distance
			body.angel_source = source


func _physics_process(delta: float) -> void:
	_tick_portal_journey(delta)
	var simulating := not is_instance_valid(_debug_editor)
	if simulating:
		_world_haste.tick(delta)
	var world_rate := _world_motion_scale()
	var world_delta := delta * world_rate
	var personal_delta := world_clock.sim_delta(delta) if simulating else 0.0
	var effect_delta := personal_delta * world_rate
	_tick_tamagotchi_care(delta if personal_delta > 0.0 else 0.0)
	if is_instance_valid(_flask_portion):
		_flask_portion.world_motion_scale = world_rate
	if is_instance_valid(_wand_shot):
		_wand_shot.world_motion_scale = world_rate
	wand_magic.tick(personal_delta)
	if wand_spatial != null:
		wand_spatial.tick(personal_delta)
	if mist != null:
		mist.tick(effect_delta)
	if keyboard and _flask_hold >= 0.0:
		if Input.is_physical_key_pressed(KEY_E) and _can_use_flask():
			_flask_hold += delta
			if _flask_hold >= FLASK_AIM_SECONDS:
				queue_redraw()
		else:
			_flask_hold = -1.0
			queue_redraw()
	var sample_positions := spatial_shift != null and _phase_history.advance(personal_delta)
	var bodies := entities.list_ids().filter(func(identity): return not (entities.get_entity(identity) as EntityBody).stowed)
	var angel_sources: Array[EntityBody] = []
	var magnet_sources: Array[EntityBody] = []
	var workshop_active := observation_fixture and effect_delta > 0.0 and Edge.D8.has_point(actor.position)
	var portable_pair := effect_delta > 0.0 and _portal_journey.stage == PortalJourney.Stage.IDLE \
		and edge.portal_a.size() == 2 and edge.portal_b.size() == 2
	var portal_a := Vector2(edge.portal_a[0], edge.portal_a[1]) if portable_pair else Vector2.INF
	var portal_b := Vector2(edge.portal_b[0], edge.portal_b[1]) if portable_pair else Vector2.INF
	if alchemy_supports != null:
		alchemy_supports.tick(effect_delta, bodies)
	if alchemy_vortex != null:
		alchemy_vortex.tick(effect_delta, bodies)
	for identity in bodies:
		var body := entities.get_entity(identity) as EntityBody
		if body.vortex_captured or body in _portal_travelers:
			# An unavailable body has no grounded position in the active world.
			# Record the missing second instead of extending its last valid sample.
			if sample_positions:
				_phase_history.observe(identity, body.get_instance_id(), _phase_scene(body.position), Vector3.INF)
			continue
		var address := _entity_location(body.position)
		if spatial_shift != null and address != body.location_id:
			_phase_history.forget(identity)
		body.location_id = address
		if sample_positions:
			var point := Vector3.INF
			if body.motion.grounded and body.get_parameter("alive") and SpatialShift.accepts(body):
				point = Vector3(body.position.x, body.position.y, body.motion.elevation)
			_phase_history.observe(identity, body.get_instance_id(), _phase_scene(body.position), point)
		body.luna_obscured = mist != null and mist.obscures(body, actor)
		body.world_motion_scale = 1.0 if body == actor else world_rate
		var body_clock := personal_delta if body == actor else effect_delta
		var body_delta := body_clock * body.local_time_scale()
		if body.magic_stasis_remaining > 0.0:
			continue
		var used_portable := portable_pair and _tick_portable_portal_body(body, portal_a, portal_b)
		if not used_portable and workshop_active and Edge.D8.has_point(body.position):
			_tick_stationary_portal(body, delta)
		if not body.thermal_state.is_empty():
			Thermal.tick_body(body, body_delta)
		if electro != null and not body.electric_charge.is_empty():
			electro.tick_body(body, body_delta)
		if body.life_suspended_remaining > 0.0:
			body.tick_life_suspension(body_delta)
		body.tick_body_potions(body_delta)
		if body.magnet_remaining > 0.0:
			magnet_sources.append(body)
		if body.angel_remaining > 0.0:
			angel_sources.append(body)
		body.tick_tempo(body_clock)
		if keyboard and body.has_potion_flight() and body.accepts_player_input():
			body.thrust_requested = false
		if body.consumable_glow_remaining > 0.0:
			body.consumable_glow_remaining = maxf(0.0, body.consumable_glow_remaining - body_delta)
	for source in magnet_sources:
		_pull_magnetic_neighbors(source, bodies, effect_delta)
	_update_angel_attraction(bodies, angel_sources)
	if garden != null:
		_update_garden(bodies, garden.tick(effect_delta))
	if electro != null:
		electro.tick(effect_delta)
	if gust != null:
		gust.tick(effect_delta)
	if sample_positions:
		_phase_history.keep_live(bodies)
	if spatial_shift != null:
		spatial_shift.tick(effect_delta)
	if keyboard:
		_apply_keyboard_input()
		if not forest_dream_active():
			tick_wand_self_hack(delta, Input.is_physical_key_pressed(KEY_TAB))
	_tick_player_effort(personal_delta)
	if not actor.direction.is_zero_approx():
		crystal_observer.facing = actor.direction.normalized()
	_sync_crystal_observation()
	_sync_w8()
	if forest_underside != null:
		forest_underside.sync()
	if coast_underside != null:
		coast_underside.tick(effect_delta)
	if mountain_h7 != null:
		mountain_h7.sync()
	if luma_underside != null:
		luma_underside.sync()
	if fairy_realm != null:
		fairy_realm.tick(effect_delta)
	if meadow_well != null and _portal_journey.stage == PortalJourney.Stage.IDLE and not is_inside_backpack():
		meadow_well.tick(personal_delta)
	if forest_depths != null:
		forest_depths.tick(effect_delta, _tower_field_note_visible() and not forest_dream_active())
	if waterfall_guardian != null:
		waterfall_guardian.tick(effect_delta)
	if simulating:
		world_clock.advance(world_delta)
		donut_refill = maxf(0.0, donut_refill - world_delta)
		_ice_duration.tick(effect_delta)
		_alchemy_glow.tick(personal_delta * actor.local_time_scale())
		_tick_bubble(personal_delta * actor.local_time_scale())
		_tick_duplicate(effect_delta)
		_tick_lake(effect_delta)
		_tick_shell_collection()
		_lab_ice.tick(effect_delta)
		_tick_mia()
		_tick_oni()
		_tick_city()
		if _city_infrastructure != null:
			_city_infrastructure.tick(effect_delta)
		_tick_yuki(effect_delta)
		_tick_ori()
		_tick_ori_helper()
		_tick_city_friend_schedules()
		_tick_cafe_bread()
		_tick_oracle_route()
		_tick_highland_ray()
		_tick_leia()
		_sync_leia_pose()
		_tick_antimemetic(effect_delta)
		_sync_highland_forces()
		_tick_edge(world_delta, delta)
		_tick_anomalies(effect_delta)
		_tick_local_time(delta)
		if _mountain_echo > 0.0:
			_mountain_echo = maxf(0.0, _mountain_echo - world_delta)
			queue_redraw()
		_tick_cafe(delta)
		_observe_city_tools()
		_tick_stamps(effect_delta)
		_tick_music(effect_delta)
		_tick_songbird(effect_delta)
		_tick_axolotls(effect_delta)
		_tick_coastal_shell_interest()
		_tick_coastal_turtle_interest()
		_tick_fox_procession()
		_tick_profile_attraction()
		_update_yeti_route()
		_refresh_plank_surface()
	if observation_fixture:
		# Both reactions share a single typed snapshot of the real sources.
		var lights := _active_local_lights()
		_update_alchemy_light(lights)
		if simulating:
			_remember_mia_cave_experience()
		_tick_soot_colony(personal_delta, lights)
	else:
		_update_alchemy_light()
	_refresh_eternia_maps()
	if _alchemy_panel != null and _alchemy_panel.visible and not _at_alchemy_station() and flask_state == 0:
		_alchemy_panel.hide()
	var at_bank := _at_forest_bank()
	if _was_at_bank and not at_bank:
		forest_bank_left.emit()
	_was_at_bank = at_bank
	_update_local_camera()
	_sync_mountain_bridge()
	var find_visibility := Vector2i(
		int(actor.motion.elevation >= SecretFinds.GRAVITY_HEIGHT and actor.position.distance_to(SecretFinds.GRAVITY_POINT) < 75.0),
		int(actor.motion.elevation >= SecretFinds.FLUTE_HEIGHT and actor.position.distance_to(SecretFinds.FLUTE_POINT) < 75.0))
	if find_visibility != _secret_find_visibility:
		_secret_find_visibility = find_visibility
		queue_redraw()
	var address := _entity_location(actor.position)
	var sleeping := forest_dream_active()
	$Interface/Controls.visible = not sleeping
	$Interface/ProfilePortrait.visible = not sleeping
	$Interface/Resources.visible = not sleeping
	$Interface/Resources.text = "Здоровье %d  ·  Мана %d  ·  Выносливость %d" % [actor.get_parameter("health"), floori(player_mana), floori(player_stamina)]
	$Interface/SaveNotice.visible = not sleeping
	_refresh_wand_hud()
	if sleeping:
		_status.text = forest_depths.address_glimpse()
		var sleep_action := _nearby_action()
		_prompt.text = "" if sleep_action.is_empty() else "E  " + sleep_action
		return
	var area: String = AREA_LABELS.get(address, "Этерния")
	var local_phase: int = coast_house_phase if _entity_location(actor.position) == Coast.HOUSE_ID else world_clock.phase()
	_world_light.color = PHASE_TINTS[local_phase]
	var wand := "Обычная палочка" if access.wand_mode == AccessState.ORDINARY else access.wand_mode
	_status.text = "%s  ·  %s  ·  %s" % [area, PHASE_LABELS[local_phase], wand]
	if has_donut:
		_status.text += "  ·  Пончик"
	if freeze_selected and not observation_fixture:
		_status.text += "  ·  Заморозка"
	if supernova_pressure.is_valid() and float(supernova_pressure.call()) >= 80.0:
		_status.text += "  ·  ▲ Нестабильность"
	if not crystal_observer.luna_eyes_open:
		_status.text += "  ·  Глаза закрыты"
	if _alchemy_bubble.remaining > 0.0:
		_status.text += "  ·  Пузырь %d" % ceili(_alchemy_bubble.remaining)
	if actor.consumable_flight_remaining > 0.0:
		_status.text += "  ·  Полёт %d с" % ceili(actor.consumable_flight_remaining)
	if actor.jet_remaining > 0.0:
		_status.text += "  ·  Тяга %d с" % ceili(actor.jet_remaining)
	if actor.glide_remaining > 0.0:
		_status.text += "  ·  Парение %d с" % ceili(actor.glide_remaining)
	if actor.stone_remaining > 0.0:
		_status.text += "  ·  Камень %d с" % ceili(actor.stone_remaining)
	if actor.sleep_remaining > 0.0:
		_status.text += "  ·  Сон %d с" % ceili(actor.sleep_remaining)
	if actor.titan_remaining > 0.0:
		_status.text += "  ·  Титан %d с" % ceili(actor.titan_remaining)
	if _world_haste.remaining > 0.0:
		_status.text += "  ·  Ускорение мира %d с" % ceili(_world_haste.remaining)
	if actor.tempo_remaining > 0.0:
		var mode := "Ускорение" if actor.tempo_fast else "Замедление"
		_status.text += "  ·  %s %d с" % [mode, ceili(actor.tempo_remaining)]
	if actor.potion_size_remaining > 0.0:
		_status.text += "  ·  Размер %d с" % ceili(actor.potion_size_remaining)
	elif not actor.potion_size_mode.is_empty():
		_status.text += "  ·  Размер восстановится на свободном месте"
	if flute_owned:
		_status.text += "  ·  V: свирель"
	if social.prism_owned:
		_status.text += "  ·  P: Призма" + (" ✓" if prism_active else "")
	if music_focus:
		_status.text += "  ·  " + Music.arrows(music.phrase) + "  Enter"
	if hourglass_owned:
		_status.text += "  ·  H " + world_clock.mode
	if flask_state > 0:
		_status.text += "  ·  Enter: склянка"
	if yuki.ownership > 0:
		_status.text += "  ·  J: ноутбук"
	if ori.ownership > 0:
		_status.text += "  ·  K: Каталог, L: повтор"
	if tamagotchi_owned:
		_status.text += "  ·  Z: Покебол"
	if antimemetic.stage > 0:
		_status.text += "  ·  F3: Фонарь" + (" ✓" if antimemetic.active else "")
	if not actor.electric_charge.is_empty():
		_status.text += "  ·  Разряд %d с" % ceili(actor.electric_charge["remaining"])
	match actor.thermal_state.get("mode", ""):
		"frozen": _status.text += "  ·  Во льду %d с" % ceili(actor.thermal_state["remaining"])
		"chill": _status.text += "  ·  Озноб %d с" % ceili(actor.thermal_state["remaining"])
	_status.text += "  ·  F1: " + game_mode
	if highland.camera_owned:
		_status.text += "  ·  F4: " + highland.camera_mode
	if highland.compass_owned:
		_status.text += "  ·  F6: g ×%.2f" % Mountain.STRENGTHS[highland.gravity_index]
	if restriction_text.is_valid():
		_status.text += restriction_text.call()
	var action := _nearby_action()
	_prompt.text = "" if action.is_empty() or is_instance_valid(_debug_editor) \
		or (ancient_console != null and ancient_console.is_open()) else "E  " + action
	if _consumable_editor != null and _consumable_editor.visible:
		_prompt.text = ""
	elif _flask_hold >= FLASK_AIM_SECONDS:
		_prompt.text = "Отпустить E · бросить"
	elif phantom_active():
		_prompt.text = "Фантом · Esc — вернуться к телу"
	elif action.is_empty() and observation_fixture and _active_city_tool == "wand" and projection.carried \
			and not is_instance_valid(_debug_editor) and not _cursor_modal_open() and not _world_map.visible:
		_prompt.text = "E — применить" if wand_magic.selected >= 0 else ""


func _room_bounds_at(point: Vector2) -> Rect2:
	if _room_view != null:
		for candidate in [City.CAFE, City.ROOM, City.WORKSHOP, City.SHOP, RuneRoom.KEY_ROOM, FairyBranch.ROOM, SootHouse.ROOM]:
			if candidate.has_point(point):
				return candidate
	if music_pavilion != null and MusicPavilion.ROOM.has_point(point):
		return MusicPavilion.ROOM
	return fairy_realm.view_bounds(point) if fairy_realm != null else Rect2()


func _phase_scene(point: Vector2) -> String:
	var address := _entity_location(point)
	if observation_fixture and SootHouse.ROOM.has_point(point):
		# The room grew northward, but the saved scene identity did not change.
		return "%s:%s" % [address, SootHouse.PREVIOUS_ROOM.position]
	if observation_fixture and CoastUnderside.INSIDE.has_point(point):
		return "%s/%s" % [address, CoastUnderside.DOOR["feature_id"]]
	if observation_fixture and LumaUnderside.beyond_threshold(point):
		return "%s/%s" % [address, LumaUnderside.DOOR["feature_id"]]
	if observation_fixture and MountainH7.beyond_threshold(point):
		return "%s/%s" % [address, MountainH7.DOOR["feature_id"]]
	var room := _room_bounds_at(point)
	return "%s:%s" % [address, room.position] if room.has_area() else address


func _update_local_camera() -> void:
	_sync_c6_facade()
	_sync_local_clues()
	var focus := _camera_subject() if highland.camera_mode == "FOLLOW" else actor
	_return_control.visible = active_luna_body() == null
	var room := _room_bounds_at(focus.position)
	var changed_room := _room_view != null and room != _room_view.bounds
	if room.has_area():
		if changed_room and not _room_view.bounds.has_area():
			_outdoor_camera_zoom = _camera.zoom
		_camera.position = room.get_center()
		_camera.zoom = Vector2(1.4, 1.4) if room == SootHouse.ROOM else Vector2(2.25, 2.25)
	elif highland.camera_mode == "LOCKED" and highland.camera_owned:
		_camera.position = highland.camera_lock
		if changed_room:
			_camera.zoom = _outdoor_camera_zoom
	else:
		_camera.position = wand_spatial.phantom_position if phantom_active() else focus.position
		_camera.zoom = Vector2(1.25, 1.25)
	if changed_room:
		_room_view.set_room(room)
		_camera.reset_smoothing()
		_camera.force_update_scroll()


func apply_player_input(movement: Vector2, jump_requested: bool = false) -> void:
	if phantom_active():
		wand_spatial.move_phantom(movement)
		super.apply_player_input(Vector2.ZERO)
		return
	var grounded: bool = is_instance_valid(actor) and actor.motion.grounded
	super.apply_player_input(movement, jump_requested)
	if jump_requested and grounded and meadow_well != null and not actor.motion.grounded and actor.motion.vertical_speed > 0.0:
		meadow_well.note_jump()


func _apply_keyboard_input() -> void:
	sprint_requested = false
	if phantom_active():
		var movement := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
		movement.x += float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
		movement.y += float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W))
		apply_player_input(movement)
		return
	if _world_map.visible or _portal_journey.stage != PortalJourney.Stage.IDLE:
		apply_player_input(Vector2.ZERO)
		return
	if _consumable_editor != null and _consumable_editor.visible:
		if (_consumable_target.is_empty() and not _can_edit_flask_program()) \
				or (not _consumable_target.is_empty() and _editable_food(_consumable_target) == null):
			_consumable_editor.hide()
		apply_player_input(Vector2.ZERO)
		return
	if is_instance_valid(_profile_panel) and _profile_panel.visible:
		if not _profile_edit_allowed(_profile_direct_mode):
			_profile_panel.hide()
		apply_player_input(Vector2.ZERO)
		return
	if is_instance_valid(_frame_panel) and _frame_panel.visible:
		apply_player_input(Vector2.ZERO)
		return
	if _selecting_world_pet or (is_instance_valid(_tamagotchi_panel) and _tamagotchi_panel.visible) \
			or (is_instance_valid(_leia_capsule_panel) and _leia_capsule_panel.visible):
		apply_player_input(Vector2.ZERO)
		return
	if is_instance_valid(_evening_panel) and _evening_panel.visible:
		apply_player_input(Vector2.ZERO)
		return
	if is_instance_valid(_city_tool_panel) and _city_tool_panel.visible:
		apply_player_input(Vector2.ZERO)
		return
	if (is_instance_valid(_yuki_panel) and _yuki_panel.visible) or (is_instance_valid(_ori_panel) and _ori_panel.visible):
		apply_player_input(Vector2.ZERO)
		return
	if music_focus:
		apply_player_input(Vector2.ZERO)
		return
	if _alchemy_panel != null and _alchemy_panel.visible:
		apply_player_input(Vector2.ZERO)
		return
	if ancient_console != null and ancient_console.is_open():
		if at_ancient_console():
			apply_player_input(Vector2.ZERO)
			return
		ancient_console.close()
	super._apply_keyboard_input()
	sprint_requested = Input.is_physical_key_pressed(KEY_SHIFT)
	for identity in entities.list_ids():
		var body := entities.get_entity(identity) as EntityBody
		if body.accepts_player_input():
			body.swim_intent = float(Input.is_physical_key_pressed(KEY_SPACE)) - float(Input.is_physical_key_pressed(KEY_SHIFT))
			if body.has_potion_flight():
				body.thrust_requested = body.swim_intent > 0.0 and not forest_dream_active()


func _update_world_light(_minute: int = 0) -> void:
	if _coast_tide != null:
		_coast_tide.surface = Coast.tide_height(world_clock.minute_of_day())
	if _pool_water != null:
		_pool_water.surface = Coast.tide_height(world_clock.minute_of_day()) * 8.0 / 30.0
	if _coast_wash != null:
		_coast_wash.surface = Coast.tide_height(world_clock.minute_of_day()) * 5.0 / 30.0
	var phase: int = world_clock.phase()
	if observation_fixture and is_instance_valid(actor) and Coast.HOUSE_ROOM.has_point(actor.position):
		phase = coast_house_phase
	_world_light.color = PHASE_TINTS[phase]
	queue_redraw()


func _tower_field_note_visible() -> bool:
	return observation_fixture and social.prism_owned and prism_active and crystal_observer.luna_eyes_open


func _tower_field_note_near() -> bool:
	return _tower_field_note_visible() and actor.motion.grounded and not actor.is_attached() and not actor.has_passenger() and _entity_location(actor.position) == Valley.TOWER_ID and _within_reach(Valley.TOWER_UPPER_VIEW, 18.0)


func _tower_action() -> String:
	if not observation_fixture or not actor.motion.grounded or actor.is_attached():
		return ""
	if _entity_location(actor.position) == Valley.TOWER_ID:
		if _within_reach(Valley.TOWER_ENTRY):
			return "Выйти из Башни"
		if _tower_field_note_near():
			return "Рассмотреть чертежи Башни"
	elif Valley.W3_SITE.has_point(actor.position) and _within_reach(Valley.W3_VIEW) \
			and world_clock.phase() == WorldClock.Phase.EVENING:
		return "Войти в Башню"
	return ""


func _use_tower_door(entering: bool) -> bool:
	if entering and world_clock.phase() != WorldClock.Phase.EVENING:
		return false
	var point := Valley.TOWER_ENTRY if entering else Valley.W3_VIEW
	var address := Valley.TOWER_ID if entering else Valley.LOCATION_ID
	if not _ordinary_arrival_is_safe(address, point):
		return false
	_move_home_travelers(point, address)
	return true


func _coast_house_action() -> String:
	if not observation_fixture or not actor.motion.grounded or actor.is_attached():
		return ""
	var inside := Coast.HOUSE_ROOM.has_point(actor.position)
	if inside:
		if _within_reach(Coast.DIAL_INSIDE):
			return "Повернуть циферблат"
		if _within_reach(Coast.HOUSE_INSIDE):
			return "Выйти из дома"
	elif Coast.HOUSE_VERANDA.has_point(actor.position):
		if _within_reach(Coast.DIAL_OUTSIDE):
			return "Повернуть циферблат"
		if _within_reach(Coast.HOUSE_OUTSIDE):
			return "Войти в дом" if coast_house_phase == world_clock.phase() else ""
		if crystal_observer.luna_eyes_open and _within_reach(Coast.WINDOW_NOTE):
			return "Прочитать записку у окна"
	return ""


func _use_coast_house_door(entering: bool) -> bool:
	if entering and coast_house_phase != world_clock.phase():
		return false
	var point := Coast.HOUSE_INSIDE if entering else Coast.HOUSE_OUTSIDE
	var address := Coast.HOUSE_ID if entering else Coast.LOCATION_ID
	if not _ordinary_arrival_is_safe(address, point):
		return false
	_move_home_travelers(point, address)
	return true


func _update_yeti_route() -> void:
	var yeti := entities.get_entity(BRIDGE_YETI_ID) as EntityBody
	yeti.autonomous_destination = Vector2.INF
	if retreat_step < 0 or retreat_step >= YETI_RETREAT.size() or yeti.get_parameter("behavior_mode") != "IDLE":
		return
	var goal: Vector2 = YETI_RETREAT[retreat_step]
	if yeti.position.distance_squared_to(goal) <= 4.0:
		retreat_step += 1
		if retreat_step == YETI_RETREAT.size():
			help_completed.emit("START_YETI_DONUT", BRIDGE_YETI_ID)
			return
		goal = YETI_RETREAT[retreat_step]
	yeti.autonomous_destination = goal


func _within_reach(point: Vector2, height: float = 0.0) -> bool:
	var offset := point - actor.position
	return Vector3(offset.x, offset.y, height - actor.motion.elevation).length_squared() <= INTERACT_REACH * INTERACT_REACH


func _tunnel_action() -> String:
	if not observation_fixture or actor.is_attached() or actor.has_passenger():
		return ""
	if Tunnel.WEST.has_point(actor.position) and _within_reach(Tunnel.WEST_EXIT):
		return "К тихому озеру"
	if Tunnel.EAST.has_point(actor.position) and _within_reach(Tunnel.EAST_EXIT):
		return "К Озеру Дубликатов"
	if not actor.can_swim() or actor.motion.elevation > -12.0:
		return ""
	if Valley.ORDINARY_POOL.has_point(actor.position) and _within_reach(Tunnel.W1_MOUTH, -24.0):
		return "Нырнуть в тоннель"
	if Lake.POOL.has_point(actor.position) and _within_reach(Tunnel.W6_MOUTH, -24.0):
		return "Нырнуть в обратный тоннель"
	return ""


func _use_tunnel(point: Vector2, address: String) -> bool:
	if not _ordinary_arrival_is_safe(address, point):
		return false
	_move_home_travelers(point, address)
	return true


func _nearby_action() -> String:
	if phantom_active():
		return ""
	if meadow_well != null and not meadow_well.action().is_empty():
		return meadow_well.action()
	if music_pavilion != null and MusicPavilion.ROOM.has_point(actor.position):
		return music_pavilion.action(actor.position).get("name", "") if actor.motion.grounded and not actor.is_attached() else ""
	if forest_depths != null:
		var local := forest_depths.action(actor.position) if actor.motion.grounded and not actor.is_attached() else ""
		if forest_dream_active() or not local.is_empty():
			return local
	if waterfall_guardian != null and actor.motion.grounded and not actor.is_attached():
		var local := waterfall_guardian.action(actor.position)
		if not local.is_empty():
			return local
	if fairy_realm != null:
		var threshold := fairy_realm.action()
		if not threshold.is_empty():
			return threshold["label"]
	var w8_action := _w8_action()
	if not w8_action.is_empty():
		return w8_action
	if coast_underside != null:
		var cliff_action := coast_underside.action()
		if not cliff_action.is_empty():
			return cliff_action
	if mountain_h7 != null:
		var mountain_door := mountain_h7.action()
		if not mountain_door.is_empty():
			return mountain_door
	if luma_underside != null:
		var foundation_door := luma_underside.action()
		if not foundation_door.is_empty():
			return foundation_door
	var fairy_door := _fairy_door_action()
	if not fairy_door.is_empty():
		return fairy_door
	if _ghost_action():
		return "Сесть на призрачного ската"
	var edge_action := _edge_action()
	if not edge_action.is_empty():
		return edge_action
	var city_door := _city_door_action()
	if not city_door.is_empty():
		return city_door["label"]
	if _can_use_placed_luna_door():
		return "Пройти через Дверь Луны"
	if _octopus_action():
		return "Поговорить с осьминогом"
	if _nearby_food() != null:
		return "Съесть порцию"
	if _soot_note_near():
		return "Прочитать записку"
	var station := _city_station_destination()
	if not station.is_empty():
		return "Рейс в Люму" if station == City.CITY_ID else "Рейс на Большие луга"
	if _mia_at_upper():
		return "Поговорить с Мией"
	if not _ordinary_friend_target().is_empty():
		return "Поговорить"
	if not _friend_invitation_target().is_empty():
		return "Пригласить в кафе"
	var friend_action := _city_friend_action()
	if not friend_action.is_empty():
		return friend_action
	var yuki_action := _yuki_action()
	if not yuki_action.is_empty():
		return yuki_action
	var ori_action := _ori_action()
	if not ori_action.is_empty():
		return ori_action
	if _toffi_shop_chat():
		return "Послушать разговор"
	var highland_action := _highland_action()
	if not highland_action.is_empty():
		return highland_action
	var toffi_action := _toffi_secret_action()
	if not toffi_action.is_empty():
		return toffi_action
	var leia_action := _leia_action()
	if not leia_action.is_empty():
		return leia_action
	var cafe_action := _cafe_action()
	if not cafe_action.is_empty():
		return cafe_action
	var tool := _city_tool_action()
	if not tool.is_empty():
		return "Взять " + TOOL_NAMES[tool]
	var tunnel_action := _tunnel_action()
	if not tunnel_action.is_empty():
		return tunnel_action
	if observation_fixture and not hourglass_owned and actor.motion.grounded \
			and _entity_location(actor.position) == Coast.HOUSE_ID and actor.position.distance_to(Life.HOURGLASS_POINT) <= 20.0:
		return "Взять Песочные часы"
	if _can_take_flute():
		return "Взять свирель"
	if not _oni_site().is_empty():
		return "Посмотреть вместе с Они"
	if _at_alchemy_station():
		return "Алхимическая установка"
	if not _mia_experiment_line().is_empty():
		return "Обсудить опыт с Мией"
	if at_ancient_console():
		return "Осмотреть Древнюю Консоль"
	var tower_action := _tower_action()
	if not tower_action.is_empty():
		return tower_action
	var house_action := _coast_house_action()
	if not house_action.is_empty():
		return house_action
	if access.wand_mode == AccessState.ORDINARY and projection.carried and _within_reach(RIFT_SPOT):
		return "Поднести палочку"
	if wand_pair.duplicate == null and projection.carried and actor.motion.grounded \
			and actor.position.x < Lake.POOL.position.x and _within_reach(Lake.CONTACT):
		return "Коснуться воды палочкой"
	var fridge := entities.get_entity(FRIDGE_ID) as EntityBody
	if not has_donut and donut_refill <= 0.0 and _within_reach(fridge.position, fridge.motion.elevation):
		return "Взять пончик"
	var yeti := entities.get_entity(BRIDGE_YETI_ID) as EntityBody
	if has_donut and not yeti.get_parameter("asleep") and _within_reach(yeti.position, yeti.motion.elevation):
		return "Предложить пончик"
	var plank := entities.get_entity(Meadows.PLANK_ID) as EntityBody
	if actor.has_passenger() and _lake_place_point().is_finite():
		return "Опустить предмет в озеро"
	if plank != null:
		if actor.has_passenger():
			if _plank_placement(plank).is_finite():
				return "Положить ветвь поперёк ручья"
			return "Отпустить"
		if not plank.is_attached() and plank.get_parameter("pickable") \
				and actor.position.distance_squared_to(plank.position) <= ElevationBody.BOARD_RADIUS * ElevationBody.BOARD_RADIUS \
				and absf(actor.motion.elevation - plank.motion.elevation) <= ElevationBody.BOARD_HEIGHT:
			return "Взять ветвь"
	if _at_ordinary_camp():
		return "Отдохнуть до утра" if _rest_until_morning() else "Отдохнуть до ночи"
	if freeze_selected and _can_freeze_creek():
		return "Заморозить воду"
	var bread_action := _cafe_bread_action()
	if not bread_action.is_empty():
		return bread_action
	if _near_city_resident():
		return "Поговорить с прохожим"
	if _near_ori_customer():
		return "Поговорить с посетителем"
	return ""


func _at_ordinary_camp() -> bool:
	if not actor.motion.grounded or actor.is_attached():
		return false
	var reach_squared := CAMP_REACH * CAMP_REACH
	return actor.position.distance_squared_to(Meadows.CAMP_SPOT) <= reach_squared \
		or (forest_depths != null and actor.position.distance_squared_to(ForestDepths.ORDINARY_CAMP) <= reach_squared)


func _rest_until_morning() -> bool:
	return world_clock.phase() in [WorldClock.Phase.EVENING, WorldClock.Phase.NIGHT]


func _plank_placement(plank: EntityBody) -> Vector2:
	if not plank.is_carried() or plank._carrier != actor or not actor.motion.grounded:
		return Vector2.INF
	var side := signf(Meadows.CREEK.get_center().x - actor.position.x)
	var point := actor.position + Vector2(side * 58.0, 0.0)
	return point if not Meadows.plank_support(point, plank.body_size).is_empty() else Vector2.INF


func _refresh_plank_surface() -> void:
	var plank := entities.get_entity(Meadows.PLANK_ID) as EntityBody
	var surface := {}
	if plank != null and not plank.is_attached() and plank.motion.grounded and is_zero_approx(plank.motion.elevation):
		surface = Meadows.plank_support(plank.position, plank.body_size)
	_set_plank_surface(surface)


func _set_plank_surface(surface: Dictionary) -> void:
	if surface == _plank_surface:
		return
	if not _plank_surface.is_empty():
		_surfaces.erase(_plank_surface)
	_plank_surface = surface
	if not surface.is_empty():
		_surfaces.append(surface)


func _tick_player_effort(delta: float) -> void:
	if delta <= 0.0:
		actor.sprinting = false
		return
	var mana_scale := 0.85 if _court_effect_id() == CourtJournal.EVASION else 1.0
	player_mana = minf(RESOURCE_MAX, player_mana + MANA_REGEN * mana_scale * delta)
	var powered: bool = actor.energy_remaining > 0.0
	if not sprint_requested:
		_sprint_exhausted = false
	var can_run: bool = sprint_requested and actor.accepts_player_input() and actor.motion.grounded \
		and not actor.direction.is_zero_approx() and not actor.is_attached() and not actor.has_passenger() \
		and actor.root_remaining <= 0.0 and actor._current_water() == null and not forest_dream_active()
	actor.sprinting = can_run and (powered or (not _sprint_exhausted and player_stamina >= RUN_COST * delta))
	if actor.sprinting:
		if not powered:
			player_stamina = maxf(0.0, player_stamina - RUN_COST * delta)
	else:
		if can_run and not powered and player_stamina < RUN_COST * delta:
			_sprint_exhausted = true
		player_stamina = minf(RESOURCE_MAX, player_stamina + STAMINA_REGEN * delta)


func _can_freeze_creek() -> bool:
	if ice_remaining > 0.0 or not projection.carried or not actor.motion.grounded \
			or (observation_fixture and wand_magic.cooldowns[1] > 0.0) \
			or (actor.energy_remaining <= 0.0 and player_mana < FROST_MANA_COST):
		return false
	if frost_cast_allowed.is_valid() and not frost_cast_allowed.call():
		return false
	var closest := actor.position.clamp(Meadows.ICE_BOUNDS.position, Meadows.ICE_BOUNDS.end)
	return actor.position.distance_squared_to(closest) <= Meadows.FREEZE_REACH * Meadows.FREEZE_REACH


func _update_ice_support(active: bool) -> void:
	if active:
		_surfaces.append(Meadows.ICE_SURFACE)
	else:
		_surfaces.erase(Meadows.ICE_SURFACE)
	queue_redraw()


func interact() -> bool:
	if phantom_active():
		return false
	if _portal_journey.stage != PortalJourney.Stage.IDLE:
		return false
	if not (actor as EntityBody).accepts_player_input() or is_instance_valid(_debug_editor):
		return false
	if meadow_well != null and not meadow_well.action().is_empty():
		return meadow_well.interact()
	if music_pavilion != null and MusicPavilion.ROOM.has_point(actor.position):
		var port := music_pavilion.action(actor.position)
		return actor.motion.grounded and not actor.is_attached() and not port.is_empty() and music_pavilion.interact(port)
	if forest_depths != null:
		var local := forest_depths.action(actor.position) if actor.motion.grounded and not actor.is_attached() else ""
		if not local.is_empty():
			return forest_depths.interact(actor.position)
		if forest_dream_active():
			return false
	if waterfall_guardian != null and actor.motion.grounded and not actor.is_attached() 			and not waterfall_guardian.action(actor.position).is_empty():
		return waterfall_guardian.interact(actor.position)
	if fairy_realm != null:
		var threshold := fairy_realm.action()
		if not threshold.is_empty():
			return fairy_realm.interact(threshold)
	if not _w8_action().is_empty():
		return _interact_w8()
	if coast_underside != null and not coast_underside.action().is_empty():
		return coast_underside.interact()
	if mountain_h7 != null and not mountain_h7.action().is_empty():
		return mountain_h7.interact()
	if luma_underside != null and not luma_underside.action().is_empty():
		return luma_underside.interact()
	if _ghost_action():
		return ghost_ride_requested.call()
	if not _edge_action().is_empty():
		return _interact_edge()
	if at_ancient_console():
		ancient_console.open()
		apply_player_input(Vector2.ZERO)
		return true
	if forest_bank != null and forest_bank.can_interact(actor.position, actor.motion.elevation):
		_was_at_bank = true
		forest_bank.respond()
		forest_bank_interacted.emit()
		return true
	var city_door := _city_door_action()
	if not city_door.is_empty():
		if not _ordinary_arrival_is_safe(city_door["address"], city_door["point"]):
			return false
		_move_home_travelers(city_door["point"], city_door["address"])
		return true
	if _can_use_placed_luna_door():
		return use_luna_door()
	var station := _city_station_destination()
	if not station.is_empty():
		return public_ride_requested.call(station)
	if _mia_at_upper():
		return _gift_flask()
	if _meet_ordinary_friend():
		return true
	if _invite_nearby_friend():
		return true
	var friend_action := _city_friend_action()
	if not friend_action.is_empty():
		return _city_friend_interact(friend_action)
	if not _yuki_action().is_empty():
		return _interact_yuki()
	if not _ori_action().is_empty():
		return _interact_ori()
	if _toffi_shop_chat():
		$Interface/SaveNotice.text = "Ори: А если у ската будут маленькие лапки? Тоффи: Тогда пусть сам выбирает, ходить ему или летать."
		return true
	if _interact_highland():
		return true
	if _interact_toffi_secret():
		return true
	if _interact_leia():
		return true
	if not _cafe_action().is_empty():
		_show_evening_panel()
		return true
	var city_tool := _city_tool_action()
	if not city_tool.is_empty():
		return _take_city_tool(city_tool)
	match _nearby_action():
		"Войти в домик феи", "Выйти на ветвь":
			return _use_fairy_door()
		"Съесть порцию":
			return _eat_nearby_food()
		"Прочитать записку":
			$Interface/SaveNotice.text = _soot_note_text()
			return not _soot_note_text().is_empty()
		"Поговорить с осьминогом":
			return _talk_octopus()
		"Пройти через Дверь Луны":
			return use_luna_door()
		"Нырнуть в тоннель":
			return _use_tunnel(Tunnel.WEST_EXIT, Tunnel.LOCATION_ID)
		"Нырнуть в обратный тоннель":
			return _use_tunnel(Tunnel.EAST_EXIT, Tunnel.LOCATION_ID)
		"К тихому озеру":
			return _use_tunnel(Tunnel.W1_RETURN, Valley.LOCATION_ID)
		"К Озеру Дубликатов":
			for landing in Lake.TUNNEL_ARRIVALS:
				if _use_tunnel(landing, Lake.LOCATION_ID):
					return true
			return false
		"Взять Песочные часы":
			return _take_hourglass()
		"Взять свирель":
			return _take_flute()
		"Посмотреть вместе с Они":
			return _observe_with_oni()
		"Обсудить опыт с Мией":
			var line := _mia_experiment_line()
			if line.is_empty():
				return false
			$Interface/SaveNotice.text = line
			return true
		"Алхимическая установка":
			_alchemy_panel.configure_access(false, flask_state > 0, _can_borrow_flask())
			_alchemy_panel.show()
			apply_player_input(Vector2.ZERO)
			return true
		"Рассмотреть чертежи Башни":
			if not _tower_field_note_near():
				return false
			$Interface/SaveNotice.text = "Два рисунка одной скалы: рядом с палочкой линия прерывается. На рисунке с палочкой вдали контур продолжается."
			return true
		"Войти в Башню":
			return _use_tower_door(true)
		"Выйти из Башни":
			return _use_tower_door(false)
		"Прочитать записку у окна":
			$Interface/SaveNotice.text = "Сегодня в полдень вышла на крыльцо. Моя тень едва доставала до ступеньки, а за левым окном тень от рамы уже тянулась через всю комнату. В правом окне всё было как снаружи."
			return true
		"Повернуть циферблат":
			coast_house_phase = (coast_house_phase + 1) % 4
			_update_world_light()
			return true
		"Войти в дом":
			return _use_coast_house_door(true)
		"Выйти из дома":
			return _use_coast_house_door(false)
		"Поднести палочку":
			return _set_wand_mode(AccessState.PLAYFUL)
		"Коснуться воды палочкой":
			var duplicated := wand_pair.duplicate_in_water(Lake.SHORE + Vector2(17, 0), Lake.LOCATION_ID)
			if duplicated:
				wand_magic.sync_pair(wand_pair.retained, true)
			queue_redraw()
			return duplicated
		"Поговорить о хлебушке":
			if _cafe_bread_action().is_empty():
				return false
			$Interface/SaveNotice.text = "Ори: Я даже не успел его намазать."
			return true
		"Поговорить с прохожим":
			if not _near_city_resident():
				return false
			$Interface/SaveNotice.text = _city_resident_line()
			return true
		"Поговорить с посетителем":
			if not _near_ori_customer():
				return false
			$Interface/SaveNotice.text = _ori_customer_line()
			return true
		"Взять пончик":
			has_donut = true
			donut_refill = DONUT_REFILL_SECONDS
			return true
		"Предложить пончик":
			has_donut = false
			if retreat_step < 0:
				retreat_step = 0
			return true
		"Заморозить воду":
			if actor.energy_remaining <= 0.0:
				player_mana -= FROST_MANA_COST
			var duration := float(wand_magic.power(1)) if observation_fixture else Meadows.ICE_SECONDS
			_ice_duration.restore(duration)
			if observation_fixture:
				wand_magic.cooldowns[1] = float(WandMagic.SPELLS[1]["cooldown"])
			frost_cast.emit(duration)
			return true
		"Отдохнуть до утра":
			return world_clock.set_time_of_day(WorldClock.MORNING_MINUTE)
		"Отдохнуть до ночи":
			return world_clock.set_time_of_day(WorldClock.NIGHT_MINUTE)
		"Опустить предмет в озеро":
			var point := _lake_place_point()
			return point.is_finite() and actor.try_place_carried(point, Lake.SHALLOW_SURFACE["height"])
		"Положить ветвь поперёк ручья":
			var plank := entities.get_entity(Meadows.PLANK_ID) as EntityBody
			if not actor.try_place_carried(_plank_placement(plank), 0.0):
				return false
			_refresh_plank_surface()
			return true
		"Взять ветвь":
			if not interact_with_attachment(Meadows.PLANK_ID):
				return false
			_refresh_plank_surface()
			return true
	return interact_with_attachment()


func exchange_nearby_wand() -> bool:
	if phantom_active() or not (actor as EntityBody).accepts_player_input() or not actor.motion.grounded \
			or not actor.motion._has_support(actor.position, actor.motion.elevation, _surfaces, true):
		return false
	if not wand_pair.exchange(actor.position, _entity_location(actor.position)):
		return false
	projection = wand_pair.active()
	wand_magic.sync_pair(wand_pair.retained, wand_pair.duplicate != null)
	_wand_hold = 0.0
	_wand_tab_pending = false
	queue_redraw()
	return true


func drop_held_wand() -> bool:
	if phantom_active() or not observation_fixture or not (actor as EntityBody).accepts_player_input() or is_instance_valid(_debug_editor) or actor.is_attached() or not actor.motion.grounded or not is_zero_approx(actor.motion.elevation):
		return false
	# Dropping on a conditional span would remove its own source of support.
	if not can_return_traveler(actor.position, 0.0) or not actor._is_dry(actor.position, 0.0):
		return false
	if not wand_pair.drop_held(actor.position, _entity_location(actor.position)):
		return false
	_wand_hold = 0.0
	_sync_w8()
	queue_redraw()
	return true


func _other_wand_id() -> String:
	return WandPair.DUPLICATE if wand_pair.retained == WandPair.ORIGINAL else WandPair.ORIGINAL


func _can_edit_other_wand(target_id: String) -> bool:
	return not phantom_active() and observation_fixture and target_id == _other_wand_id() \
		and access.wand_mode in [AccessState.PLAYFUL, AccessState.DEVELOPER] \
		and actor.accepts_player_input() and actor.motion.grounded and not actor.is_attached() \
		and not forest_dream_active() and not is_inside_backpack() \
		and not _cursor_modal_open() and not _world_map.visible \
		and _portal_journey.stage == PortalJourney.Stage.IDLE \
		and wand_pair.can_hack_other(actor.position, _entity_location(actor.position))


func _wand_settings_tabs(target_id: String) -> Dictionary:
	if not _can_edit_other_wand(target_id):
		return {}
	wand_magic.sync_pair(wand_pair.retained, true)
	var config: Dictionary = wand_magic.loadouts[target_id]
	var fields: Array[Dictionary] = []
	for index in [0, 1, 2, 3, WandMagic.SUPERNOVA, 4, 5, 6, 7, 8, 9, WandMagic.HACK]:
		var spell: Dictionary = WandMagic.SPELLS[index]
		if index in [0, 4, WandMagic.HACK]:
			fields.append({"id": "CATEGORY_" + str(index), "label": "Элементальные" if index == 0 else ("???" if index == WandMagic.HACK else "Пространственно-временные"), "kind": "read_only", "value": ""})
		fields.append({"id": "SPELL_ENABLED_" + str(index), "label": spell["name"], "kind": "bool", "value": config["slots"].has(index)})
		if index == WandMagic.SUPERNOVA:
			fields.append({"id": "SUPERNOVA_WARNING", "label": "▲ Нестабильное заклинание.", "kind": "read_only", "value": "Рекомендуем не включать до отладки.", "warning": true})
		if index == WandMagic.HACK:
			continue
		fields.append({"id": "SPELL_POWER_" + str(index), "label": "   " + spell["name"] + (" · дальность" if index in [4, 5] else (" · время" if index in [0, 1, 6, 7, 8, 9] else " · сила")), "kind": "int",
			"value": config["powers"][index], "min": 1, "max": WandMagic.POWER_LIMITS[index], "step": 1})
	return {"Общее": [{"id": "ACCESS_LEVEL", "label": "ACCESS_LEVEL", "kind": "read_only", "value": access.wand_mode}],
		"Заклинания": fields}


func _edit_other_wand(target_id: String, key: String, value: Variant) -> bool:
	if _wand_editor_target != target_id or not is_instance_valid(_debug_editor) or not _can_edit_other_wand(target_id):
		return false
	for index in WandMagic.SPELLS.size():
		if key == "SPELL_ENABLED_" + str(index):
			return value is bool and wand_magic.set_enabled(target_id, index, value)
		if key == "SPELL_POWER_" + str(index):
			return wand_magic.set_power(target_id, index, value)
	return false


func _can_hack_second_wand() -> bool:
	return not phantom_active() and access.wand_mode == AccessState.PLAYFUL and (actor as EntityBody).accepts_player_input() \
		and actor.motion.grounded and not is_instance_valid(_debug_editor) \
		and wand_pair.can_hack_other(actor.position, _entity_location(actor.position))


func tick_wand_self_hack(delta: float, held_down: bool) -> bool:
	if not held_down or not _can_hack_second_wand():
		_wand_hold = 0.0
		return false
	_wand_hold = minf(_wand_hold + delta, WAND_HOLD_SECONDS)
	if _wand_hold < WAND_HOLD_SECONDS:
		return false
	_wand_hold = 0.0
	_wand_tab_pending = false
	return _set_wand_mode(AccessState.DEVELOPER)


func _set_wand_mode(mode: String) -> bool:
	if wand_mode_requested.is_valid() and not wand_mode_requested.call(mode):
		return false
	return access.set_wand_mode(mode)


func _unhandled_key_input(event: InputEvent) -> void:
	if not keyboard or not event is InputEventKey or event.echo:
		return
	if _selecting_world_pet:
		if event.pressed and event.keycode == KEY_ESCAPE:
			_finish_world_pet_selection()
		get_viewport().set_input_as_handled()
		return
	if phantom_active():
		if event.pressed and event.keycode == KEY_ESCAPE:
			wand_spatial.end_phantom()
		get_viewport().set_input_as_handled()
		return
	if not event.pressed:
		if event.keycode == KEY_TAB and _wand_tab_pending:
			_wand_tab_pending = false
			if _can_edit_other_wand(_other_wand_id()) and not is_instance_valid(_debug_editor):
				_toggle_debug_editor(_other_wand_id())
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_E and _release_flask_use(get_global_mouse_position()):
			get_viewport().set_input_as_handled()
		return
	if _portal_journey.stage != PortalJourney.Stage.IDLE:
		match event.keycode:
			KEY_DELETE: clear_portals()
			KEY_UP: _portal_fall_note("U")
			KEY_DOWN: _portal_fall_note("D")
			KEY_LEFT: _portal_fall_note("L")
			KEY_RIGHT: _portal_fall_note("R")
			KEY_ESCAPE, KEY_F5, KEY_F9: return
		get_viewport().set_input_as_handled()
		return
	if _world_map.visible:
		if event.keycode in [KEY_ESCAPE, KEY_M]:
			_cancel_cursor_drag()
			_world_map.hide()
		get_viewport().set_input_as_handled()
		return
	if forest_dream_active():
		if event.keycode == KEY_E:
			interact()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_SPACE or event.keycode in [KEY_ESCAPE, KEY_F5, KEY_F9]:
			return
		else:
			get_viewport().set_input_as_handled()
		return
	if is_instance_valid(_profile_panel) and _profile_panel.visible:
		if event.keycode in [KEY_ESCAPE, KEY_TAB]:
			_profile_panel.hide()
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(_leia_capsule_panel) and _leia_capsule_panel.visible:
		if event.keycode in [KEY_ESCAPE,KEY_ENTER,KEY_KP_ENTER]:
			_leia_capsule_panel.hide()
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(_tamagotchi_panel) and _tamagotchi_panel.visible:
		if event.keycode == KEY_ESCAPE:
			_tamagotchi_panel.hide()
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(_evening_panel) and _evening_panel.visible:
		if event.keycode == KEY_ESCAPE and evening_stage != 1:
			_evening_panel.hide()
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(_city_tool_panel) and _city_tool_panel.visible:
		if event.keycode == KEY_ESCAPE:
			_city_tool_panel.hide()
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(_ori_panel) and _ori_panel.visible:
		if event.keycode == KEY_ESCAPE:
			_ori_panel.hide()
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(_yuki_panel) and _yuki_panel.visible:
		if event.keycode == KEY_ESCAPE:
			_yuki_panel.hide()
		get_viewport().set_input_as_handled()
		return
	if _consumable_editor != null and _consumable_editor.visible:
		if event.keycode == KEY_ESCAPE:
			_consumable_editor.hide()
		get_viewport().set_input_as_handled()
		return
	if _alchemy_panel != null and _alchemy_panel.visible:
		if event.keycode == KEY_ESCAPE:
			_alchemy_panel.hide()
		elif event.keycode == KEY_TAB and _alchemy_panel._portable:
			_open_flask_program()
		get_viewport().set_input_as_handled()
		return
	if ancient_console != null and ancient_console.is_open():
		if event.keycode == KEY_ESCAPE:
			ancient_console.close()
		if event.keycode not in [KEY_F5, KEY_F7, KEY_F9]:
			get_viewport().set_input_as_handled()
		return
	if music_focus:
		match event.keycode:
			KEY_UP: _play_note("U")
			KEY_DOWN: _play_note("D")
			KEY_LEFT: _play_note("L")
			KEY_RIGHT: _play_note("R")
			KEY_BACKSPACE: music.clear()
			KEY_ENTER:
				var phrase := music.phrase
				_set_music_focus(false)
				if not perform_music(phrase):
					$Interface/SaveNotice.text = "Мелодия не изменила окружение."
			KEY_ESCAPE, KEY_V: _set_music_focus(false)
			KEY_M:
				_set_music_focus(false)
				_world_map.show()
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(_frame_panel) and _frame_panel.visible:
		if event.keycode == KEY_ESCAPE:
			_frame_panel.hide()
		get_viewport().set_input_as_handled()
		return
	match event.keycode:
		KEY_F1:
			if set_game_mode("WINDOWED" if game_mode == "FULLSCREEN" else "FULLSCREEN"):
				get_viewport().set_input_as_handled()
		KEY_O:
			if use_luna_door():
				get_viewport().set_input_as_handled()
		KEY_I:
			if close_luna_door():
				get_viewport().set_input_as_handled()
		KEY_B:
			if _show_city_tool("BESTIARY"):
				get_viewport().set_input_as_handled()
		KEY_N:
			if _show_city_tool("REALITY_STAMP"):
				get_viewport().set_input_as_handled()
		KEY_T:
			if _stamp_nearest():
				get_viewport().set_input_as_handled()
		KEY_U:
			if gravity_pull():
				get_viewport().set_input_as_handled()
		KEY_Z:
			if _open_leia_capsule():
				get_viewport().set_input_as_handled()
		KEY_K:
			if _open_ori():
				get_viewport().set_input_as_handled()
		KEY_J:
			if _open_yuki():
				get_viewport().set_input_as_handled()
		KEY_M:
			if not is_instance_valid(_debug_editor) and actor.accepts_player_input():
				_refresh_eternia_maps()
				_world_map.show()
				get_viewport().set_input_as_handled()
		KEY_V:
			if _set_music_focus(true):
				get_viewport().set_input_as_handled()
		KEY_P:
			if toggle_prism():
				get_viewport().set_input_as_handled()
		KEY_F12:
			if start_time_forward():
				get_viewport().set_input_as_handled()
		KEY_F8:
			if rewind_local_time():
				get_viewport().set_input_as_handled()
		KEY_DELETE:
			if clear_portals():
				get_viewport().set_input_as_handled()
		KEY_F10:
			if place_portal(0, get_global_mouse_position() if event.shift_pressed else Vector2.INF):
				get_viewport().set_input_as_handled()
		KEY_F11:
			if (shoot_portal_at_sky() if event.ctrl_pressed else place_portal(1, get_global_mouse_position() if event.shift_pressed else Vector2.INF)):
				get_viewport().set_input_as_handled()
		KEY_F4:
			if event.shift_pressed and highland.camera_owned and _luna_self_rights():
				_toggle_debug_editor(CAMERA_TARGET_ID)
				get_viewport().set_input_as_handled()
			elif toggle_camera_lock():
				get_viewport().set_input_as_handled()
		KEY_F6:
			if cycle_compass():
				get_viewport().set_input_as_handled()
		KEY_F3:
			if toggle_lantern():
				get_viewport().set_input_as_handled()
		KEY_F2:
			if observation_fixture and not is_instance_valid(_debug_editor):
				set_luna_eyes(not crystal_observer.luna_eyes_open)
				get_viewport().set_input_as_handled()
		KEY_E:
			if interact():
				get_viewport().set_input_as_handled()
			elif not is_instance_valid(_debug_editor):
				if _active_city_tool == "tamagotchi" and tamagotchi_owned:
					if apply_leia_capsule(get_local_mouse_position()):
						get_viewport().set_input_as_handled()
				elif _active_city_tool == "ori" and ori.ownership > 0:
					if not catalog_repeat().is_empty():
						get_viewport().set_input_as_handled()
				elif _active_city_tool == "wand":
					if cast_wand_spell(get_global_mouse_position()):
						get_viewport().set_input_as_handled()
				elif _active_city_tool.is_empty() and _begin_flask_use():
					get_viewport().set_input_as_handled()
		KEY_L:
			if not is_instance_valid(_debug_editor) and not catalog_repeat().is_empty():
				get_viewport().set_input_as_handled()
		KEY_H:
			if cycle_hourglass():
				get_viewport().set_input_as_handled()
		KEY_TAB:
			if event.shift_pressed and _luna_self_rights():
				_toggle_debug_editor(SELF_TARGET_ID)
				get_viewport().set_input_as_handled()
				return
			if event.shift_pressed and not _court_effect_field().is_empty():
				_toggle_debug_editor(COURT_TARGET_ID)
				get_viewport().set_input_as_handled()
				return
			var pointer := get_viewport().get_mouse_position()
			if _backpack_edit_permission():
				var slot := backpack.slot_at(pointer)
				if slot >= 0:
					_toggle_debug_editor(Backpack.SLOT_PREFIX + str(slot))
					get_viewport().set_input_as_handled()
					return
				if Backpack.HEADER.has_point(backpack.screen_local(pointer)):
					_toggle_debug_editor(Backpack.CAPACITY_ID)
					get_viewport().set_input_as_handled()
					return
			if not is_instance_valid(_debug_editor) and _pointing_at_portable_portal(get_global_mouse_position()):
				_toggle_debug_editor(PORTAL_SETTINGS_ID)
				get_viewport().set_input_as_handled()
				return
			if _try_open_cursor_editor(pointer):
				get_viewport().set_input_as_handled()
				return
			if get_wand_editor_tabs(Administrator.ID).is_empty() and _open_profile_panel():
				get_viewport().set_input_as_handled()
				return
			if _frame_edit_allowed():
				_frame_switch.set_pressed_no_signal(game_frame_solid)
				_frame_panel.show()
				_frame_switch.grab_focus()
				get_viewport().set_input_as_handled()
				return
			if not is_instance_valid(_debug_editor) and get_wand_editor_tabs(Administrator.ID).is_empty() and _can_edit_other_wand(_other_wand_id()):
				_wand_tab_pending = true
			else:
				_toggle_debug_editor()
			get_viewport().set_input_as_handled()
		KEY_1, KEY_2, KEY_3, KEY_4:
			if observation_fixture:
				if select_wand_spell(event.keycode - KEY_1):
					get_viewport().set_input_as_handled()
			elif not is_instance_valid(_debug_editor):
				freeze_selected = event.keycode == KEY_2
		KEY_ESCAPE:
			if is_instance_valid(_debug_editor):
				_toggle_debug_editor()
				get_viewport().set_input_as_handled()
		KEY_G:
			if exchange_nearby_wand() or drop_held_wand():
				get_viewport().set_input_as_handled()
		KEY_ENTER:
			if not is_instance_valid(_debug_editor):
				if _active_city_tool == "tamagotchi" and _open_leia_capsule():
					get_viewport().set_input_as_handled()
				elif _active_city_tool == "ori" and _open_ori():
					get_viewport().set_input_as_handled()
				elif _active_city_tool == "yuki" and _open_yuki():
					get_viewport().set_input_as_handled()
				elif _active_city_tool == "wand" and _near_ori() and _open_ori():
					get_viewport().set_input_as_handled()
				elif (_active_city_tool == "wand" and _near_yuki() or flask_state == 0) and _open_yuki():
					get_viewport().set_input_as_handled()
				elif flask_state > 0 and _alchemy_panel != null:
					_active_city_tool = ""
					_alchemy_panel.configure_access(true, true, false, _can_edit_flask_program())
					_alchemy_panel.show()
					apply_player_input(Vector2.ZERO)
					get_viewport().set_input_as_handled()
				elif ori.ownership > 0 and _open_ori():
					get_viewport().set_input_as_handled()
		KEY_F5:
			if not managed_save and _store.write_snapshot(make_snapshot(), SAVE_PATH):
				$Interface/SaveNotice.text = "Сохранено"
		KEY_F9:
			if managed_save:
				return
			var saved := _store.read_snapshot(SAVE_PATH)
			$Interface/SaveNotice.text = "Загружено" if apply_snapshot(saved) else "Нет подходящего сохранения"


func show_administrator(mercy_request: Callable, disposition: String = Administrator.ANGER) -> bool:
	hide_administrator()
	var vicinity := [Vector2(72, 0), Vector2(-72, 0), Vector2(0, 68), Vector2(0, -68),
		Vector2(46, 0), Vector2(-46, 0)]
	for offset in vicinity:
		var point: Vector2 = actor.position + offset
		var location := _entity_location(point)
		if location != _entity_location(actor.position) or _intersects_wall(point, 0.0) \
				or _spawn_is_occupied(point, 0.0) or not actor.motion._has_support(point, 0.0, _decks, true):
			continue
		administrator = Administrator.new()
		_configure_body(administrator, Administrator.ID)
		administrator.record = EntityRecord.new(Administrator.ID, Administrator.CATEGORY, "Администратор",
			parameters, {"alive": false, "ai_enabled": false, "luna_relation": disposition})
		administrator.world_registry = entities
		administrator.location_id = location
		administrator.position = point
		administrator.motion.reset_on_surface(point, 0.0)
		administrator.mercy_requested = mercy_request
		add_child(administrator)
		administrator.set_physics_process(false)
		var label := Label.new()
		label.text = administrator.record.display_name
		label.position = Vector2(-63, -58)
		administrator.add_child(label)
		return true
	return false


func hide_administrator() -> void:
	if is_instance_valid(administrator):
		administrator.free()
	administrator = null


func _wand_target(target_id: String) -> EntityBody:
	if target_id == Administrator.ID:
		return administrator
	var target := super._wand_target(target_id)
	# Blinking is visual. The fallen body remains editable for the whole window.
	if target != null and target.stowed:
		return null
	if target is Fauna and not target.is_in_early_revival_window():
		if not target.visible or (not target.get_parameter("alive") and target.life_suspended_remaining <= 0.0):
			return null
	return null if _am_is_hidden(target) and not _am_revealed(target) else target


func _wand_target_ids() -> Array[String]:
	var ids := super._wand_target_ids()
	if is_instance_valid(administrator):
		ids.append(Administrator.ID)
	return ids


func get_wand_editor_tabs(target_id: String) -> Dictionary:
	if target_id in [WandPair.ORIGINAL, WandPair.DUPLICATE]:
		return _wand_settings_tabs(target_id)
	if target_id == Administrator.ID and access.wand_mode != AccessState.DEVELOPER:
		return {}
	if target_id == Backpack.CAPACITY_ID and _backpack_edit_permission():
		return {"Рюкзак": [{"id": "SLOT_CAPACITY", "label": "SLOT_CAPACITY", "kind": "enum",
			"value": backpack.items.size(), "choices": [{"name": "9", "value": 9}, {"name": "18", "value": 18}, {"name": "27", "value": 27}]}]}
	var slot := _backpack_slot_id(target_id)
	if slot >= 0 and _backpack_edit_permission() and slot < backpack.items.size() \
			and backpack.items[slot].is_empty() and (not is_inside_backpack() or backpack.active_slot == slot):
		return {"Ячейка": [{"id": "COLLISION", "label": "COLLISION", "kind": "bool", "value": backpack.slot_solid(slot)}]}
	if target_id == PORTAL_SETTINGS_ID:
		return _portal_settings_tabs()
	if target_id == CAMERA_TARGET_ID and highland.camera_owned and _luna_self_rights():
		return {"Камера": [{"id": "FOLLOW_TARGET", "label": "FOLLOW_TARGET", "kind": "enum",
			"value": highland.camera_target, "choices": _camera_focus_options()}]}
	if target_id == SELF_TARGET_ID and _luna_self_rights():
		var fields := _self_editor_fields()
		var modifier := _court_effect_field()
		if not modifier.is_empty():
			fields.append(modifier)
		return {"Луна": fields}
	if target_id == COURT_TARGET_ID:
		var modifier := _court_effect_field()
		return {} if modifier.is_empty() else {"Луна": [modifier]}
	if target_id == CURSOR_ID:
		if not _cursor_rights():
			return {}
		var fields: Array[Dictionary] = []
		for key: String in CURSOR_FIELDS:
			fields.append({"id": key, "label": key, "kind": "bool", "value": _cursor_flags.get(key, false)})
		return {"Общее": fields}
	var tabs := super.get_wand_editor_tabs(target_id)
	if target_id == Administrator.ID and not tabs.is_empty():
		return {} if tabs["Отношения"].is_empty() else {"Отношения": tabs["Отношения"]}
	if not tabs.is_empty() and target_id == Anomaly.FOX:
		var fox := entities.get_entity(target_id) as EntityBody
		tabs["Разум"].append({"id": "GLITCH_WHERE", "label": "ГДЕ ОНА СЕЙЧАС?", "kind": "action", "value": "НЕ ЗДЕСЬ" if anomalies.blink else "ЗДЕСЬ", "action": func(): return _edit_anomaly(target_id, "BLINK")})
		tabs["Разум"].append({"id": "GLITCH_NOTICE", "label": "ОНО ТЕБЯ ЗАМЕТИЛО", "kind": "action", "value": str(fox.get_parameter("luna_relation") == "HOSTILE"), "action": func(): return _edit_anomaly(target_id, "NOTICE")})
	if not tabs.is_empty() and target_id == Anomaly.CAT:
		tabs["Разум"].append({"id": "RETURN_PAST", "label": "КОГДА ОН БЫЛ ЗДЕСЬ?", "kind": "action", "value": "%d с" % anomalies.cat_delay, "action": func(): return _edit_anomaly(target_id, "PAST")})
	if not tabs.is_empty():
		for rule in yuki.rules:
			if rule["host"] == target_id:
				var rule_id := int(rule["id"])
				var enabled: bool = rule["enabled"]
				tabs["Общее"].append({"id": "YUKI_RULE_" + str(rule_id), "label": "SCRIPT " + str(rule_id), "kind": "action", "value": "Стоп" if enabled else "Пуск", "action": func(): return yuki.set_enabled(rule_id, not enabled)})
	if not tabs.is_empty() and _can_transfer_duplicate(entities.get_entity(target_id) as EntityBody):
		var target := entities.get_entity(target_id) as EntityBody
		var installed: Dictionary = target.record.get_component("ABILITY_SET").get("instances", {})
		if installed.has(DUPLICATE_MODULE_ID):
			tabs["Способности"] = [{"id": DUPLICATE_MODULE_ID, "label": "DUPLICATE", "kind": "action",
				"value": "В банк", "action": func(): return request_extract_duplicate(target_id)}]
	if not tabs.is_empty() and _bank_open():
		var target := entities.get_entity(target_id) as EntityBody
		if _can_extract_ori(target):
			var installed: Dictionary = target.record.get_component("ABILITY_SET").get("instances", {})
			for module_id in ORI_MODULES:
				if installed.has(module_id):
					var id: String = module_id
					if not tabs.has("Способности"):
						tabs["Способности"] = []
					tabs["Способности"].append({"id": id, "label": ORI_MODULES[id], "kind": "action", "value": "В банк", "action": func(): return request_extract_ori(target_id, id)})
	if not tabs.is_empty() and _editable_food(target_id) != null:
		tabs["Общее"].append({"id": "CONSUMABLE", "label": "Расходник", "kind": "action", "value": "Параметры и код",
			"action": func():
				_open_food_program.call_deferred(target_id)
				return true})
	if not tabs.is_empty() and _ordinary_copy_source(_wand_target(target_id)):
		tabs["Общее"].append({"id": "COPY", "label": "Copy", "kind": "action", "value": "Copy", "footer": true, "repeatable": true, "action": func(): return not request_wand_copy(target_id).is_empty()})
	return tabs


func _court_effect_id() -> String:
	return str(court_effect.call()) if court_effect.is_valid() else ""


func _court_effect_field() -> Dictionary:
	if not visible or not projection.carried or active_luna_body() != actor or forest_dream_active() \
			or is_inside_backpack() or not dismiss_court_effect.is_valid():
		return {}
	var label: String
	match _court_effect_id():
		CourtJournal.INDECENCY:
			label = "Перезарядка заморозки"
		CourtJournal.CRUELTY:
			label = "Сила электрического броска"
		CourtJournal.EVASION:
			label = "Восстановление маны"
		_:
			return {}
	return {"id": COURT_TARGET_ID, "label": label, "kind": "action", "value": "Снять",
		"action": dismiss_court_effect}


func _open_debug_editor(selected: String) -> void:
	var already_open := is_instance_valid(_debug_editor)
	super._open_debug_editor(selected)
	if not already_open and is_instance_valid(_debug_editor) \
			and waterfall_guardian != null and selected == WaterfallGuardian.ID:
		waterfall_guardian.schedule_editor_roar(_debug_editor)


func _toggle_debug_editor(selected: String = "") -> void:
	if not selected.is_empty():
		if is_instance_valid(_debug_editor):
			return
		_editor_luna = active_luna_body() if selected == SELF_TARGET_ID else null
		_backpack_editor_slot = _backpack_slot_id(selected)
		_wand_editor_target = selected if selected in [WandPair.ORIGINAL, WandPair.DUPLICATE, PORTAL_SETTINGS_ID] else ""
		_open_debug_editor(selected)
	elif not is_instance_valid(_debug_editor) and not get_wand_editor_tabs(Administrator.ID).is_empty():
		_open_debug_editor(Administrator.ID)
	else:
		super._toggle_debug_editor()
	var editor_open := is_instance_valid(_debug_editor)
	if not editor_open:
		_hack_editor_body = null
		_backpack_editor_slot = -1
		_wand_editor_target = ""
	if system_pause != null:
		if editor_open:
			_debug_editor.process_mode = Node.PROCESS_MODE_ALWAYS
			if system_pause.mode.is_empty():
				var player_body := active_luna_body()
				if is_inside_backpack():
					backpack.editor_opening()
				var scope: Node = backpack if is_inside_backpack() else self
				system_pause.begin(SystemPause.EDITOR, scope, player_body if player_body != null else actor)
		elif system_pause.mode == SystemPause.EDITOR:
			system_pause.finish()
			if is_inside_backpack():
				backpack.editor_closed()
		return
	if is_inside_backpack():
		if editor_open:
			backpack.editor_opening()
		else:
			backpack.editor_closed()
		return
	for identity in entities.list_ids():
		var body := entities.get_entity(identity) as EntityBody
		body.set_physics_process(not editor_open)


func make_snapshot() -> Dictionary:
	return _make_adventure_snapshot(true)


func _make_adventure_snapshot(include_phase_history: bool) -> Dictionary:
	var data := super.make_snapshot()
	if backpack != null:
		data["backpack"] = backpack.snapshot()
		backpack.keep_world_anchor(data["entities"], ENTITY_ID)
	if _city_infrastructure != null:
		_city_infrastructure.align_saved_platform_contacts(data["entities"])
	if music_pavilion != null:
		data["music_pavilion_origin"] = music_pavilion.snapshot()
	if waterfall_guardian != null:
		data["guardian_layout"] = 1
		if observation_fixture:
			data["guardian_reward_layout"] = 1
	if forest_depths != null:
		data["forest_depths"] = forest_depths.snapshot()
	if fairy_realm != null:
		data["fairy_realm"] = fairy_realm.snapshot()
	if meadow_well != null:
		data["meadow_well"] = meadow_well.snapshot()
	data["address_schema"] = ADDRESS_SCHEMA
	data["game_mode"] = game_mode
	data["player_effort"] = {"mana": player_mana, "stamina": player_stamina}
	data["hero_profile"] = hero_profile.active
	if not _cursor_flags.is_empty():
		data["cursor"] = _cursor_flags.duplicate()
	# FORWARD is a transient autonomy lease. Disk/recovery saves preserve the
	# physical result but return the player to ordinary input on restoration.
	if not _forward_behavior.is_empty():
		for entry in data["entities"]:
			if entry["id"] == ENTITY_ID:
				entry["control"] = {"ai_enabled": false, "control_source": "PLAYER"}
				entry["editor"]["behavior_mode"] = _forward_behavior
	if observation_fixture:
		data["axolotl_layout"] = 1
		if _time_ruin != null and _time_ruin.standing:
			data["time_ruin_restored"] = true
	if ecology_fixture:
		for entry in data["entities"]:
			entry["components"] = entities.get_entity(entry["id"]).record.get_components()
		if observation_fixture:
			data["tamagotchi_created"] = {"id": _created_pet_id, "serial": _created_pet_serial}
			var composed := _created_pet()
			data["tamagotchi_recalled"] = composed != null and composed.stowed
			var companion := _world_pet()
			if companion != null:
				data["tamagotchi_world_pet"] = {"id": companion.entity_id, "stowed": companion.stowed}
			var cared_for := _active_companion()
			if cared_for != null:
				data["tamagotchi_care"] = _tamagotchi_care.snapshot(cared_for.entity_id)
			var personal := entities.get_entity(_leia_care.personal_id) as EntityBody
			if is_instance_valid(personal) and personal.get_parameter("alive"):
				data["leia_capsule_care"] = _leia_care.snapshot()
	data["island"] = {
		"access": access.snapshot(), "projection": wand_pair.original.snapshot(), "has_donut": has_donut,
		"donut_refill": donut_refill, "retreat_step": retreat_step,
	}
	data["meadows"] = {"ice_remaining": ice_remaining, "layout_version": 2}
	data["quiet_meadow_layout"] = 1
	if observation_fixture:
		data["quiet_regions_layout"] = QuietRegions.LAYOUT_VERSION
		if soot_gift_position.is_finite():
			data["soot_house_gift"] = [soot_gift_position.x, soot_gift_position.y]
		elif soot_delivery_origin.is_finite():
			data["soot_house_delivery"] = [soot_delivery_origin.x, soot_delivery_origin.y]
		data["f2_food_layout"] = 2
		data["shell_collection"] = {"ready": shell_collection_ready, "delivered": shell_collection_delivered}
	data["world_clock"] = world_clock.snapshot()
	data["coast_house_phase"] = coast_house_phase
	data["alchemy_glow"] = _alchemy_glow.remaining
	if _world_haste.remaining > 0.0:
		data["world_haste"] = _world_haste.remaining
	data["alchemy_bubble"] = _alchemy_bubble.remaining
	data["bubble_started"] = _bubble_started
	if observation_fixture:
		data["lake_layout"] = 2
		data["lake_elapsed"] = _lake_elapsed
		data["lake_entered"] = _lake_entered
	if observation_fixture:
		data["coastal_life_layout"] = 2
		data["hourglass_owned"] = hourglass_owned
		data["flask_state"] = flask_state
		data["flask_effect"] = flask_effect
		var shot := _wand_shot.snapshot() if is_instance_valid(_wand_shot) and not _wand_shot.is_queued_for_deletion() else {}
		wand_magic.sync_pair(wand_pair.retained, wand_pair.duplicate != null)
		data["wand_magic"] = wand_magic.snapshot(shot)
		if include_phase_history and spatial_shift != null:
			data["phase_history"] = _phase_history.snapshot()
		if mist != null:
			data["alchemy_mist"] = mist.snapshot()
		if alchemy_vortex != null and alchemy_vortex.remaining > 0.0:
			data["alchemy_vortex"] = alchemy_vortex.snapshot()
		if alchemy_supports != null:
			data["alchemy_supports"] = alchemy_supports.snapshot()
		if garden != null and garden.time.remaining > 0.0:
			data["alchemy_garden"] = garden.snapshot()
		if flask_override != null:
			data["flask_override"] = flask_override.duplicate(true)
		if is_instance_valid(_flask_portion) and not _flask_portion.is_queued_for_deletion():
			data["flask_portion"] = _flask_portion.snapshot()
		data["mia_experienced"] = mia_experienced
		data["mia_route_step"] = mia_route_step
		data["mia_cave_experience"] = mia_cave_experience
		data["lab_ice"] = _lab_ice.remaining
		data["city_layout"] = 1
		data["luna_door_layout"] = LunaDoor.LAYOUT_VERSION
		data["yuki_layout"] = 1
		data["yuki"] = yuki.snapshot()
		data["city_tools"] = city_tools.snapshot()
		data["luna_door_session"] = luna_door_session.duplicate(true) if _door_session_is_live() else {}
		if ecology_fixture:
			data["ori_layout"] = 1
			data["ori"] = ori.snapshot()
		data["city_bench_active"] = city_bench_active
		data["city_bench_step"] = city_bench_step
		data["city_bench_observed"] = city_bench_observed
		data["city_ray_settled"] = city_ray_settled
		data["friend_layout"] = 1
		data["social"] = social.snapshot()
		data["friend_extra_layout"] = 1
		data["evening"] = _evening_snapshot()
		data["am_layout"] = 4
		if _city_infrastructure != null:
			if _city_infrastructure.lit > 0:
				data["city_lamp_count"] = _city_infrastructure.lit
			data["city_lift_phase"] = _city_infrastructure._lift_time
		data["antimemetic"] = antimemetic.snapshot()
		data["highland_layout"] = 2
		data["highland"] = highland.snapshot()
		data["edge"] = edge.snapshot()
		if edge_span.stasis_remaining > 0.0 or (edge.elapsed >= Edge.INTACT_SECONDS and edge_span.is_exposed()):
			data["edge_span_motion"] = edge_span.snapshot()
		data["anomaly_layout"] = 1
		data["anomalies"] = anomalies.snapshot()
		data["oni_route_index"] = oni_route_index
		data["flute_owned"] = flute_owned
		data["prism_active"] = prism_active
		data["music_scale"] = _music_original_scale
		data["music_attraction"] = _attraction.remaining
	data["luna_eyes_open"] = crystal_observer.luna_eyes_open
	data["luna_facing"] = [crystal_observer.facing.x, crystal_observer.facing.y]
	if observation_fixture and ecology_fixture:
		data["crystal_fauna_layout"] = 1
		data["duplicate_elapsed"] = _duplicate_elapsed
	data["wand_pair"] = wand_pair.snapshot()
	return data


func _migrate_retired_fixtures(data: Dictionary) -> Dictionary:
	var states: Variant = data.get("entities")
	if not states is Array or not states.any(func(entry): return entry is Dictionary and entry.get("id") in RETIRED_ADVENTURE_IDS):
		return data
	var migrated := data.duplicate(true)
	var entries: Array = migrated["entities"]
	var reclaimed := {}
	for entry in entries:
		if not entry is Dictionary or entry.get("id") not in RETIRED_ADVENTURE_IDS or not entry.get("components") is Dictionary:
			continue
		var abilities: Variant = entry["components"].get("ABILITY_SET")
		if not abilities is Dictionary or not abilities.get("instances") is Dictionary:
			continue
		var installed: Dictionary = abilities["instances"]
		for module: String in ORI_MODULES:
			if installed.has(module):
				reclaimed[module] = installed[module]
	migrated["entities"] = entries.filter(func(entry): return not entry is Dictionary or entry.get("id") not in RETIRED_ADVENTURE_IDS)
	for entry in migrated["entities"]:
		if not entry is Dictionary or not entry.get("components") is Dictionary:
			continue
		if entry.get("id") == ENTITY_ID and not reclaimed.is_empty():
			var bank: Variant = entry["components"].get("ABILITY_BANK", {})
			if bank is Dictionary and bank.get("instances", {}) is Dictionary:
				var instances: Dictionary = bank.get("instances", {})
				instances.merge(reclaimed)
				bank["instances"] = instances
				entry["components"]["ABILITY_BANK"] = bank
		for component in ["ABILITY_SET", "ABILITY_BANK"]:
			var abilities: Variant = entry["components"].get(component)
			if not abilities is Dictionary or not abilities.get("instances") is Dictionary:
				continue
			for retired in RETIRED_ADVENTURE_IDS:
				if retired.begins_with("DEV_POOL_FISH_"):
					abilities["instances"].erase("SWIM_" + retired)
	var pet: Variant = migrated.get("tamagotchi_world_pet")
	if pet is Dictionary and pet.get("id") in RETIRED_ADVENTURE_IDS:
		migrated.erase("tamagotchi_world_pet")
	var bag: Variant = migrated.get("backpack")
	if bag is Dictionary and bag.get("items") is Array:
		for index in bag["items"].size():
			if bag["items"][index] in RETIRED_ADVENTURE_IDS:
				bag["items"][index] = ""
	var vortex: Variant = migrated.get("alchemy_vortex")
	if vortex is Dictionary and vortex.get("captured") is Array:
		vortex["captured"] = vortex["captured"].filter(func(id): return id not in RETIRED_ADVENTURE_IDS)
	var tools: Variant = migrated.get("city_tools")
	if tools is Dictionary and tools.get("seen") is Array:
		tools["seen"].erase("fish")
	var laptop: Variant = migrated.get("yuki")
	if laptop is Dictionary and laptop.get("rules") is Array:
		laptop["rules"] = laptop["rules"].filter(func(rule): return not rule is Dictionary or rule.get("host") not in RETIRED_ADVENTURE_IDS)
	return migrated


func apply_snapshot(data: Dictionary) -> bool:
	data = _migrate_retired_fixtures(data)
	if observation_fixture:
		var region_layout: Variant = data.get("quiet_regions_layout", 0)
		if typeof(region_layout) in [TYPE_INT, TYPE_FLOAT]:
			var layout := float(region_layout)
			if layout == 5.0:
				data = _migrate_soot_house(data)
			if layout in [0.0, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0]:
				data = _migrate_cave_residents(data)
	if data.has("backpack"):
		if backpack == null or not Backpack.valid_state(data["backpack"], data.get("entities"), _backpack_snapshot_item):
			return false
		var vortex: Variant = data.get("alchemy_vortex")
		if vortex is Dictionary and vortex.get("captured") is Array:
			for identity in vortex["captured"]:
				if identity in data["backpack"]["items"]:
					return false
	var lit: Variant = data.get("city_lamp_count", 0)
	var lift_phase: Variant = data.get("city_lift_phase", 0.0)
	if not CityTools.number(lit, 0.0, CityInfrastructure.LAMPS.size()) or float(lit) != floorf(float(lit)) \
			or not CityTools.number(lift_phase, 0.0, CityInfrastructure.LIFT_CYCLE):
		return false
	var next_ruin: Variant = data.get("time_ruin_restored", false)
	if not next_ruin is bool or (next_ruin and _time_ruin == null):
		return false
	var next_cursor: Variant = data.get("cursor", {})
	if not next_cursor is Dictionary:
		return false
	for key in next_cursor:
		if key not in CURSOR_FIELDS or not next_cursor[key] is bool:
			return false
	var next_pavilion_origin: Variant = data.get("music_pavilion_origin", [])
	if music_pavilion != null and not MusicPavilion.valid_snapshot(next_pavilion_origin):
		return false
	var next_depths: Variant = data.get("forest_depths", ForestDepths.START)
	if forest_depths != null and not ForestDepths.valid_snapshot(next_depths, data.get("entities"), ENTITY_ID):
		return false
	var next_realm: Variant = data.get("fairy_realm", FairyRealm.START)
	if fairy_realm != null and not FairyRealm.valid_snapshot(next_realm):
		return false
	var next_well: Variant = data.get("meadow_well", MeadowWell.START)
	if meadow_well != null and not MeadowWell.valid_snapshot(next_well):
		return false
	var next_game_mode: Variant = data.get("game_mode", "FULLSCREEN")
	if next_game_mode not in ["FULLSCREEN", "WINDOWED"]:
		return false
	var schema: Variant = data.get("address_schema", 0)
	if not CityTools.number(schema, 0.0, ADDRESS_SCHEMA) or float(schema) != floorf(float(schema)):
		return false
	if int(schema) < ADDRESS_SCHEMA:
		data = _migrate_home_addresses(data, int(schema))
	var next_phase_history := PositionHistory.new()
	if not next_phase_history.restore(data.get("phase_history", {}), _entity_limit()):
		return false
	var island: Variant = data.get("island")
	var states: Variant = data.get("entities")
	if not island is Dictionary or not states is Array:
		return false
	var next_soot_gift := Vector2.INF
	var raw_soot_gift: Variant = data.get("soot_house_gift", [])
	if not raw_soot_gift is Array or raw_soot_gift.size() not in [0, 2]:
		return false
	if raw_soot_gift.size() == 2:
		if not observation_fixture:
			return false
		for coordinate in raw_soot_gift:
			if typeof(coordinate) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(coordinate)):
				return false
		next_soot_gift = Vector2(float(raw_soot_gift[0]), float(raw_soot_gift[1]))
		if not SootHouse.ROOM.grow(-16.0).has_point(next_soot_gift):
			return false
	var next_soot_delivery := Vector2.INF
	var raw_soot_delivery: Variant = data.get("soot_house_delivery", [])
	if not raw_soot_delivery is Array or raw_soot_delivery.size() not in [0, 2]:
		return false
	if raw_soot_delivery.size() == 2:
		if not observation_fixture or next_soot_gift.is_finite():
			return false
		for coordinate in raw_soot_delivery:
			if typeof(coordinate) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(coordinate)):
				return false
		next_soot_delivery = Vector2(float(raw_soot_delivery[0]), float(raw_soot_delivery[1]))
		if not SootHouse.ROOM.grow(-16.0).has_point(next_soot_delivery):
			return false
	var saved_treats: Array = states.filter(func(entry): return entry is Dictionary and entry.get("id") == SootHouse.GIFT_ID)
	if saved_treats.size() != (1 if next_soot_gift.is_finite() or next_soot_delivery.is_finite() else 0):
		return false
	if not saved_treats.is_empty() and saved_treats[0].get("category") != "food":
		return false
	var stasis_count := 0
	for state in states:
		if not state is Dictionary:
			return false
		var duration: Variant = state.get("magic_stasis", 0.0)
		if not _valid_effect_duration(duration, 5.0):
			return false
		if float(duration) > 0.0:
			stasis_count += 1
			if stasis_count > 1:
				return false
	var next_access := AccessState.new()
	var next_projection := WandProjection.new()
	var next_clock := WorldClock.new()
	var next_bench: Variant = data.get("city_bench_active", true)
	var next_bench_step: Variant = data.get("city_bench_step", 0)
	var next_bench_seen: Variant = data.get("city_bench_observed", false)
	var next_ray: Variant = data.get("city_ray_settled", false)
	if not next_bench is bool or not next_bench_seen is bool or not next_ray is bool \
			or typeof(next_bench_step) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(next_bench_step)) \
			or float(next_bench_step) != floorf(float(next_bench_step)) or int(next_bench_step) < 0 \
			or int(next_bench_step) >= City.BENCH_ROUTE.size():
		return false
	var next_tools := CityTools.new()
	if not next_tools.restore(data.get("city_tools", next_tools.snapshot())):
		return false
	var saved_door: Variant = data.get("luna_door_session", {})
	if not saved_door is Dictionary:
		return false
	var next_door := _door_source(saved_door)
	if not saved_door.is_empty() and (next_door.is_empty() or "LUNA_ROOM_DOOR" not in next_tools.owned):
		return false
	var next_ori := OriCatalog.new()
	if not next_ori.restore(data.get("ori", next_ori.snapshot())):
		return false
	var next_yuki := YukiProgram.new()
	if not next_yuki.restore(data.get("yuki", next_yuki.snapshot())):
		return false
	var next_evening: Variant = data.get("evening", {"turtle_seen": false, "leia_free": false, "tamagotchi": false, "stage": 0, "origins": {}})
	if not _valid_evening(next_evening):
		return false
	var next_recalled: Variant = data.get("tamagotchi_recalled", false)
	if not next_recalled is bool:
		return false
	# Old profiles used the first stable ID as the slot marker. An explicit
	# empty slot in the new envelope must not re-adopt a released animal.
	var legacy_created: bool = states.any(func(entry): return entry is Dictionary and entry.get("id") == TAMAGOTCHI_PET)
	var next_created: Variant = data.get("tamagotchi_created", {"id": TAMAGOTCHI_PET if legacy_created else "", "serial": 1 if legacy_created else 0})
	if not next_created is Dictionary or next_created.size() != 2 or not next_created.get("id") is String:
		return false
	var raw_serial: Variant = next_created.get("serial")
	if typeof(raw_serial) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(raw_serial)) \
			or float(raw_serial) != floorf(float(raw_serial)) or float(raw_serial) < 0.0 or float(raw_serial) > 999999.0:
		return false
	var next_created_serial := int(raw_serial)
	var next_created_id: String = next_created["id"]
	if not next_created_id.is_empty() and (_created_pet_generation(next_created_id) != next_created_serial or next_created_serial == 0):
		return false
	if next_created_serial > 0 and (not observation_fixture or not ecology_fixture or not next_evening["tamagotchi"]):
		return false
	if not next_created_id.is_empty() and next_created_id in data.get("backpack", {}).get("items", []):
		return false
	var pet_count := 0
	for entry in states:
		if not entry is Dictionary:
			continue
		var identity := str(entry.get("id", ""))
		if identity.begins_with(TAMAGOTCHI_PET):
			var generation := _created_pet_generation(identity)
			if generation == 0 or generation > next_created_serial or not TAMAGOTCHI_FORMS.has(entry.get("category")):
				return false
		if not next_created_id.is_empty() and identity == next_created_id:
			pet_count += 1
	if pet_count != (0 if next_created_id.is_empty() else 1):
		return false
	if next_recalled and (pet_count != 1 \
			or not _valid_world_pet_snapshot({"id": next_created_id, "stowed": true}, data, states) \
			or next_tools.stamped.has(next_created_id) or next_yuki.rules.any(func(rule): return rule["host"] == next_created_id)):
		return false
	var next_world_pet: Variant = data.get("tamagotchi_world_pet", {})
	if not _valid_world_pet_snapshot(next_world_pet, data, states) \
			or (not next_world_pet.is_empty() and (pet_count > 0 or not next_evening["tamagotchi"] \
				or not observation_fixture or not ecology_fixture)):
		return false
	if next_world_pet.get("stowed", false):
		var identity: String = next_world_pet["id"]
		if next_tools.stamped.has(identity) or next_yuki.rules.any(func(rule): return rule["host"] == identity):
			return false
	var next_care := TamagotchiCare.new()
	var care_id: String = next_world_pet.get("id", next_created_id)
	if not next_care.restore(data.get("tamagotchi_care", {}), care_id):
		return false
	var next_leia_care := LeiaCapsuleCare.new()
	if not next_leia_care.restore(data.get("leia_capsule_care",{})):
		return false
	if not next_leia_care.personal_id.is_empty():
		var marked: bool = states.any(func(entry):
			return (entry.get("id") == next_leia_care.personal_id
				and _capsule_wildlife(next_leia_care.personal_id,str(entry.get("category","")))
				and entry.get("life",{}).get("alive") == true)
		)
		if not next_evening["tamagotchi"] or not ecology_fixture or not observation_fixture or not marked:
			return false
	var next_anomalies := Anomaly.new()
	if not next_anomalies.restore(data.get("anomalies", next_anomalies.snapshot())):
		return false
	var next_edge := EdgeState.new()
	if not next_edge.restore(data.get("edge", next_edge.snapshot())) or not _valid_edge_anchor(next_edge.portal_a) or not _valid_edge_anchor(next_edge.portal_b):
		return false
	var next_span := CycleSpan.new()
	if (data.has("edge_span_motion") and not observation_fixture) \
			or not next_span.restore(data.get("edge_span_motion"), next_edge.elapsed < Edge.INTACT_SECONDS) \
			or (next_span.stasis_remaining > 0.0 and stasis_count > 0):
		return false
	var next_highland := Highland.new()
	if not next_highland.restore(data.get("highland", next_highland.snapshot())):
		return false
	if not observation_fixture and (next_highland.camera_owned or next_highland.compass_owned):
		return false
	var next_am := AM.new()
	if not next_am.restore(data.get("antimemetic", next_am.snapshot())):
		return false
	if not observation_fixture and next_am.stage != 0:
		return false
	var next_social := Social.new()
	var next_oni: Variant = data.get("oni_route_index", 0)
	var next_flute: Variant = data.get("flute_owned", false)
	var next_prism: Variant = data.get("prism_active", false)
	var next_music_scale: Variant = data.get("music_scale", 0.0)
	var next_attraction := ActiveDuration.new(ATTRACTION_SECONDS)
	if data.has("social") and not next_social.restore(data["social"], next_evening["stage"] > 0):
		return false
	if not next_flute is bool or not next_prism is bool or (next_prism and not next_social.prism_owned) \
			or typeof(next_oni) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(next_oni)) \
			or float(next_oni) != floorf(float(next_oni)) or int(next_oni) < 0 or int(next_oni) >= Visits.ROUTE.size() \
			or typeof(next_music_scale) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(next_music_scale)) \
			or (float(next_music_scale) != 0.0 and (not next_flute or float(next_music_scale) < 0.5 or float(next_music_scale) > 2.0)) \
			or not next_attraction.restore(data.get("music_attraction", 0.0)) or (not next_flute and next_attraction.remaining > 0.0):
		return false
	# C6 is an independent discovery, not an ordinary friendship requirement.
	if (next_evening["stage"] > 0 and not next_social.can_restore_evening()) or (next_evening["tamagotchi"] and not next_social.meetings.has("LEIA")):
		return false
	var next_hourglass: Variant = data.get("hourglass_owned", false)
	var next_flask: Variant = data.get("flask_state", 0)
	var next_recipe: Variant = data.get("flask_effect", "")
	var next_flask_override: Variant = data.get("flask_override")
	var next_portion: Variant = data.get("flask_portion", {})
	var next_magic := WandMagic.new()
	var magic_raw: Variant = data.get("wand_magic", {"selected": 0, "cooldowns": [0.0, 0.0, 0.0, 0.0], "shot": {}})
	if not next_magic.restore(magic_raw) or (not observation_fixture and data.has("wand_magic")):
		return false
	var next_effort: Variant = data.get("player_effort", {"mana": RESOURCE_MAX, "stamina": RESOURCE_MAX})
	if not next_effort is Dictionary or next_effort.size() != 2:
		return false
	for value in [next_effort.get("mana"), next_effort.get("stamina")]:
		if not _valid_effect_duration(value, RESOURCE_MAX):
			return false
	var next_vortex: Variant = data.get("alchemy_vortex", {})
	if (alchemy_vortex != null and not alchemy_vortex.valid_snapshot(next_vortex, data["entities"])) \
			or (alchemy_vortex == null and next_vortex != {}):
		return false
	var next_supports: Variant = data.get("alchemy_supports", [])
	if (alchemy_supports != null and not alchemy_supports.valid_snapshot(next_supports)) \
			or (alchemy_supports == null and next_supports != []):
		return false
	var next_garden: Variant = data.get("alchemy_garden", {})
	if not AlchemyGarden.valid_snapshot(next_garden) or (garden == null and not next_garden.is_empty()):
		return false
	var next_mist: Variant = data.get("alchemy_mist", [])
	if not AlchemyMist.valid_snapshot(next_mist, _entity_location) or (mist == null and not next_mist.is_empty()):
		return false
	if not next_portion is Dictionary:
		return false
	if not next_portion.is_empty() and (next_flask == 0 or not FlaskPortion.valid_snapshot(next_portion)):
		return false
	if next_flask_override != null and (next_recipe == "" or not ConsumableProfile.valid_effects(next_flask_override, false)):
		return false
	var next_experience: Variant = data.get("mia_experienced", false)
	var next_mia_step: Variant = data.get("mia_route_step", 0)
	var next_cave_experience: Variant = data.get("mia_cave_experience", MiaCaveExperience.ARRIVAL)
	var next_lab_ice := ActiveDuration.new(ICE_DURATION_LIMIT)
	if not next_hourglass is bool or not next_experience is bool or not next_recipe is String \
			or typeof(next_flask) not in [TYPE_INT, TYPE_FLOAT] or float(next_flask) not in [0.0, 1.0, 2.0] \
			or typeof(next_mia_step) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(next_mia_step)) \
			or float(next_mia_step) != floorf(float(next_mia_step)) or int(next_mia_step) < 0 or int(next_mia_step) > Life.MIA_ROUTE.size() \
		or typeof(next_cave_experience) not in [TYPE_INT, TYPE_FLOAT] \
		or float(next_cave_experience) not in [0.0, 1.0, 2.0, 3.0] \
		or (next_flask == 0 and next_cave_experience != MiaCaveExperience.ARRIVAL) \
			or (next_recipe != "" and (next_flask == 0 or next_recipe not in AlchemyPanel.IMPLEMENTED)) \
			or (next_flask > 0 and not next_experience) or not next_lab_ice.restore(data.get("lab_ice", 0.0)):
		return false
	var next_hero_profile := HeroProfile.new()
	var completed := HeroProfile.completed_branches(next_yuki.ownership, int(next_flask), next_ori.ownership, next_evening["tamagotchi"], next_am.stage, next_social.oni_profile_unlocked())
	if not next_hero_profile.restore(data.get("hero_profile", HeroProfile.LUNA), completed):
		return false
	if not observation_fixture and next_hero_profile.active != HeroProfile.LUNA:
		return false
	var next_eyes: Variant = data.get("luna_eyes_open", true)
	var raw_facing: Variant = data.get("luna_facing", [0.0, 1.0])
	if not next_eyes is bool or not raw_facing is Array or raw_facing.size() != 2:
		return false
	for coordinate in raw_facing:
		if typeof(coordinate) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(coordinate)):
			return false
	var next_facing := Vector2(float(raw_facing[0]), float(raw_facing[1]))
	if not is_equal_approx(next_facing.length(), 1.0):
		return false
	var next_lake_elapsed: Variant = data.get("lake_elapsed", 0.0)
	var next_lake_entered: Variant = data.get("lake_entered", false)
	if not next_lake_entered is bool or typeof(next_lake_elapsed) not in [TYPE_INT, TYPE_FLOAT] \
			or not is_finite(float(next_lake_elapsed)) or float(next_lake_elapsed) < 0.0 \
			or float(next_lake_elapsed) > LAKE_INTERVAL:
		return false
	var next_duplicate: Variant = data.get("duplicate_elapsed", 0.0)
	if typeof(next_duplicate) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(next_duplicate)) \
			or float(next_duplicate) < 0.0 or float(next_duplicate) > DUPLICATE_INTERVAL:
		return false
	var next_world_haste := ActiveDuration.new(ConsumableProfile.WORLD_HASTE_LIMIT)
	if not next_world_haste.restore(data.get("world_haste", 0.0)) or (not observation_fixture and next_world_haste.remaining > 0.0):
		return false
	var next_glow := ActiveDuration.new(GLOW_SECONDS)
	var next_bubble := ActiveDuration.new(BUBBLE_SECONDS)
	var next_started: Variant = data.get("bubble_started", false)
	if not next_started is bool or not next_bubble.restore(data.get("alchemy_bubble", 0.0)) \
			or (next_started and next_bubble.remaining <= 0.0):
		return false
	if not next_glow.restore(data.get("alchemy_glow", 0.0)):
		return false
	var next_house_phase: Variant = data.get("coast_house_phase", WorldClock.Phase.EVENING)
	if typeof(next_house_phase) not in [TYPE_INT, TYPE_FLOAT] or float(next_house_phase) not in [0.0, 1.0, 2.0, 3.0]:
		return false
	if data.has("world_clock") and not next_clock.restore(data["world_clock"]):
		return false
	var access_data: Variant = island.get("access")
	var projection_data: Variant = island.get("projection")
	var food: Variant = island.get("has_donut")
	var refill: Variant = island.get("donut_refill")
	var step: Variant = island.get("retreat_step")
	if not access_data is Dictionary or not next_access.restore(access_data) \
			or not projection_data is Dictionary or not next_projection.restore(projection_data) \
			or not food is bool:
		return false
	var pair := WandPair.new()
	var legacy_held := WandPair.ORIGINAL if next_projection.carried else ""
	var wand_data: Variant = data.get("wand_pair", {"held": legacy_held, "retained": WandPair.ORIGINAL, "duplicate": {}})
	if not pair.restore(next_projection, wand_data):
		return false
	if not next_magic.align_restored_pair(pair, not magic_raw.has("loadouts")):
		return false
	if pair.duplicate != null and (not _valid_ground_wand(pair.original) or not _valid_ground_wand(pair.duplicate)):
		return false
	if typeof(refill) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(refill)) \
			or float(refill) < 0.0 or float(refill) > DONUT_REFILL_SECONDS:
		return false
	if typeof(step) not in [TYPE_INT, TYPE_FLOAT] or float(step) not in [-1.0, 0.0, 1.0, 2.0]:
		return false
	var meadow_state: Variant = data.get("meadows", {"ice_remaining": 0.0})
	if not meadow_state is Dictionary:
		return false
	var next_ice := ActiveDuration.new(ICE_DURATION_LIMIT)
	if not next_ice.restore(meadow_state.get("ice_remaining")):
		return false
	var layout: Variant = meadow_state.get("layout_version", 1)
	if typeof(layout) not in [TYPE_INT, TYPE_FLOAT] or float(layout) not in [1.0, 2.0]:
		return false
	var fridge_found := false
	var yeti_found := false
	for state in states:
		if state is Dictionary:
			fridge_found = fridge_found or (state.get("id") == FRIDGE_ID and state.get("category") == "fridge")
			yeti_found = yeti_found or (state.get("id") == BRIDGE_YETI_ID and state.get("category") == "yeti")
	if not fridge_found or not yeti_found:
		return false
	var candidate := data
	var next_shell_collection: Variant = data.get("shell_collection", {"ready": false, "delivered": false})
	if not next_shell_collection is Dictionary or next_shell_collection.size() != 2 or not next_shell_collection.get("ready") is bool or not next_shell_collection.get("delivered") is bool or (next_shell_collection["delivered"] and not next_shell_collection["ready"]):
		return false
	if observation_fixture:
		var shell_ids := {}
		for entry in states:
			if not entry is Dictionary:
				return false
			var identity: Variant = entry.get("id")
			if not identity is String:
				return false
			if identity == ShellCollection.OCTOPUS or identity.begins_with(ShellCollection.NATURAL_PREFIX) or identity.begins_with(ShellCollection.COPY_PREFIX):
				if not next_shell_collection["ready"] or shell_ids.has(identity):
					return false
				if identity == ShellCollection.OCTOPUS:
					if entry.get("category") != "octopus":
						return false
				elif not ShellCollection.is_shell(identity) or entry.get("category") != "prop":
					return false
				shell_ids[identity] = true
		if next_shell_collection["ready"]:
			if not shell_ids.has(ShellCollection.OCTOPUS):
				return false
			for index in range(1, ShellCollection.REQUIRED + 1):
				if not shell_ids.has(ShellCollection.natural_id(index)):
					return false
		for index in range(1, WAND_COPY_LIMIT + 1):
			if shell_ids.has(ShellCollection.COPY_PREFIX + str(index)) and states.any(func(entry): return entry.get("id") == WAND_COPY_PREFIX + str(index)):
				return false
	if float(layout) == 1.0:
		candidate = data.duplicate(true)
		for entry in _initial_meadow_states:
			if not data.has("meadows") or entry["id"] == Meadows.PLANK_ID:
				candidate["entities"].append(entry)
	# Add only missing authored individuals to legacy profiles, preserving any
	# existing state; never regenerate on a current-format load.
	if not candidate.has("quiet_meadow_layout"):
		if _initial_quiet_states.size() != Meadows.QUIET_FAUNA.size():
			return false
		candidate = candidate.duplicate(true)
		for entry in _initial_quiet_states:
			if not candidate["entities"].any(func(saved): return saved.get("id") == entry["id"]):
				candidate["entities"].append(entry.duplicate(true))
	elif candidate["quiet_meadow_layout"] != 1:
		return false
	if observation_fixture:
		var quiet_version: Variant = candidate.get("quiet_regions_layout", 0)
		if typeof(quiet_version) not in [TYPE_FLOAT, TYPE_INT] or float(quiet_version) not in [0.0, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0]:
			return false
		if int(quiet_version) < QuietRegions.LAYOUT_VERSION:
			if _initial_quiet_region_states.size() != QuietRegions.FAUNA.size():
				return false
			candidate = candidate.duplicate(true)
			for entry in _initial_quiet_region_states:
				var identity: String = entry["id"]
				var introduced := 1
				if identity == QuietRegions.GROTTO_CRAB:
					introduced = 8
				elif identity in SootHouse.IDS:
					introduced = 5
				elif identity in QuietRegions.FROG_IDS:
					introduced = 4
				elif identity == QuietRegions.SONGBIRD_NEIGHBOR:
					introduced = 3
				elif identity in QuietRegions.V2_FAUNA_IDS:
					introduced = 2
				if int(quiet_version) >= introduced:
					continue
				if not candidate["entities"].any(func(saved): return saved.get("id") == entry["id"]):
					candidate["entities"].append(entry.duplicate(true))
	if observation_fixture and ecology_fixture:
		if not candidate.has("crystal_fauna_layout"):
			if _initial_mirror_state.is_empty():
				return false
			candidate = candidate.duplicate(true)
			candidate["entities"].append(_initial_mirror_state.duplicate(true))
		elif candidate["crystal_fauna_layout"] != 1:
			return false
	if observation_fixture:
		var lake_layout: Variant = candidate.get("lake_layout", 0)
		if typeof(lake_layout) not in [TYPE_INT, TYPE_FLOAT] or float(lake_layout) not in [0.0, 1.0, 2.0]:
			return false
		if lake_layout < 2:
			if _initial_valley_stones.size() != 2:
				return false
			candidate = candidate.duplicate(true)
			for entry in _initial_valley_stones:
				if lake_layout == 1 and entry["id"] != Valley.RAIN_STONE_ID:
					continue
				if not candidate["entities"].any(func(saved): return saved.get("id") == entry["id"]):
					candidate["entities"].append(entry.duplicate(true))
	if observation_fixture:
		var coastal_layout: Variant = candidate.get("coastal_life_layout", 0)
		if coastal_layout in [0, 1]:
			if not _initial_life_states.any(func(entry): return entry["id"] == CoastUnderside.SHELL_ID):
				return false
			candidate = candidate.duplicate(true)
			for entry in _initial_life_states:
				if coastal_layout == 1 and entry["id"] != CoastUnderside.SHELL_ID:
					continue
				if not candidate["entities"].any(func(saved): return saved["id"] == entry["id"]):
					candidate["entities"].append(entry.duplicate(true))
		elif coastal_layout != 2:
			return false
		if not candidate["entities"].any(func(entry): return entry["id"] == CoastUnderside.SHELL_ID and entry["category"] == "prop"):
			return false
	if observation_fixture:
		if not candidate.has("friend_layout"):
			if _initial_oni.is_empty():
				return false
			candidate = candidate.duplicate(true)
			candidate["entities"].append(_initial_oni.duplicate(true))
		elif candidate["friend_layout"] != 1:
			return false
	if observation_fixture:
		if not candidate.has("city_layout"):
			if _initial_city_states.size() != City.DEFINITIONS.size():
				return false
			candidate = candidate.duplicate(true)
			for entry in _initial_city_states:
				candidate["entities"].append(entry.duplicate(true))
		elif candidate["city_layout"] != 1:
			return false
		var f2_version: Variant = candidate.get("f2_food_layout", 0)
		if typeof(f2_version) not in [TYPE_FLOAT, TYPE_INT] or float(f2_version) not in [0.0, 1.0, 2.0]:
			return false
		if int(f2_version) < 2:
			if _initial_f2_food_states.size() != 3:
				return false
			candidate = candidate.duplicate(true)
			for initial in _initial_f2_food_states:
				if (int(f2_version) == 0 or initial["id"] == FAIRY_POLLEN) and not candidate["entities"].any(func(entry): return entry.get("id") == initial["id"]):
					candidate["entities"].append(initial.duplicate(true))
		var door_version: Variant = candidate.get("luna_door_layout", 0)
		if typeof(door_version) not in [TYPE_FLOAT, TYPE_INT] or float(door_version) not in [0.0, float(LunaDoor.LAYOUT_VERSION)]:
			return false
		if int(door_version) == 0:
			if candidate["entities"].any(func(entry): return entry.get("id") == LunaDoor.ID):
				return false
			var original := LunaDoor.migrate_legacy(_initial_luna_door, next_tools.owned.has(LunaDoor.TOOL_KEY), next_door)
			if original.is_empty():
				return false
			candidate = candidate.duplicate(true)
			candidate["entities"].append(original)
		else:
			if not candidate["entities"].any(func(entry): return entry.get("id") == LunaDoor.ID and entry.get("category") == "prop"):
				return false
	if observation_fixture:
		if not candidate.has("yuki_layout"):
			if _initial_yuki_fridge.is_empty():
				return false
			candidate = candidate.duplicate(true)
			if not candidate["entities"].any(func(entry): return entry.get("id") == YUKI_FRIDGE):
				candidate["entities"].append(_initial_yuki_fridge.duplicate(true))
		elif candidate["yuki_layout"] != 1:
			return false
		for rule in next_yuki.rules:
			if not rule["host"].is_empty() and not candidate["entities"].any(func(entry): return entry.get("id") == rule["host"] and entry.get("category") in ["fridge", "prop", "cat", "fox", "ray", "trollik", "crab", "turtle", "mirror_snail"]):
				return false
		var cats := 0
		for entry in candidate["entities"]:
			if str(entry.get("id", "")).begins_with(YUKI_CAT_PREFIX):
				var suffix: String = str(entry["id"]).trim_prefix(YUKI_CAT_PREFIX)
				if not suffix.is_valid_int() or int(suffix) < 1 or int(suffix) > next_yuki.spawn_serial or entry.get("category") != "cat":
					return false
				cats += 1
		if cats > _entity_limit() or cats > next_yuki.spawn_serial:
			return false
		if not candidate["entities"].any(func(entry): return entry.get("id") == PASSERBY):
			if candidate.has("city_tools") or _initial_passerby.is_empty():
				return false
			candidate = candidate.duplicate(true)
			candidate["entities"].append(_initial_passerby.duplicate(true))
		for entry in candidate["entities"]:
			if entry.get("id") == PASSERBY and entry.get("category") != ("mouse" if next_tools.mouse_size > 0.0 else "resident"):
				return false
		for id in next_tools.cat_sizes:
			if not candidate["entities"].any(func(entry): return entry.get("id") == id and entry.get("category") == "cat"):
				return false
		for id in next_tools.stamped:
			if "REALITY_STAMP" not in next_tools.owned or not candidate["entities"].any(func(entry): return entry.get("id") == id and entry.get("category") in OriCatalog.FORMS):
				return false
	if observation_fixture and ecology_fixture:
		if not candidate.has("ori_layout"):
			if _initial_ori_states.size() != 3:
				return false
			candidate = candidate.duplicate(true)
			for initial in _initial_ori_states:
				if not candidate["entities"].any(func(entry): return entry.get("id") == initial["id"]):
					candidate["entities"].append(initial.duplicate(true))
		elif candidate["ori_layout"] != 1:
			return false
		var created := 0
		for entry in candidate["entities"]:
			if str(entry.get("id", "")).begins_with(ORI_CREATED_PREFIX):
				var suffix: String = str(entry["id"]).trim_prefix(ORI_CREATED_PREFIX)
				if not suffix.is_valid_int() or int(suffix) < 1 or int(suffix) > next_ori.serial or entry.get("category") not in next_ori.known:
					return false
				created += 1
		if created != next_ori.serial:
			return false
		if not next_ori.order_id.is_empty() and not candidate["entities"].any(func(entry): return entry.get("id") == next_ori.order_id and entry.get("category") in OriCatalog.FORMS):
			return false
	if observation_fixture:
		if not candidate.has("friend_extra_layout"):
			if _initial_friend_extra.size() != FRIEND_EXTRA.size():
				return false
			candidate = candidate.duplicate(true)
			for initial in _initial_friend_extra:
				if not candidate["entities"].any(func(entry): return entry.get("id") == initial["id"]):
					candidate["entities"].append(initial.duplicate(true))
		elif candidate["friend_extra_layout"] != 1:
			return false
	if observation_fixture:
		var am_version: Variant = candidate.get("am_layout", 0)
		if am_version in [0, 1, 2, 3]:
			if _initial_am_states.size() != _am_definitions.size() + CityInfrastructure.CUPS.size():
				return false
			candidate = candidate.duplicate(true)
			for initial in _initial_am_states:
				if am_version == 3 and initial["id"] != ForestUnderside.GLADE_EMOT:
					continue
				if not candidate["entities"].any(func(entry): return entry.get("id") == initial["id"]):
					candidate["entities"].append(initial.duplicate(true))
		elif am_version != 4:
			return false
	if observation_fixture:
		if not candidate.has("highland_layout"):
			if _initial_highland_states.size() != 2:
				return false
			candidate = candidate.duplicate(true)
			for initial in _initial_highland_states:
				if not candidate["entities"].any(func(entry): return entry.get("id") == initial["id"]):
					candidate["entities"].append(initial.duplicate(true))
		elif candidate["highland_layout"] == 1:
			candidate = candidate.duplicate(true)
			for entry in candidate["entities"]:
				if entry is Dictionary and entry.get("id") == Mountain.RAY_ID and entry.get("dynamics") is Dictionary:
					var old_mass: Variant = entry["dynamics"].get("mass")
					if typeof(old_mass) in [TYPE_INT, TYPE_FLOAT] and is_equal_approx(float(old_mass), 1.2):
						entry["dynamics"]["mass"] = Mountain.RAY_MASS
		elif candidate["highland_layout"] != 2:
			return false
	if observation_fixture:
		if not candidate.has("anomaly_layout"):
			if _initial_anomaly_states.size() != Anomaly.DEFINITIONS.size():
				return false
			candidate = candidate.duplicate(true)
			for initial in _initial_anomaly_states:
				if not candidate["entities"].any(func(entry): return entry.get("id") == initial["id"]):
					candidate["entities"].append(initial.duplicate(true))
		elif candidate["anomaly_layout"] != 1:
			return false
	if fairy_realm != null and not candidate.has("fairy_realm"):
		if fairy_realm.initial_residents.size() != 2:
			return false
		candidate = candidate.duplicate(true)
		for initial in fairy_realm.initial_residents:
			if not candidate["entities"].any(func(entry): return entry.get("id") == initial["id"]):
				candidate["entities"].append(initial.duplicate(true))
	if waterfall_guardian != null:
		if not candidate.has("guardian_layout"):
			if waterfall_guardian.initial_guard.is_empty():
				return false
			candidate = candidate.duplicate(true)
			if not candidate["entities"].any(func(entry): return entry.get("id") == WaterfallGuardian.ID):
				candidate["entities"].append(waterfall_guardian.initial_guard.duplicate(true))
		elif candidate["guardian_layout"] != 1:
			return false
		if observation_fixture:
			var reward_layout: Variant = candidate.get("guardian_reward_layout", 0)
			if not CityTools.number(reward_layout, 0.0, 1.0) or float(reward_layout) != floorf(float(reward_layout)):
				return false
			var originals := 0
			for entry in candidate["entities"]:
				if entry is Dictionary and entry.get("id") == WaterfallGuardian.COMPASS_ID:
					if entry.get("category") != "prop" or entry.get("label") != WaterfallGuardian.COMPASS_LABEL:
						return false
					originals += 1
			if int(reward_layout) == 0 and not next_highland.compass_owned and originals == 0:
				if waterfall_guardian.initial_compass.is_empty():
					return false
				candidate = candidate.duplicate(true)
				candidate["entities"].append(waterfall_guardian.initial_compass.duplicate(true))
				originals = 1
			if originals != (0 if next_highland.compass_owned else 1):
				return false
	if observation_fixture and not candidate.has("axolotl_layout"):
		if _initial_axolotls.size() != Valley.AXOLOTLS.size():
			return false
		candidate = candidate.duplicate(true)
		for initial: Dictionary in _initial_axolotls:
			if not candidate["entities"].any(func(entry): return entry.get("id") == initial["id"]):
				candidate["entities"].append(initial.duplicate(true))
	elif observation_fixture and candidate["axolotl_layout"] != 1:
		return false
	var plank: Dictionary = {}
	for state in candidate["entities"]:
		if state is Dictionary and state.get("id") == Meadows.PLANK_ID and state.get("category") == "prop":
			plank = state
			break
	if plank.is_empty():
		return false
	# A saved conditional contact is re-evaluated with the restored observer.
	# Temporarily permit the physical span and open doorway for candidate validation.
	var previous_door := _crystal_door_solid
	var previous_w8_open := _w8_open
	var previous_w8_wall := _walls.has(W8.SEAM)
	var previous_passages := {}
	var previous_mountain_gaze := Vector2i.ZERO
	var previous_luma_door := true
	if observation_fixture:
		var saved_point := Vector2.INF
		for entry in candidate["entities"]:
			if entry is Dictionary and entry.get("id") == ENTITY_ID:
				var raw: Variant = entry.get("position")
				if raw is Array and raw.size() == 2 and typeof(raw[0]) in [TYPE_INT, TYPE_FLOAT] and typeof(raw[1]) in [TYPE_INT, TYPE_FLOAT]:
					saved_point = Vector2(float(raw[0]), float(raw[1]))
		if not saved_point.is_finite():
			return false
		_set_w8_open(pair.outside_all_on_plane(saved_point))
		for passage in [forest_underside, coast_underside, mountain_h7, luma_underside]:
			if passage != null:
				previous_passages[passage] = passage.state()
				passage.stage_save(pair, saved_point, candidate["entities"])
		if mountain_h7 != null:
			previous_mountain_gaze = mountain_h7.gaze_state()
			mountain_h7.apply_gaze_state(Vector2i(1, 0))
		if luma_observation != null:
			previous_luma_door = luma_observation.door_solid()
			luma_observation.set_door(false)
	var previous_bridge := _surfaces.has(Crystal.BRIDGE)
	var previous_coast_bridge := _surfaces.has(CoastExtra.BRIDGE)
	var previous_edge_surfaces: Array[Dictionary] = []
	if observation_fixture:
		edge_span.clear_support(_surfaces)
		next_span.update_support(_surfaces)
		for surface in [Edge.R07, Edge.BRIDGE]:
			if _surfaces.has(surface):
				previous_edge_surfaces.append(surface)
			else:
				_surfaces.append(surface)
	var previous_mountain_bridge := _surfaces.has(Mountain.CAMERA_BRIDGE)
	var previous_luma_roof := _surfaces.has(LumaObservation.ROOF_BRIDGE)
	if observation_fixture and not previous_luma_roof:
		_surfaces.append(LumaObservation.ROOF_BRIDGE)
	if observation_fixture and not previous_mountain_bridge:
		_surfaces.append(Mountain.CAMERA_BRIDGE)
	if observation_fixture:
		if not previous_coast_bridge:
			_surfaces.append(CoastExtra.BRIDGE)
		_set_crystal_door(false)
		if not previous_bridge:
			_surfaces.append(Crystal.BRIDGE)
	var previous_lab_ice := _lab_ice.remaining
	_lab_ice.restore(next_lab_ice.remaining)
	if electro != null:
		electro.clear_flash()
	var previous_ice := ice_remaining
	var previous_plank := _plank_surface
	_ice_duration.restore(next_ice.remaining)
	_set_plank_surface(_saved_plank_surface(plank))
	var previous_realm := {}
	if fairy_realm != null:
		previous_realm = fairy_realm.snapshot()
		fairy_realm.stage_snapshot(next_realm)
	var previous_depths := {}
	if forest_depths != null:
		previous_depths = forest_depths.snapshot()
		forest_depths.restore(next_depths)
	var previous_supports: Array[Dictionary] = []
	if alchemy_supports != null:
		previous_supports = alchemy_supports.snapshot()
		alchemy_supports.restore(next_supports)
	var previous_ruin := _time_ruin != null and _time_ruin.standing
	if _time_ruin != null:
		_time_ruin.apply_state(next_ruin)
	if _city_infrastructure != null:
		_city_infrastructure.stage_lift(candidate["entities"])
	_restoring_legacy_cave = observation_fixture and int(schema) < CAVE_CLEARANCE_SCHEMA
	var restored := super.apply_snapshot(candidate)
	_restoring_legacy_cave = false
	if not restored:
		if _city_infrastructure != null:
			_city_infrastructure.sync()
		if _time_ruin != null:
			_time_ruin.apply_state(previous_ruin)
		if alchemy_supports != null:
			alchemy_supports.restore(previous_supports)
		if forest_depths != null:
			forest_depths.restore(previous_depths)
		for passage in previous_passages:
			passage.apply_state(previous_passages[passage])
		if mountain_h7 != null:
			mountain_h7.apply_gaze_state(previous_mountain_gaze)
		if luma_observation != null:
			luma_observation.set_door(previous_luma_door)
		if fairy_realm != null:
			fairy_realm.stage_snapshot(previous_realm)
			fairy_realm.finish_snapshot()
		_lab_ice.restore(previous_lab_ice)
		_ice_duration.restore(previous_ice)
		_set_plank_surface(previous_plank)
		if observation_fixture:
			_set_w8_open(previous_w8_open)
			if not previous_w8_wall:
				_walls.erase(W8.SEAM)
				_w8_wall.collision_layer = 0
			_set_crystal_door(previous_door)
			if not previous_bridge:
				_surfaces.erase(Crystal.BRIDGE)
			if not previous_coast_bridge:
				_surfaces.erase(CoastExtra.BRIDGE)
			if not previous_mountain_bridge:
				_surfaces.erase(Mountain.CAMERA_BRIDGE)
			if not previous_luma_roof:
				_surfaces.erase(LumaObservation.ROOF_BRIDGE)
			next_span.clear_support(_surfaces)
			edge_span.update_support(_surfaces)
			for surface in [Edge.R07, Edge.BRIDGE]:
				if not previous_edge_surfaces.has(surface):
					_surfaces.erase(surface)
		return false
	_end_portal_journey()
	_cancel_cursor_drag()
	if wand_spatial != null:
		wand_spatial.clear_transient()
	if backpack != null:
		backpack.end_session(false)
		backpack.restore(data.get("backpack", {}))
	_cursor_flags = next_cursor.duplicate()
	player_mana = float(next_effort["mana"])
	player_stamina = float(next_effort["stamina"])
	sprint_requested = false
	_sprint_exhausted = false
	_restore_flask_portion(next_portion)
	wand_magic = next_magic
	_restore_wand_shot(magic_raw["shot"])
	if alchemy_vortex != null:
		alchemy_vortex.restore(next_vortex)
	if gust != null:
		gust.clear()
	_phase_history = next_phase_history
	if spatial_shift != null:
		var ids := entities.list_ids()
		_phase_history.keep_live(ids)
		for identity in ids:
			var body := entities.get_entity(identity) as EntityBody
			_phase_history.bind(identity, body.get_instance_id(), _phase_scene(body.position))
		spatial_shift.clear()
	if mist != null:
		mist.restore(next_mist)
	if garden != null:
		garden.restore(next_garden)
		_update_garden(entities.list_ids(), 0)
	if music_pavilion != null:
		music_pavilion.restore(next_pavilion_origin)
	if waterfall_guardian != null:
		waterfall_guardian.restore()
	shell_collection_ready = next_shell_collection["ready"]
	shell_collection_delivered = next_shell_collection["delivered"]
	game_mode = next_game_mode
	_reset_window_frame()
	_update_window_visual()
	city_tools = next_tools
	luna_door_session = next_door
	_tick_stamps(0.0)
	if is_instance_valid(_city_tool_panel):
		_city_tool_panel.hide()
	ori = next_ori
	_active_city_tool = "wand" if observation_fixture else ""
	if is_instance_valid(_ori_panel):
		_ori_panel.hide()
	yuki = next_yuki
	if is_instance_valid(_yuki_panel):
		_yuki_panel.hide()
	city_bench_active = next_bench
	city_bench_step = int(next_bench_step)
	city_bench_observed = next_bench_seen
	city_ray_settled = next_ray
	social = next_social
	hero_profile = next_hero_profile
	$Interface/ProfilePortrait.text = HeroProfile.NAMES[hero_profile.active]
	if is_instance_valid(_profile_panel):
		_profile_panel.hide()
	antimemetic = next_am
	highland = next_highland
	edge = next_edge
	edge_span = next_span
	anomalies = next_anomalies
	_forward_remaining = 0.0
	_forward_behavior = ""
	_time_address = ""
	ghost_offer = ""
	_tick_edge(0.0)
	_mountain_echo = 0.0
	_sync_highland_forces()
	_update_local_camera()
	_camera.reset_smoothing()
	_sync_mountain_bridge()
	_am_tracks.clear()
	_am_echo_id = ""
	_am_echo_remaining = 0.0
	if is_instance_valid(_am_audio):
		_am_audio.stop()
	_sync_antimemetic_visibility()
	leia_turtle_seen = next_evening["turtle_seen"]
	leia_free = next_evening["leia_free"]
	tamagotchi_owned = next_evening["tamagotchi"]
	_selecting_world_pet = false
	_world_pet_id = next_world_pet.get("id", "")
	_created_pet_id = next_created_id
	_created_pet_serial = next_created_serial
	var previous_personal := entities.get_entity(_leia_care.personal_id) as EntityBody
	if is_instance_valid(previous_personal): previous_personal.set_capsule_care(false)
	_leia_care = next_leia_care
	var next_personal := entities.get_entity(_leia_care.personal_id) as EntityBody
	if is_instance_valid(next_personal): next_personal.set_capsule_care(true,_leia_care.energy,_leia_care.mood)
	_tamagotchi_care = next_care
	var restored_companion := _active_companion()
	if restored_companion != null:
		restored_companion.companion_owner = ENTITY_ID
		restored_companion.companion_mood = _tamagotchi_care.mood
		var stowed: bool = next_world_pet.get("stowed", next_recalled)
		if stowed and _companion_storage_is_safe(restored_companion):
			_place_friend(restored_companion, SPAWN, 0.0)
		restored_companion.set_stowed(stowed)
	if is_instance_valid(_tamagotchi_panel):
		_tamagotchi_panel.hide()
	if is_instance_valid(_leia_capsule_panel):
		_leia_capsule_panel.hide()
	if is_instance_valid(_leia_capsule_arc):
		_leia_capsule_arc.queue_free()
		_leia_capsule_arc = null
	evening_stage = int(next_evening["stage"])
	evening_origins = next_evening["origins"].duplicate(true)
	_sync_leia_pose()
	_evening_delay = CAFE_GATHER_SECONDS
	if is_instance_valid(_evening_panel):
		_evening_panel.hide()
	oni_route_index = int(next_oni)
	flute_owned = next_flute
	prism_active = next_prism
	_music_original_scale = float(next_music_scale)
	_attraction.restore(next_attraction.remaining)
	_stop_songbird()
	_songbird_rest = 1.5
	music_focus = false
	music.clear()
	hourglass_owned = next_hourglass
	flask_state = int(next_flask)
	flask_effect = next_recipe
	flask_override = next_flask_override.duplicate(true) if next_flask_override != null else null
	mia_experienced = next_experience
	mia_route_step = int(next_mia_step)
	mia_cave_experience = int(next_cave_experience) as MiaCaveExperience
	_duplicate_elapsed = float(next_duplicate)
	_lake_elapsed = float(next_lake_elapsed)
	_lake_entered = next_lake_entered
	crystal_observer.luna_eyes_open = next_eyes
	crystal_observer.facing = next_facing
	_sync_crystal_observation()
	if fairy_realm != null:
		fairy_realm.finish_snapshot()
	if meadow_well != null:
		meadow_well.restore(next_well)
	access = next_access
	wand_pair = pair
	projection = wand_pair.active()
	_wand_hold = 0.0
	_wand_tab_pending = false
	_wand_editor_target = ""
	_hack_editor_body = null
	_sync_w8()
	if forest_underside != null:
		forest_underside.sync()
	if coast_underside != null:
		coast_underside.tick(0.0)
	if mountain_h7 != null:
		mountain_h7.sync()
	if luma_underside != null:
		luma_underside.sync()
	queue_redraw()
	coast_house_phase = int(next_house_phase)
	soot_gift_position = next_soot_gift
	soot_delivery_origin = next_soot_delivery
	_soot_trust_time = 0.0
	_world_haste.restore(next_world_haste.remaining)
	_alchemy_glow.restore(next_glow.remaining)
	_alchemy_bubble.restore(next_bubble.remaining)
	_bubble_started = next_started
	actor.temporary_swim = next_bubble.remaining > 0.0
	if _alchemy_panel != null:
		_alchemy_panel.hide()
	if _consumable_editor != null:
		_consumable_editor.hide()
	_update_alchemy_light()
	world_clock.restore(next_clock.snapshot())
	_update_world_light()
	if _city_infrastructure != null:
		_city_infrastructure.lit = int(lit)
		_city_infrastructure._lift_time = float(lift_phase)
		_city_infrastructure.sync()
	has_donut = food
	donut_refill = float(refill)
	retreat_step = int(step)
	_was_at_bank = _at_forest_bank()
	if ancient_console != null:
		ancient_console.close()
	_connect_bridge_body()
	_configure_plank_marker(entities.get_entity(Meadows.PLANK_ID) as EntityBody)
	_update_local_camera()
	_camera.reset_smoothing()
	return true


# Validate old bodies using the normal restored footprint, then move only
# positions or safe anchors intersecting the new W2 ledge.
func _valid_world_pet_snapshot(pet: Variant, data: Dictionary, states: Array) -> bool:
	if not pet is Dictionary:
		return false
	if pet.is_empty():
		return true
	var identity: Variant = pet.get("id")
	if pet.size() != 2 or not identity is String or not identity.is_valid_identifier() or not pet.get("stowed") is bool:
		return false
	if identity in data.get("backpack", {}).get("items", []):
		return false
	var vortex: Variant = data.get("alchemy_vortex", {})
	if pet["stowed"] and vortex is Dictionary and vortex.get("captured", []) is Array and identity in vortex.get("captured", []):
		return false
	var found := false
	for entry in states:
		if not entry is Dictionary:
			return false
		var attachment: Variant = entry.get("attachment")
		if pet["stowed"] and attachment is Dictionary and attachment.get("carrier_id") == identity:
			return false
		if entry.get("id") != identity:
			continue
		if not entry.get("category") is String or not (_world_pet_species(identity,entry["category"])
				or (pet["stowed"] and _capsule_wildlife(identity,entry["category"]) and entry.get("life") is Dictionary and entry["life"].get("alive") == true)):
			return false
		if pet["stowed"] and (not attachment is Dictionary or attachment.get("carrier_id") != "" \
				or not entry.get("motion") is Dictionary or entry["motion"].get("grounded") != true \
				or not entry.get("life") is Dictionary or entry["life"].get("alive") != true):
			return false
		found = true
	return found


func _restore_body_state(body: ElevationBody, state: Dictionary) -> bool:
	var forest_emot := body.entity_id == AM.CURIOUS
	if not _restoring_legacy_cave and not forest_emot:
		return super._restore_body_state(body, state)
	var motion_state: Variant = state.get("motion")
	if not motion_state is Dictionary:
		return super._restore_body_state(body, state)
	var clearance := _f3_emot_bank_clearance if forest_emot else _legacy_cave_clearance
	var point: Vector2 = clearance.call(body, state.get("position"), motion_state.get("elevation"),
		motion_state.get("grounded") == true)
	var anchor: Variant = motion_state.get("anchor")
	var safe: Vector2 = clearance.call(body, anchor, anchor[2], true) if anchor is Array and anchor.size() == 3 else Vector2.INF
	if not point.is_finite() and not safe.is_finite():
		return super._restore_body_state(body, state)
	var relocated := state.duplicate(true)
	if point.is_finite():
		relocated["position"] = [point.x, point.y]
	if safe.is_finite():
		relocated["motion"]["anchor"] = [safe.x, safe.y, anchor[2]]
	return super._restore_body_state(body, relocated)


func _f3_emot_bank_clearance(body: ElevationBody, raw: Variant, height: Variant, require_support: bool) -> Vector2:
	# Earlier bank waypoints approached the monument closer than a normal
	# emot footprint. Move only that contact to the same side of the wall.
	var stone: Rect2 = AM.MONUMENT["bounds"]
	if not raw is Array or raw.size() not in [2, 3] \
			or not CityTools.number(raw[0], stone.end.x, stone.end.x + 12.0) \
			or not CityTools.number(raw[1], stone.position.y - 3.0, stone.end.y + 3.0) \
			or not CityTools.number(height, 0.0, 0.0):
		return Vector2.INF
	var point := Vector2(float(raw[0]), float(raw[1]))
	if ElevationBody.clears_walls(point, 0.0, body.foot_radius(), [AM.MONUMENT]):
		return Vector2.INF
	point.x = maxf(2100.0, stone.end.x + body.foot_radius() + 1.0)
	if not body.fits_walls_at(point, 0.0, body.foot_radius()) \
			or (require_support and not body.motion._has_support(point, 0.0, body.surfaces, true)):
		return Vector2.INF
	return point


func _legacy_cave_clearance(body: ElevationBody, raw: Variant, height: Variant, require_support: bool) -> Vector2:
	if not raw is Array or raw.size() not in [2, 3] \
			or not CityTools.number(raw[0], -100000.0, 100000.0) \
			or not CityTools.number(raw[1], -100000.0, 100000.0) \
			or not CityTools.number(height, ElevationBody.RECOVERY_HEIGHT, MiaLab.NICHE_WALL["height"]):
		return Vector2.INF
	var point := Vector2(float(raw[0]), float(raw[1]))
	var radius := body.foot_radius()
	if ElevationBody.clears_walls(point, float(height), radius, [MiaLab.NICHE_WALL]):
		return Vector2.INF
	var bounds: Rect2 = MiaLab.NICHE_WALL["bounds"]
	var nearest := Vector2.INF
	var distance := INF
	for option: Vector2 in [Vector2(bounds.position.x - radius - 1.0, point.y),
		Vector2(bounds.end.x + radius + 1.0, point.y), Vector2(point.x, bounds.position.y - radius - 1.0),
		Vector2(point.x, bounds.end.y + radius + 1.0)]:
		if _entity_location(option) != _entity_location(point) \
				or not ElevationBody.clears_walls(option, float(height), radius, body.walls) \
				or (require_support and not body.motion._has_support(option, float(height), body.surfaces, true)):
			continue
		if point.distance_squared_to(option) < distance:
			nearest = option
			distance = point.distance_squared_to(option)
	return nearest


# Migrate the authored location IDs before validating snapshot geometry.
# v5 F3a overlapped old forest clearings. Translate only coordinates that
# belonged to the old interior, keep stable IDs and ordinary exterior routes.
func _shift_old_soot_point(raw: Variant) -> bool:
	if not raw is Array or raw.size() not in [2, 3]:
		return false
	for value in raw:
		if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(value)):
			return false
	var point := Vector2(float(raw[0]), float(raw[1]))
	if not SootHouse.LEGACY_ROOM.has_point(point):
		return false
	raw[1] = point.y + SootHouse.RELOCATION.y
	return true


func _shift_old_soot_xy(entry: Variant) -> void:
	if not entry is Dictionary:
		return
	var point := [entry.get("x"), entry.get("y")]
	if _shift_old_soot_point(point):
		entry["x"] = point[0]
		entry["y"] = point[1]


func _shift_old_soot_body(entry: Variant) -> void:
	if not entry is Dictionary:
		return
	_shift_old_soot_point(entry.get("position"))
	if entry.get("motion") is Dictionary:
		_shift_old_soot_point(entry["motion"].get("anchor"))


func _migrate_soot_house(source: Dictionary) -> Dictionary:
	var result := source.duplicate(true)
	var states: Variant = result.get("entities")
	if states is Array:
		for entry in states:
			_shift_old_soot_body(entry)
	_shift_old_soot_point(result.get("soot_house_gift"))
	_shift_old_soot_point(result.get("soot_house_delivery"))
	_shift_old_soot_point(result.get("music_pavilion_origin"))
	var island: Variant = result.get("island")
	if island is Dictionary and island.get("projection") is Dictionary:
		_shift_old_soot_point(island["projection"].get("position"))
	var pair: Variant = result.get("wand_pair")
	if pair is Dictionary and pair.get("duplicate") is Dictionary:
		_shift_old_soot_point(pair["duplicate"].get("position"))
	var highland_state: Variant = result.get("highland")
	if highland_state is Dictionary:
		_shift_old_soot_point(highland_state.get("camera_lock"))
	var edge_state: Variant = result.get("edge")
	if edge_state is Dictionary:
		_shift_old_soot_point(edge_state.get("portal_a"))
		_shift_old_soot_point(edge_state.get("portal_b"))
	var evening: Variant = result.get("evening")
	if evening is Dictionary and evening.get("origins") is Dictionary:
		for origin in evening["origins"].values():
			_shift_old_soot_point(origin)
	_shift_old_soot_xy(result.get("luna_door_session"))
	_shift_old_soot_xy(result.get("alchemy_garden"))
	var vortex: Variant = result.get("alchemy_vortex")
	if vortex is Dictionary:
		_shift_old_soot_point(vortex.get("point"))
	var clouds: Variant = result.get("alchemy_mist")
	if clouds is Array:
		for cloud in clouds:
			if cloud is Dictionary:
				_shift_old_soot_point(cloud.get("point"))
	var supports: Variant = result.get("alchemy_supports")
	if supports is Array:
		for support in supports:
			_shift_old_soot_xy(support)
	_shift_old_soot_body(result.get("flask_portion"))
	var magic: Variant = result.get("wand_magic")
	if magic is Dictionary:
		_shift_old_soot_body(magic.get("shot"))
	# Old phase tracks remain valid only in the same actual physical room.
	# Drop tracks tied to the relocated room rather than replay old coordinates.
	var history: Variant = result.get("phase_history")
	if history is Dictionary and history.get("tracks") is Dictionary:
		var old_scene := "%s:%s" % [ForestBank.LOCATION_ID, SootHouse.LEGACY_ROOM.position]
		for identity in history["tracks"].keys():
			var track: Variant = history["tracks"][identity]
			if track is Dictionary and track.get("scene") == old_scene:
				history["tracks"].erase(identity)
	result["quiet_regions_layout"] = 6
	return result


func _migrate_cave_residents(source: Dictionary) -> Dictionary:
	var states: Variant = source.get("entities")
	if not states is Array:
		return source
	var result := source.duplicate(true)
	var carriers := {}
	for entry in states:
		if entry is Dictionary and entry.get("attachment") is Dictionary:
			var carrier: Variant = entry["attachment"].get("carrier_id", "")
			if carrier in QuietRegions.V2_FAUNA_IDS:
				carriers[carrier] = true
	var unavailable: Array = []
	for storage in ["backpack", "alchemy_vortex"]:
		var bag: Variant = source.get(storage)
		if bag is Dictionary:
			var occupants: Variant = bag.get("items" if storage == "backpack" else "captured")
			if occupants is Array:
				unavailable.append_array(occupants)
	var history: Variant = result.get("phase_history")
	for entry in result["entities"]:
		if not entry is Dictionary or entry.get("id") not in QuietRegions.V2_FAUNA_IDS or entry["id"] in unavailable:
			continue
		var identity: String = entry["id"]
		var stored: Variant = entry.get("position")
		var motion: Variant = entry.get("motion")
		var attachment: Variant = entry.get("attachment", {})
		if not stored is Array or stored.size() != 2 or not motion is Dictionary or not attachment is Dictionary:
			continue
		if not CityTools.number(stored[0], QuietRegions.LAKE.position.x, QuietRegions.LAKE.end.x) \
				or not CityTools.number(stored[1], QuietRegions.LAKE.position.y, QuietRegions.LAKE.end.y):
			continue
		var point := Vector2(float(stored[0]), float(stored[1]))
		if not QuietRegions.LAKE.has_point(point) or motion.get("grounded") != true \
				or attachment.get("carrier_id", "") != "" or carriers.has(identity):
			continue
		# Keep the original individual, its edits and effects. Only the old
		# shore placement and its recovery anchor move to the dry cave bank.
		var destination: Vector2 = QuietRegions.FAUNA[identity]["point"]
		entry["position"] = [destination.x, destination.y]
		entry["location_id"] = _entity_location(destination)
		motion["anchor"] = [destination.x, destination.y, 0.0]
		motion["elevation"] = 0.0
		if history is Dictionary and history.get("tracks") is Dictionary:
			history["tracks"].erase(identity)
	return result


func _migrate_home_addresses(source: Dictionary, previous_schema: int) -> Dictionary:
	var result := source.duplicate(true)
	var states: Variant = result.get("entities")
	if states is Array:
		for state in states:
			if state is Dictionary:
				_migrate_address_entry(state, false, previous_schema)
	var island: Variant = result.get("island")
	if island is Dictionary and island.get("projection") is Dictionary:
		_migrate_address_entry(island["projection"], true, previous_schema)
	var pair: Variant = result.get("wand_pair")
	if pair is Dictionary and pair.get("duplicate") is Dictionary:
		_migrate_address_entry(pair["duplicate"], true, previous_schema)
	if observation_fixture and previous_schema >= 16 and previous_schema <= 18:
		var old_highland: Variant = result.get("highland")
		if old_highland is Dictionary:
			_shift_legacy_refuge_xy(old_highland.get("camera_lock"))
		var old_edge: Variant = result.get("edge")
		if old_edge is Dictionary:
			_shift_legacy_refuge_xy(old_edge.get("portal_a"))
			_shift_legacy_refuge_xy(old_edge.get("portal_b"))
		var old_evening: Variant = result.get("evening")
		if old_evening is Dictionary and old_evening.get("origins") is Dictionary:
			for origin in old_evening["origins"].values():
				_shift_legacy_refuge_xy(origin)
	result["address_schema"] = ADDRESS_SCHEMA
	return result


func _shift_legacy_refuge_xy(raw: Variant) -> bool:
	if not raw is Array or raw.size() not in [2, 3]:
		return false
	for value in raw:
		if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(value)):
			return false
	var point := Vector2(float(raw[0]), float(raw[1]))
	if not Edge.legacy_refuge_point(point):
		return false
	raw[0] = point.x + Edge.REFUGE_OFFSET.x
	raw[1] = point.y + Edge.REFUGE_OFFSET.y
	return true


func _migrate_address_entry(entry: Dictionary, is_field: bool, previous_schema: int) -> void:
	var stored: Variant = entry.get("location_id")
	if not stored is String:
		return
	var canonical: String = Lake.LOCATION_ID if stored == Lake.LEGACY_LOCATION_ID else stored
	if observation_fixture and previous_schema >= 16 and previous_schema <= 18 and not is_field and entry.get("motion") is Dictionary:
		_shift_legacy_refuge_xy(entry["motion"].get("anchor"))
	# A carried wand may retain its previous ground location.
	if is_field and entry.get("carried") == true:
		entry["location_id"] = canonical
		return
	var raw: Variant = entry.get("position")
	if not raw is Array or raw.size() != 2:
		return
	for coordinate in raw:
		if typeof(coordinate) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(coordinate)):
			return
	var point := Vector2(float(raw[0]), float(raw[1]))
	if observation_fixture and canonical == Edge.ID and Edge.R07_RETREAT.has_point(point) and Edge.R07["bounds"].has_point(point):
		entry["location_id"] = Coast.LOCATION_ID
		return
	if observation_fixture and previous_schema >= 16 and previous_schema <= 18 and canonical == Edge.address_v18(point) and _shift_legacy_refuge_xy(raw):
		entry["location_id"] = _entity_location(point + Edge.REFUGE_OFFSET)
		return
	# Schema 14 accidentally overlaid the existing Mia cave. Relocate only
	# records explicitly assigned to the old mountain addresses, not old valley records.
	if previous_schema == 14 and canonical in Mountain.ADDRESSES and Mountain.old_mountain_point(point):
		entry["position"] = [point.x, point.y + Mountain.OLD_OFFSET.y]
		if not is_field and entry.get("motion") is Dictionary:
			var anchor: Variant = entry["motion"].get("anchor")
			if anchor is Array and anchor.size() == 3 and typeof(anchor[0]) in [TYPE_INT, TYPE_FLOAT] and typeof(anchor[1]) in [TYPE_INT, TYPE_FLOAT] and Mountain.old_mountain_point(Vector2(float(anchor[0]), float(anchor[1]))):
				anchor[1] = float(anchor[1]) + Mountain.OLD_OFFSET.y
		entry["location_id"] = _entity_location(point + Mountain.OLD_OFFSET)
		return
	var previous_location := _legacy_entity_location(point)
	if previous_schema == 1:
		previous_location = _entity_location_v1(point)
	elif previous_schema == 2:
		previous_location = _entity_location_v2(point)
	elif previous_schema == 3:
		previous_location = _entity_location_v3(point)
	elif previous_schema == 4:
		previous_location = _entity_location_v4(point)
	elif previous_schema == 5:
		previous_location = _entity_location_v5(point)
	elif previous_schema == 6:
		previous_location = _entity_location_v6(point)
	elif previous_schema == 7:
		previous_location = _entity_location_v7(point)
	elif previous_schema == 8:
		previous_location = _entity_location_v8(point)
	elif previous_schema == 9:
		previous_location = _entity_location_v9(point)
	elif previous_schema == 10:
		previous_location = _entity_location_v10(point)
	elif previous_schema == 11:
		previous_location = _entity_location_v11(point)
	elif previous_schema == 12:
		previous_location = _entity_location_v12(point)
	elif previous_schema == 13:
		previous_location = _entity_location_v13(point)
	elif previous_schema == 14:
		previous_location = _entity_location_v13(point)
	elif previous_schema == 15:
		previous_location = _entity_location_v15(point)
	elif previous_schema == 16:
		previous_location = _entity_location_v16(point)
	elif previous_schema == 17:
		previous_location = _entity_location_v17(point)
	elif previous_schema == 18:
		previous_location = _entity_location_v18(point)
	elif previous_schema == 19:
		previous_location = _entity_location_v19(point)
	if canonical == previous_location:
		entry["location_id"] = _entity_location(point)


func _build_saved_entity(state: Variant, version: int) -> EntityBody:
	var body := super._build_saved_entity(state, version)
	# Preserve the original stable ID, position, ownership and editable state.
	if body != null and body.entity_id == Meadows.PLANK_ID and body.record.display_name == "Доска":
		body.record.display_name = "Упавшая ветвь"
	if body != null and not ecology_fixture and body.entity_id == Mountain.RAY_ID:
		body.flight_enabled = true
	if body != null and ecology_fixture and not body.record.set_components(state.get("components", {})):
		body.free()
		return null
	return body


func _validate_saved_entities(candidates: Dictionary) -> bool:
	if waterfall_guardian_enabled and not candidates.get(WaterfallGuardian.ID) is AxolotlGuard:
		return false
	if fairy_realm_enabled:
		var fox: EntityBody = candidates.get(FairyMap.FOX_ID)
		if not fox is FairyFox or not (FairyMap.LATE.has_point(fox.position) or FairyMap.EARLY.has_point(fox.position)):
			return false
		if not candidates.get(FairyMap.CANOPY_RESIDENT) is CanopyResident:
			return false
	for identity in Meadows.QUIET_FAUNA:
		var resident: EntityBody = candidates.get(identity)
		if not resident is Fauna or resident.record.category != Meadows.QUIET_FAUNA[identity]["category"]:
			return false
	if observation_fixture:
		for identity in Valley.AXOLOTLS:
			if not candidates.get(identity) is Axolotl:
				return false
		for identity in QuietRegions.FAUNA:
			var region_resident: EntityBody = candidates.get(identity)
			if not region_resident is Fauna or region_resident.record.category != QuietRegions.FAUNA[identity]["category"]:
				return false
		for definition in Anomaly.DEFINITIONS:
			var anomalous: EntityBody = candidates.get(definition["id"])
			if anomalous == null or anomalous.record.category != definition["category"]:
				return false
		for id in [Mountain.ORACLE_ID, Mountain.RAY_ID]:
			var highland_resident: EntityBody = candidates.get(id)
			if highland_resident == null or highland_resident.record.category != ("oracle" if id == Mountain.ORACLE_ID else "ray"):
				return false
		for definition in _am_definitions:
			var hidden: EntityBody = candidates.get(definition["id"])
			if hidden == null or hidden.record.category != definition["category"]:
				return false
		for definition in FRIEND_EXTRA:
			var friend_body: EntityBody = candidates.get(definition["id"])
			if friend_body == null or friend_body.record.category != definition["category"]:
				return false
		for id: String in CityInfrastructure.CUPS:
			var cup: EntityBody = candidates.get(id)
			if cup == null or cup.record.category != "prop":
				return false
		var passerby: EntityBody = candidates.get(PASSERBY)
		if passerby == null or passerby.record.category not in ["resident", "mouse"]:
			return false
		var machine: EntityBody = candidates.get(YUKI_FRIDGE)
		if machine == null or machine.record.category != "fridge":
			return false
		for definition in City.DEFINITIONS:
			var resident: EntityBody = candidates.get(definition["id"])
			if resident == null:
				return false
			if definition["id"] == City.CAT:
				if resident.record.category not in OriCatalog.FORMS:
					return false
			elif resident.record.category != definition["category"]:
				return false
		var fairy: EntityBody = candidates.get(FairyBranch.RESIDENT)
		var pollen: EntityBody = candidates.get(FAIRY_POLLEN)
		if pollen == null or pollen.record.category != "food":
			return false
		var snack: EntityBody = candidates.get(CAFE_SNACK)
		if fairy == null or fairy.record.category != "fairy" or snack == null or snack.record.category != "food":
			return false
		for identity in candidates:
			if identity.begins_with(WAND_COPY_PREFIX):
				var suffix: String = identity.trim_prefix(WAND_COPY_PREFIX)
				if not suffix.is_valid_int() or int(suffix) < 1 or int(suffix) > WAND_COPY_LIMIT or candidates[identity].record.category not in ["prop", "food"]:
					return false
		var original: EntityBody = candidates.get(LunaDoor.ID)
		if not original is LunaDoor or original.record.category != "prop":
			return false
		var oni: EntityBody = candidates.get(Visits.ONI_ID)
		if oni == null or oni.record.category != "oni":
			return false
		for identity in [Valley.RAIN_STONE_ID, LAKE_STONE_ID]:
			var stone: EntityBody = candidates.get(identity)
			if stone == null or stone.record.category != "prop":
				return false
		var prop_count := 0
		for identity in candidates:
			if identity.begins_with(LAKE_CHIBI_PREFIX):
				var suffix: String = identity.trim_prefix(LAKE_CHIBI_PREFIX)
				if not suffix.is_valid_int() or int(suffix) < 1 or int(suffix) > LAKE_CHIBI_LIMIT \
						or candidates[identity].record.category != "chibi_luna":
					return false
			elif identity.begins_with(LAKE_PROP_PREFIX):
				prop_count += 1
				if candidates[identity].record.category != "prop":
					return false
		if prop_count > LAKE_PROP_LIMIT:
			return false
	if not ecology_fixture:
		return super._validate_saved_entities(candidates)
	var counts := {}
	if observation_fixture:
		var snail: EntityBody = candidates.get(MIRROR_SNAIL)
		if snail == null or not snail is Fauna or snail.record.category != "mirror_snail":
			return false
		var copies := 0
		for identity in candidates:
			if identity.begins_with(DUPLICATE_PREFIX):
				var suffix: String = identity.trim_prefix(DUPLICATE_PREFIX)
				if not suffix.is_valid_int() or int(suffix) < 1 or int(suffix) > DUPLICATE_LIMIT \
						or candidates[identity].record.category not in DUPLICATE_CATEGORIES:
					return false
				copies += 1
		if copies > DUPLICATE_LIMIT:
			return false
		counts[DUPLICATE_MODULE_ID] = 0
		for resident_id in [ORI_GLOW_DONOR, ORI_FLY_DONOR, ORI_CUSTOMER]:
			var resident: EntityBody = candidates.get(resident_id)
			var expected: String = {ORI_GLOW_DONOR: "lizard", ORI_FLY_DONOR: "ray", ORI_CUSTOMER: "resident"}[resident_id]
			if resident == null or resident.record.category != expected:
				return false
		for module_id in ORI_MODULES:
			counts[module_id] = 0
	for identity in candidates:
		for component in ["ABILITY_SET", "ABILITY_BANK"]:
			var items := AbilityBank.instances(candidates[identity].record.get_components(), component)
			for module in items:
				if not counts.has(module):
					continue
				if ORI_MODULES.has(module):
					var category: String = candidates[identity].record.category
					var compatible := category in OriCatalog.FORMS or _world_pet_species(identity, category)
					if items[module]["ability_id"] != ORI_MODULES[module] or items[module]["protected"] \
							or (component == "ABILITY_BANK" and identity != ENTITY_ID) or (component == "ABILITY_SET" and not compatible):
						return false
					counts[module] += 1
					continue
				if module == DUPLICATE_MODULE_ID:
					if items[module]["ability_id"] != "DUPLICATE" or items[module]["protected"] \
							or (component == "ABILITY_BANK" and identity != ENTITY_ID) \
							or (component == "ABILITY_SET" and candidates[identity].record.category not in DUPLICATE_CATEGORIES):
						return false
					counts[module] += 1
					continue
	return counts.values().all(func(count): return count == 1)


func _valid_ground_wand(field: WandProjection) -> bool:
	return field.carried or (field.ground_location_id == _entity_location(field.ground_position) \
		and actor.motion._has_support(field.ground_position, 0.0, _decks, true))


func _saved_plank_surface(state: Dictionary) -> Dictionary:
	var motion: Variant = state.get("motion")
	var attachment: Variant = state.get("attachment")
	var movement: Variant = state.get("movement")
	var point: Variant = state.get("position")
	if not motion is Dictionary or not attachment is Dictionary or not movement is Dictionary \
			or not point is Array or point.size() != 2:
		return {}
	if motion.get("grounded") != true or motion.get("elevation") != 0 or attachment.get("carrier_id") != "":
		return {}
	var size: Variant = movement.get("size")
	for value in [point[0], point[1], size]:
		if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(value)):
			return {}
	if float(size) < 0.5 or float(size) > 2.0:
		return {}
	return Meadows.plank_support(Vector2(float(point[0]), float(point[1])), float(size))


func _draw_sky_portal() -> void:
	if _portal_journey.stage == PortalJourney.Stage.SKY_TRANSIT:
		var point := _portal_journey.entry
		var progress := clampf(_portal_journey.elapsed / PortalJourney.SKY_FLASH_SECONDS, 0.0, 1.0)
		draw_arc(point - Vector2(0, 12), 18.0, 0.0, TAU, 24, Color(0.87, 0.65, 0.97, 1.0 - progress), 3.0)
		draw_line(point, point - Vector2(0, 30.0 + 110.0 * progress),
			Color(0.87, 0.65, 0.97, 1.0 - progress), 3.0, true)
	elif _portal_journey.stage == PortalJourney.Stage.SKY_LANDING:
		var progress := clampf(_portal_journey.elapsed / PortalJourney.SKY_LANDING_SECONDS, 0.0, 1.0)
		var side := actor.position + Vector2(actor.foot_radius(), -actor.body_height() * 0.46)
		var hand := side + Vector2(5, sin(progress * TAU) * 2.0)
		draw_line(side + Vector2(1, -5), hand, Color("e5c9ed"), 4.0, true)
		draw_circle(hand, 2.4, Color("f1d0ae"))


func _draw() -> void:
	if _body_drag_position.is_finite():
		draw_arc(_body_drag_position, 12.0, 0.0, TAU, 24, Color("#ffde9c"), 2.0, true)
	for index in _decks.size():
		if not _decks[index].get("draw_default", true):
			continue
		var deck: Rect2 = _decks[index]["bounds"]
		var color := Color("7c6a72") if index == 1 else Color("4b655c")
		draw_rect(deck.grow(5.0), Color("2b393d"))
		draw_rect(deck, color)
	for wall in _walls:
		if wall["bounds"] not in [ForestBank.REST_SPOT, AncientConsole.CONSOLE_BODY, AM.MONUMENT["bounds"], Mountain.ANCHOR_WALL["bounds"],
				ForestUnderside.CLIFF_SEAM["bounds"], CoastUnderside.CLIFF_SEAM["bounds"], CoastUnderside.DOOR["bounds"],
				MountainH7.CLIFF["bounds"], MountainH7.DOOR["bounds"], MountainH7.EYE_DOOR["bounds"],
				LumaUnderside.FOUNDATION["bounds"], LumaUnderside.DOOR["bounds"], LumaObservation.EYE_DOOR["bounds"]]:
			draw_rect(wall["bounds"], Color("b5a0b0"))
	draw_rect(Rect2(FRIDGE_SPOT - Vector2(55, 35), Vector2(110, 70)), Color("657572"))
	draw_circle(RIFT_SPOT, 22.0, Color("3c3354"))
	draw_arc(RIFT_SPOT, 22.0, -0.8, 4.8, 28, Color("bca3e4"), 3.0, true)
	draw_polyline(PackedVector2Array([RIFT_SPOT + Vector2(4, -20), RIFT_SPOT + Vector2(-5, -4),
		RIFT_SPOT + Vector2(7, 3), RIFT_SPOT + Vector2(-3, 22)]), Color("eee0fa"), 2.0, true)
	var font := ThemeDB.fallback_font
	draw_string(font, FRIDGE_SPOT + Vector2(-48, -47), "Холодильник")
	draw_string(font, RIFT_SPOT + Vector2(-28, 48), "Разлом")
	draw_string(font, Vector2(1005, 339), "К Большим лугам →")
	Meadows.draw_on(self, ice_remaining > 0.0)
	if meadow_well != null:
		meadow_well.draw_geometry(self)
	Lake.draw_on(self)
	if observation_fixture:
		Valley.draw_on(self, world_clock.phase() == WorldClock.Phase.EVENING, _w4_crystal_illuminated)
		if rare_kind == RareDirector.REFLECTION:
			RarePresentation.draw_on(self, rare_kind, rare_anchor, rare_elapsed, rare_body_scale, rare_tint)
		if _tower_field_note_visible():
			Valley.draw_field_note(self, Valley.TOWER_UPPER_VIEW, false, Color("9edee8"))
			if music_pavilion != null:
				draw_string(ThemeDB.fallback_font, Valley.TOWER_MAP + Vector2(-16, -9),
					Music.arrows(Music.PHRASES["M01"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("a3e0ff"))
		MiaLab.draw_on(self, _mia_niche_illuminated, is_instance_valid(_mia_fern) and not _mia_fern.visible)
		Tunnel.draw_on(self)
		Crystal.draw_on(self, _crystal_door_solid)
		W8.draw_on(self, _w8_open, hero_profile.sees_underside(crystal_observer.luna_eyes_open))
		CoastExtra.draw_on(self)
		Lake.draw_shallow_on(self)
		Coast.draw_on(self, coast_house_phase, world_clock.phase(), Coast.tide_height(world_clock.minute_of_day()))
		CoastExtra.draw_m06_on(self, _coast_m06_text())
		Life.draw_on(self, Coast.tide_height(world_clock.minute_of_day()) * 8.0 / 30.0, hourglass_owned, flask_state, _lab_ice.remaining > 0.0)
		ShellCollection.draw_on(self)
		Visits.draw_on(self, flute_owned, prism_active)
		SecretFinds.draw_on(self, actor.position, actor.motion.elevation, "GRAVITY_GUN" in city_tools.owned, flute_owned, _songbird_note)
		FairyBranch.draw_on(self)
		RuneRoom.draw_on(self)
		City.draw_on(self)
		SootHouse.draw_on(self)
		if soot_gift_position.is_finite():
			var note := soot_gift_position + Vector2(-10, -16)
			draw_rect(Rect2(note, Vector2(19, 13)), Color("f6e5bb"))
			draw_line(note + Vector2(3, 5), note + Vector2(15, 5), Color("826e74"), 1.0)
			draw_line(note + Vector2(3, 9), note + Vector2(12, 9), Color("826e74"), 1.0)
		if _city_infrastructure != null:
			_city_infrastructure.draw_on(self)
		_draw_antimemetic()
		Mountain.draw_on(self, highland.compass_owned, highland.camera_owned, _great_tree_visual_point(), prism_active, _mountain_echo, _has_valley_wind())
		if _time_ruin != null:
			_time_ruin.draw_on(self, Music.arrows(Music.PHRASES["M07"]) if prism_active and crystal_observer.luna_eyes_open else "")
		Valley.draw_field_note(self, Mountain.H4_NOTE, true, Color("e3d3ad"))
		Edge.draw_on(self, edge.elapsed, edge.time_owned, edge.portal_owned, edge.workshop_aimed, edge_span.motion.elevation, edge_span.is_exposed(), _refuge_note_runes())
		_draw_anomalies()
		if rare_kind == RareDirector.HAND:
			RarePresentation.draw_on(self, rare_kind, rare_anchor, rare_elapsed, rare_body_scale, rare_tint)
		_draw_sky_portal()
		for which in 2:
			var point := _portable_portal_point(which)
			if not point.is_finite():
				continue
			var radius := _portable_portal_radius(which)
			var color: Color = EdgeState.PORTAL_COLORS[int(edge.portal_settings[which]["color"])]
			draw_arc(point - Vector2(0, radius * 0.83), radius, 0, TAU, 32, color, 3.0)
		if not ghost_offer.is_empty():
			var p := _ghost_point()
			draw_colored_polygon(PackedVector2Array([p + Vector2(-25, -7), p + Vector2(0, -22), p + Vector2(25, -7), p + Vector2(0, 8)]), Color(0.68, 0.87, 0.98, 0.72))
		if not luna_door_session.is_empty():
			var source := Vector2(float(luna_door_session["x"]), float(luna_door_session["y"]))
			draw_rect(Rect2(source + Vector2(-14, -38), Vector2(28, 38)), Color("f2cfff"), false, 3.0)
		for key in TOOL_POINTS:
			if key not in city_tools.owned and key != "GRAVITY_GUN":
				var point: Vector2 = TOOL_POINTS[key]
				draw_circle(point, 9.0, Color("f4d6a4"))
				draw_string(font, point + Vector2(-30, -13), TOOL_NAMES[key])
	for field in [wand_pair.original, wand_pair.duplicate]:
		if field != null and not field.carried:
			var point: Vector2 = field.ground_position
			draw_line(point + Vector2(-11, 7), point + Vector2(11, -7), Color("ead1ff"), 5.0)
			draw_circle(point + Vector2(11, -7), 4.0, Color("ffd98d"))
	if _flask_hold >= FLASK_AIM_SECONDS:
		var from: Vector2 = actor.position - Vector2(0, actor.motion.elevation + 12.0)
		var aim: Vector2 = (get_global_mouse_position() - actor.position).limit_length(150.0)
		draw_line(from, from + aim, Color(0.68, 0.90, 0.94, 0.65), 1.5, true)
