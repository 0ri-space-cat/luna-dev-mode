extends SceneTree
# Real held spell input in the normal scene, not a visual-only fixture.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Ray=preload("res://scripts/meadows/meadow_element_module.gd")
var w:Node
var host:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func key(code:Key,down:bool):
	var e:=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=down
	w.get_viewport().push_input(e,true)
func screen(p:Vector2)->Vector2:return w.get_viewport().get_canvas_transform()*p
func aim(p:Vector2,held:=false):
	var e:=InputEventMouseMotion.new()
	e.position=screen(p)
	e.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0
	w.get_viewport().push_input(e,true)
func mouse(p:Vector2,down:bool):
	var e:=InputEventMouseButton.new()
	e.position=screen(p)
	e.button_index=MOUSE_BUTTON_LEFT
	e.pressed=down
	w.get_viewport().push_input(e,true)
func place(b:Node,p:Vector2):
	b.position=p
	b.motion.reset_on_surface(p,0.)
	b.velocity=Vector2.ZERO
	b._impulse_velocity=Vector2.ZERO
	b._sync_projection()
func open_session(spell:int):
	host=Session.instantiate()
	host.profile_path="user://directional_range_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(9)
	w=host.world
	w.cam.position_smoothing_enabled=false
	assert(w.hud.activate_tool("wand") and w.magic.select(spell))
	assert(w._fox.set_parameter("behavior_mode","IDLE") and w._fox.set_parameter("ai_enabled",false))
	place(w.actor,Vector2(590,440))
	place(w._fox,Vector2(445,530))
	await frames(4)
func end_of_painted_ray(c:Node,spell:int)->Vector2:
	if spell==3:return c._wind_visual_end
	if spell==1:return c._ice_storm_visual_end
	return c._held_art_visual_end
func projected_range()->float:
	var f:Node=w.fire
	return f.channel_fx._held_straight_endpoint(f.channel_fx.start,Ray.project(f._channel_ray_destination),Ray.project(f._channel_ray_origin),f._channel_visual_axis).distance_to(f.channel_fx.start)
func check_straight(spell:int):
	var f:Node=w.fire
	var c:Node=f.channel_fx
	var end:=end_of_painted_ray(c,spell)
	if end.is_finite():
		var axis:Vector2=(end-c.start).normalized()
		assert(axis.dot(f._channel_visual_axis)>.995,"straight artwork must share intended projected axis")
		var physical:Vector2=Ray.project(f._channel_ray_origin).direction_to(c.contact)
		assert(absf((end-c.contact).dot(physical))<.10,"physical clip plane and visible stop agree")
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	for spell in 4:
		await open_session(spell)
		var a:Node=w.actor
		var point:Vector2=a.position+Vector2(200,-120)
		aim(point)
		key(KEY_SHIFT,true)
		mouse(point,true)
		await frames(ceili(.43*hz))
		assert(w.fire.channel_active())
		var muzzle:Vector2=w.fire.channel_fx.start
		var near:=muzzle+Vector2(18,0)
		aim(near,true)
		await frames(ceili(.12*hz))
		var near_len:=projected_range()
		var near_axis:Vector2=w.fire._channel_visual_axis
		check_straight(spell)
		var far:Vector2=w.fire.channel_fx.start+near_axis*140.
		aim(far,true)
		await frames(ceili(.12*hz))
		var far_len:=projected_range()
		check_straight(spell)
		assert(absf(near_len-w.fire.CHANNEL_REACH)<.5 and absf(far_len-w.fire.CHANNEL_REACH)<.5,str([spell,near_len,far_len]))
		# This reproduces the reported pointer below Luna, with the
		# old SW pose whose drawn rod pointed almost straight left.
		var down:Vector2=a.position+Vector2(-40,52)
		aim(down,true)
		await frames(ceili(.12*hz))
		var facing:StringName=w.fire._cast_facing
		var rod:Vector2=w.moon.cast_aim_geometry(facing,w.fire._cast_visual_slot).axis
		var aim_axis:Vector2=w.fire._channel_visual_axis
		print("CHANNEL AIM ",spell," near/far ",near_len,"/",far_len," downward ",facing," rod alignment ",rod.dot(aim_axis)," ray ",aim_axis)
		assert(rod.dot(aim_axis)>.85 and aim_axis.y>.50,"downward magic should use downward-facing drawing")
		check_straight(spell)
		mouse(down,false)
		key(KEY_SHIFT,false)
		assert(not w.fire.channel_active())
		host.queue_free()
		await process_frame
		await process_frame
		await open_session(spell)
		a=w.actor
		key(KEY_SPACE,true)
		key(KEY_SPACE,false)
		await frames(roundi(.08*hz))
		point=a.position+Vector2(200,-120-a.motion.elevation)
		aim(point)
		key(KEY_SHIFT,true)
		mouse(point,true)
		await frames(ceili(.21*hz))
		assert(not a.motion.grounded and w.fire.channel_active())
		muzzle=w.fire.channel_fx.start
		near=muzzle+Vector2(20,0)
		aim(near,true)
		await frames(2)
		near_len=projected_range()
		near_axis=w.fire._channel_visual_axis
		far=w.fire.channel_fx.start+near_axis*140.
		aim(far,true)
		await frames(2)
		far_len=projected_range()
		assert(not a.motion.grounded and absf(near_len-w.fire.CHANNEL_REACH)<.5 and absf(far_len-w.fire.CHANNEL_REACH)<.5,str([spell,"air",near_len,far_len]))
		print("AIR CHANNEL AIM ",spell," near/far ",near_len,"/",far_len)
		mouse(far,false)
		key(KEY_SHIFT,false)
		host.queue_free()
		await process_frame
		await process_frame
	print("PASS fixed designed projected reach and direction for all 4 spells ",hz," ",root.size)
	quit()
