extends CanvasLayer
## The recovery log has a fixed origin in the suspended world.

signal finished
const DURATION := 10.0

var elapsed := 0.0
var active := false
var _world: Node2D
var _anchor := Vector2.ZERO

@onready var _text: Label = $Message


func _ready() -> void:
	hide()


func begin(world: Node2D, anchor: Vector2, recorded: bool) -> void:
	_world = world
	_anchor = anchor
	elapsed = 0.0
	active = true
	_text.text = "Simulation suspended\nEvent queue cleared\nRecovery checkpoint selected"
	if recorded:
		_text.text += "\nIncident recorded"
	show()
	_update_position()


func end() -> void:
	active = false
	hide()


func _process(delta: float) -> void:
	if not active:
		return
	_update_position()
	elapsed = minf(elapsed + delta, DURATION)
	if elapsed >= DURATION:
		active = false
		finished.emit()


func _update_position() -> void:
	_text.position = _world.get_global_transform_with_canvas() * _anchor
