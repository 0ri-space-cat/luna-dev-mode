extends "res://tests/test_meadows_live_contact_audit.gd"
# A held cast must face the newly selected depth, not the last ray, and
# must use the actual registered cel rather than a detached visual wand.
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	proof=OS.get_environment("LUNA_LIVE_CONTACT_QA")
	await open_session()
	assert(w.magic.select(0))
	var a:Node=w.actor
	var fox:Node=w._fox
	var origin:=Vector2(590,493)
	place(a,origin);place(fox,origin+Vector2(135,0))
	await frames(4)
	var cursor:Vector2=w._hack_pick_rect(fox).get_center()
	mouse(cursor);push_key(KEY_SHIFT,true);button(cursor,true)
	await frames(ceili(.43*hz))
	assert(w.fire.channel_active())
	var count:int=w.fire.releases
	for i in [5,4,3,7,0,6,2,1]:
		var bearing:=Vector2.from_angle(PI*float(i)/4.)
		var start:=Vector2(590,400 if i in [1,2] else 493)
		place(a,start);place(fox,start+bearing*135.)
		await frames(1)
		cursor=w._hack_pick_rect(fox).get_center()
		mouse(cursor,true)
		await frames(ceili(.10*hz))
		assert(w.fire.channel_active() and w.fire.releases==count)
		var facing:StringName=w.fire._cast_facing
		var geom:Dictionary=w.moon.cast_aim_geometry(facing,w.fire._cast_visual_slot)
		var local:Vector2=w.get_viewport().get_canvas_transform().affine_inverse()*cursor-a.position
		var intent:Vector2=w.moon.cast_screen_intent(local,bearing)
		var target_axis:Vector2=w.moon.cast_screen_axis(local,geom.tip,intent)
		var dot:float=geom.axis.dot(target_axis)
		print("HELD AIM ",i," ",facing," slot=",w.fire._cast_visual_slot," dot=",dot)
		assert(dot>.55 and w.moon.direction==facing and w.moon.cast_pose_frame==w.fire._cast_visual_slot)
		if i==5:assert(facing==&"north_west" and dot>.90)
		await shot("held-%d"%i)
	button(cursor,false);push_key(KEY_SHIFT,false)
	assert(not w.fire.channel_active() and w.fire.releases==count)
	await close_session()
	print("PASS real held target depth and pose retargeting ",hz)
	quit()
