extends SceneTree
# F5 real drag in lake, two actual rigid-body wand identities, existing
# editor and atomic four-slot validator, ordinary E exchange.
const Meadow=preload("res://meadow.tscn")
const Lake=preload("res://world/lake_stage.gd")
const Pair=preload("res://scripts/skeleton/wand_pair_2d.gd")
var w:Node
var g:Node
var inv:Node
var ws:Node
var ui:Node
var hz:=60
var proof:=""
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func key(k:Key,down:bool):
	var e:=InputEventKey.new();e.physical_keycode=k;e.keycode=k;e.pressed=down;root.push_input(e,true)
func tap(k:Key):
	key(k,true);key(k,false)
func motion(p:Vector2,held:=false):
	var e:=InputEventMouseMotion.new();e.position=p;e.button_mask=MOUSE_BUTTON_MASK_LEFT if held else 0;root.push_input(e,true)
func button(p:Vector2,down:bool):
	var e:=InputEventMouseButton.new();e.position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;root.push_input(e,true)
func click(p:Vector2):
	motion(p);button(p,true);button(p,false)
func shot(name:String):
	if proof.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame;await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(proof)
	assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func drag_wand(p:Vector2):
	var start:Vector2=ui.hud.tool_center()
	motion(start);button(start,true);motion(p,true);await frames(1)
	assert(inv.dragging_id=="wand")
	button(p,false);await frames(2)
	assert(inv.dragging_id.is_empty())
func aim_at(body_id:String)->Vector2:
	var b:RigidBody3D=inv.records[body_id].body
	for dy:float in [0.,.04,-.025]:
		var p:Vector2=w.camera.unproject_position(b.global_position+Vector3.UP*dy)
		if inv.pointed_tool(p)==body_id:return p
	assert(false,"Physical wand ray not found: "+body_id)
	return Vector2.INF
func save_editor():
	click(ui.editor.global_position+Vector2(226,ui.editor.size.y-41))
	await frames(2)
func toggle(id:int):
	var sw:CheckButton=ui.editor.controls["SPELL_ENABLED_"+str(id)]
	var scroll:ScrollContainer=ui.editor._scroll
	for attempt in 5:
		var area:=scroll.get_global_rect()
		var point:=sw.get_global_rect().get_center()
		if area.has_point(point):break
		scroll.scroll_vertical=maxi(0,roundi(scroll.scroll_vertical+point.y-area.get_center().y))
		await frames(3)
	assert(scroll.get_global_rect().has_point(sw.get_global_rect().get_center()),str([id,sw.get_global_rect(),scroll.get_global_rect(),scroll.scroll_vertical]))
	click(sw.get_global_rect().get_center());await frames(1)
func _near_body(body_id:String,offset:=.68):
	var b:RigidBody3D=inv.records[body_id].body
	for signum in [1.,-1.]:
		var p:Vector3=b.global_position+Vector3.RIGHT*offset*signum
		p.y=w.stage.height_at(Vector2(p.x,p.z),-4.)+.08
		if w.stage.is_walkable(p) and not w.stage.in_water(p):
			w.player.position=p;w.player.velocity=Vector3.ZERO
			await frames(5);return
	assert(false)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
	proof=OS.get_environment("LUNA_ILLUSION_PROOF")
	w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
	g=w.gameplay;preload("res://qa/legacy_wand_profile_fixture.gd").install(g);inv=g.inventory;ws=g.wands;ui=g.hud
	var orig:Dictionary=inv.records["wand"]
	var orig_rid:RID=orig.body.get_rid()
	var orig_model:Node3D=orig.model
	assert(ws.magic.slots==[0,1,2,3] and ui.magic.slots==[0,1,2,3] and not ws.duplicate_exists)
	# Existing Love Q visual-review shortcut remains temporary, not a
	# second physical loadout or unlocked hidden record.
	tap(KEY_Q);await frames(1);assert(g.spell==12 and ws.legacy_preview and ws.magic.slots==[0,1,2,3])
	tap(KEY_Q);await frames(1);assert(g.spell==0 and not ws.legacy_preview and ui.magic.slots==[0,1,2,3])
	g.select_spell(11);assert(g.spell==0 and not ws.magic.slots.has(11))
	await shot("01-original-four")
	# Enter the actual lake via E. Stand just on the dry side and dip the
	# real held wand in visible water by original active-slot drag.
	w.player.position=w.lake.gate_point()+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
	await frames(hz/3);tap(KEY_E);await frames(hz/3);assert(w.lake.inside)
	var shoreline:=Lake.shore_y(640.)
	w.player.position=Lake.ground_point(Vector2(640.,shoreline+12.))+Vector3.UP*.08;w.player.velocity=Vector3.ZERO
	await frames(hz/3)
	var wet:Vector2=w.camera.unproject_position(Lake.ground_point(Vector2(640.,shoreline-25.)))
	assert(ws._wet_point(wet).is_finite())
	await drag_wand(wet)
	assert(ws.duplicate_exists and inv.records.has("wand-copy") and inv.physical_carried("wand") and not inv.physical_carried("wand-copy"))
	var copy:Dictionary=inv.records["wand-copy"]
	var copy_rid:RID=copy.body.get_rid()
	var copy_model:Node3D=copy.model
	assert(copy_rid!=orig_rid and copy_model!=orig_model and g.held_mesh==orig_model)
	await frames(ceili(hz*.65));assert(inv._grounded(copy) and not w.stage.in_water(copy.body.position),str([copy.body.position,copy.body.linear_velocity,copy.body.get_contact_count(),w.stage.in_water(copy.body.position),inv._grounded(copy)]))
	assert(ws.magic.loadouts[Pair.DUPLICATE].slots==[0,1,2,3])
	await shot("02-lake-second-wand")
	# Second dip is refused without another entity or moving original.
	await drag_wand(wet)
	assert(ws.duplicate_exists and inv.records["wand-copy"].body.get_rid()==copy_rid and g.held_mesh==orig_model)
	await _near_body("wand-copy")
	var cp:=aim_at("wand-copy")
	# Authority comes from the held other physical wand, not a nearby
	# location, guessed identity or forged editor packet.
	ws.modes[Pair.ORIGINAL]="ORDINARY"
	click(cp);await frames(1);assert(not ui.editor.visible)
	ws.modes[Pair.ORIGINAL]="DEVELOPER"
	w.girl.rotation.y=atan2(inv.records["wand-copy"].body.global_position.x-w.player.global_position.x,inv.records["wand-copy"].body.global_position.z-w.player.global_position.z);tap(KEY_E);await frames(ceili(hz*2.7))
	assert(ui.editor.visible and ui.editor.id==Pair.DUPLICATE)
	assert(ui.editor.controls.has("SPELL_ENABLED_12") and ui.editor.controls.has("SPELL_ENABLED_11")==ws.supports_spell(11))
	if ws.supports_spell(11):assert(not ui.editor.controls["SPELL_ENABLED_11"].button_pressed)
	assert(not ws.commit_other(Pair.ORIGINAL,{"SPELL_ENABLED_0":false}))
	assert(not ws.commit_other(Pair.DUPLICATE,{"SPELL_ENABLED_999":true,"SPELL_ENABLED_0":false}))
	assert(ws.magic.loadouts[Pair.DUPLICATE].slots==[0,1,2,3])
	# Navigate real editor to Illusion; remove one elemental slot first.
	await toggle(0)
	await toggle(8);await save_editor()
	assert(ws.magic.loadouts[Pair.DUPLICATE].slots.has(8) and not ws.magic.loadouts[Pair.ORIGINAL].slots.has(8))
	motion(cp);tap(KEY_F);await frames(3);assert(ws.retained_body=="wand-copy")
	click(ui.hud.spell_center(0));await frames(2);assert(g.spell==8)
	# Return via the real gate; position fixtures only to establish clear geometry.
	w.player.position=w.lake.gate_point()+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/3);tap(KEY_E);await frames(hz/3);assert(not w.lake.inside)
	w.player.position=preload("res://world/hybrid_stage.gd").ground_point(Vector2(640,420))+Vector3.UP*.08;w.player.velocity=Vector3.ZERO
	await frames(hz/3)
	var lure:Vector3=w.player.position+Vector3(.80,0.,.35);lure.y=0.
	var fox:RigidBody3D=g.foxes["MEADOWS_FOX"]
	fox.global_position=lure+Vector3(.6,.10,.55);fox.linear_velocity=Vector3.ZERO;fox.sleeping=false
	var turtle:RigidBody3D=g.foxes.values()[1];turtle.global_position=lure+Vector3(-.5,.04,.65);turtle.linear_velocity=Vector3.ZERO
	turtle.apply_changes({"asleep":true});await frames(4)
	var initial:float=fox.position.distance_to(lure)
	var before:float=g.mana;var count:int=g.foxes.size()
	var p:Vector2=w.camera.unproject_position(lure)
	motion(p);key(KEY_SHIFT,true);await frames(1);click(p);key(KEY_SHIFT,false);await frames(4)
	assert(g.illusion_wand.remaining>0.,str([g.illusion_wand.remaining,g.spell,g.cursor_ray(p),lure,g.illusion_wand.authorized(),g.eyes_open(),g.modal(),g.hud.is_pointer_over_ui(p),w.player.position,w.stage.in_water(lure),g.illusion_wand.clear_line(w.player.global_position+Vector3.UP*.43,lure+Vector3.UP*.43),g.mana,g.cooldowns]))
	assert(g.mana<before-8. and g.foxes.size()==count and not (g.illusion_wand.visual is CollisionObject3D),str([g.mana,before,g.foxes.size(),count,g.illusion_wand.visual]))
	assert(fox.illusion_goal.is_finite() and not turtle.illusion_goal.is_finite())
	await frames(hz/2);await shot("01-illusion-actual")
	assert(fox.position.distance_to(lure)<initial-.05,str([initial,fox.position.distance_to(lure),fox.position,fox.grounded,fox.sleeping,fox.sim_velocity(),fox.collision_ready,fox.get_parameter("alive"),fox.get_parameter("ai_enabled"),fox.get_parameter("asleep"),fox.get_parameter("speed"),fox.illusion_goal,fox.freeze]))
	assert(g.illusion_wand.visual.visible)
	await frames(hz*6);assert(g.illusion_wand.remaining<=0. and not fox.illusion_goal.is_finite() and not is_instance_valid(g.illusion_wand.visual))
	print("PASS real physical secondary wand Illusion, ordinary fauna attraction, no collision/entity, expiry ",hz)
	quit()
