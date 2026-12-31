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
	proof=OS.get_environment("LUNA_ECHO_PROOF")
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
	assert(ui.editor.visible and ui.editor.controls.has("SPELL_ENABLED_6"))
	await toggle(0);await toggle(6)
	var slider:HSlider=ui.editor.controls["SPELL_POWER_6"]
	var scroll:ScrollContainer=ui.editor._scroll
	scroll.ensure_control_visible(slider);await frames(3)
	slider.value=3
	await save_editor()
	assert(not ui.editor.visible and ws.magic.loadouts[Pair.DUPLICATE].slots==[6,1,2,3] and ws.magic.loadouts[Pair.DUPLICATE].powers[6]==3,str([ui.editor.validation_error,ui.editor.pending]))
	motion(cp);tap(KEY_F);await frames(3)
	click(ui.hud.spell_center(0));await frames(2)
	assert(ws.retained_body=="wand-copy" and g.spell==6 and g.time_echo.authorized())
	w.player.position=w.lake.gate_point()+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
	await frames(hz/3);tap(KEY_E);await frames(hz/3);assert(not w.lake.inside)
	w.player.position=preload("res://world/hybrid_stage.gd").ground_point(Vector2(640.,455.))+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
	await frames(hz/3)
	var b:RigidBody3D=g.foxes["MEADOWS_FOX"];var rid:RID=b.get_rid()
	b.record.set_parameter("ai_enabled",false)
	b.capture();await frames(2)
	var placed:=false
	for a in 12:
		var p:Vector3=w.player.position+Vector3(cos(a*TAU/12.),0,sin(a*TAU/12.))*.9
		p.y=w.stage.height_at(Vector2(p.x,p.z),-4.)
		if w.stage.is_walkable(p) and not w.stage.in_water(p) and b.release_at(p):placed=true;break
	assert(placed)
	await frames(hz/2)
	var count:int=g.releases
	await cast_at(b)
	assert(g.releases==count and g.time_echo.last_rejection=="history",str(g.time_echo.last_rejection))
	await frames(hz*4)
	var past:Vector3=b.global_position
	assert(g.world_history.count()>=4 and g.world_history.echo_position(b,3.).is_finite(),str([past,b.grounded,g.world_history.now,g.world_history.count(),g.world_history.echo_position(b,3.)]))
	# Reading a checkpoint returns independent decoded state; mutations to a
	# caller's copy cannot change the actual canonical history.
	var row:Dictionary=g.world_history.checkpoint(2.)
	assert(not row.is_empty() and not row.state.restore_ready and row.state.world.entities.size()>=4 and row.state.world.artifacts.size()>0)
	row.state.world.entities[0].health=-999
	assert(g.world_history.checkpoint(2.).state.world.entities[0].health>=0.)
	# Real impulse changes current position without changing identity.
	var axis:Vector3=Vector3(b.position.x-w.player.position.x,0.,b.position.z-w.player.position.z).normalized().rotated(Vector3.UP,PI*.5)
	b.sim_impulse((axis*3.4+Vector3.UP*5.)*b.mass)
	await frames(ceili(hz*.65))
	assert(b.global_position.distance_to(past)>.20,str([past,b.global_position,b.sim_velocity()]))
	b.damage(13)
	b.begin_recolor(Color("#72cc9e"),.4)
	var current:Vector3=b.global_position;var old_hp:int=b.hp
	var clock_before:float=g.world_clock.world_seconds
	var mana:float=g.mana
	var remembered:Vector3=g.world_history.echo_position(b,3.)
	assert(remembered.is_finite())
	await shot("03-before-echo")
	await cast_at(b)
	assert(g.releases==count+1 and g.time_echo.last_result.target==b.entity_id and g.mana<mana-17. and float(g.cooldowns[6])>4.8,str([g.releases,count,g.mana,mana,g.cooldowns[6],g.time_echo.last_rejection,g.time_echo.last_result,current,remembered,g.cursor_ray(w.camera.unproject_position(b.global_position+Vector3.UP*.36))]))
	assert(b.get_rid()==rid and b.hp==old_hp and b.paint_color==Color("#72cc9e") and b.global_position.distance_to(remembered)<.13 and g.world_clock.world_seconds>clock_before)
	await shot("04-after-echo")
	# Wait for the actual solver relocation to commit, plus a clean
	# three-second history window. Whether a sample straddles the transit
	# boundary is tick-rate dependent; never rely on a missing witness.
	for i in hz:
		if not b.portal_pending() and b.grounded:break
		await physics_frame
	assert(not b.portal_pending() and b.grounded)
	await frames(ceili(hz*3.4))
	# A fresh real body at the stored pose blocks the return without
	# resource or cooldown changes. Then a static wall blocks the path.
	b.sim_impulse((axis*3.4+Vector3.UP*5.)*b.mass)
	await frames(ceili(hz*.65))
	remembered=g.world_history.echo_position(b,3.)
	assert(remembered.is_finite() and b.global_position.distance_to(remembered)>.45,str([remembered,b.global_position,b.sim_velocity(),b.local_history_epoch,g.world_history.now]))
	var blocker:RigidBody3D=g.spawn_fox(remembered,{"ai_enabled":false})
	assert(is_instance_valid(blocker))
	await frames(3)
	g.cooldowns[6]=0.;g.mana=100.
	assert(g.world_history.echo_position(b,3.).is_finite(),str([b.global_position,remembered,g.world_history.now,b.local_history_epoch]))
	await cast_at(b)
	assert(g.releases==count+1 and g.time_echo.last_rejection=="occupied" and g.mana==100. and g.cooldowns[6]==0.,str([g.time_echo.last_rejection,g.time_echo.last_result]))
	g.foxes.erase(blocker.entity_id);blocker.queue_free();await frames(2)
	var wall:=StaticBody3D.new();wall.collision_layer=8;wall.collision_mask=0
	var shape:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(.1,.8,.65);shape.shape=box
	wall.add_child(shape);w.add_child(wall)
	var mid:Vector3=b.global_position.lerp(remembered,.5);wall.global_position=mid+Vector3.UP*.3
	wall.rotation.y=atan2((remembered-b.global_position).z,-(remembered-b.global_position).x)
	await frames(2);await cast_at(b)
	assert(g.releases==count+1 and g.time_echo.last_rejection in ["return_range_or_wall","range_or_wall"] and g.mana==100.,str(g.time_echo.last_rejection))
	wall.queue_free();await frames(2)
	# An actual short stow/release round-trip between samples invalidates
	# the process witness even if it is the very same RID and region.
	var at:Vector3=b.global_position
	assert(g.world_history.echo_position(b,3.).is_finite())
	b.capture();assert(b.release_at(at))
	assert(b.get_rid()==rid and not g.world_history.echo_position(b,3.).is_finite())
	await frames(2)
	g.cooldowns[6]=0.;g.mana=100.
	await cast_at(b)
	assert(g.releases==count+1 and g.time_echo.last_rejection=="history",str(g.time_echo.last_rejection))
	# Clock pacing changes sample cadence in real time, not simulation.
	var before_count:int=g.world_history.count()
	var before_time:float=g.world_history.now
	g.world_clock.set_pace_scale(.5);await frames(hz*2)
	assert(absf(g.world_history.now-before_time-1.)<.08 and g.world_history.count()-before_count<=1)
	g.world_clock.set_pace_scale(1.)
	print("PASS real physical wand profile/actual Shift+LKM, immutable shared checkpoints, true body-local return preserving RID/HP/recolor/time, custody roundtrip invalidation and simulation pacing ",hz)
	quit()
func cast_at(b:Node3D):
	var pos:=Vector2.INF
	for y:float in [.34,.58,.22,.46,.12]:
		for x:float in [0.,.10,-.10,.20,-.20]:
			var p:Vector2=w.camera.unproject_position(b.global_position+Vector3(x,y,0.))
			if g.cursor_ray(p,1|2|4).get("collider")==b:pos=p;break
		if pos.is_finite():break
	assert(pos.is_finite(),"actual body ray missing")
	motion(pos);key(KEY_SHIFT,true);button(pos,true);button(pos,false);key(KEY_SHIFT,false)
	await frames(2)
