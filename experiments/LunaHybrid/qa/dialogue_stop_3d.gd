extends "res://qa/hourglass_stop_3d.gd"
const Dialogue=preload("res://mechanics/dialogue_runtime_3d.gd")
const TEST=[{"speaker":"LUNA","emotion":"smile","text":"Даже если время замерло, я могу остановиться и подумать."},{"speaker":"LUNA","emotion":"surprised","text":"Что это было?"}]
func ticks(n:int):
 for i in n:await process_frame
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_DIALOGUE_STOP_PROOF")
 if OS.get_environment("LUNA_PROFILE_SHELL")=="1":
  var host:Node=Session.instantiate();host.preferences_path="user://dialogue_stop_qa_%d.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;w=host.world
 else:
  w=Meadow.instantiate();root.add_child(w);current_scene=w
 await frames(hz);g=w.gameplay;ui=g.hud;fox=g.foxes.MEADOWS_FOX
 var dialogue:Node=g.dialogue
 assert(dialogue.register_lines("qa_stop",TEST))
 for b in g.foxes.values():b.capture()
 await put_fox_at(Stage.ground_point(Vector2(725,455)));await frames(hz)
 g.select_tool("hourglass");await frames(3);await rate(1.)
 # A positive-rate real dialogue pauses the physical simulation and clock,
 # and attempts at the Hourglass are still consumed by the dialogue.
 var at:Vector3=fox.global_position;var own:RID=fox.get_rid();var normal:Vector2=ui.hud.hourglass_arc_point(8.)
 assert(dialogue.begin("qa_stop"));var time:float=g.world_clock.world_seconds
 click(normal);await ticks(4)
 assert(paused and dialogue.active() and g.world_clock.scale()==1. and g.world_clock.world_seconds==time and fox.global_position==at)
 tap(KEY_ESCAPE);await frames(4);assert(not paused and not dialogue.active() and g.world_clock.scale()==1. and ui.hud.visible and fox.get_rid()==own)
 # A physically frozen Luna cannot initiate a fresh encounter.
 await stop_input();assert(g.world_clock.affects_luna and g.world_clock.luna_scale()==0.)
 assert(not dialogue.begin("qa_stop") and not paused)
 var stopped_at:Vector3=fox.global_position;var frozen_time:float=g.world_clock.world_seconds
 await frames(4);assert(fox.global_position==stopped_at and g.world_clock.world_seconds==frozen_time)
 await rate(1.);await open_affects(false);await stop_input()
 # Exempt Luna may engage; dialog pause is distinct from the existing STOP
 # lease. It neither resets nor releases STOP body momentum or calendar.
 assert(g.world_clock.luna_scale()>0. and g.world_clock.simulation_scale()==0. and fox.freeze)
 stopped_at=fox.global_position;frozen_time=g.world_clock.world_seconds
 assert(dialogue.begin("qa_stop") and paused)
 var p:Vector3=w.player.global_position
 tap(KEY_SPACE);await ticks(3);assert(dialogue.view.complete() and w.player.global_position==p)
 await shot("01-dialogue-in-exempt-stop")
 tap(KEY_E);await ticks(3);assert(dialogue.line_index==1)
 tap(KEY_ESCAPE);await frames(3)
 assert(not paused and not dialogue.active() and g.world_clock.scale()==0. and g.world_clock.world_seconds==frozen_time and fox.global_position==stopped_at and fox.freeze and fox.get_rid()==own)
 await shot("02-dialogue-closed-still-stop")
 await rate(1.);assert(g.world_clock.scale()==1. and not fox.freeze and fox.get_rid()==own)
 tap(KEY_SPACE);await frames(hz/4);assert(w.player.global_position.y>p.y+.03)
 print("PASS dialogue/STOP separate pause ownership, frozen Luna rejection, exempt Luna dialogue and retained exact STOP/RID, ordinary resume ",hz);quit()
