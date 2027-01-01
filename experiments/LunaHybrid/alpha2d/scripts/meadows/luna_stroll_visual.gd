extends Node2D
## Draws the project sprite banks against the body's real ground position.
## A quarantined atlas is never loaded, including as a fallback.
const Palette = preload("res://alpha2d/scripts/meadows/luna_palette.gd")
const Fall = preload("res://alpha2d/scripts/meadows/meadow_knockdown.gd")
const GroundPose=preload("res://alpha2d/scripts/meadows/meadow_ground_item_pose.gd")
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const BANK := "res://alpha2d/assets/meadows_slice/characters/luna/"
const CAST_BANK := "wand/east-master"
const CAST_READY := 0
const CAST_LEVEL := 1
const CAST_LOWER := 2
const CAST_MIDDLE := 3
const FOX_RIDE = preload(BANK + "interactions/fox-ride.webp")
const FOX_PALM = preload(BANK + "interactions/fox-palm.webp")
const FOX_PALM_REGION := Rect2(318,70,605,1094)
const FOX_PALM_FOOT := Vector2(649,1158)
const FOX_PALM_GRIP := Vector2(632,658)
const FOX_PALM_SCALE := 228.0 / 1080.0
# Only the interiors of the original lenses: Luna's own illustrated closed
# eyelids from the approved south-east jump master. Coordinates refer to the
# complete original atlases, not the trimmed Sprite2D regions.
const FOX_LENSES = preload(BANK + "interactions/fox-closed-lenses.webp")
const FOX_LENS_TARGETS := [Rect2(645,345,146,80),Rect2(300,248,67,40),Rect2(891,317,69,39)]
const FOX_LENS_ATLAS := [Rect2(0,0,146,80),Rect2(148,0,67,40),Rect2(217,0,69,39)]
const FOX_RIDE_GRIPS := [Vector2(312,435),Vector2(330,508)]

# Drawn window/rift interaction, using one planted ground pivot.
const PEEK_BANK := BANK + "interactions/braced_peek/"
const PEEK_HEAD := [Vector2(185,80),Vector2(205,75),Vector2(214,74),Vector2(255,88)]
const PEEK_NECK := [Vector2(171,104),Vector2(179,103),Vector2(189,102),Vector2(243,113)]
var peek_frame := -1
var peek_align_side := 0.0
var peek_facing := &"east"
var _peek_cels: Dictionary = {}

func can_braced_peek()->bool:
	return _profile_key=="LUNA" or _profile_visual._profile_special_frames("peek").size()==4

# The authored pin is measured in the same source rect and units as the
# sprite that will actually be displayed. No Luna-relative guesses for
# a differently sized or shaped profile.
func _profile_peek_pin(frame:int,side:float,lift:float,pin:String)->Vector2:
	var cells:Array=_profile_visual._profile_special_frames("peek")
	if frame<0 or frame>=cells.size() or not is_finite(lift) or not is_finite(side) or is_zero_approx(side):return Vector2.INF
	var cel:Dictionary=cells[frame]
	var source:=Vector2(cel[pin][0],cel[pin][1])
	var pivot:=Vector2(cel.pivot[0],cel.pivot[1])
	var offset:=source-pivot
	if side<0.:offset.x=-offset.x
	var unit:float=_profile_visual.Bank.world_unit(_profile_visual.hero_key,float(cel.unit))*body_visual_size
	return _profile_visual.to_global(offset*Vector2(unit,unit*body_squeeze_ratio)-Vector2(0.,lift))

func peek_pin(frame:int,side:float,lift:float,neck:=false)->Vector2:
	if _profile_key!="LUNA":return _profile_peek_pin(frame,side,lift,"neck" if neck else "head")
	var pixels:Vector2=(PEEK_NECK if neck else PEEK_HEAD)[clampi(frame,0,3)]
	if side<0.:pixels.x=304.-pixels.x
	var heading:StringName=&"east" if side>0. else &"west"
	var scale_px:=IDLE_HEIGHT_WORLD/280.0*_pose_scale(heading,"idle",0)*body_visual_size
	return to_global((pixels-Vector2(152,280))*Vector2(scale_px,scale_px*body_squeeze_ratio)-Vector2(0,lift))

# Palm center in the artist-drawn last cel. Keep these coordinates in source pixels.
func peek_grip(side:float,lift:float)->Vector2:
	if _profile_key!="LUNA":return _profile_peek_pin(3,side,lift,"palm")
	var pixels:=Vector2(228,140)
	if side<0.:pixels.x=304.-pixels.x
	var heading:StringName=&"east" if side>0. else &"west"
	var scale_px:=IDLE_HEIGHT_WORLD/280.0*_pose_scale(heading,"idle",0)*body_visual_size
	return to_global((pixels-Vector2(152,280))*Vector2(scale_px,scale_px*body_squeeze_ratio)-Vector2(0,lift))

func set_peek_noise(side:float,amount:float,edge_y:Vector4,edge_x:Vector4,neck_y:float,tick:float)->void:
	var mat:ShaderMaterial=palette.pose_material if _profile_key=="LUNA" else _profile_visual._native_material
	mat.set_shader_parameter(&"peek_noise_amount",amount if peek_frame>=0 else 0.)
	mat.set_shader_parameter(&"peek_noise_side",side)
	mat.set_shader_parameter(&"peek_edge_y",edge_y)
	mat.set_shader_parameter(&"peek_edge_x",edge_x)
	mat.set_shader_parameter(&"peek_neck_y",neck_y)
	mat.set_shader_parameter(&"peek_noise_tick",tick)

func set_braced_peek(frame:int,side:float,lift:float)->void:
	peek_align_side=0.
	peek_frame=frame if can_braced_peek() and frame in [0,1,2,3] else -1
	if peek_frame<0:
		palette.pose_material.set_shader_parameter(&"peek_noise_amount",0.)
		_profile_visual._native_material.set_shader_parameter(&"peek_noise_amount",0.)
		show_pose(Vector2.ZERO,0.,false,lift)
		return
	peek_facing=&"east" if side>0. else &"west"
	direction=peek_facing
	_locomotion_direction=direction
	_landing_time=0.
	_apply_braced_peek(lift)

func _apply_braced_peek(lift:float)->void:
	if _profile_key!="LUNA":
		if _profile_visual.present_profile_special("peek",Vector2(0.,-lift),peek_facing==&"west",peek_frame,body_visual_size,body_squeeze_ratio,eyes_closed):
			visual_state="braced_peek"
			_hide_contact=false
			_luna_sprite.hide()
			queue_redraw()
		return
	var name: String="%s_%02d"%[peek_facing,peek_frame]
	if not _peek_cels.has(name):_peek_cels[name]=load(PEEK_BANK+"peek_"+name+".png")
	_cel=_peek_cels[name]
	sprite_idle_direction=peek_facing
	visual_scale_factor=_pose_scale(peek_facing,"idle",0)
	_anchor=Vector2(152,280)
	flip_empty_motion_x=false
	visual_state="braced_peek"
	source_key=""
	_luna_sprite.material=palette.pose_material
	_luna_sprite.z_index=0
	_hide_contact=false
	palette.select("empty/idle/%s"%peek_facing,0)
	_sync_sprite(lift)
	palette.pose_material.set_shader_parameter(&"idle_weight",0.)
	_clear_lenses()

const DIRECTIONS := [&"east", &"south_east", &"south", &"south_west", &"west", &"north_west", &"north", &"north_east"]
const WORLD_PER_ATLAS_PIXEL := 1.38
const IDLE_HEIGHT_WORLD := 228.0
const IDLE_HAIR := {
 &"south": [Vector2(39, 121), Vector2(99, 108)],
 &"south_east": [Vector2(25, 122), Vector2(116, 106)],
 &"east": [Vector2(29, 120), Vector2(51, 102)],
 &"north_east": [Vector2(34, 119), Vector2(63, 112)],
 &"north": [Vector2(47, 115), Vector2(80, 117)],
 &"north_west": [Vector2(79, 122), Vector2(105, 126)],
 &"west": [Vector2(118, 117), Vector2(90, 110)],
 &"south_west": [Vector2(125, 130), Vector2(103, 119)],
}
# Lens interiors in original cel pixels (centre, half-extents).
const IDLE_LENSES := {
	&"east": [Vector4(108.8,80,4.15,6.9),Vector4.ZERO],
	&"west": [Vector4(41.2,80,4.15,6.9),Vector4.ZERO],
	&"south_east": [Vector4(91.2,83.4,7.0,7.3),Vector4(111.8,82,4.4,6.6)],
	&"south_west": [Vector4(61.8,83.4,7.0,7.3),Vector4(41.2,82,4.4,6.6)],
}
const SOUTH_BLINK = preload(BANK + "empty/idle_detail/south_blink.webp")
const SCALE_MIN := 0.973
const SCALE_MAX := 1.027
var _catalog: Dictionary = {}
var _idle_fallback: Dictionary = {}
var _verified_status: Array = []
var sprite_idle_direction: StringName = &"south"
var _idle: Dictionary = {}
var _scale_calibration: Dictionary = {}
var visual_scale_factor := 1.0
var flip_empty_motion_x := false
# Only the small, approved ordinary ground banks are shared. They are
# immutable draw resources, not per-player pose/physics/material state.
# Resource generation is paid once on scene load, not on the first step
# in each direction or again after a staged save/rewind.
static var _common_ground_cels:Dictionary={}
var _cache: Dictionary = {}
var _cel: Texture2D
var _anchor := Vector2.ZERO
var _shadow := _contact_shadow()
var _shadow_height:=0.0
var _hide_contact := false
var lake_immersion := 0.0
var _carry_texture := AtlasTexture.new()
var _ride_cels: Array[AtlasTexture] = []
var _luna_sprite := Sprite2D.new()
const ProfileLocomotion=preload("res://alpha2d/scripts/meadows/meadow_hero_locomotion.gd")
var _profile_visual:=ProfileLocomotion.new()
var _profile_key:="LUNA"
var profile_holding:=false
# All physical visual consumers use the actually drawn sprite. The original
# Luna renderer remains private and is never shown under another profile.
var _sprite:Sprite2D:
	get:return _luna_sprite if _profile_key=="LUNA" else _profile_visual._sprite

var _magic_haze:=preload("res://alpha2d/scripts/meadows/meadow_magic_haze.gd").new()
var _elemental_leap:=preload("res://alpha2d/scripts/meadows/meadow_elemental_leap.gd").new()
const NUDGE_BANK:="res://alpha2d/assets/meadows_slice/characters/luna/interactions/nudge/"
const NUDGE_LOW_BANK:=BANK+"interactions/nudge_low/"
var _nudge_low_banks:Dictionary={}
var _nudge_low_cels:Dictionary={}
var _nudge_low_eye_atlas:Texture2D
var _nudge_banks:Dictionary={}
var _nudge_cels:Dictionary={}
var _nudge_eye_atlas:Texture2D
var _nudge_grip:=Vector2.INF
var _recoil_grip:=Vector2.INF
var _recoil_cels:Dictionary={}
const RECOIL_GRIPS:={&"east":Vector2(246,242),&"south":Vector2(201,242),&"west":Vector2(138,242)}
var nudge_frame:=-1
const JUMP_BANK:=BANK+"interactions/jump/"
const JUMP_LAND_TIME:=.105
const AIR_CAST_BANK:=BANK+"interactions/air_cast/"
var _air_cast_banks:Dictionary={}
var _air_cast_cels:Dictionary={}
var _air_cast_eye_atlas:Texture2D
var _ground_cast_eyes:Dictionary={}
var _ground_cast_eye_atlas:Texture2D
var _jump_banks:Dictionary={}
var _jump_cels:Dictionary={}
var _jump_closed_cels:Dictionary={}
var _jump_grip:=Vector2.INF
var _jump_was_air:=false
var _portal_outlet_body:=0
var _portal_outlet_axis:=Vector2.ZERO
var _portal_outlet_lift:=0.
var _jump_land_time:=0.0
var jump_frame:=-1

var _fall_palette := ShaderMaterial.new()
var _native_pose := ShaderMaterial.new()
var _remote_enabled:=false
var _remote_hue:=0.0
var _temporary_enabled:=false
var _temporary_hue:=0.0
var _temporary_vivid:=false
var _east_cast_cels: Array[Texture2D] = []
var _facing_casts: Dictionary = {}
var palette := Palette.new()
var direction: StringName = &"south"
var _locomotion_direction: StringName = &"south"
var visual_state := "idle"
var cast_pose_frame := -1
var source_key := ""
var gait_ms := 0.0
var _gait_bank := ""
var idle_time := 0.0
var eyes_closed := false
var _idle_weight := 0.0
# Right palm in the displayed cel, after any locomotion mirror. Coordinates
# are normalized against a 242 x 319 frame, including the denser walk banks.
const WALK_PALM := {
	&"east": [Vector2(97,201),Vector2(115,200),Vector2(165,186),Vector2(154,194)],
	&"south_east": [Vector2(64,191),Vector2(103,201),Vector2(151,191),Vector2(94,198)],
	&"south": [Vector2(84,186),Vector2(101,177),Vector2(88,182),Vector2(89,184)],
	&"south_west": [Vector2(57,173),Vector2(70,187),Vector2(83,191),Vector2(61,181)],
	&"west": [Vector2(69,189),Vector2(75,185),Vector2(158,198),Vector2(96,191)],
	&"north_west": [Vector2(156,200),Vector2(161,205),Vector2(159,200),Vector2(155,204)],
	&"north": [Vector2(161,176),Vector2(159,180),Vector2(161,195),Vector2(163,191)],
	&"north_east": [Vector2(162,198),Vector2(160,204),Vector2(162,198),Vector2(162,203)],
}
const RUN_PALM := {
	&"east": [Vector2(104,188),Vector2(126,185),Vector2(153,154),Vector2(121,188)],
	&"west": [Vector2(88,152),Vector2(94,169),Vector2(140,187),Vector2(91,166)],
	&"north_west": [Vector2(161,185),Vector2(168,169),Vector2(167,178),Vector2(163,163)],
	&"north": [Vector2(165,185),Vector2(170,172),Vector2(163,136),Vector2(170,125)],
	&"north_east": [Vector2(169,153),Vector2(176,136),Vector2(168,141),Vector2(176,127)],
	&"south": [Vector2(114,169),Vector2(102,176),Vector2(93,169),Vector2(114,156)],
}
# Idle drawings have different widths. X is relative to their center.
const IDLE_PALM := {
	&"east":Vector2(5,183), &"south_east":Vector2(-12,186),
	&"south":Vector2(-10,157), &"south_west":Vector2(-43,185),
	&"west":Vector2(-25,182), &"north_west":Vector2(28,175),
	&"north":Vector2(35,172), &"north_east":Vector2(31,181),
}
var _hand_frame := -1
var _step_slot := -1
var _landing_time := 0.0
var _step_heading := &""


func _ready() -> void:
	_fall_palette.shader = preload("res://alpha2d/assets/meadows_slice/characters/knockdown/luna_pose_palette.gdshader")
	_native_pose.shader = preload("res://alpha2d/assets/meadows_slice/fx/native_world_sampling.gdshader")
	_carry_texture.atlas = FOX_PALM
	_carry_texture.region = FOX_PALM_REGION
	_carry_texture.filter_clip = true
	for i in 2:
		var frame := AtlasTexture.new()
		frame.atlas = FOX_RIDE
		frame.region = Rect2(i * 600,0,600,600)
		frame.filter_clip = true
		_ride_cels.append(frame)
	_luna_sprite.centered = false
	_luna_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_luna_sprite.material = palette.pose_material
	add_child(_luna_sprite)
	add_child(_profile_visual)
	_profile_visual.hide()
	add_child(_magic_haze)
	add_child(_elemental_leap)
	var doc: Variant = JSON.parse_string(FileAccess.get_file_as_string(BANK + "manifest.json"))
	if not doc is Dictionary:
		push_error("Missing Meadows sprite registry")
		return
	_catalog = doc.get("banks", {})
	for frame: Dictionary in _catalog[CAST_BANK]["frames"]:
		_east_cast_cels.append(load(BANK + str(frame["file"])))
	var hands: Variant = JSON.parse_string(FileAccess.get_file_as_string(BANK + "hand_states.json"))
	if not hands is Dictionary:
		push_error("Missing Meadows hand-state contract")
		return
	_idle_fallback = hands.get("idle_fallback", {})
	_verified_status = hands.get("permitted_unarmed_bank_status", [])
	var sizes: Variant = JSON.parse_string(FileAccess.get_file_as_string(BANK + "world_scale.json"))
	if sizes is Dictionary:
		_scale_calibration = sizes
	for key in doc.get("idle", {}).get("files", {}):
		_idle[key] = load(BANK + str(doc["idle"]["files"][key]))
	_warm_ground_cels()
	_load_nudge_banks()
	_load_jump_registry()
	_load_air_cast_registry()
	var ground_eyes:Variant=JSON.parse_string(FileAccess.get_file_as_string(BANK+"wand/closed-cast-lenses.json"))
	if ground_eyes is Dictionary:_ground_cast_eyes=ground_eyes
	show_pose(Vector2.ZERO, 0.0, false, 0.0)

func set_remote_pigment(enabled:bool,hue:float)->void:
	_remote_enabled=enabled
	_remote_hue=hue
	for material in [palette.pose_material,_fall_palette,_native_pose]:
		_configure_remote(material)
	if _hover_palette!=null:_configure_remote(_hover_palette.pose_material)
	if _profile_key!="LUNA":_profile_visual.set_remote_pigment(enabled,hue)

func set_temporary_pigment(enabled:bool,hue:float,vivid:=false)->void:
	_temporary_enabled=enabled
	_temporary_hue=hue
	_temporary_vivid=vivid
	for material in [palette.pose_material,_fall_palette,_native_pose]:
		_configure_temporary(material)
	if _hover_palette!=null:_configure_temporary(_hover_palette.pose_material)
	if _profile_key!="LUNA":_profile_visual.set_temporary_pigment(enabled,hue,vivid)

func _configure_temporary(material:ShaderMaterial)->void:
	material.set_shader_parameter("temporary_pigment_enabled",_temporary_enabled)
	material.set_shader_parameter("temporary_pigment_hue",_temporary_hue)
	material.set_shader_parameter("temporary_pigment_vivid",_temporary_vivid)

func _configure_remote(material:ShaderMaterial)->void:
	material.set_shader_parameter("remote_pigment_enabled",_remote_enabled)
	material.set_shader_parameter("remote_pigment_hue",_remote_hue)

func _physics_process(_dt:float)->void:
	# The shadow belongs to the real highest support below the feet, not the
	# base painting. Detached desktop/UI presentations have no world support.
	var body:=get_parent() as Body
	var height:=0.0
	if is_instance_valid(body):
		var support:=GroundPose.support_height(body.position,body.motion,body.surfaces)
		if is_finite(support):height=support
	if not is_equal_approx(height,_shadow_height):
		_shadow_height=height
		queue_redraw()

func _verified_locomotion(key: String) -> Dictionary:
	var clip: Dictionary = _catalog.get(key, {})
	if not _verified_status.has(clip.get("status", "")) or str(clip.get("atlas", "")).begins_with("review/"):
		return {}
	return clip


var _hover_cels: Array[AtlasTexture] = []
var _hover_clock := 0.0
var _hover_palette: Palette


var body_visual_size := 1.0
var body_squeeze_ratio:=1.0


func show_weightless(dt: float, lift: float) -> void:
	if _profile_key!="LUNA":
		_hover_clock+=dt
		var bob:=sin(_hover_clock*3.)
		var slot:=0 if bob<0. else 1
		var mirrored:=direction in [&"west",&"north_west",&"south_west"]
		_profile_visual.present_profile_special("weightless",Vector2(0.,-lift-bob*2.5),mirrored,slot,body_visual_size,body_squeeze_ratio,eyes_closed)
		visual_state="weightless"
		_luna_sprite.hide()
		return
	if _hover_cels.is_empty():
		var sheet := preload("res://alpha2d/assets/meadows_slice/characters/luna/interactions/bag-vortex.webp")
		for i in [1,2]:
			var cel := AtlasTexture.new()
			cel.atlas = sheet
			cel.region = Rect2(418*i,0,418,628)
			cel.filter_clip = true
			_hover_cels.append(cel)
		_hover_palette = Palette.new()
		_configure_remote(_hover_palette.pose_material)
		_configure_temporary(_hover_palette.pose_material)
		_hover_palette.pose_material.set_shader_parameter("vortex_hair",true)
	_hover_clock += dt
	var bob := sin(_hover_clock * 3.0)
	var slot := 0 if bob < 0.0 else 1
	_hover_palette.select("interactions/bag-vortex",slot + 1)
	_luna_sprite.texture = _hover_cels[slot]
	_luna_sprite.material = _hover_palette.pose_material
	_luna_sprite.flip_h = direction in [&"west",&"north_west",&"south_west"]
	_luna_sprite.scale = Vector2.ONE * IDLE_HEIGHT_WORLD * body_visual_size / 576.0
	_luna_sprite.position = -Vector2(232 if _luna_sprite.flip_h else 186,580) * _luna_sprite.scale - Vector2(0,lift + bob*2.5)


func locomotion_heading() -> Vector2:
	var facing := _locomotion_direction if cast_pose_frame >= 0 else direction
	return Vector2.from_angle(float(DIRECTIONS.find(facing)) * PI / 4.0)


func show_knockdown(body:Node,lift:float,settled_pose:=-1) -> void:
	var pose_index:=settled_pose if settled_pose>=0 else Fall.frame(body)
	if pose_index<0: return
	visual_state="knockdown"
	_jump_was_air=false
	_jump_land_time=0.
	jump_frame=-1
	cast_pose_frame=-1
	_idle_weight=0.0
	_landing_time=0.0
	_gait_bank=""
	if _profile_key!="LUNA":
		var mirrored:bool=Fall.side(body)<0.
		var impact:Vector2=Fall.squash(body)
		direction=&"west" if mirrored else &"east"
		_locomotion_direction=direction
		_profile_visual.present_profile_special("knockdown",Vector2(0.,-lift),mirrored,pose_index,body_visual_size*impact.x,body_squeeze_ratio*impact.y/impact.x,eyes_closed)
		_luna_sprite.hide()
		rotation=0.
		_hide_contact=false
		queue_redraw()
		return
	_luna_sprite.material=_fall_palette
	_luna_sprite.z_index=0
	_luna_sprite.texture=Fall.CELS["luna"][pose_index]
	_luna_sprite.flip_h=Fall.side(body)<0.0
	_luna_sprite.scale=Vector2.ONE*(IDLE_HEIGHT_WORLD/float(Fall.BASIS["luna"]))*body_visual_size*Fall.squash(body)
	_luna_sprite.scale.y*=body_squeeze_ratio
	var dim:=_luna_sprite.texture.get_size()
	var contact:=float(Fall.ANCHORS["luna"][pose_index])
	if _luna_sprite.flip_h: contact=1.0-contact
	_luna_sprite.position=-Vector2(dim.x*contact,dim.y-2.0)*_luna_sprite.scale-Vector2(0,lift)
	rotation=0.0
	queue_redraw()


# The temporary Chibi visual adapter is retained for isolated animation
# contract tests and the NPC bank, not a selectable player profile. The
# runtime profile registry never permits the retired key.
func configure_profile(key:String)->bool:
	var bank=preload("res://alpha2d/scripts/meadows/meadow_hero_pose_bank.gd")
	if key not in ["LUNA","LUNA_CHIBI"] and not bank.ready_profile(key):return false
	if key==_profile_key:return true
	var body:=get_parent() as Body
	if not is_instance_valid(body):return false
	if key!="LUNA" and not _profile_visual.configure("chibi" if key=="LUNA_CHIBI" else bank.PROFILE_HERO[key]):return false
	peek_frame=-1
	peek_align_side=0.
	palette.pose_material.set_shader_parameter(&"peek_noise_amount",0.)
	_profile_visual._native_material.set_shader_parameter(&"peek_noise_amount",0.)
	_profile_key=key
	if key=="LUNA":
		_profile_visual.hide()
		_luna_sprite.show()
		show_pose(Vector2.ZERO,0.,false,body.motion.elevation,locomotion_heading())
	else:
		_luna_sprite.hide()
		_profile_visual.show()
		_profile_visual.set_remote_pigment(_remote_enabled,_remote_hue)
		_profile_visual.set_temporary_pigment(_temporary_enabled,_temporary_hue,_temporary_vivid)
		_present_profile(Vector2.ZERO,0.,false,body.motion.elevation,locomotion_heading())
	return true

func _present_profile(input:Vector2,distance:float,running:bool,elevation:float,preview_facing:Vector2,actual_delta:=Vector2.INF)->void:
	_hide_contact=false
	var body:=get_parent() as Body
	# Outside the virtual window the same visual is deliberately reparented
	# to the desktop while the physical traveler is parked. The desktop
	# route itself supplies genuine distance and does not have a ground Body.
	var in_world:=is_instance_valid(body)
	var grounded:=body.motion.grounded if in_world else true
	var facing:=input if input.length_squared()>.002 else preview_facing
	if facing.length_squared()>.002:
		direction=DIRECTIONS[posmod(roundi(facing.angle()/(PI/4.)),8)]
	_locomotion_direction=direction
	cast_pose_frame=-1
	var intent:=input if input.length_squared()>.002 else Vector2.ZERO
	var traveled:=intent.normalized()*distance if not intent.is_zero_approx() else Vector2.ZERO
	# The direction tracks even at rest, but a facing hint is not motion.
	_profile_visual.facing=direction
	var elapsed:=get_physics_process_delta_time()*(body.motion_time_scale() if in_world else 1.)
	var swimming:=in_world and not grounded and body.can_swim() and body._current_water()!=null and body._current_water().deep_basin
	if swimming and actual_delta.is_finite():traveled=actual_delta
	_profile_visual.step(traveled,intent,grounded,elevation,body_visual_size,body_squeeze_ratio,elapsed,running,profile_holding and in_world,eyes_closed,swimming,body.swim_intent if swimming else 0.)
	visual_state="swim" if swimming else ("jump" if not grounded else ("run" if _profile_visual._state_is_run else ("walk" if _profile_visual._state_is_walk else "idle")))
	_luna_sprite.hide()
	queue_redraw()

# The wall's true outlet impulse chooses a registered forward air pose.
# This is only presentation, never a new jump or a second impulse.
func begin_wall_outlet_pose(body:Body,axis:Vector2)->bool:
	if not is_instance_valid(body) or body!=get_parent() or body.motion.grounded or body.motion.vertical_speed<=0. or axis.is_zero_approx():return false
	_portal_outlet_body=body.get_instance_id()
	_portal_outlet_axis=axis.normalized()
	_portal_outlet_lift=body.motion.vertical_speed
	show_pose(Vector2.ZERO,0.,false,body.motion.elevation,_portal_outlet_axis)
	return true

func _wall_outlet_facing()->Vector2:
	if _portal_outlet_body==0:return Vector2.ZERO
	var body:=get_parent() as Body
	if not is_instance_valid(body) or body.get_instance_id()!=_portal_outlet_body or body.motion.grounded or body.stowed or body.is_attached():
		_portal_outlet_body=0
		_portal_outlet_axis=Vector2.ZERO
		_portal_outlet_lift=0.
	return _portal_outlet_axis

func show_pose(input: Vector2, distance: float, running: bool, elevation: float, preview_facing: Vector2 = Vector2.ZERO, actual_delta:Vector2=Vector2.INF) -> void:
	var outlet:=_wall_outlet_facing()
	if not outlet.is_zero_approx() and input.length_squared()<=.002:preview_facing=outlet
	if _profile_key!="LUNA":
		if peek_frame>=0:
			_apply_braced_peek(elevation)
			return
		if not is_zero_approx(peek_align_side):
			preview_facing=Vector2(peek_align_side,0.)
			input=preview_facing*input.length()
		_present_profile(input,distance,running,elevation,preview_facing,actual_delta)
		return
	_nudge_grip=Vector2.INF
	_recoil_grip=Vector2.INF
	nudge_frame=-1
	_jump_grip=Vector2.INF
	jump_frame=-1
	if peek_frame>=0:
		_jump_was_air=false
		_jump_land_time=0.
		_apply_braced_peek(elevation)
		return
	# A short step into palm registration keeps her gaze toward the opening.
	# Backward alignment uses the same side silhouette, not a spin to face away.
	if not is_zero_approx(peek_align_side):
		preview_facing=Vector2(peek_align_side,0.)
		input=preview_facing*input.length()
	# A brief aim pose may face the spell, but must not take over travel or idle.
	if visual_state=="knockdown": queue_redraw()
	if cast_pose_frame >= 0:
		direction = _locomotion_direction
	cast_pose_frame = -1
	_luna_sprite.material = palette.pose_material
	_luna_sprite.z_index = 0
	if _hide_contact:
		_hide_contact = false
		queue_redraw()
	var body:=get_parent() as Body
	var swimming:=is_instance_valid(body) and not body.motion.grounded and body.can_swim() and body._current_water()!=null and body._current_water().deep_basin
	_hand_frame = -1
	var walking := not swimming and input.length_squared() > 0.002 and distance > 0.035
	var facing := input if input.length_squared() > .002 else preview_facing
	if get_parent().has_meta(&"module_aim") and preview_facing.length_squared()>.002:facing=preview_facing
	if facing.length_squared() > .002:
		direction = DIRECTIONS[posmod(roundi(facing.angle() / (PI / 4.0)), 8)]
	_locomotion_direction = direction
	if _present_quick_jump(body,elevation):return
	var next_state := ("run" if running else "walk") if walking else "idle"
	var key := "empty/%s/%s" % [next_state, direction]
	var clip := _verified_locomotion(key)
	# Sprint stays animated in views whose dedicated sprint art is still being
	# reviewed. Use the same verified directional walking cels, at sprint pace.
	if next_state == "run" and clip.is_empty():
		next_state = "walk"
		key = "empty/walk/%s" % direction
		clip = _verified_locomotion(key)
	# Use the relaxed pose while friendly art is missing; never show an obsolete glove pose.
	if visual_state == "walk" and next_state == "idle" and _step_heading == direction and elevation <= 0.01 and not swimming:
		_landing_time = 0.055
	if next_state != "idle" or direction != _step_heading:
		_landing_time = 0.0
	if next_state == "idle" or clip.is_empty():
		sprite_idle_direction = StringName(_idle_fallback.get(String(direction), String(direction)))
		_cel = _idle.get(String(sprite_idle_direction))
		if _cel != null:
			_anchor = Vector2(_cel.get_width() * 0.5, _cel.get_height())
		visual_scale_factor = _pose_scale(sprite_idle_direction, "idle", 0)
		gait_ms = 0.0
		_gait_bank = ""
		visual_state = "swim" if swimming else "idle"
		flip_empty_motion_x = false
		source_key = ""
		palette.select("empty/idle/%s" % sprite_idle_direction, 0)
	else:
		if key != _gait_bank:
			var old_clip: Dictionary = _catalog.get(_gait_bank, {})
			# Keep completed cycles across turns. Wrapping here would make the
			# first 60 ms of every later cycle look like a start from rest.
			gait_ms = gait_ms / _duration(old_clip) * _duration(clip)
			_gait_bank = key
		gait_ms += distance * (3.85 if running else 8.0)
		var frames: Array = clip["frames"]
		var phase := fposmod(gait_ms, _duration(clip))
		var slot := 0
		while slot < frames.size() - 1 and phase >= float(frames[slot]["ms"]):
			phase -= float(frames[slot]["ms"])
			slot += 1
		if next_state == "walk":
			# Begin on the passing foot, then open the stride with distance.
			if gait_ms < 60.0:
				slot = 3
			_step_slot = slot
			_step_heading = direction
		_hand_frame = slot
		_cel = _motion_cel(key, clip, slot)
		_anchor = Vector2(float(clip["pivot"][0]), float(clip["pivot"][1]))
		visual_scale_factor = _pose_scale(direction, next_state, slot)
		if _registered_walk(clip):
			visual_scale_factor = _registered_scale(clip)
		visual_state = next_state
		# The archived westward empty-hand locomotion cels are east-facing.
		# Correct their display handedness only here, never in an item bank or idle.
		flip_empty_motion_x = not _registered_walk(clip) and direction in [&"west", &"north_west", &"south_west"]
		source_key = key
		palette.select(key, slot)
	_sync_sprite(elevation)
	if _landing_time > 0.0:
		var passing := 1 if _step_slot < 2 else 3
		var walk_key := "empty/walk/%s" % direction
		var walk := _verified_locomotion(walk_key)
		# Settle on a single complete passing cel. Idle state keeps its own
		# texture/anchor; no mixed frame is written into the pose cache.
		_hand_frame = passing
		_luna_sprite.texture = _motion_cel(walk_key, walk, passing)
		_luna_sprite.scale = Vector2.ONE * (WORLD_PER_ATLAS_PIXEL / float(walk.pixel_density)) * _registered_scale(walk) * body_visual_size
		_luna_sprite.scale.y*=body_squeeze_ratio
		_luna_sprite.position = -Vector2(float(walk.pivot[0]),float(walk.pivot[1])) * _luna_sprite.scale - Vector2(0,elevation)
		_apply_edge_finish(walk_key, _luna_sprite.texture)
		palette.select(walk_key, passing)

# Calibrate a complete bank once relative to the idle for that facing.
# The landing pose must use the same scale even though input has stopped.
func _registered_scale(clip: Dictionary) -> float:
	return _pose_scale(direction,"idle",0) * float(clip.get("stride_scale",1.0))

func _registered_walk(clip: Dictionary) -> bool:
	return clip.get("registration", "") == "whole_registered_f6"

func _warm_ground_cels()->void:
	if not _common_ground_cels.is_empty():
		_cache=_common_ground_cels
		return
	for mode:String in ["walk","run"]:
		for heading:StringName in DIRECTIONS:
			var key:="empty/"+mode+"/"+String(heading)
			var clip:=_verified_locomotion(key)
			if clip.is_empty():continue
			for i in clip.frames.size():_motion_cel(key,clip,i)
	_common_ground_cels=_cache


func _motion_cel(key: String, clip: Dictionary, slot: int) -> Texture2D:
	var cache_key := "%s/%d" % [key, slot]
	if not _cache.has(cache_key):
		var region: Array = clip.frames[slot]["rect"]
		var sheet: Texture2D = load(BANK + str(clip["atlas"]))
		var rect := Rect2i(region[0], region[1], region[2], region[3])
		if _registered_walk(clip):
			# Split once per facing. Each complete drawing owns its own UVs:
			# edge taps and palette rows cannot reach a neighboring cel.
			var pixels := sheet.get_image()
			if pixels.is_compressed():
				pixels.decompress()
			for i in clip.frames.size():
				var r: Array = clip.frames[i]["rect"]
				_cache["%s/%d" % [key,i]] = ImageTexture.create_from_image(
					pixels.get_region(Rect2i(r[0],r[1],r[2],r[3])))
		else:
			var tex := AtlasTexture.new()
			tex.atlas = sheet
			tex.region = Rect2(rect)
			tex.filter_clip = true
			_cache[cache_key] = tex
	return _cache[cache_key]

# The world physics clock stops when the hacking panel freezes the world.
# Apply only to the actual idle artwork, never to missing-motion fallbacks.
func advance_idle(dt: float, stationary: bool, blink_window_scale:=1.0) -> void:
	if _profile_key!="LUNA":
		# No modification of the hidden ordinary Luna texture. Each real
		# profile cel carries its own illustrated closed-eye interior.
		if stationary:idle_time+=dt
		var clock:=fposmod(idle_time,12.25)
		var duration:=.10*clampf(blink_window_scale,1.0,3.0)
		var blink:=stationary and ((clock>=1.73 and clock<1.73+duration) or (clock>=5.51 and clock<5.51+duration) or (clock>=9.44 and clock<9.44+duration))
		_profile_visual.set_profile_eyes(eyes_closed or blink)
		return
	_landing_time = maxf(0.0, _landing_time - dt)
	_jump_land_time=maxf(0.0,_jump_land_time-dt)
	var active := stationary and _landing_time <= 0.0 and visual_state == "idle" and _cel != null and IDLE_HAIR.has(sprite_idle_direction)
	_idle_weight = move_toward(_idle_weight, 1.0, dt * 5.0) if active else 0.0
	palette.pose_material.set_shader_parameter(&"idle_weight", _idle_weight)
	_clear_lenses()
	if not active:
		return
	idle_time += dt
	var hair: Array = IDLE_HAIR[sprite_idle_direction]
	palette.pose_material.set_shader_parameter(&"idle_phase", idle_time)
	palette.pose_material.set_shader_parameter(&"idle_hair_a", hair[0])
	palette.pose_material.set_shader_parameter(&"idle_hair_b", hair[1])
	palette.pose_material.set_shader_parameter(&"idle_chest", Vector2(_cel.get_width() * 0.5, 151.0))
	var clock := fposmod(idle_time, 12.25)
	# A purely visual wince while knocked down, not the hidden-layer eye action.
	var knocked_down:=float(get_parent().get_meta("window_stagger",0.0))>0.0
	# Faster idle timing increases blink frequency, not shutter speed:
	# preserve the natural real-time eye closure at higher idle rates.
	var duration:=.10*clampf(blink_window_scale,1.0,3.0)
	var blink := knocked_down or eyes_closed or (clock >= 1.73 and clock < 1.73+duration) or (
		clock >= 5.51 and clock < 5.51+duration) or (clock >= 9.44 and clock < 9.44+duration)
	if not blink:
		return
	if direction == &"south" and sprite_idle_direction == &"south":
		_luna_sprite.texture = SOUTH_BLINK
	elif IDLE_LENSES.has(sprite_idle_direction):
		var lenses: Array = IDLE_LENSES[sprite_idle_direction]
		palette.pose_material.set_shader_parameter(&"lens_a", lenses[0])
		palette.pose_material.set_shader_parameter(&"lens_b", lenses[1])

func _clear_lenses() -> void:
	palette.pose_material.set_shader_parameter(&"lens_a", Vector4.ZERO)
	palette.pose_material.set_shader_parameter(&"lens_b", Vector4.ZERO)
	palette.pose_material.set_shader_parameter(&"special_eye_active",false)

# Every pose is drawn as a whole sprite with the small wand already in the
# right hand. The game never rotates the arm, composites it, or samples HUD art.
func cast_bank(heading: StringName) -> String:
	return CAST_BANK if heading == &"east" else "wand/aim/" + String(heading)


func _cast_cels(heading: StringName) -> Array:
	if heading == &"east":
		return _east_cast_cels
	if not _facing_casts.has(heading):
		var clip: Dictionary = _catalog[cast_bank(heading)]
		var sheet: Texture2D = load(BANK + str(clip["sheet"]))
		var pixels := sheet.get_image()
		if pixels.is_compressed():
			pixels.decompress()
		var frames: Array[Texture2D] = []
		for frame: Dictionary in clip["frames"]:
			var r: Array = frame["rect"]
			# One complete cel is loaded; geometry/overlaps are authored in the sprite.
			# Extract once so the palette shader uses each cel's local 0–280 rows.
			frames.append(ImageTexture.create_from_image(pixels.get_region(Rect2i(r[0],r[1],r[2],r[3]))))
		_facing_casts[heading] = frames
	return _facing_casts[heading]


# The drawn rod's actual angle is not the compass angle of Luna's feet.
# In this 2.5D view the SW drawing, for example, has an almost horizontal
# wand while the south drawing points down. Inspect the artist's actual
# registered grip and tip rather than selecting a cel from the XY ray.
func cast_aim_geometry(heading:StringName,slot:=CAST_LEVEL)->Dictionary:
	var body:=get_parent() as Body
	var frame:Dictionary
	var scale_pixels:Vector2
	if is_instance_valid(body) and body.motion.quick_jump and not body.motion.grounded and not body.is_attached() and not body.has_passenger() and _air_cast_banks.has(String(heading)):
		var bank:Dictionary=_air_cast_banks[String(heading)]
		frame=bank.frames[slot]
		var f:=IDLE_HEIGHT_WORLD*_pose_scale(heading,"idle",0)*body_visual_size/float(bank.drawn_height)
		scale_pixels=Vector2(f,f*body_squeeze_ratio)
	else:
		var bank:Dictionary=_catalog[cast_bank(heading)]
		frame=bank.frames[slot]
		var f:=IDLE_HEIGHT_WORLD*_pose_scale(heading,"idle",0)*body_visual_size/float(bank.drawn_height)
		scale_pixels=Vector2(f*float(bank.get("width_calibration",1.)),f*body_squeeze_ratio)
	var foot:=Vector2(frame.foot[0],frame.foot[1])
	var tip:=Vector2(frame.tip[0],frame.tip[1])
	var grip:=Vector2(frame.grip[0],frame.grip[1])
	var rod:Vector2=(tip-grip)*scale_pixels
	return {"tip":(tip-foot)*scale_pixels,"axis":rod.normalized(),"visible":bool(frame.get("tip_visible",frame.get("wand_visible",true))) and rod.length()>IDLE_HEIGHT_WORLD*body_visual_size*.10}

func cast_screen_intent(local_pointer:Vector2,fallback:Vector2)->Vector2:
	var chest:=Vector2(0.,-IDLE_HEIGHT_WORLD*body_visual_size*body_squeeze_ratio*.56)
	var delta:=local_pointer-chest
	if not delta.is_finite() or delta.length()<8.:
		return fallback.normalized() if fallback.length_squared()>.01 else Vector2.RIGHT
	return delta.normalized()

func cast_screen_axis(local_pointer:Vector2,local_tip:Vector2,intent:Vector2)->Vector2:
	var delta:=local_pointer-local_tip
	# A cursor inside the drawn reach must not reverse the wand's stream
	# or collapse it to a zero-length point.
	if not delta.is_finite() or delta.length()<12. or delta.normalized().dot(intent)<.10:
		return intent
	return delta.normalized()

func aim_cast_pose(local_pointer:Vector2,fallback:Vector2,previous: StringName=&"",previous_slot:=CAST_LEVEL)->Dictionary:
	var intent:=cast_screen_intent(local_pointer,fallback)
	# A visible rod is primary, but nearby projected angles should not
	# turn Luna toward the opposite depth of the real target.
	var planar_intent:=fallback.normalized() if fallback.is_finite() and fallback.length_squared()>.01 else intent
	var selected:={"heading":&"east","slot":CAST_LEVEL}
	var best:=-INF
	for i in DIRECTIONS.size():
		var heading:StringName=DIRECTIONS[i]
		var nominal:=Vector2.from_angle(float(i)*PI/4.)
		# The already approved lowering and middle cels also contain
		# extended rods at useful downward angles. Use them as the
		# actual held aim pose when appropriate rather than digitally
		# rotating the heroine's arm or drawing a bent beam.
		for slot:int in [CAST_LEVEL,CAST_LOWER,CAST_MIDDLE]:
			var geometry:=cast_aim_geometry(heading,slot)
			if not geometry.visible:continue
			var axis:Vector2=geometry.axis
			var aim:=cast_screen_axis(local_pointer,geometry.tip,intent)
			var score:=.72*axis.dot(aim)+.28*axis.dot(intent)+.045*nominal.dot(intent)+.20*nominal.dot(planar_intent)-(.025 if slot!=CAST_LEVEL else 0.)
			# Retain a perfectly reasonable pose at an angular boundary;
			# tiny mouse/foot changes should not make the arm jitter.
			if heading==previous and slot==previous_slot:score+=.022
			if score>best:
				best=score
				selected={"heading":heading,"slot":slot}
	return selected


func aim_cast_facing(local_pointer:Vector2,fallback:Vector2)->StringName:
	return aim_cast_pose(local_pointer,fallback).heading


func cast_reach(heading: StringName) -> float:
	return float(_catalog[cast_bank(heading)].get("depth_reach",0.0))


const FLUTE_PLAYING = preload("res://alpha2d/assets/meadows_slice/characters/luna/interactions/flute-playing.webp")
var _flute_clock := 0.0


func show_flute(elevation: float) -> void:
	# A complete illustrated cel, never a detached hand or flute over an idle face.
	# Breathing scales around the original contact point, not the sprite center.
	_flute_clock += get_physics_process_delta_time()
	if _profile_key!="LUNA":
		var breathing:=sin(_flute_clock*3.3)
		var slot:=0 if breathing<0. else 1
		_profile_visual.present_profile_special("flute",Vector2(0.,-elevation),false,slot,body_visual_size,body_squeeze_ratio*(1.+.006*breathing),eyes_closed)
		_profile_visual.facing=&"south"
		visual_state="flute"
		_hide_contact=false
		_luna_sprite.hide()
		return
	var f := IDLE_HEIGHT_WORLD * _pose_scale(&"south","idle",0) * body_visual_size / float(FLUTE_PLAYING.get_height())
	var breathing := 1.0 + .006 * sin(_flute_clock * 3.3)
	_luna_sprite.texture = FLUTE_PLAYING
	_luna_sprite.material = _native_pose
	_luna_sprite.flip_h = false
	_luna_sprite.z_index = 0
	_luna_sprite.scale = Vector2(f,f*breathing*body_squeeze_ratio)
	_luna_sprite.position = -Vector2(FLUTE_PLAYING.get_width()*.5,FLUTE_PLAYING.get_height()) * _luna_sprite.scale - Vector2(0,elevation)
	visual_state = "flute"
	_hide_contact = false


# Only a verified successful player takeoff calls this. The effect is
# independently anchored to the start's actual support/elevation.
func begin_elemental_leap(spell:int,body:Body)->bool:
	if not is_instance_valid(body) or _profile_key!="LUNA" or not _luna_sprite.is_visible_in_tree():return false
	var origin:=body.global_position-Vector2(0.,body.motion.elevation)
	return _elemental_leap.begin(spell,origin,body.motion.elevation,IDLE_HEIGHT_WORLD*body_visual_size*body_squeeze_ratio,_luna_sprite.z_index)

func advance_elemental_leap(dt:float,body:Body)->void:
	if not is_instance_valid(body):
		_elemental_leap.clear()
		return
	if _elemental_leap.kind<0:return
	var sole_y:=INF
	if _luna_sprite.texture!=null:
		var bounds:=preload("res://alpha2d/scripts/meadows/meadow_ability_sockets.gd").visible_bounds(_luna_sprite)
		sole_y=_luna_sprite.to_global(Vector2(bounds.get_center().x,bounds.end.y)).y
	_elemental_leap.advance(dt,body.motion.elevation,body.global_position-Vector2(0.,body.motion.elevation),_profile_key=="LUNA" and not body.stowed and _luna_sprite.is_visible_in_tree(),sole_y)

# Preparation is a stream of soft elemental vapor behind the heroine.
# It follows the real raised pose; the sprite remains untouched.
func present_magic_stance(active:bool,tint:Color,dt:float,love:=false)->void:
	if _luna_sprite.texture==null:
		_magic_haze.present(false,tint,dt,0.,Vector2.ZERO,0,false)
		return
	var rect:=_luna_sprite.transform*_luna_sprite.get_rect()
	var base_height:=IDLE_HEIGHT_WORLD*body_visual_size*body_squeeze_ratio*visual_scale_factor
	var feet:=Vector2(0.,rect.end.y)
	var body:=get_parent() as Body
	var airborne:=is_instance_valid(body) and not body.motion.grounded and visual_state!="swim"
	_magic_haze.present(active,tint,dt,base_height,feet,_luna_sprite.z_index,_luna_sprite.visible,love,airborne,_elemental_leap.kind==_elemental_leap.LOVE)

# Hand-drawn source cels are registered by actual foot and palm
# coordinates, just like locomotion and the canonical magic banks. Only
# add an authored bank when all three cels have been checked.
func _load_nudge_banks()->void:
	_load_nudge_registry(NUDGE_BANK,_nudge_banks,_nudge_cels)
	_load_nudge_registry(NUDGE_LOW_BANK,_nudge_low_banks,_nudge_low_cels)

func _load_nudge_registry(folder:String,banks:Dictionary,cels:Dictionary)->void:
	var data:Variant=JSON.parse_string(FileAccess.get_file_as_string(folder+"manifest.json"))
	if not data is Dictionary:return
	for key:String in data.get("banks",{}):
		var row:Variant=data.banks[key]
		if not row is Dictionary or not row.get("frames",[]) is Array or row.frames.size()!=3:continue
		if float(row.get("drawn_height",0.0))<=0.0:continue
		var art:Array[Texture2D]=[]
		var good:=true
		for cel:Variant in row.frames:
			if not cel is Dictionary or not cel.get("file","") is String or not cel.get("foot",[]) is Array or cel.foot.size()!=2:
				good=false
				break
			var tex:=load(folder+cel.file) as Texture2D
			if tex==null:
				good=false
				break
			art.append(tex)
		if good:
			banks[key]=row
			cels[key]=art

func _load_jump_registry()->void:
	var data:Variant=JSON.parse_string(FileAccess.get_file_as_string(JUMP_BANK+"manifest.json"))
	if not data is Dictionary:return
	for key:String in data.get("banks",{}):
		var row:Variant=data.banks[key]
		if not row is Dictionary or not row.get("frames",[]) is Array or row.frames.size()!=4 or float(row.get("drawn_height",0.0))<=0.:continue
		var valid:=true
		for frame:Variant in row.frames:
			if not frame is Dictionary or not frame.get("file","") is String or not frame.get("foot",[]) is Array or not frame.get("grip",[]) is Array or frame.foot.size()!=2 or frame.grip.size()!=2:
				valid=false
				break
		if valid:_jump_banks[key]=row

func _present_quick_jump(body:Body,lift:float)->bool:
	# Projection follows the actual ballistic phase. No animation clock
	# delays takeoff, changes air control, or predicts a landing.
	var outlet:=not _wall_outlet_facing().is_zero_approx()
	var quick:=is_instance_valid(body) and (body.motion.quick_jump or outlet) and not body.is_attached() and not body.has_passenger()
	if quick:
		_jump_land_time=0.
	elif _jump_was_air:
		_jump_land_time=JUMP_LAND_TIME if is_instance_valid(body) and body.motion.grounded and body.motion.landing_contact.is_finite() else 0.
	_jump_was_air=quick
	if not quick and (not is_instance_valid(body) or not body.motion.grounded):_jump_land_time=0.
	if not quick and _jump_land_time<=0.:return false
	if not _jump_banks.has(String(direction)):return false
	var key:=String(direction)
	var slot:=3
	if quick:
		var ratio:=body.motion.vertical_speed/maxf(1.,_portal_outlet_lift if outlet else body.QUICK_JUMP_SPEED*body._load_factor())
		slot=0 if ratio>.40 else (2 if ratio<-.30 else 1)
	if not _jump_cels.has(key):
		var textures:Array[Texture2D]=[]
		for frame:Dictionary in _jump_banks[key].frames:
			var texture:=load(JUMP_BANK+frame.file) as Texture2D
			if texture==null:return false
			textures.append(texture)
		_jump_cels[key]=textures
	var bank:Dictionary=_jump_banks[key]
	var frame:Dictionary=bank.frames[slot]
	var foot:=Vector2(float(frame.foot[0]),float(frame.foot[1]))
	_jump_grip=Vector2(float(frame.grip[0]),float(frame.grip[1]))
	var f:=IDLE_HEIGHT_WORLD*_pose_scale(direction,"idle",0)*body_visual_size/float(bank.drawn_height)
	var scale_xy:=Vector2(f,f*body_squeeze_ratio)
	_cel=_jump_cels[key][slot]
	# Same full body/anchor/contact and own illustrated eyelids. A rear-facing
	# cel has no visible eyes and is explicitly registered as such.
	if eyes_closed and not bool(frame.get("eye_free",false)):
		var closed_file:String=frame.get("closed_file","")
		if closed_file.is_empty():return false
		if not _jump_closed_cels.has(closed_file):
			var closed_art:=load(JUMP_BANK+closed_file) as Texture2D
			if closed_art==null or closed_art.get_size()!=_cel.get_size():return false
			_jump_closed_cels[closed_file]=closed_art
		_cel=_jump_closed_cels[closed_file]
	_luna_sprite.texture=_cel
	_luna_sprite.material=palette.pose_material
	_luna_sprite.flip_h=false
	_luna_sprite.z_index=0
	_luna_sprite.scale=scale_xy
	_luna_sprite.position=-foot*scale_xy-Vector2(0,lift)
	visual_state="jump"
	source_key="interactions/jump/"+key
	jump_frame=slot
	cast_pose_frame=-1
	_hand_frame=-1
	_idle_weight=0.
	_landing_time=0.
	_gait_bank=""
	gait_ms=0.
	_hide_contact=false
	flip_empty_motion_x=false
	visual_scale_factor=_pose_scale(direction,"idle",0)
	_apply_edge_finish(source_key,_cel)
	palette.select(source_key,slot)
	palette.pose_material.set_shader_parameter(&"idle_weight",0.)
	_clear_lenses()
	return true

func show_comic_nudge(heading:StringName,mode:String,slot:int,elevation:float,low:=false)->bool:
	var key:="%s/%s"%[heading,mode]
	low=low and _nudge_low_banks.has(key)
	var banks:=_nudge_low_banks if low else _nudge_banks
	var cels:=_nudge_low_cels if low else _nudge_cels
	if slot not in [0,1,2] or not banks.has(key):return false
	var bank:Dictionary=banks[key]
	var frame:Dictionary=bank.frames[slot]
	var closed:=eyes_closed and not bool(frame.get("eye_free",false))
	if closed:
		if not frame.has("closed_patch") or not frame.has("closed_atlas"):return false
		if low:
			if _nudge_low_eye_atlas==null:_nudge_low_eye_atlas=load(NUDGE_LOW_BANK+"closed-lenses.webp") as Texture2D
			if _nudge_low_eye_atlas==null:return false
		else:
			if _nudge_eye_atlas==null:_nudge_eye_atlas=load(NUDGE_BANK+"closed-lenses.webp") as Texture2D
			if _nudge_eye_atlas==null:return false
	var foot:=Vector2(float(frame.foot[0]),float(frame.foot[1]))
	var draw_scale:=IDLE_HEIGHT_WORLD*_pose_scale(heading,"idle",0)*body_visual_size/float(bank.drawn_height)
	var scale_xy:=Vector2(draw_scale,draw_scale*body_squeeze_ratio)
	_cel=cels[key][slot]
	_luna_sprite.texture=_cel
	_luna_sprite.material=palette.pose_material
	_luna_sprite.flip_h=false
	_luna_sprite.z_index=0
	_luna_sprite.position=-foot*scale_xy-Vector2(0,elevation)
	_luna_sprite.scale=scale_xy
	_nudge_grip=Vector2(float(frame.grip[0]),float(frame.grip[1])) if frame.has("grip") else Vector2.INF
	source_key=("interactions/nudge_low/" if low else "interactions/nudge/")+key
	visual_state="nudge"
	nudge_frame=slot
	direction=heading
	_locomotion_direction=heading
	cast_pose_frame=-1
	_idle_weight=0.0
	_hand_frame=-1
	_hide_contact=false
	flip_empty_motion_x=false
	visual_scale_factor=_pose_scale(heading,"idle",0)
	_apply_edge_finish(source_key,_cel)
	palette.select(source_key,slot)
	palette.pose_material.set_shader_parameter(&"idle_weight",0.)
	_clear_lenses()
	if closed:_apply_special_eye_patch(frame,_nudge_low_eye_atlas if low else _nudge_eye_atlas)
	return true

# Common source-relative lens registration: the actual full-body drawing and
# alpha stay unchanged, only the own authored eyelids are sampled before grade.
func _apply_special_eye_patch(frame:Dictionary,texture:Texture2D)->void:
	var patch:Array=frame.closed_patch
	var atlas:Array=frame.closed_atlas
	var size:=_cel.get_size()
	var atlas_size:=texture.get_size()
	palette.pose_material.set_shader_parameter(&"special_eye_atlas",texture)
	palette.pose_material.set_shader_parameter(&"special_eye_target",Vector4(patch[0]/size.x,patch[1]/size.y,(patch[0]+patch[2])/size.x,(patch[1]+patch[3])/size.y))
	palette.pose_material.set_shader_parameter(&"special_eye_uv",Vector4(atlas[0]/atlas_size.x,atlas[1]/atlas_size.y,(atlas[0]+atlas[2])/atlas_size.x,(atlas[1]+atlas[3])/atlas_size.y))
	palette.pose_material.set_shader_parameter(&"special_eye_active",true)

# A startled hand retracts only after the actual registered contact. Opposite
# side views are distinct anatomical right-hand art, never a mirrored fist.
func show_hack_recoil(heading:StringName,elevation:float)->bool:
	if eyes_closed or not RECOIL_GRIPS.has(heading):return false
	if not _recoil_cels.has(heading):_recoil_cels[heading]=load(BANK+"interactions/hack_recoil/"+String(heading)+".webp") as Texture2D
	_cel=_recoil_cels[heading]
	if _cel==null:return false
	var f:=IDLE_HEIGHT_WORLD*_pose_scale(heading,"idle",0)*body_visual_size/560.
	var shape:=Vector2(f,f*body_squeeze_ratio)
	_luna_sprite.texture=_cel
	_luna_sprite.material=palette.pose_material
	_luna_sprite.flip_h=false
	_luna_sprite.z_index=0
	_luna_sprite.scale=shape
	_luna_sprite.position=-Vector2(200,568)*shape-Vector2(0,elevation)
	_recoil_grip=RECOIL_GRIPS[heading]
	source_key="interactions/hack_recoil/"+String(heading)
	visual_state="hack_recoil"
	direction=heading
	_locomotion_direction=heading
	cast_pose_frame=-1
	_idle_weight=0.
	_hand_frame=-1
	_hide_contact=false
	flip_empty_motion_x=false
	visual_scale_factor=_pose_scale(heading,"idle",0)
	_apply_edge_finish(source_key,_cel)
	palette.select(source_key,0)
	palette.pose_material.set_shader_parameter(&"idle_weight",0.)
	_clear_lenses()
	return true

# A new artwork bank only changes the visual pose; the caster and its
# actual trajectory still supply the elevation and all physical contacts.
func _load_air_cast_registry()->void:
	var data:Variant=JSON.parse_string(FileAccess.get_file_as_string(AIR_CAST_BANK+"manifest.json"))
	if not data is Dictionary:return
	for key:String in data.get("banks",{}):
		var row:Variant=data.banks[key]
		if not row is Dictionary or not row.get("frames",[]) is Array or row.frames.size()!=4 or float(row.get("drawn_height",0.))<=0.:continue
		var valid:=true
		for cel:Variant in row.frames:
			if not cel is Dictionary or not cel.get("file","") is String or not cel.get("foot",[]) is Array or not cel.get("tip",[]) is Array or cel.foot.size()!=2 or cel.tip.size()!=2:
				valid=false
				break
		if valid:_air_cast_banks[key]=row

func _air_cast_tip(heading:StringName,slot:int,elevation:float)->Vector2:
	var body:=get_parent() as Body
	if not is_instance_valid(body) or not body.motion.quick_jump or body.motion.grounded or body.is_attached() or body.has_passenger():return Vector2.INF
	var key:=String(heading)
	if not _air_cast_banks.has(key):return Vector2.INF
	var bank:Dictionary=_air_cast_banks[key]
	if not _air_cast_cels.has(key):
		var textures:Array[Texture2D]=[]
		for cel:Dictionary in bank.frames:
			var texture:=load(AIR_CAST_BANK+cel.file) as Texture2D
			if texture==null:return Vector2.INF
			textures.append(texture)
		_air_cast_cels[key]=textures
	var frame:Dictionary=bank.frames[slot]
	var closed:=eyes_closed and not bool(frame.get("eye_free",false))
	if closed:
		if not frame.has("closed_patch") or not frame.has("closed_atlas"):return Vector2.INF
		if _air_cast_eye_atlas==null:_air_cast_eye_atlas=load(AIR_CAST_BANK+"closed-lenses.webp") as Texture2D
		if _air_cast_eye_atlas==null:return Vector2.INF
	var foot:=Vector2(frame.foot[0],frame.foot[1])
	var tip:=Vector2(frame.tip[0],frame.tip[1])
	var size_world:=IDLE_HEIGHT_WORLD*_pose_scale(heading,"idle",0)*body_visual_size/float(bank.drawn_height)
	var draw_scale:=Vector2(size_world,size_world*body_squeeze_ratio)
	_cel=_air_cast_cels[key][slot]
	_luna_sprite.texture=_cel
	_luna_sprite.material=palette.pose_material
	_luna_sprite.flip_h=false
	_luna_sprite.z_index=0
	_luna_sprite.scale=draw_scale
	_luna_sprite.position=-foot*draw_scale-Vector2(0,elevation)
	if cast_pose_frame<0:_locomotion_direction=direction
	direction=heading
	visual_state="cast"
	source_key="interactions/air_cast/"+key
	cast_pose_frame=slot
	jump_frame=-1
	_hand_frame=-1
	_idle_weight=0.
	_hide_contact=false
	flip_empty_motion_x=false
	visual_scale_factor=_pose_scale(heading,"idle",0)
	_apply_edge_finish(source_key,_cel)
	palette.select(source_key,slot)
	palette.pose_material.set_shader_parameter(&"idle_weight",0.)
	_clear_lenses()
	if closed:_apply_special_eye_patch(frame,_air_cast_eye_atlas)
	return (tip-foot)*draw_scale

func show_cast(heading: StringName, slot: int, elevation: float, allow_air_art:=false) -> Vector2:
	if allow_air_art:
		var aerial_tip:=_air_cast_tip(heading,slot,elevation)
		if aerial_tip.is_finite():return aerial_tip
	var bank := cast_bank(heading)
	var clip: Dictionary = _catalog[bank]
	var frame: Dictionary = clip["frames"][slot]
	var foot := Vector2(float(frame["foot"][0]),float(frame["foot"][1]))
	var tip := Vector2(float(frame["tip"][0]),float(frame["tip"][1]))
	var scale_world := IDLE_HEIGHT_WORLD * _pose_scale(heading,"idle",0) * body_visual_size / float(clip["drawn_height"])
	# One calibration for the bank, matched to the established east profile.
	# The whole image, sole and wand tip use the same transform in every cel.
	var draw_scale := Vector2(scale_world * float(clip.get("width_calibration", 1.0)),scale_world*body_squeeze_ratio)
	_cel = _cast_cels(heading)[slot]
	_luna_sprite.texture = _cel
	_apply_edge_finish(bank, _cel)
	_luna_sprite.material = palette.pose_material
	_luna_sprite.flip_h = false
	_luna_sprite.z_index = 0
	_luna_sprite.position = -foot * draw_scale - Vector2(0,elevation)
	_luna_sprite.scale = draw_scale
	source_key = bank
	if cast_pose_frame < 0:
		_locomotion_direction = direction
	direction = heading
	visual_state = "cast"
	cast_pose_frame = slot
	_idle_weight = 0.0
	flip_empty_motion_x = false
	visual_scale_factor = _pose_scale(heading,"idle",0)
	palette.pose_material.set_shader_parameter(&"idle_weight",0.0)
	palette.select(clip.get("palette_key",bank),slot if clip.get("palette_per_cel",false) or not clip.has("palette_key") else 0)
	_clear_lenses()
	if eyes_closed and _ground_cast_eyes.has(String(heading)):
		var patch:Dictionary=_ground_cast_eyes[String(heading)][slot]
		if patch.has("closed_patch"):
			if _ground_cast_eye_atlas==null:_ground_cast_eye_atlas=load(BANK+"wand/closed-cast-lenses.webp") as Texture2D
			if _ground_cast_eye_atlas!=null:_apply_special_eye_patch(patch,_ground_cast_eye_atlas)
	return (tip - foot) * draw_scale


func _apply_fox_lenses(slot:int,source:Texture2D)->void:
	_clear_lenses()
	if not eyes_closed:return
	var target:Rect2=FOX_LENS_TARGETS[slot]
	var patch:Rect2=FOX_LENS_ATLAS[slot]
	var source_size:=source.get_size()
	var atlas_size:=FOX_LENSES.get_size()
	palette.pose_material.set_shader_parameter(&"special_eye_atlas",FOX_LENSES)
	palette.pose_material.set_shader_parameter(&"special_eye_target",Vector4(target.position.x/source_size.x,target.position.y/source_size.y,target.end.x/source_size.x,target.end.y/source_size.y))
	palette.pose_material.set_shader_parameter(&"special_eye_uv",Vector4(patch.position.x/atlas_size.x,patch.position.y/atlas_size.y,patch.end.x/atlas_size.x,patch.end.y/atlas_size.y))
	palette.pose_material.set_shader_parameter(&"special_eye_active",true)


func show_fox_ride(saddle: Vector2, fox_west: bool, rider_scale: float, entry: Vector2, progress: float) -> void:
	visual_state = "fox_ride"
	_hide_contact = true
	queue_redraw()
	_luna_sprite.z_index = 3
	var slot := 0 if progress < .63 else 1
	var settle := smoothstep(0.0,1.0,progress)
	var contact := entry.lerp(saddle,settle)
	contact.y -= sin(progress * PI) * 7.0
	if _profile_key!="LUNA":
		direction=&"west" if fox_west else &"east"
		_locomotion_direction=direction
		_profile_visual.present_profile_rider(contact,fox_west,slot,rider_scale,body_squeeze_ratio,eyes_closed)
		_luna_sprite.hide()
		return
	direction=&"west" if fox_west else &"east"
	_luna_sprite.texture = _ride_cels[slot]
	_luna_sprite.flip_h = fox_west
	# Use the actual player's scale. Mounting never changes it.
	var factor := 177.0 / 370.0 * rider_scale
	var knee := Vector2(333,562) if progress >= .63 else Vector2(334,565)
	if fox_west:
		knee.x = 600.0 - knee.x
	_luna_sprite.position = contact - knee * factor
	_luna_sprite.scale = Vector2.ONE * factor
	palette.pose_material.set_shader_parameter(&"idle_weight",0.0)
	palette.select("interactions/fox-ride",slot)
	_apply_edge_finish("", _luna_sprite.texture)
	_apply_fox_lenses(slot+1,FOX_RIDE)


func show_fox_carry(elevation: float, step_motion: float) -> Vector2:
	visual_state = "fox_carry"
	if _profile_key!="LUNA":
		var mirrored:=direction in [&"west",&"north_west",&"south_west"]
		var slot:=0 if step_motion<=0. else 1+mini(floori(fposmod(step_motion,TAU)/TAU*4.),3)
		_profile_visual.present_profile_special("carry",Vector2(0.,-elevation),mirrored,slot,body_visual_size,body_squeeze_ratio,eyes_closed)
		_luna_sprite.hide()
		_hide_contact=false
		queue_redraw()
		return _profile_visual.registered_grip()
	return _open_palm(elevation,step_motion)


func has_hand_grip() -> bool:
	if _profile_key!="LUNA":return _profile_visual.registered_grip().is_finite()
	# A comic swat has its own registered anatomical grip, not a guess
	# from a distant idle cell. Other nonlocomotion artwork remains separate.
	return _has_ride_grip() or (visual_state=="hack_recoil" and _recoil_grip.is_finite()) or (visual_state=="jump" and _jump_grip.is_finite()) or (visual_state=="nudge" and _nudge_grip.is_finite()) or (_luna_sprite.material == palette.pose_material and visual_state in ["idle","walk","run"])


func sync_profile_eyes()->void:
	if _profile_key!="LUNA":_profile_visual.set_profile_eyes(eyes_closed)


func present_handheld_idle(elevation: float) -> void:
	if _profile_key!="LUNA":return
	if has_hand_grip() and visual_state == "idle" and _hand_frame < 0 and direction in [&"south",&"south_east"] and not eyes_closed:
		_clear_lenses()
		_open_palm(elevation,0.0)


func _has_ride_grip()->bool:
	return _profile_key=="LUNA" and visual_state in ["fox_ride","ride"] and _luna_sprite.texture in _ride_cels


func right_hand_grip() -> Vector2:
	if _profile_key!="LUNA":return _profile_visual.registered_grip()
	if _has_ride_grip():
		var pin:Vector2=FOX_RIDE_GRIPS[_ride_cels.find(_luna_sprite.texture)]
		if _luna_sprite.flip_h:pin.x=600.-pin.x
		return _luna_sprite.transform*pin
	if visual_state=="hack_recoil" and _recoil_grip.is_finite():return _luna_sprite.transform*_recoil_grip
	if visual_state=="jump" and _jump_grip.is_finite():return _luna_sprite.transform*_jump_grip
	if visual_state=="nudge" and _nudge_grip.is_finite():return _luna_sprite.transform*_nudge_grip
	if _luna_sprite.texture == _carry_texture:
		return _luna_sprite.transform * (FOX_PALM_GRIP - FOX_PALM_REGION.position)
	var size := _luna_sprite.texture.get_size()
	if _hand_frame >= 0:
		var frames: Array = RUN_PALM[direction] if visual_state=="run" and RUN_PALM.has(direction) else WALK_PALM[direction]
		return _luna_sprite.transform * (Vector2(frames[_hand_frame]) * size / Vector2(242,319))
	return _luna_sprite.transform * (Vector2(size.x*.5,0) + Vector2(IDLE_PALM[direction]))


func handheld_on_palm() -> bool:
	return _profile_key=="LUNA" and _luna_sprite.texture == _carry_texture and visual_state=="idle"


func _open_palm(elevation: float, step_motion: float) -> Vector2:
	_hide_contact = false
	queue_redraw()
	_luna_sprite.z_index = 0
	_luna_sprite.texture = _carry_texture
	_luna_sprite.flip_h = false # Authored anatomical right hand; no mirroring.
	var carry_scale := FOX_PALM_SCALE * body_visual_size
	_luna_sprite.scale = Vector2.ONE * carry_scale
	var step_bob := sin(step_motion) * 1.1 if step_motion > 0.0 else 0.0
	_luna_sprite.position = (FOX_PALM_REGION.position - FOX_PALM_FOOT) * carry_scale + Vector2(0,step_bob-elevation)
	palette.pose_material.set_shader_parameter(&"idle_weight",0.0)
	palette.select("interactions/fox-palm",0)
	_apply_edge_finish("", _luna_sprite.texture)
	_apply_fox_lenses(0,FOX_PALM)
	return (FOX_PALM_GRIP - FOX_PALM_FOOT) * carry_scale + Vector2(0,step_bob-elevation)


# Idle and the accepted casting masters are the visual anchors. Adjustments
# are tied to the actual bank, not its borrowed palette key.
const IDLE_FINISH := Vector2(0.46, 0.0)
const EDGE_FINISH := {
	"empty/idle/east": IDLE_FINISH,
	"empty/idle/south_east": IDLE_FINISH,
	"empty/idle/south": IDLE_FINISH,
	"empty/idle/south_west": IDLE_FINISH,
	"empty/idle/west": IDLE_FINISH,
	"empty/idle/north_west": IDLE_FINISH,
	"empty/idle/north": IDLE_FINISH,
	"empty/idle/north_east": IDLE_FINISH,
	"wand/aim/south": Vector2(0.14, 0.30),
	"wand/aim/south_east": Vector2(0.26, 0.68),
	"wand/aim/south_west": Vector2(0.14, 0.32),
	"wand/aim/west": Vector2(0.14, 0.21),
	"wand/aim/north": Vector2(0.20, 0.35),
	"wand/aim/north_east": Vector2(0.14, 0.43),
	"wand/aim/north_west": Vector2(0.14, 0.43),
}

# Only these walking atlases have a heavier outer dark band than their idle
# facing. Diagonals need tighter sampling, not a narrower outline.
const OUTLINE_TAPER := {
	"empty/idle/south_east": 1.0,
	"empty/idle/south_west": 1.0,
	"wand/aim/south_east": 0.55,
	"wand/aim/south_west": 0.55,
}

var _finished_bank := ""
var _finished_texture: Texture2D
var _finish_initialized := false

func _apply_edge_finish(bank: String, tex: Texture2D) -> void:
	if _finish_initialized and bank == _finished_bank and tex == _finished_texture:
		return
	_finish_initialized = true
	_finished_bank = bank
	_finished_texture = tex
	var finish: Vector2 = EDGE_FINISH.get(bank, Vector2.ZERO)
	palette.pose_material.set_shader_parameter(&"edge_clarity", finish.x)
	palette.pose_material.set_shader_parameter(&"line_relief", finish.y)
	# The double-density diagonal drawings carry their final exterior line.
	# Apply optional coverage adjustments only to explicitly calibrated banks.
	var trim := float(_catalog.get(bank,{}).get("outer_inset",0.0))
	palette.pose_material.set_shader_parameter(&"outer_inset",trim)
	var taper := float(OUTLINE_TAPER.get(bank, 0.0))
	palette.pose_material.set_shader_parameter(&"outline_taper", taper)
	var bounds := Vector4(0.0, 0.0, 1.0, 1.0)
	if (finish != Vector2.ZERO or taper > 0.0) and tex is AtlasTexture:
		var size: Vector2 = tex.atlas.get_size()
		var r: Rect2 = tex.region
		bounds = Vector4(r.position.x / size.x, r.position.y / size.y,
			r.end.x / size.x, r.end.y / size.y)
	palette.pose_material.set_shader_parameter(&"cel_uv_bounds", bounds)


func _pose_scale(facing: StringName, state: String, slot: int) -> float:
	var row: Dictionary = _scale_calibration.get(String(facing), {})
	var value: Variant = row.get(state, 1.0)
	if value is Array:
		value = value[slot] if slot >= 0 and slot < value.size() else 1.0
	# Keep this visual-only and uniformly scaled around the existing ground anchor.
	return clampf(float(value), SCALE_MIN, SCALE_MAX)

func _duration(clip: Dictionary) -> float:
	var total := 0.0
	for frame in clip.get("frames", []):
		total += float(frame["ms"])
	return maxf(total, 1.0)

func _draw() -> void:
	if _hide_contact:
		return
	var body:=get_parent()
	var lean:=float(body.get_meta("window_lean",0.0))
	var posed:=Fall.frame(body)
	var laid:float=1.0 if posed==2 else (.48 if posed in [1,3] else absf(sin(lean)))
	# The body can rotate on its side, but the contact stays on the grass.
	# Spread it beneath the torso instead of turning the shadow upright.
	var center:=Vector2((Fall.side(body)*24.0*laid if posed>=0 else sin(lean)*88.0)*body_visual_size,-_shadow_height)
	var stature:float=1. if _profile_key=="LUNA" else _profile_visual.Bank.stature(_profile_visual.hero_key)
	var extent:=Vector2(lerpf(68.0,170.0,laid),lerpf(18.0,26.0,laid))*body_visual_size*stature
	draw_set_transform(center.rotated(-lean),-lean)
	draw_texture_rect(_shadow,Rect2(-extent*.5,extent),false,Color(1,1,1,0.65*(1.0-smoothstep(0.0,9.0,lake_immersion))))
	draw_set_transform(Vector2.ZERO)

func _sync_sprite(lift: float) -> void:
	_luna_sprite.texture = _cel
	_apply_edge_finish("empty/idle/%s" % sprite_idle_direction if source_key.is_empty() else source_key, _cel)
	if _cel == null:
		return
	# A denser atlas keeps the author's foot registration in world units.
	var density := maxf(1.0, float(_catalog.get(source_key, {}).get("pixel_density", 1.0)))
	var per_pixel := WORLD_PER_ATLAS_PIXEL / density if not source_key.is_empty() else IDLE_HEIGHT_WORLD / float(_cel.get_height())
	var f := per_pixel * visual_scale_factor * body_visual_size
	_luna_sprite.flip_h = flip_empty_motion_x
	var anchor_x := _cel.get_width() - _anchor.x if flip_empty_motion_x else _anchor.x
	_luna_sprite.position = Vector2(-anchor_x * f, -_anchor.y * f*body_squeeze_ratio - lift)
	_luna_sprite.scale = Vector2(f, f*body_squeeze_ratio)

func _contact_shadow() -> Texture2D:
	var im := Image.create_empty(64, 24, false, Image.FORMAT_RGBA8)
	for y in range(24):
		for x in range(64):
			var r := Vector2((x-31.5) / 31.5, (y-11.5) / 11.5).length()
			im.set_pixel(x, y, Color(0.13,0.09,0.23,0.38 * clampf((1.0-r)*1.8, 0.0, 1.0)))
	return ImageTexture.create_from_image(im)
