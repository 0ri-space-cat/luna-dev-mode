extends "res://qa/alchemy_glow_3d.gd"
func _move_fixture(point:Vector3):
 w.player.global_position=point+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
func _absent_elapsed(f:Node):
 var steps_limit:=19000
 while f.active() and steps_limit>0:
  steps_limit-=1;await physics_frame
 await process_frame
 assert(steps_limit>0,"forward never stopped")
func run():
 hz=60 if OS.get_environment("LUNA_MODULE_FPS")=="60" else 30;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_FORWARD_PROOF");shell_mode=OS.get_environment("LUNA_PROFILE_SHELL")=="1";await _fresh()
 var f:Node=g.time_forward
 assert(not f.begin())
 await _move_fixture(Stage.ground_point(Vector2(640,455)))
 g.select_tool("time-button");await frames(hz/2);await _quiet()
 var player:CharacterBody3D=w.player;var hero_rid:RID=player.get_rid();var model:Node3D=w.girl;var tool:RigidBody3D=g.inventory.records["time-button"].body
 var speed:float=g.luna_speed;var mass:float=g.luna_effective_mass();var old_scale:float=Engine.time_scale;var old_ticks:int=Engine.physics_ticks_per_second;var old_steps:int=Engine.max_physics_steps_per_frame
 var fox:RigidBody3D=g.foxes.MEADOWS_FOX;var frid:RID=fox.get_rid()
 # The actual temporary potion ticks during a real absence.
 var id:String=await brew(["Lumo"]);await drink(id);g.select_tool("time-button");await frames(hz/2);await _quiet()
 var before:Vector3=player.global_position;var day:float=g.world_clock.day_minute;var start:float=g.world_clock.world_seconds
 await shot("01-real-forward-before")
 assert(f.begin(),"begin refused");assert(g.world_clock.absence_factor()>1 and Engine.physics_ticks_per_second>old_ticks and Engine.time_scale>old_scale and not f.begin())
 assert(g.world_history.restore_core.capture(true).is_empty())
 # Ordinary input events and attempted tool changes do not replace the session.
 tap(KEY_E);tap(KEY_SPACE);tap(KEY_TAB);g.select_tool("wand");assert(g.active_tool=="time-button")
 await shot("02-real-forward-covered")
 await _absent_elapsed(f)
 assert(f.result=="COMPLETED" and absf(f.elapsed_world-60.)<=.035 and absf(f.max_delta-1./hz)<.005,str([f.result,f.elapsed_world,f.steps,f.max_delta,Engine.time_scale]))
 assert(absf(f.end_seconds-start-60.)<.035 and absf(f.end_minute-day-60.)<.035 and f.walked_distance>3. and f.hopped,str([f.walked_distance,f.hopped,f.end_seconds-start,f.end_minute-day]))
 assert(Engine.time_scale==old_scale and Engine.physics_ticks_per_second==old_ticks and Engine.max_physics_steps_per_frame==old_steps)
 assert(w.player==player and player.get_rid()==hero_rid and w.girl==model and g.inventory.records["time-button"].body==tool and g.luna_speed==speed and g.luna_effective_mass()==mass and fox.get_rid()==frid)
 assert(not player.has_meta("alchemy_glow_active") and not g.world_clock.absence_active())
 await shot("03-real-forward-return")
 # The authored public Meadows/Lake gate is actually approached and
 # traversed, never replaced with an instant regional jump.
 if w.lake.inside:
  await _move_fixture(w.lake.gate_point());assert(w.lake.travel());await frames(hz/2)
 var near:Vector3=Stage.ground_point(Vector2(1100,345))
 await _move_fixture(near);await _quiet();var reset:int=w.reset_count
 g.world_clock.affects_luna=false
 assert(g.world_clock.set_pace_scale(2.));await frames(hz/2);var pace_ticks:int=Engine.physics_ticks_per_second
 assert(f.begin());await _absent_elapsed(f)
 assert(f.result=="COMPLETED" and f.gates_crossed==1 and w.lake.inside and w.reset_count==reset+1 and w.player.get_rid()==hero_rid,str([f.result,f.gates_crossed,w.lake.inside,w.reset_count-reset,player.global_position,f.walked_distance]))
 assert(g.world_clock.scale()==2. and not g.world_clock.affects_luna and Engine.time_scale==old_scale and Engine.physics_ticks_per_second==pace_ticks)
 await shot("04-real-forward-lake-return")
 # Interruption restores the clock lease, retains already simulated time.
 await _quiet()
 assert(f.begin());await frames(10);var spent:float=f.elapsed_world;assert(spent>0. and spent<60.)
 paused=true;await create_timer(.2,true,false,true).timeout;assert(not f.active() and f.result=="INTERRUPTED" and Engine.time_scale==old_scale and g.world_clock.scale()==2.);paused=false
 assert(w.player.get_rid()==hero_rid and not g.world_clock.absence_active())
 var isolated_clock=preload("res://mechanics/world_clock_3d.gd").new();isolated_clock.install(false);assert(not isolated_clock.begin_absence(60.));isolated_clock.dispose()
 if hz==60:
  assert(g.world_clock.set_pace_scale(.1));await frames(3);assert(not f.begin() and not g.world_clock.absence_active() and Engine.time_scale==old_scale);g.world_clock.set_pace_scale(1.)
 if shell_mode:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS actual FORWARD 60+60 world seconds, native same-body walk/hop/public gate, independent timer, input lock, solver restored and interruption ",hz," shell=",shell_mode);quit()
