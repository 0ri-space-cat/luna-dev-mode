extends SubViewportContainer
## Presentation-only copy of the exact native mesh currently in custody.
## Real item RID/slot/physics stays in its existing transaction until drop.
const Tools=preload("res://tools3d/held_tools.gd")
const Swing=preload("res://tools3d/hook_swing.gd")
const EDGE:=256.
var viewport:SubViewport
var stage:Node3D
var camera:Camera3D
var pivot:Node3D
var model:Node3D
var source:Node3D
var source_was_visible:=false
var restore_source:=false
var owner_key:=""
var hud:Control
var swing:=Swing.new()
var age:=0.
var flat_mode:=false
var return_tween:Tween
func _ready():
 name="NativePhysicalDragMesh"
 mouse_filter=Control.MOUSE_FILTER_IGNORE;stretch=true;size=Vector2.ONE*EDGE;z_index=80
 viewport=SubViewport.new();viewport.size=Vector2i(256,256);viewport.msaa_3d=Viewport.MSAA_4X
 viewport.transparent_bg=true;viewport.own_world_3d=true;viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
 add_child(viewport)
 stage=Node3D.new();viewport.add_child(stage)
 pivot=Node3D.new();stage.add_child(pivot)
 camera=Camera3D.new();camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.near=.01;camera.far=100.;stage.add_child(camera);camera.current=true
 hide();set_physics_process(false)
# UI custody carries the exact 2D icon until a successful world release.
# Only an already spatial object uses the mesh preview below.
func begin_flat(key:String,at:Vector2,from:Vector2,edge:float):
 finish(owner_key);cancel_return()
 owner_key=key;flat_mode=true;age=0.;swing.begin(from);swing.retarget(at)
 if is_instance_valid(hud):
  hud.native_flat_drag=true;hud.native_drag_model=false;hud.drag_flat_edge=edge;hud.drag_screen=at;hud.drag_tilt=0.;hud.queue_redraw()
 hide();set_physics_process(true)
func begin(key:String,src:Node3D,at:Vector2,from:Vector2,world_camera:Camera3D,pose:=Basis.IDENTITY,hide_src:=false)->bool:
 if not is_instance_valid(src) or not is_instance_valid(camera):return false
 finish(owner_key);cancel_return()
 var copied:=src.duplicate(0) as Node3D
 if not is_instance_valid(copied):return false
 source=src;source_was_visible=src.visible;restore_source=hide_src;owner_key=key;model=copied;flat_mode=false
 # No script, signal or physics body is cloned. This is the existing
 # authored mesh, exact paint, outlines and material resources only.
 pivot.add_child(model);model.transform=Transform3D(pose,Vector3.ZERO);model.show()
 var a:=Transform3D(pose,Vector3.ZERO)*Tools.bounds(model)
 if not a.has_volume():finish(owner_key);return false
 var extent:=maxf(.05,maxf(a.size.x,maxf(a.size.y,a.size.z)))
 camera.position=Vector3(1.7,1.35,3.8)*maxf(1.,extent)
 camera.look_at(Vector3.ZERO)
 var plane:=camera.global_basis.inverse()
 var lo:=Vector3(INF,INF,INF);var hi:=Vector3(-INF,-INF,-INF)
 for i:int in 8:
  var q:=plane*a.get_endpoint(i);lo=lo.min(q);hi=hi.max(q)
 # The picked model hangs from its upper projected silhouette. The cursor
 # remains the physical pivot even as the mesh swings in three dimensions.
 var hook:=Vector3((lo.x+hi.x)*.5,hi.y-.07*(hi.y-lo.y),(lo.z+hi.z)*.5)
 model.position=-(camera.global_basis*hook)
 var viewport_height:=float(world_camera.get_viewport().get_visible_rect().size.y)
 var units_to_pixels:=viewport_height/maxf(.1,world_camera.size)
 var projected:=maxf(hi.x-lo.x,hi.y-lo.y)
 var pixel_edge:=clampf(projected*units_to_pixels,42.,133.)
 camera.size=projected*EDGE/pixel_edge
 if hide_src:src.hide()
 age=0.;swing.begin(from);swing.retarget(at);position=at-size*.5;pivot.basis=Basis.IDENTITY
 modulate.a=.50;viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 if is_instance_valid(hud):hud.native_drag_model=true;hud.queue_redraw()
 show();set_physics_process(true);return true
func retarget(key:String,at:Vector2):
 if key!=owner_key or owner_key.is_empty() or not at.is_finite():return
 swing.retarget(at);position=at-size*.5
 if flat_mode and is_instance_valid(hud):hud.drag_screen=at;hud.queue_redraw()
func _physics_process(dt:float):
 if owner_key.is_empty():return
 if flat_mode:
  swing.tick(dt)
  if is_instance_valid(hud):hud.drag_tilt=-swing.angle.y*.75;hud.drag_screen=swing.pointer;hud.queue_redraw()
  return
 if not is_instance_valid(source) or not is_instance_valid(model):finish(owner_key);return
 age+=dt;swing.tick(dt)
 pivot.basis=swing.rotation_in(camera.global_basis)*Basis.from_scale(Vector3.ONE*lerpf(.72,1.,smoothstep(0.,.09,age)))
 modulate.a=lerpf(.50,1.,smoothstep(0.,.075,age))
func finish(key:String):
 if key!=owner_key:return
 if restore_source and is_instance_valid(source):source.visible=source_was_visible
 restore_source=false;source=null;owner_key="";flat_mode=false
 if is_instance_valid(model):model.free()
 model=null
 if is_instance_valid(viewport):viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
 if is_instance_valid(hud):
  hud.native_drag_model=false;hud.native_flat_drag=false;hud.drag_flat_edge=0.;hud.drag_tilt=0.;hud.queue_redraw()
 hide();set_physics_process(false)

# Invalid UI release is a visual return only; custody never left its slot.
func return_flat(key:String,id:String,destination:Vector2):
 if key!=owner_key or not flat_mode or not is_instance_valid(hud):return
 cancel_return()
 var from:Vector2=hud.drag_screen+Vector2(0.,hud.drag_flat_edge*.34).rotated(hud.drag_tilt)
 var edge:float=hud.drag_flat_edge
 var tilt:float=hud.drag_tilt
 hud.returning_drag_item=id;hud.return_drag_center=from;hud.return_drag_edge=edge;hud.return_drag_tilt=tilt
 hud.queue_redraw()
 return_tween=create_tween()
 return_tween.tween_method(func(t:float):
  if not is_instance_valid(hud):return
  hud.return_drag_center=from.lerp(destination,t);hud.return_drag_tilt=lerpf(tilt,0.,t);hud.queue_redraw()
 ,0.,1.,.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
 return_tween.finished.connect(cancel_return)
func cancel_return():
 if is_instance_valid(return_tween):return_tween.kill()
 return_tween=null
 if is_instance_valid(hud):hud.returning_drag_item="";hud.queue_redraw()
