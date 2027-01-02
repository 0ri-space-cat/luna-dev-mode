extends RefCounted
## F6 physical virtual frame. The actual registered CharacterBody stays
## parked/disabled at its safe support while its ONE original articulated
## model walks on the fictional desktop. No duplicate body, screenshot,
## operating-system cursor warp or new player/profile.
const FRAME_EDGE:=18.
const LOCAL_REACH:=120.
const SOLID_INSET:=42.
const DESKTOP_SPEED:=184.
var host:Control
var solid:=true
var outside:=false
var anchor:=Vector3.INF
var anchor_stage:Node3D
var outer_point:=Vector2.ZERO
var player_layer:=0
var player_mask:=0
var inside_model_transform:=Transform3D.IDENTITY
var captured_scale:=Vector3.ONE
var custody_body:CharacterBody3D
var custody_model:Node3D
var custody_state:RefCounted
var units_per_pixel:=.01
var margins:=Vector4(32.,95.,32.,6.) # measured from the real silhouette
var desktop_container:SubViewportContainer
var desktop_viewport:SubViewport
var desktop_stage:Node3D
var desktop_camera:Camera3D
var phase:=0.
var amount:=0.
var age:=0.
var last_departure:=""
var last_return:=""
var drag_held:=false
var drag_from_world:=false
var drag_from_alpha:=false
var drag_start:=Vector2.ZERO
var drag_offset:=Vector2.ZERO
var in_meta_test_space:=false
var tear_fall:=-1.
var tear_returning:=false
var tear_cooldown:=0.
var tear_from:=Vector2.ZERO
var tear_destination:=Vector2.ZERO
var tear_yaw:=0.
var last_layout_size:=Vector2.ZERO
var void_layer:Control
var reverse_tear:TextureRect
const Desktop=preload("res://shell/virtual_desktop_3d.gd")
func setup(owner:Control):
 host=owner
 desktop_container=SubViewportContainer.new();desktop_container.name="OutsideLunaLayer"
 desktop_container.stretch=true;desktop_container.mouse_filter=Control.MOUSE_FILTER_IGNORE
 desktop_container.focus_mode=Control.FOCUS_NONE;desktop_container.z_index=10
 desktop_container.process_mode=Node.PROCESS_MODE_ALWAYS;desktop_container.hide();host.add_child(desktop_container)
 desktop_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 desktop_viewport=SubViewport.new();desktop_viewport.name="OutsideLunaViewport"
 desktop_viewport.world_3d=World3D.new();desktop_viewport.transparent_bg=true
 desktop_viewport.msaa_3d=host.game_viewport.msaa_3d
 desktop_viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED
 desktop_viewport.physics_object_picking=false;desktop_container.add_child(desktop_viewport)
 desktop_stage=Node3D.new();desktop_stage.name="VirtualDesktopModelSpace";desktop_viewport.add_child(desktop_stage)
 desktop_camera=Camera3D.new();desktop_camera.name="VirtualDesktopCamera";desktop_camera.projection=Camera3D.PROJECTION_ORTHOGONAL
 desktop_camera.near=.1;desktop_camera.far=100.;desktop_stage.add_child(desktop_camera);desktop_camera.current=true
 void_layer=Control.new();void_layer.name="MetaTestSpace";void_layer.mouse_filter=Control.MOUSE_FILTER_IGNORE;void_layer.z_index=8
 host.add_child(void_layer);void_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);void_layer.hide()
 var noise:=ColorRect.new();noise.mouse_filter=Control.MOUSE_FILTER_IGNORE;void_layer.add_child(noise);noise.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 var noise_mat:=ShaderMaterial.new();noise_mat.shader=preload("res://assets/meadows_slice/ui/desktop/tear/void-noise.gdshader");noise.material=noise_mat
 reverse_tear=TextureRect.new();reverse_tear.mouse_filter=Control.MOUSE_FILTER_IGNORE;reverse_tear.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;reverse_tear.stretch_mode=TextureRect.STRETCH_SCALE
 reverse_tear.texture=Desktop.TEAR_FRAMES[0];void_layer.add_child(reverse_tear)
 var reverse_mat:=ShaderMaterial.new();reverse_mat.shader=preload("res://assets/meadows_slice/ui/desktop/tear/tear-noise.gdshader")
 reverse_mat.set_shader_parameter("reverse",true);reverse_mat.set_shader_parameter("wallpaper",Desktop.WALL);reverse_tear.material=reverse_mat
 layout()
func layout():
 if not is_instance_valid(desktop_container):return
 desktop_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
 if is_instance_valid(reverse_tear):reverse_tear.position=reverse_rect().position;reverse_tear.size=reverse_rect().size
 if outside:
  desktop_camera.size=maxf(.01,host.size.y*units_per_pixel)
  if last_layout_size.x>0. and last_layout_size.y>0. and last_layout_size!=host.size:
   if tear_fall>=0.:
    tear_from*=host.size/last_layout_size
    tear_destination=reverse_rect().get_center() if tear_returning else host.desktop.tear_rect().get_center()
   else:outer_point*=host.size/last_layout_size
  if tear_fall<0.:outer_point=_clamp_outside(outer_point);_position_model()
 last_layout_size=host.size
func frame_rect()->Rect2:return Rect2(Vector2.ZERO,Vector2(host.game_viewport.size))
func available()->bool:return is_instance_valid(host.world) and host.display_mode==host.WINDOWED and not host.minimized and not outside
func border_at(point:Vector2)->bool:
 if not available() or not point.is_finite() or not frame_rect().has_point(point):return false
 var s:=frame_rect().size
 return minf(minf(point.x,s.x-point.x),minf(point.y,s.y-point.y))<=FRAME_EDGE
func local_contact()->Vector2:
 if not available():return Vector2.INF
 var w:Node=host.world;var g:Node=w.gameplay
 var cam:Camera3D=w.camera
 var at:Vector3=w.player.global_position+Vector3.UP*.12
 if cam.is_position_behind(at):return Vector2.INF
 var origin:=cam.unproject_position(at);var r:=frame_rect()
 if not r.has_point(origin):return Vector2.INF
 var forward:Vector3=w.girl.global_basis.z;forward.y=0.;forward=forward.normalized()
 var facing:Vector2=(cam.unproject_position(at+forward)-origin).normalized()
 var best:=Vector2.INF;var distance:=INF
 for offset:float in [0.,-16.,16.,-34.,34.,-60.,60.,-90.,90.]:
  var x:=clampf(origin.x+offset,4.,r.size.x-4.)
  var y:=clampf(origin.y+offset,4.,r.size.y-4.)
  for p:Vector2 in [Vector2(4.,y),Vector2(r.size.x-4.,y),Vector2(x,4.),Vector2(x,r.size.y-4.)]:
   var d:=origin.distance_to(p)
   if d<6. or d>LOCAL_REACH or d>=distance or (p-origin).normalized().dot(facing)<.45 or not g.hud.hud.hit(p).is_empty():continue
   best=p;distance=d
 return best
func commit_solid(value:Variant)->bool:
 if not available() or not value is bool:return false
 solid=value
 return true
func _quiet_departure(allow_drag:=false)->bool:
 if not available() or host.resizing or host.dragging or host.desktop.is_menu_open() or host.get_tree().paused:return false
 var w:Node=host.world;var g:Node=w.gameplay
 if not g.wands.hack_wand_developer() or g.health<=0. or not g.eyes_open() or g.modal() or g.camera_runtime.released_luna or w.stage.underlayer_visible:return false
 if g.ride.busy() or g.hand_carry.busy() or g.pull_held or g.slap.busy() or g.flute.playing or g.phantom_wand.active() or g.door_runtime.busy() or g.portals.player_transit.active():return false
 if g.cast_button or g.cast_channel or g.magic_held or g.pending_spell>=0 or not g.projectiles.is_empty() or not g.capsule_flight.is_empty() or not g.portals.fired.is_empty() or not g.portals.other_routes.is_empty() or g.script_recovery.busy():return false
 if g.pockets.busy() or g.pockets.selected() or not g.inventory.dragging_id.is_empty() or not g.inventory.candidate_id.is_empty() or g.hud.map_drag.busy() or (g.direct_hack.busy() and not allow_drag):return false
 if not g.alchemy.flights.is_empty() or g.alchemy.active() or g.alchemy.mix!=null or not g.catalog.pending.is_empty() or g.catalog.owns_pause or not g.catalog.printing_fx.is_empty() or g.prism.held():return false
 if not g.hidden_hack.lease.is_empty() or is_instance_valid(g.hidden_hack.shot) or g.hidden_hack.windup>=0. or not g.time_echo.request.is_empty() or not g.spatial_wand.request.is_empty() or g.tama_runtime.busy():return false
 return true
func _safe(at:Vector3,stage:Node3D,visible_required:=false)->bool:
 var w:Node=host.world;var g:Node=w.gameplay
 if not at.is_finite() or stage!=w.stage or not stage.is_walkable(at) or stage.in_water(at):return false
 if visible_required and not frame_rect().grow(-5.).has_point(w.camera.unproject_position(at)):return false
 var excluded:Array[RID]=[w.player.get_rid()]
 return g.spatial_wand._dry_support(w.collider.shape,at,excluded) and g.spatial_wand._space(w.collider.shape,at,excluded)
func check_crossing(previous:Vector3)->bool:
 # Invoked directly after the real body sweep and before follow camera
 # updates. Both positions use the SAME actual camera and viewport.
 # Returns true if departure or physical barrier owns the step.
 if not available() or host.resizing or host.get_tree().paused:return false
 var w:Node=host.world;var g:Node=w.gameplay
 if solid and g.camera_runtime.mode!=g.camera_runtime.LOCKED:return false
 if previous.distance_to(w.player.global_position)<.0001:return false
 var r:=frame_rect().grow(-minf(SOLID_INSET,minf(frame_rect().size.x,frame_rect().size.y)*.18)) if solid else frame_rect()
 var before:Vector2=w.camera.unproject_position(previous);var after:Vector2=w.camera.unproject_position(w.player.global_position)
 if not r.has_point(before) or r.has_point(after):return false
 if not solid and _quiet_departure() and _safe(previous,w.stage) and w.player.is_on_floor():
  if depart(host.frame.position+after,previous,"WALK"):return true
 # Stop at the last actual physical position, never a distant warp.
 w.player.global_position=previous;w.player.velocity=Vector3.ZERO;w.player.reset_physics_interpolation()
 w.window_slide.clear(w.player,true);w.jump_queued=false
 return true
func _desktop_ground(point:Vector2)->Vector3:
 var q:Variant=Plane(Vector3.UP,0.).intersects_ray(desktop_camera.project_ray_origin(point),desktop_camera.project_ray_normal(point))
 return q if q is Vector3 else Vector3.INF
func _clamp_outside(point:Vector2)->Vector2:
 var lo:=Vector2(maxf(10.,margins.x+4.),maxf(82.,margins.y+4.))
 var hi:=Vector2(minf(host.size.x-10.,host.size.x-margins.z-4.),minf(host.size.y-14.,host.size.y-margins.w-4.))
 if lo.x>hi.x:lo.x=10.;hi.x=host.size.x-10.
 if lo.y>hi.y:lo.y=82.;hi.y=host.size.y-14.
 var safe:=point.clamp(lo,hi)
 # Never clamp a physically outside foot into the game, including a
 # hacked giant model beside a narrow desktop margin (same F6 rule).
 if not in_meta_test_space and not host.minimized and not host.game_rect().has_point(point) and host.game_rect().has_point(safe):
  return point.clamp(Vector2(10.,82.),host.size-Vector2(10.,14.))
 return safe
func _position_model():
 if not outside:return
 var p:=_desktop_ground(outer_point)
 if p.is_finite():host.world.girl.position=p
func depart(point:Vector2,safe_anchor:Vector3,reason:String,drag_depart:=false)->bool:
 if not point.is_finite() or not _quiet_departure(drag_depart):return false
 var w:Node=host.world;var g:Node=w.gameplay
 if not _safe(safe_anchor,w.stage):return false
 custody_body=w.player;custody_model=w.girl;custody_state=w.body_state_for(custody_body)
 if custody_state==null or not custody_state.bind_shell_visual(custody_body,custody_model,self,desktop_stage):
  custody_body=null;custody_model=null;custody_state=null;return false
 var old_bounds:Rect2=g.self_hack.bounds()
 var screen_foot:Vector2=w.camera.unproject_position(w.player.global_position)
 # Retain exactly the authored physical scale and camera pixel scale.
 captured_scale=w.girl.scale;inside_model_transform=w.girl.transform
 units_per_pixel=w.camera.size/maxf(1.,float(host.game_viewport.size.y))
 if old_bounds.has_area():margins=Vector4(maxf(4.,screen_foot.x-old_bounds.position.x),maxf(4.,screen_foot.y-old_bounds.position.y),maxf(4.,old_bounds.end.x-screen_foot.x),maxf(0.,old_bounds.end.y-screen_foot.y))
 anchor=safe_anchor;anchor_stage=w.stage
 player_layer=w.player.collision_layer;player_mask=w.player.collision_mask
 host.cancel_world_capture();g.hud.close_hack();g.hud.close_remote()
 if is_instance_valid(g.held_mesh):g.held_mesh.hide()
 g.grip.restore(w.girl,true)
 g.portals.locks.erase(w.player.get_instance_id())
 w.window_slide.clear(w.player,true);w.player.global_position=anchor;w.player.velocity=Vector3.ZERO;w.player.reset_physics_interpolation()
 w.player_outside=true;w.player.collision_layer=0;w.player.collision_mask=0;w.player.hide()
 w.jump_queued=false;w.portal_flight=0.;w.magic_jump_kind=-1
 w.shadow.hide();w.girl.reparent(desktop_stage,false);w.girl.transform=inside_model_transform;w.girl.scale=captured_scale;w.girl.show();w.girl.reset_motion()
 w.girl.rotation.x=0.;w.girl.rotation.z=0.
 w.gameplay.hud.hide()
 desktop_viewport.world_3d.environment=w.get_world_3d().environment
 desktop_camera.global_basis=w.camera.global_basis.orthonormalized();desktop_camera.global_position=desktop_camera.global_basis.z*30.
 outside=true;last_departure=reason;last_return="";phase=0.;amount=0.;age=0.
 desktop_container.show();desktop_viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
 layout();outer_point=_clamp_outside(point);_position_model()
 w.girl.motion_pose(0.,0.,0.,0.,0.,0.,1./60.,Vector3.ZERO,true)
 host.window_inertia.reset();host.dragging=false;host.resizing=false
 return true
func _safe_return(visible_required:bool)->Vector3:
 var w:Node=host.world
 if _safe(anchor,anchor_stage,visible_required):return anchor
 for radius:float in [18.,36.,54.,80.,120.,180.,260.,360.,500.,700.]:
  for i in 24:
   var p:Vector3=anchor+Vector3(cos(float(i)*TAU/24.),0.,sin(float(i)*TAU/24.))*radius*w.Stage.UNIT
   p.y=anchor_stage.height_at(Vector2(p.x,p.z),anchor.y)
   if _safe(p,anchor_stage,visible_required):return p
 return Vector3.INF
func return_to_game(allow_reframe:=false,reason:="WALK")->bool:
 if not outside:return false
 var w:Node=host.world;var g:Node=w.gameplay
 if w.player!=custody_body or w.girl!=custody_model or custody_state==null or w.body_state_for(custody_body)!=custody_state:return false
 var at:=_safe_return(true)
 var reframe:=false
 if not at.is_finite() and allow_reframe:at=_safe_return(false);reframe=at.is_finite()
 if not at.is_finite():return false
 var yaw:float=tear_yaw if tear_fall>=0. else w.girl.rotation.y
 w.girl.reparent(w.player,false);custody_state.clear_shell_visual(self);custody_body=null;custody_model=null;custody_state=null;w.girl.transform=inside_model_transform;w.girl.rotation.y=yaw;w.girl.reset_motion()
 w.player.collision_layer=player_layer;w.player.collision_mask=player_mask;w.player.show();w.player_outside=false
 outside=false;last_return=reason;drag_held=false;drag_from_world=false
 in_meta_test_space=false;tear_fall=-1.;tear_cooldown=0.;void_layer.hide()
 g.spatial_wand._move_player(at)
 g.hud.show()
 desktop_viewport.render_target_update_mode=SubViewport.UPDATE_DISABLED;desktop_container.hide()
 if host.minimized:host.restore_window()
 if reframe:g.camera_runtime.return_to_luna();w._update_camera(1.)
 w.girl.motion_pose(0.,0.,0.,0.,0.,0.,1./60.,Vector3.ZERO,true)
 host.frame.grab_focus();host.window_inertia.reset();return true
func _desktop_hit_distance(point:Vector2)->float:
 var bounds:=Rect2(outer_point-Vector2(margins.x,margins.y),Vector2(margins.x+margins.z,margins.y+margins.w))
 return point.distance_to(point.clamp(bounds.position,bounds.end))
func interact():
 if not outside or in_meta_test_space or tear_fall>=0.:return
 if host.minimized:
  if _desktop_hit_distance(host.desktop.buttons[0].get_global_rect().get_center())<=32.:host.restore_window()
  return
 # Only the implemented yellow button. Red close requires true profile.
 if _desktop_hit_distance(host.window_buttons[1].get_global_rect().get_center())<=32.:host.minimize_window(true)
func step(dt:float):
 if not outside or not is_instance_valid(host.world):return
 reverse_tear.texture=Desktop.TEAR_FRAMES[host.desktop._tear_frame]
 if tear_fall>=0.:_step_tear(dt);return
 tear_cooldown=maxf(0.,tear_cooldown-dt)
 # A minimized fictional window pauses its world, not the Luna outside.
 if drag_held or host.desktop.is_menu_open() or host.get_tree().paused and not host.minimized:return
 var w:Node=host.world
 var axis:=Input.get_vector("walk_left","walk_right","walk_forward","walk_back")
 var old_point:=outer_point;var old_world:Vector3=w.girl.position
 outer_point=_clamp_outside(outer_point+axis*DESKTOP_SPEED*dt);_position_model()
 var moved:Vector3=w.girl.position-old_world
 var speed:=moved.length()/maxf(dt,.001)
 if speed>.02:w.girl.rotation.y=lerp_angle(w.girl.rotation.y,atan2(moved.x,moved.z),1.-exp(-dt*12.))
 phase=fposmod(phase+moved.length()/maxf(.05,w.LunaModel.Gait.cycle(0.)*w.girl.scale.x),1.)
 amount=move_toward(amount,clampf(speed/maxf(.05,w.WALK),0.,1.),dt*9.);age+=dt
 w.girl.motion_pose(phase,amount,age,0.,0.,0.,dt,moved/maxf(dt,.001),true)
 if old_point.distance_to(outer_point)<=.01:return
 if in_meta_test_space:
  if tear_cooldown<=0. and reverse_contains(outer_point):_begin_tear(true)
 elif host.alpha.walk_contact(old_point,outer_point):return
 elif not host.minimized and host.game_rect().has_point(outer_point):
  return_to_game(false,"WALK")
 elif tear_cooldown<=0. and host.desktop.tear_contains(outer_point):_begin_tear(false)

func _can_cursor_drag()->bool:
 var g:Node=host.world.gameplay
 return host.desktop_unlocked() and bool(g.direct_hack.flags.DRAG_PLAYER) and not host.desktop.is_menu_open() and not host.dragging and not host.resizing
func cancel_desktop_drag():
 if not drag_held:return
 var from_world:=drag_from_world
 var from_alpha:=drag_from_alpha
 drag_held=false;drag_from_world=false;drag_from_alpha=false
 if from_world and return_to_game(true,"DRAG_CANCEL"):return
 outer_point=_clamp_outside(drag_start);_position_model()
 if from_alpha and not solid:host.alpha.begin_entry("WALK",outer_point)
func route_pointer(event:InputEventMouse)->bool:
 # Actual root-viewport pointer before the child container receives or
 # loses capture. Both independent cursor permissions are required.
 if outside:
  if in_meta_test_space or tear_fall>=0.:return true
  if drag_held:
   if not _can_cursor_drag():cancel_desktop_drag();return true
   if event is InputEventMouseMotion:
    if not event.button_mask&MOUSE_BUTTON_MASK_LEFT:cancel_desktop_drag()
    else:
     outer_point=_clamp_outside(event.position+drag_offset);_position_model()
    return true
   if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed:
    if event.canceled:cancel_desktop_drag();return true
    drag_held=false;drag_from_world=false;drag_from_alpha=false
    outer_point=_clamp_outside(event.position+drag_offset);_position_model()
    if host.alpha.contains(event.position) and host.alpha.begin_entry("DRAG",outer_point):return true
    if not host.minimized and host.game_rect().has_point(outer_point):return_to_game(true,"DRAG")
    return true
   return true
  if _can_cursor_drag() and event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed and _desktop_hit_distance(event.position)<=2.:
   drag_held=true;drag_from_world=false;drag_from_alpha=false;drag_start=outer_point;drag_offset=outer_point-event.position
   return true
  return false
 if (host.game_rect().has_point(event.position) and not host.alpha.contains(event.position)) or not available():return false
 var w:Node=host.world;var d:Node=w.gameplay.direct_hack
 if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and not event.pressed and (d.dragging_player() or d.mouse_candidate.get("body")==w.player):
  d.cancel();return true
 if solid or not _can_cursor_drag() or not event is InputEventMouseMotion or not event.button_mask&MOUSE_BUTTON_MASK_LEFT:return false
 var local:Vector2=event.position-host.frame.position
 if not d.dragging_player():
  if d.mouse_candidate.get("body")!=w.player or local.distance_to(d.mouse_candidate.point)<=12.:return false
  var candidate:Dictionary=d.mouse_candidate.duplicate();d.mouse_candidate.clear()
  if not d._start_drag(candidate,local):return false
 if not d._drag_still_valid() or not _quiet_departure(true) or not _safe(w.player.global_position,w.stage):d.cancel();return true
 var foot:Vector2=w.camera.unproject_position(w.player.global_position)
 var offset:Vector2=foot-Vector2(d.drag.point)
 var origin:Vector3=w.player.global_position
 d._finish_drag(false);d.mouse_candidate.clear()
 if not depart(event.position+offset,origin,"DRAG",true):d.cancel();return true
 drag_held=true;drag_from_world=true;drag_from_alpha=false;drag_start=outer_point;drag_offset=offset
 return true

func reverse_rect()->Rect2:
 var extent:=Vector2(host.size.x*.18,host.size.x*.18*286./460.)
 return Rect2(host.size*Vector2(.23,.66)-extent*.5,extent)
func reverse_contains(point:Vector2)->bool:
 var r:=reverse_rect()
 return ((point-r.get_center())/(r.size*Vector2(.34,.27))).length_squared()<1.
func _begin_tear(returning:bool):
 if not outside or drag_held or tear_fall>=0.:return
 tear_fall=0.;tear_returning=returning;tear_from=outer_point
 tear_destination=reverse_rect().get_center() if returning else host.desktop.tear_rect().get_center()
 tear_yaw=host.world.girl.rotation.y
 void_layer.modulate.a=1. if returning else 0.;void_layer.show();reverse_tear.visible=returning
 host.window_inertia.reset()
func _step_tear(dt:float):
 var model:Node3D=host.world.girl
 tear_fall+=dt
 var t:=clampf(tear_fall/1.05,0.,1.);var pull:=smoothstep(.10,.82,t)
 outer_point=tear_from.lerp(tear_destination,pull)+Vector2(0.,-32.*sin(PI*pull))
 _position_model()
 # Weightless real joint pose, screen-normal twist and shrinking model,
 # not an image or a second actor. Preserve original unscaled model.
 model.motion_pose(phase,0.,age+tear_fall,0.,1.,0.,dt,Vector3.ZERO,false)
 model.basis=(Basis(desktop_camera.global_basis.z,sin(PI*t)*.38)*Basis(Vector3.UP,tear_yaw)).scaled(captured_scale*maxf(.015,1.-pull*pull))
 void_layer.modulate.a=1.-smoothstep(.65,1.,t) if tear_returning else smoothstep(.60,1.,t)
 if t<1.:return
 in_meta_test_space=not tear_returning;void_layer.visible=in_meta_test_space;void_layer.modulate.a=1.;reverse_tear.show()
 outer_point=reverse_rect().get_center()+Vector2(160.,20.) if in_meta_test_space else host.desktop.tear_rect().get_center()+Vector2(-150.,0.)
 outer_point=_clamp_outside(outer_point)
 model.basis=Basis(Vector3.UP,tear_yaw).scaled(captured_scale);model.reset_motion();_position_model()
 model.motion_pose(0.,0.,age,0.,0.,0.,dt,Vector3.ZERO,true)
 tear_fall=-1.;tear_cooldown=.45;phase=0.;amount=0.
