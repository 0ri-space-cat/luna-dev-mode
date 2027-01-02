extends Node
## A live alpha mask from the actual posed 3D meshes, no sprite substitute
## and no recoloring of original ink/seams. Exactly the F6 12-sample stroke
## and single, time-interpolated pastel color. Render only while selected.
const Profile=preload("res://rendering/pink_rain_profile_3d.gd")
const Stroke=preload("res://rendering/wand_selection_outline_3d.gdshader")
const MASK_LAYER:=1<<18
var game:Node
var target:Node3D
var mesh_rows:Dictionary={}
var clock:=0.
var color:=Profile.OUTLINE_INKS[0]
var radius:=Profile.STROKE_BASE_PX
var mask:SubViewport
var camera:Camera3D
var pane:ColorRect
var material:ShaderMaterial
func setup(g:Node):
 game=g;name="AuthoredSelectionOutline"
 mask=SubViewport.new();mask.name="Selected3DAlpha";mask.size=Vector2i(1280,720)
 mask.world_3d=g.world.get_world_3d();mask.transparent_bg=true
 mask.render_target_update_mode=SubViewport.UPDATE_DISABLED
 mask.msaa_3d=g.get_viewport().msaa_3d
 add_child(mask)
 camera=Camera3D.new();camera.cull_mask=MASK_LAYER;mask.add_child(camera);camera.current=true
 var layer:=CanvasLayer.new();layer.layer=1;add_child(layer)
 pane=ColorRect.new();pane.mouse_filter=Control.MOUSE_FILTER_IGNORE
 material=ShaderMaterial.new();material.shader=Stroke
 material.set_shader_parameter("silhouette_mask",mask.get_texture())
 pane.material=material;layer.add_child(pane);pane.hide()
func active_for(b:Node3D)->bool:return is_instance_valid(target) and target==b and not mesh_rows.is_empty()
func meshes()->Array[MeshInstance3D]:
 var result:Array[MeshInstance3D]=[]
 for row:Dictionary in mesh_rows.values():
  if is_instance_valid(row.mesh):result.append(row.mesh)
 return result
func reset_clock():
 clock=0.;color=Profile.editor_ink(clock)
func start(body:Node3D):
 if body!=target:
  stop();target=body
 if is_instance_valid(target):
  _sync_meshes();_present()
func _sync_meshes():
 var model:Node3D=game.direct_hack.feedback.model_for(target)
 var live:Dictionary={}
 for m:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
  if not game.direct_hack.feedback.allowed_mesh(target,m):continue
  var id:int=m.get_instance_id();live[id]=true
  if not mesh_rows.has(id):
   mesh_rows[id]={"mesh":m,"layer":m.layers};m.layers|=MASK_LAYER
 for id:int in mesh_rows.keys():
  if live.has(id):continue
  var row:Dictionary=mesh_rows[id]
  if is_instance_valid(row.mesh):row.mesh.layers=row.layer
  mesh_rows.erase(id)
func _present():
 if not is_instance_valid(target) or not target.is_visible_in_tree():stop();return
 var main:Camera3D=game.world.camera
 var viewport:=Vector2i(game.get_viewport().get_visible_rect().size)
 if viewport.x<1 or viewport.y<1:return
 if mask.size!=viewport:mask.size=viewport
 camera.global_transform=main.global_transform;camera.projection=main.projection
 camera.size=main.size;camera.fov=main.fov;camera.near=main.near;camera.far=main.far
 camera.keep_aspect=main.keep_aspect;camera.h_offset=main.h_offset;camera.v_offset=main.v_offset
 var state:RefCounted=game.world.hero_state_for(target)
 var scale:float=state.physical_size if state!=null else game.world.physical_size if target==game.world.player else float(target.size_current) if "size_current" in target else float(target.body_size) if "body_size" in target else 1.
 radius=Profile.stroke_width(scale)
 material.set_shader_parameter("ink",color)
 material.set_shader_parameter("stroke_width_px",radius)
 var model:Node3D=game.direct_hack.feedback.model_for(target)
 var exclude:Node3D=game.held_mesh if target==game.world.player else null
 var bounds:=Profile.projected_bounds(model,main,exclude)
 if not bounds.has_area():pane.hide();mask.render_target_update_mode=SubViewport.UPDATE_DISABLED;return
 # Only evaluate the shader around the live projection, not the entire
 # main framebuffer. Extra margin covers posed skin/hair and AA.
 bounds=bounds.grow(radius+24.).intersection(Rect2(Vector2.ZERO,Vector2(viewport)))
 pane.position=bounds.position;pane.size=bounds.size
 pane.visible=bounds.has_area() and not mesh_rows.is_empty()
 mask.render_target_update_mode=SubViewport.UPDATE_ALWAYS if pane.visible else SubViewport.UPDATE_DISABLED
func step(dt:float):
 if not is_instance_valid(target):
  if not mesh_rows.is_empty():stop()
  return
 clock=fposmod(clock+maxf(0.,dt),Profile.INK_STEP*Profile.OUTLINE_INKS.size())
 color=Profile.editor_ink(clock)
 _sync_meshes();_present()
func stop():
 for row:Dictionary in mesh_rows.values():
  if is_instance_valid(row.mesh):row.mesh.layers=row.layer
 mesh_rows.clear();target=null
 if is_instance_valid(pane):pane.hide()
 if is_instance_valid(mask):mask.render_target_update_mode=SubViewport.UPDATE_DISABLED
func _exit_tree():stop()
