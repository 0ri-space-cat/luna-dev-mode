extends RefCounted
## Temporary transparent desktop viewport for the ONE actual creature rig.
## The registered body and collider remain parked in the primary world; only
## the original visible rig is temporarily reparented for cross-window display.
var host:Control
var layer:SubViewportContainer
var viewport:SubViewport
var stage:Node3D
var camera:Camera3D
var visual:Node3D
var parent:Node3D
var custody_state:RefCounted

func setup(owner:Control):
 host=owner

func active()->bool:return is_instance_valid(visual)

func _create():
 layer=SubViewportContainer.new();layer.name="CreatureDragForeground"
 layer.stretch=true;layer.mouse_filter=Control.MOUSE_FILTER_IGNORE;layer.focus_mode=Control.FOCUS_NONE;layer.z_index=9
 layer.process_mode=Node.PROCESS_MODE_ALWAYS;host.add_child(layer);layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);layer.hide()
 viewport=SubViewport.new();viewport.name="CreatureDragViewport";viewport.world_3d=World3D.new();viewport.transparent_bg=true
 viewport.msaa_3d=host.game_viewport.msaa_3d;viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED;viewport.physics_object_picking=false
 layer.add_child(viewport)
 stage=Node3D.new();stage.name="OriginalCreatureModelSpace";viewport.add_child(stage)
 camera=Camera3D.new();camera.name="CreatureDragCamera";stage.add_child(camera);camera.current=true

func begin(model:Node3D,original:Node3D)->bool:
 if active():return visual==model and parent==original
 if not is_instance_valid(model) or not is_instance_valid(original) or model.get_parent()!=original:return false
 if not is_instance_valid(layer):_create()
 if host.world.camera.projection!=Camera3D.PROJECTION_ORTHOGONAL:return false
 visual=model;parent=original
 custody_state=host.world.hero_state_for(original)
 if custody_state!=null and not custody_state.bind_shell_visual(original,model,self,stage):
  visual=null;parent=null;custody_state=null;return false
 viewport.world_3d.environment=host.world.get_world_3d().environment
 visual.reparent(stage,true)
 viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS;layer.show();sync_camera()
 return true

func sync_camera():
 if not active() or not is_instance_valid(host.world):return
 var main:Camera3D=host.world.camera
 var frame:Rect2=host.game_rect();var extent:Vector2=host.size
 if frame.size.x<1. or frame.size.y<1. or extent.x<1. or extent.y<1.:return
 camera.projection=main.projection;camera.keep_aspect=main.keep_aspect;camera.near=main.near;camera.far=main.far
 camera.h_offset=main.h_offset;camera.v_offset=main.v_offset
 camera.global_transform=main.global_transform
 # The outer transparent viewport has full desktop bounds. Matching the
 # visible game-frame pixel scale and center also displays the rig beyond it.
 var units:float=main.size/(frame.size.x if main.keep_aspect==Camera3D.KEEP_WIDTH else frame.size.y)
 var shift:Vector2=extent*.5-frame.get_center()
 camera.size=units*(extent.x if main.keep_aspect==Camera3D.KEEP_WIDTH else extent.y)
 camera.global_position+=main.global_basis.x*shift.x*units-main.global_basis.y*shift.y*units

func stop(model:Node3D=null):
 if active() and (model==null or model==visual):
  if is_instance_valid(parent):visual.reparent(parent,true)
  else:visual.queue_free()
  if custody_state!=null:custody_state.clear_shell_visual(self)
  custody_state=null;visual=null;parent=null
 if not active() and is_instance_valid(layer):
  layer.hide();viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
