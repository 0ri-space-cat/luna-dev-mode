extends "res://qa/rift_camera_3d.gd"
## Isolated visual experiment: the real scene and real native rift retain identical physics.
const VolumeArt=preload("res://qa/rift_volume_art_3d.gd")
var art:Node3D
var regular_pose:Transform3D
var regular_size:float
func _use(variant:int):
 if is_instance_valid(art):art.hide();art.queue_free();art=null
 for i in 3:rift.tear.get_child(i).visible=variant==1
 if variant==1:return
 art=VolumeArt.new();rift.tear.add_child(art);art.setup(rift,variant);art.present(rift.clock)
 var bounds:=AABB();var have:=false
 for m:Node in art.get_children():
  if m is MeshInstance3D:
   var b:AABB=m.mesh.get_aabb();bounds=bounds.merge(b) if have else b;have=true
 assert(have and bounds.size.z>.05,"real nonplanar mesh depth "+str(bounds))
 print("DEPTH variant ",variant," ",bounds.size.z," actual native mesh ",bounds.size)
func _regular():
 w.camera.global_transform=regular_pose;w.camera.size=regular_size
func _close(oblique:bool):
 var focus:Vector3=rift.origin+Vector3.UP*(rift.TOP+rift.BOTTOM)*.5*Stage.UNIT/Stage.C
 w.camera.size=regular_size*.49
 if oblique:
  var heading:=deg_to_rad(34.)
  w.camera.global_position=focus+Vector3(sin(heading)*Stage.DISTANCE,Stage.DISTANCE*.26,cos(heading)*Stage.DISTANCE)
  w.camera.look_at(focus,Vector3.UP)
 else:
  w.camera.global_transform=Transform3D(regular_pose.basis,focus+regular_pose.basis.z*Stage.DISTANCE)
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_RIFT_VOLUME_PROOF")
 if OS.get_environment("LUNA_PROFILE_SHELL")=="1":
  host=Session.instantiate();host.preferences_path="user://rift_volume_qa_%d.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;await frames(hz/2)
  assert(host.set_display_mode("WINDOWED"));w=host.world;await frames(3)
 else:w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
 g=w.gameplay;inv=g.inventory;ui=g.hud;rift=g.rift_camera
 for b:RigidBody3D in g.foxes.values():b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
 assert(rift.ready_geometry and rift.origin.distance_to(Stage.ground_point(Vector2(530,440)))<.00001)
 var original_outline:PackedVector2Array=rift.outline.duplicate();var original_origin:Vector3=rift.origin
 await select_tool("camera")
 Input.action_press("walk_forward");Input.action_press("walk_left")
 for i in hz*5:
  if w.player.global_position.distance_to(rift.origin)<inv.REACH*.70:break
  await physics_frame
 Input.action_release("walk_forward");Input.action_release("walk_left");await frames(6)
 assert(w.player.global_position.distance_to(rift.origin)<inv.REACH and w.player.is_on_floor())
 # Clear the tear silhouette for comparison by walking Luna a few steps to
 # the right, using actual movement, not moving the rift/scene for any variant.
 Input.action_press("walk_right")
 for i in hz*2:
  var delta_x:float=w.camera.unproject_position(w.player.global_position+Vector3.UP*.48).x-w.camera.unproject_position(rift.origin+Vector3.UP*.48).x
  if delta_x>=108.:break
  await physics_frame
 Input.action_release("walk_right");await frames(6)
 # Identical native scene/camera/Luna pose, daylight and all other actors.
 regular_pose=w.camera.global_transform;regular_size=w.camera.size
 paused=true;rift.clock=.06;rift.tick(0.)
 for variant in range(1,6):
  _use(variant);_regular()
  await shot("%02d-native-gameplay"%variant)
  _close(false);await shot("%02d-native-close"%variant)
  _close(true);await shot("%02d-native-oblique"%variant)
  assert(rift.outline==original_outline and rift.origin==original_origin and rift.ready_geometry and rift.states.is_empty())
 # True native art/noise and existing rift offset animation, rendered frame-by-frame.
 _use(3);_regular()
 for i in 12:
  rift.clock=.06+float(i)/15.;rift.tick(0.);art.present(rift.clock)
  await shot("03-motion-%03d"%i)
 _regular();paused=false;await frames(3)
 Input.action_press("walk_left")
 for i in hz*3:
  if w.player.global_position.distance_to(rift.origin)<inv.REACH*.70:break
  await physics_frame
 Input.action_release("walk_left");await frames(6)
 assert(w.player.global_position.distance_to(rift.origin)<inv.REACH and w.player.is_on_floor())
 # The actual original inventory-drag path is untouched by the new visual mesh.
 var r:Dictionary=inv.records.camera;var identity:=native(r)
 await begin_dip()
 assert(not rift.lease.is_empty() and rift._contact() and not rift.state.is_empty() and native(r)==identity and rift.lease.model==r.model and rift.lease.body==r.body)
 await shot("03-native-real-tool-dip")
 await end_dip();assert(native(r)==identity and r.carried and rift.lease.is_empty() and rift.infections==1)
 assert(rift.origin==original_origin and rift.outline==original_outline and rift.ready_geometry)
 print("PASS five native rift geometry comparisons, exact original outline/location, real same-RID camera dip and lease, unchanged gameplay contact ",hz," shell=",is_instance_valid(host))
 quit()
