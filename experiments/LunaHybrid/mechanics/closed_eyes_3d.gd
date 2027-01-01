extends Node
## The approved F6 variant 05. Physical held-input state is independent of
## time scale and the render-only memory of visual perception.
signal perception_changed(eyes_open:bool)
const TRANSITION_SECONDS:=.36
const LID_SECONDS:=.12
const MIN_RADIUS:=.18
const MAX_RADIUS:=.27
const WorldShader=preload("res://assets/meadows_slice/fx/closed_eyes.gdshader")
const HUDShader=preload("res://assets/meadows_slice/fx/closed_eyes_ui.gdshader")
var world:Node3D
var gameplay:Node
var held:=false
var amount:=0.
var lid_amount:=0.
var world_filter:ColorRect
var world_buffer:BackBufferCopy
var hud_filter:ColorRect
var hud_buffer:BackBufferCopy

func setup(owner:Node3D,mechanics:Node):
	world=owner;gameplay=mechanics
	name="HeldEyePerception"
	process_mode=Node.PROCESS_MODE_ALWAYS
	# 3D world first; original HUD is at layer 5. Recapture explicitly
	# after the first pass, so monochrome HUD does not overwrite negative
	# world with the original colour screen texture.
	world_filter=_layer(4,WorldShader)
	world_buffer=world_filter.get_parent().get_child(0)
	hud_filter=_layer(6,HUDShader)
	hud_buffer=hud_filter.get_parent().get_child(0)

func _layer(index:int,shader:Shader)->ColorRect:
	var layer:=CanvasLayer.new();layer.layer=index
	add_child(layer)
	var buffer:=BackBufferCopy.new()
	buffer.copy_mode=BackBufferCopy.COPY_MODE_VIEWPORT
	layer.add_child(buffer);buffer.hide()
	var filter:=ColorRect.new();filter.mouse_filter=Control.MOUSE_FILTER_IGNORE
	filter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mat:=ShaderMaterial.new();mat.shader=shader
	filter.material=mat;layer.add_child(filter);filter.hide()
	return filter

func eyes_open()->bool:return not held

func _set_held(value:bool):
	if held==value:return
	held=value;gameplay.eye_hold=value
	if is_instance_valid(gameplay.hud):gameplay.hud.set_eyes_closed(value)
	if value:
		gameplay.click_goal=Vector3.INF;gameplay.click_run=false
		gameplay.magic_held=false;gameplay.cancel_pointer()
	perception_changed.emit(not value)

func release(immediate:=false):
	_set_held(false)
	if immediate:
		amount=0.;lid_amount=0.
		_update_render()

func _input(event:InputEvent):
	if is_instance_valid(gameplay) and is_instance_valid(gameplay.luna_nap) and gameplay.luna_nap.route(event):get_viewport().set_input_as_handled();return
	if is_instance_valid(gameplay) and is_instance_valid(gameplay.time_forward) and gameplay.time_forward.active():get_viewport().set_input_as_handled();return
	if is_instance_valid(gameplay) and is_instance_valid(gameplay.phantom_wand) and gameplay.phantom_wand.route(event):get_viewport().set_input_as_handled();return
	if not is_instance_valid(gameplay) or not event is InputEventKey:return
	if is_instance_valid(gameplay.camera_runtime) and gameplay.camera_runtime.released_luna:return
	if is_instance_valid(gameplay.door_runtime) and gameplay.door_runtime.busy():get_viewport().set_input_as_handled();return
	var key:Key=event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode
	if key!=KEY_V:return
	# Release always wins, even if an existing modal has taken focus.
	if not event.pressed and held:
		release();get_viewport().set_input_as_handled();return
	if event.ctrl_pressed or event.alt_pressed or event.meta_pressed:return
	if event.pressed and not event.echo and not get_tree().paused and not gameplay.modal() and not gameplay.hud.utility_artifacts.compass_dragging and not gameplay.hud.utility_artifacts.hourglass_dragging and gameplay.hud.hud.dragged_item.is_empty():
		_set_held(true)
	get_viewport().set_input_as_handled()

func _notification(what:int):
	if what==NOTIFICATION_WM_WINDOW_FOCUS_OUT and is_instance_valid(gameplay):release()

func _physics_process(dt:float):
	if not is_instance_valid(gameplay):return
	if get_tree().paused:
		release(true)
		return
	amount=move_toward(amount,1. if held else 0.,dt/TRANSITION_SECONDS)
	lid_amount=move_toward(lid_amount,1. if held else 0.,dt/LID_SECONDS)
	# Real-time independent of paused/slow simulation and natural blink.
	if is_instance_valid(world.girl):world.girl.set_held_eye_amount(lid_amount)

func _process(_dt:float):
	if is_instance_valid(gameplay):_update_render()

func _update_render():
	if not is_instance_valid(world_filter):return
	var visible_now:=amount>0.
	world_filter.visible=visible_now;world_buffer.visible=visible_now
	hud_filter.visible=visible_now;hud_buffer.visible=visible_now
	world_filter.material.set_shader_parameter("amount",smoothstep(0.,1.,amount))
	hud_filter.material.set_shader_parameter("amount",smoothstep(0.,.62,amount))
	if is_instance_valid(world.girl):
		world.girl.set_held_eye_amount(lid_amount)
	if not visible_now:return
	var view:=get_viewport().get_visible_rect().size
	if view.x<=0. or view.y<=0.:return
	# Same region proportional to projected sprite height as F6, but
	# derived from the actual volumetric body and camera. Include jumping,
	# body resize and camera movement rather than screen-center tracking.
	var foot:Vector2=world.camera.unproject_position(world.girl.to_global(Vector3.ZERO))
	var head:Vector2=world.camera.unproject_position(world.girl.to_global(Vector3.UP*2.39))
	var projected_center:Vector2=(foot+head)*.5
	world_filter.material.set_shader_parameter("focus_uv",projected_center/view)
	world_filter.material.set_shader_parameter("focus_radius",clampf(absf(head.y-foot.y)*.60/view.y,MIN_RADIUS,MAX_RADIUS))
