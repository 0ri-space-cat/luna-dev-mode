extends "res://qa/hourglass_superposition_3d.gd"
const TEST=[{"speaker":"LUNA","emotion":"smile","text":"Даже когда время меняется, можно немного поговорить."},{"speaker":"LUNA","emotion":"surprised","text":"А что будет дальше?"}]
func ticks(n:int):
 for i in n:await process_frame
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_DIALOGUE_SUPERPOSITION_PROOF")
 if OS.get_environment("LUNA_PROFILE_SHELL")=="1":
  var host:Node=Session.instantiate();host.preferences_path="user://dialogue_superposition_qa_%d.cfg"%hz;DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path));root.add_child(host);current_scene=host;w=host.world
 else:
  w=Meadow.instantiate();root.add_child(w);current_scene=w
 await frames(hz);g=w.gameplay;ui=g.hud;fox=g.foxes.MEADOWS_FOX
 var d:Node=g.dialogue;var t:Node=w.temporal_realm;var clock:RefCounted=g.world_clock
 var hero:RID=w.player.get_rid();var fid:RID=fox.get_rid();var original:Node3D=w.stage
 assert(d.register_lines("qa_superposition",TEST))
 for b in g.foxes.values():b.capture()
 g.select_tool("hourglass");await frames(3);await open_affects(false);await place_roster()
 t.rng.seed=34187;t.realm.rng.seed=1742
 await right_secret();await seconds(.55)
 assert(not clock.affects_luna and clock.superposition_active() and clock.luna_scale()>0. and not t.busy())
 assert(t.subjects.has(fox.entity_id) and t.echoes.has(fox.entity_id))
 var time:float=clock.world_seconds;var day:float=clock.day_minute;var phase:float=t.clock_age
 var j:int=t.subjects[fox.entity_id].jumps;var fpos:Vector3=fox.global_position;var ppos:Vector3=w.player.global_position
 assert(w.player.is_on_floor() and d.begin("qa_superposition") and paused)
 Input.action_press("walk_right");tap(KEY_E);await ticks(6);Input.action_release("walk_right")
 assert(d.view.complete() and d.line_index==0 and not t.busy() and clock.superposition_active())
 assert(clock.world_seconds==time and clock.day_minute==day and t.clock_age==phase and t.subjects[fox.entity_id].jumps==j and fox.global_position==fpos and w.player.global_position==ppos)
 await shot("01-dialogue-superposition-exempt")
 tap(KEY_E);await ticks(2);assert(d.line_index==1)
 tap(KEY_ESCAPE);await frames(4)
 assert(not paused and not d.active() and clock.superposition_active() and clock.world_seconds>time and not t.busy() and fox.get_rid()==fid)
 await rate(1.)
 for b in g.foxes.values():b.capture()
 await open_affects(true);await place_roster()
 await right_secret();assert(clock.affects_luna and clock.superposition_active() and not d.begin("qa_superposition"))
 # The actual authored E route is not repurposed during escape. Native action
 # retains the original right-detent World/White Void law.
 Input.action_press("walk_forward")
 for i in 20:
  if t.escaping():break
  await physics_frame
 Input.action_release("walk_forward")
 assert(t.escaping() and not d.begin("qa_superposition") and not paused)
 tap(KEY_ENTER);assert(not d.active())
 for i in 300:
  if t.realm.active and not t.escaping():break
  await physics_frame
 assert(t.realm.active and t.busy() and w.stage==t.realm and not d.active() and not d.is_processing_input() and not paused)
 await frames(hz/2)
 assert(w.player.is_on_floor() and not d.begin("qa_superposition") and not paused)
 var parked_time:float=clock.world_seconds;var parked_pos:Vector3=fox.global_position
 tap(KEY_E);tap(KEY_ENTER);await frames(3)
 assert(t.realm.active and not d.active() and clock.world_seconds==parked_time and fox.global_position==parked_pos)
 tap(KEY_SPACE);await frames(hz/8);assert(w.player.global_position.y>.12 and t.realm.active)
 await shot("02-dialogue-unavailable-white-void")
 tap(KEY_HOME);await frames(hz/2)
 assert(not t.busy() and w.stage==original and not clock.superposition_active() and clock.scale()==1. and w.player.get_rid()==hero and fox.get_rid()==fid)
 assert(d.is_processing_input() and w.player.is_on_floor() and d.begin("qa_superposition"))
 tap(KEY_ESCAPE);await frames(3)
 assert(not paused and not d.active() and ui.hud.visible and not g.modal())
 await shot("03-normal-dialogue-cancel-resume")
 print("PASS dialogue Superposition exempt pause, exact temporal clock and echoes, affected/escaping/White Void guard, true Home and normal dialogue restore; ",hz);quit()
