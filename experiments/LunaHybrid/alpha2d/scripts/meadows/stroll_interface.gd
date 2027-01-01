extends "res://alpha2d/scripts/meadows/stroll_entry.gd"
## In-game HUD/pause layer. QA grants only a carried DEVELOPER wand in this scene,
## not avatar access, campaign flags, or fields the data model cannot apply.
const MeadowWandProjection=preload("res://alpha2d/scripts/meadows/meadow_wand_projection.gd")
var wand_projection:=MeadowWandProjection.new()
const SpatialWand=preload("res://alpha2d/scripts/meadows/meadow_wand_spatial.gd")
const Rift=preload("res://alpha2d/scripts/meadows/meadow_rift.gd")
const PropForms=preload("res://alpha2d/scripts/meadows/meadow_prop_forms.gd")
var rift:=Rift.new()
const Airflow=preload("res://alpha2d/scripts/meadows/meadow_airflow.gd")
var airflow:=Airflow.new()
const LooseTools=preload("res://alpha2d/scripts/meadows/meadow_loose_tools.gd")
var loose_tools:=LooseTools.new()
const AncientConsole=preload("res://alpha2d/scripts/meadows/meadow_ancient_console.gd")
var ancient_console:AncientConsole
var player_life:=preload("res://alpha2d/scripts/meadows/meadow_player_life.gd").new()
var terminal_bank:=preload("res://alpha2d/scripts/meadows/yuki_bank.gd").new()
@export var authored_console_anchors:Dictionary[String,Vector2]={}
## Explicit level-authored invisible residents: id, point, location. No default dinosaur in the meadow.
@export var authored_dinosaurs:Array[Dictionary]=[]
const ClickWalk=preload("res://alpha2d/scripts/meadows/meadow_click_walk.gd")
var click_walk:ClickWalk
const MapDrag=preload("res://alpha2d/scripts/meadows/meadow_map_drag.gd")
var map_drag:=MapDrag.new()
const BagTraveler=preload("res://alpha2d/scripts/meadows/meadow_bag_traveler.gd")
var bag_traveler:=BagTraveler.new()
const MeadowProfile = preload("res://alpha2d/scripts/meadows/meadow_profile.gd")
var world_history:=preload("res://alpha2d/scripts/meadows/meadow_world_history.gd").new()
var history_jump_pending:=false
var history_jump_ground:=false
var history_jump_span:=60.
var history_jump_corrupted:=false
var history_jump_calendar:=-1.
var history_departure_phase:=-1
const TimeFlash=preload("res://alpha2d/scripts/meadows/meadow_time_flash.gd")
var _history_flash:TimeFlash
## Presence of the external player is independent of Luna, the camera and eyes.
signal player_presence_changed(present:bool)
# Former short motion rewind is retained only as an isolated QA primitive.
var qa_legacy_rewind_motion:=false
@export var profile_path := MeadowProfile.PATH
const BodyContacts = preload("res://alpha2d/scripts/meadows/meadow_body_contacts.gd")
const ModuleRuntime=preload("res://alpha2d/scripts/meadows/meadow_module_runtime.gd")
const BodyEffectClock=preload("res://alpha2d/scripts/meadows/meadow_body_effect_clock.gd")
const TidyRound=preload("res://alpha2d/scripts/meadows/meadow_tidy_round.gd")
const DailySchedule=preload("res://alpha2d/scripts/meadows/meadow_daily_schedule.gd")
const AutonomousRoute=preload("res://alpha2d/scripts/meadows/meadow_autonomous_route.gd")
var autonomous_routes:=AutonomousRoute.new()
const DirectedRoute=preload("res://alpha2d/scripts/meadows/meadow_directed_route.gd")
var directed_routes:=DirectedRoute.new()
const AttackDrive=preload("res://alpha2d/scripts/meadows/meadow_attack_drive.gd")
const VolumeDrive=preload("res://alpha2d/scripts/meadows/meadow_volume_drive.gd")
var volume_drive:=VolumeDrive.new()
const SwimControl=preload("res://alpha2d/scripts/meadows/meadow_swim_control.gd")
var swim_control:=SwimControl.new()
const ColorStates=preload("res://alpha2d/scripts/meadows/meadow_color_states.gd")
var module_runtime:ModuleRuntime
const BreakableTerrain=preload("res://alpha2d/scripts/meadows/meadow_breakable_terrain.gd")
var breakable_terrain:=BreakableTerrain.new()
const IceSupport=preload("res://alpha2d/scripts/meadows/meadow_ice_support.gd")
var ice_support:=IceSupport.new()
@export var qa_breakable_enabled:=false
## Level-authored terrain entries: id, location, bounds, texture.
@export var authored_breakable_rocks:Array[Dictionary]=[]
## Fixed initial shot per location. A level can begin with a still camera
## and the very same camera artifact switches it to following Luna.
## Values are world-plane camera centers; absence means ordinary follow.
@export var authored_static_camera_anchors:Dictionary[String,Vector2]={}
const ObservationSurfaces=preload("res://alpha2d/scripts/meadows/meadow_observation_surfaces.gd")
var observation_surfaces:=ObservationSurfaces.new()
var bridge_hesitation:=preload("res://alpha2d/scripts/meadows/meadow_bridge_hesitation.gd").new()
## Each entry: stable id, location, world bounds, height, independent rule.
@export var authored_observation_surfaces:Array[Dictionary]=[]
const ObservationGates=preload("res://alpha2d/scripts/meadows/meadow_observation_gates.gd")
var observation_gates:=ObservationGates.new()
const BlindPassages=preload("res://alpha2d/scripts/meadows/meadow_blind_passages.gd")
var blind_passages:=BlindPassages.new()
const PassengerRoutes=preload("res://alpha2d/scripts/meadows/meadow_passenger_routes.gd")
var passenger_routes:=PassengerRoutes.new()
const HostilityFields=preload("res://alpha2d/scripts/meadows/meadow_hostility_fields.gd")
var hostility_fields:=HostilityFields.new()
const MontageSeams=preload("res://alpha2d/scripts/meadows/meadow_montage_seams.gd")
var montage_seams:=MontageSeams.new()
## Door/seam: id, location, bounds, height, open_when (EYES_CLOSED/UNDERSIDE/PLAYER_ABSENT).
@export var authored_observation_gates:Array[Dictionary]=[]
const SizeSpring = preload("res://alpha2d/scripts/meadows/meadow_size_spring.gd")
const ArcadeDial = preload("res://alpha2d/scripts/meadows/meadow_arcade_dial.gd")
const BagVortex = preload("res://alpha2d/scripts/meadows/bag_vortex.gd")
const DropMotion = preload("res://alpha2d/scripts/skeleton/elevation_motion_2d.gd")
const GroundItemPose = preload("res://alpha2d/scripts/meadows/meadow_ground_item_pose.gd")
const WAND_REBOUND := .24
const WAND_RELEASE_LIFT := 8.5
# The HUD uses its own small packed icon. A floor object uses the exact
# approved Moonstone master at a readable world scale, not that UI atlas.
const WAND_GROUND_ART=preload("res://alpha2d/assets/meadows_slice/ui/tools/art/source/wand-moonstone.webp")
const WAND_GROUND_EDGE:=68.0
const WAND_GROUND_CONTACT:=Vector2(54,16)
const TOOL_RELEASE_LIFT := 9.0
const DragFollow = preload("res://alpha2d/scripts/meadows/meadow_drag_follow.gd")
var vortex: BagVortex
const Hud = preload("res://alpha2d/ui/meadows_slice/meadow_hud.gd")
const PrismPaneMotion = preload("res://alpha2d/scripts/meadows/prism_pane_motion.gd")
const PrismGlassFX = preload("res://alpha2d/assets/meadows_slice/fx/prism_glass.gdshader")
const PrismGlassArt = preload("res://alpha2d/assets/meadows_slice/fx/prism_lens_generated.webp")
const DarkMusic = preload("res://alpha2d/scripts/runtime2d/dark_music_inscription_2d.gd")
const SurfaceIllumination = preload("res://alpha2d/scripts/runtime2d/surface_illumination_2d.gd")
const PrismInscription = preload("res://alpha2d/scripts/runtime2d/prism_inscription_2d.gd")
const UtilityArtifacts = preload("res://alpha2d/scripts/meadows/meadow_utility_artifacts.gd")
var utility_artifacts: UtilityArtifacts
const Diary = preload("res://alpha2d/scripts/meadows/meadow_diary.gd")
var diary: Diary
const ToolShowcase = preload("res://alpha2d/scripts/meadows/meadow_tool_showcase.gd")
const ToolWindow = preload("res://alpha2d/ui/meadows_slice/meadow_tool_window.gd")
const Fauna = preload("res://alpha2d/scripts/skeleton/fauna_body_2d.gd")
const FoxBody = preload("res://alpha2d/scripts/meadows/meadow_fox_body.gd")
const FaunaSprite = preload("res://alpha2d/scripts/meadows/meadow_fox_visual.gd")
const CatSprite = preload("res://alpha2d/scripts/meadows/meadow_cat_visual.gd")
# Rejected placeholder art is confined to historical automated fixtures.
# Do not expose this switch in the live game or its consoles.
var qa_placeholder_cat := false
const PinkRain = preload("res://alpha2d/scripts/meadows/pink_rain.gd")
const TargetPreview = preload("res://alpha2d/scripts/meadows/meadow_target_preview.gd")
const WandGlitch=preload("res://alpha2d/scripts/meadows/meadow_wand_glitch.gd")
# Approved brief living-light wave; the rainbow contour remains intact.
const WAND_GLITCH_ENABLED=true
var _wand_glitch:=WandGlitch.new()
const Remote = preload("res://alpha2d/scripts/meadows/meadow_remote.gd")
var remote: Remote
const ScriptRecovery=preload("res://alpha2d/scripts/meadows/meadow_script_recovery.gd")
var script_recovery:=ScriptRecovery.new()
const Notebook = preload("res://alpha2d/scripts/meadows/meadow_notebook.gd")
const Flute = preload("res://alpha2d/scripts/meadows/meadow_flute.gd")
const LunaDoor = preload("res://alpha2d/scripts/meadows/meadow_luna_door.gd")
const DoorAppearance = preload("res://alpha2d/scripts/meadows/meadow_door_appearance.gd")
const DuplicationLake = preload("res://alpha2d/scripts/meadows/meadow_duplication_lake.gd")
var duplication_lake: DuplicationLake
var luna_door: LunaDoor
var flute: Flute
var notebook: Notebook
const TurtlePaletteSlider = preload("res://alpha2d/ui/meadows_slice/turtle_palette_slider.gd")
const TurtleCoat = preload("res://alpha2d/scripts/meadows/turtle_coat_profile.gd")
const FOX_PORTRAIT = preload("res://alpha2d/assets/meadows_slice/ui/hack/fox-portrait.png")
const FOX_ID := "MEADOWS_FOX"
const FOX_PATH := FoxBody.SCOUT_POINTS
const TURTLE_ID := "MEADOWS_TURTLE"
const TURTLE_PATH := [Vector2(431,527),Vector2(478,521),Vector2(502,541),Vector2(453,545)]
const TURTLE_CELS: Array[Texture2D] = [
	preload("res://alpha2d/assets/meadows_slice/characters/turtle/turtle-0.webp"),
	preload("res://alpha2d/assets/meadows_slice/characters/turtle/turtle-1.webp"),
	preload("res://alpha2d/assets/meadows_slice/characters/turtle/turtle-2.webp"),
	preload("res://alpha2d/assets/meadows_slice/characters/turtle/turtle-3.webp"),
]

const TURTLE_ANGRY_CELS:Array[Texture2D]=[
	preload("res://alpha2d/assets/meadows_slice/characters/turtle/aggression/angry-0.webp"),
	preload("res://alpha2d/assets/meadows_slice/characters/turtle/aggression/angry-1.webp"),
	preload("res://alpha2d/assets/meadows_slice/characters/turtle/aggression/angry-2.webp"),
]
const TURTLE_ANGRY_MASKS:Array[Texture2D]=[
	preload("res://alpha2d/assets/meadows_slice/characters/turtle/aggression/coat-mask-0.png"),
	preload("res://alpha2d/assets/meadows_slice/characters/turtle/aggression/coat-mask-1.png"),
	preload("res://alpha2d/assets/meadows_slice/characters/turtle/aggression/coat-mask-2.png"),
]
const DormantArt = preload("res://alpha2d/assets/meadows_slice/characters/dormant.gdshader")
const SharedIcons = preload("res://alpha2d/scripts/meadows/yuki_icons.gd")
const Editor = preload("res://alpha2d/ui/meadows_slice/meadow_editor.gd")
const Menu = preload("res://alpha2d/ui/meadows_slice/meadow_menu.gd")
const Controls = preload("res://alpha2d/ui/meadows_slice/meadow_controls.gd")
const Pause = preload("res://alpha2d/scripts/runtime2d/system_pause_2d.gd")
const Clock = preload("res://alpha2d/scripts/runtime2d/world_clock_2d.gd")
const Daylight = preload("res://alpha2d/scripts/meadows/meadow_daylight.gd")
var daylight: Daylight
const Magic = preload("res://alpha2d/scripts/skeleton/wand_magic_2d.gd")
const Backpack = preload("res://alpha2d/scripts/skeleton/backpack_2d.gd")
const Fire = preload("res://alpha2d/scripts/meadows/meadow_fire_cast.gd")
const HudFX = preload("res://alpha2d/assets/meadows_slice/fx/crt_pause.gdshader")
const WAND_HOLD := 3.0
const SELF_HACK_HOLD := 3.2
const SELF_HACK_WINDUP := .22
const SELF_HACK_SLOP := 16.0
const MEADOW_HACK_REACH := 248.0
const MEADOW_HACK_PICK_MARGIN := 12.0
const MEADOW_FAUNA_COPY_PREFIX := "MEADOWS_FAUNA_COPY_"
const MEADOW_FAUNA_COPY_LIMIT := 32
const MEADOW_HACK_CLICK_REACH := 216.0 # Leaves room for the authored giant-size transform.
const DRAG_WAND := "WAND_TOOL"
const DRAG_PREVIEW_PREFIX := "TOOL_PREVIEW/"
const RESOURCE_MAX := 100.0
const SELF_FIELDS := ["gravity_scale","speed","size","ai_enabled","control_source","see_invisible"]
const SPELL_NAMES := ["Огонь","Лёд","Молния","Ветер"]
const ITEM_NAMES := {"HEALTH_POTION":"Зелье здоровья","MAP":"Карта","DONUT":"Пончик"}
@export var qa_stone_enabled := false
@export var qa_wood_enabled := false
@export var qa_turtle_enabled := false
@export var qa_turtle_palette_enabled := false
const NamedHeroes=preload("res://alpha2d/scripts/meadows/meadow_named_heroes.gd")
const NamedHeroBody=preload("res://alpha2d/scripts/meadows/meadow_named_hero_body.gd")
const NamedHeroVisual=preload("res://alpha2d/scripts/meadows/meadow_named_hero_visual.gd")
const NamedHeroPairs=preload("res://alpha2d/scripts/meadows/meadow_named_hero_pairs.gd")
var named_hero_pairs:=NamedHeroPairs.new()
const DelayedEcho=preload("res://alpha2d/scripts/meadows/meadow_delayed_echo.gd")
var delayed_echo:=DelayedEcho.new()
const WandCustody=preload("res://alpha2d/scripts/meadows/meadow_wand_custody.gd")
var wand_custody:=WandCustody.new()
const NamedHackReactions=preload("res://alpha2d/scripts/meadows/meadow_named_hack_reactions.gd")
@export var developer_demo := false
@export var tool_showcase_enabled := false
@export var remote_enabled := false
@export var notebook_enabled := false
## F6 sandbox experiment; disable to compare keyboard-facing locomotion.
@export var cursor_aim_enabled := true
var _aim_pointer := Vector2.INF
const HandArt = preload("res://alpha2d/scripts/meadows/meadow_small_art.gd")
var _equipped_art: Sprite2D
# Selection is inventory state, not a held object. Only a successful
# intentional action gets this transient presentation lease. Continuous
# actions use their real controllers below rather than a guessed timeout.
const TOOL_USE_POSE_SECONDS := .38
var _tool_use_id := ""
var _tool_use_actor: EntityBody
var _tool_use_remaining := 0.0
var _tool_use_heading := Vector2.ZERO

func clear_tool_use_pose() -> void:
	_tool_use_id=""
	_tool_use_actor=null
	_tool_use_remaining=0.
	_tool_use_heading=Vector2.ZERO
	if is_instance_valid(_equipped_art):_equipped_art.hide()

func show_tool_use_pose(id:String,heading:=Vector2.ZERO) -> void:
	if not is_instance_valid(actor) or id=="luna-door" or hud.active_tool()!=id or not tool_is_carried(id):return
	_tool_use_id=id
	_tool_use_actor=actor
	_tool_use_remaining=TOOL_USE_POSE_SECONDS
	_tool_use_heading=heading.normalized() if heading.is_finite() else Vector2.ZERO

func face_tool_target(point:Vector2)->void:
	if active_character_key()!="LUNA" or not actor.motion.grounded or actor.is_attached() or actor.has_passenger():return
	var heading:=point-actor.position
	if heading.length_squared()>.01:
		moon.show_pose(Vector2.ZERO,0.,false,actor.motion.elevation,heading)

func _registered_gun_heading(id:String)->Vector2:
	if id=="gravity-gun" and is_instance_valid(utility_artifacts) and utility_artifacts.pull_held():
		var delta:Vector2=utility_artifacts._pull_body.position-actor.position
		if delta.length_squared()>.01:return delta.normalized()
	if id=="portal-gun" and _tool_use_id==id and _tool_use_actor==actor and _tool_use_remaining>0.:return _tool_use_heading
	return Vector2.ZERO

func _step_tool_use_pose(dt:float) -> void:
	if _tool_use_id.is_empty():return
	if not is_instance_valid(actor) or actor!=_tool_use_actor or hud.active_tool()!=_tool_use_id or not tool_is_carried(_tool_use_id) or actor.stowed or not _drag_id.is_empty() or _selected_pocket() or hud.bag_open or hud.wheel_open or hud.map_large or hud.catalog_open or Knockdown.active(actor):
		clear_tool_use_pose()
		return
	_tool_use_remaining=maxf(0.,_tool_use_remaining-dt)
	if _tool_use_remaining<=0.:clear_tool_use_pose()

# No persistent idle icon merely because a tool is selected. An open
# instrument editor, actual pull/drag or strike owns its own presentation.
func _tool_hand_active(id:String)->bool:
	if id=="luna-door" or id=="wand" or id.is_empty() or not tool_is_carried(id) or _selected_pocket() or hud.bag_open or hud.wheel_open or hud.map_large or hud.catalog_open or not _drag_id.is_empty():return false
	if comic_nudge.busy() and comic_nudge.tool==id:return true
	if id=="tamagotchi":return false # The real thrown/returning ball owns its sole visible art.
	if not is_instance_valid(utility_artifacts):return false
	match id:
		"gravity-gun":return utility_artifacts.pull_held()
		"compass":
			if utility_artifacts.compass_dragging:return true
		"hourglass":return utility_artifacts.hourglass_dragging
		"prism":
			if _pane_motion.dragging:return true
		"remote":
			if is_instance_valid(remote) and remote.has_focus_mode():return true
		"laptop":return is_instance_valid(notebook) and notebook.has_focus_mode()
		"scanner":return utility_artifacts._scanner_open
		"stamp":
			if utility_artifacts._stamp_open:return true
		"tamagotchi-care":return utility_artifacts._tama_open
		"bestiary":return utility_artifacts.field_guide.visible
		"catalog","mia-lab":return false # This is its own full interface, not a palm-sized prop.
	return _tool_use_actor==actor and _tool_use_id==id and _tool_use_remaining>0.

func _profile_tool_active(id:String)->bool:
	if id=="luna-door" or id.is_empty() or not tool_is_carried(id):return false
	if qa_profile_enabled:return not (id=="tamagotchi" and utility_artifacts.capsule.busy())
	if id=="wand":return _ordinary_target and not _target.is_empty() and editor.visible
	return _tool_hand_active(id)

func _present_equipped_art() -> Vector2:
	if not is_instance_valid(_equipped_art):
		_equipped_art = Sprite2D.new()
		_equipped_art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		moon.add_child(_equipped_art)
	var id: String = hud.active_tool()
	var profile_held:=active_character_key()!="LUNA" and moon.has_hand_grip()
	var profile_wand:=id=="wand" and profile_held
	var main_luna:=active_character_key()=="LUNA"
	var use_now:=_tool_hand_active(id) if main_luna else _profile_tool_active(id)
	if not main_luna and not qa_profile_enabled and moon.visual_state=="idle" and actor.motion.grounded and not actor.is_attached() and not actor.has_passenger() and not Knockdown.active(actor):
		if use_now!=moon._profile_visual._holding:
			moon.profile_holding=use_now
			moon.show_pose(Vector2.ZERO,0.,false,actor.motion.elevation)
	if main_luna and use_now and moon.visual_state=="idle" and actor.motion.grounded and not actor.is_attached():
		var heading:=_registered_gun_heading(id)
		if not heading.is_zero_approx():
			var facing:StringName=moon.DIRECTIONS[posmod(roundi(heading.angle()/(PI/4.)),8)]
			if moon.direction!=facing:moon.show_pose(Vector2.ZERO,0.,false,actor.motion.elevation,heading)
		elif id in ["camera","compass","prism","hourglass","time-button","tamagotchi-care","bestiary"] and moon.direction not in [&"south",&"south_east"]:
			# Self-contained devices use the existing front open-palm cel.
			# Do not display a camera on the back of a rear-facing sprite.
			moon.show_pose(Vector2.ZERO,0.,false,actor.motion.elevation,Vector2.DOWN)
	if main_luna and use_now and id in ["remote","camera","compass","prism","hourglass","scanner","time-button","tamagotchi-care","bestiary"] and actor.motion.grounded and not actor.is_attached():
		moon.present_handheld_idle(actor.motion.elevation)
	var show_item: bool = use_now and moon.has_hand_grip() and (id in ToolShowcase.GROUND_EDGE or profile_wand) and tool_is_carried(id) and not actor.stowed \
		and not actor.has_passenger() and not Knockdown.active(actor) and _drag_id.is_empty() \
		and not (id=="flute" and is_instance_valid(flute) and flute.playing) and fire.clock<0.0
	if not show_item:
		_equipped_art.hide()
		return moon.get_global_transform_with_canvas()*Vector2(0.,-60.*moon.body_visual_size-actor.motion.elevation)
	return _render_registered_tool(id)

# Pure art registration for an explicitly active tool. It does not choose
# gameplay context: callers already own the visual gesture.
func _render_registered_tool(id:String)->Vector2:
	var left := moon.direction in [&"west", &"north_west", &"south_west"]
	var side := -1.0 if left else 1.0
	var grip:Vector2=Vector2(0.,-60.*moon.body_visual_size-actor.motion.elevation)
	var profile_held:=active_character_key()!="LUNA" and moon.has_hand_grip()
	var profile_wand:=id=="wand" and profile_held
	var show_item:bool=id!="luna-door" and moon.has_hand_grip() and not actor.vortex_captured and (id in ToolShowcase.GROUND_EDGE or profile_wand)
	_equipped_art.visible=show_item
	if show_item:
		var art:Texture2D = WAND_GROUND_ART if profile_wand else hud.showcase_tool_art(id)
		_equipped_art.rotation = 0.0
		_equipped_art.offset = Vector2.ZERO
		_equipped_art.texture = HandArt.sampling_texture(art)
		if art != null:
			var tracked: bool = moon.has_hand_grip() and not actor.vortex_captured
			var mounted_grip:bool=actor.is_riding() and tracked
			# Draw a registered object above the seated hand, below the mount's
			# foreground. Never float the generic standing anchor above a saddle.
			_equipped_art.z_index=4 if mounted_grip else 0
			if tracked:
				grip = moon.right_hand_grip()
			else:
				_equipped_art.hide()
				return moon.get_global_transform_with_canvas()*grip
			var edge := 52. if profile_wand else clampf(float(ToolShowcase.GROUND_EDGE[id]),32.,52.)
			if id=="camera":edge=40.
			if id=="compass":edge=38.
			var size: float = moon.body_visual_size if tracked else actor.body_size
			_equipped_art.scale = Vector2.ONE*size*edge/maxf(art.get_width(),art.get_height())
			_equipped_art.position = grip
			_equipped_art.show_behind_parent = moon.direction == &"north"
			if profile_wand:
				var turn_left:=moon.direction in [&"south",&"south_east",&"west",&"north_west"]
				_equipped_art.flip_h=turn_left
				var handle:=Vector2(.20,.77)
				if turn_left:handle.x=1.-handle.x
				var tilt:=deg_to_rad(20.) if moon.direction==&"east" else (-deg_to_rad(20.) if moon.direction==&"west" else 0.)
				_equipped_art.rotation=tilt
				_equipped_art.position=grip-((handle-Vector2(.5,.5))*art.get_size()*_equipped_art.scale).rotated(tilt)
			elif id == "remote":
				# Grip the base, leaving the dial clear of the fingers. The right
				# hand is on screen left in front views, screen right from behind.
				var palm:bool = moon.handheld_on_palm() or mounted_grip
				var outward := -1.0 if moon.direction in [&"south",&"south_west",&"west"] else 1.0
				# The dedicated swat cels place the active fist differently from
				# the ordinary idle pose. Orient from its actual registered side.
				if moon.visual_state=="nudge" and absf(grip.x)>1.:outward=signf(grip.x)
				_equipped_art.scale = Vector2.ONE*size*34.0/art.get_height()
				_equipped_art.flip_h = false
				var angle := 105.0 if moon.visual_state == "run" else 132.0
				if profile_held:
					var grip_left:=moon.direction in [&"south",&"south_east",&"west",&"north_west"]
					_equipped_art.rotation=deg_to_rad(-22. if grip_left else 22.)
				else:_equipped_art.rotation = deg_to_rad(26.0*side if mounted_grip else 26.0 if palm else outward*angle)
				_equipped_art.offset.y = -art.get_height()*0.45
				_equipped_art.show_behind_parent = not palm and moon.direction in [&"west",&"south_west",&"north_west",&"north",&"north_east"]
			elif id in ["gravity-gun","portal-gun"] or (profile_held and id=="scanner"):
				# Both source images point left. Mirror around the handle.
				var aim:=_registered_gun_heading(id) if active_character_key()=="LUNA" else Vector2.ZERO
				var gun_side:=side if absf(aim.x)<.001 else signf(aim.x)
				_equipped_art.flip_h = gun_side>0.
				if not aim.is_zero_approx():
					_equipped_art.rotation=wrapf(aim.angle()-(0. if gun_side>0. else PI),-PI,PI)
				var handle := Vector2(0.27,0.22) if id == "gravity-gun" else (Vector2(.16,.27) if id=="scanner" else Vector2(0.26,0.08))
				var extent := art.get_size() * _equipped_art.scale
				_equipped_art.position += (Vector2(gun_side*handle.x,-handle.y)*extent).rotated(_equipped_art.rotation)
				# A backward pull across the body and a rear-facing hand are
				# naturally partly occluded. Never paint the gun over a backpack.
				_equipped_art.show_behind_parent=moon.direction in [&"north",&"north_west",&"north_east"] or (not aim.is_zero_approx() and side!=gun_side)
			else:
				_equipped_art.flip_h = left
				# In the two authored open-palm idle views, rest these compact
				# devices on the actual palm, not the pocket/torso silhouette.
				if id in ["camera","compass","prism"] and (moon.handheld_on_palm() or mounted_grip):
					_equipped_art.offset.y=-art.get_height()*.32
			if moon.visual_state=="nudge":
				# A visible drawn fist already encodes depth. Keeping the tool
				# behind the old idle silhouette hides it in the NW strike.
				_equipped_art.show_behind_parent=false
			if comic_nudge.busy():_equipped_art.rotation+=comic_nudge.swing_angle()
	return moon.get_global_transform_with_canvas()*grip
# Shared protected UI parameters, saved with the world (not display preferences).
var window_limit := true
var game_frame_solid := true
var meta_host: Control
var _hires_cursor:CanvasLayer
var _meta_return_anchor := Vector2.INF
var _target_preview: TargetPreview
var _target_preview_clock := 0.0
var _target_preview_id := ""
var _wand_preview_inks := PinkRain.INKS.slice(0, 4)
var _portal_hint: Control
var hud:=Hud.new()
const DialogueBox=preload("res://alpha2d/ui/meadows_slice/meadow_dialogue_box.gd")
const DialoguePortraits=preload("res://alpha2d/ui/meadows_slice/meadow_dialogue_portraits.gd")
var dialogue:=DialogueBox.new()
var editor:=Editor.new()
var _editor_age := 0.0
var _size_springs := {}
var _edit_size_outline: TargetPreview
var _edit_size_ink_clock := 0.0
var _size_draft: Variant
var _health_known := {} # Instance ids, not species or names.
var _health_sprite_bounds := {}
var _fox: EntityBody
var _fox_cel: Sprite2D
const FOX_TREMOR_DURATION := .27
const FOX_TREMOR_MAX_PX := 10.0
var _fox_tremor_age := FOX_TREMOR_DURATION
var _fox_tremor_peak := 0.0
const STOMP_TREMOR_DURATION := .42
var _stomp_tremor_age := STOMP_TREMOR_DURATION
var _stomp_tremor_peak := 0.0
var _fox_contact: Sprite2D
var carry_interaction:=preload("res://alpha2d/scripts/meadows/meadow_carry.gd").new()
var replacing_entities:=false
var _attachment_progress := 1.0
var _attachment_start := Vector2.ZERO
var _turtle: EntityBody
var _turtle_cel: Sprite2D
var _turtle_palette_panel: TurtlePaletteSlider
var _turtle_paint_fx: PinkRain
var _turtle_paint_rng := RandomNumberGenerator.new()
var _ambient_patrols: Dictionary = {}
var tool_window := ToolWindow.new()
var pause_world:=Pause.new()
var _pause_menu: Control
var magic:=Magic.new(true)
var backpack:=Backpack.new()
# The edited decimal can exceed machine integers. Only the visible prefix is interactive.
var _bag_capacity := "6"
var mana:=RESOURCE_MAX
var stamina:=RESOURCE_MAX
const SPRINT_STAMINA_PER_SECOND := 18.0
const REST_STAMINA_PER_SECOND := 14.0
var _effort_exhausted:=false
var world_clock:=Clock.new()
const Superposition = preload("res://alpha2d/scripts/meadows/meadow_superposition.gd")
var superposition:Superposition
const WhiteVoid = preload("res://alpha2d/scripts/meadows/meadow_white_void.gd")
var white_void:WhiteVoid
const BlackVoid=preload("res://alpha2d/scripts/meadows/meadow_black_void.gd")
var black_void:BlackVoid
var _known_map_points: Dictionary = {}
var _tab_clock:=-1.0
var _self_hold := -1.0
var _self_hold_origin := Vector2.INF
var _self_mouse_hold := false
var _self_mouse_sprint := false
var _self_windup := -1.0
var _self_spec := {}
var _target:=""
var _fx:=ColorRect.new()
const ObserverQuery = preload("res://alpha2d/scripts/runtime2d/observer_query_2d.gd")
const ClosedEyesShader = preload("res://alpha2d/assets/meadows_slice/fx/closed_eyes.gdshader")
const EYE_TRANSITION_SECONDS := .36
const EYE_MIN_RADIUS := .18
const EYE_MAX_RADIUS := .27
var observer := ObserverQuery.new()
var _eye_filter := ColorRect.new()
var _blindout := ColorRect.new()
var _eye_clock := 0.0
var _eyes_held := false
var _run_toggled := false
var _last_ground_click:=Vector2.INF
var _last_ground_click_ms:=-1
var _magic_shift := false
var _mouse_hack_hold := false
var comic_nudge:=preload("res://alpha2d/scripts/meadows/meadow_comic_nudge.gd").new()
var _magic_source := 0 # 1 mouse, 2 keyboard
var _magic_hold_age := 0.0
var _magic_hold_spell := -1
var _magic_hold_actor: EntityBody
var _magic_hold_wand := ""
var _magic_hold_pointer:=Vector2.INF
var _eye_ui_filter := ColorRect.new()
var _eye_ui_buffer := BackBufferCopy.new()
var _eye_to_hack_buffer := BackBufferCopy.new()
var _world_to_eye_buffer := BackBufferCopy.new()

var _prism_glass := ColorRect.new()
var _glass_strength := 0.0
var _pane_motion := PrismPaneMotion.new()
var _pane_hit_image: Image
const PRISM_ZOOM_MIN := 1.0
const PRISM_ZOOM_MAX := 6.6
var _prism_zoom := PRISM_ZOOM_MIN
var _prism_zoom_target := PRISM_ZOOM_MIN
var _fx_time:=0.0
var _hack_tv:=false
const HACK_TV_STRENGTH:=0.68
var _consumables:={}
var _consume_offer:Dictionary={}
var _consume_press_id:=""
var _potion_pointer_id:=""
var _potion_pointer_start:=Vector2.INF
var _potion_pointer_canceled:=false
var _last_potion_click:=Vector2.INF
var _last_potion_click_ms:=0
var _inventory_bodies: Dictionary = {}
var _drag_id := ""
var _drag_slot := -1
var _selection_before_drag := -1
var _drag_start := Vector2.ZERO
const TOOL_DRAG_HOLD := 0.50
var _tool_press_age := -1.0
var _tool_press_pointer := Vector2.ZERO
var _tool_last_player_position := Vector2.INF
const TOOL_FOOT_RADIUS := LooseTools.FOOT
var _drag_follow := DragFollow.new()
var _drag_world_art: Sprite2D
var _drag_source_alpha := 1.0
var _wand_pose: GroundItemPose
var _ordinary_target := false
var _ground_wand := Sprite2D.new()
var _wand_drop_motion := LooseTools.new_motion()
const WandPair = preload("res://alpha2d/scripts/skeleton/wand_pair_2d.gd")
const UndersideProbe = preload("res://alpha2d/scripts/meadows/meadow_underside_probe.gd")
const UndersideView = preload("res://alpha2d/scripts/meadows/meadow_underside_view.gd")
@export var qa_underside_enabled := false
# Main profiles are available only from a real close portrait edit in
# the public sandbox. QA can exercise isolated bank presentation and the
# older explicit editor shortcut; neither flag grants story progression.
@export var qa_profile_enabled:=false
@export var profile_hacking_enabled:=false
var _profile_contact_lease:=false
const PlayerProfile=preload("res://alpha2d/scripts/meadows/meadow_player_profile.gd")
var player_profile:=PlayerProfile.new()
var wand_pair: WandPair
var _underside_probe: UndersideProbe
var _underside_view: UndersideView
var _underside_figure_active := false
var _underside_hud: CanvasGroup

var _pending_item_landings := {}
var _showcase_ground: Dictionary = {}
var _contact_art: GradientTexture2D
var _wand_contact: Sprite2D
var _luna_tint:=Color.WHITE
var _maple_record
var fire := Fire.new()
const ReflectedCast=preload("res://alpha2d/scripts/meadows/meadow_reflected_cast.gd")
var reflected_cast: ReflectedCast
var _body_contacts := BodyContacts.new()
@onready var _dark_music_inscriptions := get_node_or_null("DarkMusicInscriptions") as Node2D
@onready var _prism_inscriptions := get_node_or_null("PrismInscriptions") as Node2D

@export var alpha_embedded:=false

func _ready() -> void:
	if developer_demo and "--qa-turtle-palette" in OS.get_cmdline_user_args():
		qa_turtle_palette_enabled = true
	if developer_demo and qa_turtle_palette_enabled:
		qa_turtle_enabled = true
	super._ready()
	if not is_instance_valid(actor):return
	moon._elemental_leap.warm()
	layer.add_child(rift)
	rift.setup(self)
	wand_projection.setup(self)
	airflow.setup(self)
	player_life.setup(self)
	if developer_demo and get_viewport()==get_tree().root and DisplayServer.get_name()!="headless":
		_hires_cursor=preload("res://alpha2d/scripts/meadows/meadow_hires_cursor.gd").new()
		add_child(_hires_cursor)
		_hires_cursor.setup(self)
	click_walk=ClickWalk.new()
	layer.add_child(click_walk)
	click_walk.setup(self)
	duplication_lake=DuplicationLake.new()
	add_child(duplication_lake)
	duplication_lake.setup(self)
	wand_pair=WandPair.new()
	wand_pair.original=projection # The very same physical wand.
	_underside_view=UndersideView.new()
	add_child(_underside_view)
	if developer_demo and (qa_underside_enabled or "--qa-underside" in OS.get_cmdline_user_args()):
		_underside_probe=UndersideProbe.new()
		layer.add_child(_underside_probe)
		_underside_probe.mount(self)
	_body_contacts.view = self
	add_child(_body_contacts)
	module_runtime=ModuleRuntime.new()
	layer.add_child(module_runtime)
	module_runtime.setup(self)
	breakable_terrain.setup(self)
	layer.add_child(ice_support)
	ice_support.setup(self)
	for rock:Dictionary in authored_breakable_rocks:
		if not rock.get("id") is String or not rock.get("location") is String or not rock.get("bounds") is Rect2 or not rock.get("texture") is Texture2D or not breakable_terrain.register_rock(rock.id,rock.location,rock.bounds,rock.texture):
			push_error("Invalid authored breakable terrain: %s"%rock.get("id",""))
	if developer_demo and (qa_breakable_enabled or "--qa-breakable" in OS.get_cmdline_user_args()):
		breakable_terrain.register_rock("MEADOW_BREAKABLE_TEST",LevelID,Rect2(680,380,54,30),preload("res://alpha2d/assets/meadows_slice/ui/remote/props/stone.webp"))
	world_clock.set_time_of_day(800.0)
	sync_ambient_carrier_motion()
	world_clock.affects_luna=true # Until the player discovers the hourglass hack.
	daylight = Daylight.new()
	add_child(daylight)
	daylight.setup(self,_daylight_backgrounds,_fall_frames)
	superposition=Superposition.new()
	add_child(superposition)
	superposition.setup(self)
	white_void=WhiteVoid.new()
	add_child(white_void)
	white_void.setup(self)
	black_void=BlackVoid.new()
	add_child(black_void)
	black_void.setup(self)
	var screen_layer:=CanvasLayer.new()
	screen_layer.layer=5
	add_child(screen_layer)
	_world_to_eye_buffer.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_world_to_eye_buffer.hide()
	screen_layer.add_child(_world_to_eye_buffer)
	_eye_filter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_eye_filter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var eye_material := ShaderMaterial.new()
	eye_material.shader = ClosedEyesShader
	_eye_filter.material = eye_material
	_eye_filter.hide()
	screen_layer.add_child(_eye_filter)
	# If both effects draw, the hack samples the already desaturated scene.
	_eye_to_hack_buffer.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_eye_to_hack_buffer.hide()
	screen_layer.add_child(_eye_to_hack_buffer)
	_fx.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fx.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var mat:=ShaderMaterial.new()
	mat.shader=HudFX
	_fx.material=mat
	screen_layer.add_child(_fx)
	_blindout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_blindout.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_blindout.color=Color(.012,.012,.014,1.)
	_blindout.hide()
	screen_layer.add_child(_blindout)
	_fx.hide()
	var glass_layer := CanvasLayer.new()
	glass_layer.layer = 4 # Above world art, below hack effects and HUD.
	add_child(glass_layer)
	_prism_glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prism_glass.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var glass_material := ShaderMaterial.new()
	glass_material.shader = PrismGlassFX
	glass_material.set_shader_parameter(&"pane_art", PrismGlassArt)
	glass_material.set_shader_parameter(&"pane_window", PrismInscription.PaneWindow)
	glass_material.set_shader_parameter(&"lens_strength",0.0)
	_prism_glass.material = glass_material
	glass_layer.add_child(_prism_glass)
	_prism_glass.hide()
	var hud_layer:=CanvasLayer.new()
	hud_layer.layer=6
	add_child(hud_layer)
	if is_instance_valid(_underside_view):
		_underside_hud = CanvasGroup.new()
		_underside_hud.fit_margin = 96.0
		_underside_hud.clear_margin = 96.0
		var hologram := ShaderMaterial.new()
		hologram.shader = preload("res://alpha2d/assets/meadows_slice/fx/underside_hud.gdshader")
		_underside_hud.material = hologram
		hud_layer.add_child(_underside_hud)
		_underside_hud.add_child(hud)
	else:
		hud_layer.add_child(hud)
	hud.setup(self)
	hud_layer.add_child(dialogue)
	dialogue.setup(self)
	bag_traveler.setup(self,hud_layer)
	diary = Diary.new()
	add_child(diary)
	diary.setup(self,hud_layer)
	if tool_showcase_enabled:
		hud.available_tools.assign(ToolShowcase.IDs)
	hud.picked.connect(_picked_target)
	hud_layer.add_child(editor)
	editor.submitted.connect(_submit_wand_editor)
	editor.copy_requested.connect(_copy_wand_fauna)
	editor.delete_requested.connect(_delete_wand_fauna)
	editor.dismissed.connect(close_target)
	if developer_demo and tool_showcase_enabled and remote_enabled:
		hud.available_tools.append("remote")
		hud.favorites[6] = "remote"
		remote = Remote.new()
		remote.setup(self,hud_layer)
		add_child(remote)
	if notebook_enabled and tool_showcase_enabled:
		notebook = Notebook.new()
		notebook._language=terminal_bank
		notebook.setup(self,hud_layer)
	else:
		terminal_bank.setup(self)
	ancient_console=AncientConsole.new()
	hud_layer.add_child(ancient_console)
	var console_anchors:=authored_console_anchors.duplicate()
	if developer_demo and "--qa-ancient-console" in OS.get_cmdline_user_args():
		console_anchors[LevelID]=_entrance
	ancient_console.setup(self,console_anchors)
	if tool_showcase_enabled:
		utility_artifacts = UtilityArtifacts.new()
		add_child(utility_artifacts)
		utility_artifacts.setup(self,hud_layer)
		flute = Flute.new()
		add_child(flute)
		flute.setup(self,hud_layer)
		luna_door = LunaDoor.new()
		add_child(luna_door)
		luna_door.setup(self,hud_layer)
		_portal_hint = preload("res://alpha2d/ui/meadows_slice/meadow_portal_hint.gd").new()
		hud_layer.add_child(_portal_hint)
	hud_layer.add_child(tool_window)
	tool_window.dismissed.connect(tool_window.hide)
	tool_window.spell_selected.connect(_choose_tool_spell)
	# Desaturate the complete rendered HUD, without changing its layout or hitboxes.
	var eye_ui_layer := CanvasLayer.new()
	eye_ui_layer.layer = 7
	add_child(eye_ui_layer)
	_eye_ui_buffer.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	_eye_ui_buffer.hide()
	eye_ui_layer.add_child(_eye_ui_buffer)
	_eye_ui_filter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_eye_ui_filter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var eye_ui_material := ShaderMaterial.new()
	eye_ui_material.shader = preload("res://alpha2d/assets/meadows_slice/fx/closed_eyes_ui.gdshader")
	_eye_ui_filter.material = eye_ui_material
	_eye_ui_filter.hide()
	eye_ui_layer.add_child(_eye_ui_filter)
	get_viewport().size_changed.connect(_reposition_panels)
	pause_world.keyboard=false # Breakout is a later design in this route.
	add_child(pause_world)
	add_child(script_recovery)
	script_recovery.setup(self)
	var pause_layer := CanvasLayer.new()
	pause_layer.layer = 72
	add_child(pause_layer)
	_pause_menu = Menu.new()
	_pause_menu.hide()
	pause_layer.add_child(_pause_menu)
	_pause_menu.resume_requested.connect(_resume_meadows)
	_pause_menu.save_requested.connect(_save_from_menu)
	_pause_menu.load_requested.connect(_load_from_menu)
	_pause_menu.exit_requested.connect(_exit_meadows)
	access.set_wand_mode(AccessState.DEVELOPER if developer_demo else AccessState.PLAYFUL)
	duplication_lake.remember_mode()
	_bag_capacity = str(hud.items.size())
	backpack.items.assign(hud.items)
	add_child(backpack)
	backpack.hide()
	if is_instance_valid(tree_visual):
		_maple_record=EntityRecord.new("MEADOW_MAPLE","plant","Клён",parameters,{})
	for id: String in ([] if alpha_embedded else ITEM_NAMES.keys()):
		var category := "drink" if id == "HEALTH_POTION" else ("food" if id == "DONUT" else "prop")
		var body := spawn_entity({"id": id, "category": category, "label": ITEM_NAMES[id], "material": parameters.get_spec(category, "material")["default"]}, FIELD.get_center(), 0.0)
		if not is_instance_valid(body):
			# Do not display a slot for an item that has no registered instance.
			var slot := backpack.items.find(id)
			if slot >= 0:
				backpack.items[slot] = ""
			continue
		body.reparent(layer, true)
		body.set_parameter("pickable", true)
		body.set_parameter("size", 0.45)
		body.set_stowed(true)
		_inventory_bodies[id] = body
		if category != "prop":
			_consumables[id] = body.record
		if id == "HEALTH_POTION":
			body.food_effects.assign(ConsumableProfile.RECIPES["ALC-R12"])
			body.set_parameter("edible", true)
			body.set_parameter("portions", 1)
		elif id == "DONUT":
			body.set_parameter("edible", true)
		var item := Sprite2D.new()
		item.texture = hud.art("inventory/items/" + Hud.ITEM_ART[id])
		item.position = Vector2(0, -14)
		if item.texture != null:
			item.scale = Vector2.ONE * (37.0 / maxf(item.texture.get_width(), item.texture.get_height()))
			body.add_child(item)
			_register_loose_item_art(body,item)
			body._marker.hide()
	_refresh_bag()

	_refresh_ground_wand_art()
	_ground_wand.hide()
	_wand_contact = _soft_contact(layer,WAND_GROUND_CONTACT)
	_wand_contact.hide()
	layer.add_child(_ground_wand)
	_wand_pose = _new_ground_wand_pose(_ground_wand,_wand_contact)
	layer.add_child(fire)
	reflected_cast=ReflectedCast.new()
	layer.add_child(reflected_cast)
	reflected_cast.setup(self)
	fire.creature_harmed.connect(_remember_creature_health)
	fire.hostile_hit.connect(module_runtime.respond_to_attack)
	fire._protection=module_runtime.crystal.intercept
	if developer_demo and qa_wood_enabled:
		_add_cast_target(Fire.WOOD, "Тестовые дрова", "WOOD", Vector2(545,440), "firewood_test.svg", 2.0)
	if developer_demo and qa_stone_enabled:
		_add_cast_target(Fire.STONE, "Тестовый камень", "STONE", Vector2(559,516), "firestone_test.svg", 1.9)

	_fox = _spawn_demo_fauna(FOX_ID, "fox", "Лисичка", FOX_PATH, .8, .95)
	if is_instance_valid(_fox):
		_fox.set_parameter("speed", .9)
		_fox.set_parameter("rideable", true)
		_fox.configure_seat(24.0, EntityBody.SEAT_CAPACITY, false)
		_fox_cel = _add_fauna_visual(_fox,"fox")
		fire.track_body(_fox,_fox_cel)
	# The turtle remains available for its narrow regression, not the live F6 scene.
	if qa_turtle_enabled:
		_turtle = _spawn_demo_fauna(TURTLE_ID, "turtle", "Черепашка", TURTLE_PATH, 1.0, 1.35)
		if is_instance_valid(_turtle):
			_turtle.set_parameter("size", .8)
			_turtle.set_parameter("speed", .4)
			_turtle_cel = _add_fauna_visual(_turtle,"turtle")
			_attach_turtle_palette_panel((hud.get_parent() if _underside_hud == null else _underside_hud.get_parent()) as CanvasLayer)

	if is_instance_valid(utility_artifacts) and not alpha_embedded:
		utility_artifacts.reality_stamp.setup_lamp()
		utility_artifacts.antimemetic.ensure_residents()
		reset_camera_for_location()
	observation_surfaces.setup(self)
	for spec:Dictionary in spatial.hidden_bridge_specs()+spatial.fragile_bridge_specs()+spatial.observation_bridge_specs()+spatial.carrier_specs():
		if not observation_surfaces.register_spec(spec):push_error("Invalid registered physical bridge/support: %s"%spec.id)
	for spec:Dictionary in spatial.natural_support_specs():
		if not observation_surfaces.register_spec(spec):
			push_error("Invalid registered natural support: %s"%spec.id)
			set_physics_process(false)
			return
	for spec:Dictionary in authored_observation_surfaces:
		if not observation_surfaces.register_spec(spec):push_error("Invalid authored observation surface: %s"%spec.get("id",""))
	observation_surfaces.sync(false)
	world_clock.minute_changed.connect(_calendar_minute_changed)
	blind_passages.setup(self)
	passenger_routes.setup(self)
	hostility_fields.setup(self)
	montage_seams.setup(self)
	observation_gates.setup(self)
	for spec:Dictionary in authored_observation_gates:
		if not observation_gates.register_spec(spec):push_error("Invalid authored observation gate: %s"%spec.get("id",""))
	for spec:Dictionary in spatial.natural_barrier_specs()+spatial.observation_gate_specs():
		if not observation_gates.register_spec(spec):
			push_error("Invalid registered conditional barrier: %s"%spec.id)
			set_physics_process(false)
			return
	autonomous_routes.setup(self)
	directed_routes.setup(self)
	volume_drive.setup(self)
	swim_control.setup(self)
	if not _mount_authored_population():
		push_error("F6 authored population could not be mounted")
		set_physics_process(false)
		return
	fountain_supply.sync(self)


# A fresh scene mounts stable authored bodies once. Profile restoration replaces
# this registry with the saved one (including absences after consumption/delete).
func _mount_authored_population()->bool:
	if entities.count_live()+spatial.population.size()>_entity_limit():return false
	var built:Array[EntityBody]=[]
	for spec:Dictionary in spatial.population.values():
		var body:EntityBody
		match spec.form:
			"fox","turtle":
				var kind:String=spec.form
				body=_spawn_demo_fauna(spec.id,kind,"Лисичка" if kind=="fox" else "Черепашка",spec.path,.9,1.3,spec.height)
				if body!=null:
					body.set_parameter("speed",.9 if kind=="fox" else .4)
					if kind=="turtle":body.set_parameter("size",.8)
					var art:=_add_fauna_visual(body,kind)
					fire.track_body(body,art)
			"emot":
				body=utility_artifacts.antimemetic.spawn_emot(spec.id,spec.point,spec.height)
				if is_instance_valid(body):
					if spec.get("fountain_source",false) and spec.daily_schedule.is_empty():body.set_parameter("behavior_mode","IDLE")
					if spec.has("hostility_field"):
						body.set_parameter("behavior_mode","IDLE")
						body.set_parameter("luna_relation","HOSTILE")
					utility_artifacts.antimemetic.mount(body)
			"antimemetic_monolith":
				body=utility_artifacts.antimemetic.spawn_monolith(spec.id,spec.point,spec.height,spec.inscription)
				if is_instance_valid(body):utility_artifacts.antimemetic.mount(body)
			"donut","rainbow_donut","healing_potion","color_potion":
				body=create_meadow_consumable(spec.id,{"donut":"DONUT","rainbow_donut":"RAINBOW_DONUT","healing_potion":"ALC-R12","color_potion":"COLOR_VIAL"}[spec.form],spec.point,spec.height,-1,spec.dose)
			_:
				if PropForms.known(spec.form):body=PropForms.mount_new(self,spec)
		if is_instance_valid(body):
			built.append(body)
			sync_location_recovery(body)
		if not is_instance_valid(body) or body.location_id!=spec.location or not body.fits_walls_at(spec.point,spec.height,body.foot_radius()) or not autonomous_routes.validate_authoring(body,spec):
			push_error("Authored body conflicts with live geometry or registry: "+spec.id)
			for b in built:
				_ambient_patrols.erase(b.entity_id)
				_inventory_bodies.erase(b.entity_id)
				_consumables.erase(b.entity_id)
				hud.instance_item_art.erase(b.entity_id)
				fire.untrack_body(b)
				entities.unregister_entity(b.entity_id)
				b.free()
			return false
	return true


func _add_fauna_visual(body: EntityBody, kind: String) -> FaunaSprite:
	var sprite := FaunaSprite.new()
	sprite.ground_contact = body.get_meta(&"meadow_ground_contact", null) as Sprite2D
	if kind == "fox":
		sprite.fox_motion = true
		sprite.riding_surface_updated.connect(_layout_mount_rider.bind(body))
	else:
		sprite.cels.assign(TURTLE_CELS)
		sprite.coat_masks.assign(TurtleCoat.MASKS)
		sprite.angry_cels.assign(TURTLE_ANGRY_CELS)
		sprite.angry_masks.assign(TURTLE_ANGRY_MASKS)
		sprite.coat_palettes = TurtleCoat.PALETTES
		sprite.coat_mask_has_trim = true
		sprite.contacts.assign([Vector2(.51,.97),Vector2(.51,.97),Vector2(.51,.97),Vector2(.51,.97)])
		sprite.visual_height = 81.0
		sprite.step_distance = 4.0
		sprite.blink_period = 5.2
	sprite.paw_contact.connect(_fox_paw_contact)
	body.add_child(sprite)
	return sprite


func mount_named_hero(body:EntityBody)->bool:
	var key:=NamedHeroes.key_for(body.record.category)
	if key.is_empty() or body.has_meta(&"named_hero_visual"):return false
	body._marker.hide()
	body.self_modulate.a=0.
	var contact:=_soft_contact(body,Vector2(NamedHeroes.SHADOW_WIDTH[key],15.))
	contact.position=Vector2(0,1)
	var art:=NamedHeroVisual.new()
	body.add_child(art)
	if not art.mount(body,key,contact):
		art.free()
		contact.free()
		return false
	body.set_meta(&"named_hero_visual",art)
	named_hero_pairs.register(body as NamedHeroBody)
	fire.track_body(body,art._sprite)
	return true

func spawn_named_hero(key:String,point:Vector2,height:float,identity:="")->EntityBody:
	if not NamedHeroes.NAMES.has(key):return null
	var id:=NamedHeroes.base_id(key) if identity.is_empty() else identity
	var body:=spawn_entity(NamedHeroes.definition(key,id),point,height)
	if not is_instance_valid(body):return null
	body.reparent(layer,true)
	body.set_parameter("pickable",false)
	body.set_parameter("rideable",false)
	if not mount_named_hero(body):
		entities.unregister_entity(id)
		body.free()
		return null
	return body

# Opt-in playtest only. These actors are not assigned campaign story homes.
# Author's named sandbox includes a transferable donor for Scanner practice.
# Do not install artificial properties in the ordinary campaign/meadow.
func seed_named_audit_donor()->bool:
	# Existing recipes are available for this explicit playtest, not the campaign.
	if is_instance_valid(remote):remote._seen_props["DONUT"]=true
	if is_instance_valid(utility_artifacts):utility_artifacts.brewing.learned["ALC-R12"]=true
	if not is_instance_valid(_fox) or not _fox.record.get_component("ABILITY_SET").is_empty():return false
	return _fox.record.set_component("ABILITY_SET",{"instances":{
		"AUDIT_FOX_GLOW":{"ability_id":"GLOW","enabled":true,"protected":false},
		"AUDIT_FOX_DESCENT":{"ability_id":"SLOW_FALL","enabled":true,"protected":false}
	}})

func spawn_named_hero_trial()->int:
	var count:=0
	var origin:Vector2=actor.position
	for key:String in NamedHeroes.NAMES:
		for radius:float in [125.,185.,245.,300.]:
			var made:=false
			for i in 12:
				var angle:float=(float(i)+float(count)*1.7)*TAU/12.
				var p:=origin+Vector2.from_angle(angle)*radius
				if _entity_location(p)!=actor.location_id:continue
				var spaced:=true
				for id:String in entities.list_ids():
					var other:=entities.get_entity(id) as EntityBody
					if other is NamedHeroBody and other.position.distance_to(p)<95.:
						spaced=false
						break
				if not spaced:continue
				if is_instance_valid(spawn_named_hero(key,p,actor.motion.elevation)):
					count+=1
					made=true
					break
			if made:break
	return count

func _add_cat_visual(body: EntityBody) -> void:
	body._marker.hide()
	body.self_modulate.a = 0.0
	var art := CatSprite.new()
	var shadow := Sprite2D.new()
	shadow.texture = _tree_contact_shadow()
	shadow.show_behind_parent = true
	art.shadow = shadow
	body.add_child(art)
	body.add_child(shadow)


func _attach_turtle_palette_panel(hud_layer: CanvasLayer) -> void:
	if not developer_demo or not qa_turtle_palette_enabled or not is_instance_valid(_turtle_cel):
		return
	_turtle_palette_panel = TurtlePaletteSlider.new()
	hud_layer.add_child(_turtle_palette_panel)
	_turtle_palette_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_turtle_palette_panel.offset_left = -242.0
	_turtle_palette_panel.offset_right = 242.0
	_turtle_palette_panel.offset_top = 25.0
	_turtle_palette_panel.offset_bottom = 96.0
	_turtle_palette_panel.amount_changed.connect(_preview_turtle_spectrum)
	_turtle_palette_panel.apply_requested.connect(func(value: float) -> void:
		_paint_turtle_spectrum(value)
	)


func _preview_turtle_spectrum(value: float) -> void:
	var stop := TurtleCoat.spectrum_at(value)
	if not stop.is_empty():
		_turtle_palette_panel.show_blend(stop["from"],stop["to"],stop["t"])


func _paint_turtle_spectrum(value: float, new_size := -1.0) -> bool:
	if (not developer_demo or not is_instance_valid(_turtle_cel) or is_instance_valid(_turtle_paint_fx)
			or not _target.is_empty() or not pause_world.mode.is_empty()):
		return false
	var stop := TurtleCoat.spectrum_at(value)
	if stop.is_empty():
		return false
	_turtle_paint_fx = PinkRain.new()
	_turtle_paint_fx.recolor = true
	_turtle_paint_fx.bind_sprite(_turtle_cel)
	_turtle_paint_fx.painted.connect(func() -> void:
		if is_instance_valid(_turtle_cel) and is_instance_valid(_turtle):
			_turtle_cel.set_coat_palette_mix(stop["from"],stop["to"],stop["t"])
			if new_size > 0.0:
				_turtle.set_parameter("size",new_size)
	)
	_turtle_cel.add_child(_turtle_paint_fx)
	return true


func _quick_turtle_paint() -> bool:
	if not is_instance_valid(_turtle):
		return false
	var current := float(_turtle.get_parameter("size"))
	var target_size := _turtle_paint_rng.randf_range(.62,1.30)
	if absf(target_size-current) < .07:
		target_size = 1.28 if current < .95 else .65
	return _paint_turtle_spectrum(_turtle_paint_rng.randf(),target_size)


func _soft_contact(parent: Node, extent: Vector2) -> Sprite2D:
	if _contact_art == null:
		var ramp := Gradient.new()
		ramp.offsets = PackedFloat32Array([0.0,.25,.5,.75,1.0])
		ramp.colors = PackedColorArray([Color(.15,.12,.18,.36),Color(.15,.12,.18,.31),
			Color(.15,.12,.18,.20),Color(.15,.12,.18,.065),Color(.15,.12,.18,0)])
		_contact_art = GradientTexture2D.new()
		_contact_art.gradient = ramp
		_contact_art.fill = GradientTexture2D.FILL_RADIAL
		_contact_art.fill_from = Vector2(.5,.5)
		_contact_art.fill_to = Vector2(1,.5)
		_contact_art.width = 128
		_contact_art.height = 128
	var contact := Sprite2D.new()
	contact.texture = _contact_art
	contact.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	contact.scale = extent / _contact_art.get_size()
	parent.add_child(contact)
	return contact


func _spawn_demo_fauna(id: String, kind: String, label: String, path: Array,
		initial_rest: float, rest_between_legs: float, height:=0.0) -> EntityBody:
	var body := spawn_entity({"id":id,"category":kind,"label":label,"material":"FABRIC"}, path[0],height)
	if not is_instance_valid(body):
		return null
	body.reparent(layer,true)
	body._marker.hide()
	body.self_modulate.a = 0.0
	var shadow := _soft_contact(body,Vector2(50,14))
	shadow.position = Vector2(0,1.0)
	body.set_meta(&"meadow_ground_contact", shadow)
	if id == FOX_ID:
		_fox_contact = shadow
	_ambient_patrols[id] = {"body":body,"kind":kind,"path":path,"leg":1,
		"rest":initial_rest,"rest_between_legs":rest_between_legs}
	return body


func _add_cast_target(id: StringName, label: String, material: String, at: Vector2, file: String, size: float) -> void:
	var target := spawn_entity({"id": String(id), "category": "prop", "label": label, "material": material}, at, 0.0)
	if is_instance_valid(target):
		target.reparent(layer, true)
		target.set_parameter("size", size)
		fire.add_target(target, load(WORLD + file))

func _manual_run_requested() -> bool:
	return _run_toggled

func _casting_allowed() -> bool:
	if comic_nudge.busy():return false
	if is_instance_valid(module_runtime) and module_runtime.hug.blocks_attack(actor):return false
	if not is_instance_valid(actor) or not actor.accepts_player_input() or actor.has_passenger() or actor.is_attached() or SwimControl.can_drive(actor):
		return false
	return actor.record.category=="player" and active_character_key()=="LUNA" and developer_demo and projection.carried and hud.active_tool() == "wand" and _can_use_scene_controls(true) \
		and not hud.catalog_open and not _selected_pocket() and _drag_id.is_empty() and (cursor_aim_enabled or (_route_input if _driven else _keyboard_movement()).is_zero_approx())


func request_cast_at(screen: Vector2) -> bool:
	if active_character_key()!="LUNA":return false
	if is_instance_valid(module_runtime) and module_runtime.hug.blocks_attack(actor):return false
	if is_instance_valid(reflected_cast) and reflected_cast.busy():return false
	if magic.selected in SpatialWand.IMPLEMENTED:return SpatialWand.cast(self,screen)
	if magic.selected==Magic.HACK:
		return is_instance_valid(reflected_cast) and fire.clock<0.0 and not is_instance_valid(fire.shot) and reflected_cast.begin_signal(screen)
	if not _casting_allowed() or not fire.can_start(magic, mana) or not screen.is_finite() or not hud.hit(screen).is_empty():
		return false
	var projected := get_viewport().get_canvas_transform().affine_inverse() * screen
	# Input can change before the next physics tick updates the walking pose.
	var movement := _route_input if _driven else _keyboard_movement()
	var fallback := movement if movement.length_squared() > 0.002 else moon.locomotion_heading()
	var aim:=fire.point_for_click(projected)
	var water:=Vector3.INF
	if is_zero_approx(aim.z) and magic.selected in [1,0]:
		water=ice_support.pointer(screen,actor.get_world_location_id())
		if magic.selected==0 and water.is_finite() and not ice_support.frozen_at(Vector2(water.x,water.y)):water=Vector3.INF
	return fire.begin(water if water.is_finite() else aim,actor.position,magic.selected,fallback,water.is_finite(),not actor.motion.grounded,projected)

func species_available(category: String) -> bool:
	return category != "cat" or qa_placeholder_cat


var _spawning_lake_birth := false

func spawn_lake_birth(definition: Dictionary,point: Vector2) -> EntityBody:
	if not LakeGeometry.water_touch(point) or not definition.get("category") in ["player","fox","turtle","emot"]:return null
	_spawning_lake_birth=true
	var body:=spawn_entity(definition,point,0.0)
	_spawning_lake_birth=false
	return body

func _spawn_on_support(body: EntityBody,point: Vector2,height: float) -> bool:
	if _spawning_lake_birth:
		return height==0.0 and LakeGeometry.water_touch(point) and not body._is_dry(point,height) and body.motion.start_on_safe_support(point,height,body.surfaces)
	return super._spawn_on_support(body,point,height)

func spawn_entity(definition: Dictionary, point: Vector2, height: float) -> EntityBody:
	if not species_available(str(definition.get("category",""))):
		return null
	var body := super.spawn_entity(definition, point, height)
	if body is Fauna:
		body.birth_point = point
		body.birth_height = height
	return body


func _starts_alive(category: String) -> bool:
	return NamedHeroes.is_named(category) or category in ["fox", "turtle", "cat", "emot", "emot_giant"] or super._starts_alive(category)

func _prepare_map() -> void:
	super._prepare_map()
	# Same registered spatial passport as the other world regions.
	if spatial.regions.has(LakeGeometry.ID):_mount_region_geometry(LakeGeometry.ID)

func _build_entity(definition: Dictionary) -> EntityBody:
	if not NamedHeroes.valid_identity(definition):return null
	if definition.get("id") is String and DuplicationLake.is_clone_id(definition.id) and definition.get("category") == "player":
		if definition.get("material") != "FABRIC": return null
		var body := EntityBody.new()
		_configure_body(body,definition.id)
		body.record=EntityRecord.new(definition.id,"player","Луна",parameters,{"material":"FABRIC","alive":true,"asleep":false,"ai_enabled":false,"control_source":"NONE"})
		body.world_registry=entities
		body.size_scales_damage=true
		return body
	var result:=super._build_entity(definition)
	if is_instance_valid(result):
		var seat:Dictionary=spatial.population.get(result.entity_id,{}).get("seat",{})
		if not seat.is_empty() and not result.configure_seat(float(seat.height),float(seat.capacity),seat.protected):
			result.free()
			return null
	return result

# F6 locations share a coordinate plane, but home/physics recovery and
# local AI must follow the registered body, not the camera or birth screen.
func _configure_body(body:ElevationBody,entity_id:String)->void:
	super._configure_body(body,entity_id)
	# Physical Luna form (including her duplicate), not whichever creature is controlled.
	body.quick_jump_enabled=entity_id==ENTITY_ID or DuplicationLake.is_clone_id(entity_id)
	body.jumped.connect(observation_surfaces.jumped_from.bind(body))
	body.terminal_fall_handler=player_life.terminal_fall
	body.carrier_loss_handler=preload("res://alpha2d/scripts/meadows/meadow_attachment_loss.gd").release.bind(self)
	if body is EntityBody:
		body.magic_stasis_scaled_clock=true
		body.track_local_history=true
		if not spatial.burrow_routes.is_empty():body.voluntary_motion_block_provider=_module_holds_motion
		body.directed_navigation_provider=directed_routes.drive
		body.spaced_pursuit=true
		body.attack_drive_provider=AttackDrive.drive.bind(self)
		body.volumetric_drive_provider=volume_drive.tick
		body.volumetric_release_provider=volume_drive.release
		if not spatial.swim_passages.is_empty():body.volumetric_crossing_provider=preload("res://alpha2d/scripts/meadows/meadow_swim_passage.gd").cross.bind(self)
		body.directed_height_region=directed_routes.enabled
		if hostility_fields.wants_identity(entity_id):body.ecological_social_provider=hostility_fields.directive_for
	if body is Fauna:
		body.respawned.connect(_fauna_location_after_respawn.bind(body))
		body.lethal_recovery=_try_fauna_rebirth

func _module_holds_motion(body:EntityBody)->bool:
	return is_instance_valid(module_runtime) and (module_runtime.grip.active(body) or body.has_meta(&"strong_hug_held") or module_runtime.burrow.holds_voluntary_motion(body))

func make_snapshot()->Dictionary:
	var snapshot:=super.make_snapshot()
	for row:Dictionary in snapshot.entities:
		var b:EntityBody=entities.get_entity(row.id)
		if b is NamedHeroBody:row.hero_walk=b.walk_snapshot()
		var state:=AttackDrive.state(b)
		if not state.is_empty():row.attack_cycle=state
	snapshot.named_hero_pairs=named_hero_pairs.snapshot(self)
	snapshot.delayed_echo=delayed_echo.snapshot()
	return snapshot

func apply_snapshot(data:Dictionary)->bool:
	if not NamedHeroPairs.valid_state(data.get("named_hero_pairs",{}),data.get("entities")) or not DelayedEcho.valid_state(data.get("delayed_echo",{}),data.get("entities")):return false
	replacing_entities=true
	var accepted:=super.apply_snapshot(data)
	replacing_entities=false
	if accepted:
		named_hero_pairs.restore(data.get("named_hero_pairs",{}),self)
		delayed_echo.restore(self,data.get("delayed_echo",{}))
	return accepted

func _try_fauna_rebirth(body:EntityBody)->bool:
	return is_instance_valid(module_runtime) and is_instance_valid(module_runtime.ashes) and module_runtime.ashes.try_rebirth(body)

func _fauna_location_after_respawn(_identity:String,body:Fauna)->void:
	body.location_id=_entity_location(body.position)
	sync_location_recovery(body)
	if is_instance_valid(utility_artifacts):utility_artifacts.portals.forget_traveler(body)

func sync_location_recovery(body:EntityBody)->void:
	volume_drive.release(body)
	for key in [&"meadow_shore_exact_goal",AutonomousRoute.AIR_EXACT]:
		if body.has_meta(key):body.remove_meta(key)
	var at:Vector2=body.motion._safe_position
	var height:float=body.motion._safe_elevation
	if _entity_location(at)==body.location_id and body.motion._has_support(at,height,_decks,true) and body._is_dry(at,height) and body.fits_walls_at(at,height,body.foot_radius()):
		body.emergency_anchor=Vector3(at.x,at.y,height)
	elif _entity_location(Vector2(body.emergency_anchor.x,body.emergency_anchor.y))!=body.location_id and is_instance_valid(utility_artifacts):
		var entry:Dictionary=spatial.resolve_entry(route,body.location_id,access.avatar_access_level)
		if entry.get("ok",false):
			var point:Vector2=entry.position
			var anchor:Vector3=utility_artifacts.portals._find_return(body,Vector3(point.x,point.y,entry.height),body.location_id)
			if anchor.is_finite():body.emergency_anchor=anchor
	if body is Fauna:
		var foreign:bool=_entity_location(body.birth_point)!=body.location_id
		body.set_meta(&"meadow_foreign_patrol",foreign)
		if foreign:
			body.autonomous_destination=Vector2.INF
			body.ambient_destination=Vector2.INF
			body.profile_interest=Vector2.INF
			body.music_interest=Vector2.INF

func _create_entity_body(identity: String, category: String) -> EntityBody:
	if NamedHeroes.is_named(category):return NamedHeroBody.new()
	if category=="emot_giant":
		return preload("res://alpha2d/scripts/meadows/meadow_dinosaur_body.gd").new()
	if category == "fox":
		var fox := FoxBody.new()
		fox.uses_relation_cards = true
		return fox
	if category == "turtle":
		var turtle := preload("res://alpha2d/scripts/meadows/meadow_turtle_body.gd").new()
		turtle.uses_relation_cards = true
		return turtle
	var body := super._create_entity_body(identity,category)
	body.uses_relation_cards = category in ["fox","turtle","cat"] or (category=="emot" and spatial.population.get(identity,{}).has("hostility_field"))
	return body


func _tick_demo_fauna(dt: float) -> void:
	autonomous_routes.begin_tick()
	for route_state: Dictionary in _ambient_patrols.values():
		var body := route_state["body"] as EntityBody
		if not is_instance_valid(body):
			continue
		if body.magic_stasis_remaining>0.0:continue
		if body.stowed:
			AutonomousRoute.stop(body,AutonomousRoute.DRIVE)
			AutonomousRoute.stop(body,TidyRound.DRIVE)
			continue
		var spec:Dictionary=spatial.population.get(body.entity_id,{})
		if not spec.get("tidy_targets",[]).is_empty():
			TidyRound.tick(self,body,spec,dt)
			continue
		if DailySchedule.tick(self,body,spec,dt):
			AutonomousRoute.stop(body,AutonomousRoute.DRIVE)
			continue
		if not spec.get("journey_route",[]).is_empty():
			autonomous_routes.tick_journey(body,spec,dt,DailySchedule._can_schedule(body,spec,false) and not body.has_meta(&"temporal_discrete") and body.world_motion_scale>0.)
			continue
		if not spec.get("air_route",[]).is_empty() or not spec.get("swim_route",[]).is_empty():
			autonomous_routes.tick_volume_patrol(body,spec,dt,DailySchedule._can_schedule(body,spec) and not body.has_meta(&"temporal_discrete") and body.world_motion_scale>0.)
			continue
		if not spec.get("walk_route",[]).is_empty():
			autonomous_routes.tick_patrol(body,spec,dt,DailySchedule._can_schedule(body,spec) and not body.get_parameter("asleep") and not body.has_meta(&"temporal_discrete") and body.world_motion_scale>0.)
			continue
		if body is FoxBody or body.record.category=="emot":
			continue # These bodies own their ordinary wandering outside authored intent.
		if body.get_meta(&"meadow_foreign_patrol",false):
			body.autonomous_destination=Vector2.INF
			continue
		if not body.get_parameter("alive") or body.get_parameter("asleep") or not body.get_parameter("ai_enabled") \
				or body.get_parameter("behavior_mode") != "WANDER" or body.get_parameter("luna_relation") != "NEUTRAL" or body.has_directed_relation():
			body.autonomous_destination = Vector2.INF
			continue
		if route_state["rest"] > 0.0:
			route_state["rest"] -= dt
			body.autonomous_destination = Vector2.INF
			continue
		var path: Array = route_state["path"]
		var point: Vector2 = path[route_state["leg"]]
		if body.position.distance_to(point) < 9.0:
			route_state["leg"] = (route_state["leg"] + 1) % path.size()
			route_state["rest"] = route_state["rest_between_legs"]
			body.autonomous_destination = Vector2.INF
		else:
			body.autonomous_destination = point


# Resolve the same clock before a physics checkpoint (including accelerated
# absence) rather than waiting for the next render frame.
func sync_ambient_carrier_motion()->void:
	if ambient_carrier_views.is_empty():return
	var minute:float=world_clock.precise_minute_of_day()
	for row:Array in ambient_carrier_views.values():
		for assembly:Node2D in row:assembly.sync_motion(minute)

# Input intent is transient. Never persist it in a world snapshot.
var _landing_jump_until := -1

func _landing_controls_free() -> bool:
	return _can_use_scene_controls(true) and not actor.is_attached() and actor.world_motion_scale > 0.0 \
		and _drag_id.is_empty() and not hud.bag_open and not hud.catalog_open \
		and not notebook.has_focus_mode() and not remote.has_focus_mode() \
		and not utility_artifacts.portals.takes_input() and not SwimControl.can_drive(actor)

func _physics_process(dt: float) -> void:
	_step_tool_use_pose(dt)
	if _magic_source!=0 and (not is_instance_valid(actor) or not _magic_mode()):_end_magic_gesture(true)
	if comic_nudge.busy() and not comic_nudge.available(self):comic_nudge.cancel()
	var pending_jump := _landing_jump_until
	_landing_jump_until = -1
	if is_instance_valid(actor):swim_control.tick()
	if history_jump_pending or not is_instance_valid(actor):return
	var held_id:String=hud.active_tool()
	moon.profile_holding=active_character_key()!="LUNA" and (held_id=="wand" or (held_id in ToolShowcase.GROUND_EDGE and held_id!="luna-door")) and _profile_tool_active(held_id) and not actor.stowed and not actor.is_attached() and not actor.has_passenger() and _drag_id.is_empty() and not Knockdown.active(actor)
	wand_projection.tick_phantom(dt)
	blind_passages.tick()
	montage_seams.tick(dt)
	if is_instance_valid(black_void) and black_void.active:
		actor.environmental_wind=Vector3.ZERO
		black_void.tick(dt)
		return
	if script_recovery.tick(dt):return
	if is_instance_valid(utility_artifacts):utility_artifacts.reconcile_pull()
	player_life.observe_abyss(actor)
	player_life.tick(dt)
	if player_life.terminal:return
	if is_instance_valid(utility_artifacts):utility_artifacts.time_forward.reconcile()
	var absence:bool=is_instance_valid(utility_artifacts) and utility_artifacts.time_forward.active()
	bridge_hesitation.observe(actor,absence)
	if absence:bridge_hesitation.cancel()
	if bag_traveler.active():
		bag_traveler.tick(dt)
		return
	if is_instance_valid(superposition) and superposition.escaping():
		if is_instance_valid(click_walk):click_walk.cancel()
		superposition.tick_escape(dt)
		return
	if is_instance_valid(white_void) and white_void.active:
		actor.environmental_wind=Vector3.ZERO
		if is_instance_valid(click_walk):click_walk.cancel()
		super._physics_process(dt)
		white_void.tick()
		return
	var world_dt := world_clock.sim_delta(dt)
	if world_dt>0. and pause_world.mode.is_empty():fountain_supply.sync(self)
	if is_instance_valid(ice_support) and pause_world.mode.is_empty():ice_support.tick(world_dt)
	if is_instance_valid(duplication_lake): duplication_lake.tick(world_dt)
	var addressing:bool=is_instance_valid(luna_door) and luna_door.addresses.busy()
	if addressing:
		if is_instance_valid(click_walk):click_walk.cancel()
		luna_door.tick(dt)
	elif is_instance_valid(luna_door) and luna_door.running():
		var old_drive:=_route_input
		var old_driven:=_driven
		var old_run:=_route_run
		if not luna_door.moving_between_rooms():
			var manual:=_route_input if _driven else _keyboard_movement()
			if click_walk.active:
				if not manual.is_zero_approx() or not observer.luna_eyes_open:click_walk.cancel()
				else:
					_route_input=click_walk.drive(actor,dt)
					_driven=true
					_route_run=click_walk.running
			airflow.tick()
			super._physics_process(dt)
			moon._hide_contact = true
			moon.queue_redraw()
		else:click_walk.cancel()
		_route_input=old_drive
		_driven=old_driven
		_route_run=old_run
		luna_door.tick(dt)
		return
	_update_fox_tremor(dt)
	if not pause_world.mode.is_empty():
		bridge_hesitation.cancel()
		if is_instance_valid(click_walk):click_walk.cancel()
		return
	# Physical geometry is resolved before the next motion step. Do not
	# change the world beneath a frozen editor/paused simulation.
	observation_gates.tick(world_dt)
	observation_surfaces.tick_fragile(world_dt)
	observation_surfaces.tick_carriers(world_dt)
	_sync_observation_surfaces()
	airflow.tick()
	var previous_drive := _route_input
	var previous_driven := _driven
	var previous_run := _route_run
	if wand_projection.phantom_active():
		_route_input=Vector2.ZERO
		_driven=true
		_route_run=false
	# Ordinary addressed travel is a brief player-only transition: all
	# existing locations and their clocks keep simulating underneath.
	if addressing or (is_instance_valid(ancient_console) and ancient_console.visible):
		_route_input=Vector2.ZERO
		_driven=true
		_route_run=false
	var manual := _route_input if _driven else _keyboard_movement()
	if click_walk.active:
		if not manual.is_zero_approx() or not _click_walk_allowed() or actor.stowed:
			click_walk.cancel()
		else:
			if click_walk.boarding_time>0.0:
				var target:=click_walk.boarding_target
				click_walk.boarding_time-=dt
				if not is_instance_valid(target) or click_walk.boarding_time<=0.0 or target.stowed or target.location_id!=actor.location_id:
					click_walk.cancel()
				elif actor.position.distance_to(target.position)<=actor.BOARD_RADIUS or click_walk.destination.distance_to(target.position)>actor.BOARD_RADIUS-5.0:
					var remaining:=click_walk.boarding_time
					click_walk.cancel()
					_try_ride_interaction(target,remaining)
			var auto_drive:=click_walk.drive(actor,dt)
			if not auto_drive.is_zero_approx():
				_route_input=auto_drive
				_driven=true
				_route_run=click_walk.running
	if is_instance_valid(superposition) and (not is_instance_valid(luna_door) or not luna_door.running()) and (not is_instance_valid(flute) or not flute.playing):
		var movement:=_route_input if _driven else _keyboard_movement()
		if superposition.try_escape(movement):
			_route_input=previous_drive
			_driven=previous_driven
			_route_run=previous_run
			click_walk.cancel()
			return
		superposition.physics_tick(dt)
	if is_instance_valid(flute) and flute.playing:
		_route_input = Vector2.ZERO
	if hud.map_large or tool_window.visible:
		_route_input = Vector2.ZERO
	if is_instance_valid(utility_artifacts):
		utility_artifacts.physics_tick(dt)
	if is_instance_valid(utility_artifacts) and utility_artifacts.time_forward.active():
		_route_input=utility_artifacts.time_forward.drive(dt)
		_driven=true
		_route_run=false
	else:
		var intended:=_route_input if _driven else _keyboard_movement()
		var permitted:=bridge_hesitation.filter(actor,intended,dt)
		if not bridge_hesitation.busy():permitted=rift.filter_head_dip(actor,permitted)
		if not permitted.is_equal_approx(intended):
			_route_input=permitted
			_driven=true
			_route_run=false
		if bridge_hesitation.phase=="LOOK":
			# Existing approved front-facing cel; dedicated surprise / careful
			# step master belongs to the later common animation audit.
			moon.direction=&"south"
	if passenger_routes.active():
		_route_input=passenger_routes.tick(dt,manual)
		_driven=true
		_route_run=passenger_routes.phase=="RUN"
	# The approved blink artwork can indicate rest until a dedicated sleeping
	# master is drawn. Personal observation remains its own mechanic.
	moon.eyes_closed=not observer.luna_eyes_open or actor.get_parameter("asleep")
	if pending_jump >= Engine.get_physics_frames() and _landing_controls_free():
		if actor.motion.grounded:
			_jump_with_elemental_leap(actor)
		elif actor.motion.vertical_speed < 0.0:
			_landing_jump_until = pending_jump
	super._physics_process(dt)
	if is_instance_valid(flute):
		flute.tick(dt)
		if flute.playing:
			moon.show_flute(actor.motion.elevation)
	_sync_observation_surfaces()
	if is_instance_valid(_underside_probe):
		_underside_probe.sync()
	if is_instance_valid(utility_artifacts):
		utility_artifacts.portals.tick(dt)
	_update_carry_attachments(_actor_delta(dt),world_dt)
	wand_custody.sync(self)
	var tool_player_step: Vector2 = actor.position - _tool_last_player_position
	_tool_last_player_position = actor.position
	if world_dt > 0.0:
		# High pace uses the same small integration interval as ordinary physics.
		var substeps := maxi(1, ceili(world_dt * 60.0)) if world_clock.scale()>2.0 else 1
		for i in substeps:
			loose_tools.step(self,world_dt/float(substeps))
			_step_ground_wand_drop(world_dt/float(substeps), tool_player_step if i==0 else Vector2.ZERO)
			duplication_lake.step_other_wand(world_dt/float(substeps))
			_step_showcase_tools(world_dt/float(substeps), tool_player_step if i==0 else Vector2.ZERO)
		_step_item_landings()
		_step_loose_item_poses(world_dt)
	_route_input = previous_drive
	_driven=previous_driven
	_route_run=previous_run
	world_clock.advance(dt)
	wand_projection.tick_illusion(world_dt)
	sync_ambient_carrier_motion()
	if is_instance_valid(diary) and not actor.stowed: diary.observe()
	if is_instance_valid(notebook):
		var waiting_recovery:=script_recovery.busy()
		notebook.tick(dt)
		if not waiting_recovery and script_recovery.busy():
			world_history.advance(world_dt,_history_checkpoint,_echo_witness)
			return
	if not actor.stowed and is_instance_valid(tree_visual) and actor.position.distance_to(TREE_FOOT)<245.0:
		_known_map_points["tree"]=TREE_FOOT
	if world_dt > 0.0:
		_tick_demo_fauna(world_dt)
		NamedHackReactions.tick(self,world_dt)
		delayed_echo.tick(self,world_dt)
		named_hero_pairs.tick(self,world_dt)
		preload("res://alpha2d/scripts/meadows/meadow_flow_transit.gd").tick(self,world_dt)
	rift.tick(dt)
	magic.tick(dt)
	var player_dt := _actor_delta(dt)
	moon.advance_elemental_leap(player_dt,actor)
	if not actor.stowed:
		mana=minf(RESOURCE_MAX,mana+4.0*player_dt)
		if not passenger_routes.active():stamina = clampf(stamina + (-SPRINT_STAMINA_PER_SECOND if actor.sprinting else REST_STAMINA_PER_SECOND) * player_dt, 0.0, RESOURCE_MAX)
	if _magic_shift and not _casting_allowed():_magic_shift=false
	_tick_magic_gesture(player_dt)
	mana -= fire.advance(player_dt, self, _casting_allowed(),world_dt)
	comic_nudge.tick(self,player_dt)
	NamedHackReactions.present_luna(self)
	BodyEffectClock.tick(self,dt)
	if world_dt>0.:fountain_supply.sync(self)
	if is_instance_valid(reflected_cast):reflected_cast.tick(dt)
	_body_contacts.begin_step()
	_step_window_balance(dt)
	if player_life.active():moon.show_knockdown(actor,actor.motion.elevation,2)
	if is_instance_valid(utility_artifacts):utility_artifacts.time_forward.finish_tick(dt,world_dt)
	sync_ambient_carrier_motion()
	world_history.advance(world_dt,_history_checkpoint,_echo_witness)


func _can_sprint_this_tick(requested: bool, dt: float) -> bool:
	if passenger_routes.active():return requested
	if not requested:
		_effort_exhausted = false
		return false
	if stamina < SPRINT_STAMINA_PER_SECOND * dt:
		_effort_exhausted = true
	return not _effort_exhausted


func _update_carry_attachments(dt:float,world_dt:float)->void:
	_attachment_progress=minf(1.,_attachment_progress+dt/.25)
	carry_interaction.step(self,dt,world_dt)


func _fox_paw_contact(foot: Vector2, body_scale: float) -> void:
	if not is_instance_valid(cam) or _fox_tremor_blocked():
		return
	var screen := get_viewport().get_canvas_transform() * foot
	if not get_viewport_rect().grow(16.0 + body_scale * 10.0 * cam.zoom.x).has_point(screen):
		return
	var amount := FOX_TREMOR_MAX_PX * smoothstep(2.0, MeadowParameters.GIANT_SIZE, body_scale)
	if amount > 0.0:
		_fox_tremor_age = 0.0
		_fox_tremor_peak = amount


func _fox_tremor_blocked() -> bool:
	return not pause_world.mode.is_empty() or (is_instance_valid(utility_artifacts) and utility_artifacts.camera_locked)


func request_stomp_tremor(point:Vector2,body_size:float,mass:float,impact_speed:float) -> void:
	if not is_instance_valid(cam) or _fox_tremor_blocked():return
	var screen:=get_viewport().get_canvas_transform()*point
	if not get_viewport_rect().grow(120.0).has_point(screen):return
	# Impact velocity, mass and body size all matter. The dedicated impulse
	# is much heavier than footsteps and cannot be overwritten by a paw.
	var velocity_factor:=clampf((impact_speed-92.0)/190.0,0.0,1.4)
	var weight:=sqrt(clampf(mass,.25,64.0))
	var amount:=clampf((18.0+12.0*velocity_factor)*pow(maxf(.2,body_size),.30)*pow(weight,.22),13.0,42.0)
	var distance_factor:=1.0-smoothstep(get_viewport_rect().size.length()*.38,get_viewport_rect().size.length()*.68,screen.distance_to(get_viewport_rect().size*.5))
	_stomp_tremor_age=0.0
	_stomp_tremor_peak=maxf(_stomp_tremor_peak*.65,amount*lerpf(.65,1.0,distance_factor))


func _clear_fox_tremor() -> void:
	_fox_tremor_age = FOX_TREMOR_DURATION
	_fox_tremor_peak = 0.0
	_stomp_tremor_age=STOMP_TREMOR_DURATION
	_stomp_tremor_peak=0.0
	cam.offset.y = 0.0


func _update_fox_tremor(dt: float) -> void:
	if not is_instance_valid(cam):
		return
	if _fox_tremor_blocked():
		_clear_fox_tremor()
		return
	_fox_tremor_age = minf(_fox_tremor_age + dt, FOX_TREMOR_DURATION)
	var t := _fox_tremor_age / FOX_TREMOR_DURATION
	_stomp_tremor_age=minf(_stomp_tremor_age+dt,STOMP_TREMOR_DURATION)
	var st:=_stomp_tremor_age/STOMP_TREMOR_DURATION
	var paw:=sin(t*TAU*1.15)*pow(1.0-t,1.65)*_fox_tremor_peak if t<1.0 else 0.0
	# Heavy thump: fast initial displacement and two progressively smaller
	# rebounds. Measured in screen pixels so camera zoom cannot weaken it.
	var stomp:=sin(st*TAU*1.65)*pow(1.0-st,1.55)*_stomp_tremor_peak if st<1.0 else 0.0
	if st>=1.0:_stomp_tremor_peak=0.0
	if t>=1.0 and st>=1.0:
		cam.offset.y=0.0
		return
	var kick:=clampf(paw+stomp,-44.0,44.0)/cam.zoom.y
	var center := cam.get_screen_center_position().y - cam.offset.y
	var half := get_viewport_rect().size.y / (2.0 * cam.zoom.y)
	# Current room bounds, including the lake rather than the Meadows plate.
	cam.offset.y = _camera_axis(center + kick, half,cam.limit_top,cam.limit_bottom) \
		- _camera_axis(center,half,cam.limit_top,cam.limit_bottom)


func location_title_for(address:String)->Dictionary:
	if is_instance_valid(black_void) and black_void.active and address==BlackVoid.ID:return black_void.title()
	return route.title_for(address)


func _entity_location(point: Vector2) -> String:
	if is_instance_valid(black_void) and black_void.owns(point):return BlackVoid.ID
	if is_instance_valid(white_void) and white_void.owns(point):return WhiteVoid.ID
	if is_instance_valid(luna_door) and luna_door.owns_point(point):
		return LunaDoor.ROOM_ID
	return super._entity_location(point)


# Use the actual camera canvas, not the actor position, the HUD's logical
# design size, the desktop frame or the player's eye state. The rectangle
# includes the projected elevation of an observed world object.
func external_camera_observes(bounds:Rect2,height:=0.0)->bool:
	if not is_instance_valid(cam) or not cam.is_inside_tree() or not bounds.has_area():return false
	if is_instance_valid(meta_host) and (meta_host.minimized or meta_host.closed):return false
	var projected:=Rect2(bounds.position-Vector2(0,height),bounds.size)
	var viewport_rect:=get_viewport().get_visible_rect()
	var transform:=get_viewport().get_canvas_transform()
	var inverse:=transform.affine_inverse()
	var visible_world:=Rect2(inverse*viewport_rect.position,Vector2.ZERO).expand(inverse*viewport_rect.end)
	return visible_world.intersects(projected)


func reset_camera_for_location() -> void:
	if not is_instance_valid(utility_artifacts) or not is_instance_valid(actor):return
	# Establish the location's limits and zoom before locking any shot.
	utility_artifacts.clear_camera_target()
	utility_artifacts.camera_locked=false
	_update_camera()
	var location:String=actor.get_world_location_id()
	var anchor:Vector2=authored_static_camera_anchors.get(location,spatial.regions.get(location,{}).get("camera_anchor",Vector2.INF))
	if anchor.is_finite():
		var half:=get_viewport_rect().size/cam.zoom*.5
		cam.position=Vector2(_camera_axis(anchor.x,half.x,cam.limit_left,cam.limit_right),
			_camera_axis(anchor.y,half.y,cam.limit_top,cam.limit_bottom))
		utility_artifacts.camera_locked=true
	cam.reset_smoothing()
	cam.force_update_scroll()


func camera_subject()->EntityBody:
	return utility_artifacts.camera_subject() if is_instance_valid(utility_artifacts) else actor


func _custom_player_pose(_dt:float)->bool:
	if is_instance_valid(luna_door) and luna_door.addresses.busy():
		luna_door.addresses.present_walk()
		return true
	if actor.is_riding() and not player_life.active():
		_layout_mount_rider(actor._carrier)
		return true
	return false

# Frame large nearby animals using their resting height. Breathing, gait and
# the squash spring must not pump the camera on each animation frame.
func _frame_nearby_fauna() -> float:
	var top := INF
	var viewport := get_viewport_rect().size
	var focus := camera_subject()
	var desired := MEADOW_ZOOM
	for id in _ambient_patrols:
		var body := _ambient_patrols[id].body as EntityBody
		if not is_instance_valid(body) or body.body_size < 5.0 or body.location_id != focus.location_id:
			continue
		if not _hack_body_visible(body) or body.is_squeezed():
			continue
		var art := _visual_for_target(id,body) as FaunaSprite
		if not is_instance_valid(art) or not art.is_visible_in_tree():
			continue
		var height: float = art.visual_height * body.body_size
		var fit := viewport.y * 0.87 / height
		var distance := (body.position-focus.position).length() * MEADOW_ZOOM / viewport.y
		var weight := (1.0 - smoothstep(0.55,1.05,distance)) * smoothstep(5.0,6.0,body.body_size)
		desired = minf(desired,lerpf(MEADOW_ZOOM,fit,weight))
		# Fade toward the lowest possible top edge as the animal recedes.
		var low := CAMERA_ART.end.y - viewport.y / MEADOW_ZOOM
		top = minf(top,lerpf(low,body.position.y - height - 24.0,weight))
	var minimum := viewport / Vector2(CAMERA_ART.size)
	desired = minf(MEADOW_ZOOM,maxf(desired,maxf(minimum.x,minimum.y)))
	if not is_equal_approx(cam.zoom.x,desired):
		cam.zoom = Vector2.ONE * move_toward(cam.zoom.x,desired,get_physics_process_delta_time()*0.72)
	return top


func _update_camera() -> void:
	if wand_projection.camera_override():return
	if is_instance_valid(black_void) and black_void.active:
		black_void.update_camera()
		return
	if bag_traveler.active():return
	# Even a fixed frame must release an unavailable observation target.
	if is_instance_valid(utility_artifacts):utility_artifacts.camera_subject()
	if is_instance_valid(white_void) and white_void.active:
		white_void.update_camera()
		return
	if _generic_camera(is_instance_valid(utility_artifacts) and utility_artifacts.camera_locked):return
	if is_instance_valid(duplication_lake) and duplication_lake.inside():
		duplication_lake.update_camera()
		return
	if is_instance_valid(luna_door) and luna_door.in_room:
		luna_door.update_camera()
		return
	if not is_instance_valid(utility_artifacts) or not utility_artifacts.camera_locked:
		var top := _frame_nearby_fauna()
		super._update_camera()
		if is_finite(top):
			# Raise the frame only as far as the painted sky and the subject's
			# feet allow. Keep Camera2D smoothing and the ordinary horizontal aim.
			var half := get_viewport_rect().size.y / (2.0 * cam.zoom.y)
			var floor_y: float = camera_subject().position.y + CAMERA_FOOT_MARGIN - half
			var target_y := minf(cam.position.y,maxf(floor_y,top + half))
			cam.position.y = _camera_axis(target_y,half,CAMERA_ART.position.y,CAMERA_ART.end.y)
		_frame_nearby_wall_aperture()

# Frame a real nearby opening if its actual height would put it behind
# the resource HUD. No mountain-specific anchor or fabricated surface.
func _frame_nearby_wall_aperture()->void:
	if not is_instance_valid(utility_artifacts) or not is_instance_valid(actor):return
	var p:=utility_artifacts.portals
	if not is_instance_valid(p):return
	var focus:=camera_subject()
	if not is_instance_valid(focus):return
	var chosen:=-1
	var d:=370.
	for i in 2:
		if not p._wall_ends[i] or p.endpoint_location(i)!=focus.location_id:continue
		var candidate:float=focus.position.distance_to(Vector2(p._points[i].x,p._points[i].y))
		if candidate<d:d=candidate;chosen=i
	if chosen<0:return
	var weight:=1.-smoothstep(165.,370.,d)
	if weight<=0.:return
	var at:Vector3=p._art_points[chosen]
	var half:=get_viewport_rect().size/(2.*cam.zoom)
	var target_x:=clampf(at.x,focus.position.x+CAMERA_SIDE_MARGIN-half.x,focus.position.x-CAMERA_SIDE_MARGIN+half.x)
	var top:float=at.y-at.z-p.PortalOptics.WALL_HEIGHT*p._sizes[chosen]-14.
	var target_y:=maxf(top+half.y,focus.position.y+CAMERA_FOOT_MARGIN-half.y)
	cam.position.x=_camera_axis(lerpf(cam.position.x,target_x,weight),half.x,CAMERA_ART.position.x,CAMERA_ART.end.x)
	cam.position.y=_camera_axis(lerpf(cam.position.y,minf(cam.position.y,target_y),weight),half.y,CAMERA_ART.position.y,CAMERA_ART.end.y)


func return_to_luna() -> bool:
	if player_life.active() or (is_instance_valid(black_void) and black_void.active):return false
	if is_instance_valid(white_void) and white_void.active:return white_void.leave()
	if is_instance_valid(utility_artifacts):utility_artifacts.clear_camera_target()
	if is_instance_valid(duplication_lake): duplication_lake.recover_original()
	var returned := super.return_to_luna()
	if returned and is_instance_valid(utility_artifacts):
		utility_artifacts.return_camera()
	return returned


func _actor_delta(dt: float) -> float:
	return world_clock.luna_delta(dt)


func _idle_visual_delta(real_dt:float,player_dt:float) -> float:
	return real_dt*world_clock.SUPERPOSITION_IDLE_RATE if world_clock.superposition_active() else player_dt

func _idle_blink_window() -> float:
	return world_clock.SUPERPOSITION_IDLE_RATE if world_clock.superposition_active() else 1.0

func _ambient_delta(dt: float) -> float:
	return world_clock.sim_delta(dt)


func _keyboard_movement() -> Vector2:
	if is_instance_valid(ancient_console) and ancient_console.visible:return Vector2.ZERO
	if is_instance_valid(flute) and flute.playing:
		return Vector2.ZERO
	if hud.map_large or map_drag.busy():
		return Vector2.ZERO
	if (is_instance_valid(utility_artifacts) and utility_artifacts.has_window()) or tool_window.visible or hud.catalog_open or (is_instance_valid(notebook) and notebook.has_focus_mode()) or (is_instance_valid(remote) and remote.has_focus_mode()):return Vector2.ZERO
	return Vector2(
		float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT))-float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)),
		float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN))-float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP))
	).limit_length()


func _layout_mount_rider(mount:EntityBody)->void:
	# The original fox saddle is frame-specific. Other forms reuse the
	# already painted rider pose with a named visual socket or physical
	# saddle fallback. No new scaled-down Luna or fake linked body.
	if not is_instance_valid(actor) or not is_instance_valid(mount) or not actor.is_riding() or actor._carrier!=mount or not pause_world.mode.is_empty() or player_life.active():return
	var art:=_visual_for_target(mount.entity_id)
	if art is FaunaSprite and art.fox_motion and art.texture!=null:
		moon.show_fox_ride(art.saddle_contact(),art.flip_h,actor.body_size,_attachment_start,_attachment_progress)
		return
	var saddle:=Vector2(0.,-actor.motion.elevation)
	var west:=mount.direction.x<-.01
	if is_instance_valid(art) and art.texture!=null:
		west=art.flip_h
		saddle=actor.to_local(preload("res://alpha2d/scripts/meadows/meadow_ability_sockets.gd").art_pin(art,"seat",Vector2(.44,.30)))
	moon.show_fox_ride(saddle,west,actor.body_size,_attachment_start,_attachment_progress)
	moon.visual_state="ride"


func prism_held() -> bool:
	return is_instance_valid(actor) and not actor.stowed and hud.active_tool() == "prism" and tool_is_carried("prism") and not _selected_pocket()


func _begin_prism_drag(at: Vector2) -> bool:
	if not prism_held() or not _prism_glass.visible or not _can_use_scene_controls() \
			or hud.wheel_open or not hud.hit(at).is_empty():
		return false
	var size := get_viewport_rect().size
	if size.x <= 0.0 or size.y <= 0.0:
		return false
	if _pane_hit_image == null:
		_pane_hit_image = PrismGlassArt.get_image()
		if _pane_hit_image.is_compressed():
			_pane_hit_image.decompress()
	var art_size := Vector2(_pane_hit_image.get_size())
	var uv := _pane_motion.pane_uv(at, size, art_size.aspect(), _prism_zoom)
	if not Rect2(Vector2.ZERO, Vector2.ONE).has_point(uv):
		return false
	var pixel := Vector2i(uv * art_size)
	if _pane_hit_image.get_pixelv(pixel).a < 0.45:
		return false
	_pane_motion.grab(at / size)
	return true


func _zoom_prism(steps: float) -> bool:
	if not prism_held() or not is_finite(steps) or not _drag_id.is_empty() or not _can_use_scene_controls():
		return false
	var before:=_prism_zoom_target
	_prism_zoom_target = clampf(_prism_zoom_target * pow(1.22,clampf(steps,-12.,12.)),PRISM_ZOOM_MIN,PRISM_ZOOM_MAX)
	if not is_equal_approx(before,_prism_zoom_target):show_tool_use_pose("prism")
	return true


func _prism_drag_input(event: InputEvent) -> bool:
	if not _pane_motion.dragging:
		return false
	if not prism_held() or not _can_use_scene_controls():
		_pane_motion.release()
		return false
	if event is InputEventMouseMotion:
		if not (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
			_pane_motion.release()
			return false
		var size := get_viewport_rect().size
		if size.x > 0.0 and size.y > 0.0:
			_pane_motion.track(event.position / size)
		return true
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if not event.pressed:
			_pane_motion.release()
		return true
	return false


func _sync_prism_inscriptions(dt: float) -> void:
	if not is_instance_valid(actor) or not is_instance_valid(_prism_inscriptions):
		return
	var held := prism_held()
	var echo:Dictionary=rift.prism_ground_pulse() if is_instance_valid(rift) and not held else {}
	var reading := held and observer.luna_eyes_open
	_glass_strength = move_toward(_glass_strength, 1.0, dt / PrismInscription.LENS_OPEN_SECONDS) if held else 0.0
	_prism_glass.visible = held
	if held:
		if not _can_use_scene_controls() or hud.catalog_open:
			_pane_motion.release()
		_pane_motion.advance(dt)
		_prism_zoom = move_toward(_prism_zoom, _prism_zoom_target, dt * 7.0)
	else:
		_pane_motion.reset()
	var lens_center:=_pane_motion.center
	var lens_tilt:=_pane_motion.tilt
	var lens_zoom:=_prism_zoom
	var scene_center:Vector2=rift.prism_scene_center() if held and is_instance_valid(rift) else Vector2.INF
	if scene_center.is_finite() and not _pane_motion.dragging:lens_center+=scene_center-PrismPaneMotion.REST
	if held:
		_prism_glass.material.set_shader_parameter(&"lens_strength", smoothstep(0.0,1.0,_glass_strength))
		_prism_glass.material.set_shader_parameter(&"lens_zoom",lens_zoom)
		_prism_glass.material.set_shader_parameter(&"lens_center",lens_center)
		_prism_glass.material.set_shader_parameter(&"lens_tilt",lens_tilt)
	var from := Vector3(actor.global_position.x, actor.global_position.y, actor.motion.elevation + 16.0)
	# Only authored Prism inscriptions, not monoliths, hidden ecology, dark
	# music or Underlayer. The whole visible room blinks without optical UI.
	for child in _prism_inscriptions.get_children():
		var sign := child as PrismInscription
		if sign == null:continue
		if not echo.is_empty() and observer.luna_eyes_open and _entity_location(Vector2(sign.sight_point().x,sign.sight_point().y))==echo.location and get_viewport_rect().grow(10.).has_point(get_viewport().get_canvas_transform()*sign.global_position):
			var origin:=Vector3(echo.point.x,echo.point.y,echo.height+16.)
			if ElevationBody.segment_clears_walls(origin,sign.sight_point(),_walls):
				sign.present_rift(float(echo.progress))
				continue
		sign.present(reading, reading and ElevationBody.segment_clears_walls(from, sign.sight_point(), _walls),lens_zoom,lens_center,lens_tilt)


func _sync_dark_music_inscriptions(dt: float, available := true) -> void:
	if not is_instance_valid(_dark_music_inscriptions): return
	var reading: bool = available and is_instance_valid(actor) and not actor.stowed \
		and observer.luna_eyes_open and not _underside_figure_active
	var ambient := SurfaceIllumination.outdoor_ambient(daylight.night_mix)
	var lights: Array[Node] = []
	for source: Node in get_tree().get_nodes_in_group(SurfaceIllumination.GROUP):
		if is_ancestor_of(source): lights.append(source)
	var from := Vector3(actor.global_position.x, actor.global_position.y, actor.motion.elevation + 16.0)
	for child: Node in _dark_music_inscriptions.get_children():
		var sign := child as DarkMusic
		if sign != null:
			sign.present(reading and ElevationBody.segment_clears_walls(from, sign.sight_point(), _walls),ambient,lights,dt)


func _can_use_turtle_palette_panel() -> bool:
	return (is_instance_valid(_turtle_palette_panel) and _target.is_empty() and not hud.surveying
		and not (is_instance_valid(notebook) and notebook.has_focus_mode())
		and not hud.catalog_open and not hud.map_large and not tool_window.visible and not hud.wheel_open)


func _remember_creature_health(body: EntityBody) -> void:
	if is_instance_valid(body) and body != actor and body.record.has_role("CREATURE"):
		_health_known[body.get_instance_id()] = true


func shows_creature_health(body: EntityBody) -> bool:
	return is_instance_valid(body) and body != actor and body.visible and not body.stowed \
		and body.get_parameter("alive") and body.get_world_location_id() == actor.get_world_location_id() \
		and (_health_known.has(body.get_instance_id()) or body.companion_owner == actor.entity_id \
			or (body.uses_relation_cards and body.relation_to(actor) == "LOYAL"))


func creature_health_marks() -> Array[Dictionary]:
	var marks: Array[Dictionary] = []
	if editor.visible or hud.map_large or hud.catalog_open \
			or (is_instance_valid(remote) and remote.has_focus_mode()) \
			or (is_instance_valid(notebook) and notebook.has_focus_mode()):
		return marks
	for id: String in entities.list_ids():
		var body := entities.get_entity(id) as EntityBody
		if not shows_creature_health(body):
			continue
		var art := _visual_for_target(id)
		var pin := body.get_global_transform_with_canvas() * Vector2(0,-body.motion.elevation-body.body_height())
		if is_instance_valid(art) and art.texture != null:
			var tex := art.texture
			if not _health_sprite_bounds.has(tex):
				_health_sprite_bounds[tex] = Rect2(tex.get_image().get_used_rect())
			var used: Rect2 = _health_sprite_bounds[tex]
			var frame := art.get_rect()
			if art.flip_h:
				used.position.x = frame.size.x - used.end.x
			if art.flip_v:
				used.position.y = frame.size.y - used.end.y
			pin = art.get_global_transform_with_canvas() * (frame.position + used.position + Vector2(used.size.x*.5,0))
		if get_viewport_rect().grow(-10.0).has_point(pin):
			marks.append({"pin":pin,"hp":int(body.get_parameter("health")),"max":int(body.get_parameter("max_health"))})
	return marks


func natural_event_active(id:String)->bool:
	return spatial.phenomenon_active(id,world_clock.precise_minute_of_day())


func _calendar_minute_changed(_minute:int)->void:
	# A clock edit and the regular clock tick publish the same actual top
	# surfaces immediately, before the next checkpoint. Barrier animation
	# still advances via the shared physical world delta.
	observation_surfaces.sync(true,true)


func _sync_observation_surfaces()->void:
	if observation_surfaces.definitions.is_empty():return
	var facing:=Visual.DIRECTIONS.find(moon.direction)
	if facing>=0:observer.facing=Vector2.from_angle(facing*PI/4.0)
	observation_surfaces.sync()


func set_luna_eyes(open: bool,notify_trial:=true) -> void:
	var was_open:=observer.luna_eyes_open
	observer.luna_eyes_open = open
	moon.eyes_closed = not open
	moon.sync_profile_eyes()
	if notify_trial and open and not was_open:blind_passages.eyes_opened()


func _begin_eye_hold() -> void:
	_eyes_held = true
	set_luna_eyes(false)
	if pause_world.mode.is_empty():_sync_observation_surfaces()


func _release_eye_hold(force: bool = false) -> void:
	if not _eyes_held and not force:return
	_eyes_held = false
	set_luna_eyes(true)
	if pause_world.mode.is_empty():_sync_observation_surfaces()


func _update_eye_focus(dt: float) -> void:
	var facing := Visual.DIRECTIONS.find(moon.direction)
	if facing >= 0:
		observer.facing = Vector2.from_angle(facing * PI / 4.0)
	var goal := 0.0 if observer.luna_eyes_open else 1.0
	_eye_clock = move_toward(_eye_clock, goal, dt / EYE_TRANSITION_SECONDS)
	_eye_filter.visible = _eye_clock > 0.0
	_eye_ui_filter.visible = _eye_filter.visible or _blindout.visible
	_eye_ui_buffer.visible = _eye_ui_filter.visible
	_eye_ui_filter.material.set_shader_parameter(&"amount", 1.0 if _blindout.visible else smoothstep(0.0, .62, _eye_clock))
	_world_to_eye_buffer.visible = _underside_figure_active and _eye_filter.visible
	_eye_to_hack_buffer.visible = (_eye_filter.visible or _underside_figure_active) and _fx.visible
	if _eye_filter.visible:
		var view_size := get_viewport_rect().size
		var art: Sprite2D = moon._sprite
		# Use the actual drawn body, including elevation and current camera,
		# not viewport center. A locked camera may leave Luna off-screen.
		var projected := art.get_global_transform_with_canvas() * art.get_rect()
		if view_size.x > 0.0 and view_size.y > 0.0:
			_eye_filter.material.set_shader_parameter(&"focus_uv", projected.get_center() / view_size)
			_eye_filter.material.set_shader_parameter(&"focus_radius", clampf(projected.size.y * .60 / view_size.y,EYE_MIN_RADIUS,EYE_MAX_RADIUS))
		_eye_filter.material.set_shader_parameter(&"amount", smoothstep(0.0, 1.0, _eye_clock))


func _process(dt: float) -> void:
	if is_instance_valid(luna_door) and not luna_door.placement_available():luna_door.clear_placement_preview()
	_sync_consume_offer()
	if history_jump_pending or not is_instance_valid(actor):return
	wand_custody.sync(self)
	var tint:Color=magic.catalogue()[magic.selected].get("color",Color("#dec2fa")) if magic.selected>=0 else Color("#dec2fa")
	moon.present_magic_stance(_magic_mode() or (bag_traveler.active() and bag_traveler.magic_held and bag_traveler._can_cast()),tint,dt,magic.selected==Magic.LOVE)
	blind_passages.observe()
	_blindout.visible=blind_passages.dark()
	hud.set_blind_map_hidden(_blindout.visible)
	passenger_routes.present()
	if _blindout.visible and is_instance_valid(hud.location_banner):hud.location_banner.hide()
	rift.present(dt)
	if is_instance_valid(black_void) and black_void.active:return
	if script_recovery.active:
		script_recovery.present()
		return
	if is_instance_valid(ancient_console):ancient_console.tick()
	bag_traveler.present(dt)
	if bag_traveler.active():return
	# The editor runs on wall time; ambient world presentation must not.
	var ambient_dt := dt if pause_world.mode.is_empty() else 0.0
	if not _blindout.visible and not passenger_routes.active() and is_instance_valid(hud.location_banner) and is_instance_valid(actor):hud.location_banner.tick(self,ambient_dt)
	if is_instance_valid(superposition):
		if superposition.escaping():return
		if pause_world.mode.is_empty():superposition.present(dt)
	if is_instance_valid(white_void) and white_void.active:return
	if is_instance_valid(remote):remote.tick(dt)
	if is_instance_valid(daylight): daylight.present()
	if is_instance_valid(duplication_lake): duplication_lake.present_wading(dt)
	if is_instance_valid(luna_door):
		luna_door.present(ambient_dt)
		if luna_door.running() and not luna_door.addresses.busy():
			if is_instance_valid(utility_artifacts): utility_artifacts.antimemetic.present(0.0,false)
			_sync_dark_music_inscriptions(ambient_dt,false)
			if is_instance_valid(_underside_view) and _underside_figure_active:
				_underside_view.suspend()
				_underside_figure_active=false
				_underside_view.apply_hud(_underside_hud.material)
			if luna_door.in_room: _update_eye_focus(dt)
			return
	if actor.stowed:
		clear_tool_use_pose()
		# The real meadow continues to render, but no perception-dependent
		# overlay or world pointer may use Luna's external visual.
		if is_instance_valid(_underside_view):
			_underside_view.suspend()
			_underside_figure_active=false
			_underside_view.apply_hud(_underside_hud.material)
		_eye_filter.hide()
		_eye_ui_filter.hide()
		_eye_ui_buffer.hide()
		_world_to_eye_buffer.hide()
		_eye_to_hack_buffer.hide()
		_step_wand_sizes(dt)
		_sync_prism_inscriptions(dt)
		_sync_loose_item_art(dt)
		_sync_dormant_creatures(ambient_dt)
		if is_instance_valid(utility_artifacts): utility_artifacts.step(ambient_dt)
		carry_interaction.present()
		_sync_dark_music_inscriptions(ambient_dt,false)
		_portal_hint.hide()
		_clear_target_preview()
		return
	if is_instance_valid(_underside_view):
		_underside_view.present(self,get_viewport(),dt)
		_underside_figure_active = _underside_view.phase > 0.0
		_underside_view.apply_hud(_underside_hud.material)
	_update_eye_focus(dt)
	if is_instance_valid(flute): flute.present(dt)
	_step_wand_sizes(dt)
	if is_instance_valid(_turtle_palette_panel):
		_turtle_palette_panel.visible = _can_use_turtle_palette_panel()
	_sync_prism_inscriptions(dt)
	_sync_loose_item_art(dt)
	_step_tool_press(dt)
	_update_drag_presentation(dt)
	_sync_dormant_creatures(ambient_dt)
	if is_instance_valid(utility_artifacts):
		utility_artifacts.step(ambient_dt)
		utility_artifacts.portals.update_aim(_aim_pointer if _aim_pointer.is_finite() else get_viewport().get_mouse_position())
		var luna_grip: Vector2 = _present_equipped_art()
		var holding_portal := hud.active_tool() == "portal-gun" and tool_is_carried("portal-gun")
		_portal_hint.present(holding_portal and not _blindout.visible,utility_artifacts.portals._aim_active() and not _blindout.visible,luna_grip,get_viewport_rect().size,dt)
	carry_interaction.present()
	_sync_dark_music_inscriptions(ambient_dt)
	if _tab_clock>=0.0:
		hold_step(dt)
	_step_self_hack(dt)
	if _fx.visible:
		_fx_time+=dt
		_fx.material.set_shader_parameter("elapsed",_fx_time)
		_fx.material.set_shader_parameter("strength", HACK_TV_STRENGTH if _hack_tv else (.14 if is_instance_valid(_edit_size_outline) and _edit_size_outline.visible else .58))
	if editor.visible and not _target.is_empty():
		_editor_age += dt
		editor.modulate.a = smoothstep(.08,.38,_editor_age)
	if get_window().has_focus():
		_step_target_preview(_pointer_for_action(), dt)
	else:
		_clear_target_preview()
	hud.update_pointer_feedback(get_viewport().get_mouse_position(),
		get_window().has_focus() and _can_use_scene_controls() and not (is_instance_valid(remote) and remote.has_focus_mode()) and _drag_id.is_empty() and not _pane_motion.dragging, dt)
	map_drag.tick(self)
	_refresh_hud_contacts(dt)
	hud.refresh_map_player()
	hud.queue_redraw()

func _preview_body(pointer: Vector2) -> EntityBody:
	if get_tree().paused or not get_viewport_rect().has_point(pointer) or not _can_use_scene_controls() or hud.catalog_open \
			or not _drag_id.is_empty() or _pane_motion.dragging or _underside_figure_active or not observer.luna_eyes_open \
			or (is_instance_valid(notebook) and notebook.has_focus_mode()) \
			or (is_instance_valid(remote) and remote.has_focus_mode()):
		return null
	# Match pointer dispatch: consumables and open-bag pickups keep their click.
	if _selected_pocket():
		return null
	if hud.bag_open and _body_reachable_for_drag(pointer):
		return null
	if hud.active_tool() == "tamagotchi" and is_instance_valid(utility_artifacts):
		return utility_artifacts.capsule.aim(pointer)
	if hud.active_tool() in ["scanner","stamp"] and is_instance_valid(utility_artifacts):
		return utility_artifacts.reality_stamp.target_at(pointer,hud.active_tool() == "scanner")
	if hud.active_tool() == "tamagotchi-care":
		return null
	if hud.active_tool() == "remote" and is_instance_valid(remote):
		return remote.preview_target(pointer)
	if hud.active_tool() == "laptop" and is_instance_valid(notebook):
		return notebook.preview_host(pointer)
	return _pick_ordinary_item(pointer)


func _body_reachable_for_drag(pointer: Vector2) -> bool:
	var body := _body_at_screen(pointer)
	return is_instance_valid(body) and _bag_body_reachable(body)


func _click_edit(point: Vector2) -> bool:
	if is_instance_valid(luna_door):
		var endpoint:=luna_door.addresses.target_at(point,false)
		if not endpoint.is_empty():
			if _open_address_target(endpoint,point):return true
			if hud.active_tool() not in ["scanner","stamp","remote","laptop","tamagotchi","tamagotchi-care","portal-gun"]:
				luna_door.addresses.use(endpoint)
				return true
	if is_instance_valid(duplication_lake) and duplication_lake.open_other(point): return true
	if _open_meta_target(point):
		return true
	if hud.active_tool() in ["tamagotchi","tamagotchi-care"]: return false
	var body := _preview_body(point)
	if not is_instance_valid(body):
		return false
	if hud.active_tool() == "scanner":
		return utility_artifacts.open_scanner(body)
	if hud.active_tool() == "stamp":
		return utility_artifacts.reality_stamp.apply(body)
	if hud.active_tool() == "remote":
		return remote.open_target(point)
	if hud.active_tool() == "laptop":
		var opened := notebook.open_host(point)
		if opened:
			_clear_target_preview()
		return opened
	return _open_ordinary_body(body)


# The cursor is a real reachable system target, not a global menu option.
func _meta_target_at(point: Vector2) -> String:
	if not is_instance_valid(meta_host) or not can_pick_advanced() or get_tree().paused \
			or not _can_use_scene_controls() or not observer.luna_eyes_open or _underside_figure_active \
			or not _drag_id.is_empty() or hud.catalog_open or _selected_pocket() or not hud.hit(point).is_empty() \
			or (is_instance_valid(luna_door) and luna_door.running()):
		return ""
	var screen := get_viewport_rect()
	if not screen.has_point(point): return ""
	var foot := luna_screen()
	# When the cursor is itself near the boundary, the actual frame takes
	# priority; otherwise approaching Luna would always select her cursor.
	var edge := minf(minf(point.x,screen.size.x-point.x),minf(point.y,screen.size.y-point.y))
	if meta_host.display_mode=="WINDOWED" and screen.has_point(foot) \
			and edge<=18.0 and foot.distance_to(point)<=120.0:
		return "GAME_FRAME"
	if foot.distance_to(point)<=32.0 and not is_instance_valid(_pick_ordinary_item(point)):
		return "PLAYER_CURSOR"
	return ""

func _time_target_allowed() -> bool:
	return can_pick_advanced() and _can_use_scene_controls() and not get_tree().paused \
		and observer.luna_eyes_open and not _underside_figure_active and not hud.catalog_open \
		and not _selected_pocket() and not _pane_motion.dragging \
		and (not is_instance_valid(notebook) or not notebook.has_focus_mode()) \
		and (not is_instance_valid(remote) or not remote.has_focus_mode())


func _time_artifact_reachable(tool:String) -> bool:
	if not _showcase_ground.has(tool):return false
	var item:Dictionary=_showcase_ground[tool]
	return item["drop"].grounded and _ground_tool_reachable(item["point"],item["drop"].elevation)

func _hourglass_reachable()->bool:return _time_artifact_reachable("hourglass")


func _open_time_target(id: String, point: Vector2) -> bool:
	if not _time_target_allowed() or not point.is_finite(): return false
	if id=="CAMERA" and (white_void.active or luna_door.in_room):return false
	if id == "CLOCK":
		if not _drag_id.is_empty() or hud.hit(point) != id: return false
	elif id in ["HOURGLASS","TIME_BUTTON","GRAVITY_GUN","GRAVITY_COMPASS","CAMERA"]:
		var tool:String={"HOURGLASS":"hourglass","TIME_BUTTON":"time-button","GRAVITY_GUN":"gravity-gun","GRAVITY_COMPASS":"compass","CAMERA":"camera"}[id]
		if not _time_artifact_reachable(tool) or _showcase_tool_at(point)!=tool:return false
		# A deliberate tap or keyboard alternative aims at the grounded artifact; a drag never opens it.
		if not _drag_id.is_empty():return false
	else: return false
	var spec := target_schema(id)
	if spec.is_empty() or not pause_world.begin(Pause.EDITOR,layer,actor): return false
	fire.cancel_windup()
	_ordinary_target=false
	_target=id
	set_hack_backdrop(true)
	_open_window(id,spec,point)
	return true


func _open_address_target(id:String,point:Vector2)->bool:
	if not _time_target_allowed() or not _target.is_empty() or not is_instance_valid(luna_door):return false
	if luna_door.addresses.target_at(point)!=id:return false
	var spec:=target_schema(id)
	if spec.is_empty() or not pause_world.begin(Pause.EDITOR,layer,actor):return false
	fire.cancel_windup()
	_ordinary_target=false
	_target=id
	set_hack_backdrop(true)
	_open_window(id,spec,point)
	return true

# Explicit advanced hack input addresses the actual projected HUD control.
# Ordinary UI taps and drags keep their existing meaning. The portrait is a
# protected closerange target; the other abstract fields require the cursor
# law already used by the backpack. The clock retains its existing access.
func _hud_portrait_reachable()->bool:
	if actor.entity_id!=ENTITY_ID or not is_instance_valid(moon) or not moon._sprite.is_visible_in_tree() or actor.stowed:return false
	var center:=Hud.PORTRAIT_CENTER*hud.vital_block_scale()
	var reach:float=(Hud.PORTRAIT_RADIUS+3.0)*hud.vital_block_scale()+24.0
	# The illustrated traveler can reach the portrait with its body, not
	# just the ground anchor. Transparent atlas padding is not a handhold.
	var visible:=moon._sprite.get_global_transform_with_canvas()*preload("res://alpha2d/scripts/meadows/meadow_ability_sockets.gd").visible_bounds(moon._sprite)
	if not visible.intersects(get_viewport_rect()):return false
	var contact:=Vector2(clampf(center.x,visible.position.x,visible.end.x),clampf(center.y,visible.position.y,visible.end.y))
	return contact.distance_to(center)<=reach

# Physical contact with the actual HUD. The advanced cursor's old H
# shortcut remains independent, but a close click no longer needs it.
const HUD_ARTIFACT_TARGETS:={"hourglass":"HOURGLASS","time-button":"TIME_BUTTON","gravity-gun":"GRAVITY_GUN","compass":"GRAVITY_COMPASS","camera":"CAMERA"}
var _hud_contact_previews:Array[String]=[]
var _hud_contact_phase:=0.
var _hud_contact_press:=""
var _hud_contact_start:=Vector2.INF
var _hud_contact_tool:=""
var _hud_tool_lease:=""

func _hud_tool_rights(tool:String)->bool:
	return vortex==null and not tool.is_empty() and HUD_ARTIFACT_TARGETS.has(tool) and developer_demo and access.wand_mode==AccessState.DEVELOPER and projection.carried and hud.active_tool()==tool and tool_is_carried(tool) and is_instance_valid(actor) and actor.entity_id==ENTITY_ID and actor.accepts_player_input() and not actor.stowed and not _selected_pocket()

func _hud_tool_editor_allowed(id:String)->bool:
	return _hud_tool_rights(_hud_tool_lease) and HUD_ARTIFACT_TARGETS.get(_hud_tool_lease,"")==id

func _artifact_edit_available(tool:String)->bool:
	return _time_artifact_reachable(tool) or (_hud_tool_lease==tool and _hud_tool_editor_allowed(HUD_ARTIFACT_TARGETS.get(tool,"")))

func _hud_contact_base()->bool:
	return hud.visible and (not is_instance_valid(diary) or not diary.opened) and not player_life.active() and _can_use_scene_controls() and not get_tree().paused and observer.luna_eyes_open and not _underside_figure_active and not hud.catalog_open and not _selected_pocket() and not _pane_motion.dragging and _drag_id.is_empty() and not map_drag.busy() and not _magic_shift and not fire.channel_active() and not comic_nudge.busy() and is_instance_valid(actor) and actor.entity_id==ENTITY_ID and not actor.is_attached() and (not is_instance_valid(notebook) or not notebook.has_focus_mode()) and (not is_instance_valid(remote) or not remote.has_focus_mode())

func _hud_contact_rect_reachable(id:String)->bool:
	var rect:Rect2=hud.hack_contact_rect(id)
	if not rect.has_area() or not is_instance_valid(moon) or not is_instance_valid(moon._sprite) or not moon._sprite.is_visible_in_tree() or moon._sprite.texture==null:return false
	var art:Sprite2D=moon._sprite
	var transform:=art.get_global_transform_with_canvas()
	var visible:=transform*preload("res://alpha2d/scripts/meadows/meadow_ability_sockets.gd").visible_bounds(art)
	var margin:=maxf(4.,8.*hud.vitals_scale(get_viewport_rect().size))
	var overlap:=visible.intersection(rect.grow(margin)).intersection(get_viewport_rect())
	if not overlap.has_area():return false
	# Sample the actual painted alpha only inside the small contact patch.
	# Transparent atlas corners and merely pointing at the HUD are not access.
	var inv:=transform.affine_inverse()
	var stride:=maxf(2.,5.*hud.vitals_scale(get_viewport_rect().size))
	var nx:=maxi(1,ceili(overlap.size.x/stride))
	var ny:=maxi(1,ceili(overlap.size.y/stride))
	for y in range(ny+1):
		for x in range(nx+1):
			var sample:=overlap.position+overlap.size*Vector2(float(x)/nx,float(y)/ny)
			if hud.hack_contact_round(id) and sample.distance_to(rect.get_center())>rect.size.x*.5+margin:continue
			if art.is_pixel_opaque(inv*sample):return true
	return false

func _hud_contact_eligible(id:String)->bool:
	if id=="WAND_SLOT":
		var tool:=hud.active_tool()
		return _hud_tool_rights(tool) and not (tool=="camera" and (white_void.active or luna_door.in_room))
	if not can_pick_advanced():return false
	if id not in ["PORTRAIT","HEALTH","MANA","STAMINA","MINIMAP","CLOCK","BACKPACK"] and not id.begins_with("BACKPACK_SLOT_") and not id.begins_with("ITEM_"):return false
	if (id.begins_with("BACKPACK_SLOT_") or id.begins_with("ITEM_")) and not hud.bag_open:return false
	return not Editor.editable_tabs(target_schema(id).get("tabs",{})).is_empty()

func _hud_contact_at(point:Vector2)->String:
	if not point.is_finite() or not _hud_contact_base():return ""
	var id:=hud.hit(point)
	if not id.is_empty() and _hud_contact_eligible(id) and _hud_contact_rect_reachable(id):return id
	return ""

func _refresh_hud_contacts(dt:float)->void:
	_hud_contact_previews.clear()
	if not _hud_contact_base():return
	_hud_contact_phase=fposmod(_hud_contact_phase+dt*.22,1.)
	var ids:Array[String]=["PORTRAIT","HEALTH","MANA","STAMINA","MINIMAP","CLOCK","BACKPACK","WAND_SLOT"]
	if hud.bag_open:
		for i in hud.items.size():
			ids.append("BACKPACK_SLOT_%d"%i if hud.items[i].is_empty() else "ITEM_"+hud.items[i])
	for id:String in ids:
		if _hud_contact_rect_reachable(id) and _hud_contact_eligible(id):_hud_contact_previews.append(id)

func _open_hud_target(point:Vector2,id:String,near:=false)->bool:
	if not _time_target_allowed() or not _target.is_empty() or not _drag_id.is_empty():return false
	if not point.is_finite() or not get_viewport_rect().has_point(point) or hud.hit(point)!=id:return false
	if near:
		if _hud_contact_at(point)!=id:return false
	elif id=="PORTRAIT":
		if not _hud_portrait_reachable():return false
	elif window_limit:return false
	elif id not in ["HEALTH","MANA","STAMINA","MINIMAP","BACKPACK"] and not id.begins_with("BACKPACK_SLOT_"):return false
	if id.begins_with("BACKPACK_SLOT_") and not hud.bag_open:return false
	hud.surveying=true
	_profile_contact_lease=near and id=="PORTRAIT" and profile_hacking_enabled
	var opened:=open_target(id)
	if not opened:_profile_contact_lease=false
	hud.surveying=false
	return opened

func _open_hud_contact(point:Vector2,id:String)->bool:
	if _hud_contact_at(point)!=id:return false
	if id=="CLOCK":return _open_time_target("CLOCK",point)
	if id!="WAND_SLOT":return _open_hud_target(point,id,true)
	var tool:=hud.active_tool()
	_hud_tool_lease=tool
	var target_id:String=HUD_ARTIFACT_TARGETS[tool]
	var spec:=target_schema(target_id)
	if Editor.editable_tabs(spec.get("tabs",{})).is_empty() or not pause_world.begin(Pause.EDITOR,layer,actor):
		_hud_tool_lease=""
		return false
	fire.cancel_windup()
	_ordinary_target=false
	_target=target_id
	_hud_contact_previews.clear()
	set_hack_backdrop(true)
	_open_window(target_id,spec,point)
	return true

func _cancel_hud_contact_press()->void:
	_hud_contact_press=""
	_hud_contact_start=Vector2.INF
	_hud_contact_tool=""

func _route_hud_contact(event:InputEvent)->bool:
	if not _hud_contact_press.is_empty():
		if event is InputEventMouseMotion:
			if not (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
				_cancel_hud_contact_press()
				return true
			if event.position.distance_to(_hud_contact_start)>=12.:
				var id:=_hud_contact_press
				var source:=_hud_contact_start
				_cancel_hud_contact_press()
				# A dragged artifact or pocket item remains a physical drag;
				# an unlocked minimap pin remains a pin drag, not a click.
				var press:=InputEventMouseButton.new()
				press.position=source;press.button_index=MOUSE_BUTTON_LEFT;press.pressed=true
				if id=="WAND_SLOT" or id.begins_with("ITEM_"):
					if _handle_bag_drag_button(press):_handle_bag_motion(event)
				elif id=="MINIMAP" and map_drag.route(self,press):map_drag.route(self,event)
			return true
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
			var id:=_hud_contact_press
			var start:=_hud_contact_start
			var tool:=_hud_contact_tool
			_cancel_hud_contact_press()
			if not event.canceled and event.position.distance_to(start)<12. and (id!="WAND_SLOT" or hud.active_tool()==tool):_open_hud_contact(event.position,id)
			return true
		if (event is InputEventKey and event.pressed and not event.echo) or (event is InputEventMouseButton and event.pressed):_cancel_hud_contact_press()
	if not event is InputEventMouseButton or event.button_index!=MOUSE_BUTTON_LEFT or not event.pressed or event.shift_pressed or event.ctrl_pressed or event.alt_pressed or event.meta_pressed:return false
	var id:=_hud_contact_at(event.position)
	if id.is_empty():return false
	_hud_contact_press=id
	_hud_contact_start=event.position
	_hud_contact_tool=hud.active_tool()
	return true

func _open_meta_target(point: Vector2) -> bool:
	var id := _meta_target_at(point)
	if id.is_empty() or not _target.is_empty(): return false
	var spec := target_schema(id)
	if spec.is_empty() or not pause_world.begin(Pause.EDITOR,layer,actor): return false
	fire.cancel_windup()
	_ordinary_target=false
	_target=id
	set_hack_backdrop(true)
	_open_window(id,spec,point)
	return true

func apply_window_jolt(delta_v: Vector2,embedded_authorized:=false) -> void:
	if bag_traveler.active():return
	var desktop_ok:bool=(embedded_authorized and alpha_embedded) or (is_instance_valid(meta_host) and not window_limit and meta_host.desktop_unlocked())
	if not desktop_ok \
			or get_tree().paused or not pause_world.mode.is_empty() \
			or not delta_v.is_finite() or not is_instance_valid(actor) \
			or not _target.is_empty() or hud.map_large or tool_window.visible \
			or (is_instance_valid(luna_door) and luna_door.running()): return
	# This is a world impulse, NOT a player action. In particular Luna
	# being stunned must not disable later shakes for everyone else.
	# The desktop may move in STOP, but its frozen bodies cannot receive new impulses.
	var world_running:=world_clock.sim_delta(1.0)>0.0
	var luna_running:=world_clock.luna_delta(1.0)>0.0
	for id: String in entities.list_ids():
		var body := entities.get_entity(id) as EntityBody
		if not is_instance_valid(body) or body.stowed or not body.visible or body.is_attached(): continue
		if not (luna_running if body==actor else world_running): continue
		if _entity_location(body.position) != _entity_location(actor.position): continue
		var living: bool = body.get_parameter("alive")
		if not living and (body.record.category not in ["food","drink","prop"] or not body.get_parameter("pickable")): continue
		if body.vortex_captured or body.magic_stasis_remaining>0.0 or body.sink_remaining>0.0 or body.root_remaining>0.0: continue
		var grounded: bool = body.motion.grounded
		var mass: float = body._total_mass()
		# Retain inertia by mass, with a soft response curve so even heavy
		# animals react. Limit only the shake's added speed, not spell speed.
		var sensitivity := 1.0 / sqrt(clampf(mass,.35,30.0))
		var velocity_delta := delta_v * sensitivity * (1.0 if grounded else .65)
		var prior: Vector2 = body._impulse_velocity
		var max_speed := maxf(330.0,prior.length())
		var impulse := ((prior+velocity_delta).limit_length(max_speed)-prior)*mass
		var shear := velocity_delta.length()
		var balance := minf(200.0,float(body.get_meta("window_balance",0.0))+maxf(0.0,shear-24.0)*.85)
		var toppled := living and grounded and not body.has_passenger() and balance>86.0 and shear>38.0
		# Living bodies keep their footing during ordinary window movement;
		# retain the original F6 balance accumulation and turn-over threshold.
		if living and not toppled and not Knockdown.active(body):
			body.set_meta("window_balance",balance)
			continue
		var lift := 0.0
		if toppled and shear>95.0 and body._current_water()==null and body.motion.vertical_speed<=0.0:
			lift=clampf(shear*.48,44.0,112.0)*mass
		if not body.apply_impulse(impulse,lift): continue
		body.set_meta("window_balance",balance)
		var sign_ := signf(delta_v.x if absf(delta_v.x)>3.0 else delta_v.y)
		if toppled:
			knock_body_down(body,sign_)
		elif Knockdown.active(body):
			if shear>70.0: Knockdown.prolong(body,.72)
		else:
			body.set_meta("window_lean_target",sign_*clampf(shear*.006,0.0,.38))


# One entry point for future stomp/impact mechanics as well as window inertia.
func knock_body_down(body: EntityBody,side: float,duration: float=Knockdown.LENGTH) -> bool:
	if not Knockdown.start(body,side,duration): return false
	if body==actor:
		fire.cancel_windup()
		_clear_self_hold()
		_cancel_pointer_gesture()
	body.set_meta("window_lean",0.0)
	body.set_meta("window_lean_target",0.0)
	return true


func _step_window_balance(unscaled_dt: float) -> void:
	var world_delta:=world_clock.sim_delta(unscaled_dt)
	var luna_delta:=world_clock.luna_delta(unscaled_dt)
	for candidate:Node in entities.live_entities_in_order():
		var body:=candidate as EntityBody
		if not is_instance_valid(body) or body.magic_stasis_remaining>0.0:continue
		var has_balance:=body.has_meta("window_balance")
		var has_knockdown:=body.has_meta(Knockdown.AGE_KEY)
		var has_lean:=body.has_meta("window_lean_target") or body.has_meta("window_lean")
		if not has_balance and not has_knockdown and not has_lean:continue
		var dt:=luna_delta if body==actor else world_delta
		if dt<=0.0:continue
		if has_balance:
			var balance:=move_toward(float(body.get_meta("window_balance",0.0)),0.0,dt*115.0)
			if balance>0.0:body.set_meta("window_balance",balance)
			else:body.remove_meta("window_balance")
		if has_knockdown:Knockdown.tick(body,dt)
		if not Knockdown.active(body) and not has_lean:continue
		var art:Node2D=moon if body==actor else _visual_for_target(body.entity_id,body)
		if Knockdown.active(body):
			# The pose itself is painted; do not turn it like a cardboard cutout.
			if is_instance_valid(art):
				art.rotation=0.0
				if body==actor: moon.queue_redraw()
			continue
		if not body.has_meta("window_lean_target") and not body.has_meta("window_lean"): continue
		var lean := float(body.get_meta("window_lean",0.0))
		var target := move_toward(float(body.get_meta("window_lean_target",0.0)),0.0,dt*2.8)
		if body.stowed or body.is_attached(): target=0.0
		lean=move_toward(lean,target,dt*7.0)
		if is_instance_valid(art) and not body.is_attached():
			art.rotation=lean
			if body==actor: moon.queue_redraw()
		if is_zero_approx(lean) and is_zero_approx(target):
			if body.has_meta("window_lean"): body.remove_meta("window_lean")
			if body.has_meta("window_lean_target"): body.remove_meta("window_lean_target")
		else:
			body.set_meta("window_lean",lean)
			body.set_meta("window_lean_target",target)


func _clear_target_preview() -> void:
	_target_preview_id = ""
	if is_instance_valid(_target_preview):
		_target_preview.hide()


func _step_target_preview(pointer: Vector2, dt: float) -> void:
	if is_instance_valid(luna_door) and _time_target_allowed() and _drag_id.is_empty():
		var id:=luna_door.addresses.target_at(pointer)
		var door_art:Sprite2D=luna_door.addresses.visual_for(id) if not id.is_empty() else null
		if is_instance_valid(door_art) and door_art.is_visible_in_tree() and door_art.texture!=null:
			if not is_instance_valid(_target_preview):
				_target_preview=TargetPreview.new()
				add_child(_target_preview)
			_target_preview_id=id
			_target_preview_clock=fposmod(_target_preview_clock+dt,_wand_preview_inks.size()*.8)
			_target_preview.present(door_art,PinkRain.editor_ink(_target_preview_clock,_wand_preview_inks),1.0)
			return
	var body:EntityBody
	# Self-stamping remains discoverable by an intentional hold, not an
	# unsolicited hover hint. Once captured, outline the actual intended
	# subject using the same existing selection contour as other targets.
	if is_instance_valid(utility_artifacts) and hud.active_tool()=="stamp" and utility_artifacts.reality_stamp._self_hold>=0.0:
		body=actor # _step_self_hack already validated the held gesture this frame.
	else:body=_preview_body(pointer)
	var art := _visual_for_target(body.entity_id) if is_instance_valid(body) else null
	if not is_instance_valid(art) or not art.is_visible_in_tree() or art.texture == null:
		_clear_target_preview()
		return
	if not is_instance_valid(_target_preview):
		_target_preview = TargetPreview.new()
		add_child(_target_preview)
	_target_preview_id = body.entity_id
	var inks: Array = Remote.EDITOR_ROSES if hud.active_tool() == "remote" else _wand_preview_inks
	_target_preview_clock = fposmod(_target_preview_clock + dt, inks.size() * .8)
	_target_preview.present(art, PinkRain.editor_ink(_target_preview_clock, inks), _shown_body_size(body))


func _sync_dormant_creatures(dt: float) -> void:
	if not is_instance_valid(actor):
		return
	for candidate:Node in entities.live_entities_in_order():
		var body:=candidate as EntityBody
		if not is_instance_valid(body) or body == actor or body.stowed or not body.get_parameter("alive") or body.has_meta(&"antimemetic_physical"):
			continue
		var art := _visual_for_target(body.entity_id)
		if not is_instance_valid(art):
			continue
		var inactive: bool = not body.get_parameter("ai_enabled") and not body.accepts_player_input() \
			and body.active_mirror_source() == null
		var strength := float(art.get_meta("dormant_strength",0.0))
		var next := move_toward(strength,.70 if inactive else 0.0,dt*3.5)
		if is_equal_approx(strength,next):
			continue
		art.set_meta("dormant_strength",next)
		if art.has_method("set_dormant_strength"):
			art.set_dormant_strength(next)
		else:
			if art.material == null:
				var skin := ShaderMaterial.new()
				skin.shader = DormantArt
				art.material = skin
			var skin := art.material as ShaderMaterial
			if skin != null and skin.shader == DormantArt:
				skin.set_shader_parameter("dormant",next)


func can_pick_advanced() -> bool:
	if is_instance_valid(utility_artifacts) and utility_artifacts.time_forward.active():return false
	return vortex == null and is_instance_valid(actor) and actor.accepts_player_input() and developer_demo 		and access.wand_mode==AccessState.DEVELOPER and projection.carried and hud.active_tool()=="wand"

func _can_hold_tab() -> bool:
	return can_pick_advanced() and not get_tree().paused and pause_world.mode.is_empty() \
		and not hud.map_large and not hud.wheel_open and not hud.catalog_open and not tool_window.visible \
		and _drag_id.is_empty() and not _pane_motion.dragging \
		and (not is_instance_valid(utility_artifacts) or not utility_artifacts.has_window()) \
		and (not is_instance_valid(notebook) or not notebook.has_focus_mode()) \
		and (not is_instance_valid(remote) or not remote.has_focus_mode())


# The experimental HUD/self survey remains available to developer tests,
# but is intentionally not bound to player input in Meadows.
func press_tab(point: Vector2) -> bool:
	if not _target.is_empty() or hud.surveying:
		close_target()
		return true
	if not _can_hold_tab() or not hud.hit(point).is_empty() or not world_hit(point).is_empty():
		return false
	_tab_clock=0.0
	return true

func hold_step(dt: float) -> void:
	if _tab_clock<0.0:return
	if not _can_hold_tab():
		_tab_clock=-1.0
		return
	_tab_clock+=dt
	if _tab_clock>=WAND_HOLD:
		_tab_clock=-1.0
		hud.surveying=true


# A small, invisible screen-space circle follows the real drawn body (including
# size, current elevation and view zoom). It is not a second physics body.
func _self_click_bounds()->Rect2:
	if not is_instance_valid(actor) or actor.stowed or not is_instance_valid(moon._sprite) or moon._sprite.texture==null:return Rect2()
	return moon._sprite.get_global_transform_with_canvas()*preload("res://alpha2d/scripts/meadows/meadow_ability_sockets.gd").visible_bounds(moon._sprite)

func _self_click_zone(point:Vector2)->bool:
	if not point.is_finite():return false
	var rect:=_self_click_bounds()
	if not rect.has_area():return false
	var radius:=maxf(14.,rect.size.y*.51)
	return point.distance_to(rect.get_center())<=radius

func _can_hold_self_hack(point: Vector2, mouse:=false) -> bool:
	if is_instance_valid(duplication_lake) and not duplication_lake.other_at(point).is_empty(): return false
	return can_pick_advanced() and _can_use_scene_controls() and not get_tree().paused \
		and observer.luna_eyes_open and not _underside_figure_active and not hud.catalog_open \
		and _drag_id.is_empty() and not _pane_motion.dragging and not _selected_pocket() \
		and (not is_instance_valid(notebook) or not notebook.has_focus_mode()) \
		and (not is_instance_valid(remote) or not remote.has_focus_mode()) \
		and get_viewport_rect().has_point(point) and hud.hit(point).is_empty() \
		and (_self_click_zone(point) and not _magic_shift if mouse else world_hit(point).is_empty()) and not is_instance_valid(_pick_ordinary_item(point))


func _clear_self_hold() -> void:
	if is_instance_valid(utility_artifacts):utility_artifacts.reality_stamp.cancel_self_hold()
	_self_hold = -1.0
	_self_hold_origin = Vector2.INF
	_self_mouse_hold=false
	_self_mouse_sprint=false


func _start_self_hold(point: Vector2) -> bool:
	if is_instance_valid(utility_artifacts) and hud.active_tool()=="stamp":
		return utility_artifacts.reality_stamp.start_self_hold(point)
	if not _can_hold_self_hack(point):
		return false
	_self_hold = 0.0
	_self_hold_origin = point
	return true


func _start_mouse_self_hold(point:Vector2,sprint:bool)->bool:
	if not _can_hold_self_hack(point,true):return false
	click_walk.cancel()
	_self_hold=0.
	_self_hold_origin=point
	_self_mouse_hold=true
	_self_mouse_sprint=sprint
	return true

func _step_self_hack(dt: float) -> void:
	if is_instance_valid(utility_artifacts) and utility_artifacts.reality_stamp.step_self_hold(dt):return
	if is_instance_valid(duplication_lake) and duplication_lake.step_other_hold(dt): return
	if _self_windup >= 0.0:
		_self_windup += dt
		moon.show_cast(&"south", moon.CAST_READY if _self_windup < .12 else moon.CAST_MIDDLE, actor.motion.elevation)
		if _self_windup >= SELF_HACK_WINDUP:
			_self_windup = -1.0
			set_hack_backdrop(true)
			_open_window("LUNA", _self_spec, luna_screen(), true)
			_self_spec = {}
		return
	if _self_hold < 0.0:
		return
	if not _can_hold_self_hack(_aim_pointer,_self_mouse_hold) or (not _self_mouse_hold and _aim_pointer.distance_to(_self_hold_origin) > SELF_HACK_SLOP):
		_clear_self_hold()
		return
	_self_hold += dt
	if _self_hold < SELF_HACK_HOLD:
		return
	_clear_self_hold()
	var spec := target_schema("LUNA")
	if Editor.editable_tabs(spec.get("tabs", {})).is_empty() or not pause_world.begin(Pause.EDITOR, layer, actor):
		return
	fire.cancel_windup()
	_ordinary_target = false
	_target = "LUNA"
	_self_spec = spec
	_self_windup = 0.0
	moon.show_cast(&"south", moon.CAST_READY, actor.motion.elevation)

func _open_reflected_self_hack() -> bool:
	if not is_instance_valid(reflected_cast) or not reflected_cast.consume_self_impact():return false
	if not can_pick_advanced() or not _can_use_scene_controls() or not observer.luna_eyes_open or _underside_figure_active or _selected_pocket():return false
	var spec:=target_schema("LUNA")
	if Editor.editable_tabs(spec.get("tabs",{})).is_empty() or not pause_world.begin(Pause.EDITOR,layer,actor):return false
	_clear_self_hold()
	_self_windup=-1.0
	fire.cancel_windup()
	_ordinary_target=false
	_target="LUNA"
	set_hack_backdrop(true)
	_open_window("LUNA",spec,luna_screen())
	if is_instance_valid(diary): diary.note("SELF_REFLECTION_HACK")
	return true

func _notification(what: int) -> void:
	if what==NOTIFICATION_APPLICATION_FOCUS_OUT or what==NOTIFICATION_WM_WINDOW_FOCUS_OUT:_last_ground_click=Vector2.INF
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		cancel_shell_capture()

# A virtual desktop modal takes ownership of input just like losing the
# native window. Cancel before the shell pauses the world, not on resume:
# release events will no longer be sent to this viewport.
func cancel_shell_capture()->void:
	if is_instance_valid(luna_door):luna_door.cancel_pointer_capture()
	_consume_offer.clear()
	_consume_press_id=""
	_clear_potion_click()
	_last_potion_click=Vector2.INF
	if not is_instance_valid(fire):return
	clear_tool_use_pose()
	_last_ground_click=Vector2.INF
	comic_nudge.cancel()
	_magic_shift=false
	bag_traveler.magic_held=false
	_end_magic_gesture(true)
	_mouse_hack_hold=false
	if wand_projection.phantom_active():wand_projection.end_phantom()
	_release_eye_hold()
	_landing_jump_until = -1
	swim_control.clear()
	bridge_hesitation.cancel()
	if is_instance_valid(black_void):black_void.clear_input()
	script_recovery.clear_input()
	if is_instance_valid(utility_artifacts):utility_artifacts.time_forward.stop()
	bag_traveler.cancel_drag()
	if bag_traveler.active():actor.direction=Vector2.ZERO
	if is_instance_valid(click_walk):click_walk.cancel()
	if is_instance_valid(reflected_cast):reflected_cast.cancel_hold()
	if is_instance_valid(duplication_lake):duplication_lake.cancel_other_hold()
	_clear_target_preview()
	_clear_self_hold()
	fire.cancel_windup()
	_cancel_pointer_gesture()
	_tab_clock = -1.0
	if is_instance_valid(utility_artifacts):
		utility_artifacts.capsule.cancel_throw()
		utility_artifacts.cancel_pull()
		utility_artifacts.reality_stamp.cancel_flight_input()
	if is_instance_valid(flute): flute.cancel()


# Only pointer-owned holds end when leaving the game frame. Keyboard
# channels still receive their own releases while the game retains focus.
func cancel_shell_pointer()->void:
	if is_instance_valid(luna_door):luna_door.cancel_pointer_capture()
	_cancel_hud_contact_press()
	_consume_offer.clear()
	_consume_press_id=""
	_clear_potion_click()
	_last_potion_click=Vector2.INF
	if not is_instance_valid(fire):return
	_cancel_wheel_drag_candidate()
	if is_instance_valid(utility_artifacts):utility_artifacts.cancel_pointer_pull()
	if _magic_source==1:_end_magic_gesture(true)
	if _self_mouse_hold:_clear_self_hold()
	if _mouse_hack_hold:
		_mouse_hack_hold=false
		if is_instance_valid(duplication_lake):duplication_lake.cancel_other_hold()


func _click_walk_allowed()->bool:
	return _can_use_scene_controls() and not get_tree().paused and not hud.catalog_open and _drag_id.is_empty() and not _pane_motion.dragging and observer.luna_eyes_open and not _underside_figure_active \
		and (not is_instance_valid(flute) or not flute.playing) and (not is_instance_valid(notebook) or not notebook.has_focus_mode()) and (not is_instance_valid(remote) or not remote.has_focus_mode())

func _portal_mouse_mode()->bool:
	return is_instance_valid(utility_artifacts) and hud.active_tool()=="portal-gun" and tool_is_carried("portal-gun") and not _selected_pocket()


func _begin_magic_gesture(screen:Vector2,source:int)->bool:
	if _magic_source!=0 or comic_nudge.busy():return false
	if magic.selected in fire.IMPLEMENTED:screen=_spell_world_pointer(screen)
	if not _use_equipped_tool(screen):return false
	if magic.selected in fire.IMPLEMENTED:
		_magic_source=source
		_magic_hold_age=0.0
		_magic_hold_spell=magic.selected
		_magic_hold_actor=actor
		_magic_hold_wand=wand_pair.held
		_magic_hold_pointer=screen
	return true

# Only an actual intentional button/modifier release gets the immediate
# short-air-cast path. Closing UI, focus loss and invalidated tools still
# cancel without releasing a spell or spending its mana.
func _release_magic_gesture(cancelled:=false)->void:
	if not cancelled and _magic_source!=0 and _magic_hold_age<.15 and actor==_magic_hold_actor and magic.selected==_magic_hold_spell and wand_pair.held==_magic_hold_wand and _magic_mode():
		mana=maxf(0.0,mana-fire.release_airborne_tap(self,_casting_allowed()))
	_end_magic_gesture(cancelled)

func _end_magic_gesture(cancel_pending:=false)->void:
	if fire.channel_active():fire.finish_channel(self)
	elif cancel_pending and _magic_source!=0:fire.cancel_windup()
	_magic_source=0
	_magic_hold_spell=-1
	_magic_hold_actor=null
	_magic_hold_wand=""
	_magic_hold_pointer=Vector2.INF

func _tick_magic_gesture(dt:float)->void:
	if _magic_source==0:return
	if not _magic_mode() or actor!=_magic_hold_actor or magic.selected!=_magic_hold_spell or _magic_hold_wand!=wand_pair.held:
		_end_magic_gesture(true)
		return
	_magic_hold_age+=dt
	if not fire.channel_active() and _magic_hold_age>=.15:
		if not fire.begin_channel(self,_magic_hold_spell):
			_end_magic_gesture()
			return
	if fire.channel_active():
		var pointed:=_pointer_for_action()
		# HUD, outside-window pointer and modals do not aim through the UI.
		if pointed.is_finite() and get_viewport_rect().has_point(pointed) and hud.hit(pointed).is_empty():
			_magic_hold_pointer=pointed
		if not _magic_hold_pointer.is_finite():
			_end_magic_gesture(true)
			return
		var spent:=fire.tick_channel(self,_magic_hold_pointer,dt)
		mana=maxf(0.0,mana-spent)
		if mana<=.001:_end_magic_gesture()

func _magic_mode()->bool:
	return _magic_shift and magic.selected>=0 and hud.active_tool()=="wand" and _casting_allowed()

# A normal click has exactly one intention: a reachable physical target,
# or walk. Abstract targets keep their deliberate keyboard alternative.
func _try_world_click_hack(point:Vector2)->bool:
	if hud.active_tool()!="wand" or not projection.carried or not _can_use_scene_controls() or _selected_pocket() or not hud.hit(point).is_empty():return false
	if is_instance_valid(duplication_lake) and not duplication_lake.other_at(point).is_empty():
		_mouse_hack_hold=duplication_lake.start_other_hold(point)
		return true
	if is_instance_valid(luna_door):
		var id:=luna_door.addresses.target_at(point)
		if not id.is_empty():
			_open_address_target(id,point)
			return true
	var body:=_pick_ordinary_item(point)
	if is_instance_valid(body):
		_open_ordinary_body(body)
		return true
	return false

# 30.12 author audit: the selected targeted tool owns an ordinary world
# click over its real target. Empty ground is still movement, except for a
# loaded capsule whose next click is intentionally a release.
func _clear_potion_click()->void:
	_potion_pointer_id=""
	_potion_pointer_start=Vector2.INF
	_potion_pointer_canceled=false


func _begin_world_potion_click(event:InputEventMouseButton)->bool:
	if not _selected_pocket() or not _drag_id.is_empty() or not event.position.is_finite() or not get_viewport_rect().has_point(event.position) or not hud.hit(event.position).is_empty():return false
	var body:=_inventory_bodies.get(backpack.items[hud.slot_selected]) as EntityBody
	if not is_instance_valid(body) or body.record.category!="drink":return false
	_potion_pointer_id=body.entity_id
	_potion_pointer_start=event.position
	_potion_pointer_canceled=event.shift_pressed or event.ctrl_pressed or event.alt_pressed or event.meta_pressed
	return true


func _route_captured_potion(event:InputEvent)->bool:
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT and event.double_click and _last_potion_click.is_finite() and event.position.distance_to(_last_potion_click)<13. and Time.get_ticks_msec()-_last_potion_click_ms<550 and _can_use_scene_controls() and hud.hit(event.position).is_empty():
		_last_potion_click=Vector2.INF
		return true
	if _potion_pointer_id.is_empty():return false
	if event is InputEventKey and event.pressed and not event.echo:
		_potion_pointer_canceled=true
		return false
	if event is InputEventMouseMotion:
		_aim_pointer=event.position
		if not (event.button_mask&MOUSE_BUTTON_MASK_LEFT):_clear_potion_click()
		elif event.position.distance_to(_potion_pointer_start)>12. or not get_viewport_rect().has_point(event.position) or not hud.hit(event.position).is_empty():_potion_pointer_canceled=true
		return true
	if not (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed):return false
	var id:=_potion_pointer_id
	var valid:bool=not _potion_pointer_canceled and not event.canceled and event.position.distance_to(_potion_pointer_start)<=12. and _selected_pocket() and backpack.items[hud.slot_selected]==id
	_clear_potion_click()
	if valid and is_instance_valid(reflected_cast) and reflected_cast.throw_selected(event.position):
		click_walk.cancel()
		_last_potion_click=event.position
		_last_potion_click_ms=Time.get_ticks_msec()
	return true # A failed/canceled throw must never become walking or hacking.


func _try_world_tool_primary(screen:Vector2)->bool:
	if not is_instance_valid(utility_artifacts) or not _can_use_scene_controls() or not hud.hit(screen).is_empty() or hud.bag_open or _selected_pocket() or not _drag_id.is_empty() or not observer.luna_eyes_open:return false
	var tool:String=hud.active_tool()
	if not tool_is_carried(tool):return false
	match tool:
		"luna-door":
			# Selected door is a prospective placement, not a held sprite
			# or a ground walk after a rejected click.
			return luna_door.place_from_cursor(screen)
		"gravity-gun":
			if utility_artifacts.pull_held():
				utility_artifacts.cancel_pull()
				return true
			if not is_instance_valid(utility_artifacts._pull_target(screen,actor)):return false
			click_walk.cancel()
			utility_artifacts.pull_item(screen,true)
			return true
		"remote","scanner","stamp","laptop":
			if not is_instance_valid(_preview_body(screen)):return false
			click_walk.cancel()
			_apply_targeted_tool(screen)
			return true
		"tamagotchi":
			var capsule:Node=utility_artifacts.capsule
			if not capsule.occupied() and not capsule.busy() and not is_instance_valid(capsule.aim(screen)):return false
			click_walk.cancel()
			capsule.use(screen)
			return true
	return false

func _try_click_move(screen:Vector2,sprint:=false)->bool:
	if _portal_mouse_mode() or not _click_walk_allowed() or not get_viewport_rect().has_point(screen) or not hud.hit(screen).is_empty():return false
	if not click_walk.begin(screen,actor,sprint):return false
	_last_ground_click=screen
	_last_ground_click_ms=Time.get_ticks_msec()
	return true

func _input(event: InputEvent) -> void:
	if event is InputEventMouse and is_instance_valid(luna_door):luna_door.note_pointer(event.position)
	# Two successful ground clicks near the same screen point are a run.
	# An intervening UI/tool/hack click consumes the candidacy, never
	# turning a later ordinary click into an unintended sprint.
	var repeat_ground:=false
	if event is InputEventMouseButton and event.pressed:
		repeat_ground=event.button_index==MOUSE_BUTTON_LEFT and _last_ground_click.is_finite() and event.position.distance_to(_last_ground_click)<=13.0 and Time.get_ticks_msec()-_last_ground_click_ms<=(550 if event.double_click else 350)
		_last_ground_click=Vector2.INF
	elif event is InputEventKey and event.pressed and not event.echo:
		_last_ground_click=Vector2.INF
		# Cancel at the key edge, before modal routing/the next physics
		# frame. A stale auto movement vector must not own either movement layout.
		if _event_key(event) in [KEY_W,KEY_A,KEY_S,KEY_D,KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT] and not (is_instance_valid(flute) and flute.playing) and not event.ctrl_pressed and not event.meta_pressed and not event.alt_pressed and is_instance_valid(click_walk):click_walk.cancel()
	if _route_captured_potion(event):
		get_viewport().set_input_as_handled()
		return
	# A released/aborted self-click belongs to the captured gesture, even if
	# a different panel would normally own the release. A tap beside the
	# body still walks; a tap directly on Luna is deliberately a no-op.
	if _self_mouse_hold:
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
			var walk:bool=not event.canceled and _can_hold_self_hack(event.position,true) and not _self_click_bounds().has_point(event.position)
			var sprint:=_self_mouse_sprint
			_clear_self_hold()
			if walk:_try_click_move(event.position,sprint)
			get_viewport().set_input_as_handled()
			return
		if (event is InputEventMouseMotion and (not (event.button_mask & MOUSE_BUTTON_MASK_LEFT) or not _can_hold_self_hack(event.position,true))) or (event is InputEventKey and event.pressed and not event.echo) or (event is InputEventMouseButton and event.pressed):
			_clear_self_hold()
	if event is InputEventKey and not event.pressed and _event_key(event)==Controls.MAGIC:
		_release_magic_gesture(event.is_canceled())
		_magic_shift=false
		bag_traveler.magic_held=false
	if _magic_source==2 and event is InputEventKey and not event.pressed and _event_key(event)==Controls.TOOL:
		_release_magic_gesture(event.is_canceled())
	# A lost native release is also visible in the next motion's button
	# mask, even entirely inside the game. Cancel without converting the
	# windup into a short cast; keyboard-held magic is independent.
	if _magic_source==1 and event is InputEventMouseMotion and not (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
		_end_magic_gesture(true)
	if _magic_source==1 and event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
		_release_magic_gesture(event.is_canceled())
		get_viewport().set_input_as_handled()
		return
	# A lost physical release inside the window cannot complete the
	# deliberate hold on the other wand. H is independently held and
	# must still accept ordinary pointer motion without a mouse button.
	if _mouse_hack_hold and event is InputEventMouseMotion and not (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
		_mouse_hack_hold=false
		if is_instance_valid(duplication_lake):duplication_lake.cancel_other_hold()
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed and _mouse_hack_hold:
		_mouse_hack_hold=false
		if is_instance_valid(duplication_lake):duplication_lake.cancel_other_hold()
		get_viewport().set_input_as_handled()
		return
	# H releases only its own lake hold, not a newer mouse capture.
	if event is InputEventKey and not event.pressed and _event_key(event)==Controls.HACK and not _mouse_hack_hold and is_instance_valid(duplication_lake):
		duplication_lake.cancel_other_hold()
	if dialogue.route(event):
		get_viewport().set_input_as_handled()
		return
	if wand_projection.route(event):
		get_viewport().set_input_as_handled()
		return
	# A release belongs to the physical hold even when a panel has acquired
	# focus, or a location transition is in progress.
	if event is InputEventKey and not event.pressed and _event_key(event)==Controls.EYES and (_eyes_held or (not observer.luna_eyes_open and not event.ctrl_pressed and not event.alt_pressed and not event.meta_pressed)):
		_release_eye_hold(true)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and not event.pressed and _event_key(event) in [Controls.ITEM,Controls.HACK]:
		if _event_key(event)==Controls.ITEM:montage_seams.cancel()
		if _self_hold>=0.0 or (is_instance_valid(utility_artifacts) and utility_artifacts.reality_stamp._self_hold>=0.0):
			_clear_self_hold()
	# A second physical action interrupts the planted two-hand hold.
	# Pointer movement alone does not require pixel-perfect aiming.
	if montage_seams.busy():
		if (event is InputEventKey and event.pressed and not event.echo and _event_key(event)!=Controls.ITEM) or (event is InputEventMouseButton and event.pressed):
			montage_seams.cancel()
	swim_control.release_key(event)
	if history_jump_pending or blind_passages.busy():
		# A dream return may wait indefinitely for a legal physical anchor.
		# Let Escape pause that wait, without completing or undoing it.
		# A history rewind is a separate short atomic scene replacement.
		if not history_jump_pending and event is InputEventKey and event.pressed and not event.echo and _event_key(event)==KEY_ESCAPE:
			_pause_meadows()
		get_viewport().set_input_as_handled()
		return
	if passenger_routes.active():
		if event is InputEventKey and event.pressed and not event.echo and _event_key(event)==KEY_ESCAPE:_pause_meadows()
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(black_void) and black_void.route(event):
		get_viewport().set_input_as_handled()
		return
	if script_recovery.active:
		script_recovery.route(event)
		get_viewport().set_input_as_handled()
		return
	# An interrupted pointer cannot throw, open the wheel or dip an item.
	# Roll back the preview before any tool or modal can consume the release.
	if not _drag_id.is_empty():
		var canceled: bool = event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.canceled
		var lost: bool = event is InputEventMouseMotion and not (event.button_mask & MOUSE_BUTTON_MASK_LEFT)
		if canceled or lost:
			_cancel_bag_drag()
			get_viewport().set_input_as_handled()
			return
	# Release must win even if a modal panel acquired input during the hold.
	if is_instance_valid(utility_artifacts) and utility_artifacts.pull_pointer(event):
		get_viewport().set_input_as_handled()
		return
	if player_life.active():return # The death menu owns its own input.
	if is_instance_valid(utility_artifacts) and utility_artifacts.time_forward.active():
		if event is InputEventKey and event.pressed and not event.echo and _event_key(event)==KEY_ESCAPE:
			utility_artifacts.time_forward.stop()
			_pause_meadows()
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(ancient_console) and ancient_console.route(event):return
	if bag_traveler.active():
		if bag_traveler.route(event):get_viewport().set_input_as_handled()
		return
	if bag_traveler.route(event):
		get_viewport().set_input_as_handled()
		return
	# A literal address is text, including V, X, E and other normal controls.
	# Let the focused editor field own those keystrokes; Escape still cancels.
	if editor.visible and event is InputEventKey and _event_key(event)!=KEY_ESCAPE:
		var address_input=editor.controls.get("TARGET_LOCATION")
		if is_instance_valid(address_input) and address_input.has_focus():return
	if is_instance_valid(click_walk) and click_walk.active:
		if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:click_walk.cancel()
		elif event is InputEventKey and event.pressed and not event.echo and _event_key(event) not in [Controls.MAGIC,Controls.RUN]:click_walk.cancel()
	if is_instance_valid(superposition) and superposition.escaping():
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(white_void) and white_void.route(event):
		get_viewport().set_input_as_handled()
		return
	if not is_instance_valid(actor) or actor.stowed: return
	# Observation without the primary controlled Luna does not grant access
	# to her inventory or tools. The other explicitly controlled bodies still
	# receive normal movement and jumps. Return and pause stay available.
	if _target.is_empty() and (actor.get_parameter("ai_enabled") or actor.get_parameter("control_source")!="PLAYER"):
		if event is InputEventKey and event.pressed and not event.echo:
			swim_control.press(event)
			match _event_key(event):
				KEY_HOME:return_to_luna()
				KEY_ESCAPE:_pause_meadows()
				KEY_SPACE:
					if pause_world.mode.is_empty():apply_player_input(_keyboard_movement(),true)
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(reflected_cast) and event is InputEventKey and not event.echo:
		var held_key:=_event_key(event)
		if held_key==Controls.ITEM and not event.pressed and reflected_cast.end_potion_hold(_pointer_for_action()):
			get_viewport().set_input_as_handled()
			return
		if held_key!=Controls.ITEM and event.pressed:reflected_cast.cancel_hold()
	if is_instance_valid(reflected_cast) and event is InputEventMouseButton and event.pressed:reflected_cast.cancel_hold()
	if is_instance_valid(_underside_view) and _underside_figure_active:
		if event is InputEventMouseButton and event.pressed and _drag_id.is_empty() \
				and not _underside_view.contains_screen(event.position) and not hud.hit(event.position).is_empty():
			get_viewport().set_input_as_handled()
			return
		if event is InputEventKey and event.pressed and not event.echo \
				and wand_pair.outside_all_on_plane(actor.position) \
				and _event_key(event) in [Controls.TOOL,Controls.HACK,Controls.WHEEL,Controls.BAG,Controls.MAP,KEY_ENTER,KEY_KP_ENTER,KEY_1,KEY_2,KEY_3,KEY_4]:
			get_viewport().set_input_as_handled()
			return
	if is_instance_valid(luna_door) and luna_door.route(event):
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(flute) and flute.route(event):
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(duplication_lake) and ((event is InputEventMouseButton and ((event.button_index==MOUSE_BUTTON_RIGHT and not event.pressed) or (event.button_index==MOUSE_BUTTON_LEFT and event.pressed))) or (event is InputEventKey and event.pressed and not event.echo)):
		duplication_lake.cancel_other_hold()
		_mouse_hack_hold=false # The next accepted press owns its own gesture.
	if event is InputEventMouseButton and ((event.button_index == MOUSE_BUTTON_RIGHT and not event.pressed) or (event.button_index == MOUSE_BUTTON_LEFT and event.pressed)):
		_clear_self_hold()
	if event is InputEventKey and not event.echo and is_instance_valid(utility_artifacts):
		# Release always wins, even while a panel owns the keyboard.
		if not event.pressed and utility_artifacts.reality_stamp.flight_key(event):
			get_viewport().set_input_as_handled()
			return
		if event.pressed:utility_artifacts.reality_stamp.cancel_self_hold()
	if is_instance_valid(utility_artifacts):
		var portals := utility_artifacts.portals
		if portals.takes_input():
			if event is InputEventKey and event.pressed and not event.echo:
				portals.handle_key(_event_key(event))
			get_viewport().set_input_as_handled()
			return
		if event is InputEventKey and event.pressed and not event.echo and _event_key(event)==Controls.CLEAR and hud.active_tool()!="portal-gun" and is_instance_valid(luna_door) and not luna_door.addresses.nearest().is_empty() and luna_door._available():
			if luna_door.addresses.active():luna_door.addresses.close()
			elif luna_door.near_home():_pick_showcase_tool(LunaDoor.ID)
			get_viewport().set_input_as_handled()
			return
		if event is InputEventKey and event.pressed and not event.echo and _event_key(event)==Controls.CLEAR \
				and utility_artifacts.clear_portals():
			get_viewport().set_input_as_handled()
			return
	if (_can_use_turtle_palette_panel() and _turtle_palette_panel.owns_pointer(event)):
		return # Pass it to GUI controls, not cursor aim or a spell.
	if event is InputEventMouse or event is InputEventPanGesture:
		_aim_pointer = event.position
	if _route_hud_contact(event):
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(diary) and diary.route(event):
		return
	if is_instance_valid(utility_artifacts) and utility_artifacts.route(event):
		return
	if is_instance_valid(notebook) and notebook.route(event):
		return
	if is_instance_valid(remote) and remote.route(event):
		return
	if _prism_drag_input(event):
		get_viewport().set_input_as_handled()
		return
	if tool_window.visible:
		if event is InputEventKey and event.pressed and not event.echo and _event_key(event) in [KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]:
			tool_window.hide()
			get_viewport().set_input_as_handled()
		return
	if hud.catalog_open:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			hud.catalog_button(event.position,event.pressed)
		elif event is InputEventKey and event.pressed and not event.echo and _event_key(event) == KEY_ESCAPE:
			hud.cancel_catalog_press()
			hud.catalog_open = false
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(utility_artifacts) and utility_artifacts.portals.route_size_control(event):
		get_viewport().set_input_as_handled()
		return
	if _route_consume_offer(event):
		get_viewport().set_input_as_handled()
		return
	if _route_wheel_drag(event):
		get_viewport().set_input_as_handled()
		return
	if _handle_bag_motion(event):
		get_viewport().set_input_as_handled()
		return
	if map_drag.route(self,event):
		hud.refresh_map_player()
		get_viewport().set_input_as_handled()
		return
	if hud.map_large:
		if event is InputEventKey and event.pressed and not event.echo:
			var map_key: Key = event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode
			if map_key in [KEY_ESCAPE,KEY_M]:hud.toggle_world_map()
		elif event is InputEventMouse or event is InputEventGesture: hud._world_map.route(event)
		get_viewport().set_input_as_handled()
		return
	# Wheel and trackpad gestures have one owner. The visible inventory,
	# drag, tool wheel and protected HUD never leak a zoom or spell selection
	# to the world; the map and other actual editors have already routed.
	if _route_context_scroll(event):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and not event.echo:
		var key:Key=event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode
		if key == Controls.EYES and not event.ctrl_pressed and not event.alt_pressed and not event.meta_pressed:
			if event.pressed and _can_use_scene_controls(true) and _drag_id.is_empty():
				_begin_eye_hold()
			get_viewport().set_input_as_handled()
			return
		if swim_control.press(event):
			apply_player_input(actor.direction,true)
			get_viewport().set_input_as_handled()
			return
		if key == KEY_SPACE and event.pressed and is_instance_valid(utility_artifacts) and utility_artifacts.reality_stamp.flight_key(event):
			get_viewport().set_input_as_handled()
			return
		if key == KEY_SPACE and event.pressed and _can_use_scene_controls(actor.is_riding()) and _drag_id.is_empty():
			_landing_jump_until = -1
			apply_player_input(actor.direction, true)
			get_viewport().set_input_as_handled()
			return
		if key == KEY_SPACE and event.pressed and actor.motion.vertical_speed < 0.0 and _landing_controls_free():
			_landing_jump_until = Engine.get_physics_frames() + roundi(0.10 * Engine.physics_ticks_per_second)
			get_viewport().set_input_as_handled()
			return
		if key==KEY_HOME and event.pressed and _target.is_empty():
			return_to_luna()
		elif key == KEY_ESCAPE and event.pressed:
			if not _target.is_empty() or hud.surveying:
				close_target()
			elif hud.wheel_open or _pane_motion.dragging or not _drag_id.is_empty() or _tab_clock >= 0.0:
				_cancel_pointer_gesture()
				_tab_clock = -1.0
			elif hud.bag_open:
				hud.bag_open = false
				hud.slot_selected = -1
			else:
				_pause_meadows()
			get_viewport().set_input_as_handled()
		elif event.pressed and _target.is_empty() and not hud.surveying:
			if developer_demo and key == KEY_P and event.ctrl_pressed and event.shift_pressed and is_instance_valid(_fox_cel):
				# Alpha art check only. The visual state is owned by the fox;
				# later the Remote can call the same API without this shortcut.
				var next := &"glacier" if _fox_cel.coat_palette == &"original" else &"original"
				_fox_cel.set_coat_palette(next)
				get_viewport().set_input_as_handled()
			elif developer_demo and key == KEY_O and event.ctrl_pressed and event.shift_pressed and is_instance_valid(_turtle_cel) and not is_instance_valid(_turtle_paint_fx):
				var palettes: Array[StringName] = [&"original"]
				palettes.append_array(TurtleCoat.PALETTES.keys())
				var next_index := (palettes.find(_turtle_cel.coat_palette) + 1) % palettes.size()
				_turtle_cel.set_coat_palette(palettes[next_index])
				if is_instance_valid(_turtle_palette_panel):
					_turtle_palette_panel.show_preset(palettes[next_index])
				get_viewport().set_input_as_handled()
			elif key == KEY_R and event.ctrl_pressed and event.shift_pressed and _quick_turtle_paint():
				get_viewport().set_input_as_handled()
			elif key==Controls.MAP:
				if blind_passages.dark():
					get_viewport().set_input_as_handled()
					return
				fire.cancel_windup()
				# The map consumes pointer releases.
				_tab_clock = -1.0
				_cancel_pointer_gesture()
				hud.toggle_world_map()
				hud.map_visible=true
			elif key == Controls.BAG and _can_use_scene_controls(true):
				fire.cancel_windup()
				_cancel_bag_drag()
				hud.toggle_bag()
				get_viewport().set_input_as_handled()
			elif key == Controls.WHEEL:
				if hud.wheel_open:
					hud.toggle_tool_wheel()
				elif _can_use_scene_controls(true) and _drag_id.is_empty() and not hud.catalog_open:
					fire.cancel_windup()
					hud.toggle_tool_wheel()
				get_viewport().set_input_as_handled()
			elif key == Controls.CARRY:
				if hud.active_tool()=="gravity-gun" and tool_is_carried("gravity-gun") and not _selected_pocket():
					utility_artifacts.toggle_pull(_pointer_for_action())
				else:carry_interaction.interact(self)
				get_viewport().set_input_as_handled()
			elif key == Controls.RIDE and not event.ctrl_pressed and not event.meta_pressed and not event.alt_pressed:
				if not passenger_routes.board():_try_ride_interaction()
				get_viewport().set_input_as_handled()
			elif key == Controls.ITEM and not event.ctrl_pressed and not event.alt_pressed and not event.meta_pressed:
				# Select one context before acting (including flute holds);
				# a blind threshold or safety interaction must not be bypassed.
				_perform_interaction(_pointer_for_action(),event.shift_pressed)
				get_viewport().set_input_as_handled()
			elif key == Controls.RUN and not event.ctrl_pressed and not event.alt_pressed and not event.meta_pressed:
				if _can_use_scene_controls(true):_run_toggled=not _run_toggled
				get_viewport().set_input_as_handled()
			elif key == Controls.MAGIC and not event.ctrl_pressed and not event.alt_pressed and not event.meta_pressed:
				_magic_shift=magic.selected>=0 and _casting_allowed()
				if _magic_shift:click_walk.cancel()
			elif key == Controls.HACK and not event.ctrl_pressed and not event.alt_pressed and not event.meta_pressed:
				_hack_at(_pointer_for_action())
				get_viewport().set_input_as_handled()
			elif key == Controls.TOOL:
				if _magic_mode():_begin_magic_gesture(_pointer_for_action(),2)
				get_viewport().set_input_as_handled()
			elif key in [KEY_ENTER, KEY_KP_ENTER] and not _selected_pocket():
				if _open_active_tool_interface():
					get_viewport().set_input_as_handled()
			elif key in [KEY_1,KEY_2,KEY_3,KEY_4]:
				_select_spell_slot(int(key)-int(KEY_1))
	elif event is InputEventMouseButton and _target.is_empty():
		if event.button_index == MOUSE_BUTTON_RIGHT or (event.button_index == MOUSE_BUTTON_LEFT and event.ctrl_pressed and hud.active_tool()=="portal-gun" and hud.hit(event.position).is_empty() and _drag_id.is_empty()):
			if event.pressed and _portal_mouse_mode():
				utility_artifacts.place_portal(event.position,1)
				get_viewport().set_input_as_handled()
			elif event.pressed and event.button_index==MOUSE_BUTTON_RIGHT and comic_nudge.begin(self,event.position):
				get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed and _magic_shift and hud.active_tool()=="wand" and hud.hit(event.position).is_empty() and not hud.bag_open and _drag_id.is_empty():
				_begin_magic_gesture(event.position,1)
				get_viewport().set_input_as_handled()
				return
			# The active drink owns a deliberate free-world click; its
			# inventory slot and context button still own normal UI input.
			if event.pressed and _begin_world_potion_click(event):
				get_viewport().set_input_as_handled()
				return
			if _handle_bag_drag_button(event):
				get_viewport().set_input_as_handled()
				return
			if event.pressed and _begin_prism_drag(event.position):
				get_viewport().set_input_as_handled()
				return
			var previous_spell := magic.selected
			if (hud.mouse_down(event.position) if event.pressed else hud.mouse_up(event.position)):
				if event.pressed and (hud.map_large or hud.wheel_open or magic.selected != previous_spell):
					fire.cancel_windup()
				get_viewport().set_input_as_handled()
			elif event.pressed and _portal_mouse_mode():
				utility_artifacts.place_portal(event.position,0)
				get_viewport().set_input_as_handled()
			elif event.pressed and _magic_shift and hud.active_tool()=="wand":
				_begin_magic_gesture(event.position,1)
				get_viewport().set_input_as_handled()
			elif event.pressed and _try_world_tool_primary(event.position):
				get_viewport().set_input_as_handled()
			elif event.pressed and _try_world_click_hack(event.position):
				get_viewport().set_input_as_handled()
			elif event.pressed and _start_mouse_self_hold(event.position,repeat_ground):
				get_viewport().set_input_as_handled()
			elif event.pressed and _try_click_move(event.position,repeat_ground):
				get_viewport().set_input_as_handled()


# Mouse wheel and native two-finger pan share contextual ownership, but
# only deliberate discrete wheel ticks select spells. Pan inertia cannot
# accidentally change the spell while aiming on a Mac trackpad.
func _route_context_scroll(event:InputEvent)->bool:
	var wheel:bool=event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]
	var pan:bool=event is InputEventPanGesture
	if not wheel and not pan:return false
	if not _target.is_empty():return false # The actual editor owns its sliders.
	if wheel and not event.pressed:return true
	if hud.bag_open or hud.wheel_open or hud.surveying or not _drag_id.is_empty() or _pane_motion.dragging or _selected_pocket():return true
	if not hud.hit(event.position).is_empty():return true
	if pan and absf(event.delta.y)<=absf(event.delta.x):return true
	var steps:float=-event.delta.y*.45 if pan else (1. if event.button_index==MOUSE_BUTTON_WHEEL_UP else -1.)*(event.factor if event.factor>0. else 1.)
	if is_instance_valid(utility_artifacts) and utility_artifacts.portals.adjust_aim(event.position,steps):return true
	if _zoom_prism(steps):return true
	if wheel:_select_spell_slot(magic.cycle_slot(-1 if steps>0. else 1))
	return true


func _pointer_for_action() -> Vector2:
	return _aim_pointer if _aim_pointer.is_finite() else get_viewport().get_mouse_position()


func _selected_pocket() -> bool:
	var slot: int = hud.slot_selected
	return slot >= 0 and slot < hud.items.size() and slot < backpack.items.size() and not backpack.items[slot].is_empty()


# Choose an interaction before performing it. A rejected action never
# falls through to a different tool, a meal, a doorway or a movement command.
func _aim_near(screen:Vector2,point:Vector2,height:float)->bool:
	if not screen.is_finite() or not hud.hit(screen).is_empty():return false
	var projected:=get_viewport().get_canvas_transform()*(point-Vector2(0,height+24.0))
	return screen.distance_to(projected)<65.0*cam.zoom.x


# Pointed ordinary animals are chosen from the actual rendered silhouette.
# No wand permissions are required for an ordinary physical interaction.
func _context_creature_at(screen:Vector2)->EntityBody:
	if not screen.is_finite() or not get_viewport_rect().has_point(screen) or not hud.hit(screen).is_empty() or not observer.luna_eyes_open:return null
	var candidates:Array[Dictionary]=[]
	var closest:EntityBody
	var best:=INF
	for id:String in entities.list_ids():
		var b:=entities.get_entity(id) as EntityBody
		if not _hack_body_visible(b) or b.location_id!=actor.location_id or actor.position.distance_to(b.position)>80.:continue
		if not supports_pocket_fauna(b.record.category) and not b.record.has_role("CREATURE"):continue
		var art:=_visual_for_target(id)
		if not is_instance_valid(art) or not art.is_visible_in_tree() or art.texture==null:continue
		var rect:=art.get_global_transform_with_canvas()*preload("res://alpha2d/scripts/meadows/meadow_ability_sockets.gd").visible_bounds(art)
		if not rect.has_point(screen):continue
		candidates.append({"body":b,"art":art})
		var distance:=screen.distance_squared_to(rect.get_center())
		if distance<best:
			best=distance
			closest=b
	if candidates.size()<2:return closest
	var painted:=_frontmost_painted_body(candidates,screen)
	return painted if is_instance_valid(painted) else closest

func _context_attachment_pointed(screen:Vector2)->String:
	if not screen.is_finite() or not hud.hit(screen).is_empty() or not observer.luna_eyes_open or _magic_mode():return ""
	var body:EntityBody=actor._carrier if actor.is_riding() else (actor._rider if actor.has_passenger() and actor._rider.is_carried_by(actor) else null)
	if not is_instance_valid(body):return ""
	var art:=_visual_for_target(body.entity_id)
	if not is_instance_valid(art) or not art.is_visible_in_tree() or art.texture==null:return ""
	var rect:=art.get_global_transform_with_canvas()*preload("res://alpha2d/scripts/meadows/meadow_ability_sockets.gd").visible_bounds(art)
	if not rect.has_point(screen):return ""
	return "DISMOUNT" if actor.is_riding() else "HAND_DROP"

func _context_animal_action(screen:Vector2)->String:
	if _magic_mode() or hud.bag_open or not hud.hit(screen).is_empty():return ""
	if actor.is_riding():return "DISMOUNT"
	if actor.has_passenger() and actor._rider.is_carried_by(actor):return "HAND_DROP"
	var b:=_context_creature_at(screen)
	if not is_instance_valid(b) or actor.is_attached() or actor.has_passenger():return ""
	# A deliberately controlled mirror body is not an animal. Use the
	# exact pointed observer, not the nearest arbitrary eligible copy.
	if is_instance_valid(duplication_lake) and duplication_lake.hero_art.has(b.entity_id):
		return "LAKE_BODY" if duplication_lake.can_interact_body(b) else "ANIMAL_BLOCKED"
	# A truly attacking animal is a defensive interaction, not a saddle
	# or a cuddle. Merely chasing, wandering, or being hostile in data
	# does not select a strike; the optional RMB gesture remains available.
	if b is Fauna and b.is_pursuing(actor.entity_id) and b.brain.last_resolved_mode=="ATTACK" and b.can_attack_target(actor) and comic_nudge.available(self):
		return "DEFEND"
	if b._can_act() and b._allows_ride() and b._can_attach(actor,false) and absf(b.motion.elevation+b._attachment_height(false)-actor.motion.elevation)<=actor.BOARD_HEIGHT:
		return "RIDE_TARGET"
	if b._allows_pickup() and b.motion.grounded and b.position.distance_to(actor.position)<=actor.BOARD_RADIUS and actor._can_attach(b,true):
		return "HAND_PICK"
	# A deliberately aimed but incompatible animal is not a self-hack or
	# an unintended interaction with scenery behind it.
	return "ANIMAL_BLOCKED"

func _open_active_tool_interface()->bool:
	if _selected_pocket() or not is_instance_valid(utility_artifacts):return false
	match hud.active_tool():
		"remote":return remote.open_spawn()
		"laptop":return notebook.open_home()
		"tamagotchi-care":return utility_artifacts.open_tamagotchi()
		"hourglass":return utility_artifacts.open_hourglass()
		"bestiary":return utility_artifacts.open_field_guide()
		"catalog":return utility_artifacts.open_catalog()
		"mia-lab":return utility_artifacts.open_lab()
		"stamp":return utility_artifacts.open_stamp()
		"wand":return _toggle_tool_window()
	return false

func _interaction_context(screen:Vector2)->String:
	var tool:String=hud.active_tool()
	var held:=tool_is_carried(tool)
	if module_runtime.hug.release_candidate(actor,screen):return "RELEASE_HUG"
	if module_runtime.grip.shake_candidate(actor,screen):return "SHAKE_GRIP"
	if _selected_pocket():return "POCKET"
	if not montage_seams.candidate(screen).is_empty():return "MONTAGE_SEAM"
	var station:=passenger_routes.station()
	if not station.is_empty() and (tool=="wand" or _aim_near(screen,station.station_point,station.station_height)):return "PASSENGER_RIDE"
	# A blind door is the physical interaction in reach even if another
	# tool is equipped; a cursor cannot intentionally aim in total darkness.
	if not actor.is_attached() and not actor.has_passenger():
		var blind_gate:=_authored_gate_candidate() if not blind_passages.definitions.is_empty() else {}
		if not blind_gate.is_empty() and blind_passages.owns_door(blind_gate.door):return "GATE"
	if (actor.record.category!="player" or (tool=="stamp" and not actor.temporary_ability.is_empty())) and not module_runtime.directed.active_id(actor).is_empty():return "ABILITY"
	# A selected, usable flute owns ordinary held E even over incidental
	# pointed creatures. The physical exceptions above retain precedence.
	if tool=="flute" and is_instance_valid(flute) and flute.available():return "FLUTE"
	var pointed:=screen.is_finite() and get_viewport_rect().has_point(screen) and hud.hit(screen).is_empty()
	# One deliberate E command owns the orange portal; hover its equipped
	# icon and E clears the pair. RMB/Ctrl+LMB/X remain optional shortcuts.
	if _portal_mouse_mode():
		if hud.hit(screen)=="WAND_SLOT":return "PORTAL_CLEAR"
		if pointed:
			# E at an actual threshold is still ordinary physical
			# interaction, not a second portal fired at a stale cursor.
			# Away from the threshold (or aiming elsewhere near it),
			# E remains the orange shot; RMB is always its manual alias.
			var physical_gate:=_authored_gate_candidate()
			if not physical_gate.is_empty() and (actor.position.distance_to(physical_gate.point)<=18. or _aim_near(screen,physical_gate.point,physical_gate.height)):
				return "GATE"
			if is_instance_valid(duplication_lake):
				var lake_action:=duplication_lake.interaction_candidate()
				if lake_action in ["ENTER_LAKE","EXIT_LAKE"]:
					var lake_gate:=spatial.gate_near(actor.location_id,actor.position,85.,actor.motion.elevation)
					if not lake_gate.is_empty() and (actor.position.distance_to(lake_gate.point)<=18. or _aim_near(screen,lake_gate.point,lake_gate.height)):
						return "LAKE"
			return "PORTAL_ORANGE"
	var menu_tool:bool=held and tool in ["remote","laptop","tamagotchi-care","bestiary","catalog","mia-lab","stamp","hourglass","wand"]
	if menu_tool and hud.hit(screen)=="WAND_SLOT":return "TOOL_MENU"
	# Explicit self-contained tool action when one is equipped. Local
	# thresholds remain accessible with the neutral wand, or by aiming at
	# their physical location; E over a tool icon explicitly uses that tool.
	var direct: String = {"compass":"COMPASS","camera":"CAMERA","time-button":"TIME","flute":"FLUTE","luna-door":"DOOR_PLACE"}.get(tool,"") if held else ""
	if not direct.is_empty() and hud.hit(screen)=="WAND_SLOT":return direct
	if (actor.is_attached() or actor.has_passenger()) and not _attached_gate_candidate().is_empty():return "GATE"
	if pointed and (_ground_wand_hit(screen) or (not _showcase_tool_at(screen).is_empty() and _showcase_tool_at(screen)!=LunaDoor.ID)):
		return "PICK_TOOL"
	# Deliberately aimed compatible tools outrank incidental nearby scenery.
	if pointed and held:
		if tool in ["scanner","stamp","remote","laptop"] and is_instance_valid(_preview_body(screen)):return "TARGET_TOOL"
		if tool=="stamp" and utility_artifacts.reality_stamp.self_target_at(screen):return "SELF_HOLD"
		if tool=="tamagotchi" and is_instance_valid(utility_artifacts.capsule.aim(screen)):return "CAPSULE"
	# Directly pointed visible door outranks a nearby but unpointed rift.
	if pointed and is_instance_valid(luna_door):
		if luna_door.addresses.owns_near() and not luna_door.addresses.target_at(screen).is_empty():return "ADDRESS"
		if luna_door.near_home() and _showcase_tool_at(screen)==LunaDoor.ID:return "DOOR_ENTER"
	if pointed and not dialogue.candidate(screen).is_empty():return "DIALOGUE"
	if pointed:
		var attachment:=_context_attachment_pointed(screen)
		if not attachment.is_empty():return attachment
	# Aimed neutral hand interactions outrank incidental scenery. Keep
	# gates with attached passengers and explicit active tools above them.
	if pointed and (tool=="wand" or tool.is_empty() or not held):
		var animal:=_context_animal_action(screen)
		if animal in ["RIDE_TARGET","HAND_PICK","ANIMAL_BLOCKED","DEFEND","LAKE_BODY"]:return animal
	# A physical threshold, never a successful side effect, selects context.
	if is_instance_valid(ancient_console) and ancient_console.reachable():
		if direct.is_empty() or _aim_near(screen,ancient_console.points[actor.location_id],ancient_console.heights[actor.location_id]):return "CONSOLE"
	if is_instance_valid(luna_door) and luna_door.addresses.owns_near():
		if direct.is_empty() or not luna_door.addresses.target_at(screen).is_empty():return "ADDRESS"
	var dip:Dictionary=rift.head_dip_candidate()
	if not dip.is_empty():
		if direct.is_empty() or dip.get("busy",false) or _aim_near(screen,rift.geometry[dip.id].point,actor.motion.elevation):return "RIFT"
	var gate:=_authored_gate_candidate()
	if not gate.is_empty() and (direct.is_empty() or _aim_near(screen,gate.point,gate.height)):return "GATE"
	if is_instance_valid(duplication_lake):
		var lake:=duplication_lake.interaction_candidate()
		var lake_gate:Dictionary=spatial.gate_near(actor.location_id,actor.position,85.,actor.motion.elevation)
		if not lake.is_empty() and (direct.is_empty() or (not lake_gate.is_empty() and _aim_near(screen,lake_gate.point,lake_gate.height))):return "LAKE"
	if is_instance_valid(luna_door) and luna_door.near_home():
		if direct.is_empty() or not luna_door.addresses.target_at(screen).is_empty() or _showcase_tool_at(screen)==LunaDoor.ID:return "DOOR_ENTER"
	if not direct.is_empty():return direct
	if pointed and (tool=="wand" or tool.is_empty() or not held):
		var animal:=_context_animal_action(screen)
		if animal in ["DISMOUNT","HAND_DROP"]:return animal
	if held:
		match tool:
			"remote":return "REMOTE_FREE"
			"scanner","laptop":return "TARGET_TOOL"
			"stamp":return "SELF_HOLD" if not is_instance_valid(_preview_body(screen)) else "TARGET_TOOL"
			"tamagotchi":return "CAPSULE"
			"luna-door":return "DOOR_PLACE"
			"flute":return "FLUTE"
			"tamagotchi-care","bestiary","catalog","mia-lab","hourglass":return "TOOL_MENU"
			"compass":return "COMPASS"
			"camera":return "CAMERA"
			"time-button":return "TIME"
	if not module_runtime.directed.active_id(actor).is_empty():return "ABILITY"
	if pointed:
		var body:=_body_at_screen(screen)
		if is_instance_valid(body) and not supports_pocket_fauna(body.record.category):return "PICK_ITEM"
	if held and tool=="wand":return "SELF_HOLD"
	return ""


func _perform_interaction(screen:Vector2,together:=false)->bool:
	if not is_instance_valid(actor) or not _drag_id.is_empty() or hud.catalog_open or _pane_motion.dragging:return false
	var tool:String=hud.active_tool()
	var allow_air:=tool=="compass" or (tool=="time-button" and utility_artifacts.time_direction=="REWIND")
	if not _can_use_scene_controls(allow_air) and not actor.is_attached() and not actor.has_passenger():return false
	match _interaction_context(screen):
		"POCKET":
			if is_instance_valid(reflected_cast) and reflected_cast.begin_potion_hold():return true
			return _apply_active(screen,true)
		"ABILITY":return module_runtime.directed.request_player(screen)
		"TOOL_MENU":return _open_active_tool_interface()
		"PORTAL_ORANGE":return utility_artifacts.place_portal(screen,1)
		"PORTAL_CLEAR":return utility_artifacts.clear_portals()
		"RIDE_TARGET":
			var target:=_context_creature_at(screen)
			return is_instance_valid(target) and _try_ride_interaction(target)
		"DISMOUNT":return _try_ride_interaction()
		"HAND_DROP":return carry_interaction.interact(self)
		"HAND_PICK":
			var target:=_context_creature_at(screen)
			if not is_instance_valid(target):return false
			moon.show_pose(Vector2.ZERO,0.,false,actor.motion.elevation,target.position-actor.position)
			return carry_interaction.interact(self,target)
		"DEFEND":return comic_nudge.begin(self,screen)
		"ANIMAL_BLOCKED":return false
		"SHAKE_GRIP":return module_runtime.grip.shake_target(actor)
		"RELEASE_HUG":return module_runtime.hug.let_go(actor)
		"DIALOGUE":return dialogue.begin(dialogue.candidate(screen))
		"PICK_TOOL":return _pick_pointed_tool(screen)
		"PICK_ITEM":
			var body:=_body_at_screen(screen)
			if not is_instance_valid(body) or not _bag_body_reachable(body):return false
			for i in backpack.items.size():
				if backpack.items[i].is_empty() and backpack.slot_solid(i):return _store_pocket_body(body,i)
			return false
		"TARGET_TOOL":return _apply_targeted_tool(screen)
		"CAPSULE":return utility_artifacts.capsule.use(screen)
		"CONSOLE":return ancient_console.try_open()
		"ADDRESS":return luna_door.addresses.use(luna_door.addresses.nearest())
		"RIFT":return rift.interact_head_dip()
		"GATE":return _use_authored_spatial_gate()
		"PASSENGER_RIDE":return passenger_routes.board()
		"MONTAGE_SEAM":return montage_seams.begin(screen)
		"LAKE_BODY":
			var target:=_context_creature_at(screen)
			return duplication_lake.can_interact_body(target) and duplication_lake.select_body(target.entity_id,together)
		"LAKE":return duplication_lake.interact(together)
		"DOOR_ENTER":return luna_door.enter()
		"DOOR_PLACE":return luna_door.place_from_cursor(screen)
		"FLUTE":return flute.begin_interaction()
		"COMPASS":return utility_artifacts.cycle_compass()
		"CAMERA":return utility_artifacts.toggle_camera()
		"TIME":return utility_artifacts.press_time_button()
		"SELF_HOLD":return _start_self_hold(screen)
		"REMOTE_FREE":return is_instance_valid(remote) and remote._free_aim(screen) and remote.randomize_target(actor)
	return false


func _apply_targeted_tool(point:Vector2)->bool:
	var body:=_preview_body(point)
	if not is_instance_valid(body):return false
	match hud.active_tool():
		"scanner":return utility_artifacts.open_scanner(body)
		"stamp":
			var applied:=utility_artifacts.reality_stamp.apply(body)
			if applied:show_tool_use_pose("stamp")
			return applied
		"remote":return remote.open_target(point)
		"laptop":return notebook.open_host(point)
	return false


func _hack_at(point:Vector2)->bool:
	if hud.active_tool()!="wand" or not projection.carried or _selected_pocket() or not _can_use_scene_controls():return false
	# UI consumes a deliberate hack hit even when its permissions refuse it;
	# the attack must never fall through to a creature behind a HUD element.
	var hud_id:=hud.hit(point) if point.is_finite() else ""
	if not hud_id.is_empty():
		return _open_time_target("CLOCK",point) if hud_id=="CLOCK" else _open_hud_target(point,hud_id,_hud_contact_at(point)==hud_id)
	# Every existing reachable world target keeps its independent checks.
	var ground_tool:=_showcase_tool_at(point)
	var time_targets:Dictionary={"hourglass":"HOURGLASS","time-button":"TIME_BUTTON","gravity-gun":"GRAVITY_GUN","compass":"GRAVITY_COMPASS","camera":"CAMERA"}
	if time_targets.has(ground_tool):
		return _open_time_target(time_targets[ground_tool],point)
	if is_instance_valid(luna_door):
		var id:=luna_door.addresses.target_at(point)
		if not id.is_empty():return _open_address_target(id,point)
	if is_instance_valid(duplication_lake) and not duplication_lake.other_at(point).is_empty():
		return duplication_lake.start_other_hold(point)
	if _open_meta_target(point):return true
	return _open_ordinary_item(point)


func _spell_world_pointer(screen:Vector2)->Vector2:
	if not screen.is_finite() or not get_viewport_rect().has_point(screen) or not hud.hit(screen).is_empty():
		return luna_screen()+moon.locomotion_heading()*90.0
	return screen

func _use_equipped_tool(screen: Vector2) -> bool:
	# Shift with click or Q is the wand's cast. Remote's quick secondary color
	# action is routed by its own controller, never a fallback after a cast.
	if hud.active_tool()!="wand" or not projection.carried or _selected_pocket() or not _can_use_scene_controls(true) or not _drag_id.is_empty():return false
	if magic.selected in [SpatialWand.PHANTOM,SpatialWand.SUPERNOVA]:return request_cast_at(luna_screen())
	return request_cast_at(_spell_world_pointer(screen))


func _pause_meadows() -> void:
	clear_tool_use_pose()
	comic_nudge.cancel()
	_end_magic_gesture(true)
	_magic_shift=false
	_mouse_hack_hold=false
	if wand_projection.phantom_active():wand_projection.end_phantom()
	_release_eye_hold()
	_landing_jump_until = -1
	swim_control.clear()
	bridge_hesitation.cancel()
	if player_life.active():return
	if is_instance_valid(reflected_cast):reflected_cast.cancel_hold()
	if not is_instance_valid(_pause_menu) or get_tree().paused:
		return
	_clear_target_preview()
	fire.cancel_windup()
	_cancel_pointer_gesture()
	_tab_clock = -1.0
	if is_instance_valid(utility_artifacts):
		utility_artifacts.capsule.cancel_throw()
		utility_artifacts.cancel_pull()
	apply_player_input(Vector2.ZERO)
	get_tree().paused = true
	_pause_menu.open_pause()


func _open_death_menu()->void:
	if wand_projection.phantom_active():wand_projection.end_phantom()
	_release_eye_hold()
	get_tree().paused=true
	_pause_menu.open_death(MeadowProfile.has_save(profile_path))

func _resume_meadows() -> void:
	if player_life.active() or not _pause_menu.visible:
		return
	_pause_menu.hide()
	get_tree().paused = false


func _exit_meadows() -> void:
	if player_life.active():get_tree().paused=false
	else:_resume_meadows()
	get_tree().change_scene_to_file.call_deferred("res://alpha2d/scenes/meadows/alpha_title.tscn")


func _try_ride_interaction(target:EntityBody=null,remaining:=0.85)->bool:
	if module_runtime.hug.involved(actor):return false
	if not _can_use_scene_controls(true) or not _drag_id.is_empty() or hud.catalog_open or actor.stowed or actor.ghost_phased or actor.vortex_captured or actor.sink_remaining>0. or Knockdown.active(actor):return false
	if actor.is_riding():
		if target!=null:return false
		if actor.try_dismount():
			swim_control.clear()
			_attachment_progress=1.
			return true
		return false
	if actor.has_passenger() or actor.is_attached() or (not actor.motion.grounded and SwimControl.basin_for(actor)==null):return false
	var candidates:Array[EntityBody]=[]
	for id:String in entities.list_ids():
		var mount:=entities.get_entity(id) as EntityBody
		if not _hack_body_visible(mount) or mount.location_id!=actor.location_id or not mount._allows_ride() or not mount._can_act() or Knockdown.active(mount):continue
		if mount.ghost_phased or mount.vortex_captured or mount.sink_remaining>0. or mount.has_meta(&"temporal_discrete"):continue
		if not mount.motion.grounded and SwimControl.basin_for(mount)==null:continue
		var gap:=mount.position-actor.position
		if target!=null and mount!=target:continue
		if gap.length()>80.0 or not mount._can_attach(actor,false):continue
		# The automatic same-height approach cannot make an unreachable
		# saddle reachable. Match the actual boarding reach before walking.
		if absf(mount.motion.elevation+mount._attachment_height(false)-actor.motion.elevation)>actor.BOARD_HEIGHT:continue
		candidates.append(mount)
	candidates.sort_custom(func(a,b):return actor.position.distance_squared_to(a.position)<actor.position.distance_squared_to(b.position))
	for mount in candidates:
		if actor.position.distance_to(mount.position)>actor.BOARD_RADIUS:
			if actor.motion.grounded and _click_walk_allowed() and click_walk.approach(actor,mount,remaining):return true
			continue
		var start:=actor.position-mount.position-Vector2(0.,actor.motion.elevation)
		if not mount.try_board(actor):continue
		click_walk.cancel()
		_attachment_start=start
		_attachment_progress=0.
		fire.cancel_windup()
		volume_drive.release(mount)
		return true
	return false

func _select_spell_slot(slot: int) -> bool:
	if active_character_key()!="LUNA" or not actor.accepts_player_input() or not projection.carried or hud.active_tool() != "wand" \
		or hud.surveying or hud.map_large or hud.wheel_open or not pause_world.mode.is_empty():
		return false
	var previous := magic.selected
	hud.slot_selected = -1
	if not magic.select(slot):
		return false
	if magic.selected != previous:
		fire.cancel_windup()
	return true


func luna_screen() -> Vector2:
	return get_viewport().get_canvas_transform() * actor.position

func maple_screen() -> Vector2:
	return get_viewport().get_canvas_transform() * TREE_FOOT

func world_hit(point: Vector2) -> String:
	if not is_instance_valid(actor):return ""
	var foot:=luna_screen()
	var projected:=Rect2(foot+Vector2(-63,-254),Vector2(126,256))
	if active_character_key()!="LUNA" and is_instance_valid(moon._sprite) and moon._sprite.is_visible_in_tree():
		projected=moon._sprite.get_global_transform_with_canvas()*preload("res://alpha2d/scripts/meadows/meadow_ability_sockets.gd").visible_bounds(moon._sprite)
	for id: String in entities.list_ids():
		var body := entities.get_entity(id) as EntityBody
		if body == actor or body.stowed or not body.visible: continue
		if body.has_meta(&"antimemetic_physical") and (not is_instance_valid(utility_artifacts) or not utility_artifacts.antimemetic.can_perceive(body)):continue
		var art := _visual_for_target(id)
		if is_instance_valid(art) and (art.get_global_transform_with_canvas()*art.get_rect()).has_point(point):
			return id
	if not actor.stowed and projected.has_point(point):return "LUNA"
	var rel:=point-maple_screen()
	if is_instance_valid(tree_visual) and Rect2(-125,-302,250,310).has_point(rel):return "MEADOW_MAPLE"
	return ""

func ability_owner() -> EntityBody:
	return entities.get_entity(ENTITY_ID) as EntityBody

func vitals() -> Array:
	return [actor.get_parameter("health"),mana,stamina]
func max_vitals() -> Array:
	return [actor.get_parameter("max_health"),RESOURCE_MAX,RESOURCE_MAX]
func minute_of_day() -> int:
	return world_clock.minute_of_day()
# Presentation shares this single saved key; the physical traveler, item
# ownership and progression remain LUNA, never a cloned named NPC.
func active_character_key() -> String:
	return player_profile.active

func profile_key_permitted(key:Variant)->bool:
	return player_profile.permitted(key,qa_profile_enabled or profile_hacking_enabled)

func _profile_editor_allowed()->bool:
	return qa_profile_enabled or (profile_hacking_enabled and _profile_contact_lease)

func restore_player_profile_key(key:String,validated_snapshot:=false)->bool:
	# A validated world restore is distinct from a live gameplay edit.
	# Non-Luna keys cannot be requested through an ordinary unrelated click.
	if key!="LUNA" and not validated_snapshot and not _profile_editor_allowed():return false
	if not profile_key_permitted(key) or not moon.configure_profile(key):return false
	if not player_profile.set_active(key,qa_profile_enabled or profile_hacking_enabled):return false
	moon._sprite.modulate=_luna_tint
	if is_instance_valid(hud):hud.refresh_player_profile(key)
	return true

func _profile_commit_reachable()->bool:
	return _profile_editor_allowed() and _hud_portrait_reachable() and (qa_profile_enabled or (_profile_contact_lease and _hud_contact_rect_reachable("PORTRAIT")))

func _commit_profile_choice(key:Variant)->bool:
	if not profile_key_permitted(key) or _target!="PORTRAIT" or pause_world.mode!=Pause.EDITOR or not can_pick_advanced() or not _profile_commit_reachable():return false
	fire.cancel_windup()
	_end_magic_gesture(true)
	_magic_shift=false
	return restore_player_profile_key(key)

func map_points() -> Dictionary:
	var marks: Dictionary={}
	if not is_instance_valid(actor):return marks
	var location:=_entity_location(actor.position)
	# Old meadow landmark knowledge never leaks into the separate lake.
	for id in _known_map_points:
		var p: Variant=_known_map_points[id]
		if p is Vector2 and _entity_location(p)==location:marks[id]=p
	# One marker per registered visible physical creature, local to the
	# selected observer's room. The selected body has its own HUD sprite.
	for id in entities.list_ids():
		var body: EntityBody=entities.get_entity(id)
		if not is_instance_valid(body) or body==actor or body.stowed or body.get_world_location_id()!=location or not body.is_visible_in_tree() or not body.get_parameter("alive"):continue
		var kind: String=body.record.category
		if kind not in ["player","fox","turtle","emot","cat","slime"]:continue
		if kind=="emot" and (not is_instance_valid(utility_artifacts) or not utility_artifacts.antimemetic.can_perceive(body)):continue
		# Retain the established turtle fixture marker for old callers.
		var key: String="turtle" if body==_turtle else id
		marks[key]={"kind":kind,"position":body.position}
	return marks

func _picked_target(id: String) -> void:
	if id.is_empty():id=world_hit(get_viewport().get_mouse_position())
	open_target(id)

func set_hack_backdrop(active: bool, hacking := true) -> void:
	if active:
		if is_instance_valid(reflected_cast):reflected_cast.cancel_hold()
		_clear_target_preview()
		_fx_time = 0.0
		_fx.material.set_shader_parameter(&"elapsed",0.0)
		# Proto-Luna's wand is the only tool that corrupts the world's signal.
		_hack_tv = hacking and (hud.active_tool()=="wand" or not _hud_tool_lease.is_empty())
		_fx.material.set_shader_parameter(&"hacking",_hack_tv)
		_fx.material.set_shader_parameter(&"strength",HACK_TV_STRENGTH if _hack_tv else 0.58)
	_fx.visible = active
	if not active and is_instance_valid(_edit_size_outline):
		_edit_size_outline.hide()


func open_target(id: String) -> bool:
	if not hud.surveying or not can_pick_advanced() or not _target.is_empty():return false
	var spec:=target_schema(id)
	if Editor.editable_tabs(spec.get("tabs",{})).is_empty():return false
	if not pause_world.begin(Pause.EDITOR,layer,actor):return false
	fire.cancel_windup()
	hud.surveying=false
	hud.target=""
	_ordinary_target = id != "LUNA" and is_instance_valid(entities.get_entity(id))
	_target=id
	_hud_contact_previews.clear()
	set_hack_backdrop(true)
	_open_window(id,spec,hud.screen(hud.anchor_for(id)))
	return true

func _visual_for_target(id: String,known_body:EntityBody=null) -> Sprite2D:
	if is_instance_valid(luna_door) and (id==luna_door.addresses.ROOT or id.begins_with(luna_door.addresses.PREFIX)):
		return luna_door.addresses.visual_for(id)
	if id=="LUNA" and _target=="LUNA" and not _ordinary_target:return moon._sprite
	if id=="HOURGLASS" and _showcase_ground.has("hourglass"):return _showcase_ground["hourglass"]["icon"]
	if id=="TIME_BUTTON" and _showcase_ground.has("time-button"):return _showcase_ground["time-button"]["icon"]
	if id=="GRAVITY_GUN" and _showcase_ground.has("gravity-gun"):return _showcase_ground["gravity-gun"]["icon"]
	if id=="GRAVITY_COMPASS" and _showcase_ground.has("compass"):return _showcase_ground["compass"]["icon"]
	if id=="CAMERA" and _showcase_ground.has("camera"):return _showcase_ground["camera"]["icon"]
	if is_instance_valid(duplication_lake):
		var actual := duplication_lake.visual_for(id)
		if is_instance_valid(actual): return actual
	match id:
		"LUNA","PORTRAIT": return moon._sprite if not actor.stowed else null
		"MEADOW_MAPLE": return tree_visual
		FOX_ID: return _fox_cel
		TURTLE_ID: return _turtle_cel
	var body:EntityBody=known_body if is_instance_valid(known_body) and known_body.entity_id==id else entities.get_entity(id) as EntityBody
	if is_instance_valid(body):
		if body.has_meta(&"named_hero_visual"):
			return body.get_meta(&"named_hero_visual")._sprite
		if body.has_meta(&"antimemetic_art"):
			return body.get_meta(&"antimemetic_art") as Sprite2D
		if body.has_meta(&"loose_art"):
			return body.get_meta(&"loose_art") as Sprite2D
		for child in body.get_children():
			if child is FaunaSprite and child.texture != null and child.visible:
				return child
		for child in body.get_children():
			if child is Sprite2D and child.texture != null and child.visible:
				return child
	return null

func _selection_rect(id: String, center: Vector2, visual: Sprite2D) -> Rect2:
	if _hud_tool_editor_allowed(id):return hud.hack_contact_rect("WAND_SLOT")
	if bag_traveler.active() and id=="BACKPACK_SLOT_%d"%bag_traveler.active_slot:return bag_traveler.screen_cell()
	var contact_rect:Rect2=hud.hack_contact_rect(id)
	if contact_rect.has_area():return contact_rect
	if is_instance_valid(visual) and visual.texture != null:
		var frame := visual.get_rect()
		return visual.get_global_transform_with_canvas()*frame
	var viewport := get_viewport_rect().size
	var k := hud.vitals_scale(viewport)
	match id:
		"MINIMAP": return hud.map_rect()
		"CLOCK": return hud.clock_rect()
		"HEALTH","MANA","STAMINA": return Rect2(center-Vector2(155,15)*k,Vector2(310,30)*k)
		"PORTRAIT": return Rect2(center-Vector2(51,48)*k,Vector2(102,96)*k)
		"BACKPACK": return hud._bag_art.get_global_rect()
		"WAND_SLOT": return Rect2(center-Vector2(42,40)*k,Vector2(84,80)*k)
	return Rect2(center-Vector2(25,25)*k,Vector2(50,50)*k)

func _open_window(id: String, spec: Dictionary, near: Vector2, keep_cast_pose := false) -> void:
	# Frozen editor snapshots never inherit a spell pose from the previous tick.
	if moon.visual_state == "cast" and not keep_cast_pose:
		moon.show_pose(Vector2.ZERO,0.0,false,actor.motion.elevation)
	var visual := _visual_for_target(id)
	var rect := _selection_rect(id,near,null if id == "PORTRAIT" else visual)
	_editor_age = 0.0
	_size_draft = null
	_edit_size_ink_clock = 0.0
	var editor_spec := spec.duplicate()
	# HUD and artifact editors show their existing actual artwork. They are
	# not blank entity cards, and they cannot be copied/deleted as creatures.
	match id:
		"HEALTH","MANA","STAMINA":editor_spec["portrait"]=Hud.RESOURCE_ICONS[["HEALTH","MANA","STAMINA"].find(id)]
		"MINIMAP":editor_spec["portrait"]=hud.map_art()
		"PORTRAIT":editor_spec["portrait"]=hud._portrait
		"HOURGLASS","TIME_BUTTON","GRAVITY_GUN","GRAVITY_COMPASS","CAMERA":
			var tool:String=HUD_ARTIFACT_TARGETS.find_key(id)
			if not tool.is_empty():editor_spec["portrait"]=hud.showcase_tool_art(tool)
	if id.begins_with("BACKPACK_SLOT_"):editor_spec["portrait"]=hud._bag_art.texture
	if id.begins_with("ITEM_"):editor_spec["portrait"]=hud.pocket_art(id.trim_prefix("ITEM_"))
	var body := entities.get_entity(id) as EntityBody
	if _can_wand_fauna_action(body):
		editor_spec["can_copy"] = body.get_parameter("alive") and entities.count_live() < _entity_limit() \
			and not (_next_named_copy_id(body) if body is NamedHeroBody else _next_wand_fauna_copy_id()).is_empty()
		editor_spec["can_delete"] = true
	editor_spec["omit_empty_tabs"] = true
	editor_spec["comment_speaker"] = active_character_key().to_lower()
	editor.open_target(id,editor_spec,rect.get_center(),get_viewport_rect().size)
	editor.comment_avoid = _hack_window_avoid(id)
	editor.comment_avoid.append(rect.grow(8))
	editor.place_around(rect,get_viewport_rect().size,_hack_window_avoid(id))
	editor.modulate.a=0.0

func _hack_window_avoid(id: String) -> Array[Rect2]:
	if bag_traveler.active():return []
	var view := get_viewport_rect().size
	var k := hud.vitals_scale(view)
	var obstacles: Array[Rect2] = [
		Rect2(Vector2(0,0),Vector2(426,115)*hud.vital_block_scale()),
		Rect2(hud.screen(hud.bag_rect().position),hud.bag_rect().size*k).grow(4),
		Rect2(view-Vector2(278,155)*k,Vector2(278,155)*k),
		hud.map_rect().merge(hud.clock_rect()),
		hud.diary_rect().grow(4.0 * k),
	]
	if id != "LUNA" and is_instance_valid(moon._sprite):
		obstacles.append(_selection_rect("LUNA",luna_screen(),moon._sprite))
	if hud.bag_open:
		for i in hud.items.size():
			obstacles.append(hud.slot_visual_rect(i))
	return obstacles

func close_target() -> void:
	# Return the editor-owned wand pose to the registered hand immediately.
	# In particular Miya's follow-up uses this real hand before the next tick.
	var release_editor_cast:bool=_ordinary_target and is_instance_valid(moon) and moon.visual_state=="cast"
	_hud_tool_lease=""
	_profile_contact_lease=false
	_wand_glitch.clear()
	if is_instance_valid(reflected_cast):reflected_cast.clear_lease()
	var body := entities.get_entity(_target) as EntityBody
	if is_instance_valid(body) and _size_springs.has(body):
		_retarget_wand_size(body, float(body.get_parameter("size")))
	if is_instance_valid(_edit_size_outline):
		_edit_size_outline.hide()
	_clear_self_hold()
	_self_windup = -1.0
	_self_spec = {}
	_ordinary_target=false
	_tab_clock=-1.0
	_target=""
	hud.surveying=false
	hud.target=""
	editor.hide()
	set_hack_backdrop(false)
	pause_world.finish()
	if release_editor_cast and is_instance_valid(actor) and actor.motion.grounded:
		moon.show_pose(Vector2.ZERO,0.,false,actor.motion.elevation)

func target_schema(id: String) -> Dictionary:
	if not can_pick_advanced() and not _hud_tool_editor_allowed(id):return {}
	if is_instance_valid(luna_door) and (id==luna_door.addresses.ROOT or id.begins_with(luna_door.addresses.PREFIX)):
		return luna_door.addresses.spec(id)
	match id:
		"PLAYER_CURSOR":
			return _single("Курсор","Общее",{"id":"WINDOW_LIMIT","kind":"bool","value":window_limit})
		"GAME_FRAME":
			return _single("Рамка игры","Общее",{"id":"GAME_FRAME","kind":"bool","value":game_frame_solid})
		"LUNA","PORTRAIT":
			var tabs: Dictionary={}
			for field in SELF_FIELDS:
				if field == "control_source" or (field == "see_invisible" and id != "LUNA") or not actor.can_edit_parameter(field):continue
				var spec:=parameters.get_spec("player",field).duplicate()
				if spec.is_empty():continue
				spec["value"]=actor.get_parameter(field)
				_add_arcade_dial(spec,actor)
				if field == "size": spec["label"] = "SIZE"
				if field == "ai_enabled":
					spec["label"] = "AUTONOMY"
					spec["caption_ru"] = "НЕЗАВИСИМОСТЬ"
					spec["comment_key"] = "autonomy"
				var tab: String="Физика" if field in ["gravity_scale","speed","size"] else "Разум"
				if not tabs.has(tab):tabs[tab]=[]
				tabs[tab].append(spec)
				if field=="see_invisible":tabs[tab].append({"id":"see_invisible_CODE","kind":"hidden_code","code_for":"see_invisible","value":"SEE_INVISIBLE = "+("ON" if spec.value else "OFF")})
			if id=="PORTRAIT" and _profile_editor_allowed() and PlayerProfile.available(qa_profile_enabled or profile_hacking_enabled).size()>1:
				var choices:Array=[]
				for key:String in PlayerProfile.available(qa_profile_enabled or profile_hacking_enabled):choices.append({"name":PlayerProfile.NAMES[key],"value":key})
				tabs["Профиль"]=[{"id":"PROFILE","label":"PROFILE","caption_ru":"Профиль","kind":"enum","value":active_character_key(),"choices":choices}]
			return {"title":PlayerProfile.NAMES.get(active_character_key(),"Луна"),"tabs":tabs}
		"HEALTH":
			var spec:=parameters.get_spec("player","max_health").duplicate()
			spec["value"]=actor.get_parameter("max_health")
			return _single("Здоровье","Общее",spec)
		"MANA":return _single("Мана","Общее",_number("MANA",mana,0.0,RESOURCE_MAX))
		"STAMINA":return _single("Выносливость","Общее",_number("STAMINA",stamina,0.0,RESOURCE_MAX))
		"MINIMAP":return _single("Мини-карта","Карта",{"id":"ZOOM","kind":"int","min":0,"max":3,"step":1,"value":hud.zoom_steps})
		"CLOCK":return _single("Время суток","Время",{"id":"TIME","kind":"time","value":hud.clock_string()})
		"HOURGLASS":
			if not _artifact_edit_available("hourglass"):return {}
			return _single("Песочные часы","Время",{"id":"AFFECTS_LUNA","label":"AFFECTS_LUNA","caption_ru":"Влияет на Луну","kind":"bool","value":world_clock.affects_luna})
		"TIME_BUTTON":
			if not _artifact_edit_available("time-button"):return {}
			return _single("Кнопка времени","Время",{"id":"TIME_DIRECTION","label":"TIME_DIRECTION","caption_ru":"Направление времени","kind":"enum","value":utility_artifacts.time_direction,"choices":[{"name":"REWIND","value":"REWIND"},{"name":"FORWARD","value":"FORWARD"}]})
		"GRAVITY_GUN":
			if not _artifact_edit_available("gravity-gun"):return {}
			return _single("Гравипушка","Физика",{"id":"REVERSE_PULL_THRESHOLD","label":"REVERSE_PULL_THRESHOLD","caption_ru":"Порог обратной тяги","kind":"float","min":0.0,"max":10.0,"step":0.1,"value":utility_artifacts.reverse_pull_threshold})
		"GRAVITY_COMPASS":
			if not _artifact_edit_available("compass"):return {}
			var groups:Array=[]
			var captions:Dictionary={"AFFECTS_LUNA":"Влияет на Луну","AFFECTS_CREATURES":"Влияет на существ","AFFECTS_OBJECTS":"Влияет на предметы"}
			for key in utility_artifacts.GRAVITY_GROUPS:
				groups.append({"id":key,"label":key,"caption_ru":captions[key],"kind":"bool","value":utility_artifacts.gravity_groups[key]})
			return {"title":"Гравитационный компас","tabs":{"Физика":groups}}
		"CAMERA":
			if not _artifact_edit_available("camera"):return {}
			return {"title":"Камера","tabs":{"Камера":[
				{"id":"CAMERA_MODE","label":"CAMERA_MODE","caption_ru":"Режим камеры","kind":"enum","value":"LOCKED" if utility_artifacts.camera_locked else "FOLLOW","choices":[{"name":"FOLLOW","value":"FOLLOW"},{"name":"LOCKED","value":"LOCKED"}]},
				{"id":"FOLLOW_TARGET","label":"FOLLOW_TARGET","caption_ru":"Цель наблюдения","kind":"enum","value":utility_artifacts.camera_target,"choices":utility_artifacts.camera_choices()}]}}
		"BACKPACK":
			var capacity := _number("SLOT_CAPACITY",hud.items.size(),0,Hud.BAG_MAX)
			capacity["decimal"] = _bag_capacity
			return _single("Рюкзак","Ячейки",capacity)
		"WAND_SLOT":
			return _single("Инструмент","Палочка",_readonly("ACTIVE_TOOL",hud.active_tool()))
	if id.begins_with("SPELL_") and id.trim_prefix("SPELL_").is_valid_int():
		var slot:=int(id.trim_prefix("SPELL_"))
		if slot<0 or slot>=magic.slots.size() or magic.slots[slot]<0:return {}
		var i: int=magic.slots[slot]
		return _single(magic.catalogue()[i].name,"Заклинание",_readonly("POWER",magic.power(i)))
	if id.begins_with("BACKPACK_SLOT_") and id.trim_prefix("BACKPACK_SLOT_").is_valid_int():
		var slot:=int(id.trim_prefix("BACKPACK_SLOT_"))
		if slot<0 or slot>=hud.items.size() or not hud.items[slot].is_empty():return {}
		return {"title":"Ячейка","tabs":{"Ячейка":[_readonly("HEALTH",bag_traveler.slot_health(slot)),_number("MAX_HEALTH",bag_traveler.slot_max_health(slot),0,BagTraveler.MAX_HP)]}}
	if is_instance_valid(entities.get_entity(id)) and id != "LUNA":
		return _ordinary_item_spec(entities.get_entity(id) as EntityBody)
	if id.begins_with("ITEM_") and id.trim_prefix("ITEM_") in hud.items:
		var item:=id.trim_prefix("ITEM_")
		var rec: Variant=_consumables.get(item)
		if rec==null:return _single("Карта","Карта",_readonly("LOCATION",LevelID))
		var field:=parameters.get_spec(rec.category,"portions").duplicate()
		field["value"]=rec.get_parameter("portions")
		return _single(str(ITEM_NAMES.get(item,rec.display_name)),"Расходник",field)
	return {}

func _single(title:String,tab:String,field:Dictionary)->Dictionary:
	return {"title":title,"tabs":{tab:[field]}}
func _number(id:String,value:Variant,lo:float,hi:float)->Dictionary:
	return {"id":id,"value":value,"kind":"int","min":lo,"max":hi,"step":1}
func _readonly(id:String,value:Variant)->Dictionary:
	return {"id":id,"value":value,"readonly":true}

func _add_arcade_dial(field: Dictionary, body: EntityBody) -> void:
	var policy := ArcadeDial.rule(field,body == actor)
	if policy.is_empty():
		return
	var actual: float = field["value"]
	var remembered: Dictionary = body.get_meta(&"meadow_arcade_dials",{})
	var previous: Dictionary = remembered.get(field["id"],{})
	field["arcade"] = policy
	field["dial"] = previous["dial"] if is_equal_approx(float(previous.get("actual",-1.0)),actual) \
		else ArcadeDial.reading(actual,policy)


func _largest_fitting_giant_size(body: EntityBody, requested: float, field: Dictionary) -> float:
	var current := float(body.get_parameter("size"))
	if requested <= current or not body.can_set_size(current):
		return requested
	# Snap down to the actual storage grid before checking. The fallback stays
	# at this exact position; it never pushes Luna away or moves the creature.
	var step := float(field["step"])
	var low := ceili((current - .00001) / step)
	var high := floori((requested + .00001) / step)
	var best := current
	# A ceiling can leave a small gap between the last normal size and
	# the first legal giant loaf size. Do not let binary search discard
	# the second valid range just because an ordinary size in between fails.
	var loaf_start:=ceili((body.MIN_SQUEEZE_SIZE-.00001)/step)
	if loaf_start>low and loaf_start<=high and is_finite(body.ceiling_clearance(body.position,body.motion.elevation,body.foot_radius(),true)) and body.can_set_size(loaf_start*step):
		low=loaf_start
		best=loaf_start*step
	while low <= high:
		var middle := floori((low + high) * .5)
		var candidate := middle * step
		if body.can_set_size(candidate):
			best = candidate
			low = middle + 1
		else:
			high = middle - 1
	return best


func _resolve_wand_size(body: EntityBody, dial: float, policy: Dictionary, field: Dictionary) -> float:
	if policy.has("giant") and dial > float(policy["end"]):
		# Spread the upper range across the room available at this exact position.
		var fit := _largest_fitting_giant_size(body, policy["giant"], field)
		if fit >= float(policy["shoulder"]):
			policy = policy.duplicate()
			policy["giant"] = fit
	var wanted := ArcadeDial.response(dial, policy)
	if not body.can_set_size(wanted) and policy.has("giant") and wanted > float(policy["cap"]):
		wanted = _largest_fitting_giant_size(body, wanted, field)
	var checked := parameters.normalize(body.record.category, "size", wanted)
	return float(checked["value"]) if checked["ok"] and body.can_set_size(wanted) else NAN


func _shown_body_size(body: EntityBody) -> float:
	if not _size_springs.has(body):return body.body_size
	var state:Dictionary=_size_springs[body]
	var shown:=float(state["shown"])
	return body._active_body_size(shown) if state["art"] is FaunaSprite or body is NamedHeroBody else shown


func _wand_size_presenter(body:EntityBody,art:Sprite2D)->Node:
	if not is_instance_valid(body) or not is_instance_valid(art):return null
	if body is NamedHeroBody:return body.get_meta(&"named_hero_visual",null) as Node
	return art if art is FaunaSprite or art is CatSprite else null

func _retarget_wand_size(body: EntityBody, goal: float, before := NAN) -> void:
	var art := _visual_for_target(body.entity_id)
	var presenter:=_wand_size_presenter(body,art)
	if not is_instance_valid(presenter):
		return
	if art is CatSprite:
		goal = body._active_body_size(goal)
	var state: Dictionary = _size_springs.get(body, {})
	if state.is_empty():
		var initial: float = before if is_finite(before) else float(body.get_parameter("size"))
		if art is CatSprite:
			initial = body._active_body_size(initial)
		if is_equal_approx(initial, goal):
			return
		var spring := SizeSpring.new(initial)
		state = {"spring":spring,"shown":initial,"art":art,"presenter":presenter,
			"min":float(parameters.get_spec(body.record.category, "size")["min"]),
			"max":float(parameters.get_spec(body.record.category, "size")["max"])}
		_size_springs[body] = state
		presenter.call("present_body_size", initial)
	state["spring"].goal = goal


func _step_wand_sizes(dt: float) -> void:
	var edited := entities.get_entity(_target) as EntityBody if editor.visible else null
	var visual := _visual_for_target(_target) if editor.visible and _target not in ["","PORTRAIT"] else null
	var editing_body := is_instance_valid(_wand_size_presenter(edited,visual))
	if editing_body:
		var raw: Variant = editor.pending.get("size")
		if raw != _size_draft:
			_size_draft = raw
			if raw != null:
				for fields: Array in editor.entries.values():
					for field: Dictionary in fields:
						if field["id"] != "size":
							continue
						var policy: Dictionary = field.get("arcade",{})
						var dial := ArcadeDial.numeric(raw)
						if not policy.is_empty() and is_finite(dial) and dial >= float(policy["lo"]) - .00001:
							var goal := _resolve_wand_size(edited, dial, policy, field)
							if is_finite(goal):
								_retarget_wand_size(edited, goal)
	for body in _size_springs.keys():
		var state: Dictionary = _size_springs[body]
		if not is_instance_valid(body) or not is_instance_valid(state.get("art")) or not is_instance_valid(state.get("presenter")):
			_size_springs.erase(body)
			continue
		var art: Sprite2D = state["art"]
		var presenter:Node=state["presenter"]
		var spring: SizeSpring = state["spring"]
		if body != edited:
			# A potion, rewind or portal may change the body again while the
			# previous editor spring is still settling.
			spring.goal = body.body_size if art is CatSprite else float(body.get_parameter("size"))
		var done := spring.step(dt)
		var shown := clampf(spring.value, state["min"], state["max"])
		# The spring is a presentation layer. Space checks and the footprint
		# remain authoritative; suppress oversized recoil into occupied space.
		if shown > maxf(float(state["shown"]), spring.goal) and not body._can_resize(body._active_body_size(shown) if art is FaunaSprite or body is NamedHeroBody else shown):
			shown = maxf(float(state["shown"]), spring.goal)
		state["shown"] = shown
		presenter.call("present_body_size", shown)
		fire.sync_body_effect(body)
		if done and body != edited:
			presenter.call("finish_body_size_preview")
			_size_springs.erase(body)
	if is_instance_valid(visual):
		_present_edit_outline(visual, _shown_body_size(edited) if is_instance_valid(edited) else 1.0, dt, _wand_preview_inks)
	elif is_instance_valid(remote) and remote.mode == "appearance" and is_instance_valid(_fox_cel):
		_present_edit_outline(_fox_cel, _shown_body_size(_fox), dt, Remote.EDITOR_ROSES)
	# Glitch is a distinct, fixed cyan/magenta language; outline remains rainbow.
	if WAND_GLITCH_ENABLED and _hack_tv and _fx.visible and editor.visible and pause_world.mode==Pause.EDITOR and hud.active_tool()=="wand" and is_instance_valid(visual):
		_wand_glitch.present(visual,dt)
	else:_wand_glitch.clear()


func _present_edit_outline(art: Sprite2D, shown_size: float, dt: float, inks: Array) -> void:
	if not is_instance_valid(_edit_size_outline):
		_edit_size_outline = TargetPreview.new()
		add_child(_edit_size_outline)
	_edit_size_ink_clock = fposmod(_edit_size_ink_clock + dt, inks.size() * .8)
	_edit_size_outline.present(art, PinkRain.editor_ink(_edit_size_ink_clock, inks), shown_size)


func _submit_wand_editor(id: String, values: Dictionary) -> void:
	if id != _target:
		return
	var body := (actor as EntityBody) if not _ordinary_target and id in ["LUNA","PORTRAIT"] else entities.get_entity(id) as EntityBody
	var edits := values.duplicate()
	var chosen := {}
	if is_instance_valid(body):
		for fields: Array in editor.entries.values():
			for field: Dictionary in fields:
				var key: String = field["id"]
				if not values.has(key) or not field.has("arcade"):
					continue
				var raw: Variant = values[key]
				var dial := ArcadeDial.numeric(raw)
				var policy: Dictionary = field["arcade"]
				if not is_finite(dial) or dial < float(policy["lo"])-.00001:
					editor.reject_value(key,"Введите число не меньше " + ArcadeDial.format(policy["lo"]) + ".")
					return
				if key == "size":
					var fit := _resolve_wand_size(body, dial, policy, field)
					if not is_finite(fit):
						editor.reject_value(key,"Здесь не хватает места.")
						return
					edits[key] = fit
				else:
					edits[key] = ArcadeDial.response(dial,policy)
				chosen[key] = raw

	if not commit_target(id,edits) or chosen.is_empty():
		return
	var remembered: Dictionary = body.get_meta(&"meadow_arcade_dials",{})
	for key: String in chosen:
		remembered[key] = {"dial":chosen[key], "actual":body.get_parameter(key)}
	body.set_meta(&"meadow_arcade_dials",remembered)



func commit_target(id: String, values: Dictionary) -> bool:
	if is_instance_valid(duplication_lake) and duplication_lake.is_wand_id(id):
		return duplication_lake.commit_other(id,values)
	if _ordinary_target:
		return _commit_ordinary_item(id, values)
	if values.has("see_invisible_CODE"):
		if id!="LUNA" or values.has("see_invisible"):return false
		var parsed: Dictionary=parameters.hidden_assignment("player","see_invisible",values.see_invisible_CODE)
		if not parsed.get("ok",false):
			editor.reject_value("see_invisible_CODE","Неверное значение.")
			return false
		values=values.duplicate()
		values.erase("see_invisible_CODE")
		values.see_invisible=parsed.value
	if id!=_target or (not can_pick_advanced() and not _hud_tool_editor_allowed(id)) or pause_world.mode!=Pause.EDITOR:return false
	var schema:=target_schema(id)
	var edits: Dictionary={}
	for tab in schema.get("tabs",{}):
		for spec in schema["tabs"][tab]:
			if not spec.get("readonly",false):edits[spec["id"]]=spec
	for field in values:
		if not edits.has(field):
			editor.reject_value(field, "Нет доступа к этому полю.")
			return false
		var spec: Dictionary=edits[field]
		var value:Variant=values[field]
		if id == "BACKPACK":
			if not str(value).is_valid_int():
				editor.reject_value(field, "Введите целое число")
				return false
			continue
		if id=="GRAVITY_COMPASS" and not value is bool:
			editor.reject_value(field,"Неверное значение.")
			return false
		if spec["kind"] in ["int","float","number"] and (typeof(value) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(value)) or float(value)<float(spec["min"]) or float(value)>float(spec["max"])):
			editor.reject_value(field, "Значение вне допустимого диапазона.")
			return false
		if id in ["MANA","STAMINA","MINIMAP"] and float(value) != floorf(float(value)):
			editor.reject_value(field, "Введите целое число.")
			return false
		if id=="PORTRAIT" and field=="PROFILE":
			if not profile_key_permitted(value) or not _profile_commit_reachable():return false
			continue
		if id in ["LUNA","PORTRAIT","HEALTH"] and not parameters.normalize("player",field,value).get("ok",false):
			editor.reject_value(field, "Объект не принимает это значение.")
			return false
	if id=="CAMERA":
		if not _artifact_edit_available("camera") or not utility_artifacts.configure_camera(values.get("CAMERA_MODE","LOCKED" if utility_artifacts.camera_locked else "FOLLOW"),values.get("FOLLOW_TARGET",utility_artifacts.camera_target)):
			editor.reject_value("FOLLOW_TARGET","Неверное значение.")
			return false
		close_target()
		return true
	for field in values:
		if not _apply_field(id,field,values[field]):
			editor.reject_value(field, "Не удалось изменить. Объект не принимает это значение.")
			return false
	close_target()
	if id == "BACKPACK" and _bag_capacity.begins_with("-"):
		var negative := _bag_capacity.substr(1).replace("0","") != ""
		if not negative:
			_bag_capacity = "0"
		else:
			vortex = BagVortex.new()
			vortex.begin(self)
	return true

func _apply_field(id:String,field:String,value:Variant)->bool:
	if is_instance_valid(luna_door) and (id==luna_door.addresses.ROOT or id.begins_with(luna_door.addresses.PREFIX)):
		return field=="TARGET_LOCATION" and luna_door.addresses.set_target(id,value)
	match id:
		"PLAYER_CURSOR":
			if field!="WINDOW_LIMIT" or not value is bool: return false
			window_limit=value
			if is_instance_valid(meta_host): meta_host.refresh_cursor_limit()
			return true
		"GAME_FRAME":
			if field!="GAME_FRAME" or not value is bool or not is_instance_valid(meta_host) \
					or meta_host.display_mode!="WINDOWED": return false
			var foot:=luna_screen()
			var screen:=get_viewport_rect()
			if not screen.has_point(foot) or minf(minf(foot.x,screen.size.x-foot.x),minf(foot.y,screen.size.y-foot.y))>138.0:return false
			game_frame_solid=value
			return true
		"HEALTH": return field == "max_health" and actor.set_max_health(value)
		"LUNA","PORTRAIT":
			if id=="PORTRAIT" and field=="PROFILE":return _commit_profile_choice(value)
			if not actor.set_parameter(field,value):return false
			if field=="color":
				_luna_tint=PlayerProfile.visual_tint(value)
				moon._sprite.modulate=_luna_tint
			return true
		"MEADOW_MAPLE":
			if not is_instance_valid(tree_visual) or _maple_record == null or field!="color" or not _maple_record.set_parameter(field,value):return false
			tree_visual.modulate=value
			return true
		"MANA":mana=float(value);return true
		"STAMINA":stamina=float(value);return true
		"MINIMAP":hud.zoom_steps=int(value);return true
		"CLOCK":
			if field != "TIME":return false
			var minute := world_clock.exact_time(value)
			if minute < 0 or not world_clock.set_time_of_day(float(minute)):return false
			if is_instance_valid(daylight):daylight.present()
			return true
		"HOURGLASS":
			if field != "AFFECTS_LUNA" or not value is bool or not _artifact_edit_available("hourglass"):return false
			world_clock.affects_luna = value
			return true
		"TIME_BUTTON":
			if field!="TIME_DIRECTION" or not value is String or value not in ["REWIND","FORWARD"] or not _artifact_edit_available("time-button"):return false
			utility_artifacts.time_direction=value
			return true
		"GRAVITY_GUN":
			if field!="REVERSE_PULL_THRESHOLD" or not _artifact_edit_available("gravity-gun"):return false
			return utility_artifacts.set_reverse_pull_threshold(value)
		"GRAVITY_COMPASS":
			if not _artifact_edit_available("compass") or not utility_artifacts.gravity_groups.has(field) or not value is bool:return false
			utility_artifacts.gravity_groups[field]=value
			return true
		"BACKPACK":
			_bag_capacity = str(value)
			_refresh_bag()
			return true
	if id.begins_with("BACKPACK_SLOT_"):
		var index:=int(id.trim_prefix("BACKPACK_SLOT_"))
		if field=="MAX_HEALTH":return bag_traveler.set_max_health(index,value)
		if field=="COLLISION" and value is bool:return bag_traveler.apply_collision(index,value)
		return false
	if id.begins_with("ITEM_"):
		var rec:Variant=_consumables.get(id.trim_prefix("ITEM_"))
		return rec!=null and rec.set_parameter(field,value)
	return false


func _refresh_bag() -> void:
	var n := Hud.visible_slots(_bag_capacity)
	# Never shrink storage. Hidden slots keep their items and collision state.
	if n > backpack.items.size():
		var before := backpack.items.size()
		backpack.items.resize(n)
		for i in range(before,n):
			backpack.items[i] = ""
	hud.items.assign(backpack.items.slice(0,n))
	if hud.slot_selected >= n:
		hud.slot_selected = -1


func _event_key(event: InputEventKey) -> Key:
	return event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode


func _jump_with_elemental_leap(traveler:EntityBody)->void:
	var prepared:=traveler==actor and traveler.motion.grounded and _magic_mode() and magic.selected in [0,1,2,3,Magic.LOVE]
	traveler.jump()
	if prepared and not traveler.motion.grounded and traveler.motion.vertical_speed>0.:
		moon.begin_elemental_leap(magic.selected,traveler)

func apply_player_input(movement:Vector2,jump_requested:bool=false)->void:
	if wand_projection.phantom_active():
		super.apply_player_input(Vector2.ZERO,false)
		return
	if player_life.active() or blind_passages.busy():return
	if passenger_routes.active():
		if movement.is_finite():actor.direction=movement.limit_length()
		return
	if is_instance_valid(utility_artifacts) and utility_artifacts.time_forward.active():
		var subject:=utility_artifacts.time_forward.subject
		if is_instance_valid(subject) and movement.is_finite():
			subject.direction=movement.limit_length()
		return
	if is_instance_valid(actor) and movement.is_finite() and (not movement.is_zero_approx() or jump_requested):
		actor.wake_voluntary_rest()
	if jump_requested:
		# Space applies a sustained stroke in water and a normal jump to
		# any simultaneously controlled dry body. Never double the thrust.
		super.apply_player_input(movement,false)
		var jumped:Dictionary={}
		for id:String in entities.list_ids():
			var body:EntityBody=entities.get_entity(id)
			if not body.accepts_player_input() or SwimControl.can_drive(body):continue
			var traveler:EntityBody=body._carrier if body.is_riding() else body
			if is_instance_valid(traveler) and not jumped.has(traveler) and not traveler.is_attached() and (traveler==body or traveler._current_water()==null):
				# A dial commit and Space may arrive within one frame. Use
				# the actual field choice for this body, not the prior tick.
				if is_instance_valid(utility_artifacts):
					traveler.world_gravity_multiplier=utility_artifacts.gravity_for(utility_artifacts.gravity_group(traveler),traveler.position,traveler.motion.elevation)
				_jump_with_elemental_leap(traveler)
				jumped[traveler]=true
	else:super.apply_player_input(movement,jump_requested)


func player_is_present()->bool:
	return not is_instance_valid(utility_artifacts) or not utility_artifacts.time_forward.active()


func _can_use_scene_controls(allow_air: bool = false) -> bool:
	if wand_projection.phantom_active():return false
	if history_jump_pending or blind_passages.busy() or passenger_routes.active():return false
	if is_instance_valid(black_void) and black_void.active:return false
	if is_instance_valid(utility_artifacts) and utility_artifacts.time_forward.active():return false
	if is_instance_valid(ancient_console) and ancient_console.visible:return false
	if bag_traveler.active():return false
	if is_instance_valid(luna_door) and luna_door.running():
		return false
	return is_instance_valid(actor) and actor.accepts_player_input() and (allow_air or actor.motion.grounded) \
		and _target.is_empty() and pause_world.mode.is_empty() and not hud.surveying \
		and not hud.map_large and not hud.wheel_open and not tool_window.visible and _tab_clock < 0.0 \
		and (not is_instance_valid(utility_artifacts) or not utility_artifacts.has_window())


func _attached_gate_candidate()->Dictionary:
	var root:EntityBody=preload("res://alpha2d/scripts/meadows/meadow_travel.gd").physical_root(self,actor)
	if not is_instance_valid(root):return {}
	var height:float=root.motion.elevation
	var gate:Dictionary=spatial.gate_near(root.location_id,root.position,85.,height)
	if not gate.is_empty():return gate
	var best:=85.
	for candidate:Dictionary in spatial.gates_for(root.location_id):
		var gap:float=root.position.distance_to(candidate.point)
		if gap<best and is_equal_approx(root.motion.walk_height(root.position,candidate.point,root.surfaces),float(candidate.height)):
			gate=candidate
			best=gap
	return gate


func _authored_gate_candidate()->Dictionary:
	if not is_instance_valid(actor):return {}
	var height:float=actor.motion.elevation
	var gate:Dictionary=spatial.gate_near(actor.location_id,actor.position,85.0,height)
	if gate.is_empty() and not spatial.regions.get(actor.location_id,{}).get("ramps",[]).is_empty():
		var best:=85.
		for candidate:Dictionary in spatial.gates_for(actor.location_id):
			var gap:float=actor.position.distance_to(candidate.point)
			if gap<best and is_equal_approx(actor.motion.walk_height(actor.position,candidate.point,_decks),float(candidate.height)):
				gate=candidate
				best=gap
	if gate.is_empty() or gate.door in [DuplicationLake.GATE_TO_LAKE,DuplicationLake.GATE_TO_MEADOW]:return {}
	return gate


func _use_authored_spatial_gate()->bool:
	if not is_instance_valid(actor):return false
	if actor.is_attached() or actor.has_passenger():
		return preload("res://alpha2d/scripts/meadows/meadow_travel.gd").use_attached_gate(self)
	if not _can_use_scene_controls() or hud.bag_open or not _drag_id.is_empty():return false
	var gate:=_authored_gate_candidate()
	if gate.is_empty() or not blind_passages.gate_allowed(gate.door):return false
	var height:float=actor.motion.elevation
	# Reach the actual threshold by a continuous physical support. A
	# nearby opening across a gap, through a wall or one floor above
	# cannot be used simply because the projected pixels are close.
	if not is_equal_approx(actor.motion.walk_height(actor.position,gate.point,_decks),float(gate.height)) or not actor._clear_step(gate.point,height):return false
	var destination:Dictionary=route.resolve_door(gate.door,access.avatar_access_level,gate.entry)
	if not destination.get("ok",false):return false
	return preload("res://alpha2d/scripts/meadows/meadow_travel.gd").move_to_address(self,actor,destination.address,gate.entry)


# A contextual dose is an explicit button, never a click on the item itself.
# Its identity is stable between pointer press/release, and all mutations use
# the same actual body/portion transaction as the existing keyboard action.
func _consume_offer_allowed()->bool:
	return _can_use_scene_controls() and not get_tree().paused and not hud.catalog_open \
		and _drag_id.is_empty() and not _pane_motion.dragging and observer.luna_eyes_open and not _underside_figure_active \
		and not dialogue.active() and not player_life.active() and not _magic_shift \
		and (not is_instance_valid(diary) or not diary.opened) and (not is_instance_valid(flute) or not flute.playing) \
		and (not is_instance_valid(notebook) or not notebook.has_focus_mode()) and (not is_instance_valid(remote) or not remote.has_focus_mode())


func _dose_candidate(body:EntityBody,slot:int)->bool:
	if not is_instance_valid(body) or body.is_queued_for_deletion() or not _consumables.has(body.entity_id) \
			or body.record.category not in ["food","drink"] or not body.get_parameter("edible") or int(body.get_parameter("portions"))<1:return false
	if slot>=0:
		return hud.bag_open and slot==hud.slot_selected and slot<backpack.items.size() and backpack.slot_solid(slot) and backpack.items[slot]==body.entity_id and body.stowed
	return not body.stowed and _bag_body_reachable(body)


func _sync_consume_offer()->void:
	if not is_instance_valid(actor) or not _consume_offer_allowed():
		_consume_offer.clear()
		_consume_press_id=""
		return
	var pointer:=_pointer_for_action()
	var body:EntityBody
	var slot:=-1
	var bounds:=Rect2()
	if _selected_pocket():
		slot=hud.slot_selected
		body=_inventory_bodies.get(backpack.items[slot]) as EntityBody
		if _dose_candidate(body,slot):
			bounds=hud.slot_visual_rect(slot)
			# Leave every other visible inventory slot clickable.
			for i in range(slot%hud.BAG_COLUMNS,hud.items.size(),hud.BAG_COLUMNS):
				bounds=bounds.merge(hud.slot_visual_rect(i))
	else:
		var old:=_inventory_bodies.get(str(_consume_offer.get("id",""))) as EntityBody
		var retained:bool=_consume_offer.get("slot",-2)==-1 and _dose_candidate(old,-1) and (_consume_offer.get("hover",Rect2()) as Rect2).has_point(pointer)
		body=old if retained else _body_at_screen(pointer) if pointer.is_finite() and hud.hit(pointer).is_empty() else null
		if _dose_candidate(body,-1):
			var art:=body.get_meta(&"loose_art",null) as Sprite2D
			if is_instance_valid(art):
				bounds=art.get_global_transform_with_canvas()*art.get_rect()
			else:
				var p:=body.get_global_transform_with_canvas().origin
				bounds=Rect2(p-Vector2(20,36),Vector2(40,40))
	if not _dose_candidate(body,slot) or bounds.size==Vector2.ZERO:
		_consume_offer.clear()
		return
	var k:float=hud.vitals_scale(get_viewport_rect().size)
	var label:="Выпить" if body.record.category=="drink" else "Съесть"
	var font_size:=maxi(12,roundi(15.*k))
	var text_width:float=hud.PIXEL.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
	var size:=Vector2(maxf(86.*k,text_width+18.*k),28.*k)
	var point:=Vector2(bounds.get_center().x-size.x*.5,bounds.position.y-size.y-6.*k)
	point=point.clamp(Vector2.ONE*4.,get_viewport_rect().size-size-Vector2.ONE*4.)
	var rect:=Rect2(point,size)
	_consume_offer={"id":body.entity_id,"slot":slot,"rect":rect,"hover":rect.merge(bounds).grow(5.*k),"label":label}


func _route_consume_offer(event:InputEvent)->bool:
	if event is InputEventKey and event.pressed and not event.echo:_consume_press_id=""
	if event is InputEventMouseMotion and not _consume_press_id.is_empty() and not (event.button_mask&MOUSE_BUTTON_MASK_LEFT):
		_consume_press_id=""
	if not (event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT):return false
	_sync_consume_offer()
	var rect:Rect2=_consume_offer.get("rect",Rect2())
	if event.pressed:
		if not rect.has_point(event.position):return false
		_consume_press_id=str(_consume_offer.id)
		return true
	if _consume_press_id.is_empty():return false
	var id:=_consume_press_id
	_consume_press_id=""
	if event.canceled or not rect.has_point(event.position) or id!=_consume_offer.get("id",""):return true
	var slot:int=_consume_offer.slot
	var body:=_inventory_bodies.get(id) as EntityBody
	if not _consume_offer_allowed() or not _dose_candidate(body,slot):return true
	var effects:Array=rift.dose(body)
	if _consume_meadow_portion(body,slot):
		if is_instance_valid(reflected_cast):reflected_cast.cancel_hold()
		fire.cancel_windup()
		_apply_meadow_dose(actor,effects,id)
	_sync_consume_offer()
	return true


func _apply_active(screen: Vector2, keyboard: bool = false) -> bool:
	var rewind_air:=not _selected_pocket() and not keyboard and is_instance_valid(utility_artifacts) and hud.active_tool()=="time-button" and utility_artifacts.time_direction=="REWIND"
	if not _can_use_scene_controls(rewind_air or hud.active_tool()=="compass") or not screen.is_finite() or (not keyboard and not hud.hit(screen).is_empty()) or not _drag_id.is_empty():
		return false
	var slot: int = hud.slot_selected
	if slot < 0 or slot >= hud.items.size() or backpack.items[slot].is_empty():
		if not keyboard and is_instance_valid(utility_artifacts) \
				and (utility_artifacts.press_time_button() or utility_artifacts.toggle_camera() or utility_artifacts.cycle_compass() \
				or utility_artifacts.pull_item(screen,true)):
			return true
		return false # Wand casts route through Q, never a world click.
	var id: String = backpack.items[slot]
	if id == "MAP":
		fire.cancel_windup()
		hud.toggle_world_map()
		return true
	var body := _inventory_bodies.get(id) as EntityBody
	if not is_instance_valid(body) or not body.stowed or not body.get_parameter("edible"):
		return false
	var effects: Array=rift.dose(body)
	if not _consume_meadow_portion(body,slot):return false
	if is_instance_valid(reflected_cast):reflected_cast.cancel_hold()
	fire.cancel_windup()
	_apply_meadow_dose(actor,effects,id)
	return true

func _consume_meadow_portion(body: EntityBody,slot: int) -> bool:
	if not is_instance_valid(body) or not body.get_parameter("edible"):return false
	if slot<0:
		if not _dose_candidate(body,-1):return false
	elif slot>=backpack.items.size() or backpack.items[slot]!=body.entity_id or not body.stowed:return false
	var portions:=int(body.get_parameter("portions"))
	if portions<1 or not body.set_parameter("portions",portions-1):return false
	if portions==1:
		var id: String=body.entity_id
		if slot>=0:
			backpack.items[slot]=""
			hud.slot_selected=-1
		_inventory_bodies.erase(id)
		_consumables.erase(id)
		_pending_item_landings.erase(id)
		hud.instance_item_art.erase(id)
		fire.untrack_body(body)
		entities.unregister_entity(id)
		rift.forget_body(id)
		body.hide()
		body.set_physics_process(false)
		body.queue_free()
		_refresh_bag()
	return true

func _apply_meadow_dose(body: EntityBody,effects: Array,source: String="DOSE") -> void:
	if not is_instance_valid(body) or not body.get_parameter("alive"):return
	var hp_before:=int(body.get_parameter("health"))
	for effect: Dictionary in effects:
		match effect["id"]:
			"HEAL":body.heal_body(int(effect["value"]))
			"REGEN":body.alchemy_regen_remaining=maxf(body.alchemy_regen_remaining,float(effect["value"]))
	ColorStates.apply_dose(self,body,effects,source)
	if int(body.get_parameter("health"))>hp_before:
		var sparkle:=preload("res://alpha2d/scripts/meadows/meadow_heal_glimmer.gd").new()
		sparkle.scale=Vector2.ONE*body.body_size
		sparkle.position.y=-body.motion.elevation
		body.add_child(sparkle)


func pocket_portions(id: String) -> int:
	var body := _inventory_bodies.get(id) as EntityBody
	if not is_instance_valid(body) or not body.stowed or not _consumables.has(id):
		return -1
	return int(body.get_parameter("portions"))


func _toggle_tool_window() -> bool:
	if active_character_key()!="LUNA" or not _can_use_scene_controls() or hud.active_tool() != "wand" or not projection.carried or _selected_pocket():
		return false
	fire.cancel_windup()
	_cancel_bag_drag()
	apply_player_input(Vector2.ZERO)
	tool_window.present(magic, hud.tool_center(), get_viewport_rect().size)
	return true


func _choose_tool_spell(slot: int) -> void:
	if active_character_key()!="LUNA" or not tool_window.visible or not projection.carried or not magic.select(slot):
		return
	hud.slot_selected = -1
	tool_window.present(magic, hud.tool_center(), get_viewport_rect().size)


func _bag_slot_at(screen: Vector2) -> int:
	if not hud.bag_open:
		return -1
	for slot in hud.items.size():
		if hud.slot_visual_rect(slot).has_point(screen):
			return slot
	return -1


func _cancel_pointer_gesture() -> void:
	if is_instance_valid(luna_door):luna_door.cancel_context_press()
	_cancel_hud_contact_press()
	clear_tool_use_pose()
	_cancel_wheel_drag_candidate()
	montage_seams.cancel()
	bag_traveler.cancel_drag()
	map_drag.cancel()
	_clear_self_hold()
	if is_instance_valid(utility_artifacts):
		utility_artifacts.cancel_compass_drag()
		utility_artifacts.cancel_hourglass_drag()
		utility_artifacts.reality_stamp.cancel_flight_input()
	hud.cancel_catalog_press()
	_pane_motion.release()
	_cancel_bag_drag()
	hud.wheel_open = false
	hud.tool_down = false


func _reposition_panels() -> void:
	var visible_size := get_viewport_rect().size
	if is_instance_valid(utility_artifacts):
		utility_artifacts.resize()
	if tool_window.visible:
		tool_window.place_near(hud.tool_center(), visible_size)
	if editor.visible and not _target.is_empty():
		var near: Vector2
		if _ordinary_target:
			var body := entities.get_entity(_target) as EntityBody
			if not is_instance_valid(body):
				return
			near = body.get_global_transform_with_canvas().origin + Vector2(0, -18)
		else:
			near = hud.tool_center() if _hud_tool_editor_allowed(_target) else hud.screen(hud.anchor_for(_target))
		var visual: Sprite2D = null if _target == "PORTRAIT" else _visual_for_target(_target)
		var rect := _selection_rect(_target,near,visual)
		var avoid := _hack_window_avoid(_target)
		editor.comment_avoid = avoid.duplicate()
		editor.comment_avoid.append(rect.grow(8))
		editor.place_around(rect,visible_size,avoid)


func _restore_drag_selection() -> void:
	# Press previews the slot. Only a click or a successful transfer selects it.
	if _drag_slot >= 0 and hud.slot_selected == _drag_slot and is_instance_valid(_pocket_body(_drag_id)):
		hud.slot_selected = _selection_before_drag if _selection_before_drag < hud.items.size() else -1


func _cancel_bag_drag() -> void:
	_restore_drag_selection()
	_clear_bag_drag()


func _clear_bag_drag() -> void:
	rift.end_drag()
	_tool_press_age = -1.0
	_selection_before_drag = -1
	_drag_id = ""
	_drag_slot = -1
	if is_instance_valid(_drag_world_art):
		_drag_world_art.self_modulate.a = _drag_source_alpha
	_drag_world_art = null
	hud.dragged_item = ""
	hud.clear_drag_fauna()
	hud.drag_world_tex = null
	hud.drag_world_blend = 0.0
	hud.drag_world_rotation = 0.0
	hud.drag_tilt = 0.0
	hud.queue_redraw()


# A wheel click selects normally. Moving a pressed, carried artifact
# outside its click slop converts that SAME pointer capture to an ordinary
# physical drop, without changing the selected tool or creating an item.
var _wheel_drag_candidate := ""
var _wheel_drag_start := Vector2.INF

func _cancel_wheel_drag_candidate()->void:
	if not _wheel_drag_candidate.is_empty() and is_instance_valid(hud):hud.cancel_wheel_press()
	_wheel_drag_candidate=""
	_wheel_drag_start=Vector2.INF

func _start_wheel_tool_drag(point:Vector2)->bool:
	var id:=_wheel_drag_candidate
	var source:=_wheel_drag_start
	_cancel_wheel_drag_candidate()
	if id.is_empty() or not hud.wheel_open or not tool_is_carried(id):return false
	hud.toggle_tool_wheel()
	if not _can_use_scene_controls() or not _drag_id.is_empty():return false
	click_walk.cancel()
	fire.cancel_windup()
	clear_tool_use_pose()
	_drag_id=DRAG_WAND if id=="wand" else DRAG_PREVIEW_PREFIX+id
	_drag_slot=0
	_tool_press_age=TOOL_DRAG_HOLD
	_tool_press_pointer=point
	_drag_start=source
	_prepare_drag_presentation(source)
	_track_bag_pointer(point)
	return true

func _route_wheel_drag(event:InputEvent)->bool:
	if not _wheel_drag_candidate.is_empty():
		if not hud.wheel_open or not tool_is_carried(_wheel_drag_candidate):
			_cancel_wheel_drag_candidate()
			return false
		if event is InputEventMouseMotion:
			if not (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
				_cancel_wheel_drag_candidate()
			elif event.position.distance_to(_wheel_drag_start)>=12.:
				_start_wheel_tool_drag(event.position)
			return true
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
			if event.canceled:
				_cancel_wheel_drag_candidate()
			elif event.position.distance_to(_wheel_drag_start)>=12.:
				if _start_wheel_tool_drag(event.position):_handle_bag_drag_button(event)
			else:
				# Release under the ordinary wheel's own click contract.
				_wheel_drag_candidate=""
				_wheel_drag_start=Vector2.INF
				hud.mouse_up(event.position)
			return true
		if (event is InputEventKey and event.pressed and not event.echo) or (event is InputEventMouseButton and event.pressed):
			_cancel_wheel_drag_candidate()
	if not hud.wheel_open or not tool_showcase_enabled or not _drag_id.is_empty():return false
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var id:String=hud.wheel_tool(hud.wheel_slot_at(event.position))
		if not id.is_empty() and tool_is_carried(id):
			_wheel_drag_candidate=id
			_wheel_drag_start=event.position
			hud.mouse_down(event.position)
			return true
	return false


func _handle_bag_motion(event: InputEvent) -> bool:
	if not event is InputEventMouseMotion or _drag_id.is_empty():
		return false
	if _tool_press_age >= 0.0:
		_tool_press_pointer = event.position
		if _tool_press_age < TOOL_DRAG_HOLD:
			if event.position.distance_to(_drag_start) < 12.0:return true
			_tool_press_age = TOOL_DRAG_HOLD
	_track_bag_pointer(event.position)
	return true


func _step_tool_press(dt: float) -> void:
	if _tool_press_age < 0.0:
		return
	if not _can_use_scene_controls():
		_cancel_bag_drag()
		return
	var before := _tool_press_age
	_tool_press_age += dt
	if before < TOOL_DRAG_HOLD and _tool_press_age >= TOOL_DRAG_HOLD:
		_track_bag_pointer(_tool_press_pointer)


func _track_bag_pointer(point: Vector2) -> void:
	if point.distance_to(_drag_start) < 9.0 and hud.dragged_item.is_empty():
		return
	if hud.dragged_item.is_empty() and is_instance_valid(_drag_world_art):
		_drag_world_art.self_modulate.a = 0.0
	hud.dragged_item = _drag_id

	_drag_follow.retarget(point,hud.vitals_scale(get_viewport_rect().size))
	hud.drag_screen = _drag_follow.current
	hud.sync_drag_fauna()
	hud.queue_redraw()


func _update_drag_presentation(dt: float) -> void:
	if hud.dragged_item.is_empty():
		return
	_drag_follow.advance(dt,hud.vitals_scale(get_viewport_rect().size))
	hud.drag_screen = _drag_follow.current
	hud.drag_tilt = _drag_follow.tilt
	var in_world: bool = hud.hit(_drag_follow.target).is_empty() and _bag_slot_at(_drag_follow.target)<0
	hud.drag_world_blend = lerpf(hud.drag_world_blend,1.0 if in_world else 0.0,1.0-exp(-dt*22.0))
	hud.sync_drag_fauna()
	hud.queue_redraw()


func _prepare_drag_presentation(screen: Vector2) -> void:
	_drag_follow.begin(screen)
	hud.drag_screen = screen
	_drag_world_art = null
	hud.clear_drag_fauna()
	var zoom := get_viewport().get_canvas_transform().y.length()
	if _drag_id == DRAG_WAND:
		hud.drag_world_tex = _ground_wand.texture
		hud.drag_world_edge = WAND_GROUND_EDGE*zoom
		hud.drag_world_rotation = _ground_wand.rotation if _drag_slot < 0 else -.50
		hud.drag_world_lift = (WAND_RELEASE_LIFT+5.0)*zoom
		_drag_world_art = _ground_wand if _drag_slot < 0 else null
	elif _drag_id.begins_with(DRAG_PREVIEW_PREFIX):
		var id := _drag_id.trim_prefix(DRAG_PREVIEW_PREFIX)
		var art:Texture2D = hud.showcase_tool_art(id)
		if art == null:
			return
		var edge: float = ToolShowcase.GROUND_EDGE.get(id,34.0)
		hud.drag_world_tex = art
		hud.drag_world_edge = edge*zoom
		hud.drag_world_rotation = 0.0 if id == "luna-door" else -.10
		hud.drag_world_lift = (TOOL_RELEASE_LIFT+.46*edge*art.get_height()/maxf(art.get_width(),art.get_height()))*zoom
		if _drag_slot < 0 and _showcase_ground.has(id):
			_drag_world_art = _showcase_ground[id]["icon"]
	else:
		var body := _pocket_body(_drag_id)
		if body == null:
			return
		if supports_pocket_fauna(body.record.category):
			var visual:=_visual_for_target(_drag_id)
			if not is_instance_valid(visual) or visual.texture==null:return
			hud.drag_world_tex=visual.texture
			hud.prepare_drag_fauna(visual,zoom)
			hud.drag_world_edge=maxf(visual.texture.get_width()*absf(visual.scale.x),visual.texture.get_height()*absf(visual.scale.y))*zoom
			hud.drag_world_lift=0.0
			hud.drag_world_rotation=0.0
			_drag_world_art=visual if _drag_slot<0 else null
			if is_instance_valid(_drag_world_art):_drag_source_alpha=_drag_world_art.self_modulate.a
			return
		var art := body.get_meta(&"loose_art",null) as Sprite2D
		if art == null:
			return
		var ratio := body.body_size/float(art.get_meta(&"base_size"))
		var body_scale := Vector2(art.get_meta(&"base_scale"))
		hud.drag_world_tex = art.texture
		hud.drag_world_edge = maxf(art.texture.get_width()*body_scale.x,art.texture.get_height()*body_scale.y)*ratio*zoom
		var lift := _pocket_release_lift(body) if float(body.get_parameter("gravity_scale"))>0.0 else 0.0
		hud.drag_world_lift = (lift-Vector2(art.get_meta(&"base_offset")).y*ratio)*zoom
		_drag_world_art = art if _drag_slot < 0 else null
	if is_instance_valid(_drag_world_art):
		_drag_source_alpha = _drag_world_art.self_modulate.a


func _release_lag(screen: Vector2) -> Vector2:
	if hud.dragged_item.is_empty() or _drag_follow.target.distance_to(screen)>26.0:
		return Vector2.ZERO
	var inverse := get_viewport().get_canvas_transform().affine_inverse()
	return (inverse*_drag_follow.current-inverse*screen).limit_length(11.0)


func _start_downward_drop(motion: DropMotion, at: Vector2, height: float, lift: float) -> void:
	motion.reset_on_surface(at,height)
	motion.elevation += lift
	motion.vertical_speed = -8.0
	motion.grounded = false
	motion.landing_contact = Vector3.INF


## Shared body and inventory path for lab output and printed consumables.
func create_meadow_consumable(id: String,item: String,point: Vector2,height: float,slot := -1,dose: Array=[]) -> EntityBody:
	if item not in ["DONUT","ALC-R12","RAINBOW_DONUT","COLOR_VIAL"] or not point.is_finite() or not is_finite(height):
		return null
	var category := "food" if item in ["DONUT","RAINBOW_DONUT"] else "drink"
	var label: String = {"DONUT":"Пончик","RAINBOW_DONUT":"Радужный пончик","ALC-R12":"Зелье лечения","COLOR_VIAL":"Зелье цвета"}[item]
	var icon := "donut" if category == "food" else "potion"
	var effects:Array=dose.duplicate(true)
	if item=="ALC-R12":effects.append_array(ConsumableProfile.RECIPES[item])
	if item=="RAINBOW_DONUT" and not effects.any(func(e):return e is Dictionary and e.get("id")=="RAINBOW"):effects.append_array(ColorStates.RAINBOW_DONUT)
	if item=="COLOR_VIAL" and not effects.any(func(e):return e is Dictionary and e.get("id") in ["COLOR","RAINBOW"]):return null
	if not ColorStates.valid_effects(effects,category=="food"):return null
	var definition := {"id":id,"category":category,"label":label,
		"material":parameters.get_spec(category,"material")["default"]}
	var body: EntityBody
	if slot >= 0:
		if slot >= hud.items.size() or not backpack.slot_solid(slot) or not backpack.items[slot].is_empty() 				or entities.get_entity(id) != null or entities.count_live() >= _entity_limit():
			return null
		body = _build_entity(definition)
		if body == null: return null
		body.position = point
		body.location_id = actor.get_world_location_id()
		body.set_stowed(true)
		if not entities.register_entity(id,body,_target_group(body)):
			body.free()
			return null
		layer.add_child(body)
	else:
		body = spawn_entity(definition,point,height)
		if body == null: return null
		body.reparent(layer,true)
	body.set_parameter("pickable",true)
	body.set_parameter("size",.45)
	body.set_parameter("edible",true)
	body.set_parameter("portions",1)
	body.food_effects.assign(effects)
	var art := Sprite2D.new()
	art.texture = hud.art("inventory/items/"+icon)
	art.position = Vector2(0,-14)
	art.scale = Vector2.ONE*(37.0/maxf(art.texture.get_width(),art.texture.get_height()))
	body.add_child(art)
	body._marker.hide()
	_register_loose_item_art(body,art)
	_inventory_bodies[id] = body
	_consumables[id] = body.record
	hud.instance_item_art[id] = icon
	ColorStates.present(self,body)
	if slot >= 0:
		backpack.items[slot] = id
		_refresh_bag()
	return body


func _register_loose_item_art(body: EntityBody, art: Sprite2D) -> void:
	# Suppress the fixture circle on the body, leaving child sprites untouched.
	body.self_modulate.a = 0.0
	var contact := _soft_contact(body,Vector2(28,9))
	body.move_child(contact,art.get_index())
	body.set_meta(&"loose_contact",contact)
	body.set_meta(&"loose_art", art)
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	art.set_meta(&"base_size", body.body_size)
	art.set_meta(&"base_scale", art.scale)
	art.set_meta(&"base_offset", art.position)
	var pose := GroundItemPose.new()
	# Round food is resistant to spin; a vessel and ordinary prop can rock.
	var spin: float = {"food":.20,"drink":.66}.get(body.record.category,.85)
	pose.bind(art,contact,art.position,0.0,Vector2(.5,.5),spin)
	body.set_meta(&"loose_pose",pose)
	# Defaults of ordinary pocket items, including printed copies; edited values
	# remain on the same body across pickup and subsequent drops.
	var category: String = body.record.category
	var mass: float = {"food":.78,"drink":1.55}.get(category,.68)
	var spring: float = {"food":.55,"drink":.24}.get(category,.38)
	body.configure_dynamics(mass,spring)


func _step_loose_item_poses(dt: float) -> void:
	for id: String in _inventory_bodies:
		var body := _inventory_bodies[id] as EntityBody
		if not is_instance_valid(body) or body.stowed:
			continue
		var pose:GroundItemPose=body.get_meta(&"loose_pose") as GroundItemPose if body.has_meta(&"loose_pose") else null
		if pose != null:
			pose.step(dt,body.motion)


func _sync_loose_item_art(_dt: float = 0.0) -> void:
	if _wand_pose != null:
		if _ground_wand.visible and not projection.carried:
			_wand_pose.present(projection.ground_position,projection.ground_position,_wand_drop_motion,_surfaces)
		else:
			_wand_contact.hide()
	for id: String in _inventory_bodies:
		var body := _inventory_bodies[id] as EntityBody
		if not is_instance_valid(body) or body.stowed:
			continue
		var art := body.get_meta(&"loose_art",null) as Sprite2D
		var pose:GroundItemPose=body.get_meta(&"loose_pose") as GroundItemPose if body.has_meta(&"loose_pose") else null
		if not is_instance_valid(art) or pose == null:
			continue
		var ratio := body.body_size/float(art.get_meta(&"base_size"))
		pose.present(body.position,Vector2.ZERO,body.motion,body.surfaces,ratio,0.0,float(body.get_meta("window_lean",0.0)))


## The bag stores a registered physical body, not a copied card. Only the
## deliberately unlocked cursor can lift a visible ordinary living animal.
static func supports_pocket_fauna(category:String)->bool:
	return category in ["fox","turtle","cat"]

func _pocket_body(id:String)->EntityBody:
	var body:=_inventory_bodies.get(id) as EntityBody
	if is_instance_valid(body):return body
	body=entities.get_entity(id) as EntityBody
	return body if is_instance_valid(body) and supports_pocket_fauna(body.record.category) else null

func _pocket_fauna_reachable(body:EntityBody)->bool:
	if not is_instance_valid(body) or not supports_pocket_fauna(body.record.category) or window_limit or not can_pick_advanced():
		return false
	if not observer.luna_eyes_open or _underside_figure_active or body==actor or body.stowed or not body.get_parameter("alive") or body.accepts_player_input() or body.is_attached() or body.has_passenger() or body.vortex_captured or body.magic_stasis_remaining>0 or body.is_queued_for_deletion():
		return false
	if is_instance_valid(utility_artifacts) and utility_artifacts.capsule.busy():return false
	return body.motion.grounded and _hack_body_reachable(body)

func _bag_body_reachable(body:EntityBody)->bool:
	if not is_instance_valid(body):return false
	return _pocket_fauna_reachable(body) if supports_pocket_fauna(body.record.category) else (bool(body.get_parameter("pickable")) and _body_reachable(body))

func pocket_fauna_texture(id:String)->Texture2D:
	var body:=_pocket_body(id)
	if not is_instance_valid(body) or not supports_pocket_fauna(body.record.category):return null
	var visual:=_visual_for_target(id)
	return visual.texture if is_instance_valid(visual) else null

func _pocket_fauna_at(screen:Vector2)->EntityBody:
	if not hud.bag_open or window_limit or not can_pick_advanced():return null
	var closest:EntityBody
	var best:=INF
	var candidates:Array[Dictionary]=[]
	for id:String in entities.list_ids():
		var body:=entities.get_entity(id) as EntityBody
		if not _pocket_fauna_reachable(body):continue
		var art:=_visual_for_target(id)
		if not is_instance_valid(art) or art.texture==null or not art.is_visible_in_tree():continue
		var rect:=art.get_global_transform_with_canvas()*preload("res://alpha2d/scripts/meadows/meadow_ability_sockets.gd").visible_bounds(art)
		if not rect.has_point(screen):continue
		candidates.append({"body":body,"art":art})
		var distance:=screen.distance_squared_to(rect.get_center())
		if distance<best:
			best=distance
			closest=body
	# Keep the generous usual grab area and the cheap single-candidate path.
	# Only when silhouettes overlap choose painted pixels in the actual
	# y-sorted order, not the centre of a creature hidden behind another.
	if candidates.size()<2:return closest
	var painted:=_frontmost_painted_body(candidates,screen)
	return painted if is_instance_valid(painted) else closest

# Shared selection for actual overlapping painted entities. Single-target
# generous rectangles remain unchanged; only competition needs alpha.
func _frontmost_painted_body(candidates:Array[Dictionary],screen:Vector2)->EntityBody:
	var painted:EntityBody
	var painted_z:=-INF
	var painted_y:=-INF
	var painted_order:=-1
	for candidate:Dictionary in candidates:
		var body:EntityBody=candidate.body
		var art:Sprite2D=candidate.art
		if not art.is_pixel_opaque(art.get_global_transform_with_canvas().affine_inverse()*screen):continue
		var depth:float=body.z_index+art.z_index if art.z_as_relative else art.z_index
		var y:=body.global_position.y
		var order:=body.get_index()
		if painted==null or depth>painted_z or (depth==painted_z and (y>painted_y or (is_equal_approx(y,painted_y) and order>painted_order))):
			painted=body
			painted_z=depth
			painted_y=y
			painted_order=order
	return painted

func _body_at_screen(screen: Vector2) -> EntityBody:
	for id: String in _inventory_bodies:
		var body := _inventory_bodies[id] as EntityBody
		if not is_instance_valid(body) or body.stowed or not body.visible or not body.get_parameter("pickable"):
			continue
		var art := body.get_meta(&"loose_art", null) as Sprite2D
		if is_instance_valid(art):
			var hit_rect:Rect2=preload("res://alpha2d/scripts/meadows/meadow_ability_sockets.gd").visible_bounds(art) if PropForms.is_lamp(body) or PropForms.known(PropForms.form(body)) else art.get_rect()
			if hit_rect.has_point(art.get_global_transform_with_canvas().affine_inverse() * screen):
				return body
		elif Rect2(-25.0, -37.0, 50.0, 45.0).has_point(body.get_global_transform_with_canvas().affine_inverse() * screen):
			return body
	return _pocket_fauna_at(screen)


func _handle_bag_drag_button(event: InputEventMouseButton) -> bool:
	if event.pressed:
		var rewind_tap:=hud.hit(event.position)=="WAND_SLOT" and hud.active_tool()=="time-button" and is_instance_valid(utility_artifacts) and utility_artifacts.time_direction=="REWIND"
		if not _can_use_scene_controls(rewind_tap):
			return false
		var hit: String = hud.hit(event.position)
		var slot := _bag_slot_at(event.position)
		var active: String = hud.active_tool()
		var ground_tool := _showcase_tool_at(event.position)
		if hit == "WAND_SLOT" and tool_is_carried(active) \
				and (active == "wand" or (tool_showcase_enabled and ToolShowcase.GROUND_EDGE.has(active))):
			_drag_id = DRAG_WAND if active == "wand" else DRAG_PREVIEW_PREFIX + active
			_drag_slot = 0 # Equipped tool, independent of the backpack.
			_tool_press_age = 0.0
			_tool_press_pointer = event.position
		elif _ground_wand_hit(event.position):
			if not _wand_drop_motion.grounded or not _ground_tool_reachable(projection.ground_position,_wand_drop_motion.elevation):
				return true # This is a grab, not a cast or a consumable use.
			_drag_id = DRAG_WAND
			_drag_slot = -1
		elif not ground_tool.is_empty():
			var item: Dictionary = _showcase_ground[ground_tool]
			if item.has("appearance") and not item["appearance"].ready_to_use(): return true
			if not item["drop"].grounded or not _ground_tool_reachable(item["point"],item["drop"].elevation):
				return true
			_drag_id = DRAG_PREVIEW_PREFIX + ground_tool
			_drag_slot = -1
		elif not hud.bag_open:
			return false
		elif slot >= 0:
			if backpack.items[slot].is_empty() or not backpack.slot_solid(slot):
				return false
			_drag_id = backpack.items[slot]
			_drag_slot = slot
			_selection_before_drag = hud.slot_selected
			hud.slot_selected = slot
		elif hud.hit(event.position).is_empty():
			var body := _body_at_screen(event.position)
			if not is_instance_valid(body) or not _bag_body_reachable(body):
				return false
			_drag_id = body.entity_id
			_drag_slot = -1
		else:
			return false
		fire.cancel_windup()
		_drag_start = event.position
		_prepare_drag_presentation(event.position)
		return true
	if _drag_id.is_empty():
		return false
	if rift.release_dip():
		_restore_drag_selection()
		_clear_bag_drag()
		return true
	var moved := event.position.distance_to(_drag_start) >= 9.0

	if _drag_id == DRAG_WAND:
		_finish_wand_drag(event.position, moved)
	elif _drag_id.begins_with(DRAG_PREVIEW_PREFIX):
		_finish_tool_preview_drag(_drag_id.trim_prefix(DRAG_PREVIEW_PREFIX), event.position, moved)
	elif not moved and hud.dragged_item.is_empty() and _drag_slot<0:
		_clear_bag_drag()
		if not _try_world_click_hack(event.position):_try_click_move(event.position)
		return true
	elif moved or not hud.dragged_item.is_empty():
		_restore_drag_selection()
		if hud.bag_open and _can_use_scene_controls():
			_finish_bag_drag(event.position)
	var floor_tap:=not moved and _drag_slot<0 and hud.dragged_item.is_empty()
	var tool_tap:=not moved and _drag_slot<0 and _drag_id.begins_with(DRAG_PREVIEW_PREFIX)
	_clear_bag_drag()
	if tool_tap and hud.active_tool()=="wand":
		var ground_tool:=_showcase_tool_at(event.position)
		var time_targets:Dictionary={"hourglass":"HOURGLASS","time-button":"TIME_BUTTON","gravity-gun":"GRAVITY_GUN","compass":"GRAVITY_COMPASS","camera":"CAMERA"}
		if time_targets.has(ground_tool):
			_open_time_target(time_targets[ground_tool],event.position)
			return true
	if floor_tap and not _try_world_click_hack(event.position):_try_click_move(event.position)
	return true


func _configure_ground_wand_sprite(sprite: Sprite2D) -> void:
	# Both physical identities intentionally use one shared source/scale.
	# No recoloring, padding, generated replacement or HUD filter override.
	sprite.texture=WAND_GROUND_ART
	sprite.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	sprite.scale=Vector2.ONE*(WAND_GROUND_EDGE/maxf(sprite.texture.get_width(),sprite.texture.get_height()))

func _refresh_ground_wand_art() -> void:
	_configure_ground_wand_sprite(_ground_wand)


func _new_ground_wand_pose(art: Sprite2D, contact: Sprite2D) -> GroundItemPose:
	var pose := GroundItemPose.new()
	# Authored joint near the crescent/stem supports the heavier crown. Rotate
	# the unchanged master as a rigid drawing; both wand identities share it.
	pose.bind(art,contact,Vector2(0,-5),.72,Vector2(.44,.53),1.0,
		WAND_GROUND_CONTACT,true,-.88,Vector2(5,2),Vector2(.035,.955))
	return pose


func _restore_ground_wand(point: Vector2,height: float) -> void:
	loose_tools.velocities.erase(loose_tools.wand_identity(self))
	if not loose_tools.reset_contact(self,_wand_drop_motion,point,height):_wand_drop_motion.reset_on_surface(point,height)
	_wand_pose.reset()
	_ground_wand.show()
	_wand_pose.present(point,point,_wand_drop_motion,_surfaces)


func _ground_wand_hit(screen: Vector2) -> bool:
	return not wand_custody.active() and not projection.carried and _ground_wand.visible and hud.hit(screen).is_empty() \
		and _ground_wand.get_rect().has_point(_ground_wand.get_global_transform_with_canvas().affine_inverse() * screen)


func _pick_pointed_tool(screen: Vector2) -> bool:
	if not _can_use_scene_controls() or not _drag_id.is_empty() or not hud.hit(screen).is_empty():
		return false
	if _ground_wand_hit(screen):
		return _take_ground_wand()
	var id := _showcase_tool_at(screen)
	# A deployed door keeps its ordinary E interaction.
	if id.is_empty() or id==LunaDoor.ID:return false
	return _showcase_ground[id]["drop"].grounded and _pick_showcase_tool(id)


func _take_ground_wand() -> bool:
	if wand_custody.active():return false
	if not _wand_drop_motion.grounded or not _ground_tool_reachable(projection.ground_position,_wand_drop_motion.elevation):
		return false
	if not projection.pick_up_from(actor.position,WandPolicy.REACH_PX,_entity_location(actor.position)):
		return false
	loose_tools.velocities.erase(loose_tools.wand_identity(self))
	_ground_wand.hide()
	return hud.activate_tool("wand")


func _finish_wand_drag(screen: Vector2, moved: bool) -> void:
	if wand_custody.active() or not _can_use_scene_controls():
		return
	var hit: String = hud.hit(screen)
	if _drag_slot >= 0:
		if _finish_tool_tap(screen,hit):
			return
		if not moved or not hit.is_empty():
			return
		var raw := get_viewport().get_canvas_transform().affine_inverse()*screen+Vector2(0,actor.motion.elevation)
		if is_instance_valid(duplication_lake) and duplication_lake.dip_wand(raw): return
		var at:=_tool_floor_address("wand",screen)
		var point:=Vector2(at.x,at.y)
		if at.is_finite() and projection.drop_at(point, _entity_location(point)):
			_settle_wand_at(point,at.z,screen)
		return
	if not moved or not _ground_tool_reachable(projection.ground_position,_wand_drop_motion.elevation):
		return
	if hit == "WAND_SLOT":
		_take_ground_wand()
	elif hit.is_empty():
		var at:=_tool_floor_address("wand",screen)
		if at.is_finite():
			_settle_wand_at(Vector2(at.x,at.y),at.z,screen)


func _finish_tool_tap(screen: Vector2, hit: String) -> bool:
	if _tool_press_age >= TOOL_DRAG_HOLD or (hit.is_empty() and screen.distance_to(_drag_start) >= 12.0):
		return false
	if hit == "WAND_SLOT":
		hud.mouse_down(screen)
		hud.mouse_up(screen)
	return true


func _projected_drop_address(screen:Vector2)->Vector3:
	var projected:Vector2=get_viewport().get_canvas_transform().affine_inverse()*screen
	var flat:=projected+Vector2(0,actor.motion.elevation)
	var result:=Vector3(flat.x,flat.y,actor.motion.elevation)
	var best:=false
	# On ordinary floors the old reachable-placement rule is exactly
	# preserved. Only a genuinely connected incline may alter the
	# projected XY / foot height; an overhang from the side is not a ramp.
	if spatial.regions.get(actor.location_id,{}).get("ramps",[]).is_empty():return result
	for surface:Dictionary in _decks:
		var candidate:=ElevationBody.ElevationMotion.projected_point(surface,projected)
		var point:=Vector2(candidate.x,candidate.y)
		if _entity_location(point)!=actor.location_id or actor.position.distance_to(point)>WandPolicy.REACH_PX or not ElevationBody.ElevationMotion.surface_contains(surface,point):continue
		var trace:=actor.motion._ramp_trace(actor.position,point,_decks)
		if trace.is_empty() or float(trace.fraction)<1.-ElevationBody.ElevationMotion.EPSILON or absf(float(trace.height)-candidate.z)>.002:continue
		if not best or candidate.z>result.z:
			best=true
			result=candidate
	return result

func _tool_floor_address(id:String,screen:Vector2)->Vector3:
	if not screen.is_finite() or not get_viewport_rect().has_point(screen):return Vector3.INF
	var at:=_projected_drop_address(screen)
	# A placement is at the actual projected pointer, or not at all.
	# Reach, wall, support and occupied space remain physical constraints.
	return at if at.is_finite() and _tool_floor_clear(id,Vector2(at.x,at.y),at.z) else Vector3.INF

# Compatibility for the few flat-threshold callers. New placements use
# the whole address, including its actual continuous height.
func _tool_floor_point(id:String,screen:Vector2)->Vector2:
	var at:=_tool_floor_address(id,screen)
	return Vector2(at.x,at.y) if at.is_finite() else Vector2.INF


func _artifact_destination_anchor(point:Vector2,height:float,full_contact:=true)->float:
	if not point.is_finite() or not is_finite(height) or actor.position.distance_to(point)>WandPolicy.REACH_PX or not actor._clear_step(point,height):return INF
	var anchor:=loose_tools.contact_anchor(self,point,height,full_contact)
	if not is_finite(anchor):return INF
	for identity:String in entities.list_ids():
		var other:=entities.get_entity(identity) as EntityBody
		if not is_instance_valid(other) or other==actor or other.stowed:continue
		if height<other.motion.elevation+other.body_height() and other.motion.elevation<height+LooseTools.HEAD and other.position.distance_to(point)<other.foot_radius()+LooseTools.FOOT:return INF
	return anchor

func _tool_floor_clear(id: String, point: Vector2, height: float) -> bool:
	if actor.position.distance_to(point) <= actor.foot_radius() + 8.0:return false
	if id==LunaDoor.ID:
		if not _can_drop_at(actor,point,height) or (is_instance_valid(luna_door) and not luna_door.may_place_at(point,height)):return false
	elif not is_finite(_artifact_destination_anchor(point,height)):return false
	return _clear_of_ground_tools(id,point)


func _clear_of_ground_tools(id: String, point: Vector2) -> bool:
	if id != "wand" and not wand_custody.active() and not projection.carried and projection.ground_position.distance_to(point) < 18.0:
		return false
	if id!="wand-other" and is_instance_valid(wand_pair):
		var other=wand_pair.other()
		if other!=null and not other.carried and other.ground_position.distance_to(point)<18.0:return false
	for other_id: String in _showcase_ground:
		var foot: Vector2 = _showcase_ground[other_id]["point"]
		if other_id != id and foot.distance_to(point) < 18.0:
			return false
	return true


func _settle_wand_at(point: Vector2, height: float, screen: Vector2) -> void:
	loose_tools.velocities.erase(loose_tools.wand_identity(self))
	projection.ground_position = point
	projection.ground_location_id = _entity_location(point)
	_refresh_ground_wand_art()
	loose_tools.begin_release(self,_wand_drop_motion,point,height,WAND_RELEASE_LIFT)
	var held_angle: float = hud.drag_world_rotation if not hud.dragged_item.is_empty() else -.50
	_wand_pose.begin(held_angle + hud.drag_tilt,_release_lag(screen))
	_ground_wand.show()
	_wand_pose.present(point,point,_wand_drop_motion,_surfaces)


func _loose_gravity(point:=Vector2.INF,height:=0.)->float:
	return utility_artifacts.gravity_for("AFFECTS_OBJECTS",point,height) if is_instance_valid(utility_artifacts) else 1.0


func _step_ground_wand_drop(dt: float, player_step: Vector2) -> void:
	if projection.carried or not _ground_wand.visible:
		return
	var point := projection.ground_position
	if _drag_id != DRAG_WAND and projection.ground_location_id == _entity_location(actor.position):
		point = _nudge_ground_tool("wand",point,_wand_drop_motion,player_step)
		projection.ground_position = point
		projection.ground_location_id = _entity_location(point)
	_wand_drop_motion.step(point,point,dt,-ElevationBody.GRAVITY*_loose_gravity(point,_wand_drop_motion.elevation),_surfaces,WAND_REBOUND,_solid_slabs,TOOL_FOOT_RADIUS,12.)
	_wand_pose.step(dt,_wand_drop_motion)
	_wand_pose.present(point,point,_wand_drop_motion,_surfaces)


func tool_is_carried(id: String) -> bool:
	if id == "wand":
		return projection.carried
	return not _showcase_ground.has(id)


func _showcase_tool_at(screen: Vector2) -> String:
	if not tool_showcase_enabled or not hud.hit(screen).is_empty():
		return ""
	for id: String in _showcase_ground:
		var item: Dictionary = _showcase_ground[id]
		var icon: Sprite2D = item["icon"]
		if not icon.visible: continue
		var image_rect := icon.get_global_transform_with_canvas() * icon.get_rect()
		if image_rect.grow(5.0).has_point(screen):
			return id
	return ""


func _finish_tool_preview_drag(id: String, screen: Vector2, moved: bool) -> void:
	var hit: String = hud.hit(screen)
	var rewind_tap:=id=="time-button" and not moved and hit=="WAND_SLOT" and _tool_press_age<TOOL_DRAG_HOLD and is_instance_valid(utility_artifacts) and utility_artifacts.time_direction=="REWIND"
	if not tool_showcase_enabled or not _can_use_scene_controls(rewind_tap):
		return
	if _drag_slot >= 0:
		if _finish_tool_tap(screen,hit) or not moved or not hit.is_empty():
			return
		var at:=_tool_floor_address(id,screen)
		if at.is_finite():
			_place_showcase_tool(id,Vector2(at.x,at.y),at.z,_release_lag(screen),hud.drag_tilt)
		return
	if not _showcase_ground.has(id):
		return
	if not moved:return
	var item: Dictionary = _showcase_ground[id]
	if not item["drop"].grounded or not _ground_tool_reachable(item["point"],item["drop"].elevation):
		return
	if hit == "WAND_SLOT":
		_pick_showcase_tool(id)
	elif hit.is_empty():
		var at:=_tool_floor_address(id,screen)
		if at.is_finite():
			loose_tools.velocities.erase(id)
			_settle_showcase_tool(item,Vector2(at.x,at.y),at.z,_release_lag(screen),hud.drag_tilt)


func _place_showcase_tool(id: String, point: Vector2, height: float, carry_offset := Vector2.ZERO, carry_lean := 0.0, restoring := false, rift_source:Dictionary={}) -> bool:
	if not tool_showcase_enabled or id == "wand" or not ToolShowcase.GROUND_EDGE.has(id) or _showcase_ground.has(id):
		return false
	if not restoring:
		if rift_source.is_empty():
			if not _tool_floor_clear(id,point,height):return false
		elif id!=LunaDoor.ID or rift_source.get("id")!=id or not rift.source_live(rift_source) or not rift.ground_drop_safe(rift_source,point,height) or not luna_door.may_place_at(point,height) or not _clear_of_ground_tools(id,point):return false
	if restoring and (not spatial.contains(point) or not actor.motion._has_support(point,height,_decks if id==LunaDoor.ID else _surfaces,false) or not _clear_of_ground_tools(id,point)):
		return false
	# Existing saves keep their already committed supported anchor even if
	# Luna has since changed body size. New placement uses the full threshold.
	var art := hud.showcase_tool_art(id)
	if art == null:
		return false
	var anchor := Node2D.new()
	layer.add_child(anchor)
	anchor.position = point - Vector2(0,height)
	var contact := _soft_contact(anchor,Vector2(128,22) if id == LunaDoor.ID else Vector2(35,10))
	var icon := Sprite2D.new()
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	icon.texture = art
	var k: float = ToolShowcase.GROUND_EDGE[id] / maxf(art.get_width(),art.get_height())
	icon.scale = Vector2.ONE * k
	if id==LunaDoor.ID:icon.scale.x*=DoorAppearance.WIDTH_FACTOR
	var rest := 0.0 if id == "luna-door" else -.10
	var end := Vector2(0,-art.get_height()*k*(.50 if id == LunaDoor.ID else .46))
	anchor.add_child(icon)
	var item := {"node":anchor,"icon":icon,"drop":LooseTools.new_motion(),"end":end,"rest":rest}
	_showcase_ground[id] = item
	if id == LunaDoor.ID:
		var appearance := DoorAppearance.new()
		anchor.add_child(appearance)
		item["appearance"] = appearance
		appearance.bind_sprite(icon,restoring)
	else:
		var pose := GroundItemPose.new()
		pose.bind(icon,contact,end,rest,Vector2(.5,.5),.85,Vector2(35,10))
		item["pose"] = pose
	_settle_showcase_tool(item,point,height,carry_offset,carry_lean,restoring)
	if id == "time-button" and is_instance_valid(utility_artifacts):
		utility_artifacts.rewind_motion.discard_interval()
	return true


func _settle_showcase_tool(item: Dictionary, point: Vector2, height: float, carry_offset: Vector2, carry_lean: float, restoring := false) -> void:
	if not restoring and item.has("appearance") and is_instance_valid(luna_door) and luna_door.addresses.active():
		luna_door.addresses.close()
	item["point"] = point
	item["height"] = height
	item["node"].position = point - Vector2(0,height)
	if item.has("appearance"):
		item["drop"].reset_on_surface(point,height)
		item["offset"] = Vector2.ZERO
		item["lean"] = 0.0
		item["appearance"].begin(restoring)
		return
	var pose := item["pose"] as GroundItemPose
	if restoring:
		item["drop"].reset_on_surface(point,height)
		pose.reset()
	else:
		loose_tools.begin_release(self,item["drop"],point,height,TOOL_RELEASE_LIFT)
		pose.begin(float(item["rest"])+carry_lean,carry_offset)
	pose.present(point,Vector2.ZERO,item["drop"],_surfaces,1.0,height)


func _nudge_ground_tool(id: String, point: Vector2, drop: DropMotion, player_step: Vector2) -> Vector2:
	if id == LunaDoor.ID:
		return point
	if not drop.grounded or not actor.motion.grounded or absf(drop.elevation-actor.motion.elevation) > 4.0 \
			or not player_step.is_finite() or player_step.length_squared() > 196.0:
		return point
	var gap: Vector2 = point - actor.position
	var axis := gap.normalized() if not gap.is_zero_approx() else player_step.normalized()
	var overlap: float = actor.foot_radius() + TOOL_FOOT_RADIUS - gap.length()
	var advance := minf(overlap,player_step.dot(axis))
	if advance > .01:
		var nudged := point + axis * advance
		var height:=drop.elevation
		var trace:=drop._ramp_trace(point,nudged,_surfaces)
		if not trace.is_empty():
			if float(trace.fraction)<1.-ElevationBody.ElevationMotion.EPSILON:return point
			height=float(trace.height)
		var anchor:=_artifact_destination_anchor(nudged,height,false)
		if is_finite(anchor) and _clear_of_ground_tools(id,nudged):
			drop.reset_on_surface(nudged,height)
			drop._safe_elevation=anchor
			return nudged
	return point


func _step_showcase_tools(dt: float, player_step: Vector2) -> void:
	for id: String in _showcase_ground:
		var item: Dictionary = _showcase_ground[id]
		var drop := item["drop"] as DropMotion
		var point: Vector2 = item["point"]
		if item.has("appearance"):
			item["appearance"].tick(dt,_drag_id == DRAG_PREVIEW_PREFIX + id)
			continue
		var capsule_transfer:bool=id=="tamagotchi" and utility_artifacts.capsule.busy()
		if _drag_id != DRAG_PREVIEW_PREFIX + id and not capsule_transfer:
			var nudged:=_nudge_ground_tool(id,point,drop,player_step)
			if nudged!=point:
				point=nudged
				item["point"] = point
				# A slope changes the support immediately, even when the
				# same tick's inverted gravity lifts this artifact.
				item["height"] = drop.elevation
				item["node"].position = point - Vector2(0,float(item["height"]))
		var gravity:=_loose_gravity(point,drop.elevation)
		if capsule_transfer or (id=="compass" and gravity<0. and rift.compass_field(point,drop.elevation)):gravity=1.
		var rebound:=.48 if id=="tamagotchi" and rift.capsule_scene_active() else .25
		drop.step(point,point,dt,-ElevationBody.GRAVITY*gravity,_surfaces,rebound,_solid_slabs,TOOL_FOOT_RADIUS,12.)
		if drop.grounded and not is_equal_approx(drop.elevation,float(item.height)):
			item.height=drop.elevation
			item.node.position=point-Vector2(0,drop.elevation)
		var pose := item["pose"] as GroundItemPose
		pose.step(dt,drop)
		pose.present(point,Vector2.ZERO,drop,_surfaces,1.0,float(item["height"]))


func _ground_tool_reachable(point: Vector2, elevation: float) -> bool:
	var gap := point - actor.position
	var height := elevation - actor.motion.elevation
	return Vector3(gap.x,gap.y,height).length_squared() <= pow(WandPolicy.REACH_PX,2.0) \
		and actor._clear_step(point, actor.motion.elevation)


func _pick_showcase_tool(id: String) -> bool:
	if not tool_showcase_enabled or not _showcase_ground.has(id) or id not in hud.available_tools:
		return false
	var item: Dictionary = _showcase_ground[id]
	if item.has("appearance") and not item["appearance"].ready_to_use(): return false
	var position_2d: Vector2 = item["point"]
	if not _ground_tool_reachable(position_2d,item["drop"].elevation):
		return false
	if id==LunaDoor.ID and is_instance_valid(luna_door) and luna_door.addresses.active():luna_door.addresses.close()
	_showcase_ground.erase(id)
	loose_tools.velocities.erase(id)
	item["node"].queue_free()
	# The active slot is a selection, not ownership. The previous tool stays
	# carried and selectable in the bank; only this floor entry was removed.
	return hud.activate_tool(id)


func _store_pocket_body(body:EntityBody,destination:int)->bool:
	if not is_instance_valid(body) or body.stowed or not _bag_body_reachable(body) or not backpack.slot_solid(destination) or not backpack.items[destination].is_empty():return false
	backpack.items[destination]=body.entity_id
	body.set_stowed(true)
	_forget_item_portal_trace(body)
	if not supports_pocket_fauna(body.record.category) and is_instance_valid(notebook):notebook.on_item_picked_up(body)
	hud.slot_selected=destination
	_refresh_bag()
	return true


func _finish_bag_drag(screen: Vector2) -> void:
	var body := _pocket_body(_drag_id)
	if not is_instance_valid(body):
		return
	var destination := _bag_slot_at(screen)
	if destination >= 0:
		if not backpack.slot_solid(destination) or destination == _drag_slot:
			return
		if _drag_slot >= 0 and backpack.items[_drag_slot] == _drag_id and body.stowed:
			var occupant: String = backpack.items[destination]
			backpack.items[destination] = _drag_id
			backpack.items[_drag_slot] = occupant
		elif _drag_slot == -1 and backpack.items[destination].is_empty() and _bag_body_reachable(body):
			if not _store_pocket_body(body,destination):return
		else:
			return
		hud.slot_selected = destination
	elif hud.hit(screen).is_empty():
		var from_bag := _drag_slot >= 0 and backpack.items[_drag_slot] == _drag_id and body.stowed
		var from_floor := _drag_slot == -1 and _bag_body_reachable(body)
		if not (from_bag or from_floor):
			return
		var at:=_projected_drop_address(screen)
		var point:=Vector2(at.x,at.y)
		var height:=float(at.z)
		if supports_pocket_fauna(body.record.category):
			# Same dry supported clearance contract as other creature travel.
			if _entity_location(point)!=actor.location_id or not _can_drop_at(body,point,height):return
			if not body.motion.start_on_safe_support(point,height,body.surfaces):return
			_forget_item_portal_trace(body)
			body.position=point
			body.location_id=actor.location_id
			body.autonomous_destination=Vector2.INF
			body.ambient_destination=Vector2.INF
			body._impulse_velocity=Vector2.ZERO
			body.velocity=Vector2.ZERO
			body._sync_projection()
			if from_bag:
				body.set_stowed(false)
				backpack.items[_drag_slot]=""
				hud.slot_selected=-1
			sync_location_recovery(body)
			_refresh_bag()
			return
		if is_instance_valid(duplication_lake) and duplication_lake.dip_item(body,point):
			if from_bag:
				backpack.items[_drag_slot]=""
				hud.slot_selected=-1
			_refresh_bag()
			return
		var landing:=_reachable_pocket_drop(body,point,height)
		if not landing.is_finite():return
		point=Vector2(landing.x,landing.y)
		height=landing.z
		_forget_item_portal_trace(body)
		body.position = point
		body.location_id = _entity_location(point)
		body.motion.reset_on_surface(point, height)
		if from_bag:
			body.set_stowed(false)
			backpack.items[_drag_slot] = ""
			hud.slot_selected = -1
		body.motion.landing_contact = Vector3.INF
		_launch_pocket_drop(body,point,height,screen)
		body._sync_projection()
	else:
		return
	_refresh_bag()


# A discontinuous relocation must not count as footsteps or sweep loose
# tools across the segment between the two endpoints.
func settle_travel_camera() -> void:
	_update_camera()
	# Do not pan across skipped terrain or disturb a separately observed subject.
	if utility_artifacts.camera_locked or camera_subject() != actor:
		return
	var gap := (cam.get_screen_center_position() - cam.position) * cam.zoom
	if gap.length() > get_viewport_rect().size.y * 0.20:
		cam.reset_smoothing()
		cam.force_update_scroll()


func reset_player_travel_trace() -> void:
	if is_instance_valid(click_walk):click_walk.cancel()
	_landing_jump_until = -1
	bridge_hesitation.reset_trace()
	player_life.clear_abyss()
	if is_instance_valid(meta_host):meta_host.invalidate_frame_crossing()
	_prev=actor.position
	_tool_last_player_position=actor.position
	_gait=0.0


func _forget_item_portal_trace(body: EntityBody) -> void:
	if is_instance_valid(utility_artifacts):
		utility_artifacts.portals.forget_traveler(body)


## Direct dragging means the actual cursor's legal floor address. Never
## silently shorten it to arm's reach or slide it past a blocking creature.
## Physical thrown potions will own their separate flight/impact law.
func _reachable_pocket_drop(body: EntityBody, point: Vector2, height: float) -> Vector3:
	if not point.is_finite() or not is_finite(height):return Vector3.INF
	var offset := point - actor.position
	var distance := offset.length()
	if distance>WandPolicy.REACH_PX or not _can_drop_at(body,point,height):return Vector3.INF
	var direction := offset.normalized()
	# Retain the continuous reach corridor: an otherwise legal endpoint
	# behind a living blocker cannot teleport through that body.
	for other in entities.live_entities_in_order():
		if not other is EntityBody or other==actor or other==body or other.stowed or not other.get_parameter("alive"):continue
		var delta:Vector2=other.position-actor.position
		var along:=direction.dot(delta)
		if along<=0.:continue
		var radius:float=body.foot_radius()+other.foot_radius()
		var chord:=radius*radius-pow(direction.cross(delta),2.)
		if chord<=0.:continue
		var entry:=along-sqrt(chord)
		if entry>=distance:continue
		var lift:=lerpf(actor.motion.elevation,height,clampf(entry/maxf(distance,.01),0.,1.))+_pocket_release_lift(body)
		if lift<other.motion.elevation+other.body_height() and lift+body.body_height()>other.motion.elevation:return Vector3.INF
	return Vector3(point.x,point.y,height)


func _pocket_release_lift(body: EntityBody) -> float:
	return 10.0 if body.record.category == "drink" else 13.0


func _launch_pocket_drop(body: EntityBody, point: Vector2, height: float, screen: Vector2,extra_lift:=0.) -> void:
	var gravity := float(body.get_parameter("gravity_scale"))
	var art := body.get_meta(&"loose_art",null) as Sprite2D
	var pose:GroundItemPose=body.get_meta(&"loose_pose") as GroundItemPose if body.has_meta(&"loose_pose") else null
	if is_instance_valid(art) and pose != null:
		var ratio := body.body_size/float(art.get_meta(&"base_size"))
		pose.begin(hud.drag_tilt,_release_lag(screen),ratio)
	if is_instance_valid(notebook):
		notebook.on_item_thrown(body)
	if gravity <= 0.0:
		# The original no-gravity case still stays on the validated support.
		if is_instance_valid(notebook):
			notebook.on_item_landed(body)
		if body.has_meta(Rift.Puddles.SHATTER_META):
			body.remove_meta(Rift.Puddles.SHATTER_META)
			rift.puddles.spill(body)
			_destroy_spilled_vial(body)
		return
	_start_downward_drop(body.motion,point,height,_pocket_release_lift(body)+maxf(0.,extra_lift))
	_pending_item_landings[body.entity_id] = body
	_sync_loose_item_art()


func _step_item_landings() -> void:
	for id: String in _pending_item_landings.keys():
		var body := _pending_item_landings[id] as EntityBody
		if not is_instance_valid(body) or body.stowed:
			_pending_item_landings.erase(id)
			if is_instance_valid(body) and body.has_meta(Rift.Puddles.SHATTER_META):body.remove_meta(Rift.Puddles.SHATTER_META)
		elif body.motion.landing_contact.is_finite() or body.motion.grounded:
			_pending_item_landings.erase(id)
			if is_instance_valid(notebook):
				notebook.on_item_landed(body)
			if body.has_meta(Rift.Puddles.SHATTER_META):
				body.remove_meta(Rift.Puddles.SHATTER_META)
				rift.puddles.spill(body)
				_destroy_spilled_vial(body)


func _destroy_spilled_vial(body:EntityBody)->void:
	if not is_instance_valid(body) or body.stowed or body.record.category!="drink":return
	var id:String=body.entity_id
	_pending_item_landings.erase(id)
	_inventory_bodies.erase(id)
	_consumables.erase(id)
	hud.instance_item_art.erase(id)
	fire.untrack_body(body)
	entities.unregister_entity(id)
	rift.forget_body(id)
	body.hide()
	body.set_physics_process(false)
	body.queue_free()


func _can_drop_at(body: EntityBody, point: Vector2, height: float, reach_limit := WandPolicy.REACH_PX, origin:EntityBody=null,planned_head:=-1.) -> bool:
	if origin==null:origin=actor
	if not is_instance_valid(body) or not is_instance_valid(origin) or not point.is_finite():return false
	var fits:=body.fits_walls_at(point,height,body.foot_radius()) if planned_head<0. else ElevationBody.clears_walls(point,height,body.foot_radius(),body.walls,planned_head)
	if not spatial.contains(point) or origin.position.distance_to(point) > reach_limit \
		or not body.motion._has_support(point, height, _decks, true) or not body._is_dry(point, height) \
		or not fits or not origin._clear_step(point, height):
		return false
	for id in entities.list_ids():
		var other := entities.get_entity(id) as EntityBody
		if not is_instance_valid(other) or other==body or other.stowed:continue
		var vertical_overlap:=absf(other.motion.elevation-height)<other.body_height()
		if planned_head>=0.:
			vertical_overlap=height<other.motion.elevation+other.body_height() and other.motion.elevation<height+planned_head
		elif body.is_squeezed():
			vertical_overlap=vertical_overlap or (height<other.motion.elevation+other.body_height() and other.motion.elevation<height+body.body_size*body.BODY_HEIGHT)
		if vertical_overlap and other.position.distance_to(point)<other.foot_radius()+body.foot_radius():return false
	return true


func _body_reachable(body: EntityBody) -> bool:
	var gap := body.position - actor.position
	var height: float = body.motion.elevation - actor.motion.elevation
	return not body.stowed and body.visible and body.motion.grounded \
		and body.get_world_location_id() == _entity_location(actor.position) \
		and Vector3(gap.x, gap.y, height).length_squared() <= pow(WandPolicy.REACH_PX, 2.0) \
		and actor._clear_step(body.position, body.motion.elevation, body)


func _item_is_in_front(body: EntityBody) -> bool:
	var direction := Visual.DIRECTIONS.find(moon.direction)
	var gap := body.position - actor.position
	return direction >= 0 and not gap.is_zero_approx() and _body_reachable(body) \
		and Vector2.from_angle(direction * PI / 4.0).dot(gap.normalized()) >= .70


func _drive_source_choices(body: EntityBody) -> Array[Dictionary]:
	var options: Array[Dictionary] = [
		{"name":"Никто","value":"NONE"}, {"name":"Игрок","value":"PLAYER"}
	]
	for id: String in entities.list_ids():
		var other := entities.get_entity(id) as EntityBody
		if not is_instance_valid(other) or other == actor or not other._can_act() \
				or not other.visible or other.is_attached() or not body.can_mirror(other):
			continue
		var visual := _visual_for_target(id)
		if not is_instance_valid(visual) or not get_viewport_rect().intersects(
				visual.get_global_transform_with_canvas() * visual.get_rect()):
			continue
		options.append({"name":other.record.display_name,"value":"MIRROR:" + id})
	if not body.mirror_source_id.is_empty():
		var assigned := "MIRROR:" + body.mirror_source_id
		if not options.any(func(option): return option["value"] == assigned):
			options.append({"name":"Вне экрана","value":assigned,"disabled":true})
	return options


func _wand_edit_reach(target: EntityBody) -> float:
	return ReflectedCast.LEASE_REACH if is_instance_valid(reflected_cast) and reflected_cast.lease_valid(target) else MEADOW_HACK_REACH


func _hack_body_visible(body: EntityBody) -> bool:
	if not is_instance_valid(body) or body == actor or body.stowed or not body.is_visible_in_tree() or body.has_meta(&"antimemetic_fixed"):
		return false
	if body.has_meta(&"antimemetic_physical") and (not is_instance_valid(utility_artifacts) or not utility_artifacts.antimemetic.can_perceive(body)):return false
	# A loose prop can keep its physics body while its sprite is hidden.
	if body.has_meta(&"loose_art"):
		var art := body.get_meta(&"loose_art") as Sprite2D
		return is_instance_valid(art) and art.is_visible_in_tree() and art.texture != null
	return true


func _hack_body_reachable(body: EntityBody) -> bool:
	if not is_instance_valid(actor) or not _hack_body_visible(body) \
			or body.get_world_location_id() != _entity_location(actor.position):
		return false
	if is_instance_valid(reflected_cast) and reflected_cast.lease_valid(body):return true
	var gap := body.position - actor.position
	var height: float = body.motion.elevation - actor.motion.elevation
	if Vector3(gap.x, gap.y, height).length_squared() > MEADOW_HACK_REACH * MEADOW_HACK_REACH:
		return false
	# Keep physical boundaries. Facing, contact distance, and whether the fox
	# happens to be between two steps don't decide if the wand can see it.
	return actor._clear_step(body.position, minf(actor.motion.elevation, body.motion.elevation), body)


func _hack_pick_rect(body: EntityBody) -> Rect2:
	var canvas := get_viewport().get_canvas_transform()
	var foot := canvas * (body.global_position - Vector2(0, body.motion.elevation))
	# Crop transparent sprite padding from the comfortable pick area. Use
	# the physical size as a stable fallback during animation/cel changes.
	var w := maxf(body.foot_radius() * 2.0, 20.0)
	var h := maxf(body.body_height(), 26.0)
	var rect := Rect2(foot - Vector2(w * 0.5, h), Vector2(w, h))
	var art := _visual_for_target(body.entity_id)
	if is_instance_valid(art) and art.is_visible_in_tree():
		var drawn := art.get_global_transform_with_canvas() * art.get_rect()
		# Known authored objects have an intentional silhouette (a tall
		# lamp's head, for example), not a padded animated character cel.
		# Use the alpha bounds at the real transform; reach remains physical.
		if body is NamedHeroBody:
			return rect.merge(drawn).grow(MEADOW_HACK_PICK_MARGIN) if get_viewport_rect().intersects(drawn) else Rect2()
		if PropForms.is_lamp(body) or PropForms.known(PropForms.form(body)):
			drawn=art.get_global_transform_with_canvas()*preload("res://alpha2d/scripts/meadows/meadow_ability_sockets.gd").visible_bounds(art)
			return rect.merge(drawn).grow(MEADOW_HACK_PICK_MARGIN) if get_viewport_rect().intersects(drawn) else Rect2()
		# Pointer padding helps aim, but cannot make an offscreen sprite selectable.
		if not get_viewport_rect().intersects(drawn):
			return Rect2()
		# Include the head/tail silhouette without capturing an entire large
		# padded canvas at the edges of a cel.
		var bounded := drawn.intersection(rect.grow(maxf(w, h) * 0.55))
		if bounded.has_area():
			rect = rect.merge(bounded)
	elif not get_viewport_rect().intersects(rect):
		return Rect2()
	return rect.grow(MEADOW_HACK_PICK_MARGIN)


# Use the same physical access check at the time of writing, not only
# when the target picker builds its readout.
func get_wand_editor_tabs(target_id:String)->Dictionary:
	var named:=entities.get_entity(target_id) as EntityBody
	if named is NamedHeroBody:return _ordinary_item_spec(named).get("tabs",{})
	return super.get_wand_editor_tabs(target_id)

func request_wand_parameter_edit(target_id: String, parameter_id: String, value: Variant) -> bool:
	var body := entities.get_entity(target_id) as EntityBody
	if is_instance_valid(body) and NamedHeroes.is_named(body.record.category) and not Parameters.storage_id(parameter_id) in NamedHeroes.FIELDS:return false
	return _hack_body_reachable(body) and super.request_wand_parameter_edit(target_id, parameter_id, value)


# The floor wand is the real corrupt physical emitter. No pretend carried
# projection, no actor/HUD/permission escalation, and same command history.
func rift_ground_wand_edit(source:Dictionary,body:EntityBody,key:String,value:Variant)->bool:
	if source.get("id") not in ["wand","wand-copy"] or not rift.source_live(source) or not _hack_body_visible(body) or body.is_attached() or body.has_passenger():return false
	if body.record.category not in ["player","fox","turtle","cat","food","drink","prop"] or key not in ["size","mass","speed","gravity_scale","bounciness"] or access.wand_mode not in ["PLAYFUL","DEVELOPER"]:return false
	if not body.can_edit_parameter(key) or not rift.ground_line(source,body.position,body.motion.elevation,MEADOW_HACK_REACH):return false
	return commands.execute_set(body,key,value,actor.entity_id,"wand:rift-ground")


func _ordinary_item_spec(body: EntityBody) -> Dictionary:
	if not projection.carried or hud.active_tool() != "wand" or not _hack_body_reachable(body):
		return {}
	if body == actor:
		return {}
	if NamedHeroes.is_named(body.record.category):
		var fields:Array[Dictionary]=[]
		for key:String in NamedHeroes.FIELDS:
			if not body.can_edit_parameter(key) or not wand_policy.authorize(actor,body,_entity_location(actor.position),projection,access,parameters,key,MEADOW_HACK_REACH):continue
			var field:Dictionary=parameters.get_spec(body.record.category,key).duplicate()
			field["value"]=body.get_parameter(key)
			_add_arcade_dial(field,body)
			fields.append(field)
		return {"title":body.record.display_name,"portrait":NamedHeroes.portrait(NamedHeroes.key_for(body.record.category)),"tabs":{"Физика":fields}} if not fields.is_empty() else {}
	var tabs := {}
	var drive_source := {}
	for tab: String in Parameters.EDITOR_TABS:
		if tab in ["Облик","Отношения"]:
			continue # Repainting is the Remote's job; relations use a separate card view.
		var applicable: Array[Dictionary] = []
		var keys: Array = Parameters.EDITOR_TABS[tab].duplicate()
		if tab == "Физика":
			keys.push_front("speed") # Physical locomotion speed, not an AI decision.
			keys.push_front("size")
		elif tab == "Поведение":
			keys.erase("speed")
		for key: String in keys:
			if key in ["target_group","sense_range","follow_distance"]:
				continue # Relations use cards; target is nested under the applicable behavior.
			# Loose objects use the same physical fields as fauna. Food retains its own use fields.
			if _inventory_bodies.has(body.entity_id) and PropForms.form(body).is_empty() and not PropForms.is_lamp(body) and key not in ["size", "mass", "bounciness", "gravity_scale", "edible", "portions"]:
				continue
			if key in Parameters.FOX_FIELDS or not body.can_edit_parameter(key):
				continue
			if not wand_policy.authorize(actor, body, _entity_location(actor.position), projection, access, parameters, key, MEADOW_HACK_REACH):
				continue
			var field: Dictionary = parameters.get_spec(body.record.category, key).duplicate()
			field["value"] = body.get_parameter(key)
			_add_arcade_dial(field,body)
			if key == "control_source":
				if not body.get_parameter("alive"):
					continue # Inanimate props still need to be brought to life before they can walk.
				field["choices"] = _drive_source_choices(body)
				if not body.mirror_source_id.is_empty():
					field["value"] = "MIRROR:" + body.mirror_source_id
				drive_source = field
				if body.get_parameter("ai_enabled"):
					continue
			if key == "size": field["label"] = "SIZE"
			if key == "behavior_mode":
				for choice: Dictionary in field["choices"]:
					choice["name"] = {"WANDER":"Гуляет","IDLE":"Стоит","FOLLOW":"Следует",
						"CHASE":"Догоняет","ATTACK":"Атакует","FLEE":"Убегает","AUTO":"По ситуации"}.get(choice["value"],choice["name"])
				if body.can_edit_parameter("target_group") \
						and wand_policy.authorize(actor,body,_entity_location(actor.position),projection,access,parameters,"target_group",MEADOW_HACK_REACH):
					var target_spec := parameters.get_spec(body.record.category,"target_group")
					target_spec["value"] = body.get_parameter("target_group")
					field["focus_target"] = target_spec
			applicable.append(field)
		if not applicable.is_empty():
			tabs[tab] = applicable
	if tabs.is_empty(): return {}
	var schema := {"title":str(ITEM_NAMES.get(body.entity_id,body.record.display_name)),"tabs":tabs}
	if not drive_source.is_empty():
		schema["drive_source"] = drive_source
	if body.uses_relation_cards and body.can_edit_parameter("luna_relation") \
			and wand_policy.authorize(actor,body,_entity_location(actor.position),projection,access,parameters,"luna_relation",MEADOW_HACK_REACH):
		schema["relationships"] = body.relation_cards()
		var relation_targets := _relation_targets(body)
		schema["relation_targets"] = relation_targets
		var relation_icons := {}
		for key: String in relation_targets:
			var icon := SharedIcons.species(key)
			if icon != null:
				relation_icons[key] = icon
		schema["relation_icons"] = relation_icons
	if body.record.category=="emot":
		var emot_art:=_visual_for_target(body.entity_id)
		if is_instance_valid(emot_art):schema["portrait"]=emot_art.texture
	elif _ambient_patrols.has(body.entity_id):
		schema["portrait"] = FOX_PORTRAIT if body.record.category == "fox" else TURTLE_CELS[0]
		schema["subtitle"] = "Луговая фауна"
	elif _inventory_bodies.has(body.entity_id):
		var art := body.get_meta(&"loose_art",null) as Sprite2D
		if is_instance_valid(art):
			schema["portrait"] = art.texture
	return schema


const RELATION_TARGET_NAMES := {"LUNA":"Луна","fox":"Лисы","turtle":"Черепахи","cat":"Коты","emot":"Эмоты"}


func _relation_targets(body: EntityBody) -> Dictionary:
	var cards := body.relation_cards()
	var choices := {"LUNA":RELATION_TARGET_NAMES["LUNA"]}
	for key: String in cards:
		if RELATION_TARGET_NAMES.has(key) or choices.has(key):
			choices[key] = RELATION_TARGET_NAMES.get(key,key)
	for id: String in entities.list_ids():
		var other := entities.get_entity(id) as EntityBody
		if is_instance_valid(other) and other.uses_relation_cards and not other.stowed:
			# A card must not reveal a previously unseen antimemetic species.
			if other.record.category=="emot" and not utility_artifacts.antimemetic.can_perceive(other):continue
			var key: String = other.record.category
			choices[key] = RELATION_TARGET_NAMES.get(key, other.record.display_name)
	return choices


func _pick_ordinary_item(pointer: Vector2) -> EntityBody:
	if not _can_use_scene_controls() or not projection.carried or hud.active_tool() != "wand" \
			or not get_viewport_rect().has_point(pointer) or not hud.hit(pointer).is_empty():
		return null
	var chosen: EntityBody
	var best_pointer := INF
	var reach_sq := MEADOW_HACK_CLICK_REACH * MEADOW_HACK_CLICK_REACH
	for id: String in entities.list_ids():
		var body := entities.get_entity(id) as EntityBody
		if not _hack_body_visible(body):
			continue
		var gap := body.position - actor.position
		var height: float = body.motion.elevation - actor.motion.elevation
		if Vector3(gap.x, gap.y, height).length_squared() > reach_sq:
			continue
		var rect := _hack_pick_rect(body)
		if not rect.has_area() or not rect.has_point(pointer) or not _hack_body_reachable(body):
			continue
		var pointer_distance := pointer.distance_squared_to(rect.get_center())
		if pointer_distance < best_pointer:
			best_pointer = pointer_distance
			chosen = body
	return chosen


func _open_ordinary_item(pointer: Vector2) -> bool:
	return _open_ordinary_body(_pick_ordinary_item(pointer))


func _open_ordinary_body(chosen: EntityBody) -> bool:
	var spec := _ordinary_item_spec(chosen)
	if spec.is_empty() or not pause_world.begin(Pause.EDITOR, layer, actor):
		return false
	fire.cancel_windup()
	_cancel_bag_drag()
	_ordinary_target = true
	_target = chosen.entity_id
	hud.target = ""
	set_hack_backdrop(true)
	# The wand belongs to the actual authored cast cel, not a floating icon.
	# Show it for the deliberately opened hack editor only; no idle wand.
	var wand_pose:=active_character_key()=="LUNA" and actor.motion.grounded and not actor.is_attached() and not actor.has_passenger()
	if wand_pose:
		var heading:Vector2=chosen.position-actor.position
		var facing:StringName=moon.direction if heading.length_squared()<.01 else moon.DIRECTIONS[posmod(roundi(heading.angle()/(PI/4.)),8)]
		moon.show_cast(facing,moon.CAST_LEVEL,actor.motion.elevation)
	_open_window(_target, spec, chosen.get_global_transform_with_canvas().origin + Vector2(0, -18),wand_pose)
	return true


func _can_wand_fauna_action(body: EntityBody) -> bool:
	if alpha_embedded:return false
	return _ordinary_target and _hack_body_reachable(body) and body.entity_id == _target \
		and pause_world.mode == Pause.EDITOR and projection.carried and hud.active_tool() == "wand" \
		and (body is NamedHeroBody or body.record.category in ["fox", "turtle", "cat"]) and not body.is_queued_for_deletion() \
		and body.motion.grounded and not body.is_attached() and not body.has_passenger() \
		and body.companion_owner.is_empty() and not body.accepts_player_input() \
		and _visual_for_target(body.entity_id) != null


func _next_named_copy_id(body:EntityBody)->String:
	var key:=NamedHeroes.key_for(body.record.category)
	for i in range(1,NamedHeroes.MAX_COPIES+1):
		var id:=NamedHeroes.copy_id(key,i)
		if entities.get_entity(id)==null:return id
	return ""

func _next_wand_fauna_copy_id() -> String:
	for slot in range(1, MEADOW_FAUNA_COPY_LIMIT + 1):
		var id := MEADOW_FAUNA_COPY_PREFIX + str(slot)
		if entities.get_entity(id) == null:
			return id
	return ""


func _copy_wand_fauna(id: String) -> void:
	var source := entities.get_entity(id) as EntityBody
	if not _can_wand_fauna_action(source) or not source.get_parameter("alive"):
		return
	var copy_id := _next_named_copy_id(source) if source is NamedHeroBody else _next_wand_fauna_copy_id()
	if copy_id.is_empty() or entities.count_live() >= _entity_limit():
		return
	var kind := str(source.record.category)
	var radius := maxf(42.0, source.foot_radius() * 2.0 + 8.0)
	var toward := (source.position - actor.position).normalized()
	if toward.is_zero_approx():
		toward = Vector2.RIGHT
	for angle in [0.0, PI/4.0, -PI/4.0, PI/2.0, -PI/2.0, PI]:
		var point := source.position + toward.rotated(angle) * radius
		# Never create across a wall, off a ledge or on top of another body.
		if not spatial.contains(point) or _entity_location(point) != source.location_id \
				or not source._clear_step(point, source.motion.elevation):
			continue
		if source is NamedHeroBody:
			var named:=spawn_named_hero(NamedHeroes.key_for(kind),point,source.motion.elevation,copy_id)
			if not is_instance_valid(named):continue
			if not named.set_parameter("size",source.get_parameter("size")):
				fire.untrack_body(named)
				entities.unregister_entity(copy_id)
				named.free()
				continue
			for key:String in NamedHeroes.FIELDS:
				if key!="size":named.set_parameter(key,source.get_parameter(key))
			close_target()
			return
		var copy := spawn_entity({"id":copy_id,"category":kind,"label":source.record.display_name,
			"material":source.get_parameter("material")},point,source.motion.elevation)
		if not is_instance_valid(copy):
			continue
		if not copy.set_parameter("size",source.get_parameter("size")):
			entities.unregister_entity(copy_id)
			copy.free()
			continue
		# Copy ordinary physical/behavior fields and appearance. Never a rare
		# module, ownership, installed script, mirror or player-control lease.
		for field in ["mass","gravity_scale","bounciness","speed","color","pickable","rideable",
				"ai_enabled","behavior_mode","luna_relation"]:
			copy.set_parameter(field,source.get_parameter(field))
		copy.reparent(layer,true)
		if kind == "cat":
			_add_cat_visual(copy)
		else:
			copy._marker.hide()
			copy.self_modulate.a = 0.0
			copy.birth_point = point
			var shadow := _soft_contact(copy,Vector2(50,14))
			shadow.position = Vector2(0,1.0)
			copy.set_meta(&"meadow_ground_contact",shadow)
			var path := [point,point+Vector2(40,0),point+Vector2(16,28)]
			for i in range(1,path.size()):
				if not spatial.contains(path[i]) or not copy._clear_step(path[i],copy.motion.elevation):
					path[i] = point
			_ambient_patrols[copy_id] = {"body":copy,"kind":kind,"path":path,"leg":1,
				"rest":.9,"rest_between_legs":1.3}
			var visual := _add_fauna_visual(copy,kind)
			var original := _visual_for_target(id) as FaunaSprite
			if is_instance_valid(original):
				visual.coat_palettes = original.coat_palettes.duplicate(true)
				visual.coat_cooling = original.coat_cooling.duplicate()
				var palette := original.coat_palette
				if palette == &"blend":
					# Preserve the actual painted palette without linking the two
					# materials or copying transient rain/freeze/animation uniforms.
					var source_material := original.material as ShaderMaterial
					var swatches: Array[Color] = []
					var count := 9 if original.coat_mask_has_trim else 6
					for i in count:
						swatches.append(source_material.get_shader_parameter(FaunaSprite.COAT_SLOTS[i]))
					visual.coat_palettes[palette] = swatches
					visual.coat_cooling[palette] = source_material.get_shader_parameter(&"cream_cooling")
				visual.set_coat_palette(palette)
		fire.track_body(copy,_visual_for_target(copy_id))
		close_target()
		return
	editor.reject_value("size", "Рядом нет места для копии.")


func _delete_wand_fauna(id: String) -> void:
	var body := entities.get_entity(id) as EntityBody
	if not _can_wand_fauna_action(body):
		return
	if body is NamedHeroBody:
		var key:=NamedHeroes.key_for(body.record.category)
		if key in ["oni","yuki","miya"]:
			var expression:Texture2D=DialoguePortraits.expression(DialoguePortraits.speaker_for_hero(key),"stern")
			if expression==null:expression=NamedHeroes.portrait(key)
			editor.show_detached_named_reaction(body.record.display_name,expression,NamedHeroes.DELETE_LINES[key])
			close_target()
			if key=="miya":NamedHackReactions.begin_miya(self,body)
			else:body.begin_hack_warning(actor.position)
		else:
			var expression:Texture2D=DialoguePortraits.expression(DialoguePortraits.speaker_for_hero(key),"concerned")
			if expression==null:expression=NamedHeroes.portrait(key)
			editor.show_named_reaction(body.record.display_name,expression,NamedHeroes.DELETE_LINES[key])
			if key=="ori" and body.begin_hack_warning(actor.position):
				var art=body.get_meta(&"named_hero_visual")
				var look:Vector2=body.hack_warning_face
				var shown:=_shown_body_size(body)
				if not art.present_hack_warning(look,body.motion.elevation,shown,body.visual_squeeze_ratio(shown)):
					art.step(Vector2.ZERO,look,true,body.motion.elevation,shown,body.visual_squeeze_ratio(shown))
		return
	close_target()
	_ambient_patrols.erase(id)
	_health_known.erase(body.get_instance_id())
	fire.untrack_body(body)
	entities.unregister_entity(id)
	body.hide()
	body.process_mode = Node.PROCESS_MODE_DISABLED
	body.queue_free()

func _commit_ordinary_item(id: String, values: Dictionary) -> bool:
	if id != _target or pause_world.mode != Pause.EDITOR:
		return false
	var body := entities.get_entity(id) as EntityBody
	var spec := _ordinary_item_spec(body)
	if spec.is_empty():
		return false
	if body is NamedHeroBody:
		for key:String in values:
			if not key in NamedHeroes.FIELDS:return false
	if values.has("control_source") and bool(values.get("ai_enabled",body.get_parameter("ai_enabled"))):
		editor.reject_value("control_source", "Сначала отключи самостоятельность.")
		return false
	var before_size := float(body.get_parameter("size"))
	var prior_physical:Dictionary={}
	if body is NamedHeroBody:
		for key:String in NamedHeroes.FIELDS:
			if values.has(key):prior_physical[key]=body.get_parameter(key)
	var pending_cards: Variant = values.get("relationship_cards")
	if values.has("relationship_cards"):
		if not spec.has("relationships") or not pending_cards is Dictionary \
				or pending_cards.size() > spec["relation_targets"].size():
			return false
		for key: Variant in pending_cards:
			if not spec["relation_targets"].has(key) or pending_cards[key] not in EntityBody.RELATION_CARD_VALUES + ["LOVE"]:
				return false
	var allowed := {}
	var staged_source: Variant = values.get("control_source")
	var donor: EntityBody
	if values.has("control_source"):
		var available: Array = spec.get("drive_source",{}).get("choices",[])
		if not staged_source is String or not available.any(func(option):
				return option["value"] == staged_source and not option.get("disabled",false)):
			return false
		if staged_source.begins_with("MIRROR:"):
			donor = entities.get_entity(staged_source.trim_prefix("MIRROR:")) as EntityBody
			if not body.can_mirror(donor):
				return false
	for tab: String in spec["tabs"]:
		for field: Dictionary in spec["tabs"][tab]:
			if not field.get("readonly",false):
				allowed[field["id"]] = true
				if field.has("focus_target") and str(values.get("behavior_mode",body.get_parameter("behavior_mode"))) in ["FOLLOW","CHASE","ATTACK","FLEE"]:
					allowed["target_group"] = true
	for key: String in values:
		if key in ["relationship_cards","control_source"]: continue
		if not allowed.has(key) or not parameters.normalize(body.record.category, key, values[key]).get("ok",false):
			editor.reject_value(key, "Этот параметр недоступен или значение не подходит.")
			return false
		# A size can be in range but still not fit this exact spot. Validate it
		# before applying any other fields (lowering health is not reversible).
		if key == "size" and not body.can_set_size(values[key]):
			editor.reject_value(key, "Здесь не хватает места.")
			return false
	for key: String in values:
		if key in ["relationship_cards","control_source"]: continue
		if not request_wand_parameter_edit(id, key, values[key]):
			editor.reject_value(key, "Объект не принимает это значение.")
			return false
	if values.has("control_source"):
		var ok := body.set_mirror_source(donor) if donor != null else request_wand_parameter_edit(id,"control_source",staged_source)
		if not ok:
			return false
	if values.has("relationship_cards"):
		body.set_relation_cards(pending_cards)
	if values.has("size"):
		_retarget_wand_size(body, float(body.get_parameter("size")), before_size)
	close_target()
	if body is NamedHeroBody and prior_physical.keys().any(func(key):return not is_equal_approx(float(prior_physical[key]),float(body.get_parameter(key)))):
		var key:=NamedHeroes.key_for(body.record.category)
		if key in ["toffi","leya"]:body.begin_safe_hack_reaction(actor.position)
		elif key=="ori":
			body.hack_warning_remaining=0.
			body.hack_warning_face=Vector2.ZERO
	return true

# Profile operations are available only in the full F6 scene.
func _profile_quiet(allow_map_drag:=false, allow_bag_traveler:=false, allow_death:=false,allow_forward_route:=false,allow_independent_rift:=false) -> bool:
	if _magic_source!=0 or comic_nudge.busy() or fire.channel_active():return false
	if wand_projection.phantom_active():return false
	if blind_passages.busy() or passenger_routes.active() or montage_seams.busy() or script_recovery.busy() or (is_instance_valid(black_void) and black_void.active) or bridge_hesitation.busy() or (is_instance_valid(rift) and rift.dip_busy() and not allow_independent_rift):return false
	if (player_life.active() or player_life.abyss_falling()) and not allow_death:return false
	if is_instance_valid(utility_artifacts) and ((utility_artifacts.time_forward.active() and not allow_forward_route) or utility_artifacts.pull_held()):return false
	if not allow_bag_traveler and bag_traveler.busy():return false
	if not allow_map_drag and map_drag.busy():return false
	if is_instance_valid(white_void) and white_void.active:return false
	if is_instance_valid(meta_host) and meta_host.cursor_drag_busy():return false
	return (not is_instance_valid(module_runtime) or not module_runtime.directed.busy()) and (not is_instance_valid(reflected_cast) or not reflected_cast.busy()) and (not is_instance_valid(duplication_lake) or duplication_lake.other_hold<0.0) and is_instance_valid(utility_artifacts) and is_instance_valid(luna_door) and not luna_door.moving_between_rooms() 		and pause_world.mode.is_empty() and _drag_id.is_empty() and not is_instance_valid(vortex) 		and not utility_artifacts.portals.has_pending_routes() and (allow_independent_rift or not utility_artifacts.capsule.busy()) 		and (allow_independent_rift or (not is_instance_valid(fire.shot) and fire.clock<0 and not is_instance_valid(utility_artifacts.summons.pending) 		and utility_artifacts.brewing._mix==null and _pending_item_landings.is_empty() 		and (not is_instance_valid(remote) or not remote.busy())))

func request_history_jump(ground:=false,span:=60.,corrupted:=false,calendar:=-1.)->bool:
	if history_jump_pending or get_tree().paused or not _can_use_scene_controls(true) or not _profile_quiet() or world_clock.superposition_active():return false
	if hud.bag_open or actor.stowed or not actor.accepts_player_input():return false
	if not is_finite(span) or span<8. or span>world_history.HOUR or (not corrupted and not is_equal_approx(span,world_history.HOUR)):return false
	if not is_finite(calendar) or calendar< -1. or calendar>=1440. or (not corrupted and calendar!=-1.):return false
	if ground:
		if rift.ground_source("time-button").is_empty():return false
	elif hud.active_tool()!="time-button" or not tool_is_carried("time-button") or (corrupted and rift.held_source("time-button").is_empty()):return false
	if is_instance_valid(meta_host) and not meta_host.history_jump_allowed():return false
	var choice:=world_history.selection(span)
	if choice.is_empty():return false
	if corrupted and choice.state.get("rift_states",{}).has(rift.tool_key("time-button")):return false
	choice.erase("state") # Carry only immutable record identity to the deferred commit.
	history_jump_pending=true
	history_jump_ground=ground
	history_jump_span=span
	history_jump_corrupted=corrupted
	history_jump_calendar=calendar
	history_departure_phase=world_clock.phase()
	# For anomalous native presentation, freeze only during this brief
	# transaction's departure. The actual history sample does not advance.
	if corrupted and DisplayServer.get_name()!="headless":
		_history_flash=TimeFlash.new()
		add_child(_history_flash)
		get_tree().create_timer(TimeFlash.DEPART,true,false,true).timeout.connect(_finish_history_jump.bind(choice))
	else:_finish_history_jump.call_deferred(choice)
	return true

func _finish_history_jump(choice:Dictionary)->void:
	if not history_jump_pending:return
	if not MeadowProfile.rewind_scene(self,choice):
		history_jump_pending=false
		history_jump_ground=false
		history_jump_corrupted=false
		history_jump_span=world_history.HOUR
		history_jump_calendar=-1.
		if is_instance_valid(_history_flash):_history_flash.arrive()

func present_corrupted_time_arrival()->void:
	if DisplayServer.get_name()=="headless":return
	var reveal:=TimeFlash.new()
	add_child(reveal)
	reveal.arrive()


func _echo_witness()->Dictionary:
	var witnesses:Dictionary={}
	for candidate:Node in entities.live_entities_in_order():
		var body:=candidate as EntityBody
		if not is_instance_valid(body) or body.is_queued_for_deletion() or body.stowed or not body.get_parameter("alive") or body.is_attached() or body.has_passenger() or body.vortex_captured or body.ghost_phased or body.sink_remaining>0. or body.has_meta(&"temporal_discrete"):continue
		if body.location_id!=_entity_location(body.position):continue
		witnesses[body.entity_id]=[body.get_instance_id(),body.location_id,body.local_history_epoch]
	return witnesses


func _history_checkpoint()->Dictionary:
	# A history sample is not a disk save, and never normalizes live bodies.
	# In-flight UI/meta transitions and superposition cannot be inferred from
	# an ordinary checkpoint; leave a real gap instead.
	if history_jump_pending or not _profile_quiet() or world_clock.superposition_active() or (is_instance_valid(meta_host) and meta_host.outside):return {}
	fountain_supply.sync(self)
	var data:=MeadowProfile.make(self,false)
	return data if MeadowProfile.valid_envelope(data) else {}


func save_meadow_profile() -> bool:
	return not history_jump_pending and MeadowProfile.write(self,profile_path)

func restore_meadow_profile(data: Dictionary) -> bool:
	if dialogue.active() or not player_is_present() or passenger_routes.active() or blind_passages.busy() or montage_seams.busy():return false
	if bag_traveler.busy() or player_life.active() or script_recovery.busy() or (is_instance_valid(black_void) and black_void.active):return false
	var ok:=MeadowProfile.restore(self,data)
	if ok:
		clear_tool_use_pose()
		editor._clear_detached_reaction()
		world_history.reset()
	return ok

func _save_from_menu() -> void:
	if not _profile_quiet():
		_pause_menu.set_status("Сначала заверши действие.")
		return
	_pause_menu.set_status("Сохранено" if save_meadow_profile() else "Не удалось сохранить игру.")

func _load_from_menu() -> void:
	if not MeadowProfile.load_scene(self,profile_path):
		_pause_menu.set_status("Нет подходящего сохранения")

func _restore_reactive_form(body:EntityBody,state:Dictionary,version:int)->bool:
	if not state.has("turning_red"):return true
	return version>=3 and module_runtime.anger.load_body(body,state.turning_red)


func _build_saved_entity(state: Variant,version: int) -> EntityBody:
	var input: Variant=state
	var drink_effects: Array[Dictionary]=[]
	# The older fixture validates food restrictions for drinks too. The Meadows
	# lab makes canonical drink-only effects, so validate those separately.
	if state is Dictionary and state.get("category") in ["food","drink"]:
		if not state.get("food") is Dictionary: return null
		input=state.duplicate(true)
		var effects: Variant=state.food.get("effects",[])
		if not ColorStates.valid_effects(effects,state.category=="food"): return null
		drink_effects.assign(effects)
		input.food.effects=[]
	var body := super._build_saved_entity(input,version)
	if body!=null and (state.has("hero_walk")!=(body is NamedHeroBody) or (body is NamedHeroBody and not body.load_walk(state.hero_walk))):
		body.free()
		return null
	if body!=null and not AttackDrive.restore(body,state.get("attack_cycle",{})):
		body.free()
		return null
	if body!=null and not ColorStates.restore(body,state.get("color_states",{})):
		body.free()
		return null
	if body!=null and (not state.get("components",{}) is Dictionary or not body.record.set_components(state.get("components",{}))):
		body.free()
		return null
	if body!=null and state.get("category") in ["food","drink"]:
		if state.get("color_states",{}).has("item_phase") and not drink_effects.any(func(e):return e.id=="RAINBOW"):
			body.free()
			return null
		body.food_effects.assign(drink_effects)
	if body!=null and state.has("seat") and body.record.category!="player" and (not SpatialCatalog.valid_seat(state.seat) or not body.load_seat(state.seat)):
		body.free()
		return null
	if body!=null and state.get("category")=="fox":
		var fields: Variant=state.get("fox_fields",{})
		if not fields is Dictionary or not body.set_parameter("run_up_distance",fields.get("run_up_distance")) or not body.set_parameter("pounce_power",fields.get("pounce_power")):
			body.free()
			return null
	return body
