extends CanvasLayer
## Local presentation of a committed/pending real time transaction.
## It never writes the world, calendar, profile or timeline.
const FLASH=preload("res://alpha2d/assets/meadows_slice/fx/rift_time_flash.gdshader")
const DEPART:=.19
const ARRIVE:=.56
var _panel:ColorRect
var _shader:ShaderMaterial
var _phase:="DEPART"
var _age:=0.
var _clock:=0.

func _ready()->void:
	layer=71
	process_mode=Node.PROCESS_MODE_ALWAYS
	_panel=ColorRect.new()
	_panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	_shader=ShaderMaterial.new()
	_shader.shader=FLASH
	_panel.material=_shader
	add_child(_panel)
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func arrive()->void:
	if not is_inside_tree():
		queue_free()
		return
	_phase="ARRIVE"
	_age=0.
	if is_instance_valid(_shader):_shader.set_shader_parameter("coverage",1.)

func _process(dt:float)->void:
	# Presentation time only. Forward increases the density of native
	# physics ticks; the transition must not accelerate with the world.
	var real_dt:=clampf(dt/maxf(Engine.time_scale,.01),0.,.10)
	_clock+=real_dt
	_age+=real_dt
	var amount:=1.
	if _phase=="DEPART":amount=smoothstep(0.,DEPART,_age)
	elif _phase=="ARRIVE":
		amount=1.-smoothstep(0.,ARRIVE,_age)
		if _age>=ARRIVE:
			queue_free()
			return
	_shader.set_shader_parameter("coverage",amount)
	_shader.set_shader_parameter("clock",_clock)
