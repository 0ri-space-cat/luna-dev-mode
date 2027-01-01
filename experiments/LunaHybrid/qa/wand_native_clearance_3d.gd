extends "res://qa/wand_pair_profiles.gd"
const Session=preload("res://shell/session_3d.tscn")
const Stage=preload("res://world/hybrid_stage.gd")
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_PROFILE_WANDS_PROOF")
 if OS.get_environment("LUNA_PROFILE_SHELL")=="1":
  var host:Node=Session.instantiate();host.preferences_path="user://wand_clearance_qa_%s.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;w=host.world
 else:w=Meadow.instantiate();root.add_child(w);current_scene=w
 await frames(hz/2);g=w.gameplay;inv=g.inventory;ws=g.wands;ui=g.hud
 for b:RigidBody3D in g.foxes.values():b.capture()
 await frames(hz/2)
 var item:Dictionary=inv.record("wand");var body:RigidBody3D=item.body;var rid:RID=body.get_rid();var model:Node3D=item.model;var mode:String=ws.modes[ws.hack_wand_token()]
 var point:Vector3=Stage.ground_point(Vector2(640.,515.));w.player.position=point+Vector3.RIGHT*.85+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 assert(w.player.is_on_floor());var at:Vector2=w.camera.unproject_position(point);assert(inv._surface("wand",at).is_finite())
 # A real wall-layer ceiling, invisible test fixture only, cannot be
 # passed through by the thicker body. Actual UI pointer ray still sees
 # the ground, while support and sweep see the obstruction.
 var roof:=StaticBody3D.new();roof.collision_layer=8;roof.collision_mask=0;w.add_child(roof);roof.global_position=point+Vector3.UP*.40
 var shape:=BoxShape3D.new();shape.size=Vector3(.8,.16,.8);var collider:=CollisionShape3D.new();collider.shape=shape;roof.add_child(collider);await frames(3)
 assert(not inv.floor_anchor("wand",point,inv.REACH).is_finite());await drag_wand(at)
 assert(inv.physical_carried("wand") and body.get_rid()==rid and g.held_mesh==model and body.freeze and body.collision_layer==0)
 await frames(hz/3);await shot("01-native-blocked-clearance-return-no-loss")
 roof.queue_free();await frames(3);assert(inv._surface("wand",at).is_finite());await drag_wand(at);await frames(hz)
 assert(not inv.physical_carried("wand") and inv._grounded(item) and body.get_rid()==rid and body.global_position.y>=w.stage.height_at(Vector2(body.global_position.x,body.global_position.z),-99.) and body.global_basis.y.dot(Vector3.UP)>.85 and body.get_contact_count()>0)
 await shot("02-native-legal-support")
 await _near_body("wand");motion(aim_at("wand"));tap(KEY_E);await frames(5)
 assert(inv.physical_carried("wand") and body.get_rid()==rid and g.held_mesh==model and ws.modes[ws.hack_wand_token()]==mode,"pickup=%s rid=%s held=%s mode=%s expected=%s"%[inv.physical_carried("wand"),body.get_rid()==rid,g.held_mesh==model,ws.modes[ws.hack_wand_token()],mode])
 await shot("03-native-ordinary-e-same-body")
 print("PASS actual wand low-ceiling reject and original-slot return, clear ground drop, real contact and ordinary E pickup same native body ",hz);quit()
