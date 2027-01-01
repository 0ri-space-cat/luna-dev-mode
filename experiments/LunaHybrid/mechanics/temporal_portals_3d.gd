extends RefCounted
## In-process history of calm apertures. The ordinary portable profile owns
## geometric reconstruction; history adds native plane/mesh/optical witnesses.
## No live transit, reservations, opening shots, temporary surfaces or raw
## mutable topology changes are accepted. Each colour has one persistent
## MeshInstance/ShaderMaterial/SubViewport/Camera, including when closed.
const Profile=preload("res://mechanics/profile_portal_state_3d.gd")
const Pair=preload("res://mechanics/portal_pair_3d.gd")
static func _canon(v:Variant)->String:return JSON.stringify(JSON.parse_string(JSON.stringify(v,"",true,true)),"",true,true)
static func _witness(pair:Node,slot:int,m:Dictionary)->Array:
 if m.is_empty() or not is_instance_valid(m.get("stage")) or not m.get("surface") is RID or not m.surface.is_valid():return []
 return [str(m.stage.get_instance_id()),str(m.surface.get_id()),str(pair.surfaces[slot].get_instance_id()),str(pair.materials[slot].get_instance_id()),str(pair.viewports[slot].get_instance_id()),str(pair.cameras[slot].get_instance_id()),str(m.shot_serial)]
static func witnesses(pair:Node)->Dictionary:
 var rows:Dictionary={}
 for i in 2:
  if pair.mouths[i].is_empty():continue
  var row:=_witness(pair,i,pair.mouths[i])
  if row.is_empty():return {}
  rows[str(i)]=row
 return rows
static func _visual_ok(pair:Node,i:int,m:Dictionary)->bool:
 var surface:MeshInstance3D=pair.surfaces[i];var material:ShaderMaterial=pair.materials[i]
 if surface.material_override!=material or surface.get_parent()!=pair or pair.cameras[i].get_parent()!=pair.viewports[i]:return false
 if m.is_empty():return not surface.visible
 if not surface.visible or not pair.portal_ready(i) or not material.get_shader_parameter("other_view") is ViewportTexture:return false
 var expected:=Transform3D((m.basis as Basis).scaled_local(Vector3(m.radii.x,m.radii.y,1.)),m.center+m.normal*Pair.GAP)
 return surface.global_transform.is_equal_approx(expected) and is_equal_approx(float(material.get_shader_parameter("opening")),1.) and (material.get_shader_parameter("connected")==true)==pair.pair_ready()
static func capture(pair:Node)->Dictionary:
 var state:=Profile.capture(pair)
 if state.is_empty():return {}
 var ids:=witnesses(pair)
 if ids.size()!=int(not pair.mouths[0].is_empty())+int(not pair.mouths[1].is_empty()):return {}
 for i in 2:
  if not _visual_ok(pair,i,pair.mouths[i]):return {}
 return {"state":state,"instances":ids}
static func plan(game:Node,data:Variant,historical:bool)->Dictionary:
 var pair:Node=game.portals;var live:=capture(pair)
 if live.is_empty():return {}
 # Old version-1 raw cores never saved a mouth, and cannot authorize one.
 if data==null:
  if pair.pair_mask()!=0:return {}
  data=live
 if not data is Dictionary or data.size()!=2 or not data.get("state") is Dictionary or not data.get("instances") is Dictionary:return {}
 var checked:=Profile.plan(game,data.state)
 if checked.is_empty():return {}
 var ids:Dictionary=data.instances
 var count:=0
 for i in 2:
  var m:Dictionary=checked.mouths[i]
  if m.is_empty():continue
  count+=1
  var expect:=_witness(pair,i,m)
  if expect.is_empty() or not ids.get(str(i)) is Array or _canon(ids[str(i)])!=_canon(expect):return {}
 if ids.size()!=count:return {}
 # Only a checkpoint selected from immutable history can change an
 # aperture's geometry, identity, aim size or settled traversal counters.
 # Clock may advance naturally between an ordinary raw capture and restore.
 if not historical:
  var old:Dictionary=live.state.duplicate(true);var new:Dictionary=data.state.duplicate(true)
  old.erase("clock");new.erase("clock")
  if _canon(old)!=_canon(new) or _canon(ids)!=_canon(live.instances):return {}
 return {"state":data.state.duplicate(true),"instances":ids.duplicate(true),"checked":checked}
static func apply(pair:Node,data:Dictionary):
 var checked:Dictionary=data.checked
 pair.aim_scale=checked.aim_scale;pair.shot_serial=checked.shot_serial;pair.clock=checked.clock;pair.traversal_count=checked.traversals;pair.rejected_count=checked.rejected
 pair.mouths.assign(checked.mouths)
 # This plan was validated while calm. Do not call clear_pair(): its
 # gameplay interruption semantics belong to active traversals only.
 pair.preview.hide();pair.aimed.clear();pair.blocked_until=[0.,0.];pair.reject_until=0.;pair.rejected_at=Vector2.INF;pair.last_rejection="";pair.last_travel={}
 for i in 2:
  var m:Dictionary=pair.mouths[i]
  if m.is_empty():
   pair.surfaces[i].hide();pair.materials[i].set_shader_parameter("opening",0.)
  else:
   pair._install(i);pair.surfaces[i].show();pair.materials[i].set_shader_parameter("opening",1.)
  pair.materials[i].set_shader_parameter("time_value",pair.clock);pair.materials[i].set_shader_parameter("blocked",0.)
 pair._refresh_links()
static func matches(pair:Node,data:Dictionary)->bool:
 var current:=capture(pair)
 if current.is_empty() or _canon(current.state)!=_canon(data.state) or _canon(current.instances)!=_canon(data.instances):return false
 # The live optical views must remain attached to the original viewport
 # textures, and only the active region's real paired mouth may update.
 for i in 2:
  var m:Dictionary=pair.mouths[i];var material:ShaderMaterial=pair.materials[i]
  if (material.get_shader_parameter("connected")==true)!=pair.pair_ready():return false
  var expected:=SubViewport.UPDATE_ALWAYS if pair.pair_ready() and m.stage==pair.world.stage and DisplayServer.get_name()!="headless" else SubViewport.UPDATE_DISABLED
  if pair.viewports[i].render_target_update_mode!=expected:return false
 return true
# Exact in-memory presentation checkpoint for atomic rejection, not part of
# the serialized timeline (hidden surfaces and aim previews are transient).
static func presentation(pair:Node)->Dictionary:
 var rows:Array=[]
 for i in 2:
  var uniforms:Dictionary={}
  for key in ["opening","connected","time_value","blocked"]:uniforms[key]=pair.materials[i].get_shader_parameter(key)
  rows.append({"surface":pair.surfaces[i].global_transform,"visible":pair.surfaces[i].visible,"camera":pair.cameras[i].global_transform,"camera_size":pair.cameras[i].size,"viewport_size":pair.viewports[i].size,"viewport_mode":pair.viewports[i].render_target_update_mode,"uniforms":uniforms})
 return {"rows":rows,"preview":pair.preview.global_transform,"preview_visible":pair.preview.visible,"preview_fit":pair.preview_mat.get_shader_parameter("valid_fit"),"aimed":pair.aimed.duplicate(),"blocked":pair.blocked_until.duplicate(),"rejected_at":pair.rejected_at,"reject_until":pair.reject_until,"last_rejection":pair.last_rejection,"last_travel":pair.last_travel.duplicate()}
static func restore_presentation(pair:Node,saved:Dictionary):
 for i in 2:
  var row:Dictionary=saved.rows[i]
  pair.surfaces[i].global_transform=row.surface;pair.surfaces[i].visible=row.visible
  pair.cameras[i].global_transform=row.camera;pair.cameras[i].size=row.camera_size
  pair.viewports[i].size=row.viewport_size;pair.viewports[i].render_target_update_mode=row.viewport_mode
  for key:String in row.uniforms:
   pair.materials[i].set_shader_parameter(key,row.uniforms[key])
 pair.preview.global_transform=saved.preview;pair.preview.visible=saved.preview_visible;pair.preview_mat.set_shader_parameter("valid_fit",saved.preview_fit)
 pair.aimed=saved.aimed;pair.blocked_until=saved.blocked;pair.rejected_at=saved.rejected_at;pair.reject_until=saved.reject_until;pair.last_rejection=saved.last_rejection;pair.last_travel=saved.last_travel
