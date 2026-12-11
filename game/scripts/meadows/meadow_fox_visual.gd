extends Sprite2D
## The original four Meadow presentation cels; physics and life remain on the Entity.
const EntityBody = preload("res://scripts/skeleton/entity_body_2d.gd")
const CEL := [
	preload("res://assets/meadows_slice/characters/fox/fox-0.webp"),
	preload("res://assets/meadows_slice/characters/fox/fox-1.webp"),
	preload("res://assets/meadows_slice/characters/fox/fox-2.webp"),
	preload("res://assets/meadows_slice/characters/fox/fox-3.webp"),
]
const CONTACT := [Vector2(.51,.97),Vector2(.50,.97),Vector2(.50,.97),Vector2(.51,.97)]
var phase := 0.0
var gait := 0.0
var _last := Vector2.ZERO
var _facing := false
var _bounds: Array[Rect2i] = []

func _ready() -> void:
	var body := get_parent() as Node2D
	_last = body.global_position
	for tex in CEL:
		_bounds.append(tex.get_image().get_used_rect())
	region_enabled = true
	_update_cel(0,0.0)

func _physics_process(dt: float) -> void:
	var body := get_parent() as EntityBody
	var travel := body.global_position-_last
	_last = body.global_position
	phase += dt
	var frame_idx := 0
	if not body.get_parameter("alive") or body.get_parameter("asleep"):
		frame_idx = 3
	elif travel.length() > .17:
		gait += travel.length()
		frame_idx = [0,1,0,2][floori(gait/7.0)%4]
		if absf(travel.x) > .08: _facing = travel.x < 0
	elif fposmod(phase,3.8) > 3.63:
		frame_idx = 3
	_update_cel(frame_idx,body.motion.elevation)
	var tint: Color = body.get_parameter("color")
	modulate = Color.WHITE if tint == Color("#b790dd") else tint

func _update_cel(which: int,height: float) -> void:
	var crop := _bounds[which]
	texture = CEL[which]
	region_rect = crop
	var body := get_parent() as EntityBody
	var k := 76.0*float(body.get_parameter("size"))/float(crop.size.y)
	scale = Vector2.ONE*k
	var contact: Vector2 = CONTACT[which]
	var anchor := (Vector2(.5,.5)-contact)*Vector2(crop.size)
	flip_h = _facing
	offset = Vector2(-anchor.x if _facing else anchor.x,anchor.y)
	position.y = -height
