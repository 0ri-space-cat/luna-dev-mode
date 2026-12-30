extends SceneTree
# Real held fire gesture and physical hit; the authored plume remains
# independent of the short projectile and the true swept obstruction.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Effect=preload("res://scripts/meadows/element_vfx.gd")
var w:Node
var host:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(seconds:float):
	for i in ceili(seconds*hz):await physics_frame
	await process_frame
func key(code:Key,down:bool):
	var e:=InputEventKey.new()
	e.keycode=code
	e.physical_keycode=code
	e.pressed=down
	root.push_input(e,true)
func aim(point:Vector2,held:=false):
	var e:=InputEventMouseMotion.new()
	e.position=point
	e.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0
	root.push_input(e,true)
func click(point:Vector2,down:bool):
	var e:=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.position=point
	e.pressed=down
	root.push_input(e,true)
func place(body:Node,p:Vector2):
	body.position=p
	body.motion.reset_on_surface(p,0.)
	body.velocity=Vector2.ZERO
	body._impulse_velocity=Vector2.ZERO
	body.direction=Vector2.ZERO
	body.location_id=w._entity_location(p)
	body._sync_projection()
func screen(point:Vector2)->Vector2:return w.get_viewport().get_canvas_transform()*point
func start(cursor:Vector2):
	aim(cursor)
	key(KEY_SHIFT,true)
	click(cursor,true)
func finish(cursor:Vector2):
	click(cursor,false)
	key(KEY_SHIFT,false)
func wall_at(x:float)->Dictionary:
	var row:Dictionary={"bounds":Rect2(x,435,1,120),"height":250.,"layer":1}
	w._walls.append(row)
	w.invalidate_native_mask_rules()
	return {"row":row,"collider":w._build_wall(row,null,false)}
func remove_wall(entry:Dictionary):
	w._walls.erase(entry.row)
	w.invalidate_native_mask_rules()
	entry.collider.queue_free()
func visible_smoke(c:Node)->Dictionary:
	var seen:Dictionary={}
	for p:Sprite2D in c._fire_smoke_sprites:
		if not p.visible:continue
		assert(c._fire_smoke_active and p.texture.resource_path.contains("wand_fire_channel/smoke-"))
		assert(p.z_index<c._held_art_sprite.z_index and p.material==c._held_art_sprite.material)
		assert(p.modulate.a>.0 and p.modulate.a<=.851 and p.scale.x>0. and is_equal_approx(p.scale.x,p.scale.y))
		assert((p.global_position-c._held_art_clip_point).dot(c._held_art_clip_direction)<=.1)
		seen[p.name]=p.position
	return seen
func check_plume(c:Node)->int:
	var art:Sprite2D=c._held_art_sprite
	assert(c.drawable and art.visible and c.held_art_kind==Effect.Element.FIRE and c.element==Effect.Element.FIRE)
	var slot:int=c.held_art_frame
	assert(slot in [0,1,2,3])
	assert(art.texture.resource_path.ends_with("wand_fire_channel/rounded/fire-%d.webp"%slot))
	assert(art.position.is_equal_approx(c.start))
	assert(Vector2.from_angle(art.rotation).dot(c.lane)>.999)
	var bank:Dictionary=c._held_art_banks[Effect.Element.FIRE]
	assert(art.offset.is_equal_approx(-bank.anchors[slot]))
	var growth:=smoothstep(0.,.13,c._channel_age)
	var front:Vector2=art.position+Vector2.from_angle(art.rotation)*(art.texture.get_width()+art.offset.x)*art.scale.x
	assert(front.distance_to(c.start.lerp(c._held_art_visual_end,growth))<.05)
	var d:Vector2=c._held_art_clip_direction
	assert(absf((c.to_global(c._held_art_visual_end)-c.to_global(c.contact)).dot(d))<.05)
	assert((c.to_global(front)-c.to_global(c.contact)).dot(d)<=.05)
	assert(c.lane.dot(w.fire._channel_visual_axis)>.995 and c.lane.dot(d)>=.349)
	var m:=art.material as ShaderMaterial
	assert(m.get_shader_parameter("wind_clip_point").is_equal_approx(c.to_global(c.contact)))
	assert(m.get_shader_parameter("wind_clip_direction").is_equal_approx(d))
	var extent:float=maxf(-art.offset.y,art.texture.get_height()+art.offset.y)*art.scale.y
	var forward:float=(c.to_global(c.contact)-c.to_global(c.start)).dot(d)
	assert(extent<=minf(46.,forward*.39)*growth+.02 and extent>0.)
	return slot
func snap(name:String):
	var d:=OS.get_environment("LUNA_FIRE_PROOF")
	if d.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(d)
	assert(root.get_texture().get_image().save_png(d.path_join(name+".png"))==OK)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://fire_channel_art_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	var a:Node=w.actor
	var fox:Node=w._fox
	assert(fox.set_parameter("behavior_mode","IDLE") and fox.set_parameter("ai_enabled",false))
	assert(w.hud.activate_tool("wand") and w.magic.select(0))
	var c:Node=w.fire.channel_fx
	assert(c._held_art_banks[Effect.Element.FIRE].cels.size()==4 and w.fire.fx._held_art_banks.is_empty())
	assert(c._fire_smoke_sprites.size()==12 and c._fire_smoke_textures.size()==4 and w.fire.fx._fire_smoke_sprites.is_empty())
	w.cam.position_smoothing_enabled=false
	place(a,Vector2(590,493))
	place(fox,Vector2(795,493))
	await frames(.15)
	var cursor:Vector2=w._hack_pick_rect(fox).get_center()
	w.mana=100.
	var count:int=w.fire.releases
	start(cursor)
	await frames(.38)
	assert(w.fire.channel_active() and w.fire.releases==count+1)
	var seen:Dictionary={}
	for i in ceili(.65*hz):
		await physics_frame
		if c._held_art_sprite.visible:seen[check_plume(c)]=true
	assert(seen.size()==4 and w.mana<94. and fox.thermal_state.get("mode") in ["burn","heat"],str([seen,fox.thermal_state,w.mana]))
	await snap("01-contact")
	var first_smoke:=visible_smoke(c)
	await frames(.13)
	await snap("02-contact-phase")
	var second_smoke:=visible_smoke(c)
	var movers:=0
	var variety:Dictionary={}
	for p:Sprite2D in c._fire_smoke_sprites:
		if p.visible:variety[p.texture.resource_path]=true
		if first_smoke.has(p.name) and second_smoke.has(p.name) and first_smoke[p.name].distance_to(second_smoke[p.name])>1.:movers+=1
	assert(first_smoke.size()>=6 and second_smoke.size()>=6 and movers>=4 and variety.size()==4,str([first_smoke.size(),second_smoke.size(),movers,variety]))
	print("FIRE SOURCE QA ",[c.start,c.contact,c._held_art_visual_end,c._held_art_sprite.scale,c._held_art_sprite.rotation,c.held_art_frame])
	var before:Vector2=c._held_art_clip_direction
	cursor=screen(a.position+Vector2(-180,0))
	aim(cursor,true)
	await frames(.16)
	assert(c._held_art_sprite.visible and c._held_art_clip_direction.dot(before)<-.9)
	check_plume(c)
	await snap("03-left")
	finish(cursor)
	assert(not w.fire.channel_active() and not c._held_art_sprite.visible and c.held_art_frame==-1 and visible_smoke(c).is_empty() and not c._fire_smoke_active)
	# A wall physically protects the fox and clips the artwork.
	await frames(2.4)
	fox.thermal_state={}
	place(a,Vector2(590,493))
	place(fox,Vector2(795,493))
	var blocked:=wall_at(735.5)
	await frames(.1)
	w.mana=100.
	cursor=screen(Vector2(710,493))
	start(cursor)
	await frames(.6)
	assert(w.fire.channel_active() and c.contact.x<=735.51 and c.contact.x>=735.35,str(c.contact))
	assert(c._held_art_sprite.visible)
	check_plume(c)
	assert(not visible_smoke(c).is_empty())
	await snap("04-wall")
	assert(fox.thermal_state.is_empty(),str(fox.thermal_state))
	finish(cursor)
	remove_wall(blocked)
	await frames(2.4)
	# A real blocker behind the tip cannot cause backwards fire.
	var close:=wall_at(607.)
	await frames(.12)
	w.mana=100.
	cursor=screen(a.position+Vector2(145,-120)) # aim at the actual sideward rod, not below the heroine
	start(cursor)
	await frames(.45)
	assert(w.fire.channel_active() and c.contact.x<=607.01 and c.contact.x<c.start.x)
	assert(not c._held_art_sprite.visible and not c.drawable and w.mana<100. and visible_smoke(c).is_empty())
	finish(cursor)
	remove_wall(close)
	await frames(2.4)
	place(a,Vector2(590,493))
	place(fox,Vector2(830,493))
	await frames(.12)
	# Fast ordinary jump and genuine held cast, not a mock angle.
	w.mana=100.
	key(KEY_SPACE,true)
	key(KEY_SPACE,false)
	await frames(.05)
	assert(not a.motion.grounded)
	cursor=screen(Vector2(815,545))
	start(cursor)
	var air_seen:=false
	var air_full:=false
	for i in ceili(.55*hz):
		await physics_frame
		if not a.motion.grounded and c._held_art_sprite.visible:
			check_plume(c)
			air_seen=air_seen or c._held_art_clip_direction.y>.07
			if not air_full and c._held_art_clip_direction.y>.07 and c._channel_age>=.13:
				air_full=true
				await snap("05-air")
	assert(air_seen and air_full)
	finish(cursor)
	await frames(2.4)
	# Short fire uses the original compact projectile bank only.
	place(a,Vector2(590,493))
	await frames(.12)
	w.mana=100.
	cursor=screen(Vector2(800,493))
	start(cursor)
	finish(cursor)
	var short_seen:=false
	for i in ceili(.85*hz):
		await physics_frame
		short_seen=short_seen or w.fire.fx._short_sprite.visible
		assert(not c._held_art_sprite.visible and visible_smoke(c).is_empty())
	assert(short_seen)
	await frames(2.4)
	place(a,Vector2(590,440))
	place(fox,Vector2(445,530))
	await frames(.15)
	w.mana=100.
	cursor=screen(a.position+Vector2(200,-120))
	start(cursor)
	await frames(.43)
	var full:Dictionary={}
	for i in ceili(.42*hz):
		await physics_frame
		if c._held_art_sprite.visible:
			var frame:=check_plume(c)
			if not full.has(frame):
				full[frame]=true
				await snap("06-full-cel-%d"%frame)
	assert(full.size()==4,str(full))
	var near:Vector2=c.start+c.lane*18.
	aim(screen(near),true)
	await frames(.10)
	var near_length:float=c.start.distance_to(c._held_art_visual_end)
	check_plume(c)
	await snap("07-near")
	aim(screen(c.start+c.lane*150.),true)
	await frames(.10)
	assert(absf(c.start.distance_to(c._held_art_visual_end)-near_length)<.5)
	check_plume(c)
	await snap("08-far")
	finish(cursor)
	assert(not c._held_art_sprite.visible and visible_smoke(c).is_empty())
	print("PASS drawn sustained flame and dark independent smoke: four fire cels, four moving smoke cels, actual heat, wall, air, release and short separation ",hz," ",root.size)
	quit()
