extends SceneTree
const Meadow=preload("res://meadow.tscn")
var w:Node
var g:Node
var hz:=60
var proof:=""
func _initialize():call_deferred("test")
func frames(n:int):
 for i in n:await physics_frame
 await process_frame
func move_cursor(p:Vector2):
 var e:=InputEventMouseMotion.new();e.position=p;root.push_input(e,true)
func tap(code:Key):
 for press in [true,false]:
  var e:=InputEventKey.new();e.keycode=code;e.physical_keycode=code;e.pressed=press;root.push_input(e,true)
func screenshot(name:String):
 if proof.is_empty() or DisplayServer.get_name()=="headless":return
 await process_frame;await RenderingServer.frame_post_draw;DirAccess.make_dir_recursive_absolute(proof)
 assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_RIDE_PROOF")
 w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2);g=w.gameplay
 assert(bool(g.foxes["MEADOWS_FOX"].get_parameter("rideable")))
 for b in g.foxes.values():b.capture()
 w.player.global_position=w.start_pos+Vector3.UP*.04;w.player.velocity=Vector3.ZERO;w.girl.rotation.y=0.;await frames(hz/3)
 var at:Vector3=w.player.global_position+Vector3.BACK*.58;at.y=w.stage.height_at(Vector2(at.x,at.z),-4.);var fox:RigidBody3D=g.spawn_fox(at,{"size":1.35,"mass":1.6,"behavior_mode":"IDLE","ai_enabled":false})
 assert(is_instance_valid(fox),str(at));await frames(hz/3)
 var rid:=fox.get_rid();var player_rid:RID=w.player.get_rid();var model:Node3D=fox.model;var h:float=w.collider.shape.height
 assert(not bool(fox.get_parameter("rideable")))
 assert(fox.apply_changes({"rideable":false}));move_cursor(w.camera.unproject_position(fox.global_position+Vector3.UP*.45));tap(KEY_R);await frames(5);assert(not g.ride.busy())
 assert(fox.apply_changes({"rideable":true}))
 # Existing elemental effects use their real production states. No attempt
 # may mount an immobile, captured or physically constrained creature.
 assert(fox.begin_earth_encase());tap(KEY_R);await frames(3);assert(not g.ride.busy());fox.end_earth_encase();await frames(3)
 assert(fox.begin_magic_stasis(1.));tap(KEY_R);await frames(3);assert(not g.ride.busy());fox.end_magic_stasis();await frames(4)
 assert(g.flora_spell._root(fox,2.));tap(KEY_R);await frames(3);assert(not g.ride.busy());g.flora_spell.release_body(fox);await frames(3)
 assert(g.water_spell._capture(fox));tap(KEY_R);await frames(3);assert(not g.ride.busy() and fox.has_meta("water_bubble"));g.water_spell._drop(fox.get_instance_id());fox.relocate_local(at);await frames(hz/3)
 fox.held=true;tap(KEY_R);await frames(3);assert(not g.ride.busy());fox.held=false
 # A real wall occupies the route to the saddle but not either standing
 # body. The boarding sweep must reject, not teleport through it.
 var blocked:=StaticBody3D.new();blocked.collision_layer=8;blocked.collision_mask=0;var block_shape:=CollisionShape3D.new();var block_box:=BoxShape3D.new();block_box.size=Vector3(.34,.75,.055);block_shape.shape=block_box;blocked.add_child(block_shape);w.add_child(blocked);blocked.global_position=w.player.global_position+Vector3(0.,.50,.22)
 await frames(3);tap(KEY_R);await frames(3);assert(not g.ride.busy());blocked.queue_free();await frames(3)
 tap(KEY_R);await frames(ceili(hz*.65));assert(g.ride.busy(),str([fox.global_position,w.player.global_position,fox.grounded,g.ride._candidate(fox),g.ride._saddle(fox),g.ride._gap(fox)]))
 assert(fox.get_rid()==rid and fox.model==model and w.player.get_rid()==player_rid and fox.held and fox.mounted and not fox.freeze and is_equal_approx(fox.mass,2.6))
 await screenshot("01-real-ride")
 var start:Vector3=fox.global_position
 Input.action_press("walk_right");await frames(ceili(hz*.65));Input.action_release("walk_right");await frames(ceili(hz*.45))
 assert(fox.global_position.distance_to(start)>.12 and g.ride.busy(),str([start,fox.global_position,w.player.global_position]))
 assert(w.player.global_position.distance_to(g.ride._pose_origin(g.ride._seat(fox,g.ride.saddle_local)))<.12)
 await screenshot("02-moving-real-ride")
 # The old Shift magic and F-hand action cannot steal the physical rider.
 tap(KEY_F);tap(KEY_4);assert(g.ride.busy() and g.active_tool=="wand")
 var before_y:float=fox.global_position.y;tap(KEY_SPACE);await frames(ceili(hz*.20))
 assert(fox.global_position.y>before_y+.06 and g.ride.busy(),str([before_y,fox.global_position.y,g.ride.busy()]))
 await frames(ceili(hz*.75));assert(fox.grounded and g.ride.busy())
 # Four real blockers reject every standing release destination.
 var barriers:Array=[]
 var distance:float=maxf(g.ride.standing_radius*g.ride.RELEASE_RATIO,g.ride.standing_radius+fox.collider.shape.radius+.075)
 var side:Vector3=fox.model.global_basis.x.normalized();var front:Vector3=fox.model.global_basis.z.normalized()
 for axis:Vector3 in [side,-side,front,-front]:
  var wall:=StaticBody3D.new();wall.collision_layer=8;wall.collision_mask=0;var cs:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(.22,.95,.22);cs.shape=box;wall.add_child(cs);w.add_child(wall);wall.global_position=fox.global_position+axis*distance+Vector3.UP*.48;barriers.append(wall)
 await frames(3);tap(KEY_R);await frames(4);assert(g.ride.busy(),"Blocked all release routes, no teleport")
 for wall in barriers:wall.queue_free()
 await frames(3)
 tap(KEY_R);await frames(ceili(hz*.65));assert(not g.ride.busy() and not fox.held and not fox.mounted and fox.get_rid()==rid and w.player.get_rid()==player_rid and is_equal_approx(fox.mass,1.6) and is_equal_approx(w.collider.shape.height,h) and w.player.is_on_floor(),str([w.player.global_position,fox.global_position,g.ride.busy(),w.player.is_on_floor()]))
 await screenshot("03-safe-dismount")
 # Contextual E with the remote still targets the real rideable fox;
 # with the equipped developer wand E now belongs to the author's directional hack. R remains a direct ride gesture.
 g.select_tool("remote");await frames(3)
 var cursor:=Vector2.INF
 for f:float in [.58,.45,.72,.35]:
  var pos:Vector2=w.camera.unproject_position(fox.global_position+Vector3.UP*fox.collider.shape.height*f)
  if g.cursor_ray(pos).get("collider")==fox and not g.hud.is_pointer_over_ui(pos):cursor=pos;break
 assert(cursor.is_finite());move_cursor(cursor);tap(KEY_E);await frames(ceili(hz*.65));assert(g.ride.busy())
 tap(KEY_E);await frames(ceili(hz*.65));assert(not g.ride.busy() and fox.get_rid()==rid and w.player.get_rid()==player_rid)
 print("PASS actual F5 R/E mount, actual elemental/stasis/held/wall gates, two physical RIDs, load, movement, jump and safe dry dismount ",hz);quit()
