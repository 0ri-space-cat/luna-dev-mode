extends Node3D
## Candidate, no gameplay or camera state. One independent render pass
## of real posed mesh geometry, one common light-space texture, and real
## collision-triangle receivers. Authored toon materials never change.
const Stage=preload("res://world/hybrid_stage.gd")
const Lake=preload("res://world/lake_stage.gd")
const MASK=preload("res://rendering/physical_shadow_mask_3d.gdshader")
const Solar=preload("res://rendering/solar_shadow_cycle_3d.gd")
const RECEIVE=preload("res://rendering/physical_shadow_receiver_3d.gdshader")
const SPAN:=23.
const MASK_SIZE:=1536
# 01 is sun near zenith, like a close contact mark. 02 uses the shared
# actual toon key direction; 03 uses the same source with stronger ink.
const PROFILES={
 1:{"light":Vector3(-.14,1.,.11),"dark":.23,"blur":.069,"penumbra":.060},
 2:{"light":Vector3(-.52,.78,.43),"dark":.30,"blur":.060,"penumbra":.054},
 3:{"light":Vector3(-.52,.78,.43),"dark":.38,"blur":.044,"penumbra":.034}}
const PAINTS=[
 "res://luna/cel.gdshader","res://fox/paint.gdshader","res://cat/sdf_cat.gdshader",
 "res://tools3d/tool_paint.gdshader","res://tools3d/lab_glass.gdshader",
 "res://items3d/collectible_paint.gdshader","res://items3d/potion_glass.gdshader","res://items3d/pollen_cloth.gdshader",
 "res://world/maple_organic.gdshader","res://world/maple_relief.gdshader"]
var world:Node3D
var approved:Node3D
var pass_view:SubViewport
var light_camera:Camera3D
var proxies_root:Node3D
var receiver_root:Node3D
var current_profile:=0
var light_sample:Dictionary={}
var sampled_minute:=0.
var sampled_region:="meadow"
var frame_index:=0
var light_origin:=Vector3.ZERO
var proxies:Dictionary={}
var skeletons:Dictionary={}
var receiver_nodes:Dictionary={}
var roots:Dictionary={}
var seen_proxies:Dictionary={}
var seen_skeletons:Dictionary={}
var seen_roots:Dictionary={}
var metrics:Dictionary={}
var rendered_meshes:=0
var rendered_skinned:=0
var wet_points:=PackedVector2Array()
var wet_counts:=Vector3i.ZERO
var shore_points:=PackedVector2Array()

func setup(w:Node3D,owner:Node3D):
 world=w;approved=owner;name="ExperimentalPhysicalMeshShadows"
 pass_view=SubViewport.new();pass_view.name="LightSilhouetteMask"
 pass_view.size=Vector2i(MASK_SIZE,MASK_SIZE);pass_view.own_world_3d=true
 pass_view.transparent_bg=true;pass_view.msaa_3d=Viewport.MSAA_2X
 pass_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
 add_child(pass_view)
 proxies_root=Node3D.new();proxies_root.name="GeometryOnlyLightPass";pass_view.add_child(proxies_root)
 light_camera=Camera3D.new();light_camera.name="DirectionalSunMask";light_camera.projection=Camera3D.PROJECTION_ORTHOGONAL
 light_camera.size=SPAN;light_camera.near=.1;light_camera.far=60.;pass_view.add_child(light_camera);light_camera.current=true
 var env:=Environment.new();env.background_mode=Environment.BG_COLOR;env.background_color=Color.BLACK
 var we:=WorldEnvironment.new();we.environment=env;pass_view.add_child(we)
 receiver_root=Node3D.new();receiver_root.name="PhysicalShadowReceivers";add_child(receiver_root)
 receiver_root.hide()
 var all_wet:Array=[Stage.WET_LEFT,Stage.WET_FAR,Stage.WET_STREAM]
 wet_counts=Vector3i(all_wet[0].size(),all_wet[1].size(),all_wet[2].size())
 for poly:Array in all_wet:
  for point:Array in poly:wet_points.append(Vector2(float(point[0]),float(point[1])))
 wet_points.resize(40)
 for point:Vector2 in Lake.PROFILE:shore_points.append(point)

func suspend():
 current_profile=0;receiver_root.hide()
 pass_view.render_target_update_mode=SubViewport.UPDATE_DISABLED
 metrics.clear()

func _material(m:MeshInstance3D)->ShaderMaterial:
 if m.material_override is ShaderMaterial:
  var s:ShaderMaterial=m.material_override
  return s if is_instance_valid(s.shader) and s.shader.resource_path in PAINTS else null
 if m.mesh==null:return null
 for i in m.mesh.get_surface_count():
  var s:=m.get_active_material(i) as ShaderMaterial
  if is_instance_valid(s) and is_instance_valid(s.shader) and s.shader.resource_path in PAINTS:return s
 return null

func _source_meshes(model:Node3D)->Array:
 var id:=model.get_instance_id();seen_roots[id]=true
 var row:Dictionary=roots.get(id,{})
 if row.is_empty() or frame_index-int(row.frame)>=12:
  var list:Array=[]
  if model is MeshInstance3D:list.append(model)
  list.append_array(model.find_children("*","MeshInstance3D",true,false))
  var clean:Array=[]
  for m:MeshInstance3D in list:
   var parent:Node=m
   var independent:=false
   while parent!=model and is_instance_valid(parent):
    if parent.has_meta("artifact_id"):independent=true;break
    parent=parent.get_parent()
   if not independent and m.mesh!=null and _material(m)!=null:clean.append(weakref(m))
  row={"meshes":clean,"frame":frame_index};roots[id]=row
 return row.meshes

func _skeleton(src:Skeleton3D)->Skeleton3D:
 var id:=src.get_instance_id()
 if seen_skeletons.has(id):return skeletons[id]
 seen_skeletons[id]=true
 var copy:Skeleton3D=skeletons.get(id)
 if not is_instance_valid(copy):
  copy=Skeleton3D.new();copy.name="ActualPoseProxy"
  for i in src.get_bone_count():copy.add_bone(src.get_bone_name(i))
  for i in src.get_bone_count():
   copy.set_bone_parent(i,src.get_bone_parent(i));copy.set_bone_rest(i,src.get_bone_rest(i))
  proxies_root.add_child(copy);skeletons[id]=copy
 copy.global_transform=src.global_transform
 for i in src.get_bone_count():
  copy.set_bone_pose(i,src.get_bone_pose(i))
  copy.set_bone_enabled(i,src.is_bone_enabled(i))
 copy.force_update_all_bone_transforms()
 return copy

func _copy_mesh(src:MeshInstance3D,amount:float):
 if not src.is_visible_in_tree() or src.mesh==null or src.is_queued_for_deletion():return
 var actual:=_material(src)
 if not is_instance_valid(actual):return
 var key:=src.get_instance_id()
 if seen_proxies.has(key):return
 seen_proxies[key]=true
 var row:Dictionary=proxies.get(key,{})
 var proxy:MeshInstance3D=row.get("mesh")
 if not is_instance_valid(proxy):
  proxy=MeshInstance3D.new();proxy.name="Silhouette_"+String(src.name)
  proxy.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  var mat:=ShaderMaterial.new();mat.shader=MASK;proxy.material_override=mat
  proxies_root.add_child(proxy)
  row={"mesh":proxy,"source_mesh":null,"source_skin":null,"source_skeleton":0};proxies[key]=row
 if row.source_mesh!=src.mesh:proxy.mesh=src.mesh;row.source_mesh=src.mesh
 proxy.global_transform=src.global_transform
 var pose:Skeleton3D=src.get_node_or_null(src.skeleton) as Skeleton3D if src.skin!=null and not src.skeleton.is_empty() else null
 if is_instance_valid(pose):
  var clone:=_skeleton(pose)
  if row.source_skin!=src.skin or row.source_skeleton!=pose.get_instance_id():
   proxy.skin=src.skin;proxy.skeleton=proxy.get_path_to(clone)
   row.source_skin=src.skin;row.source_skeleton=pose.get_instance_id()
  rendered_skinned+=1
 elif row.source_skin!=null:
  proxy.skin=null;proxy.skeleton=NodePath("");row.source_skin=null;row.source_skeleton=0
 var mat:ShaderMaterial=proxy.material_override
 mat.set_shader_parameter("amount",amount)
 var cat_skin:=actual.shader.resource_path=="res://cat/sdf_cat.gdshader"
 mat.set_shader_parameter("cat_skin",cat_skin)
 if cat_skin:
  for param in ["gait_phase","gait_amount","idle_time","blink","kitten"]:
   mat.set_shader_parameter(param,actual.get_shader_parameter(param))
 proxy.show();rendered_meshes+=1

func _source(key:String,model:Node3D,feet:Vector3,active:bool,opacity:float):
 if not active or not is_instance_valid(model) or not model.is_visible_in_tree():return
 if absf(feet.x-light_origin.x)>SPAN*.70 or absf(feet.z-light_origin.z)>SPAN*.70:return
 var center:Dictionary=approved._receiver(feet)
 if center.is_empty():return
 var altitude:=maxf(0.,feet.y-float(center.position.y))
 # Preserve approved disappearance at the true ordinary jump apex and
 # return continuously on descent. Does not move, freeze or colour a body.
 var fade:=1.-smoothstep(.045,.44,altitude)
 if fade<=.001:return
 var amount:float=opacity*fade
 var start:=rendered_meshes
 for wr:WeakRef in _source_meshes(model):
  var mesh:MeshInstance3D=wr.get_ref() as MeshInstance3D
  if is_instance_valid(mesh):_copy_mesh(mesh,amount)
 if rendered_meshes>start:
  metrics[key]={"fade":fade,"altitude":altitude,"meshes":rendered_meshes-start,"receiver":center.rid,"point":center.position}
  _body_receiver(center.collider)

func _item(key:String,r:Dictionary,ground:bool):
 var b:RigidBody3D=r.get("body")
 var c:CollisionShape3D=r.get("collider")
 var model:Node3D=r.get("model")
 if not is_instance_valid(b) or not is_instance_valid(c) or not is_instance_valid(model) or not c.shape is BoxShape3D:return
 if not ground or not b.is_visible_in_tree() or c.disabled:return
 var half:Vector3=c.shape.size*.5
 var bounds:AABB=c.global_transform*AABB(-half,half*2.)
 var base:=bounds.get_center();base.y=bounds.position.y
 # One general material response: small volume and thin silhouettes are
 # attenuated by the area filter rather than an item-specific oval.
 _source(key,model,base,true,.76)

func _body_receiver(body:StaticBody3D):
 if not is_instance_valid(body):return
 for c:CollisionShape3D in body.find_children("*","CollisionShape3D",true,false):
  if c.disabled or not is_instance_valid(c.shape):continue
  if not c.shape is ConcavePolygonShape3D and not c.shape is BoxShape3D:continue
  var id:=c.get_instance_id()
  var row:Dictionary=receiver_nodes.get(id,{})
  if not row.is_empty() and row.shape==c.shape:continue
  if not row.is_empty() and is_instance_valid(row.view):row.view.queue_free()
  var faces:=PackedVector3Array()
  if c.shape is BoxShape3D:
   var h:Vector3=c.shape.size*.5
   var a:=Vector3(-h.x,h.y,-h.z);var b:=Vector3(h.x,h.y,-h.z);var e:=Vector3(h.x,h.y,h.z);var d:=Vector3(-h.x,h.y,h.z)
   faces=PackedVector3Array([a,b,e,a,e,d])
  else:faces=c.shape.get_faces() as PackedVector3Array
  var vertices:=PackedVector3Array()
  for i in range(0,faces.size(),3):
   var a:=faces[i];var b:=faces[i+1];var d:=faces[i+2]
   var normal:Vector3=c.global_basis*((b-a).cross(d-a).normalized())
   # Physical level faces are stored with either consistent winding;
   # only upward-facing receiver surfaces, not vertical barriers.
   if absf(normal.normalized().y)<.59:continue
   vertices.append_array(PackedVector3Array([a,b,d]))
  if vertices.is_empty():continue
  var a:Array=[];a.resize(Mesh.ARRAY_MAX);a[Mesh.ARRAY_VERTEX]=vertices
  var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
  var view:=MeshInstance3D.new();view.name="GroundProjection_"+String(body.name);view.mesh=mesh
  view.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
  var mat:=ShaderMaterial.new();mat.shader=RECEIVE;mat.render_priority=-2;view.material_override=mat
  mat.set_shader_parameter("light_mask",pass_view.get_texture())
  mat.set_shader_parameter("wet_points",wet_points)
  mat.set_shader_parameter("wet_count0",wet_counts.x);mat.set_shader_parameter("wet_count1",wet_counts.y);mat.set_shader_parameter("wet_count2",wet_counts.z)
  mat.set_shader_parameter("shore_profile",shore_points)
  mat.set_shader_parameter("temporary_surface",body.has_meta("temporary_alchemy_support") or body.has_meta("temporary_ice") or body.name=="NativeWhiteVoidFloor")
  receiver_root.add_child(view)
  receiver_nodes[id]={"view":view,"source":weakref(c),"shape":c.shape}

func _terrain_receivers():
 for stage:Node in [world.lake.meadow,world.lake.cave]:
  for body:StaticBody3D in stage.collision_bodies:
   if body.get_meta("structure_role","") in ["floor","terrace"]:_body_receiver(body)

func present(profile:int):
 if not world.contact_shadows_enabled or world.stage.underlayer_visible:
  suspend();return
 if not PROFILES.has(profile) and profile!=4:suspend();return
 if current_profile==0:
  receiver_root.show();pass_view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 current_profile=profile
 frame_index+=1
 var is_void:bool=is_instance_valid(world.temporal_realm) and world.temporal_realm.realm.active
 sampled_region="void" if is_void else "lake" if world.lake.inside else "meadow"
 sampled_minute=world.gameplay.world_clock.precise_minute_of_day()
 var cfg:Dictionary=Solar.at_minute(sampled_minute,sampled_region) if profile==4 else PROFILES[profile]
 light_sample=cfg.duplicate()
 var direction:Vector3=cfg.light.normalized()
 var focus:Vector3=world.camera.global_position-world.camera.global_basis.z*Stage.DISTANCE
 focus.y=0.;light_origin=focus
 light_camera.global_position=focus+direction*25.
 light_camera.look_at(focus,Vector3.FORWARD)
 seen_proxies.clear();seen_skeletons.clear();seen_roots.clear();metrics.clear();rendered_meshes=0;rendered_skinned=0
 var game:Node=world.gameplay
 if is_void:_body_receiver(world.temporal_realm.realm.floor)
 else:_terrain_receivers()
 _source("luna",world.girl,world.player.global_position,not world.player_outside and not game.portals.player_transit.active(),.94)
 if not is_void:
  for id:String in game.foxes:
   var b:RigidBody3D=game.foxes[id]
   if is_instance_valid(b):
    _source("fauna:"+id,b.model,b.global_position,not b.stored and not b.held and not b.hand_carried and not b.portal_pending(),.89)
  for id:String in world.maples:
   var b:Node3D=world.maples[id]
   if is_instance_valid(b):_source("tree:"+id,b.rig,b.global_position,b.is_visible_in_tree(),.66)
  for id:String in world.lake.clones:
   var b:Node3D=world.lake.clones[id]
   if is_instance_valid(b):_source("clone:"+id,b.girl,b.global_position,not b.portal_in_transit,.94)
  for id:String in game.inventory.records:
   var r:Dictionary=game.inventory.records[id]
   _item("tool:"+id,r,not r.carried)
   if r.carried and is_instance_valid(r.model) and r.model.is_visible_in_tree() and not world.player_outside and not game.portals.player_transit.active():
    _source("heldtool:"+id,r.model,world.player.global_position,true,.88)
  for id:String in game.pockets.records:
   var r:Dictionary=game.pockets.records[id]
   _item("item:"+id,r,r.slot==-1)
 for id:int in proxies.keys():
  if not seen_proxies.has(id):
   # Recover cached geometry next frame while temporarily hidden; prune
   # permanently absent records on the topology refresh pass.
   var proxy:MeshInstance3D=proxies[id].mesh
   if frame_index%12==0:proxy.queue_free();proxies.erase(id)
   else:proxy.hide()
 for id:int in skeletons.keys():
  if not seen_skeletons.has(id) and frame_index%12==0:skeletons[id].queue_free();skeletons.erase(id)
 for id:int in roots.keys():
  if not seen_roots.has(id):roots.erase(id)
 for id:int in receiver_nodes.keys():
  var row:Dictionary=receiver_nodes[id]
  var c:CollisionShape3D=row.source.get_ref() as CollisionShape3D
  var view:MeshInstance3D=row.view
  if not is_instance_valid(c) or c.is_queued_for_deletion() or c.get_parent().is_queued_for_deletion():view.queue_free();receiver_nodes.erase(id);continue
  view.global_transform=c.global_transform
  var is_lake:bool=c.global_position.x>20. or (c.get_parent().get_parent()==world.lake.cave)
  if c.get_parent().get_parent()==world.lake.cave:is_lake=true
  # The stage mesh may have global-coordinate vertices with origin zero.
  # Use its actual owning stage to avoid assigning the wrong shore law.
  if c.get_parent().get_parent()==world.lake.meadow:is_lake=false
  var mat:ShaderMaterial=view.material_override
  mat.set_shader_parameter("lake_region",is_lake)
  mat.set_shader_parameter("depth_lake",world.lake.cave.physical_depth)
  mat.set_shader_parameter("light_center",focus)
  mat.set_shader_parameter("light_right",light_camera.global_basis.x)
  mat.set_shader_parameter("light_up",light_camera.global_basis.y)
  mat.set_shader_parameter("span",SPAN)
  mat.set_shader_parameter("strength",float(cfg.dark) if profile==4 else float(cfg.dark)*lerpf(1.,.72,world.daylight.night_mix))
  mat.set_shader_parameter("base_blur",cfg.blur)
  mat.set_shader_parameter("height_blur",cfg.penumbra)
  mat.set_shader_parameter("ink",cfg.ink if profile==4 else Color("#1a2e47") if is_lake else Color("#263b23"))
  view.visible=not c.disabled and ((c.get_parent().name=="NativeWhiteVoidFloor")==is_void)
