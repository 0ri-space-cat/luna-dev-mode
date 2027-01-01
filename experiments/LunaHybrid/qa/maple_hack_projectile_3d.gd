extends "res://qa/hidden_hack_3d.gd"
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_MAPLE_HACK_PROOF")
 w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2);g=w.gameplay;fx=g.hidden_hack;ui=g.hud
 # The existing hidden-HACK QA fixture controls only physical spell
 # authority; the actual cast, trajectory, contact and editor remain real.
 fx.add_child(p);fx.profile_fixture=p;p.enabled=true;p.developer=true;g.spell=11
 var tree:Node3D=w.maples.MEADOWS_MAPLE_ROUND;var rid:RID=tree.get_rid()
 w.player.position=tree.global_position+Vector3(2.4,.10,.50);w.player.velocity=Vector3.ZERO;await frames(hz/2)
 w.girl.rotation.y=atan2(tree.global_position.x-w.player.global_position.x,tree.global_position.z-w.player.global_position.z)
 var aim:Vector2=w.camera.unproject_position(tree.global_position+Vector3.UP*2.0)
 assert(g.hack_scene_ray(aim).get("collider")==tree and not g.ordinary_hack_reachable(tree))
 await cast(aim);assert(await launch_wait());await finish_wait()
 assert(fx.last_receiver==tree.entity_id and ui.editor.visible and ui.editor.id==tree.entity_id and fx.lease_valid(tree),str([fx.last_receiver,ui.editor.id,fx.aim,fx.heading]))
 await shot("01-real-travelling-hack-crown-editor")
 g.apply_hack(tree.entity_id,{"color":.31});await frames(3);assert(not ui.editor.visible and tree.hue==.31 and tree.get_rid()==rid)
 print("PASS actual travelling HACK projectile contacts distant authored maple crown and grants only its field editor ",hz);quit()
