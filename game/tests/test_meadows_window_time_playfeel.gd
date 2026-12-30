extends "res://tests/test_meadows_window_inertia.gd"
# The real virtual desktop is an external control. Moving its window
# while STOP is active cannot initiate a physical knockdown in a body
# with no advancing clock, nor leave it unable to reach the Hourglass.
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
var hz:=60
func outer(at:Vector2)->Vector2:
	return s.frame.position+at*s.frame.size/Vector2(s.game_viewport.size)
func aim_local(at:Vector2,held:=false):
	var e:=InputEventMouseMotion.new()
	e.position=outer(at);e.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0
	root.push_input(e,true)
func button_local(at:Vector2,down:bool):
	var e:=InputEventMouseButton.new()
	e.position=outer(at);e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down
	root.push_input(e,true)
func drag_local(a:Vector2,b:Vector2):
	aim_local(a);button_local(a,true);aim_local(b,true);button_local(b,false)
func equip(id:String):
	key(KEY_TAB);await frames(2)
	assert(w.hud.wheel_open,"wheel denied for "+id)
	var slot:int=w.hud.favorites.find(id)
	assert(slot>=0)
	var hub:Vector2=w.hud.wheel_center()
	var at:Vector2=w.hud.screen(hub)+(w.hud.wheel_slot(hub,slot)-hub)*w.hud.compass_scale()
	aim_local(at);button_local(at,true);button_local(at,false)
	await frames(2)
	assert(w.hud.active_tool()==id and not w.hud.wheel_open)
func stop_clock():
	drag_local(w.hud.hourglass_arc_point(.1),w.hud.hourglass_secret_point(-1))
	await frames(3)
	assert(w.world_clock.scale()==0.)
func resume_clock():
	drag_local(w.hud.hourglass_secret_point(-1),w.hud.hourglass_arc_point(1.0))
	await frames(3)
func shake()->Dictionary:
	var p:Vector2=s.title_bar.position+Vector2(220,15)
	var start:Vector2=s.frame.position
	mouse(p,1);await frames(2)
	var max_actor:=0.
	var max_fox:=0.
	var max_window:=0.
	var saw_actor:=false
	var saw_fox:=false
	var steps:=maxi(2,roundi(hz/15.))
	for rep in 5:
		for direction:float in [-1.,1.]:
			for i in steps:
				var previous:float=0. if rep==0 and direction<0. else -direction*72.
				mouse(p+Vector2(lerpf(previous,direction*72.,float(i+1)/steps),0.))
				await frames(1)
				max_actor=maxf(max_actor,w.actor._impulse_velocity.length())
				max_fox=maxf(max_fox,w._fox._impulse_velocity.length())
				max_window=maxf(max_window,start.distance_to(s.frame.position))
				saw_actor=saw_actor or Fall.active(w.actor)
				saw_fox=saw_fox or Fall.active(w._fox)
	mouse(p+Vector2(72,0),2)
	await frames(ceili(.2*hz))
	assert(max_window>45.,"No actual window motion")
	return {"actor":max_actor,"fox":max_fox,"window":max_window,"actor_fall":saw_actor,"fox_fall":saw_fox}
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	Prefs.write_mode("WINDOWED",cfg)
	s=Session.instantiate();s.profile_path=save_path;s.display_path=cfg
	root.add_child(s);current_scene=s;await frames(12);w=s.world
	var actor=w.actor
	var fox=w._fox
	assert(fox.set_parameter("behavior_mode","IDLE") and fox.set_parameter("ai_enabled",false))
	stable(actor,Vector2(650,506));stable(fox,Vector2(515,475))
	actor._sync_projection();fox._sync_projection()
	await frames(8)
	_aim_action(outer(w.luna_screen()),KEY_H)
	await frames(3)
	assert(w._target=="PLAYER_CURSOR" and w.commit_target("PLAYER_CURSOR",{"WINDOW_LIMIT":false}))
	await frames(4)
	assert(s.desktop_unlocked())
	# Leave enough real title-bar travel, same slow drag law as normal QA.
	var p:Vector2=s.title_bar.position+Vector2(220,15)
	mouse(p,1)
	for i in roundi(.8*hz):
		mouse(p-Vector2(42,0)*float(i+1)/roundi(.8*hz));await frames(1)
	mouse(p-Vector2(42,0),2);await frames(ceili(.5*hz))
	assert(not Fall.active(actor) and not Fall.active(fox))
	stable(actor,Vector2(650,506));stable(fox,Vector2(515,475))
	await frames(4)
	w.hud.favorites[6]="hourglass"
	await equip("camera")
	aim_local(w.hud.tool_center());key(KEY_E);await frames(3)
	assert(w.utility_artifacts.camera_locked)
	var anchor:Vector2=w.cam.position
	await equip("hourglass")
	assert(w.world_clock.affects_luna)
	await stop_clock()
	var a_pos:Vector2=actor.position
	var f_pos:Vector2=fox.position
	var a_motion:Dictionary=actor.motion.snapshot()
	var f_motion:Dictionary=fox.motion.snapshot()
	print("window STOP before ",[a_pos,f_pos,w.world_clock.scale()])
	await snap("01-before-shake")
	var result:Dictionary=await shake()
	print("window STOP shake ",result," controls=",actor.accepts_player_input())
	await snap("02-after-shake")
	assert(actor.position==a_pos and fox.position==f_pos and w.cam.position==anchor)
	assert(not result.actor_fall and not result.fox_fall and result.actor==0. and result.fox==0. and actor.accepts_player_input())
	assert(actor.motion.snapshot()==a_motion and fox.motion.snapshot()==f_motion)
	assert(not actor.has_meta("window_balance") and not fox.has_meta("window_balance"))
	assert(w.save_meadow_profile())
	var saved:Dictionary=Profile.make(w)
	assert(not saved.is_empty() and w.restore_meadow_profile(saved))
	actor=w.actor;fox=w._fox
	await frames(4)
	assert(w.world_clock.scale()==0. and actor.accepts_player_input() and not Fall.active(actor) and not Fall.active(fox))
	await resume_clock()
	assert(w.world_clock.scale()==1. and actor.accepts_player_input() and not Fall.active(actor))
	await snap("03-resumed")
	# Preserve the author-approved personal exemption. The same real
	# shake affects the independent Luna only, never the paused fox.
	w.world_clock.affects_luna=false
	await stop_clock()
	f_pos=fox.position;f_motion=fox.motion.snapshot()
	var exempt:Dictionary=await shake()
	print("window STOP personal exemption ",exempt)
	assert(exempt.actor_fall and exempt.actor>75. and not exempt.fox_fall and exempt.fox==0.)
	assert(fox.position==f_pos and fox.motion.snapshot()==f_motion and w.cam.position==anchor)
	await snap("04-exemption")
	await frames(ceili(2.2*hz))
	assert(actor.accepts_player_input() and not Fall.active(actor))
	await resume_clock();assert(w.world_clock.scale()==1.)
	w.world_clock.affects_luna=true
	# Original normal-time physics and recovery still operate for both.
	stable(actor,Vector2(650,506));stable(fox,Vector2(515,475))
	await frames(4)
	var ordinary:Dictionary=await shake()
	print("window normal shake ",ordinary)
	assert(ordinary.actor_fall and ordinary.fox_fall and ordinary.actor>75. and ordinary.fox>100.)
	await snap("05-normal-fall")
	await frames(ceili(2.2*hz))
	assert(actor.accepts_player_input() and not Fall.active(actor) and not Fall.active(fox))
	await snap("06-normal-recovery")
	print("PASS real window/time STOP and personal exemption, save/restore, ordinary knockdown ",hz," ",root.size)
	quit()
