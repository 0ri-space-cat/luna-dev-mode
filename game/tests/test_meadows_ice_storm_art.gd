extends SceneTree
# Sustained ice uses authored particles while the short dart and actual
# thermal receiver remain independent. Check real inputs in ordinary game.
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
func end(cursor:Vector2):
	click(cursor,false)
	key(KEY_SHIFT,false)
func visible(c:Node)->Array[Sprite2D]:
	var result:Array[Sprite2D]=[]
	for p:Sprite2D in c._ice_storm_sprites:
		if p.visible:result.append(p)
	return result
func snap(name:String):
	var d:=OS.get_environment("LUNA_ICE_PROOF")
	if d.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(d)
	assert(root.get_texture().get_image().save_png(d.path_join(name+".png"))==OK)
func check_storm(c:Node)->Dictionary:
	assert(c._ice_storm_active and c.drawable and c.element==Effect.Element.ICE)
	var art:Sprite2D=c._held_art_sprite
	assert(art.visible and c.held_art_kind==Effect.Element.ICE and c.held_art_frame in [0,1,2,3])
	assert(art.texture.resource_path.contains("wand_ice_channel/") and art.position.is_equal_approx(c.start))
	assert(c._held_art_visual_end.is_equal_approx(c._ice_storm_visual_end))
	var bank:Dictionary=c._held_art_banks[Effect.Element.ICE]
	assert(art.offset.is_equal_approx(-bank.anchors[c.held_art_frame]))
	var front:Vector2=art.position+Vector2.from_angle(art.rotation)*(art.texture.get_width()+art.offset.x)*art.scale.x
	assert(front.distance_to(c.start.lerp(c._ice_storm_visual_end,smoothstep(0.,.13,c._channel_age)))<.10)
	assert(Vector2.from_angle(art.rotation).dot(c.lane)>.999 and c.lane.dot(w.fire._channel_visual_axis)>.995)
	assert(art.material.get_shader_parameter("wind_clip_point").is_equal_approx(c._ice_storm_clip_point))
	assert(art.material.get_shader_parameter("wind_clip_direction").is_equal_approx(c._ice_storm_clip_direction))
	assert(c._ice_storm_clip_point.is_equal_approx(c.to_global(c.contact)))
	assert(absf((c.to_global(c._ice_storm_visual_end)-c.to_global(c.contact)).dot(c._ice_storm_clip_direction))<.05)
	assert(c._ice_storm_material.get_shader_parameter("wind_clip_point").is_equal_approx(c._ice_storm_clip_point))
	var result:Dictionary={}
	for p:Sprite2D in visible(c):
		assert(p.texture.resource_path.contains("wand_ice_storm/"))
		assert(p.modulate.a>0. and p.scale.x>0. and is_equal_approx(p.scale.x,p.scale.y))
		assert((p.global_position-c._ice_storm_clip_point).dot(c._ice_storm_clip_direction)<=.1)
		result[p.name]=p.position
	assert(result.size()>=12,str(result.size()))
	return result

func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://ice_storm_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	var a:Node=w.actor
	var fox:Node=w._fox
	w.cam.position_smoothing_enabled=false
	assert(fox.set_parameter("behavior_mode","IDLE") and fox.set_parameter("ai_enabled",false))
	assert(w.hud.activate_tool("wand") and w.magic.select(1))
	var c:Node=w.fire.channel_fx
	assert(c._ice_storm_textures.size()==6 and c._ice_storm_sprites.size()==30 and w.fire.fx._ice_storm_sprites.is_empty())
	assert(c._held_art_banks[Effect.Element.ICE].cels.size()==4 and w.fire.fx._held_art_banks.is_empty())
	place(a,Vector2(590,493))
	place(fox,Vector2(795,493))
	await frames(.12)
	var cursor:Vector2=w._hack_pick_rect(fox).get_center()
	w.mana=100.
	var count:int=w.fire.releases
	start(cursor)
	await frames(.48)
	assert(w.fire.channel_active() and w.fire.releases==count+1)
	var before:=check_storm(c)
	await snap("01-contact")
	await frames(.17)
	var after:=check_storm(c)
	var moving:=0
	for id in before:
		if after.has(id) and before[id].distance_to(after[id])>1.:moving+=1
	assert(moving>=8 and w.mana<94.,str([moving,w.mana]))
	assert(fox.thermal_state.get("mode")=="frozen",str(fox.thermal_state))
	end(cursor)
	assert(not w.fire.channel_active() and not c._ice_storm_active and visible(c).is_empty() and not c._held_art_sprite.visible)
	await frames(2.4)
	# A short ice spell retains the previously authored dart, not the
	# new persistent pool or a second magic debit.
	place(a,Vector2(590,493))
	place(fox,Vector2(830,493))
	await frames(.12)
	w.mana=100.
	cursor=screen(Vector2(800,493))
	start(cursor)
	end(cursor)
	var short_seen:=false
	for i in ceili(.85*hz):
		await physics_frame
		short_seen=short_seen or w.fire.fx._short_sprite.visible
		assert(visible(c).is_empty() and not c._held_art_sprite.visible)
	assert(short_seen)
	await frames(2.4)
	# A real obstacle between the tip and fox limits the actual frost,
	# and the shader plane prevents borrowed art on the other side.
	fox.thermal_state={}
	place(a,Vector2(590,493))
	place(fox,Vector2(795,493))
	var wall:Dictionary={"bounds":Rect2(740.5,435,1,120),"height":250.,"layer":1}
	w._walls.append(wall)
	w.invalidate_native_mask_rules()
	var collider:Node=w._build_wall(wall,null,false)
	await frames(.1)
	w.mana=100.
	cursor=screen(Vector2(730,493))
	start(cursor)
	await frames(.65)
	assert(w.fire.channel_active() and c.contact.x<=740.51,str(c.contact))
	# A close blocker can shrink the visible flow; it must never move
	# the anchored effect to the fox or create a reverse gust.
	if c._ice_storm_active:
		check_storm(c)
		await snap("02-blocked")
	assert(fox.thermal_state.is_empty(),str(fox.thermal_state))
	end(cursor)
	assert(visible(c).is_empty() and not c._held_art_sprite.visible)
	w._walls.erase(wall)
	w.invalidate_native_mask_rules()
	collider.queue_free()
	await frames(2.4)
	# Real empty space: each whole cel participates in the ongoing cast,
	# and the cursor does not set the spell length.
	place(a,Vector2(590,440))
	place(fox,Vector2(445,530))
	await frames(.15)
	w.mana=100.
	cursor=screen(a.position+Vector2(200,-120))
	start(cursor)
	await frames(.43)
	var phases:Dictionary={}
	for i in ceili(.42*hz):
		await physics_frame
		var frame:int=c.held_art_frame
		if not phases.has(frame) and c._held_art_sprite.visible:
			check_storm(c)
			phases[frame]=true
			await snap("03-full-cel-%d"%frame)
	assert(phases.size()==4,str(phases))
	var near:Vector2=c.start+c.lane*18.
	aim(screen(near),true)
	await frames(.10)
	var near_length:float=c.start.distance_to(c._ice_storm_visual_end)
	check_storm(c)
	await snap("04-near")
	aim(screen(c.start+c.lane*150.),true)
	await frames(.10)
	assert(absf(c.start.distance_to(c._ice_storm_visual_end)-near_length)<.5)
	check_storm(c)
	await snap("05-far")
	aim(screen(a.position+Vector2(-150,-120)),true)
	await frames(.15)
	check_storm(c)
	assert(c.lane.x<-.5)
	await snap("06-left")
	end(screen(a.position+Vector2(-150,-120)))
	assert(not c._held_art_sprite.visible and visible(c).is_empty())
	await frames(2.4)
	# Original short/held and physical direction are also available
	# while the heroine is actually airborne.
	place(a,Vector2(590,440))
	await frames(.10)
	w.mana=100.
	key(KEY_SPACE,true);key(KEY_SPACE,false)
	await frames(.05)
	assert(not a.motion.grounded)
	cursor=screen(Vector2(815,505))
	start(cursor)
	await frames(.23)
	assert(w.fire.channel_active() and not a.motion.grounded)
	check_storm(c)
	await snap("07-air")
	end(cursor)
	assert(visible(c).is_empty() and not c._held_art_sprite.visible)
	print("PASS drawn sustained ice storm: four whole registered cels, six moving art particles, actual frost, plane, near/far/left/air, short separation ",hz," ",root.size)
	quit()
