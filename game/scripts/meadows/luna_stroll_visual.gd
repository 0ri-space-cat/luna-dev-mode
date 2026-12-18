extends Node2D
## Draws the project sprite banks against the body's real ground position.
## A quarantined atlas is never loaded, including as a fallback.
const Palette = preload("res://scripts/meadows/luna_palette.gd")
const BANK := "res://assets/meadows_slice/characters/luna/"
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
var _cache: Dictionary = {}
var _cel: Texture2D
var _anchor := Vector2.ZERO
var _shadow := _contact_shadow()
var _hide_contact := false
var _carry_texture := AtlasTexture.new()
var _ride_cels: Array[AtlasTexture] = []
var _sprite := Sprite2D.new()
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
# Hem registration in pixels of the standing master and each walk cel.
# X is relative to centre. Westward atlases are mirrored only below the hem.
const STEP_FIT := {
	&"east": [Vector2(8,192), Vector2(10,140), Vector2(10,140), Vector2(10,140), Vector2(10,140)],
	&"west": [Vector2(-8,192), Vector2(10,140), Vector2(10,140), Vector2(10,140), Vector2(10,140)],
	&"north": [Vector2(2,189), Vector2(2,138), Vector2(2,137), Vector2(2,136), Vector2(2,136)],
	&"south": [Vector2(5,187), Vector2(2,134), Vector2(2,134), Vector2(2,134), Vector2(2,134)],
	&"north_east": [Vector2(1,191), Vector2(0,140), Vector2(1,140), Vector2(1,140), Vector2(1,140)],
	&"north_west": [Vector2(-1,191), Vector2(0,140), Vector2(1,140), Vector2(1,140), Vector2(1,140)],
	&"south_east": [Vector2(14,193), Vector2(9,138), Vector2(9,138), Vector2(9,138), Vector2(9,138)],
	&"south_west": [Vector2(-14,193), Vector2(9,138), Vector2(9,138), Vector2(9,138), Vector2(9,138)],
}
var _step_slot := -1
var _landing_time := 0.0
var _step_heading := &""


func _ready() -> void:
	_carry_texture.atlas = FOX_PALM
	_carry_texture.region = FOX_PALM_REGION
	_carry_texture.filter_clip = true
	for i in 2:
		var frame := AtlasTexture.new()
		frame.atlas = FOX_RIDE
		frame.region = Rect2(i * 600,0,600,600)
		frame.filter_clip = true
		_ride_cels.append(frame)
	_sprite.centered = false
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_sprite.material = palette.pose_material
	add_child(_sprite)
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
	show_pose(Vector2.ZERO, 0.0, false, 0.0)

func _verified_locomotion(key: String) -> Dictionary:
	var clip: Dictionary = _catalog.get(key, {})
	if not _verified_status.has(clip.get("status", "")) or str(clip.get("atlas", "")).begins_with("review/"):
		return {}
	return clip


var _hover_cels: Array[AtlasTexture] = []
var _hover_clock := 0.0
var _hover_palette: Palette


var body_visual_size := 1.0


func show_weightless(dt: float, lift: float) -> void:
	if _hover_cels.is_empty():
		var sheet := preload("res://assets/meadows_slice/characters/luna/interactions/bag-vortex.webp")
		for i in [1,2]:
			var cel := AtlasTexture.new()
			cel.atlas = sheet
			cel.region = Rect2(418*i,0,418,628)
			cel.filter_clip = true
			_hover_cels.append(cel)
		_hover_palette = Palette.new()
		_hover_palette.pose_material.set_shader_parameter("vortex_hair",true)
	_hover_clock += dt
	var bob := sin(_hover_clock * 3.0)
	var slot := 0 if bob < 0.0 else 1
	_hover_palette.select("interactions/bag-vortex",slot + 1)
	_sprite.texture = _hover_cels[slot]
	_sprite.material = _hover_palette.pose_material
	_sprite.flip_h = direction in [&"west",&"north_west",&"south_west"]
	_sprite.scale = Vector2.ONE * IDLE_HEIGHT_WORLD * body_visual_size / 576.0
	_sprite.position = -Vector2(232 if _sprite.flip_h else 186,580) * _sprite.scale - Vector2(0,lift + bob*2.5)


func locomotion_heading() -> Vector2:
	var facing := _locomotion_direction if cast_pose_frame >= 0 else direction
	return Vector2.from_angle(float(DIRECTIONS.find(facing)) * PI / 4.0)


func show_pose(input: Vector2, distance: float, running: bool, elevation: float, preview_facing: Vector2 = Vector2.ZERO) -> void:
	# A brief aim pose may face the spell, but must not take over travel or idle.
	if cast_pose_frame >= 0:
		direction = _locomotion_direction
	cast_pose_frame = -1
	_sprite.material = palette.pose_material
	_sprite.z_index = 0
	if _hide_contact:
		_hide_contact = false
		queue_redraw()
	var walking := input.length_squared() > 0.002 and distance > 0.035
	var facing := input if input.length_squared() > .002 else preview_facing
	if facing.length_squared() > .002:
		direction = DIRECTIONS[posmod(roundi(facing.angle() / (PI / 4.0)), 8)]
	_locomotion_direction = direction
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
	if visual_state == "walk" and next_state == "idle" and _step_heading == direction and elevation <= 0.01:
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
		visual_state = "idle"
		flip_empty_motion_x = false
		source_key = ""
		palette.select("empty/idle/%s" % sprite_idle_direction, 0)
	else:
		if key != _gait_bank:
			var old_clip: Dictionary = _catalog.get(_gait_bank, {})
			gait_ms = fposmod(gait_ms, _duration(old_clip)) / _duration(old_clip) * _duration(clip)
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
		_cel = _motion_cel(key, clip, slot)
		_anchor = Vector2(float(clip["pivot"][0]), float(clip["pivot"][1]))
		visual_scale_factor = _pose_scale(direction, next_state, slot)
		if clip.get("registration","") == "whole_cels_f6":
			visual_scale_factor = _pose_scale(direction,"idle",0)
		visual_state = next_state
		# The archived westward empty-hand locomotion cels are east-facing.
		# Correct their display handedness only here, never in an item bank or idle.
		flip_empty_motion_x = direction in [&"west", &"north_west", &"south_west"]
		source_key = key
		if next_state != "walk":
			palette.select(key, slot)
	if visual_state == "walk":
		_sync_step(_cel, _step_slot, elevation)
	elif _landing_time > 0.0:
		var passing := 1 if _step_slot < 2 else 3
		var walk_key := "empty/walk/%s" % direction
		_sync_step(_motion_cel(walk_key, _verified_locomotion(walk_key), passing), passing, elevation)
	else:
		_sync_sprite(elevation)

func _motion_cel(key: String, clip: Dictionary, slot: int) -> AtlasTexture:
	var cache_key := "%s/%d" % [key, slot]
	if not _cache.has(cache_key):
		var region: Array = clip.frames[slot]["rect"]
		var tex := AtlasTexture.new()
		tex.atlas = load(BANK + str(clip["atlas"]))
		tex.region = Rect2(region[0], region[1], region[2], region[3])
		tex.filter_clip = true
		_cache[cache_key] = tex
	return _cache[cache_key]

func _sync_step(step: AtlasTexture, slot: int, lift: float) -> void:
	var master: Texture2D = _idle[String(direction)]
	var fit: Array = STEP_FIT[direction]
	var hem: Vector2 = fit[0]
	var joint: Vector2 = fit[slot+1]
	var mirrored := direction in [&"west",&"north_west",&"south_west"]
	var scale_px := IDLE_HEIGHT_WORLD * _pose_scale(direction,"idle",0) * body_visual_size / master.get_height()
	var contact := visual_state == "walk" and gait_ms < 22.0
	var bob := 2.0 * sin(gait_ms * TAU * 2.0 / _duration(_catalog[source_key])) if visual_state == "walk" and not contact else 0.0
	_sprite.texture = master
	_sprite.flip_h = false
	_sprite.scale = Vector2.ONE * scale_px
	_sprite.position = Vector2(-master.get_width()*0.5, -master.get_height()+bob)*scale_px - Vector2(0,lift)
	var bank := "empty/idle/%s" % direction
	palette.select(bank,0)
	_apply_edge_finish(bank, master)
	if contact:
		return
	var mat := palette.pose_material
	var profile := direction in [&"east", &"west"]
	var diagonal := direction in [&"south_east", &"south_west"]
	var half_width := 60.0 if profile else (25.0 if diagonal else 24.0)
	if diagonal or direction in [&"north_east", &"north_west"]:
		joint.y += 3.0
	if diagonal and slot == 3:
		joint.y += 3.0
	if direction == &"south":
		joint.y += 2.0
	var spread := profile and slot != 1
	mat.set_shader_parameter("step_fit",Vector3(half_width,1.28 if spread else 1.0,3.8 if spread else 0.0))
	mat.set_shader_parameter("step_sway",sin(gait_ms * TAU / _duration(_catalog[source_key])) if visual_state == "walk" else 0.0)
	mat.set_shader_parameter("step_sheet",step.atlas)
	mat.set_shader_parameter("step_joint",step.region.position + Vector2(147.0,0.0) + joint)
	mat.set_shader_parameter("step_hem",Vector2(hem.x+master.get_width()*0.5,hem.y))
	mat.set_shader_parameter("step_ratio",Vector2(-0.59 if mirrored else 0.59,(192.5-joint.y)/(master.get_height()-hem.y-bob)))

# The world physics clock stops when the hacking panel freezes the world.
# Apply only to the actual idle artwork, never to missing-motion fallbacks.
func advance_idle(dt: float, stationary: bool) -> void:
	_landing_time = maxf(0.0, _landing_time - dt)
	var active := stationary and visual_state == "idle" and _cel != null and IDLE_HAIR.has(sprite_idle_direction)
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
	var blink := eyes_closed or (clock >= 1.73 and clock < 1.83) or (
		clock >= 5.51 and clock < 5.61) or (clock >= 9.44 and clock < 9.54)
	if not blink:
		return
	if direction == &"south" and sprite_idle_direction == &"south":
		_sprite.texture = SOUTH_BLINK
	elif IDLE_LENSES.has(sprite_idle_direction):
		var lenses: Array = IDLE_LENSES[sprite_idle_direction]
		palette.pose_material.set_shader_parameter(&"lens_a", lenses[0])
		palette.pose_material.set_shader_parameter(&"lens_b", lenses[1])

func _clear_lenses() -> void:
	palette.pose_material.set_shader_parameter(&"lens_a", Vector4.ZERO)
	palette.pose_material.set_shader_parameter(&"lens_b", Vector4.ZERO)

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


func cast_reach(heading: StringName) -> float:
	return float(_catalog[cast_bank(heading)].get("depth_reach",0.0))


func show_cast(heading: StringName, slot: int, elevation: float) -> Vector2:
	var bank := cast_bank(heading)
	var clip: Dictionary = _catalog[bank]
	var frame: Dictionary = clip["frames"][slot]
	var foot := Vector2(float(frame["foot"][0]),float(frame["foot"][1]))
	var tip := Vector2(float(frame["tip"][0]),float(frame["tip"][1]))
	var scale_world := IDLE_HEIGHT_WORLD * _pose_scale(heading,"idle",0) * body_visual_size / float(clip["drawn_height"])
	# One calibration for the bank, matched to the established east profile.
	# The whole image, sole and wand tip use the same transform in every cel.
	var draw_scale := Vector2(scale_world * float(clip.get("width_calibration", 1.0)),scale_world)
	_cel = _cast_cels(heading)[slot]
	_sprite.texture = _cel
	_apply_edge_finish(bank, _cel)
	_sprite.material = palette.pose_material
	_sprite.flip_h = false
	_sprite.z_index = 0
	_sprite.position = -foot * draw_scale - Vector2(0,elevation)
	_sprite.scale = draw_scale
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
	return (tip - foot) * draw_scale


func show_fox_ride(saddle: Vector2, fox_west: bool, rider_scale: float, entry: Vector2, progress: float) -> void:
	visual_state = "fox_ride"
	_hide_contact = true
	queue_redraw()
	_sprite.z_index = 3
	var slot := 0 if progress < .63 else 1
	_sprite.texture = _ride_cels[slot]
	_sprite.flip_h = fox_west
	# Use the actual player's scale. Mounting never changes it.
	var factor := 177.0 / 370.0 * rider_scale
	var knee := Vector2(333,562) if progress >= .63 else Vector2(334,565)
	if fox_west:
		knee.x = 600.0 - knee.x
	var settle := smoothstep(0.0,1.0,progress)
	var contact := entry.lerp(saddle,settle)
	contact.y -= sin(progress * PI) * 7.0
	_sprite.position = contact - knee * factor
	_sprite.scale = Vector2.ONE * factor
	palette.pose_material.set_shader_parameter(&"idle_weight",0.0)
	palette.select("interactions/fox-ride",slot)
	_apply_edge_finish("", _sprite.texture)


func show_fox_carry(elevation: float, step_motion: float) -> Vector2:
	visual_state = "fox_carry"
	_hide_contact = false
	queue_redraw()
	_sprite.z_index = 0
	_sprite.texture = _carry_texture
	_sprite.flip_h = false # Authored anatomical right hand; no mirroring.
	var carry_scale := FOX_PALM_SCALE * body_visual_size
	_sprite.scale = Vector2.ONE * carry_scale
	var step_bob := sin(step_motion) * 1.1 if step_motion > 0.0 else 0.0
	_sprite.position = (FOX_PALM_REGION.position - FOX_PALM_FOOT) * carry_scale + Vector2(0,step_bob-elevation)
	palette.pose_material.set_shader_parameter(&"idle_weight",0.0)
	palette.select("interactions/fox-palm",0)
	_apply_edge_finish("", _sprite.texture)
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
	"empty/walk/east": Vector2(1.0, 0.32),
	"empty/walk/west": Vector2(1.0, 0.32),
	"empty/walk/south": Vector2(0.89, 0.26),
	"empty/walk/south_east": Vector2(0.91, 0.40),
	"empty/walk/south_west": Vector2(0.91, 0.40),
	"empty/walk/north": Vector2(0.57, 0.48),
	"empty/walk/north_east": Vector2(0.84, 0.57),
	"empty/walk/north_west": Vector2(0.84, 0.57),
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
	"empty/walk/south_east": 0.53,
	"empty/walk/south_west": 0.53,
	"wand/aim/south_east": 0.55,
	"wand/aim/south_west": 0.55,
	"empty/walk/east": 1.0,
	"empty/walk/west": 1.0,
	"empty/walk/south": 1.0,
	"empty/walk/north": 0.50,
}

# Only the soft, compressed side-walk drawings need internal transition
# correction: silhouette narrowing alone doesn't sharpen the glasses/brim.
const WALK_PROFILE_CLARITY := {
	"empty/walk/east": 1.0,
	"empty/walk/west": 1.0,
}

var _finished_bank := ""
var _finished_texture: Texture2D
var _finish_initialized := false

func _apply_edge_finish(bank: String, tex: Texture2D) -> void:
	palette.pose_material.set_shader_parameter("step_ratio",Vector2.ZERO)
	if _finish_initialized and bank == _finished_bank and tex == _finished_texture:
		return
	_finish_initialized = true
	_finished_bank = bank
	_finished_texture = tex
	var finish: Vector2 = EDGE_FINISH.get(bank, Vector2.ZERO)
	palette.pose_material.set_shader_parameter(&"edge_clarity", finish.x)
	palette.pose_material.set_shader_parameter(&"line_relief", finish.y)
	var taper := float(OUTLINE_TAPER.get(bank, 0.0))
	palette.pose_material.set_shader_parameter(&"outline_taper", taper)
	palette.pose_material.set_shader_parameter(&"walk_profile_clarity", float(WALK_PROFILE_CLARITY.get(bank, 0.0)))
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
	draw_texture_rect(_shadow, Rect2(Vector2(-34, -9) * body_visual_size, Vector2(68, 18) * body_visual_size), false, Color(1,1,1,0.65))

func _sync_sprite(lift: float) -> void:
	_sprite.texture = _cel
	_apply_edge_finish("empty/idle/%s" % sprite_idle_direction if source_key.is_empty() else source_key, _cel)
	if _cel == null:
		return
	# A denser atlas keeps the author's foot registration in world units.
	var density := maxf(1.0, float(_catalog.get(source_key, {}).get("pixel_density", 1.0)))
	var per_pixel := WORLD_PER_ATLAS_PIXEL / density if not source_key.is_empty() else IDLE_HEIGHT_WORLD / float(_cel.get_height())
	var f := per_pixel * visual_scale_factor * body_visual_size
	_sprite.flip_h = flip_empty_motion_x
	var anchor_x := _cel.get_width() - _anchor.x if flip_empty_motion_x else _anchor.x
	_sprite.position = Vector2(-anchor_x * f, -_anchor.y * f - lift)
	_sprite.scale = Vector2(f, f)

func _contact_shadow() -> Texture2D:
	var im := Image.create_empty(64, 24, false, Image.FORMAT_RGBA8)
	for y in range(24):
		for x in range(64):
			var r := Vector2((x-31.5) / 31.5, (y-11.5) / 11.5).length()
			im.set_pixel(x, y, Color(0.13,0.09,0.23,0.38 * clampf((1.0-r)*1.8, 0.0, 1.0)))
	return ImageTexture.create_from_image(im)
