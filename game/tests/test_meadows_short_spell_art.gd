extends SceneTree
# Authored short spell cel follows the actual physical projectile. Long
# spells and creature abilities retain their independent presentation.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
var w:Node
var host:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func key(code:Key,down:bool):
	var event:=InputEventKey.new()
	event.keycode=code
	event.physical_keycode=code
	event.pressed=down
	w.get_viewport().push_input(event,true)
func aim(p:Vector2):
	var event:=InputEventMouseMotion.new()
	event.position=p
	w.get_viewport().push_input(event,true)
func button(p:Vector2,down:bool):
	var event:=InputEventMouseButton.new()
	event.button_index=MOUSE_BUTTON_LEFT
	event.position=p
	event.pressed=down
	w.get_viewport().push_input(event,true)
func place(body:Node,p:Vector2):
	body.position=p
	body.motion.reset_on_surface(p,0.)
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body._sync_projection()
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://short_spell_art_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(12)
	w=host.world
	w.cam.position_smoothing_enabled=false
	assert(w._fox.set_parameter("behavior_mode","IDLE"))
	var names:=["fire","ice","bolt"]
	for slot in [0,1,2]:
		assert(w.magic.select(slot))
		w.mana=100.
		place(w.actor,Vector2(590,493))
		place(w._fox,Vector2(805,493))
		await frames(3)
		var cursor:Vector2=w._hack_pick_rect(w._fox).get_center()
		aim(cursor)
		var count:int=w.fire.releases
		key(KEY_SHIFT,true)
		button(cursor,true)
		button(cursor,false)
		key(KEY_SHIFT,false)
		var visible_frames:=0
		var art:Sprite2D=w.fire.fx._short_sprite
		for i in ceili(.85*hz):
			await physics_frame
			if not art.visible:continue
			assert(w.fire.releases==count+1 and is_instance_valid(w.fire.shot))
			assert(w.fire.fx.short_frame in [0,1,2])
			assert(art.texture.resource_path.contains(names[slot]+"-"))
			assert(art.position.is_equal_approx(w.fire.fx.start),"art tip follows real presented head")
			assert(art.scale.x>0.0 and art.scale.is_equal_approx(Vector2.ONE*art.scale.x))
			assert(-art.offset.x*art.scale.x<=w.fire.fx._live_reach+.01,"tail extends past muzzle")
			assert(Vector2.from_angle(art.rotation).dot(w.fire.fx.lane)>.999)
			visible_frames+=1
		assert(visible_frames>0,str([slot,visible_frames,w.fire.terminal]))
		assert(not art.visible and not w.fire.channel_active() and w.fire.releases==count+1)
		await frames(hz*2)
	assert(w.magic.select(0))
	w.mana=100.
	var cursor:Vector2=w.get_viewport().get_canvas_transform()*Vector2(790,480)
	aim(cursor)
	key(KEY_SHIFT,true)
	button(cursor,true)
	await frames(ceili(.43*hz))
	assert(w.fire.channel_active() and w.fire.channel_fx.drawable and not w.fire.fx._short_sprite.visible)
	button(cursor,false)
	key(KEY_SHIFT,false)
	assert(not w.fire.channel_active())
	print("PASS short authored fire, ice, electricity: physical flight head, scale, separate channel and impact ",hz)
	quit()
