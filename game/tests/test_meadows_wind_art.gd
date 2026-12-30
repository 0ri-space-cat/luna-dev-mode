extends SceneTree
# Real wand gestures in the ordinary session. A gust cel follows the
# registered tip and physical clipped endpoint, independent of creatures.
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
func world_screen(point:Vector2)->Vector2:return w.get_viewport().get_canvas_transform()*point

func check_sprite(effect:Node,physical_end:Vector2,growth:float)->int:
	var art:Sprite2D=effect._wind_sprite
	assert(art.visible and effect.drawable and effect.element==Effect.Element.WIND)
	var frame:int=effect.wind_frame
	assert(frame in [0,1,2,3])
	assert(art.texture.resource_path.ends_with("wand_wind/wind-%d.webp"%frame))
	assert(art.position.is_equal_approx(effect.start),"root follows actual wand tip")
	assert(art.rotation==effect.lane.angle() or Vector2.from_angle(art.rotation).dot(effect.lane)>.999)
	var front:Vector2=art.position+Vector2.from_angle(art.rotation)*((art.texture.get_width()+art.offset.x)*art.scale.x)
	var visual_end:Vector2=effect._wind_visual_end
	assert(front.distance_to(effect.start.lerp(visual_end,growth))<.05,str([front,effect.start,visual_end,growth]))
	# The upper wind volume does not dangle all the way to the ground
	# ray. Its end is on the same forward plane and follows its heading.
	var physical_dir:Vector2=effect._wind_clip_direction
	assert(absf((effect.to_global(visual_end)-effect.to_global(physical_end)).dot(physical_dir))<.05)
	assert((effect.to_global(front)-effect.to_global(physical_end)).dot(physical_dir)<=.05)
	if effect._channel:
		assert(effect.lane.dot(w.fire._channel_visual_axis)>.995 and effect.lane.dot(physical_dir)>=.349)
	else:
		assert(effect.lane.dot(physical_dir)>.93)
	assert(art.scale.x>0. and art.scale.y>0. and art.modulate.a>0. and art.modulate.a<=.841)
	assert(art.offset.is_equal_approx(-effect._wind_anchors[frame]))
	var material:=art.material as ShaderMaterial
	assert(material.shader.resource_path.ends_with("wand_wind_sampling.gdshader"))
	assert(material.get_shader_parameter("wind_clip_point").is_equal_approx(effect.to_global(physical_end)))
	assert(material.get_shader_parameter("wind_clip_direction").is_equal_approx(effect._wind_clip_direction))
	assert(is_equal_approx(effect._wind_clip_direction.length(),1.))
	# Width remains inside the live cone and shrinks with a near wall.
	var extent:float=maxf(-art.offset.y,art.texture.get_height()+art.offset.y)*art.scale.y
	var forward:float=(effect.to_global(physical_end)-effect.to_global(effect.start)).dot(physical_dir)
	assert(extent<=minf(42.,forward*.38)*growth+.02)
	return frame

func cast_short(cursor:Vector2):
	aim(cursor)
	key(KEY_SHIFT,true)
	click(cursor,true)
	click(cursor,false)
	key(KEY_SHIFT,false)

func wall_at(x:float)->Dictionary:
	var row:Dictionary={"bounds":Rect2(x,435,1,120),"height":160.,"layer":1}
	w._walls.append(row)
	w.invalidate_native_mask_rules()
	var collider:Node=w._build_wall(row,null,false)
	return {"row":row,"collider":collider}

func remove_wall(entry:Dictionary):
	w._walls.erase(entry.row)
	w.invalidate_native_mask_rules()
	if is_instance_valid(entry.collider):entry.collider.queue_free()

func settle(a:Node,fox:Node,at:Vector2):
	place(a,at)
	place(fox,at+Vector2(185,0))
	w.cam.position_smoothing_enabled=false
	w.cam.force_update_scroll()
	await frames(.15)

func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	host=Session.instantiate()
	host.profile_path="user://wind_art_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host)
	current_scene=host
	await frames(.3)
	w=host.world
	var a:Node=w.actor
	var fox:Node=w._fox
	assert(fox.set_parameter("behavior_mode","IDLE") and fox.set_parameter("ai_enabled",false))
	assert(w.hud.activate_tool("wand") and w.magic.select(3))
	assert(w.fire.fx._wind_cels.size()==4 and w.fire.channel_fx._wind_cels.size()==4)
	assert(w.fire.fx._wind_sprite!=w.fire.channel_fx._wind_sprite)
	assert(w.fire.fx._wind_cels[0]==w.fire.channel_fx._wind_cels[0],"same immutable bank, independent effect instances")
	await settle(a,fox,Vector2(590,493))
	w.mana=100.
	var count:int=w.fire.releases
	var original:Vector2=fox.position
	cast_short(world_screen(a.position+Vector2(175,0)))
	var seen:Dictionary={}
	for i in ceili(.95*hz):
		await physics_frame
		var fx:Node=w.fire.fx
		if not fx._wind_sprite.visible:continue
		assert(w.fire.releases==count+1 and w.fire.terminal==&"gust")
		assert(fx.start.is_equal_approx(w.fire._visual_muzzle) and fx.contact.is_equal_approx(w.fire._gust_end))
		seen[check_sprite(fx,w.fire._gust_end,fx.flight)]=true
	assert(seen.size()==4 and fox.position.x>original.x+6.,str([seen,fox.position,original]))
	assert(not w.fire.fx._wind_sprite.visible and not w.fire.channel_active())
	# A thin actual blocking wall in the ordinary game limits both native
	# impulse and artwork. No asset can extend through the measured end.
	await frames(2.)
	await settle(a,fox,Vector2(590,493))
	var blocked:=wall_at(a.position.x+145.5)
	await frames(.1)
	original=fox.position
	w.mana=100.
	cast_short(world_screen(a.position+Vector2(45,0)))
	seen.clear()
	for i in ceili(.95*hz):
		await physics_frame
		var fx:Node=w.fire.fx
		if not fx._wind_sprite.visible:continue
		assert(w.fire._gust_end.x<=735.51 and w.fire._gust_end.x>=735.35,str(w.fire._gust_end))
		seen[check_sprite(fx,w.fire._gust_end,fx.flight)]=true
	assert(seen.size()==4 and absf(fox.position.x-original.x)<.2,str([seen,fox.position,original,w.fire.releases,w.fire.terminal,w.fire._gust_end,w.fire._visual_muzzle,w.mana,w.magic.cooldowns]))
	# Sustained wind is a separate real channel, consuming mana. It uses
	# the same clipped endpoint, cycles the drawn cels and turns with aim.
	await frames(2.)
	w.mana=100.
	var cursor:=world_screen(a.position+Vector2(45,0))
	aim(cursor)
	key(KEY_SHIFT,true)
	click(cursor,true)
	await frames(.4)
	assert(w.fire.channel_active())
	seen.clear()
	for i in ceili(.6*hz):
		await physics_frame
		var fx:Node=w.fire.channel_fx
		if not fx._wind_sprite.visible:continue
		assert(fx.contact.x<=735.51)
		seen[check_sprite(fx,fx.contact,smoothstep(0.,.13,fx._channel_age))]=true
	assert(seen.size()==4 and not w.fire.fx._wind_sprite.visible)
	var previous_lane:Vector2=w.fire.channel_fx._wind_clip_direction
	remove_wall(blocked)
	await frames(.1)
	cursor=world_screen(a.position+Vector2(-150,0))
	aim(cursor,true)
	await frames(.15)
	assert(w.fire.channel_active() and w.fire.channel_fx._wind_sprite.visible and w.fire.channel_fx._wind_clip_direction.dot(previous_lane)<-.9)
	check_sprite(w.fire.channel_fx,w.fire.channel_fx.contact,smoothstep(0.,.13,w.fire.channel_fx._channel_age))
	click(cursor,false)
	key(KEY_SHIFT,false)
	assert(not w.fire.channel_active() and not w.fire.channel_fx._wind_sprite.visible and not w.fire.fx._wind_sprite.visible)
	# If the blocking surface lies before the drawn wand tip, do not
	# blow a reverse cone. The actual gust still releases/spends mana.
	await frames(2.)
	await settle(a,fox,Vector2(590,493))
	var close:=wall_at(a.position.x+17.)
	await frames(.12)
	assert(w.magic.select(3))
	w.mana=100.
	count=w.fire.releases
	cast_short(world_screen(a.position+Vector2(145,-120)))
	var backward:=false
	var had_blocked:=false
	for i in ceili(.95*hz):
		await physics_frame
		if w.fire.terminal!=&"gust" or w.fire.fx.impact<0.:continue
		var direction:Vector2=w.fire._gust_end-w.fire._gust_origin
		var visual:Vector2=w.fire._gust_end-w.fire._visual_muzzle
		if visual.dot(direction)<=0.:
			had_blocked=true
			backward=backward or w.fire.fx._wind_sprite.visible
	assert(w.fire.releases==count+1 and had_blocked and not backward,str([had_blocked,backward,w.fire._gust_end,w.fire._visual_muzzle]))
	remove_wall(close)
	# A genuine airborne short cast retains its actual diagonal ray.
	# Visual-only upper volume still ends on that ray's stop plane.
	await frames(2.)
	await settle(a,fox,Vector2(590,493))
	w.mana=100.
	key(KEY_SPACE,true)
	key(KEY_SPACE,false)
	await frames(.13)
	assert(not a.motion.grounded and a.motion.elevation>0.)
	count=w.fire.releases
	cast_short(world_screen(Vector2(815,545)))
	seen.clear()
	var air_direction:=Vector2.ZERO
	for i in ceili(.95*hz):
		await physics_frame
		var fx:Node=w.fire.fx
		if not fx._wind_sprite.visible:continue
		assert(w.fire.releases==count+1)
		seen[check_sprite(fx,w.fire._gust_end,fx.flight)]=true
		air_direction=fx._wind_clip_direction
	assert(not seen.is_empty() and air_direction.y>.10,str([seen,air_direction,w.fire.terminal]))
	print("PASS wand drawn wind: four real cels, anchored short and held, clipped and turned, no reverse cone ",hz," ",root.size)
	quit()
