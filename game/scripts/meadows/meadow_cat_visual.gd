extends Sprite2D
## Existing cat art registered to the real body for both summoning routes.
const Art = preload("res://scripts/meadows/yuki_action_art.gd")
const BASE_SCALE := .31
const FOOT_Y := 28.0
const SHADOW_SCALE := Vector2(.65,.55)

var shadow: Sprite2D
var _display_size := -1.0


func present_body_size(value: float) -> void:
	_display_size = value
	_sync_body_projection()


func finish_body_size_preview() -> void:
	_display_size = -1.0


func _ready() -> void:
	texture = Art.SPAWN_CAT
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_sync_body_projection()


func _physics_process(_dt: float) -> void:
	_sync_body_projection()


func _sync_body_projection() -> void:
	var body := get_parent() as SkeletonElevationBody2D
	var size_ratio := _display_size if _display_size > 0.0 else body.body_size
	scale = Vector2.ONE * BASE_SCALE * size_ratio
	position.y = -FOOT_Y * size_ratio - body.motion.elevation
	if is_instance_valid(shadow):
		shadow.scale = SHADOW_SCALE * size_ratio
