extends SceneTree
# Original F6 runtime, real primary input, actual HUD spell selection and
# exact existing four-slot loadout contract. Other wand editor separately
# exercised in the physical duplication lake regression.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Magic=preload("res://scripts/skeleton/wand_magic_2d.gd")
const Ray=preload("res://scripts/meadows/meadow_element_module.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
var w:Node
var host:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func key(code:Key,down:bool):
	var e:=InputEventKey.new()
	e.keycode=code;e.physical_keycode=code;e.pressed=down
	w.get_viewport().push_input(e,true)
func mouse(p:Vector2,down:bool):
	var e:=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT;e.position=p;e.pressed=down
	w.get_viewport().push_input(e,true)
func aim(p:Vector2,held:=false):
	var e:=InputEventMouseMotion.new()
	e.position=p
	e.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0
	w.get_viewport().push_input(e,true)
func screen(p:Vector2)->Vector2:return w.get_viewport().get_canvas_transform()*p
func place(b:Node,p:Vector2):
	assert(Travel._place(w,b,p,0.,w._entity_location(p)),str(p))
	b.velocity=Vector2.ZERO;b._impulse_velocity=Vector2.ZERO
func snap(name:String):
	var d:=OS.get_environment("LUNA_LOVE_PROOF")
	if d.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(d)
	assert(root.get_texture().get_image().save_png(d.path_join(name+".png"))==OK)
func click(p:Vector2):
	aim(p);mouse(p,true);mouse(p,false)
func visible_count(items:Array)->int:return items.filter(func(s):return s.visible).size()
func wait_idle():
	for i in 3*hz:
		if not is_instance_valid(w.fire.shot) and w.fire.clock<0. and w.fire.impact_clock<0. and w.magic.cooldowns[Magic.LOVE]<=.001:break
		await physics_frame
	assert(not is_instance_valid(w.fire.shot) and w.fire.clock<0. and w.magic.cooldowns[Magic.LOVE]<=.001)
	await process_frame
func short_shot(p:Vector2,variant:int,label:String):
	w.mana=100.
	var count:int=w.fire.releases
	aim(p)
	key(KEY_SHIFT,true)
	mouse(p,true);mouse(p,false)
	key(KEY_SHIFT,false)
	var visible_art:=false
	var art:Node=w.fire.fx._love_art
	for i in hz:
		await physics_frame
		await process_frame
		if is_instance_valid(w.fire.shot) and art.critter.visible and art.critter.scale.x*art.critter.texture.get_width()>48. and art.critter.position.distance_to(w.fire._visual_muzzle)>72. and visible_count(art.hearts)>=3:
			assert(w.fire.love_variant==variant and art.variant==variant and art.critter.texture==art.CRITTERS[variant] and not w.fire.shot.visible)
			visible_art=true
			await snap(label)
			break
	assert(visible_art,"actual flying critter not rendered "+str(variant))
	assert(w.fire.releases==count+1 and not w.fire.channel_active())
	assert(w.mana<94.)
	await wait_idle()
func setup():
	host=Session.instantiate()
	host.profile_path="user://love_spell_%d.json"%OS.get_process_id()
	host.display_path=host.profile_path+".cfg"
	root.add_child(host);current_scene=host
	await frames(9)
	w=host.world
	w.cam.position_smoothing_enabled=false
	assert(w.hud.activate_tool("wand"))
	# All old slots/IDs remain same. The fixture config uses the very same
	# set_enabled transaction as the real other-wand editor: four only.
	assert(w.magic.slots==[0,1,2,3] and w.magic.cooldowns.size()==13)
	var id:String=w.magic.retained
	assert(not w.magic.set_enabled(id,Magic.LOVE,true))
	assert(w.magic.set_enabled(id,3,false) and w.magic.set_enabled(id,Magic.LOVE,true))
	assert(w.magic.slots==[0,1,2,12])
	click(w.hud.spell_center(3))
	assert(w.magic.selected==Magic.LOVE)
	assert(w.magic.power(Magic.LOVE)==1)
	assert(w.fire.channel_fx._held_art_banks.has(Magic.LOVE))
	place(w.actor,Vector2(590,440))
	place(w._fox,Vector2(445,530))
	assert(w._fox.set_parameter("behavior_mode","IDLE") and w._fox.set_parameter("ai_enabled",false))
	await frames(5)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	var old:=Magic.new()
	var current:=Magic.new(true)
	assert(old.cooldowns.size()==12 and old.catalogue().size()==12)
	assert(not old.set_enabled(old.retained,Magic.LOVE,true) and not old.restore(current.snapshot({})))
	assert(current.restore(old.snapshot({})) and current.slots==old.slots and current.cooldowns.size()==13)
	assert(current.power(Magic.LOVE)==1)
	await setup()
	var haze:Node=w.moon._magic_haze
	var hero:Sprite2D=w.moon._sprite
	var original_color:Color=hero.modulate
	var count:int=w.entities.count_live()
	# Use an actual unobstructed area for the aura proof rather than
	# hiding the real rift foreground or drawing a separate demo scene.
	place(w.actor,Vector2(790,475));await frames(5)
	key(KEY_SHIFT,true)
	await frames(ceili(.44*hz))
	assert(haze.visible and haze.love_visible and not haze.field.visible and visible_count(haze._cloud)>=22)
	assert(haze.z_index==hero.z_index-1 and hero.modulate==original_color)
	var old_phase:float=haze.phase
	await frames(3)
	assert(haze.phase>old_phase)
	await snap("01-rise-coral-hearts")
	# Actual jump, no extra unapproved movement force; hearts trail from
	# the true elevated feet in world coordinates, not following the face.
	key(KEY_SPACE,true);key(KEY_SPACE,false)
	await frames(ceili(.22*hz))
	assert(not w.actor.motion.grounded and visible_count(haze._cloud)==0 and visible_count(haze._trail)==0)
	assert(w.moon._elemental_leap.kind==Magic.LOVE and visible_count(w.moon._elemental_leap._hearts)>=24)
	await snap("02-jump-heart-trail")
	key(KEY_SHIFT,false)
	await frames(hz)
	assert(not haze.visible and not haze.love_visible)
	place(w.actor,Vector2(590,440));await frames(5)
	var destination:=screen(w.actor.position+Vector2(260,-92))
	for i in 4:
		await short_shot(destination,i,"03-short-"+str(i))
	assert(w.entities.count_live()==count,"magic critters never persist as fauna")
	# Leftward flight mirrors the actual artwork and does not rotate it
	# upside down. An additional cast wraps the alternating bank.
	place(w.actor,Vector2(790,475));await frames(5)
	w.mana=100.
	var left:=screen(w.actor.position+Vector2(-240,-30))
	aim(left);key(KEY_SHIFT,true);mouse(left,true);mouse(left,false);key(KEY_SHIFT,false)
	var left_seen:=false
	for i in hz:
		await physics_frame
		await process_frame
		var art:Node=w.fire.fx._love_art
		if is_instance_valid(w.fire.shot) and art.critter.visible and art.critter.flip_h and art.critter.position.distance_to(w.fire._visual_muzzle)>70. and art.critter.scale.x*art.critter.texture.get_width()>40.:
			assert(w.fire.love_variant==0 and absf(art.critter.rotation)<.25)
			left_seen=true
			await snap("03-short-left")
			break
	assert(left_seen)
	await wait_idle()
	# Hit a real living creature; only visual contact, no authored effect
	# invented. The same registered ray stops the short shot at its body.
	place(w.actor,Vector2(590,440))
	place(w._fox,Vector2(690,440))
	await frames(3)
	var before_hp:int=w._fox.get_parameter("health")
	var before_thermal:Dictionary=w._fox.thermal_state.duplicate(true)
	var before_behavior:Variant=w._fox.get_parameter("behavior_mode")
	var target:Vector2=w._hack_pick_rect(w._fox).get_center()
	aim(target);key(KEY_SHIFT,true);mouse(target,true);mouse(target,false);key(KEY_SHIFT,false)
	for i in hz:
		await physics_frame
		await process_frame
		if w.fire.terminal==&"body" and w.fire.impact_clock>=0.:
			break
	assert(w.fire.terminal==&"body" and w.fire.last_receiver==w._fox.entity_id,str([w.fire.terminal,w.fire.last_receiver]))
	assert(w._fox.get_parameter("health")==before_hp and w._fox.thermal_state==before_thermal and w._fox.get_parameter("behavior_mode")==before_behavior)
	assert(w.fire.love_variant==1)
	await frames(3)
	await snap("04-contact-hearts")
	await wait_idle()
	# Long rainbow uses the same real straight aim and stop plane, with
	# mana on the holding gesture. Real cursor near/far of same direction
	# must not shorten the unconstrained length.
	place(w._fox,Vector2(445,530));await frames(3)
	w.mana=100.
	var far:=screen(w.actor.position+Vector2(200,-120))
	aim(far);key(KEY_SHIFT,true);mouse(far,true)
	await frames(ceili(.48*hz))
	assert(w.fire.channel_active() and w.fire.channel_fx.held_art_kind==Magic.LOVE)
	assert(w.fire.channel_fx._held_art_sprite.visible and w.mana<90.)
	var c:Node=w.fire.channel_fx
	var axis:Vector2=w.fire._channel_visual_axis
	assert((c._held_art_visual_end-c.start).normalized().dot(axis)>.995)
	var cursor_near:=screen(c.start+axis*16.)
	aim(cursor_near,true);await frames(ceili(.12*hz))
	var near_length:float=w.fire.channel_fx._held_straight_endpoint(c.start,Ray.project(w.fire._channel_ray_destination),Ray.project(w.fire._channel_ray_origin),w.fire._channel_visual_axis).distance_to(c.start)
	aim(screen(c.start+w.fire._channel_visual_axis*180.),true);await frames(ceili(.12*hz))
	var far_length:float=w.fire.channel_fx._held_straight_endpoint(c.start,Ray.project(w.fire._channel_ray_destination),Ray.project(w.fire._channel_ray_origin),w.fire._channel_visual_axis).distance_to(c.start)
	assert(absf(near_length-w.fire.CHANNEL_REACH)<.5 and absf(far_length-w.fire.CHANNEL_REACH)<.5,str([near_length,far_length]))
	await snap("05-rainbow-channel")
	await frames(4)
	await snap("06-rainbow-phase")
	mouse(far,false);key(KEY_SHIFT,false)
	assert(not w.fire.channel_active() and not c.drawable and not c._held_art_sprite.visible)
	await wait_idle()
	# A held rainbow actually clips on a living body; no unapproved combat
	# reaction or health change. Cancellation releases mana only already
	# spent, and no held ray survives an incompatible tool.
	place(w._fox,Vector2(690,440));await frames(3)
	w.mana=100.
	target=w._hack_pick_rect(w._fox).get_center()
	aim(target);key(KEY_SHIFT,true);mouse(target,true)
	await frames(ceili(.43*hz))
	assert(w.fire.channel_active() and w.fire.channel_fx.held_art_kind==Magic.LOVE)
	assert(w._fox.get_parameter("health")==before_hp and w._fox.thermal_state==before_thermal and w._fox.get_parameter("behavior_mode")==before_behavior)
	var raw_origin:Vector2=Ray.project(w.fire._channel_ray_origin)
	var visible_end:Vector2=w.fire.channel_fx._held_art_visual_end
	assert(visible_end.is_finite() and visible_end.distance_to(w.fire.channel_fx.start)<w.fire.CHANNEL_REACH-8.)
	await snap("07-rainbow-body-stop")
	assert(w.hud.activate_tool("remote"))
	await frames(3)
	assert(not w.fire.channel_active() and not w.fire.channel_fx._held_art_sprite.visible and w._magic_source==0)
	mouse(target,false);key(KEY_SHIFT,false)
	assert(w.hud.activate_tool("wand"))
	await wait_idle()
	# A low-mana press cannot turn into a free effect.
	w.mana=0.
	var before_releases:int=w.fire.releases
	aim(far);key(KEY_SHIFT,true);mouse(far,true);mouse(far,false);key(KEY_SHIFT,false)
	assert(w.fire.releases==before_releases and w.fire.clock<0. and not w.fire.channel_active())
	await frames(ceili(.4*hz))
	# Real disk roundtrip with the new catalogue/selection and no live
	# fabricated critters. Old F5 still refuses new catalogue above.
	assert(w.entities.count_live()==count)
	assert(w.save_meadow_profile())
	assert(Profile.load_scene(w,host.profile_path))
	await frames(20)
	host=current_scene;w=host.world
	assert(w.magic.slots==[0,1,2,12] and w.magic.selected==Magic.LOVE and w.entities.count_live()==count)
	assert(w.moon._sprite.modulate==original_color and not w.moon._magic_haze.visible)
	print("PASS LOVE SPELL: real F6 HUD slot, four alternating drawn critters, harmless contact, pixel-heart aura and real jump trail, straight mana channel, legacy/migration and save ",hz," ",root.size)
	quit()
