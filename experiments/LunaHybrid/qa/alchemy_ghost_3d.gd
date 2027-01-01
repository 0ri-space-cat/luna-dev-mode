extends "res://qa/alchemy_glow_3d.gd"
func _walk(action:String,seconds:float):
 Input.action_press(action);await frames(ceili(hz*seconds));Input.action_release(action);await frames(2)
func run():
 hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_GHOST_PROOF");shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1";await _fresh()
 assert(Recipes.effects("ALC-R29")==[{"id":"GHOST","value":12}] and Recipes.effects("ALC-R39")==[{"id":"GHOST","value":32}])
 w.player.position=Stage.ground_point(Vector2(650,420))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 var origin:Vector3=w.player.global_position;var rid:RID=w.player.get_rid();var fox:RigidBody3D=g.foxes.MEADOWS_FOX;var frid:RID=fox.get_rid()
 fox.relocate_local(origin+Vector3.RIGHT*.90);await frames(hz/2)
 var mat:ShaderMaterial=w.girl.rig.get_node("body").material_override;var orig:Shader=mat.shader
 var id:String=await brew(["Eterna","Mori"]);await drink(id);await frames(hz)
 assert(w.player.has_meta("alchemy_ghost_active") and a.ghost.active() and w.player.get_collision_exceptions().has(fox) and fox.get_collision_exceptions().has(w.player) and mat.shader!=orig and "ALPHA=.46" in mat.shader.code)
 assert(w.player.get_rid()==rid and fox.get_rid()==frid and g.world_history.restore_core.capture().is_empty() and not fox.pursuit._attack_target())
 await shot("01-real-ghost-luna")
 # Actually move through the living fox instead of just inspecting collision flags.
 await _walk("walk_right",1.20)
 assert(w.player.global_position.x>fox.global_position.x+.20,str([w.player.global_position,fox.global_position]))
 var wall:=StaticBody3D.new();wall.collision_layer=8;w.add_child(wall)
 var col:=CollisionShape3D.new();var sh:=BoxShape3D.new();sh.size=Vector3(.12,1.8,1.5);col.shape=sh;wall.add_child(col);wall.global_position=w.player.global_position+Vector3.RIGHT*.38+Vector3.UP*.8
 var before:float=w.player.global_position.x;await _walk("walk_right",.75)
 assert(w.player.global_position.x<before+.36 and not w.player.get_collision_exceptions().has(wall))
 # Author-flagged wall fixture, not a fictional wall added to the level.
 wall.set_meta("ghost_permeable",true);wall.add_to_group("ghost_permeable");await frames(3)
 assert(w.player.get_collision_exceptions().has(wall))
 var wall_x:float=wall.global_position.x
 await _walk("walk_right",.75);assert(w.player.global_position.x>wall_x+.12)
 wall.free()
 # Real overlapping bodies cannot resolidify on a Clear or duration end.
 w.player.global_position=fox.global_position;w.player.velocity=Vector3.ZERO;await frames(3)
 a.ghost.clear_body(w.player)
 assert(w.player.has_meta("alchemy_ghost_active") and not w.player.has_meta("alchemy_ghost_flight") and w.player.get_collision_exceptions().has(fox))
 await shot("02-real-ghost-safe-overlap")
 await _walk("walk_left",1.0);await frames(hz/2)
 assert(not w.player.has_meta("alchemy_ghost_active") and not w.player.get_collision_exceptions().has(fox) and not fox.get_collision_exceptions().has(w.player) and mat.shader==orig and w.player.get_rid()==rid)
 # Long formula targets real fox; ground and visual body remain authentic.
 fox.relocate_local(w.player.global_position+Vector3.RIGHT*1.10);await frames(hz/2)
 id=await brew(["Eterna","Mori","Tempo"]);await throw_to(id,fox)
 assert(fox.has_meta("alchemy_ghost_active") and float(a.ghost.rows[fox.get_instance_id()].remaining)>30. and fox.get_rid()==frid and not fox.begin_magic_stasis(2.))
 await shot("03-real-ghost-fox")
 id=await brew(["Limbo"]);await throw_to(id,fox);await frames(hz/2)
 assert(not fox.has_meta("alchemy_ghost_active") and not a.ghost.active() and a.ghost.pairs.is_empty() and fox.get_rid()==frid)
 id=await brew(["Eterna","Mori"]);await throw_to(id,fox)
 assert(fox.has_meta("alchemy_ghost_active"))
 assert(g.world_clock.set_pace_scale(8.));var until:float=g.world_clock.world_seconds+13.
 while fox.has_meta("alchemy_ghost_active") and g.world_clock.world_seconds<until:await physics_frame
 assert(g.world_clock.set_pace_scale(1.));await frames(hz/2)
 assert(not fox.has_meta("alchemy_ghost_active") and not a.ghost.active() and a.ghost.pairs.is_empty() and fox.get_rid()==frid)
 await shot("04-real-ghost-expired")
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS R29/R39 real ghost bodies, collision exceptions, protected walls, safe re-solidification, same material and identities ",hz," shell=",shell_mode);quit()
