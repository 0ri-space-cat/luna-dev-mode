extends Node3D
## Exact authored F6 Meadow playtest rift: native camera sub-scenario.
## Only the camera is wired. No invented Forbidden Edge route, no other
## infected tools and no fake head contact.
const Stage=preload("res://world/hybrid_stage.gd")
const Profile=preload("res://mechanics/rift_camera_profile_3d.gd")
const Tools=preload("res://tools3d/held_tools.gd")
const Grip=preload("res://tools3d/tool_grip.gd")
const Glitch=preload("res://mechanics/rift_tool_glitch_3d.gd")
const TearShader=preload("res://mechanics/rift_tear_3d.gdshader")
const PIXEL:=Vector2(530,440)
const WIDTH:=70.
const BOTTOM:=8.
const TOP:=205.
const DEPTH:=22.
const ID:="MEADOW_PLAYTEST_RIFT"
const CAMERA:="camera"
var game:Node
var w:Node3D
var meadow:Node3D
var origin:=Vector3.ZERO
var outline:=PackedVector2Array()
var tear:Node3D
var noise:ShaderMaterial
var ready_geometry:=false
var clock:=0.
var state:Dictionary={}
var lease:Dictionary={}
var glitch:=Glitch.new()
var actions:=0 # diagnostics only
var infections:=0
var live_body:WeakRef
var live_model:WeakRef
var live_rid:=RID()
func setup(g:Node):
 game=g;w=g.world;meadow=w.stage;name="AuthoredMeadowRift"
 origin=Stage.ground_point(PIXEL)
 tear=Node3D.new();tear.name=ID;add_child(tear);tear.global_position=origin;tear.hide()
 var mid:=(TOP+BOTTOM)*.5;var extent:=(TOP-BOTTOM)*.5
 for p:Vector2 in [Vector2(.16,-1),Vector2(.40,-.68),Vector2(.72,-.66),Vector2(.57,-.45),Vector2(1.,-.39),Vector2(.78,-.14),Vector2(.93,.04),Vector2(.53,.19),Vector2(.65,.39),Vector2(.25,.57),Vector2(.09,1.),Vector2(-.22,.71),Vector2(-.43,.57),Vector2(-.37,.37),Vector2(-.86,.27),Vector2(-.68,.04),Vector2(-1.,-.10),Vector2(-.68,-.31),Vector2(-.56,-.56),Vector2(-.23,-.71)]:
  outline.append(Vector2(p.x*WIDTH*.5*Stage.UNIT,(mid-p.y*extent)*Stage.UNIT/Stage.C))
 var triangles:=Geometry2D.triangulate_polygon(outline)
 var surface:=SurfaceTool.new();surface.begin(Mesh.PRIMITIVE_TRIANGLES)
 for i:int in triangles:
  var p:Vector2=outline[i]
  surface.set_uv(Vector2(p.x/Stage.UNIT/WIDTH+.5,(p.y*Stage.C/Stage.UNIT-BOTTOM)/(TOP-BOTTOM)))
  surface.set_normal(Vector3.BACK);surface.add_vertex(Vector3(p.x,p.y,0.))
 var mesh:=surface.commit()
 for i in 3:
  var art:=MeshInstance3D.new();art.mesh=mesh
  var mat:=ShaderMaterial.new();mat.shader=TearShader;mat.set_shader_parameter("noise_enabled",i==2)
  if i==0:mat.set_shader_parameter("tint",Color("#56d7e9"));art.position=Vector3(-2.2*Stage.UNIT,.8*Stage.UNIT/Stage.C,-.018)
  elif i==1:mat.set_shader_parameter("tint",Color("#e874ce"));art.position=Vector3(2.2*Stage.UNIT,-.9*Stage.UNIT/Stage.C,-.009)
  else:noise=mat
  art.material_override=mat;art.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;tear.add_child(art)
func _geometry_clear()->bool:
 if not is_instance_valid(meadow) or not meadow.is_walkable(origin) or meadow.in_water(origin):return false
 var space=w.get_world_3d().direct_space_state
 var ground:=PhysicsRayQueryParameters3D.create(origin+Vector3.UP*.15,origin-Vector3.UP*.15,1|8)
 var hit:=space.intersect_ray(ground)
 if hit.is_empty() or not hit.collider is StaticBody3D or (hit.normal as Vector3).y<.65 or absf((hit.position as Vector3).y-origin.y)>.03:return false
 var shape:=BoxShape3D.new();shape.size=Vector3(WIDTH*Stage.UNIT,(TOP-BOTTOM)*Stage.UNIT/Stage.C,DEPTH*2.*Stage.UNIT/Stage.S)
 var q:=PhysicsShapeQueryParameters3D.new();q.shape=shape;q.transform=Transform3D(Basis.IDENTITY,origin+Vector3.UP*(TOP+BOTTOM)*.5*Stage.UNIT/Stage.C);q.collision_mask=1|8
 return space.intersect_shape(q,1).is_empty()
func _candidate()->Dictionary:return game.inventory.records.get(CAMERA,{})
func _same()->bool:
 var r:=_candidate()
 return not r.is_empty() and live_body!=null and live_model!=null and live_body.get_ref()==r.body and live_model.get_ref()==r.model and r.body.get_rid()==live_rid
func _bind()->bool:
 var r:=_candidate()
 if r.is_empty() or not is_instance_valid(r.body) or not is_instance_valid(r.model):return false
 live_body=weakref(r.body);live_model=weakref(r.model);live_rid=r.body.get_rid();return true
func _ray_to_plane(screen:Vector2)->Vector3:
 if not screen.is_finite() or not w.get_viewport().get_visible_rect().has_point(screen):return Vector3.INF
 var a:Vector3=w.camera.project_ray_origin(screen);var d:Vector3=w.camera.project_ray_normal(screen)
 if absf(d.z)<.00001:return Vector3.INF
 var t:float=(origin.z-a.z)/d.z
 return a+d*t if t>0. else Vector3.INF
func _reachable(at:Vector3)->bool:
 if not ready_geometry or w.stage!=meadow or game.camera_runtime.region()!="MEADOWS" or game.inventory.dragging_id!=CAMERA or not game.inventory.carried(CAMERA) or not game.eyes_open() or w.player_outside or game.modal() or game.portals.player_transit.active():return false
 if w.player.global_position.distance_to(origin)>game.inventory.REACH or not at.is_finite():return false
 var q:=PhysicsRayQueryParameters3D.create(w.player.global_position+Vector3.UP*.43,at,1|8);q.exclude=[w.player.get_rid()]
 return w.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
func _near(at:Vector3)->bool:
 var p:=at-origin
 return absf(p.x)<WIDTH*.5*Stage.UNIT+.22 and p.y>=BOTTOM*Stage.UNIT/Stage.C-.22 and p.y<=TOP*Stage.UNIT/Stage.C+.22
func dip_owns_model(model:Node3D)->bool:return not lease.is_empty() and lease.model==model
func _begin_dip()->bool:
 var r:Dictionary=game.inventory.record(CAMERA)
 if r.is_empty() or not r.carried or not r.body.freeze or r.body.collision_layer!=0 or r.body.collision_mask!=0 or not is_instance_valid(r.model) or not is_instance_valid(r.body):return false
 var b:RigidBody3D=r.body;var m:Node3D=r.model
 if not is_instance_valid(m.get_parent()) or m.get_meta("artifact_id","")!=CAMERA or b.get_meta("artifact_id","")!=CAMERA:return false
 if not state.is_empty() and not _same():return false
 glitch.stop()
 lease={"body":b,"model":m,"rid":b.get_rid(),"body_transform":b.global_transform,"body_visible":b.visible,"model_parent":m.get_parent(),"model_transform":m.transform,"model_visible":m.visible}
 if m.get_parent()!=b:m.reparent(b,false)
 b.show();m.show()
 var factor:float=Grip.HELD_SCALE.get(CAMERA,.72)
 var basis:=Basis.IDENTITY.scaled(Vector3.ONE*factor)
 m.transform=Transform3D(basis,-(basis*Tools.bounds(m).get_center()))
 game.hud.hud.native_drag_model=true;game.hud.hud.native_flat_drag=false;game.hud.hud.queue_redraw()
 return true
func cancel_dip():
 if lease.is_empty():return
 glitch.stop()
 if is_instance_valid(lease.body) and is_instance_valid(lease.model) and lease.body.get_rid()==lease.rid:
  var b:RigidBody3D=lease.body;var m:Node3D=lease.model
  b.global_transform=lease.body_transform;b.visible=lease.body_visible;b.reset_physics_interpolation()
  if is_instance_valid(lease.model_parent):
   if m.get_parent()!=lease.model_parent:m.reparent(lease.model_parent,false)
   m.transform=lease.model_transform;m.visible=lease.model_visible
 lease.clear()
 if is_instance_valid(game) and is_instance_valid(game.hud):
  game.hud.hud.native_drag_model=false;game.hud.hud.native_flat_drag=game.inventory.dragging_id==CAMERA;game.hud.hud.queue_redraw()
func _contact()->bool:
 if lease.is_empty():return false
 var model:Node3D=lease.model
 if not is_instance_valid(model):return false
 var aabb:AABB=model.global_transform*Tools.bounds(model)
 if not aabb.has_volume():return false
 var box:=AABB(aabb.position-origin,aabb.size)
 if box.position.z>DEPTH*Stage.UNIT/Stage.S or box.end.z< -DEPTH*Stage.UNIT/Stage.S:return false
 var rect:=PackedVector2Array([Vector2(box.position.x,box.position.y),Vector2(box.end.x,box.position.y),Vector2(box.end.x,box.end.y),Vector2(box.position.x,box.end.y)])
 return not Geometry2D.intersect_polygons(rect,outline).is_empty()
func _rand()->float:
 state.seed=(int(state.seed)*48271)%2147483647
 return float(state.seed)/2147483647.
func update_dip(screen:Vector2):
 var at:=_ray_to_plane(screen)
 if not _near(at) or not _reachable(at) or not game.hud.hud.hit(screen).is_empty():cancel_dip();return
 if lease.is_empty() and not _begin_dip():return
 var b:RigidBody3D=lease.body
 b.global_transform=Transform3D(Basis.IDENTITY,at);b.reset_physics_interpolation()
 if _contact() and state.is_empty() and _bind():
  var rng:=RandomNumberGenerator.new();rng.randomize()
  state={"rift":ID,"tool":CAMERA,"remaining":Profile.DURATION,"delay":0.,"seed":rng.randi_range(1,2147483646),"pulse":0}
  state.delay=lerpf(2.,5.,_rand());infections+=1
  glitch.start(lease.model)
func release_dip(screen:Vector2)->bool:
 update_dip(screen)
 var accepted:=not lease.is_empty() and _contact() and not state.is_empty() and _same()
 cancel_dip()
 return accepted
func _scene_available()->bool:
 if state.is_empty() or not _same() or not lease.is_empty() or not game.inventory.dragging_id.is_empty() or w.player_outside or game.health<=0. or game.camera_runtime.released_luna or not game.camera_runtime.target_id.is_empty() or game.portals.player_transit.active():return false
 var r:=_candidate()
 if r.carried:return game.active_tool==CAMERA
 return r.body.is_visible_in_tree() and r.model.is_visible_in_tree() and (r.body.global_position.x>20.)==(w.player.global_position.x>20.) and game.camera_runtime.observes_bounds(r.model.global_transform*Tools.bounds(r.model))
func _visible_source()->bool:
 if not _scene_available() or game.modal():return false
 var r:=_candidate()
 return not r.carried or (game.eyes_open() and not game.hud.hud.bag_open and not game.hud.hud.wheel_open and game.pockets.active_id().is_empty())
func _finish_scene(restore:=true):
 if not state.has("sequence"):return
 var seq:Dictionary=state.sequence;var c:Node=game.camera_runtime
 if restore and seq.region==c.region() and c.mode==seq.owned and c.target_id.is_empty() and not c.released_luna:c.configure(seq.base,"")
 state.erase("sequence")
func _pulse()->bool:
 var c:Node=game.camera_runtime
 var seq:Dictionary=state.get("sequence",{"step":0,"base":c.mode,"owned":c.mode,"region":c.region()})
 if int(seq.step)==4:
  _finish_scene();return true
 if not c.configure("LOCKED" if c.mode=="FOLLOW" else "FOLLOW",""):return false
 seq.owned=c.mode;seq.step=int(seq.step)+1;state.sequence=seq;state.delay=lerpf(.82,1.08,_rand());actions+=1
 var r:=_candidate()
 if r.carried:game.show_tool(w.player.global_position+w.girl.global_basis.z);game.tool_show=.62
 glitch.start(r.model)
 return true
func tick(dt:float):
 if not ready_geometry:ready_geometry=_geometry_clear()
 tear.visible=ready_geometry and w.stage==meadow
 if game.inventory.dragging_id==CAMERA:update_dip(game.hud.hud.drag_screen)
 elif not lease.is_empty():cancel_dip()
 glitch.present(dt,w.camera)
 var elapsed:float=game.world_clock.sim_delta(dt)
 var personal:float=game.world_clock.luna_delta(dt)
 if maxf(elapsed,personal)>0.:clock+=maxf(elapsed,personal)
 noise.set_shader_parameter("tick",clock)
 var index:=int(floor(clock*14.))%23
 var burst:=index in [3,4,5,12,13,19] and lease.is_empty()
 var offsets:=[Vector2(3,-1),Vector2(-4,1),Vector2(1,-3),Vector2(-2,2)]
 var off:Vector2=offsets[index%offsets.size()] if burst else Vector2.ZERO
 tear.global_position=origin+Vector3(off.x*Stage.UNIT,-off.y*Stage.UNIT/Stage.C,0.)
 var cyan:Vector2=Vector2(-4.2,-1.2) if burst else Vector2(-1.6,-.6)
 var magenta:Vector2=Vector2(3.8,1.6) if burst else Vector2(1.6,.6)
 tear.get_child(0).position=Vector3(cyan.x*Stage.UNIT,-cyan.y*Stage.UNIT/Stage.C,-.018)
 tear.get_child(1).position=Vector3(magenta.x*Stage.UNIT,-magenta.y*Stage.UNIT/Stage.C,-.009)
 if state.is_empty():return
 if not _same():glitch.stop();_finish_scene();state.clear();return
 if maxf(elapsed,personal)<=0.:return
 if state.has("sequence") and (state.sequence.region!=game.camera_runtime.region() or not _scene_available()):_finish_scene()
 if elapsed<=0.:return
 state.remaining=maxf(0.,float(state.remaining)-elapsed)
 if state.remaining<=0.:_finish_scene();glitch.stop();state.clear();return
 state.delay=maxf(0.,float(state.delay)-elapsed)
 if state.delay>0.:return
 state.pulse=int(state.pulse)+1;state.delay=lerpf(1.,2.4,_rand())
 var changed:=bool(_visible_source()) and _pulse()
 # F6 retries a temporarily busy emitter without losing its actual phase.
 # The preceding pacing draw/pulse count still advance even when blocked.
 if not changed and state.has("sequence"):state.delay=.22
func snapshot()->Dictionary:
 if state.is_empty():return {}
 if not _same() or not lease.is_empty():return {}
 var camera:=Profile.CameraProfile.capture(game)
 if camera.is_empty():return {}
 var row:=state.duplicate(true);row.camera=camera;return row
func quiet()->bool:return lease.is_empty() and (state.is_empty() or not snapshot().is_empty())
func owns_lock()->bool:
 return not state.is_empty() and state.has("sequence") and state.sequence.region==game.camera_runtime.region() and state.sequence.owned=="LOCKED" and game.camera_runtime.mode=="LOCKED"
func apply_snapshot(row:Dictionary,region:String,portable:bool):
 cancel_dip();glitch.stop()
 var was_active:=not state.is_empty()
 state=row.duplicate(true);state.erase("camera")
 if not state.is_empty():
  _bind();Profile.apply_camera(game,row.camera,region)
 elif was_active and not portable:game.camera_runtime.configure("FOLLOW","")
func _exit_tree():glitch.stop();cancel_dip()
