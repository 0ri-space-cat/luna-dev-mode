extends Node2D
## Separate illustration layers. The button canvas does not share these transforms.
const Background = preload("res://alpha2d/assets/meadows_slice/ui/menu/luna-title-motion-base.jpg")
const Atlas = preload("res://alpha2d/assets/meadows_slice/ui/menu/luna-title-cast.webp")
const Water = preload("res://alpha2d/assets/meadows_slice/ui/menu/luna-title-water.gdshader")

var _actors: Array[Node2D] = []
var _pivots: Array[Vector2] = []
var _clock := 0.0

func _ready() -> void:
	var backdrop := Sprite2D.new()
	backdrop.texture = Background
	backdrop.centered = false
	var material := ShaderMaterial.new()
	material.shader = Water
	backdrop.material = material
	add_child(backdrop)
	_layer(Rect2(579,0,202,213),Vector2(351,410),Vector2(452,607))
	_layer(Rect2(579,250,101,93),Vector2(939,495),Vector2(989,585))
	_layer(Rect2(579,365,187,172),Vector2(1052,438),Vector2(1138,594))
	_layer(Rect2(0,0,559,698),Vector2(587,17),Vector2(794,658))

func _layer(region: Rect2, top_left: Vector2, pivot: Vector2) -> void:
	var mount := Node2D.new()
	mount.position = pivot
	add_child(mount)
	var texture := AtlasTexture.new()
	texture.atlas = Atlas
	texture.region = region
	texture.filter_clip = true
	var picture := Sprite2D.new()
	picture.centered = false
	picture.texture = texture
	picture.position = top_left-pivot
	mount.add_child(picture)
	_actors.append(mount)
	_pivots.append(pivot)

func _process(delta: float) -> void:
	_clock = fmod(_clock + delta,120.0)
	var fridge := sin(_clock*2.35)
	var duck := sin(_clock*3.1 + 1.0)
	var donut := sin(_clock*2.08 + 2.4)
	var luna := sin(_clock*1.72 + 0.32)
	_pose(0,Vector2(fridge*2.0,-(fridge+1.0)*1.75),fridge*.020,fridge*.014)
	_pose(1,Vector2(duck*1.55,-(duck+1.0)*1.65),duck*.018,duck*.014)
	_pose(2,Vector2(donut*1.7,-(donut+1.0)*1.55),donut*.018,donut*.015)
	_pose(3,Vector2(luna*1.4,-(luna+1.0)*1.8),luna*.0035,luna*.009)

func _pose(index: int, shift: Vector2, angle: float, zoom: float) -> void:
	var layer := _actors[index]
	layer.position = _pivots[index]+shift
	layer.rotation = angle
	layer.scale = Vector2.ONE*(1.0 + zoom)
