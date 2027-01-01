extends RefCounted
## Alpha is a real embedded F6 viewport, not a rescaled second simulation.
## Translate only the actual title window and sample its motion in physics.
const Law=preload("res://mechanics/window_jolt_law.gd")
var alpha:RefCounted
var dragging:=false
var positioned:=false
var grab:=Vector2.ZERO
var pending:=Vector2.ZERO
var speed:=Vector2.ZERO
var applied_count:=0
func setup(owner:RefCounted):alpha=owner
func _clamp(at:Vector2)->Vector2:
 var host:Control=alpha.host;var window:Control=alpha.window
 return at.clamp(Vector2(12.,82.),(host.size-window.size-Vector2(12.,12.)).max(Vector2(12.,82.))).round()
func position_for(default:Vector2)->Vector2:
 return _clamp(alpha.window.position if positioned else default)
func reset():
 dragging=false;pending=Vector2.ZERO;speed=Vector2.ZERO
func permitted()->bool:
 if not is_instance_valid(alpha.scene) or not alpha.scene.prepared or not alpha.window.visible or not alpha.can_open():return false
 var s:Node=alpha.scene
 return alpha.transition<0. and not alpha.held_transfer and not alpha.drag_candidate and not s.external_hold and not alpha.host.get_tree().paused and not alpha.host.desktop.is_menu_open()
func route(event:InputEvent)->bool:
 if not permitted():reset();return false
 if dragging and event is InputEventMouseMotion:
  if not event.button_mask&MOUSE_BUTTON_MASK_LEFT:dragging=false;return true
  var old:Vector2=alpha.window.position
  alpha.window.position=_clamp(event.position-grab);positioned=true
  pending+=alpha.window.position-old
  return true
 if dragging and event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
  dragging=false;return true
 if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
  var title:=Rect2(alpha.window.position+Vector2(88.,0.),Vector2(maxf(0.,alpha.window.size.x-88.),30.))
  if title.has_point(event.position):
   alpha.scene.cancel_native();dragging=true;grab=event.position-alpha.window.position
   pending=Vector2.ZERO;speed=Vector2.ZERO
   return true
 return false
func step(dt:float):
 if not permitted() or not is_finite(dt) or dt<=0.:reset();return
 var motion:=pending;pending=Vector2.ZERO
 var next:=Law.sample(speed,motion,dt);var jolt:=Law.jolt(speed,next);speed=next
 if jolt.length()<=2.:return
 # F6 inverse canvas projection, additionally remove the embedding scale.
 var pixels:Vector2=jolt*Vector2(alpha.viewport.size)/alpha.content.size
 var world_jolt:Vector2=alpha.viewport.get_canvas_transform().affine_inverse().basis_xform(pixels)
 alpha.scene.apply_window_jolt(world_jolt.limit_length(Law.JOLT_CAP),true)
 applied_count+=1
