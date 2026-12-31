extends "res://qa/gravity_reverse_pull_3d.gd"
## Real static elevated support is QA-only. The protagonist moves solely
## by existing CharacterBody motion; no fixture teleports during the hook.
func platform(center:Vector3,size:Vector3,label:String)->StaticBody3D:
	var b:=StaticBody3D.new();b.name=label;b.collision_layer=1;b.collision_mask=0;w.add_child(b)
	var shape:=BoxShape3D.new();shape.size=size;var c:=CollisionShape3D.new();c.shape=shape;b.add_child(c);b.global_position=center
	return b
func test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
	w=Scene.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
	g=w.gameplay;fox=g.foxes["MEADOWS_FOX"]
	for b in g.foxes.values():
		b.record.set_parameter("ai_enabled",false);b.capture()
	w.player.position=Stage.ground_point(Vector2(640.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/2)
	var origin:Vector3=w.player.global_position
	var center:Vector3=origin+Vector3.RIGHT*1.55;center.y=.0
	var top:=center+Vector3.UP*.79
	var solid:=platform(center+Vector3.UP*.395,Vector3(1.48,.79,1.35),"QA_RealUpperAnchor")
	await frames(2)
	assert(fox.release_at(top) and fox.apply_changes({"mass":6.}));await frames(hz)
	assert(fox.grounded and w.player.is_on_floor())
	tap(KEY_5);await frames(2);var screen:=point_fox();assert(screen.is_finite())
	var rid:RID=fox.get_rid();var anchor:Vector3=fox.global_position;var plan:Dictionary=g._upper_plan(fox)
	assert(not plan.is_empty() and not g._reverse_anchor(fox),str([anchor,origin,g._anchor_support(fox),g._pull_body_allowed(fox),plan]))
	motion(screen);button(screen,true);assert(g.pull_held and g.pull_reverse and not g._upper_pull.is_empty())
	var max_y:float=origin.y;var prev:Vector3=w.player.global_position;var peak_step:=0.;var landed:=false
	for i in hz*4:
		await physics_frame
		var now:Vector3=w.player.global_position;max_y=maxf(max_y,now.y);peak_step=maxf(peak_step,prev.distance_to(now));prev=now
		if not g.pull_held:
			landed=w.player.is_on_floor() and absf(w.player.global_position.y-plan.goal.y)<.09
			break
	assert(landed and max_y>plan.goal.y and peak_step<.18 and fox.global_position.distance_to(anchor)<.10 and fox.get_rid()==rid,str([landed,max_y,peak_step,w.player.global_position,plan.goal,fox.global_position,g.pull_held]))
	button(screen,false);await frames(2)
	# Reset only the test player after completed run. Ceiling denies
	# the planned collision sweep, not the physical support.
	w.player.position=origin;w.player.velocity=Vector3.ZERO;await frames(hz/2)
	var roof:=platform(origin+Vector3.UP*(w.collider.shape.height+.15),Vector3(.55,.15,.55),"QA_BlockClimb")
	await frames(2)
	assert(g._upper_plan(fox).is_empty());g.start_pull(fox);assert(not g.pull_held)
	roof.free();await frames(2)
	# Release during climb: no hidden tether, no warp, falls under gravity.
	screen=point_fox();assert(screen.is_finite());motion(screen);button(screen,true);assert(g.pull_held)
	await frames(ceili(hz*.18));button(screen,false);await frames(2)
	assert(not g.pull_held and g._upper_pull.is_empty())
	await frames(hz)
	assert(w.player.is_on_floor() and absf(w.player.global_position.y-origin.y)<.10)
	# Existing anchor lost during Q-latched flight: actual supported state
	# disappears, tether must cease before later motion.
	screen=point_fox();assert(screen.is_finite());motion(screen);tap(KEY_Q);assert(g.pull_held and g._pull_latched)
	await frames(ceili(hz*.16))
	solid.free();await frames(4);assert(not g.pull_held and g._upper_pull.is_empty())
	await frames(hz);assert(w.player.is_on_floor() and absf(w.player.global_position.y-origin.y)<.10)
	fox.capture();await frames(3)
	# Invalid higher or narrow support is not faked by decorative geometry.
	var tiny:=platform(center+Vector3.UP*.395,Vector3(.66,.79,.66),"QA_TooNarrowForLuna")
	assert(fox.release_at(top));await frames(hz)
	assert(fox.grounded and g._upper_plan(fox).is_empty());g.start_pull(fox);assert(not g.pull_held)
	tiny.free();fox.capture();await frames(2)
	var high:=platform(center+Vector3.UP*.60,Vector3(1.48,1.20,1.35),"QA_AboveF6HeightLimit")
	assert(fox.release_at(center+Vector3.UP*1.20));await frames(hz)
	assert(fox.grounded and g._upper_plan(fox).is_empty());g.start_pull(fox);assert(not g.pull_held)
	high.free()
	print("PASS real elevated reverse pull on same static support, swept rise/translation/landing, no teleport, unchanged anchor RID, ceiling/narrow refusal and midair release ",hz);quit()
