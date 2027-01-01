extends Sprite2D
signal riding_surface_updated
signal paw_contact(foot: Vector2, body_scale: float)
## Anchored four-cel Meadow wildlife; physics and life remain on the Entity.
## Defaults retain the original fox bank. Configure other authored banks before adding the node.
# Per-cel source-pixel contact on the torso ridge, just behind the neck.
const SADDLE_CELS := [Vector2(146,183), Vector2(146,183), Vector2(145,181), Vector2(147,183)]
const FIRE_TIPS := [
	[Vector2(145,28),Vector2(264,8),Vector2(62,95)],
	[Vector2(145,25),Vector2(265,7),Vector2(65,96)],
	[Vector2(145,30),Vector2(263,8),Vector2(66,92)],
	[Vector2(146,28),Vector2(264,8),Vector2(64,97)],
]
# Registration of the expression to the original mouth/forehead in each cel.
const FACE_OFFSETS := [Vector2(0,0), Vector2(-2,-2), Vector2(-5,0), Vector2(-3,0)]
const REST_CEL := 4
const TUCK_CEL := 5
# Resolution/palette-matched drawings from the existing fox bank; the settling
# bank's first cel is an awake, tucked pose, not the closed-eye sleep sprite.
const TUCK_ART = preload("res://alpha2d/assets/meadows_slice/characters/fox/settle-1.webp")
const TUCK_MASK = preload("res://alpha2d/assets/meadows_slice/characters/fox/coat-mask-settle-1.png")
# Local artwork points under the torso, before mirroring and scale.
const PALM_PINS := [Vector2(184,282),Vector2(181,279),Vector2(185,276),Vector2(184,283)]
const TUCK_PIN := Vector2(193,293)
const WIGGLE_END := .80
const PIXEL = preload("res://alpha2d/assets/meadows_slice/ui/font/Pixel.ttf")
const REST_ART := {
	"fox": [
		[preload("res://alpha2d/assets/meadows_slice/characters/fox/settle-1.webp"), preload("res://alpha2d/assets/meadows_slice/characters/fox/coat-mask-settle-1.png")],
		[preload("res://alpha2d/assets/meadows_slice/characters/fox/settle-2.webp"), preload("res://alpha2d/assets/meadows_slice/characters/fox/coat-mask-settle-2.png")],
		[preload("res://alpha2d/assets/meadows_slice/characters/fox/settle-3.webp"), preload("res://alpha2d/assets/meadows_slice/characters/fox/coat-mask-settle-3.png")],
		[preload("res://alpha2d/assets/meadows_slice/characters/fox/settle-4.webp"), preload("res://alpha2d/assets/meadows_slice/characters/fox/coat-mask-settle-4.png")],
	],
	"turtle": [
		[preload("res://alpha2d/assets/meadows_slice/characters/turtle/settle-1.webp"), preload("res://alpha2d/assets/meadows_slice/characters/turtle/coat-mask-settle-1.png")],
		[preload("res://alpha2d/assets/meadows_slice/characters/turtle/settle-2.webp"), preload("res://alpha2d/assets/meadows_slice/characters/turtle/coat-mask-settle-2.png")],
		[preload("res://alpha2d/assets/meadows_slice/characters/turtle/settle-3.webp"), preload("res://alpha2d/assets/meadows_slice/characters/turtle/coat-mask-settle-3.png")],
		[preload("res://alpha2d/assets/meadows_slice/characters/turtle/settle-4.webp"), preload("res://alpha2d/assets/meadows_slice/characters/turtle/coat-mask-settle-4.png")],
	],
}
const SETTLE_STEP := .085
const WAKE_STEP := .065
# Source rows under the painted front paws. In the last two cels the
# curled tail extends lower in perspective and is not the ground pin.
const FOX_REST_PAW_Y := [303.5, 280.5, 251.5, 211.5]
const FOX_REST_PAW_DEPTH := 2.0
# Authored flattened giant pose: the common LOAF state selects it without
# requiring a different physics body. Future species supply their own cel.
const LOAF_ART=preload("res://alpha2d/assets/meadows_slice/characters/fox/loaf.webp")
const LOAF_MASK=preload("res://alpha2d/assets/meadows_slice/characters/fox/coat-mask-loaf.png")
const LOAF_CONTENT:=Rect2(12,12,1063,878)
const IDLE_CEL = preload("res://alpha2d/assets/meadows_slice/characters/fox/fox-0.webp")
const BLINK_CEL = preload("res://alpha2d/assets/meadows_slice/characters/fox/fox-3.webp")
const STANDING_CONTACT := Vector2(.51,.97)
const IDLE_BLINK_PERIOD := 3.8
const IDLE_BLINK_DURATION := .20
const IDLE_TAIL_SPEED := 4.8
const IDLE_TAIL_AMOUNT := .62
const FOX_SECONDARY = preload("res://alpha2d/assets/meadows_slice/characters/fox/secondary_motion.gdshader")
const FAUNA_COAT = preload("res://alpha2d/assets/meadows_slice/characters/fauna_coat.gdshader")
const EntityBody = preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const GroundPose=preload("res://alpha2d/scripts/meadows/meadow_ground_item_pose.gd")
const Sockets=preload("res://alpha2d/scripts/meadows/meadow_ability_sockets.gd")
const Fall = preload("res://alpha2d/scripts/meadows/meadow_knockdown.gd")
const AttackDrive=preload("res://alpha2d/scripts/meadows/meadow_attack_drive.gd")
var cels: Array[Texture2D] = [
	IDLE_CEL,
	preload("res://alpha2d/assets/meadows_slice/characters/fox/fox-1.webp"),
	preload("res://alpha2d/assets/meadows_slice/characters/fox/fox-2.webp"),
	BLINK_CEL,
]
const ANGRY_CELS: Array[Texture2D]=[
	preload("res://alpha2d/assets/meadows_slice/characters/fox/aggression/angry-0.webp"),
	preload("res://alpha2d/assets/meadows_slice/characters/fox/aggression/angry-1.webp"),
	preload("res://alpha2d/assets/meadows_slice/characters/fox/aggression/angry-2.webp"),
]
const ANGRY_MASKS: Array[Texture2D]=[
	preload("res://alpha2d/assets/meadows_slice/characters/fox/aggression/coat-mask-0.png"),
	preload("res://alpha2d/assets/meadows_slice/characters/fox/aggression/coat-mask-1.png"),
	preload("res://alpha2d/assets/meadows_slice/characters/fox/aggression/coat-mask-2.png"),
]
const COAT_MASKS: Array[Texture2D] = [
	preload("res://alpha2d/assets/meadows_slice/characters/fox/coat-mask-0.png"),
	preload("res://alpha2d/assets/meadows_slice/characters/fox/coat-mask-1.png"),
	preload("res://alpha2d/assets/meadows_slice/characters/fox/coat-mask-2.png"),
	preload("res://alpha2d/assets/meadows_slice/characters/fox/coat-mask-3.png"),
]
const COAT_SLOTS := [&"fur_shadow", &"fur_mid", &"fur_light",
	&"accent_shadow", &"accent_mid", &"accent_light",
	&"trim_shadow", &"trim_mid", &"trim_light"]
# Each new design is six paint swatches. The original, unmodified cel remains the default.
const COAT_PALETTES := {
	&"glacier": ["#5989b9", "#8dbfff", "#caecff", "#8067ae", "#b99bde", "#eddafd"],
}
const COAT_CREAM_COOLING := {&"glacier": 1.0}
## Other species provide their maps and swatches before entering the scene tree.
var coat_masks: Array[Texture2D] = []
# Optional identity-preserving three-frame aggression bank, supplied by species.
var angry_cels:Array[Texture2D]=[]
var angry_masks:Array[Texture2D]=[]
var coat_palettes: Dictionary = {}
var coat_cooling: Dictionary = {}
var coat_mask_has_trim := false
var _coat_layers: Array[ShaderMaterial] = []
var coat_palette: StringName = &"original"
var contacts: Array[Vector2] = [STANDING_CONTACT,Vector2(.50,.97),Vector2(.50,.97),STANDING_CONTACT]
var visual_height := 76.0
var fox_motion := false
# Optional per-species pose bank; a future artist supplies the dedicated
# compressed cel, registered mask, visible bounds and mouth socket.
var loaf_art:Texture2D
var loaf_mask:Texture2D
var loaf_content:=Rect2()
var loaf_mouth_uv:=Vector2.INF
var ground_contact: Sprite2D
var _standing_contact_scale := Vector2.ONE
var _palm := Vector2.INF
var _lift_from := Vector2.ZERO
var _lift_progress := 1.0
var _was_held := false
var _held_time := 0.0
var _carry_rng := RandomNumberGenerator.new()
var held_reaction: StringName = &"none"
var _tuck_bounds: Rect2i
var cel_index := 0
var pose := "idle"
var tail_phase := 0.0
var _art_scale := 1.0
var _fox_material: ShaderMaterial
var _rider_foreground: Sprite2D
var _rider_material: ShaderMaterial
var step_distance := 7.0
var blink_period := IDLE_BLINK_PERIOD
var phase := 0.0
var gait := 0.0
var _fox_step_phase := 0.0
var _last := Vector2.ZERO
var _facing := false
var _bounds: Array[Rect2i] = []
var _sleep_marks: Array[Label] = []
var _sleep_clock := 0.0
var _rest_texture: Texture2D
var _rest_mask: Texture2D
var _rest_bounds: Rect2i
var _rest_bank: Array
var _rest_frame := 0
var _rest_elapsed := 0.0
var _rest_reveal_delay := 0.0

func _ready() -> void:
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR
	var body := get_parent() as Node2D
	_last = body.global_position
	if is_instance_valid(ground_contact):
		_standing_contact_scale = ground_contact.scale
	if fox_motion and loaf_art==null:
		loaf_art=LOAF_ART
		loaf_mask=LOAF_MASK
		loaf_content=LOAF_CONTENT
		loaf_mouth_uv=Vector2(.81,.52)
	if fox_motion and coat_masks.is_empty():
		coat_masks.assign(COAT_MASKS)
		coat_palettes = COAT_PALETTES
		coat_cooling = COAT_CREAM_COOLING
	if fox_motion and angry_cels.is_empty():
		angry_cels.assign(ANGRY_CELS)
		angry_masks.assign(ANGRY_MASKS)
	if not angry_cels.is_empty() or not angry_masks.is_empty():
		var valid_angry:=angry_cels.size()==3 and angry_masks.size()==3 and cels.size()>=3
		if valid_angry:
			for i in 3:
				if angry_cels[i]==null or angry_masks[i]==null or angry_cels[i].get_size()!=cels[i].get_size() or angry_masks[i].get_size()!=cels[i].get_size():valid_angry=false
		if not valid_angry:
			push_warning("Rejected mismatched aggression texture/mask bank")
			angry_cels.clear()
			angry_masks.clear()
	_rest_bank = REST_ART["fox" if fox_motion else "turtle"]
	if fox_motion:
		_tuck_bounds = TUCK_ART.get_image().get_used_rect()
	_set_rest_frame(REST_CEL)
	for tex in cels:
		_bounds.append(tex.get_image().get_used_rect())
	body.set_meta(&"has_authored_rest_pose", true)
	for i in 2:
		var mark := Label.new()
		mark.text = "Z"
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.add_theme_font_override("font", PIXEL)
		mark.add_theme_font_size_override("font_size", [9, 11][i])
		mark.add_theme_color_override("font_color", Color("#f1e4ff"))
		mark.add_theme_color_override("font_outline_color", Color("#605170"))
		mark.add_theme_constant_override("outline_size", 2)
		mark.z_index = 2
		mark.hide()
		add_child(mark)
		_sleep_marks.append(mark)
	var valid_masks := coat_masks.size() == cels.size()
	for i in coat_masks.size():
		if not valid_masks:
			break
		valid_masks = coat_masks[i] != null and coat_masks[i].get_size() == cels[i].get_size()
	if not valid_masks:
		coat_masks.clear()
	region_enabled = not fox_motion and coat_masks.is_empty()
	if fox_motion:
		_fox_material = ShaderMaterial.new()
		_fox_material.shader = FOX_SECONDARY
		_fox_material.set_shader_parameter("lids_cel",BLINK_CEL)
		material = _fox_material
		_rider_material = ShaderMaterial.new()
		_rider_material.shader = FOX_SECONDARY
		_rider_material.set_shader_parameter("lids_cel",BLINK_CEL)
		_rider_material.set_shader_parameter("foreground_only", true)
		_rider_foreground = Sprite2D.new()
		_rider_foreground.material = _rider_material
		_rider_foreground.z_index = 5
		_rider_foreground.hide()
		add_child(_rider_foreground)
		if not coat_masks.is_empty():
			_coat_layers.assign([_fox_material, _rider_material])
	elif not coat_masks.is_empty():
		var coat_material := ShaderMaterial.new()
		coat_material.shader = FAUNA_COAT
		material = coat_material
		_coat_layers.append(coat_material)
	_update_cel(0,body.motion.elevation)
	_apply_coat_palette()

func set_temporary_pigment(enabled:bool,hue:float,vivid:=false)->void:
	for layer in _coat_layers:
		layer.set_shader_parameter("temporary_pigment_enabled",enabled)
		layer.set_shader_parameter("temporary_pigment_hue",hue)
		layer.set_shader_parameter("temporary_pigment_vivid",vivid)

func set_dormant_strength(strength: float) -> void:
	var layer := material as ShaderMaterial
	if layer != null:
		layer.set_shader_parameter("dormant",strength)
	if is_instance_valid(_rider_material):
		_rider_material.set_shader_parameter("dormant",strength)


func set_coat_palette(id: StringName) -> bool:
	if _coat_layers.is_empty() or (id != &"original" and not coat_palettes.has(id)):
		return false
	if id != &"original" and coat_palettes[id].size() != (9 if coat_mask_has_trim else 6):
		return false
	coat_palette = id
	_apply_coat_palette()
	return true


## Mix corresponding shadow, midtone and highlight swatches, not sprite pixels.
func set_coat_palette_mix(from_id: StringName, to_id: StringName, amount: float) -> bool:
	if _coat_layers.is_empty() or not is_finite(amount):
		return false
	var from: Array = coat_palettes.get(from_id, [])
	var to: Array = coat_palettes.get(to_id, [])
	var count := 9 if coat_mask_has_trim else 6
	if from.size() != count or to.size() != count:
		return false
	var t := clampf(amount,0.0,1.0)
	if t <= 0.000001:
		return set_coat_palette(from_id)
	if t >= 0.999999:
		return set_coat_palette(to_id)
	var mixed: Array[Color] = []
	for i in count:
		mixed.append(Color(from[i]).lerp(Color(to[i]), t))
	var cooling := lerpf(float(coat_cooling.get(from_id, 0.0)), float(coat_cooling.get(to_id, 0.0)), t)
	coat_palette = &"blend"
	_apply_coat_swatches(mixed, cooling)
	return true


func _apply_coat_palette() -> void:
	var palette: Array = coat_palettes.get(coat_palette, [])
	_apply_coat_swatches(palette, float(coat_cooling.get(coat_palette, 0.0)))


# The portrait, falling print and live layers must use the same dye model.
# Each caller still supplies its own mask for the currently displayed cel.
static func configure_coat(layer: ShaderMaterial, palette: Array, cooling: float, fox: bool, trim: bool) -> void:
	layer.set_shader_parameter(&"coat_enabled", not palette.is_empty())
	layer.set_shader_parameter(&"fox_continuous_dye", fox)
	layer.set_shader_parameter(&"cream_cooling", cooling)
	layer.set_shader_parameter(&"coat_mask_has_trim", trim)
	for i in palette.size():
		var swatch: Color = palette[i] if palette[i] is Color else Color(palette[i])
		layer.set_shader_parameter(COAT_SLOTS[i], swatch)


func _apply_coat_swatches(palette: Array, cooling: float) -> void:
	for layer in _coat_layers:
		configure_coat(layer,palette,cooling,fox_motion,coat_mask_has_trim)
	if not palette.is_empty():
		modulate = Color.WHITE


# The speed dial can produce less than one of the old idle deadband
# pixels per fixed tick. An actually directed ground step still belongs to
# the distance-based gait; tiny passive contact drift does not.
static func _directed_ground_step(body:EntityBody,travel:Vector2)->bool:
	return body.motion.grounded and not body.is_attached() and not body.direction.is_zero_approx() and travel.dot(body.direction.normalized())>.002


func _physics_process(dt: float) -> void:
	var body := get_parent() as EntityBody
	if body.magic_stasis_remaining>0.0:return
	dt *= body.world_motion_scale
	if dt <= 0.0: return
	var travel := Vector2.ZERO if body.has_meta(&"temporal_discrete") else body.global_position-_last
	if body.has_meta(&"temporal_facing"):
		var facing:Vector2=body.get_meta(&"temporal_facing")
		_facing=facing.x<0.0
	_last = body.global_position
	phase += dt
	if body.is_squeezed():
		if loaf_art!=null:_present_loaf(body)
		else:
			for mark in _sleep_marks:mark.hide()
			_update_cel(0,body.motion.elevation)
			pose="loaf"
			_sync_rest_contact(body,.35)
		return
	if pose=="loaf":
		if loaf_mouth_uv.is_finite():remove_meta(&"ability_mouth_uv")
		pose="idle"
	if Fall.active(body) and not body.is_carried():
		_present_knockdown(body)
		return
	if is_instance_valid(ground_contact):
		ground_contact.visible=not body.is_carried()
	if _was_held and not body.is_carried():
		# Rest may immediately resume after the actual physical release.
		clear_carry_palm()
	if _animate_rest(body, dt):
		if fox_motion:
			_fox_material.set_shader_parameter("eyelid",0.0)
		return
	_sync_rest_contact(body, 0.0)
	var frame_idx := 0
	pose = "idle"
	if fox_motion:
		_animate_fox(body, travel, dt)
		return
	var deliberate:=_directed_ground_step(body,travel)
	var moving:=travel.length()>.17 or deliberate
	if body.is_carried():
		_was_held=true
		pose="held"
		frame_idx=3 if not body.get_parameter("alive") or body.get_parameter("asleep") else 0
		z_index=4
	elif not body.get_parameter("alive") or body.get_parameter("asleep") or float(body.get_meta("window_stagger",0.0))>0.0:
		frame_idx = 3
	elif not body.motion.grounded and body.can_swim() and body._current_water()!=null and body._current_water().deep_basin:
		# Existing relaxed cel until a species swimming pose is authored.
		pose="swim"
		frame_idx=0
		if absf(travel.x)>.08:_facing=travel.x<0
	elif not body.motion.grounded and body.has_meta(&"meadow_volume_drive") and body.get_parameter("ai_enabled") and body.can_fly():
		# A sustained flight holds a real existing pose rather than walking
		# in midair in response to every tiny altitude correction.
		pose="flight"
		frame_idx=0
		if absf(travel.x)>.08:_facing=travel.x<0
	elif moving:
		var previous_step := floori(gait / step_distance) % 4
		gait += travel.length()
		var step := floori(gait / step_distance) % 4
		frame_idx = [0,1,0,2][step]
		if step != previous_step and frame_idx == 0 and body.motion.grounded \
				and not body.direction.is_zero_approx() and travel.dot(body.direction.normalized()) > .17 and travel.length() < 12.0:
			paw_contact.emit(body.global_position-Vector2(0,_shadow_height(body)), body.body_size)
		if absf(travel.x)>.08 or (deliberate and absf(travel.x)>.002):_facing=travel.x<0.
	elif fposmod(phase,blink_period) > blink_period - .17:
		frame_idx = 3
	var angry:=not angry_cels.is_empty() and AttackDrive.expression_active(body)
	if angry:
		var stage:Dictionary=body.get_meta(&"meadow_attack_cycle",{})
		if stage.get("phase")=="WINDUP":
			frame_idx=0
			pose="attack_windup"
		elif stage.get("phase")=="LUNGE":
			pose="attack_lunge"
		if frame_idx==3:frame_idx=0
		# Cel zero is also a moving gait cel, not proof of standing.
		# During a genuine retreat face the displacement, even on cel zero;
		# only a stationary body or the deliberate anticipation faces its target.
		if stage.get("phase")=="WINDUP" or not moving:
			var hostile:EntityBody=body.world_registry.get_entity(body.brain.last_target_id)
			if is_instance_valid(hostile) and absf(hostile.position.x-body.position.x)>.1:
				_facing=hostile.position.x<body.position.x
	_update_cel(frame_idx,body.motion.elevation,angry)
	if body.is_carried() and _palm.is_finite():
		var pin:=body.to_local(Sockets.art_pin(self,"carry",Vector2(.5,.94)))-position
		position=_lift_from.lerp(_palm-pin,smoothstep(0.,1.,_lift_progress))
		position.y-=sin(_lift_progress*PI)*6.
	var tint: Color = body.get_parameter("color")
	modulate = Color.WHITE if coat_palette != &"original" or tint == Color("#b790dd") else tint

# Read-only descriptor used by the Pokeball echo. The real body, facing,
# palette, and current art are untouched until the release commits.
func capsule_pose_spec(head:float)->Dictionary:
	var body:=get_parent() as EntityBody
	var ratio:=clampf(head/(body.BODY_HEIGHT*body.body_size),body.MIN_SQUEEZE_RATIO,1.)
	var custom:=ratio<.999 and loaf_art!=null
	var tex:Texture2D=loaf_art if custom else cels[0]
	var bounds:=loaf_content if custom and loaf_content.has_area() else (Rect2(Vector2.ZERO,tex.get_size()) if custom else Rect2(_bounds[0]))
	var k:=visual_height*body.body_size/maxf(1.,bounds.size.y)
	var draw_scale:=Vector2.ONE*k*ratio if custom else Vector2(k,k*ratio)
	var draw_offset:Vector2
	if custom:
		var pin:=Vector2(bounds.get_center().x,bounds.end.y)
		if _facing:pin.x=tex.get_width()-pin.x
		draw_offset=tex.get_size()*.5-pin
	else:
		var contact:Vector2=contacts[0]
		var anchor:Vector2=(Vector2(.5,.5)-contact)*bounds.size if region_enabled else tex.get_size()*.5-bounds.position-contact*bounds.size
		draw_offset=Vector2(-anchor.x if _facing else anchor.x,anchor.y)
	var m:=material.duplicate() as ShaderMaterial if material is ShaderMaterial else null
	if is_instance_valid(m):
		if not _coat_layers.is_empty():m.set_shader_parameter("coat_mask",loaf_mask if custom else coat_masks[0])
		m.set_shader_parameter("ink_match",Vector3.ZERO)
		m.set_shader_parameter("knockdown_grade",0)
		if fox_motion:
			for key in ["tail_amount","sniff","alarm","eyelid"]:m.set_shader_parameter(key,0.)
	return {"texture":tex,"material":m,"scale":draw_scale,"offset":draw_offset,"region_enabled":region_enabled,"region_rect":Rect2(Vector2.ZERO,tex.get_size()) if custom else bounds,"flip_h":_facing,"origin":Vector2.ZERO,"tint":self_modulate*modulate}


func sync_capsule_release_pose()->void:
	var body:=get_parent() as EntityBody
	if body.is_squeezed() and loaf_art!=null:
		_present_loaf(body)
	else:
		if loaf_mouth_uv.is_finite():remove_meta(&"ability_mouth_uv")
		_update_cel(0,body.motion.elevation)
		pose="loaf" if body.is_squeezed() else "idle"
		_sync_rest_contact(body,.35 if body.is_squeezed() else 0.)


func _present_loaf(body:EntityBody)->void:
	pose="loaf"
	cel_index=0
	for mark in _sleep_marks:mark.hide()
	_rest_frame=0
	_rest_elapsed=0.
	rotation=0.
	z_index=0
	if fox_motion:
		_rider_foreground.hide()
		_fox_material.set_shader_parameter("eyelid",0.)
		for key in ["tail_amount","sniff","alarm"]:_fox_material.set_shader_parameter(key,0.)
		_fox_material.set_shader_parameter("heat",_burn_strength(body))
	for layer in _coat_layers:
		layer.set_shader_parameter("coat_mask",loaf_mask)
		layer.set_shader_parameter("ink_match",Vector3.ZERO)
		layer.set_shader_parameter("knockdown_grade",0)
	texture=loaf_art
	region_rect=Rect2(Vector2.ZERO,texture.get_size())
	flip_h=_facing
	_rendered_size=_visual_body_size(body)
	# Artwork is already compressed anatomically. Calibrate to the actual
	# headroom and keep it square rather than squashing the cel a second time.
	var compressed_size:=_rendered_size*body.visual_squeeze_ratio(_rendered_size)
	var content:=loaf_content if loaf_content.has_area() else Rect2(Vector2.ZERO,texture.get_size())
	var k:=visual_height*compressed_size/content.size.y
	scale=Vector2.ONE*k*body.loaf_rebound_scale()
	var pin:=Vector2(content.get_center().x,content.end.y)
	if flip_h:pin.x=texture.get_width()-pin.x
	offset=texture.get_size()*.5-pin
	position=Vector2(0,-body.motion.elevation)
	if loaf_mouth_uv.is_finite():set_meta(&"ability_mouth_uv",loaf_mouth_uv)
	_sync_rest_contact(body,.35)
	var tint:Color=body.get_parameter("color")
	modulate=Color.WHITE if coat_palette!=&"original" or tint==Color("#b790dd") else tint


func _present_knockdown(body:EntityBody) -> void:
	var i:=Fall.frame(body)
	var kind: String="fox" if fox_motion else "turtle"
	pose="knockdown"
	cel_index=0
	for mark in _sleep_marks: mark.hide()
	rotation=0.0
	z_index=0
	_art_scale=1.0
	texture=Fall.CELS[kind][i]
	region_rect=Rect2(Vector2.ZERO,texture.get_size())
	for coat_layer in _coat_layers:
		coat_layer.set_shader_parameter("coat_mask",Fall.MASKS[kind][i])
		coat_layer.set_shader_parameter("ink_match",Vector3.ZERO)
		coat_layer.set_shader_parameter("knockdown_grade",2 if fox_motion else 3)
	if fox_motion:
		_rider_foreground.hide()
		for key in ["tail_amount","sniff","eyelid","alarm"]:
			_fox_material.set_shader_parameter(key,0.0)
		_fox_material.set_shader_parameter("heat",_burn_strength(body))
	_rendered_size=_visual_body_size(body)
	var k:=visual_height*_rendered_size/float(Fall.BASIS[kind])
	scale=Vector2.ONE*k*Fall.squash(body)
	scale.y*=body.visual_squeeze_ratio(_rendered_size)
	scale*=body.loaf_rebound_scale()
	flip_h=Fall.side(body)<0.0
	var dim:=texture.get_size()
	var anchor:=Vector2(float(Fall.ANCHORS[kind][i]),1.0-2.0/dim.y)
	if flip_h: anchor.x=1.0-anchor.x
	offset=(Vector2(.5,.5)-anchor)*dim
	position=Vector2(0,-body.motion.elevation)
	if is_instance_valid(ground_contact):
		var flat:=1.0 if i==2 else .25
		ground_contact.position=Vector2(Fall.side(body)*10.0*flat*_rendered_size,1.0-_shadow_height(body))
		ground_contact.scale=_standing_contact_scale*_rendered_size*Vector2(1.0+flat*.6,1.0+flat*.25)
	var tint:Color=body.get_parameter("color")
	modulate=Color.WHITE if coat_palette!=&"original" or tint==Color("#b790dd") else tint


# Game sleep is immediate. Its illustration settles through three painted
# in-betweens, then travels the same bank in reverse on waking.
func delay_rest_for_wand(seconds: float) -> void:
	_rest_reveal_delay = seconds


func _animate_rest(body: EntityBody, dt: float) -> bool:
	var available: bool = body.get_parameter("alive") and not body.is_attached() and not body.has_passenger()
	var sleeping: bool = available and body.get_parameter("asleep")
	var goal := REST_CEL if sleeping else 0
	if _rest_reveal_delay > 0.0:
		_rest_reveal_delay = maxf(0.0, _rest_reveal_delay-dt)
		if available:
			position.y = -body.motion.elevation
			if fox_motion and cel_index == REST_CEL:
				position.y += FOX_REST_PAW_DEPTH * _visual_body_size(body)
			if not sleeping:
				for mark in _sleep_marks:
					mark.hide()
			return true
	if not available:
		_rest_frame = 0
		_rest_elapsed = 0.0
	elif _rest_frame != goal:
		_rest_elapsed += dt
		var interval := SETTLE_STEP if sleeping else WAKE_STEP
		# The first wake cel replaces the curled pose immediately on the next tick.
		if not sleeping and _rest_frame == REST_CEL:
			_rest_elapsed = interval
		while _rest_elapsed >= interval and _rest_frame != goal:
			_rest_frame += 1 if sleeping else -1
			_rest_elapsed -= interval
	elif _rest_elapsed > 0.0:
		_rest_elapsed = 0.0

	var settled := sleeping and _rest_frame == REST_CEL
	if not settled:
		_sleep_clock = 0.0
		for mark in _sleep_marks:
			mark.hide()
	if not available or (_rest_frame == 0 and not sleeping):
		return false
	pose = "sleep" if settled else ("settle" if sleeping else "wake")
	_art_scale = 1.0
	z_index = 0
	if fox_motion:
		_fox_material.set_shader_parameter("tail_amount", 0.0)
		_fox_material.set_shader_parameter("sniff", 0.0)
		_fox_material.set_shader_parameter("alarm", 0.0)
		_fox_material.set_shader_parameter("heat", _burn_strength(body))
		_rider_foreground.hide()
	if _rest_frame > 0:
		_set_rest_frame(_rest_frame)
	_update_cel(REST_CEL if _rest_frame > 0 else 0, body.motion.elevation)
	_sync_rest_contact(body, float(_rest_frame) / REST_CEL)
	var tint: Color = body.get_parameter("color")
	modulate = Color.WHITE if coat_palette != &"original" or tint == Color("#b790dd") else tint
	if settled:
		_sleep_clock += dt
		_sync_sleep_marks()
	return true


func _shadow_height(body:EntityBody)->float:
	var support:=GroundPose.support_height(body.position,body.motion,body.surfaces)
	return support if is_finite(support) else 0.0

func _sync_rest_contact(body: EntityBody, settled: float) -> void:
	if not is_instance_valid(ground_contact):
		return
	# A wider ground contact ties the curled torso and its forward paws to
	# the same patch of grass. Standing art uses the original footprint.
	var weight := _visual_body_size(body)
	var facing := -1.0 if _facing else 1.0
	var fall:=sin(float(body.get_meta("window_lean",0.0)))
	if not fox_motion:
		ground_contact.position=Vector2(fall*24.0*weight,1.0-_shadow_height(body))
		ground_contact.scale = _standing_contact_scale * weight * Vector2(1.0+absf(fall)*.5,1.0)
		return
	ground_contact.position = Vector2((facing * settled * 3.0 + fall*24.0)*weight, 1.0 + settled * 3.4 * weight-_shadow_height(body))
	ground_contact.scale = _standing_contact_scale * weight * Vector2.ONE.lerp(Vector2(1.50, 1.65), settled) * Vector2(1.0+absf(fall)*.5,1.0)


func _set_rest_frame(frame: int) -> void:
	var pair: Array = _rest_bank[frame-1]
	if pair[0] == _rest_texture:
		return
	_rest_texture = pair[0]
	_rest_mask = pair[1]
	_rest_bounds = _rest_texture.get_image().get_used_rect()


static func idle_eyelid(elapsed: float, period: float = IDLE_BLINK_PERIOD) -> float:
	var t := fposmod(elapsed,period) - (period - IDLE_BLINK_DURATION)
	return smoothstep(0.0,.055,t) * (1.0-smoothstep(.115,IDLE_BLINK_DURATION,t))


func set_carry_palm(palm: Vector2, ground_start: Vector2, progress: float) -> void:
	_palm = palm
	_lift_from = ground_start
	_lift_progress = progress
	# A held creature may be frozen while the carrier still moves. Its
	# existing frame must remain at the hand even without a cel tick.
	var body:=get_parent() as EntityBody
	if is_instance_valid(body) and body.is_carried() and body.world_motion_scale<=0. and texture!=null:
		var pin:=carry_contact() if fox_motion and cel_index!=REST_CEL else (body.to_local(Sockets.art_pin(self,"carry",Vector2(.5,.94)))-position)
		position=_lift_from.lerp(_palm-pin,smoothstep(0.,1.,_lift_progress))
		position.y-=sin(_lift_progress*PI)*6.
		pose="held"
		z_index=4
		if is_instance_valid(ground_contact):ground_contact.hide()


func clear_carry_palm()->void:
	_was_held=false
	held_reaction=&"none"
	_palm=Vector2.INF
	_art_scale=1.
	z_index=0
	var body:=get_parent() as EntityBody
	if is_instance_valid(body) and not body.is_carried() and body.world_motion_scale<=0. and texture!=null:
		# An exempt carrier can release a frozen passenger. Its own clock
		# need not advance for the frame to leave the former hand.
		_update_cel(3 if body.get_parameter("asleep") else 0,body.motion.elevation)
		pose="idle"
		if is_instance_valid(ground_contact):ground_contact.show()


func _animate_fox(body: EntityBody, travel: Vector2, dt: float) -> void:
	var active: bool = body.get_parameter("alive") and not body.get_parameter("asleep")
	var carried := body.is_carried()
	if carried and not _was_held:
		_held_time = 0.0
		held_reaction = &"none"
		if active and body.get_parameter("ai_enabled"):
			held_reaction = &"tuck" if _carry_rng.randf() < .55 else &"wiggle"
	elif carried:
		_held_time += dt
		if not active or not body.get_parameter("ai_enabled"):
			held_reaction = &"none"
	_was_held = carried
	var deliberate:=_directed_ground_step(body,travel)
	var move := (travel.length()>.21 or deliberate) and not carried
	var index := 0
	var force := 0.0
	var eyelid := 0.0
	pose = "idle"
	if not active:
		pose = "rest"
		index = 3
	elif carried:
		pose = "held"
		if held_reaction != &"none":
			# One small protest after landing in the hand, then a settled pose.
			index = TUCK_CEL
			if held_reaction == &"wiggle" and _held_time >= .23 and _held_time < WIGGLE_END:
				index = [1, TUCK_CEL, 2, TUCK_CEL][mini(3, floori((_held_time - .23) / .145))]
			force = .24 if held_reaction == &"tuck" else .42
		else:
			index = 0
	elif float(body.get_meta("window_stagger",0.0))>0.0:
		pose = "window_fall"
		index = 0
		eyelid = .86
		force = .22
	elif not body.motion.grounded and body.can_swim() and body._current_water()!=null and body._current_water().deep_basin:
		pose="swim"
		index=2
		force=.40
	elif not body.motion.grounded and body.has_meta(&"meadow_volume_drive") and body.get_parameter("ai_enabled") and body.can_fly():
		# Stable approved airborne cel: the wing feedback may alternate
		# thrust each fixed tick, not visual leap/land each tick.
		pose="flight"
		index=2
		force=.40
	elif not body.motion.grounded:
		pose = "leap" if body.motion.vertical_speed > 0 else "land"
		index = 2 if body.motion.vertical_speed > 0 else 1
		force = .40
	elif move:
		pose = "panic" if body.get("_panic_running") else ("trot" if travel.length() > .98 else "walk")
		# High dial settings lengthen the stride instead of skipping several
		# drawings in one tick. Larger bodies naturally take longer steps.
		var stride := (5.5 if pose in ["panic","trot"] else 7.0) * sqrt(float(body.get_parameter("size")))
		var previous_step := floori(_fox_step_phase)
		_fox_step_phase = fposmod(_fox_step_phase + minf(travel.length()/stride,dt*22.0),4.0)
		var step := floori(_fox_step_phase)
		index = [0,1,0,2][step]
		# Each change of support is a footfall, not an idle timer.
		if step != previous_step and not body.direction.is_zero_approx() \
				and travel.dot(body.direction.normalized()) > .21 and travel.length() < 12.0:
			paw_contact.emit(body.global_position-Vector2(0,_shadow_height(body)), body.body_size)
		force = .70 if pose == "walk" else 1.0
	else:
		pose = "sniff" if body.get("activity") == "sniff" and body.get_parameter("ai_enabled") else "idle"
		eyelid = idle_eyelid(phase,blink_period)
		force = .85 if pose == "sniff" else IDLE_TAIL_AMOUNT
	var angry:bool=active and not carried and not angry_cels.is_empty() and AttackDrive.expression_active(body) and not body.get("_panic_running") and float(body.get("spell_fright_remaining"))<=0.
	if angry:
		eyelid=0.
		var stage:Dictionary=body.get_meta(&"meadow_attack_cycle",{})
		if stage.get("phase")=="WINDUP":
			pose="attack_windup"
			force=.25
			index=0
		elif stage.get("phase")=="LUNGE":
			pose="attack_lunge"
	var fright: float = clampf(float(body.get("spell_fright_remaining")) * 8.0, 0.0, 1.0) if active and not carried else 0.0
	if fright > 0.0:
		eyelid = 0.0
	_art_scale = .68 if carried else 1.0
	z_index = 4 if carried else 0
	if carried:
		_facing = true
	elif (absf(travel.x)>.12 or (deliberate and absf(travel.x)>.002)) and pose!="window_fall":
		_facing=travel.x<0.
	elif pose == "sniff" and not body.has_meta(&"temporal_facing"):
		_facing = not bool(body.get("face_right"))
	tail_phase += dt * (12.0 if pose == "panic" else (10.0 if pose == "trot" else (7.5 if carried else IDLE_TAIL_SPEED)))
	if angry and (not move or pose=="attack_windup"):
		var hostile:EntityBody=body.world_registry.get_entity(body.brain.last_target_id)
		if is_instance_valid(hostile) and absf(hostile.position.x-body.position.x)>.1:
			_facing=hostile.position.x<body.position.x
	var sniff := (.5 + .5 * sin(phase * 9.0)) if pose == "sniff" and index == 0 and not angry else 0.0
	var heat := _burn_strength(body)
	# Reuse the registered expression only on the standing-bank kick cels,
	# not on the differently drawn tucked face.
	var protest := .47 if carried and held_reaction == &"wiggle" and index in [1,2] else 0.0
	_fox_material.set_shader_parameter("heat",heat)
	_fox_material.set_shader_parameter("tail_phase",tail_phase)
	_fox_material.set_shader_parameter("tail_amount",force)
	_fox_material.set_shader_parameter("eyelid",eyelid)
	_fox_material.set_shader_parameter("sniff",sniff * (1.0-fright))
	_fox_material.set_shader_parameter("alarm",maxf(fright,protest))
	_fox_material.set_shader_parameter("face_offset",FACE_OFFSETS[mini(3,index)])
	var lift := 0.0 if carried and _palm.is_finite() else body.motion.elevation
	_update_cel(index,lift,angry)
	if carried and _palm.is_finite():
		# Pin the underside of *this frame*, so both tucking and a little
		# kick rotate around the palm, not the old ground pivot.
		var pulse := 0.0
		if held_reaction == &"wiggle":
			var u := clampf((_held_time-.23)/(WIGGLE_END-.23),0.0,1.0)
			pulse = sin(u*TAU*1.35) * sin(PI*u)
		rotation = .10 * pulse
		var point := carry_contact()
		var t := smoothstep(0.0,1.0,_lift_progress)
		position = _lift_from.lerp(_palm-point,t)
		position.y -= sin(_lift_progress*PI)*6.0
	_rider_foreground.visible = body.has_rider()
	if _rider_foreground.visible:
		_rider_foreground.texture = texture
		_rider_foreground.flip_h = flip_h
		_rider_foreground.offset = offset
		_rider_material.set_shader_parameter("heat",heat)
		_rider_material.set_shader_parameter("tail_phase",tail_phase)
		_rider_material.set_shader_parameter("tail_amount",force)
		_rider_material.set_shader_parameter("eyelid",eyelid)
		_rider_material.set_shader_parameter("sniff",sniff * (1.0-fright))
		_rider_material.set_shader_parameter("alarm",fright)
		_rider_material.set_shader_parameter("face_offset",FACE_OFFSETS[mini(3,index)])
	var tint: Color = body.get_parameter("color")
	modulate = Color.WHITE if coat_palette != &"original" or tint == Color("#b790dd") else tint
	if _rider_foreground.visible:
		riding_surface_updated.emit()


func _burn_strength(body: EntityBody) -> float:
	return clampf(float(body.thermal_state.get("remaining",0.0)) * 2.8,0.0,1.0) \
		if body.thermal_state.get("mode") == "burn" else 0.0


func _sync_sleep_marks() -> void:
	var facing := -1.0 if flip_h else 1.0
	var inverse_scale := Vector2(1.0 / scale.x, 1.0 / scale.y)
	var baseline := (offset.y + float(_rest_bounds.position.y) - texture.get_height() * .5) * scale.y - 7.0
	for i in _sleep_marks.size():
		var mark := _sleep_marks[i]
		var lag := _sleep_clock - i * .29
		var cycle := fposmod(lag, 1.65)
		mark.visible = lag >= 0.0 and cycle < .98
		if not mark.visible:
			continue
		var alpha := smoothstep(0.0,.13,cycle) * (1.0-smoothstep(.56,.98,cycle))
		mark.self_modulate = Color(1.0,1.0,1.0,alpha)
		mark.scale = inverse_scale
		mark.position = Vector2(facing * (19.0 + i * 9.0 + cycle * 4.0) - 5.0,
			baseline - i * 10.0 - cycle * 9.0) * inverse_scale


var _display_size := -1.0
var _rendered_size := 1.0


func present_body_size(value: float) -> void:
	_display_size = value
	var body:=get_parent() as EntityBody
	value=body._active_body_size(value) if is_instance_valid(body) else value
	if body.is_squeezed():
		if loaf_art!=null:_present_loaf(body)
		else:
			_update_cel(0,body.motion.elevation)
			pose="loaf"
		return
	if Fall.active(body):
		_present_knockdown(body)
		return
	if not is_equal_approx(value, _rendered_size):
		scale *= value / _rendered_size
		if fox_motion and cel_index == REST_CEL:
			position.y += FOX_REST_PAW_DEPTH * (value - _rendered_size)
		_rendered_size = value
	_sync_rest_contact(get_parent() as EntityBody, float(_rest_frame) / REST_CEL)
	if _rest_frame == REST_CEL:
		_sync_sleep_marks()
	if fox_motion and _rider_foreground.visible:
		riding_surface_updated.emit()


func finish_body_size_preview() -> void:
	_display_size = -1.0


func _visual_body_size(body: EntityBody) -> float:
	return body._active_body_size(_display_size) if _display_size > 0.0 else body.body_size


func _update_cel(which: int,height: float,angry:=false) -> void:
	angry=angry and which>=0 and which<angry_cels.size() and which<angry_masks.size()
	cel_index = which
	var resting := which == REST_CEL
	var tucked := which == TUCK_CEL
	var crop := _rest_bounds if resting else (_tuck_bounds if tucked else _bounds[which])
	# The cel register resets native rotation every physics tick. Retain the
	# separate window-inertia lean after normal paw contact alignment.
	var body := get_parent() as EntityBody
	if body.has_meta(&"module_aim"):
		var aim:Vector2=body.get_meta(&"module_aim")
		if absf(aim.x)>.05:_facing=aim.x<0.0
	rotation = float(body.get_meta("window_lean",0.0)) if is_instance_valid(body) and not body.is_attached() else 0.0
	for layer in _coat_layers:
		var mask := angry_masks[which] if angry else (_rest_mask if resting else (TUCK_MASK if tucked else coat_masks[which]))
		if layer.get_shader_parameter(&"coat_mask") != mask:
			layer.set_shader_parameter(&"coat_mask", mask)
		var correction := Vector3.ZERO
		if resting and fox_motion:
			correction = Vector3(-9,-3,-3)/255.0 if _rest_frame == REST_CEL else Vector3(-12,-14,0)/255.0
		elif tucked:
			correction = Vector3(-12,-14,0)/255.0
		elif resting:
			correction = Vector3(-12,-4,6)/255.0 if _rest_frame == REST_CEL else Vector3(-7,-4,14)/255.0
		layer.set_shader_parameter("ink_match", correction)
		layer.set_shader_parameter("knockdown_grade",0)
	texture = angry_cels[which] if angry else (_rest_texture if resting else (TUCK_ART if tucked else cels[which]))
	region_rect = crop
	var basis := _bounds[0].size.y if resting or tucked or _was_held else crop.size.y
	_rendered_size = _visual_body_size(body)
	var k := visual_height*_art_scale*_rendered_size/float(basis)
	if resting and _rest_frame == 1: # Register the first drawn crouch against the idle shoulder.
		k *= .965
	scale = Vector2.ONE*k
	var breath := 1.0 if not resting or _rest_frame < REST_CEL else 1.0 + .015 * sin(_sleep_clock*TAU/2.5)
	scale.y *= breath*body.visual_squeeze_ratio(_rendered_size)
	scale*=body.loaf_rebound_scale()
	var rest_contact := Vector2(.51,.99)
	if fox_motion and _rest_frame == REST_CEL:
		rest_contact = Vector2(.53,.99)
	var contact: Vector2 = rest_contact if resting or tucked else contacts[which]
	var anchor := (Vector2(.5,.5)-contact)*Vector2(crop.size)
	if not region_enabled:
		# Keep the raw texture's transparent bleed so tail motion is never cropped.
		anchor = texture.get_size() * .5 - Vector2(crop.position) - contact * Vector2(crop.size)
	if resting and fox_motion:
		anchor.y = texture.get_height() * .5 - FOX_REST_PAW_Y[_rest_frame - 1]
	flip_h = _facing
	offset = Vector2(-anchor.x if _facing else anchor.x,anchor.y)
	position = Vector2(0,-height)
	if resting and fox_motion:
		# Keep the paws fixed even while vertical breathing scale changes.
		position.y += FOX_REST_PAW_DEPTH * _visual_body_size(body)


func carry_contact() -> Vector2:
	var pin: Vector2 = TUCK_PIN if cel_index == TUCK_CEL else PALM_PINS[mini(cel_index,3)]
	if flip_h:
		pin.x = texture.get_width() - pin.x
	return ((pin - texture.get_size() * .5 + offset) * scale).rotated(rotation)


func saddle_contact() -> Vector2:
	# Return the currently visible back point in body-local space, including
	# facing, size, cel offset and actual elevation. Not a fixed air offset.
	var source: Vector2 = SADDLE_CELS[mini(cel_index, 3)]
	if flip_h:
		source.x = texture.get_width() - source.x
	return position + (source - texture.get_size() * .5 + offset) * scale


func fire_tips() -> PackedVector2Array:
	var points := PackedVector2Array()
	if not fox_motion or texture == null:
		return points
	if pose=="loaf":
		for uv:Vector2 in [Vector2(.12,.43),Vector2(.46,.05),Vector2(.82,.19)]:
			if flip_h:uv.x=1.-uv.x
			points.append(to_global((uv-Vector2(.5,.5))*texture.get_size()+offset))
		return points
	if pose=="knockdown":
		for uv:Vector2 in [Vector2(.22,.24),Vector2(.54,.12),Vector2(.84,.24)]:
			if flip_h: uv.x=1.0-uv.x
			points.append(to_global((uv-Vector2(.5,.5))*texture.get_size()+offset))
		return points
	if cel_index in [REST_CEL, TUCK_CEL]:
		var bounds := Rect2(_rest_bounds if cel_index == REST_CEL else _tuck_bounds)
		for point: Vector2 in [Vector2(.44,.07), Vector2(.82,.035), Vector2(.16,.71)]:
			var pin := bounds.position + bounds.size * point
			if flip_h:
				pin.x = texture.get_width() - pin.x
			points.append(to_global(pin - texture.get_size() * .5 + offset))
		return points
	var dims := texture.get_size()
	for i in 3:
		var pixel: Vector2 = FIRE_TIPS[cel_index][i]
		if i == 2:
			var uv := pixel / dims
			var amount: float = _fox_material.get_shader_parameter("tail_amount")
			var mask := (1.0 - smoothstep(.13,.39,uv.x)) * smoothstep(.19,.33,uv.y) * (1.0 - smoothstep(.75,.91,uv.y))
			pixel += Vector2(cos(tail_phase) * .010 * dims.x, sin(tail_phase) * .033 * dims.y) * mask * amount
		if flip_h:
			pixel.x = dims.x - pixel.x
		points.append(to_global(pixel - dims*.5 + offset))
	return points
