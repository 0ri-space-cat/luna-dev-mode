extends SceneTree
const Scene=preload("res://scenes/meadows/interface_demo.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Geometry=preload("res://scripts/meadows/meadow_lake_geometry.gd")
const Lake=preload("res://scripts/meadows/meadow_duplication_lake.gd")
const Pair=preload("res://scripts/skeleton/wand_pair_2d.gd")
const Magic=preload("res://scripts/skeleton/wand_magic_2d.gd")
var w: Node

func _initialize() -> void:call_deferred("_test")
func frames(n:int) -> void:
	for i in n:await physics_frame
	await process_frame
func key_event(code:Key,pressed:bool) -> void:
	var e:=InputEventKey.new()
	e.keycode=code
	e.pressed=pressed
	root.push_input(e,true)
func key(code:Key) -> void:
	key_event(code,true)
	key_event(code,false)
var left_down:=false
func mouse(p:Vector2,button:MouseButton,pressed:bool) -> void:
	if button==MOUSE_BUTTON_LEFT:left_down=pressed
	var e:=InputEventMouseButton.new()
	e.position=p
	e.button_index=button
	e.pressed=pressed
	root.push_input(e,true)
func motion(p:Vector2) -> void:
	var e:=InputEventMouseMotion.new()
	e.position=p
	e.button_mask=MOUSE_BUTTON_MASK_LEFT if left_down else 0
	root.push_input(e,true)
func move_body(body:Node,p:Vector2) -> void:
	body.position=p
	body.location_id=w._entity_location(p)
	body.motion.reset_on_surface(p,0.0)
	body.velocity=Vector2.ZERO
	body._sync_projection()
func screen(p:Vector2)->Vector2:return root.get_canvas_transform()*p
func aim(p:Vector2)->void:
	motion(screen(p))
func wait_shot() -> void:
	for i in 200:
		if not w.reflected_cast.busy():break
		await physics_frame
	await process_frame
func cast_at(p:Vector2)->void:
	aim(p)
	key_event(KEY_SHIFT,true)
	key(KEY_Q)
	key_event(KEY_SHIFT,false)
	assert(w.reflected_cast.busy(),"ordinary Q launches enabled signal")
	assert(not w._profile_quiet(),"saving an unresolved physical projectile is refused")
	await wait_shot()
func aim_other()->Vector2:
	return screen(w.wand_pair.other().ground_position-Vector2(0,5))
func open_other()->void:
	var p:=aim_other()
	_aim_hack(p)
	assert(w.editor.visible and w._target in [Pair.ORIGINAL,Pair.DUPLICATE])
func exchange()->void:
	move_body(w.actor,w.wand_pair.other().ground_position+Vector2(24,0))
	await frames(5)
	key(KEY_E)
	await frames(3)
func near_reflector()->void:
	move_body(w.actor,Vector2(Geometry.BANK.position.x+29,500))
	await frames(12)
func left_wall_aim()->Vector2:return Vector2(Geometry.BANK.position.x-45,w.actor.position.y)
func _test()->void:
	root.size=Vector2i(1024,640) if "--qa-compact" in OS.get_cmdline_user_args() else Vector2i(1280,800)
	w=Scene.instantiate()
	root.add_child(w)
	await frames(8)
	var original:Node=w.actor
	var lake: Lake=w.duplication_lake
	move_body(original,Geometry.MEADOW_GATE-Vector2(45,0))
	key(KEY_E)
	await frames(8)
	assert(lake.inside())
	var wet:=Geometry.deep_contact(Geometry.ART.position.x+640)
	move_body(original,wet+Vector2(0,68))
	await frames(8)
	# Only the default four elemental slots appear initially.
	assert(w.magic.slots==[0,1,2,3])
	var slot:Vector2=w.hud.tool_center()
	mouse(slot,MOUSE_BUTTON_LEFT,true)
	motion(screen(wet))
	for i in 48:await process_frame
	mouse(screen(wet),MOUSE_BUTTON_LEFT,false)
	await frames(5)
	assert(w.wand_pair.duplicate!=null)
	open_other()
	# Fifth slot does not partially alter power or rights.
	assert(not w.commit_target(Pair.DUPLICATE,{"SPELL_ENABLED_11":true,"SPELL_POWER_0":13,"ACCESS_LEVEL":"ORDINARY"}))
	assert(w.magic.loadouts[Pair.DUPLICATE].slots==[0,1,2,3] and w.magic.loadouts[Pair.DUPLICATE].powers[0]==8 and lake.modes[Pair.DUPLICATE]=="DEVELOPER")
	assert(w.commit_target(Pair.DUPLICATE,{"SPELL_ENABLED_11":true,"SPELL_ENABLED_3":false,"ACCESS_LEVEL":"PLAYFUL"}))
	assert(w.magic.loadouts[Pair.DUPLICATE].slots==[0,1,2,11] and w.magic.loadouts[Pair.ORIGINAL].slots==[0,1,2,3])
	await exchange()
	assert(w.wand_pair.retained==Pair.DUPLICATE and w.access.wand_mode=="PLAYFUL")
	key(KEY_4)
	assert(w.magic.selected==Magic.HACK)
	await near_reflector()
	await cast_at(left_wall_aim())
	print("PLAYFUL reflection: ",w.reflected_cast.last_reason," receiver ",w.reflected_cast.last_receiver," bounced ",w.reflected_cast.last_bounced," count ",w.reflected_cast.reflection_count)
	assert(w.reflected_cast.last_reason==&"body" and w.reflected_cast.last_receiver==StringName(original.entity_id) and w.reflected_cast.last_bounced and w.reflected_cast.reflection_count==1 and w._target.is_empty(),"physical reflected contact cannot grant self-rights")
	assert(not w.diary.model.has("LUNA","SELF_REFLECTION_HACK"),"failed reflection cannot reveal self-hacking in the diary")
	# Change permissions only through the opposite physical wand's editor.
	await exchange()
	assert(w.wand_pair.retained==Pair.ORIGINAL and w.access.wand_mode=="DEVELOPER")
	open_other()
	assert(w.commit_target(Pair.DUPLICATE,{"ACCESS_LEVEL":"DEVELOPER"}))
	await exchange()
	assert(w.wand_pair.retained==Pair.DUPLICATE and w.access.wand_mode=="DEVELOPER" and w.magic.selected==Magic.HACK)
	w.magic.cooldowns[Magic.HACK]=0.0
	await near_reflector()
	await cast_at(left_wall_aim())
	assert(w.reflected_cast.last_reason==&"body" and w.reflected_cast.last_bounced and w._target=="LUNA" and w.editor.visible and not w._ordinary_target)
	assert(w.diary.model.has("LUNA","SELF_REFLECTION_HACK"),"actual authorized self-editor discovery enters the diary")
	var wand_topics: Array[Dictionary] = []
	for page in w.diary.model.entries("LUNA"):
		if page.topic=="WAND_SECRETS":wand_topics.append(page)
	assert(wand_topics.size()==1 and wand_topics[0].paragraphs.size()==3,"all actual discoveries grow a single wand page")
	assert(not w.commit_target("LUNA",{"health":30}))
	assert(w.commit_target("LUNA",{"see_invisible_CODE":"SEE_INVISIBLE = ON"}))
	# Real journal scope and full three-paragraph wand topic must also fit.
	var diary_point:Vector2=w.hud.diary_rect().get_center()
	mouse(diary_point,MOUSE_BUTTON_LEFT,true)
	mouse(diary_point,MOUSE_BUTTON_LEFT,false)
	assert(w.diary.opened)
	await process_frame
	for c in w.diary.panel._copy.get_children():
		if c is Label and c.autowrap_mode!=TextServer.AUTOWRAP_OFF:
			assert(c.get_theme_font_size("font_size")>=25 and c.position.y+c.get_minimum_size().y<=520.0)
	var capture:=OS.get_environment("MEADOWS_WAND_DIARY_CAPTURE")
	if not capture.is_empty() and DisplayServer.get_name()!="headless":
		for i in 12:await process_frame
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(capture)==OK)
	key(KEY_ESCAPE)
	assert(not w.diary.opened)
	assert(original.get_parameter("see_invisible"))
	assert(not w._open_reflected_self_hack(),"no direct self-editor bypass without one-shot contact")
	# Launch under valid rights, then lose the selected wand's mode before
	# the actual return; the stale projectile cannot preserve authority.
	await near_reflector()
	w.magic.cooldowns[Magic.HACK]=0.0
	aim(left_wall_aim())
	key_event(KEY_SHIFT,true)
	key(KEY_Q)
	key_event(KEY_SHIFT,false)
	for i in 90:
		if is_instance_valid(w.reflected_cast.shot):break
		await physics_frame
	assert(is_instance_valid(w.reflected_cast.shot))
	w.access.set_wand_mode("PLAYFUL")
	await wait_shot()
	assert(w.reflected_cast.last_bounced and w.reflected_cast.last_receiver==StringName(original.entity_id) and w._target.is_empty())
	w.access.set_wand_mode("DEVELOPER")
	# A normal nonreflective boundary absorbs the signal without its own hit.
	move_body(original,Vector2(Geometry.BANK.position.x+430,Geometry.BANK.end.y-28))
	await frames(12)
	w.magic.cooldowns[Magic.HACK]=0.0
	# Keep the requested ray inside the actual viewport. The old +32
	# aim crossed the bottom edge (802.6 on 800px) and was rightly refused.
	var terminal:=Vector2(original.position.x,Geometry.BANK.end.y+8.)
	assert(root.get_visible_rect().has_point(screen(terminal)) and w.hud.hit(screen(terminal)).is_empty())
	await cast_at(terminal)
	assert(w.reflected_cast.last_reason==&"wall" and not w.reflected_cast.last_bounced and w._target.is_empty())
	# Two close reflective colliders are a deterministic narrow physical
	# fixture using the same real wall builder. After the shot leaves the
	# hand, move the caster out of the return ray; the second wall must end
	# the flight, not start an infinite recursion or generate another hit.
	var wall_count:int=w._walls.size()
	var surface_count:int=w._surfaces.size()
	var made:Array[Node]=[]
	for x in [2470.0,2520.0]:
		var wall:Dictionary={"bounds":Rect2(x,540,6,155),"height":250.0,"layer":1,"reflects_projectiles":true}
		w._walls.append(wall)
		made.append(w._build_wall(wall))
	move_body(original,Vector2(2498,590))
	await frames(12)
	w.magic.cooldowns[Magic.HACK]=0.0
	aim(Vector2(2570,590))
	key_event(KEY_SHIFT,true)
	key(KEY_Q)
	key_event(KEY_SHIFT,false)
	for i in 90:
		if is_instance_valid(w.reflected_cast.shot):break
		await physics_frame
	assert(is_instance_valid(w.reflected_cast.shot))
	move_body(original,Vector2(2498,650))
	await wait_shot()
	assert(w.reflected_cast.last_reason==&"wall" and w.reflected_cast.last_bounced and w.reflected_cast.reflection_count==1 and w._target.is_empty())
	for wall in made:wall.free()
	w._walls.resize(wall_count)
	w._surfaces.resize(surface_count)
	# Enter actual water to create the second fully registered body. Direct
	# projectile contact opens an ordinary target, not the self-only editor.
	move_body(original,wet)
	await frames(6)
	var second:Node
	for id in w.entities.list_ids():
		var candidate:Node=w.entities.get_entity(id)
		if candidate!=original and candidate.record.category=="player":
			second=candidate
			break
	assert(is_instance_valid(second))
	move_body(original,Vector2(Geometry.BANK.position.x+180,595))
	move_body(second,original.position+Vector2(76,0))
	await frames(12)
	w.magic.cooldowns[Magic.HACK]=0.0
	await cast_at(second.position)
	assert(w.reflected_cast.last_receiver==StringName(second.entity_id) and not w.reflected_cast.last_bounced and w._ordinary_target and w._target==second.entity_id)
	assert(not w.commit_target(second.entity_id,{"see_invisible_CODE":"SEE_INVISIBLE = OFF"}))
	var before_speed:float=original.get_parameter("speed")
	assert(second.get_parameter("ai_enabled"),"new full-sized copy is autonomous until explicitly hacked")
	assert(w.commit_target(second.entity_id,{"speed":1.30,"ai_enabled":false,"control_source":"PLAYER"}))
	assert(is_equal_approx(float(second.get_parameter("speed")),1.30) and is_equal_approx(float(original.get_parameter("speed")),before_speed))
	# Swapping the observer cannot transport the wand. Pick up the same wand
	# on the dry ground, then reflect its real projectile into this second body.
	key(KEY_E)
	assert(w.actor==second and not w.projection.carried)
	move_body(second,w.projection.ground_position+Vector2(24,0))
	await frames(6)
	key(KEY_E)
	assert(w.projection.carried)
	w.magic.cooldowns[Magic.HACK]=0.0
	await near_reflector()
	await cast_at(left_wall_aim())
	assert(w.reflected_cast.last_receiver==StringName(second.entity_id) and w.reflected_cast.last_bounced and w._target=="LUNA" and not w._ordinary_target)
	assert(w.commit_target("LUNA",{"see_invisible_CODE":"SEE_INVISIBLE = OFF"}))
	assert(not second.get_parameter("see_invisible") and original.get_parameter("see_invisible"))
	# The real finite healing drink uses a normal E hold/release and the same
	# physical reflection. It heals its thrower without ever opening a hack.
	second.record.set_parameter("health",50)
	var hp_before:float=second.get_parameter("health")
	key(KEY_I)
	var index:int=w.backpack.items.find("HEALTH_POTION")
	assert(index>=0)
	var p:Vector2=w.hud.slot_visual_rect(index).get_center()
	mouse(p,MOUSE_BUTTON_LEFT,true)
	mouse(p,MOUSE_BUTTON_LEFT,false)
	assert(w.hud.slot_selected==index)
	aim(left_wall_aim())
	key_event(KEY_E,true)
	await frames(35)
	assert(w.reflected_cast._potion_hold>=w.reflected_cast.DRINK_HOLD)
	key_event(KEY_E,false)
	await wait_shot()
	assert(w.reflected_cast.last_reason==&"body" and w.reflected_cast.last_receiver==StringName(second.entity_id) and w.reflected_cast.last_bounced and w._target.is_empty())
	assert(float(second.get_parameter("health"))>hp_before and w.backpack.items.find("HEALTH_POTION")==-1)
	# Save/restore preserves the actual enabled slots and independent modes.
	var data:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w)))
	var fresh:Node=Scene.instantiate()
	root.add_child(fresh)
	assert(fresh.restore_meadow_profile(data))
	assert(fresh.magic.loadouts[Pair.ORIGINAL].slots==[0,1,2,3] and fresh.magic.loadouts[Pair.DUPLICATE].slots==[0,1,2,11] and fresh.magic.retained==Pair.DUPLICATE)
	assert(fresh.actor.entity_id==second.entity_id and fresh.entities.get_entity(w.ENTITY_ID).get_parameter("see_invisible") and not fresh.actor.get_parameter("see_invisible"))
	var impossible:Dictionary=data.duplicate(true)
	impossible.magic.retained=Pair.ORIGINAL
	impossible.magic.selected=impossible.magic.loadouts[Pair.ORIGINAL].selected
	var rejected:Node=Scene.instantiate()
	root.add_child(rejected)
	assert(not rejected.restore_meadow_profile(impossible),"mismatched physical wand and loadout snapshot is rejected")
	rejected.free()
	print("MEADOWS REFLECTED CAST OK: actual hidden slot, one-bounce rights, direct other Luna, reflected active clone, ordinary healing dose, profile")
	quit()

func _aim_hack(point:Vector2)->void:
	var move:=InputEventMouseMotion.new()
	move.position=point
	w._input(move)
	var event:=InputEventKey.new()
	event.keycode=KEY_H
	event.physical_keycode=KEY_H
	event.pressed=true
	w._input(event)
	event.pressed=false
	w._input(event)
