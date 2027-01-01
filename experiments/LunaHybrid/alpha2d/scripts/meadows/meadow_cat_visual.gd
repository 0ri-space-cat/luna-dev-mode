extends Sprite2D
## Existing cat art registered to the real body for both summoning routes.
const Art = preload("res://alpha2d/scripts/meadows/yuki_action_art.gd")
const Fall = preload("res://alpha2d/scripts/meadows/meadow_knockdown.gd")
const BASE_SCALE := .31
const FOOT_Y := 28.0
const SHADOW_SCALE := Vector2(.65,.55)

var shadow: Sprite2D
var pose:="idle"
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
	var body := get_parent() as AlphaSkeletonElevationBody2D
	var size_ratio := _display_size if _display_size > 0.0 else body.body_size
	pose="loaf" if body.is_squeezed() else "idle"
	if Fall.active(body):
		var i:=Fall.frame(body)
		texture=Fall.CELS["cat"][i]
		rotation=0.0
		flip_h=Fall.side(body)>0.0
		var dim:=texture.get_size()
		var anchor:=float(Fall.ANCHORS["cat"][i])
		if flip_h: anchor=1.0-anchor
		offset=Vector2(.5-anchor,.5-(1.0-2.0/dim.y))*dim
		scale=Vector2.ONE*(Art.SPAWN_CAT.get_height()*BASE_SCALE/float(Fall.BASIS["cat"]))*size_ratio*Fall.squash(body)
		scale.y*=body.visual_squeeze_ratio(size_ratio)
		scale*=body.loaf_rebound_scale()
		position.y=-body.motion.elevation
		if is_instance_valid(shadow): shadow.scale=SHADOW_SCALE*size_ratio*Vector2(1.45 if i==2 else 1.0,1.0)
		return
	texture=Art.SPAWN_CAT
	offset=Vector2.ZERO
	var temporal_facing:Vector2=body.get_meta(&"temporal_facing",Vector2.ZERO)
	flip_h=temporal_facing.x<0.0
	if body.has_meta(&"module_aim"):
		flip_h=Vector2(body.get_meta(&"module_aim")).x>0.0
	scale = Vector2.ONE * BASE_SCALE * size_ratio
	var squash:=body.visual_squeeze_ratio(size_ratio)
	scale.y*=squash
	var rebound:=body.loaf_rebound_scale()
	scale*=rebound
	position.y = -FOOT_Y * size_ratio*squash*rebound.y - body.motion.elevation
	if is_instance_valid(shadow):
		shadow.scale = SHADOW_SCALE * size_ratio

func capsule_pose_spec(head:float)->Dictionary:
	var body:=get_parent() as AlphaSkeletonElevationBody2D
	var ratio:=clampf(head/(body.BODY_HEIGHT*body.body_size),body.MIN_SQUEEZE_RATIO,1.)
	return {"texture":Art.SPAWN_CAT,"material":material,"scale":Vector2(1.,ratio)*BASE_SCALE*body.body_size,"offset":Vector2.ZERO,"region_enabled":false,"region_rect":Rect2(Vector2.ZERO,Art.SPAWN_CAT.get_size()),"flip_h":flip_h,"origin":Vector2(0.,-FOOT_Y*body.body_size*ratio),"tint":self_modulate*modulate}


func sync_capsule_release_pose()->void:
	_sync_body_projection()
