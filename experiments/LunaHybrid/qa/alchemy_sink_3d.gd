extends "res://qa/alchemy_glow_3d.gd"
func run():
 hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_SINK_PROOF");shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1";await _fresh()
 assert(Recipes.effects("ALC-R16")==[{"id":"SINK","value":8}])
 w.player.position=Stage.ground_point(Vector2(650,420))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
 var fox:RigidBody3D=g.foxes.MEADOWS_FOX;fox.relocate_local(w.player.global_position+Vector3.RIGHT*1.1);await frames(hz/2)
 var hero_rid:RID=w.player.get_rid();var fox_rid:RID=fox.get_rid();var home:Vector3=w.player.global_position;var floor_y:float=home.y
 var clear_id:String=await brew(["Limbo"]);var clear_slot:int=p.records[clear_id].slot
 var id:String=await brew(["Geo","Hydro"]);await drink(id)
 assert(w.player.has_meta("alchemy_sink_active") and a.sink.active() and w.player.get_rid()==hero_rid and w.player.collision_layer==32 and w.player.collision_mask==0 and w.player.global_position.y<floor_y-.10)
 var sunk:Vector3=w.player.global_position;var mat:ShaderMaterial=w.girl.rig.get_node("body").material_override
 assert("sink_surface" in mat.shader.code and mat.get_shader_parameter("sink_surface")<floor_y+.03)
 Input.action_press("walk_right");Input.action_press("jump");await frames(hz);Input.action_release("walk_right");Input.action_release("jump");assert(w.player.global_position.distance_to(sunk)<.01)
 assert(g.world_history.restore_core.capture(true).is_empty() and not w.lake.travel())
 await shot("01-real-luna-stuck")
 assert(p.select_slot(clear_slot));await drink(clear_id);await frames(5)
 assert(not w.player.has_meta("alchemy_sink_active") and w.player.get_rid()==hero_rid and w.player.is_on_floor() and w.player.collision_layer==2,str([w.player.global_position,w.player.collision_layer]))
 assert("sink_surface" not in mat.shader.code)
 fox.relocate_local(w.player.global_position+Vector3.RIGHT*1.10);await frames(hz/2)
 id=await brew(["Geo","Hydro"]);await throw_to(id,fox)
 assert(fox.has_meta("alchemy_sink_active") and fox.freeze and fox.get_rid()==fox_rid and fox.collision_layer==32)
 var fr:Vector3=fox.global_position;await shot("02-real-fox-stuck")
 # Normal body may occupy the deleted obstacle area; no forced pop-out.
 w.player.global_position=Vector3(fr.x,home.y+.05,fr.z);w.player.velocity=Vector3.ZERO;await frames(3)
 a.sink.clear_body(fox);assert(fox.has_meta("alchemy_sink_active"))
 await shot("03-real-sink-waits-for-clearance")
 Input.action_press("walk_left");await frames(hz);Input.action_release("walk_left");await frames(hz/2)
 assert(not fox.has_meta("alchemy_sink_active") and not fox.freeze and fox.get_rid()==fox_rid and fox.collision_layer==4)
 await shot("04-real-resurfaced")
 fox.relocate_local(w.player.global_position+Vector3.RIGHT*1.10);await frames(hz/2)
 id=await brew(["Geo","Hydro"]);await throw_to(id,fox);assert(fox.has_meta("alchemy_sink_active"))
 id=await brew(["Limbo"]);await throw_to(id,fox);await frames(5)
 assert(not fox.has_meta("alchemy_sink_active") and fox.get_rid()==fox_rid)
 id=await brew(["Geo","Hydro"]);await drink(id)
 assert(g.world_clock.set_pace_scale(8.));var until:float=g.world_clock.world_seconds+10.
 while w.player.has_meta("alchemy_sink_active") and g.world_clock.world_seconds<until:await physics_frame
 assert(g.world_clock.set_pace_scale(1.));await frames(hz/2)
 assert(not a.sink.active() and not w.player.has_meta("alchemy_sink_active") and w.player.get_rid()==hero_rid and w.player.is_on_floor())
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS R16 actual below-floor phase, physical potion target, blocked movement and unsafe resurgence, clear and expiry ",hz," shell=",shell_mode);quit()
