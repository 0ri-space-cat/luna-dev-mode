extends Node3D
## Shared actual authored F6 Meadow rift. Native camera/hourglass/prism adapters.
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
const Spec=preload("res://mechanics/rift_tool_spec_3d.gd")
var game:Node
var w:Node3D
var meadow:Node3D
var origin:=Vector3.ZERO
var outline:=PackedVector2Array()
var tear:Node3D
var noise:ShaderMaterial
var ready_geometry:=false
var clock:=0.
var states:Dictionary={}
var order:Array[String]=[]
var state:Dictionary:
 get:return states.get(CAMERA,{})
var lease:Dictionary={}
var glitches:Dictionary={}
var action_counts:Dictionary={}
var infection_counts:Dictionary={}
var actions:int:
 get:return int(action_counts.get(CAMERA,0))
var infections:int:
 get:return int(infection_counts.get(CAMERA,0))
var live:Dictionary={}
func supports(id:String)->bool:return Spec.supported(id)
func _glitch(id:String):
 if not glitches.has(id):glitches[id]=Glitch.new()
 return glitches[id]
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
func _candidate(id:=CAMERA)->Dictionary:return game.inventory.records.get(id,{})
func _same(id:=CAMERA)->bool:
 var r:=_candidate(id);var binding:Dictionary=live.get(id,{})
 return not r.is_empty() and not binding.is_empty() and is_instance_valid(r.body) and is_instance_valid(r.model) and binding.body.get_ref()==r.body and binding.model.get_ref()==r.model and r.body.get_rid()==binding.rid
func _bind(id:String)->bool:
 var r:=_candidate(id)
 if r.is_empty() or not is_instance_valid(r.body) or not is_instance_valid(r.model) or r.body.get_meta("artifact_id","")!=id or r.model.get_meta("artifact_id","")!=id:return false
 live[id]={"body":weakref(r.body),"model":weakref(r.model),"rid":r.body.get_rid()};return true
func _ray_to_plane(screen:Vector2)->Vector3:
 if not screen.is_finite() or not w.get_viewport().get_visible_rect().has_point(screen):return Vector3.INF
 var a:Vector3=w.camera.project_ray_origin(screen);var d:Vector3=w.camera.project_ray_normal(screen)
 if absf(d.z)<.00001:return Vector3.INF
 var t:float=(origin.z-a.z)/d.z
 return a+d*t if t>0. else Vector3.INF
func _reachable(at:Vector3)->bool:
 var id:String=game.inventory.dragging_id
 if not supports(id) or not ready_geometry or w.stage!=meadow or game.camera_runtime.region()!="MEADOWS" or not game.inventory.carried(id) or not game.eyes_open() or w.player_outside or game.modal() or game.portals.player_transit.active():return false
 if w.player.global_position.distance_to(origin)>game.inventory.REACH or not at.is_finite():return false
 var q:=PhysicsRayQueryParameters3D.create(w.player.global_position+Vector3.UP*.43,at,1|8);q.exclude=[w.player.get_rid()]
 return w.get_world_3d().direct_space_state.intersect_ray(q).is_empty()
func _near(at:Vector3)->bool:
 var p:=at-origin
 return absf(p.x)<WIDTH*.5*Stage.UNIT+.22 and p.y>=BOTTOM*Stage.UNIT/Stage.C-.22 and p.y<=TOP*Stage.UNIT/Stage.C+.22
func dip_owns_model(model:Node3D)->bool:return not lease.is_empty() and lease.model==model
func _begin_dip(id:String)->bool:
 var r:Dictionary=game.inventory.record(id)
 if r.is_empty() or not r.carried or not r.body.freeze or r.body.collision_layer!=0 or r.body.collision_mask!=0 or not is_instance_valid(r.model) or not is_instance_valid(r.body):return false
 var b:RigidBody3D=r.body;var m:Node3D=r.model
 if not is_instance_valid(m.get_parent()) or m.get_meta("artifact_id","")!=id or b.get_meta("artifact_id","")!=id:return false
 if states.has(id) and not _same(id):return false
 _glitch(id).stop()
 lease={"id":id,"body":b,"model":m,"rid":b.get_rid(),"body_transform":b.global_transform,"body_visible":b.visible,"model_parent":m.get_parent(),"model_transform":m.transform,"model_visible":m.visible}
 if m.get_parent()!=b:m.reparent(b,false)
 b.show();m.show()
 var factor:float=Grip.HELD_SCALE.get(id,.72)
 var basis:=Basis.IDENTITY.scaled(Vector3.ONE*factor)
 m.transform=Transform3D(basis,-(basis*Tools.bounds(m).get_center()))
 game.hud.hud.native_drag_model=true;game.hud.hud.native_flat_drag=false;game.hud.hud.queue_redraw()
 return true
func cancel_dip():
 if lease.is_empty():return
 _glitch(lease.id).stop()
 if is_instance_valid(lease.body) and is_instance_valid(lease.model) and lease.body.get_rid()==lease.rid:
  var b:RigidBody3D=lease.body;var m:Node3D=lease.model
  b.global_transform=lease.body_transform;b.visible=lease.body_visible;b.reset_physics_interpolation()
  if is_instance_valid(lease.model_parent):
   if m.get_parent()!=lease.model_parent:m.reparent(lease.model_parent,false)
   m.transform=lease.model_transform;m.visible=lease.model_visible
 lease.clear()
 if is_instance_valid(game) and is_instance_valid(game.hud):
  game.hud.hud.native_drag_model=false;game.hud.hud.native_flat_drag=supports(game.inventory.dragging_id);game.hud.hud.queue_redraw()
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
func _rand(row:Dictionary)->float:
 row.seed=(int(row.seed)*48271)%2147483647
 return float(row.seed)/2147483647.
func update_dip(screen:Vector2):
 var id:String=game.inventory.dragging_id
 var at:=_ray_to_plane(screen)
 if not _near(at) or not _reachable(at) or not game.hud.hud.hit(screen).is_empty():cancel_dip();return
 if not lease.is_empty() and lease.id!=id:cancel_dip()
 if lease.is_empty() and not _begin_dip(id):return
 var b:RigidBody3D=lease.body
 b.global_transform=Transform3D(Basis.IDENTITY,at);b.reset_physics_interpolation()
 if _contact() and not states.has(id) and states.size()<Spec.CAPACITY and _bind(id):
  var rng:=RandomNumberGenerator.new();rng.randomize()
  var row:Dictionary={"rift":ID,"tool":id,"remaining":Spec.DURATION,"delay":0.,"seed":rng.randi_range(1,2147483646),"pulse":0}
  row.delay=lerpf(2.,5.,_rand(row));states[id]=row;order.append(id)
  infection_counts[id]=int(infection_counts.get(id,0))+1
  _glitch(id).start(lease.model)
func release_dip(screen:Vector2)->bool:
 update_dip(screen)
 var accepted:=not lease.is_empty() and _contact() and states.has(lease.id) and _same(lease.id)
 cancel_dip()
 return accepted
func _scene_available(id:=CAMERA)->bool:
 if not states.has(id) or not _same(id) or w.player_outside or game.health<=0. or game.camera_runtime.released_luna or not game.camera_runtime.target_id.is_empty():return false
 var r:=_candidate(id)
 if r.carried:return game.active_tool==id and lease.is_empty() and game.inventory.dragging_id.is_empty()
 return r.body.is_visible_in_tree() and r.model.is_visible_in_tree() and (r.body.global_position.x>20.)==(w.player.global_position.x>20.) and game.camera_runtime.observes_bounds(r.model.global_transform*Tools.bounds(r.model))
func _visible_source(id:=CAMERA)->bool:
 if not _scene_available(id) or not lease.is_empty() or not game.inventory.dragging_id.is_empty():return false
 var r:=_candidate(id)
 if game.modal(not r.carried) or game.get_tree().paused or game.portals.player_transit.active() or game.door_runtime.busy() or game.time_forward.active() or game.phantom_wand.active() or game.slap.busy() or game.magic_held or game.pull_held or game.hud.map_drag.busy():return false
 if not r.carried:return Spec.allows_airborne_ground(id) or game.inventory._grounded(r)
 if game.hud.hud.bag_open or game.hud.hud.wheel_open:return false
 if states[id].has("sequence"):return true
 return game.eyes_open() and w.player.is_on_floor() and game.pockets.active_id().is_empty() and not game.hud.hud.surveying
func _finish_scene(id:String,restore:=true):
 var row:Dictionary=states.get(id,{})
 if not row.has("sequence"):return
 var seq:Dictionary=row.sequence
 if restore:
  if id==CAMERA:
   var c:Node=game.camera_runtime
   if seq.region==c.region() and c.mode==seq.owned and c.target_id.is_empty() and not c.released_luna:c.configure(seq.base,"")
  elif id==Spec.HOURGLASS:
   var c=game.world_clock
   if not c.superposition_active() and is_equal_approx(c.scale(),float(seq.owned)):c.set_pace_scale(float(seq.base))
   if c.affects_luna:c.affects_luna=bool(seq.luna)
 row.erase("sequence")
func _pulse(id:String)->bool:
 var row:Dictionary=states[id]
 if id==CAMERA:
  var c:Node=game.camera_runtime
  var seq:Dictionary=row.get("sequence",{"step":0,"base":c.mode,"owned":c.mode,"region":c.region()})
  if int(seq.step)==4:
   _finish_scene(id);return true
  if not c.configure("LOCKED" if c.mode=="FOLLOW" else "FOLLOW",""):return false
  seq.owned=c.mode;seq.step=int(seq.step)+1;row.sequence=seq;row.delay=lerpf(.82,1.08,_rand(row))
 elif id==Spec.HOURGLASS:
  var c=game.world_clock
  if c.superposition_active() or c.absence_active() or game.hud.utility_artifacts.hourglass_dragging:return false
  var seq:Dictionary=row.get("sequence",{"step":0,"base":c.scale(),"owned":c.scale(),"luna":c.affects_luna})
  if int(seq.step)==Spec.HOURGLASS_PHASES.size():
   _finish_scene(id);return true
  var phase:Dictionary=Spec.HOURGLASS_PHASES[int(seq.step)]
  if not c.set_pace_scale(float(phase.rate)):return false
  c.affects_luna=true;seq.owned=float(phase.rate)
  if float(phase.minute)>=0.:c.set_time_of_day(float(phase.minute)+_rand(row)*25.)
  seq.step=int(seq.step)+1;row.sequence=seq;row.delay=float(phase.delay)
 elif id==Spec.PRISM:
  var seq:Dictionary=row.get("sequence",{"step":0,"base":game.prism.target_zoom,"owned":game.prism.target_zoom,"uv":[.50,.52]})
  var phase:int=int(seq.step)
  if phase==5:
   _finish_scene(id);return true
  var direction:Vector2=Spec.PRISM_DIRECTIONS[phase/2] if phase%2==0 else Vector2.ZERO
  var center:Vector2=Spec.PRISM_REST+direction*Spec.PRISM_TWITCH*lerpf(.72,1.,_rand(row))
  seq.uv=[center.x,center.y];seq.step=phase+1;row.sequence=seq
  row.delay=Spec.PRISM_PULSE if phase%2==0 else lerpf(.55,.82,_rand(row))
 else:return false
 action_counts[id]=int(action_counts.get(id,0))+1
 var r:=_candidate(id)
 if r.carried:game.show_tool(w.player.global_position+w.girl.global_basis.z);game.tool_show=.62
 if id!=Spec.PRISM or r.carried or not prism_ground_pulse().is_empty():_glitch(id).start(r.model)
 return true
# Read the original half-second optical scene directly from sim-time phase.
# No camera/zoom lease, or fabricated source, even during a true busy retry.
func prism_progress()->float:
 var row:Dictionary=states.get(Spec.PRISM,{})
 var seq:Dictionary=row.get("sequence",{})
 if seq.is_empty() or int(seq.step)%2==0 or float(row.remaining)<=0. or float(row.delay)<=0. or float(row.delay)>Spec.PRISM_PULSE:return -1.
 if not _scene_available(Spec.PRISM) or not lease.is_empty() or not game.inventory.dragging_id.is_empty():return -1.
 var r:=_candidate(Spec.PRISM)
 if not r.carried and not game.inventory._grounded(r):return -1.
 return clampf(1.-float(row.delay)/Spec.PRISM_PULSE,0.,1.)
func prism_scene_center()->Vector2:
 var progress:=prism_progress()
 if progress<0. or not game.inventory.carried(Spec.PRISM):return Vector2.INF
 var seq:Dictionary=states[Spec.PRISM].sequence
 return Spec.PRISM_REST+(Vector2(float(seq.uv[0]),float(seq.uv[1]))-Spec.PRISM_REST)*Spec.PRISM_BEATS[mini(7,floori(progress*8.))]
func prism_ground_pulse()->Dictionary:
 var progress:=prism_progress()
 if progress<0. or game.inventory.carried(Spec.PRISM):return {}
 var r:=_candidate(Spec.PRISM)
 # Ground visibility and physical contact have already been verified above.
 return {"body":r.body,"model":r.model,"progress":progress}
func tick(dt:float):
 if not ready_geometry:ready_geometry=_geometry_clear()
 tear.visible=ready_geometry and w.stage==meadow
 if supports(game.inventory.dragging_id):update_dip(game.hud.hud.drag_screen)
 elif not lease.is_empty():cancel_dip()
 for id:String in glitches:_glitch(id).present(dt,w.camera)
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
 for id:String in order.duplicate():
  var row:Dictionary=states[id]
  if not _same(id):
   _glitch(id).stop();_finish_scene(id);states.erase(id);order.erase(id);live.erase(id);continue
  if maxf(elapsed,personal)<=0.:continue
  if row.has("sequence") and (id==CAMERA and row.sequence.region!=game.camera_runtime.region() or not _scene_available(id)):_finish_scene(id)
  if elapsed<=0.:continue
  row.remaining=maxf(0.,float(row.remaining)-elapsed)
  if row.remaining<=0.:
   _finish_scene(id);_glitch(id).stop();states.erase(id);order.erase(id);live.erase(id);continue
  row.delay=maxf(0.,float(row.delay)-(dt if row.has("sequence") and Spec.real_phase_clock(id) else elapsed))
  if row.delay>0.:continue
  row.pulse=int(row.pulse)+1;row.delay=lerpf(1.,2.4,_rand(row))
  var changed:=bool(_visible_source(id)) and _pulse(id)
  if not changed and row.has("sequence"):row.delay=Spec.RETRY
func snapshot(id:=CAMERA)->Dictionary:
 if not states.has(id):return {}
 if not _same(id) or not lease.is_empty():return {}
 var row:Dictionary=states[id].duplicate(true)
 if id==CAMERA:
  var camera:=Profile.CameraProfile.capture(game)
  if camera.is_empty():return {}
  row.camera=camera
 return row
func snapshot_all()->Dictionary:
 if states.is_empty():return {}
 var rows:Dictionary={}
 for id:String in order:
  var row:=snapshot(id)
  if row.is_empty():return {}
  rows[id]=row
 return {"version":1,"order":order.duplicate(),"states":rows}
func quiet()->bool:return lease.is_empty() and (states.is_empty() or not snapshot_all().is_empty())
func owns_lock()->bool:
 return not state.is_empty() and state.has("sequence") and state.sequence.region==game.camera_runtime.region() and state.sequence.owned=="LOCKED" and game.camera_runtime.mode=="LOCKED"
func apply_snapshot_all(data:Dictionary,region:String,portable:bool):
 cancel_dip()
 for id:String in glitches:_glitch(id).stop()
 var was_camera:=states.has(CAMERA)
 states.clear();order.clear();live.clear()
 for id:String in data.get("order",[]):
  var row:Dictionary=data.states[id].duplicate(true)
  if not _bind(id):continue
  if id==CAMERA:
   Profile.apply_camera(game,row.camera,region);row.erase("camera")
  states[id]=row;order.append(id)
 if was_camera and not states.has(CAMERA) and not portable:game.camera_runtime.configure("FOLLOW","")
func _exit_tree():
 for id:String in glitches:_glitch(id).stop()
 cancel_dip()
