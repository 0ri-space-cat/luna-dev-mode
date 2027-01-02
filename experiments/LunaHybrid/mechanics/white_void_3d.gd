extends Node3D
## Native 3D adaptation of the small original F6 META_WHITE_VOID landing
## region. The actual registered Luna crosses once; the prior world is parked
## without new bodies, save slots, campaign endings or invented destinations.
const ID:="META_WHITE_VOID"
const Stage=preload("res://world/hybrid_stage.gd")
const StopMotion=preload("res://mechanics/hourglass_stop_motion_3d.gd")
const CENTER:=Vector3(200.,0.,200.)
const FLOOR_PX:=Vector2(1800.,1200.)
const ART_PX:=Vector2(3400.,2800.)
const LAND_MARGIN:=240.
var w:Node3D
var g:Node
var temporal:Node3D
var active:=false
var landing:=Vector3.ZERO
var underlayer_visible:=false
var projection_debug:=false
var adapted_art:=false
var floor:StaticBody3D
var art:MeshInstance3D
var home:Dictionary={}
var frozen_nodes:Dictionary={}
var shade_nodes:Array[ShaderMaterial]=[]
var rng:=RandomNumberGenerator.new()
func setup(world:Node3D,service:Node3D):
 w=world;g=w.gameplay;temporal=service;name=ID;rng.randomize()
 floor=StaticBody3D.new();floor.name="NativeWhiteVoidFloor";floor.collision_layer=0;floor.collision_mask=0;floor.set_meta("structure_role","floor");add_child(floor)
 var support:=CollisionShape3D.new();var shape:=BoxShape3D.new()
 shape.size=Vector3(FLOOR_PX.x*Stage.UNIT,.20,FLOOR_PX.y*Stage.UNIT/Stage.S);support.shape=shape;floor.add_child(support);floor.global_position=CENTER-Vector3.UP*.10
 art=MeshInstance3D.new();art.name="OriginalWhiteVoidRadialGrade";var quad:=QuadMesh.new();quad.size=ART_PX*Stage.UNIT;art.mesh=quad;art.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;add_child(art)
 var gradient:=Gradient.new();gradient.colors=PackedColorArray([Color("#ffffff"),Color("#f5f1fb")])
 var texture:=GradientTexture2D.new();texture.gradient=gradient;texture.width=512;texture.height=512;texture.fill=GradientTexture2D.FILL_RADIAL;texture.fill_from=Vector2(.5,.4);texture.fill_to=Vector2(1.,1.)
 var paint:=StandardMaterial3D.new();paint.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;paint.cull_mode=BaseMaterial3D.CULL_DISABLED;paint.albedo_texture=texture;art.material_override=paint
 art.global_transform=Transform3D(w.camera.global_basis,CENTER-w.camera.global_basis.z*3.);art.hide()
func _half()->Vector2:return Vector2(FLOOR_PX.x,FLOOR_PX.y/Stage.S)*Stage.UNIT*.5
func _bounds()->Rect2:return Rect2(Vector2(CENTER.x,CENTER.z)-_half(),_half()*2.)
func is_walkable(at:Vector3)->bool:return active and at.is_finite() and _bounds().has_point(Vector2(at.x,at.z))
func in_water(_at:Vector3)->bool:return false
func liquid_contact(_at:Vector3)->bool:return false
func height_at(p:Vector2,fallback:float)->float:return 0. if active and _bounds().has_point(p) else fallback
func source_point(at:Vector3)->Vector2:return (Vector2(at.x-CENTER.x,(at.z-CENTER.z)*Stage.S)/Stage.UNIT)+FLOOR_PX*.5
func _freeze_callbacks(root:Node):
 var stack:Array[Node]=[root]
 while not stack.is_empty():
  var n:Node=stack.pop_back();var id:=n.get_instance_id()
  if frozen_nodes.has(id):continue
  frozen_nodes[id]={"node":weakref(n),"process":n.is_processing(),"physics":n.is_physics_processing(),"input":n.is_processing_input(),"unhandled":n.is_processing_unhandled_input(),"keys":n.is_processing_unhandled_key_input()}
  # Disable processing, not process_mode: native RIDs/collision leases stay.
  n.set_process(false);n.set_physics_process(false);n.set_process_input(false);n.set_process_unhandled_input(false);n.set_process_unhandled_key_input(false)
  for child:Node in n.get_children():stack.append(child)
func _restore_callbacks():
 for row:Dictionary in frozen_nodes.values():
  var n:Node=row.node.get_ref()
  if not is_instance_valid(n):continue
  n.set_process(row.process);n.set_physics_process(row.physics);n.set_process_input(row.input);n.set_process_unhandled_input(row.unhandled);n.set_process_unhandled_key_input(row.keys)
 frozen_nodes.clear()
func _park_world():
 for b:RigidBody3D in g.foxes.values():
  if is_instance_valid(b):b.set_time_pace(0.)
 for r:Dictionary in g.inventory.records.values():
  if not r.carried and is_instance_valid(r.body):StopMotion.hold(r.body,float(r.pace));r.pace=0.
 for r:Dictionary in g.pockets.records.values():
  if r.slot<0 and is_instance_valid(r.body):StopMotion.hold(r.body,float(r.pace));r.pace=0.
 _freeze_callbacks(g)
 for tree:Node3D in w.maples.values():_freeze_callbacks(tree)
 for copy:Node3D in w.lake.clones.values():_freeze_callbacks(copy)
func _unpark_world():
 for b:RigidBody3D in g.foxes.values():
  if is_instance_valid(b):b.set_time_pace(g.world_clock.simulation_scale()*(g.alchemy.local_scale(b) if is_instance_valid(g.alchemy) else 1.))
 g.inventory.sync_field();g.pockets.sync_field(0.)
 _restore_callbacks()
func _set_player(at:Vector3):
 w.player.global_position=at;w.player.velocity=Vector3.ZERO;w.player.reset_physics_interpolation();w.history_contact_pending=-1
 w.jump_queued=false;w.portal_flight=0.;w.magic_jump_kind=-1;w.last_input=Vector2.ZERO;w.amount=0.;w.air=0.;w.sprint=0.
 w.window_slide.clear(w.player,true);w.magnetic_slide.clear(w.player,true);w.girl.reset_motion()
func enter()->bool:
 if active or not is_instance_valid(w.player):return false
 home={"position":w.player.global_position,"stage":w.stage,"camera":temporal.escape_camera,"size":w.camera.size,"pan":w.camera_pan,"camera_ratio":w.camera_ratio,"view_ratio":w.view_ratio,"yaw":w.girl.rotation.y,"start":w.start_pos,"daylight":w.daylight.night_mix,"location":g.hud.actor.location_id}
 _park_world()
 active=true;floor.collision_layer=1;w.stage=self;g.hud.set_location(ID)
 var margin:=Vector2(LAND_MARGIN,LAND_MARGIN/Stage.S)*Stage.UNIT
 var safe:=_bounds().grow_individual(-margin.x,-margin.y,-margin.x,-margin.y)
 landing=Vector3(rng.randf_range(safe.position.x,safe.end.x),.04,rng.randf_range(safe.position.y,safe.end.y))
 _set_player(landing);w.girl.show();w.girl.rotation.y=home.yaw
 g.world_clock.set_pace_scale(1.);g.world_clock.begin_tick(0.)
 g.portals.locks.erase(w.player.get_instance_id());g.portals.player_transit.reset_flip()
 if is_instance_valid(g.held_mesh):g.held_mesh.hide()
 g.hud.hud.hide();w._underlayer_glow.hide()
 w.UnderlayerActorStyle.apply(w.girl,false)
 # Original F6 White Void keeps a neutral white protagonist, not the last
 # night/cave tint. No paint/shader or daylight clock is globally changed.
 shade_nodes=w.daylight._materials(w.girl,true)
 for mat:ShaderMaterial in shade_nodes:mat.set_shader_parameter("daylight_ambient",Vector3.ONE)
 w.daylight.night_mix=0.
 art.show();update_camera()
 return true
func leave()->bool:
 if not active:return false
 active=false;floor.collision_layer=0;art.hide();w.stage=home.stage;w.start_pos=home.start;g.hud.set_location(home.location)
 _set_player(home.position);w.girl.rotation.y=home.yaw;w.girl.show()
 w.camera.global_transform=home.camera;w.camera.size=home.size;w.camera_pan=home.pan;w.camera_ratio=home.camera_ratio;w.view_ratio=home.view_ratio
 _unpark_world();g.hud.hud.show();g.portals.locks.erase(w.player.get_instance_id())
 var root_id:int=w.girl.get_instance_id()
 if w.daylight._cache.has(root_id):w.daylight._cache[root_id].applied=Vector3.INF
 w.daylight.present(0.);w._refresh_underlayer_actors(0.,true);shade_nodes.clear();home={}
 return true
func update_camera():
 if not active:return
 var pixel:float=w.camera.size/get_viewport().get_visible_rect().size.y
 var focus:Vector3=w.player.global_position+w.camera.global_basis.y*88.*pixel
 w.camera.global_position=focus+w.camera.global_basis.z*Stage.DISTANCE
func tick(dt:float):
 if not active:return
 # The same registered Luna and actual CharacterBody sweep; no gameplay
 # object clocks, magic, inventory, history or old world timers advance.
 var input:=Input.get_vector("walk_left","walk_right","walk_forward","walk_back")
 var fallen:bool=w.window_slide.knockdown.active()
 if fallen:input=Vector2.ZERO;w.jump_queued=false
 var running:bool=Input.is_action_pressed("sprint")
 w.sprint=move_toward(w.sprint,1. if input.length_squared()>.001 and running else 0.,dt*5.5)
 var base:float=g.luna_speed
 if w.player.has_meta("alchemy_energy_active"):base*=2.
 if w.player.has_meta("alchemy_chill_active"):base*=.5
 if w.player.has_meta("alchemy_titan_active"):base*=.52
 var speed:=lerpf(base,base*w.RUN/w.WALK,w.sprint)
 w.window_slide.before_drive(w.player,dt)
 var planar:=Vector2(w.player.velocity.x,w.player.velocity.z).move_toward(input*speed,dt*(w.ACCEL if not input.is_zero_approx() else w.STOP))
 w.player.velocity.x=planar.x;w.player.velocity.z=planar.y
 if w.player.is_on_floor():
  w.player.velocity.y=w.JUMP if w.jump_queued else 0.
 else:w.player.velocity.y-=w.GRAVITY*g.gravity_for("AFFECTS_LUNA")*g.luna_gravity*dt
 w.jump_queued=false;w.window_slide.add_to_body(w.player)
 var previous:Vector3=w.player.global_position;w.player.move_and_slide();w.window_slide.after_sweep(w.player)
 var margin:=maxf(.22,w.collider.shape.radius+.06);var safe:=_bounds().grow(-margin)
 var p:Vector3=w.player.global_position;var clamped:=Vector2(p.x,p.z).clamp(safe.position,safe.end)
 if clamped.distance_to(Vector2(p.x,p.z))>.001 or p.y<-.4:_set_player(Vector3(clamped.x,.04,clamped.y))
 var travel:Vector2=Vector2(w.player.global_position.x-previous.x,w.player.global_position.z-previous.z)
 if travel.length()>.002 and not fallen:w.girl.rotation.y=lerp_angle(w.girl.rotation.y,atan2(travel.x,travel.y),1.-exp(-dt*12.))
 if w.player.is_on_floor():w.phase=fposmod(w.phase+travel.length()/maxf(.08,preload("res://luna/luna.gd").Gait.cycle(w.sprint)*w.girl.scale.x),1.)
 w.amount=move_toward(w.amount,clampf(travel.length()/maxf(.001,dt*speed),0.,1.),dt*9.)
 w.air=move_toward(w.air,0. if w.player.is_on_floor() else 1.,dt*11.)
 w.clock+=dt
 w.girl.motion_pose(w.phase,w.amount,w.clock,w.sprint,w.air,clampf(w.player.velocity.y/w.JUMP,-1.,1.),dt,(w.player.global_position-previous)/maxf(dt,.001),w.player.is_on_floor())
 if w.window_slide.knockdown.active():w.girl.present_knockdown(w.window_slide.knockdown)
 update_camera()
 # Same approved shadow adapter with only Luna's real native floor receiver.
 if is_instance_valid(w.contact_shadow_renderer):
  if w.contact_shadow_renderer.physical_profile>0:w.contact_shadow_renderer.update()
  else:w.contact_shadow_renderer._cast("luna",w.player.global_position,Vector2(.31,.24)*w.physical_size,w.contact_shadows_enabled)
func route(event:InputEvent)->bool:
 if not active:return false
 if g.hud.pause_menu.visible:return false
 if event is InputEventKey and event.pressed and not event.echo:
  match event.physical_keycode if event.physical_keycode!=0 else event.keycode:
   KEY_HOME:leave()
   KEY_ESCAPE:g.hud.open_pause()
   KEY_SPACE:w.jump_queued=true
 return true
