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
	proof=OS.get_environment("LUNA_STASIS_PROOF")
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

	await _near_body("wand-copy")
	var cp:=aim_at("wand-copy")
	w.girl.rotation.y=atan2(inv.records["wand-copy"].body.global_position.x-w.player.global_position.x,inv.records["wand-copy"].body.global_position.z-w.player.global_position.z);tap(KEY_E);await frames(ceili(hz*2.7))
	assert(ui.editor.visible and ui.editor.controls.has("SPELL_ENABLED_7"))
	await toggle(0);await toggle(7);await save_editor()
	assert(not ui.editor.visible and ws.magic.loadouts[Pair.DUPLICATE].slots==[7,1,2,3],str([ui.editor.validation_error,ui.editor.pending]))
	motion(cp);tap(KEY_F);await frames(3)
	assert(ws.retained_body=="wand-copy")
	click(ui.hud.spell_center(0));await frames(2);assert(g.spell==7)
	w.player.position=w.lake.gate_point()+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
	await frames(hz/3);tap(KEY_E);await frames(hz/3);assert(not w.lake.inside)
	w.player.position=w.start_pos+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
	await frames(hz/3)
	var b:RigidBody3D=g.foxes["MEADOWS_FOX"];var rid:RID=b.get_rid()
	b.record.set_parameter("ai_enabled",false)
	b.capture();await frames(2)
	var placed:=false
	for a in 12:
		var p:Vector3=w.player.position+Vector3(cos(a*TAU/12.),0,sin(a*TAU/12.))*1.15
		p.y=w.stage.height_at(Vector2(p.x,p.z),-4.)
		if w.stage.is_walkable(p) and not w.stage.in_water(p) and b.release_at(p):placed=true;break
	assert(placed)
	await frames(5)
	b.sim_impulse(Vector3(.9,4.4,0.)*b.mass)
	await frames(ceili(hz*.05))
	var target:Vector2=w.camera.unproject_position(b.global_position+Vector3.UP*.34)
	var hp:int=g.releases
	var mana:float=g.mana
	motion(target);key(KEY_SHIFT,true);button(target,true);button(target,false);key(KEY_SHIFT,false)
	await frames(2)
	assert(g.temporal_wand.active==b and b.in_stasis() and b.freeze and b.get_rid()==rid,str([g.cursor_ray(target),b.global_position, w.player.global_position,g.mana,g.spell,g.temporal_wand.active]))
	assert(g.releases==hp+1 and g.mana<mana-15. and float(g.cooldowns[7])>5.8)
	var at:Vector3=b.global_position;var vel:Vector3=b.stasis_velocity
	assert(vel.y>1. and absf(vel.x)>.1,str([vel,at,b.position]))
	await shot("03-airborne")
	b.sim_impulse(Vector3(15,9,0));b.apply_central_impulse(Vector3(15,9,0));b.capture();b.begin_portal_route()
	await frames(hz/2)
	assert(b.global_position.distance_to(at)<.03 and not b.stored and not b.portal_pending() and b.collision_layer==4)
	var remaining:float=b.magic_stasis_remaining
	g.world_clock.set_pace_scale(.5);await frames(hz/2)
	assert(absf((remaining-b.magic_stasis_remaining)-.25)<.09 and b.stasis_velocity==vel)
	g.world_clock.set_pace_scale(1.)
	await shot("04-local-time")
	while b.in_stasis():await frames(1)
	assert(b.get_rid()==rid and not b.freeze and b.sim_velocity().y>1.,str(b.sim_velocity()))
	await frames(ceili(hz*.09))
	assert(b.global_position.distance_to(at)>.035,str([at,b.global_position,b.sim_velocity(),b.freeze]))
	await shot("05-resumed")
	print("PASS Stasis authentic physical duplicate edit, Shift+LKM, one real RID/hit, frozen position, capture/portal rejection, canonical momentum, local duration and release ",hz)
	quit()
