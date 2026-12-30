extends SceneTree
# The held electrical arc registers both painted endpoints; no visual
# frame moves the actual collision or the established electricity law.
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
func check_arc(c:Node)->int:
	var art:Sprite2D=c._held_art_sprite
	assert(c.drawable and art.visible and c.held_art_kind==Effect.Element.BOLT and c.element==Effect.Element.BOLT)
	var slot:int=c.held_art_frame
	assert(slot in [0,1,2,3])
	assert(art.texture.resource_path.ends_with("wand_bolt_channel/bolt-%d.webp"%slot))
	assert(art.position.is_equal_approx(c.start))
	var bank:Dictionary=c._held_art_banks[Effect.Element.BOLT]
	var anchor:Vector2=bank.anchors[slot]
	var end:Vector2=bank.ends[slot]
	assert(art.offset.is_equal_approx(-anchor))
	var growth:=smoothstep(0.,.13,c._channel_age)
	var tip:Vector2=art.transform*(end-anchor)
	assert(tip.distance_to(c.start.lerp(c._held_art_visual_end,growth))<.05,str([slot,tip,c._held_art_visual_end]))
	var d:Vector2=c._held_art_clip_direction
	assert(absf((c.to_global(c._held_art_visual_end)-c.to_global(c.contact)).dot(d))<.05)
	assert((c.to_global(tip)-c.to_global(c.contact)).dot(d)<=.05)
	assert(c.lane.dot(w.fire._channel_visual_axis)>.995 and c.lane.dot(d)>=.349)
	var mat:=art.material as ShaderMaterial
	assert(mat.get_shader_parameter("wind_clip_point").is_equal_approx(c.to_global(c.contact)))
	assert(mat.get_shader_parameter("wind_clip_direction").is_equal_approx(d))
	assert(not c._fire_smoke_active)
	for smoke:Sprite2D in c._fire_smoke_sprites:assert(not smoke.visible)
	assert(art.scale.x>0. and art.scale.y>0.)
	return slot
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://bolt_channel_art_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	var a:Node=w.actor
	var fox:Node=w._fox
	assert(fox.set_parameter("behavior_mode","IDLE") and fox.set_parameter("ai_enabled",false))
	assert(w.hud.activate_tool("wand") and w.magic.select(2))
	var c:Node=w.fire.channel_fx
	assert(c._held_art_banks[Effect.Element.BOLT].cels.size()==4 and w.fire.fx._held_art_banks.is_empty())
	w.cam.position_smoothing_enabled=false
	place(a,Vector2(590,493))
	place(fox,Vector2(795,493))
	await frames(.15)
	var cursor:Vector2=w._hack_pick_rect(fox).get_center()
	w.mana=100.
	var count:int=w.fire.releases
	var hp:int=fox.get_parameter("health")
	start(cursor)
	await frames(.35)
	assert(w.fire.channel_active() and w.fire.releases==count+1)
	var seen:Dictionary={}
	for i in ceili(.57*hz):
		await physics_frame
		if c._held_art_sprite.visible:seen[check_arc(c)]=true
	assert(seen.size()==4 and w.mana<94. and fox.get_parameter("health")<hp,str([seen,fox.get_parameter("health"),hp,w.mana]))
	print("BOLT SOURCE QA ",[c.start,c.contact,c._held_art_visual_end,c._held_art_sprite.scale,c._held_art_sprite.rotation,c.held_art_frame])
	var before:Vector2=c._held_art_clip_direction
	cursor=screen(a.position+Vector2(-180,0))
	aim(cursor,true)
	await frames(.16)
	assert(c._held_art_sprite.visible and c._held_art_clip_direction.dot(before)<-.9)
	check_arc(c)
	finish(cursor)
	assert(not w.fire.channel_active() and not c._held_art_sprite.visible and c.held_art_frame==-1)
	await frames(2.4)
	# Reset only the actual electrical charge; a true wall protects fox.
	fox.electric_charge={}
	place(a,Vector2(590,493))
	place(fox,Vector2(795,493))
	var blocked:=wall_at(735.5)
	await frames(.1)
	hp=fox.get_parameter("health")
	w.mana=100.
	cursor=screen(Vector2(710,493))
	start(cursor)
	await frames(.6)
	assert(w.fire.channel_active() and c.contact.x<=735.51 and c.contact.x>=735.35,str(c.contact))
	assert(c._held_art_sprite.visible)
	check_arc(c)
	assert(fox.electric_charge.is_empty() and fox.get_parameter("health")==hp)
	finish(cursor)
	remove_wall(blocked)
	await frames(2.4)
	var close:=wall_at(607.)
	await frames(.12)
	w.mana=100.
	cursor=screen(a.position+Vector2(145,-120)) # aim at the actual sideward rod, not below the heroine
	start(cursor)
	await frames(.45)
	assert(w.fire.channel_active() and c.contact.x<=607.01 and c.contact.x<c.start.x)
	assert(not c._held_art_sprite.visible and not c.drawable and w.mana<100.)
	finish(cursor)
	remove_wall(close)
	await frames(2.4)
	place(a,Vector2(590,493))
	place(fox,Vector2(830,493))
	await frames(.12)
	w.mana=100.
	key(KEY_SPACE,true)
	key(KEY_SPACE,false)
	await frames(.05)
	assert(not a.motion.grounded)
	cursor=screen(Vector2(815,545))
	start(cursor)
	var air_seen:=false
	for i in ceili(.55*hz):
		await physics_frame
		if not a.motion.grounded and c._held_art_sprite.visible:
			check_arc(c)
			air_seen=air_seen or c._held_art_clip_direction.y>.07
	assert(air_seen)
	finish(cursor)
	await frames(2.4)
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
		assert(not c._held_art_sprite.visible)
	assert(short_seen)
	# Fire and bolt use the same presentation instance, but smoke must
	# be completely absent from electricity even after a real flame.
	assert(w.magic.select(0))
	w.mana=100.
	start(cursor)
	await frames(.48)
	assert(c.held_art_kind==Effect.Element.FIRE and c._fire_smoke_active)
	finish(cursor)
	assert(not c._fire_smoke_active)
	await frames(2.)
	assert(w.magic.select(2))
	w.mana=100.
	start(cursor)
	await frames(.46)
	assert(c.held_art_kind==Effect.Element.BOLT)
	check_arc(c)
	finish(cursor)
	print("PASS drawn sustained lightning: four arc cels, registered endpoints, actual shock, wall, air, turn, no stale fire smoke and short separation ",hz," ",root.size)
	quit()
