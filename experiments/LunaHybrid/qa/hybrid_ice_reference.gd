extends SceneTree
# Actual F5 entry, captured UI gestures, swept physical contact and native art.
const Meadow=preload("res://meadow.tscn")
const IceArt=preload("res://mechanics/element_ice_3d.gd")
var w:Node
var g:Node
var ui:CanvasLayer
var fox:RigidBody3D
var hz:=60
var proof:=""
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func key(k:Key,down:bool):
	var e:=InputEventKey.new();e.keycode=k;e.physical_keycode=k;e.pressed=down
	root.push_input(e,true)
func tap(k:Key):key(k,true);key(k,false)
func motion(p:Vector2):
	var e:=InputEventMouseMotion.new();e.position=p;root.push_input(e,true)
func button(p:Vector2,down:bool):
	var e:=InputEventMouseButton.new();e.position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=down;root.push_input(e,true)
func click(p:Vector2):motion(p);button(p,true);button(p,false)
func shot(name:String):
	if proof.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame;await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(proof)
	assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func cursor(p:Vector3)->Vector2:return w.camera.unproject_position(p)
func ready_spell():
	g.cancel_pointer()
	w.player.position=w.start_pos;w.player.velocity=Vector3.ZERO
	g.mana=100.;g.cooldowns.clear();g.select_tool("wand")
	click(ui.hud.spell_center(1));await frames(ceili(.24*hz))
	assert(g.spell==1)
func short_at(p:Vector2):
	var previous:int=g.releases
	motion(p);key(KEY_SHIFT,true);await frames(ceili(.19*hz))
	button(p,true);button(p,false);key(KEY_SHIFT,false)
	for i in hz:
		await physics_frame
		if g.releases>previous:break
	assert(g.releases==previous+1 and g.mana<100. and g.cooldowns[1]>0.)
func long_at(p:Vector2):
	motion(p);key(KEY_SHIFT,true);await frames(ceili(.19*hz));button(p,true)
	for i in hz:
		await physics_frame
		if g.cast_channel and is_instance_valid(g.channel_fx):break
	await frames(ceili(.20*hz))
	assert(g.cast_channel and g.cast_id==1)
func stop(p:Vector2):
	button(p,false);key(KEY_SHIFT,false);await frames(2)
	assert(not g.cast_channel and not g.cast_button)
func wait_melt():
	await frames(ceili(1.45*hz))
	assert(g.ice_ground.groups.is_empty())
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
	proof=OS.get_environment("LUNA_ICE_PROOF")
	w=Meadow.instantiate();root.add_child(w);current_scene=w
	await frames(hz/2)
	g=w.gameplay;preload("res://qa/legacy_wand_profile_fixture.gd").install(g);ui=g.hud;fox=g.foxes.values()[0]
	for b in g.foxes.values():b.capture()
	await ready_spell()
	var target:=cursor(w.player.global_position+Vector3(-2.,.76,-.45))
	await short_at(target)
	await frames(ceili(.16*hz))
	assert(g.projectiles.size()==1)
	var row:Dictionary=g.projectiles[0]
	var art:Node3D=row.node.elemental_art
	var live:Array=art.pool.filter(func(n):return n.visible)
	assert(live.size()==1 and live[0].mesh==IceArt.crystal_mesh())
	# The single mesh is a genuinely richer faceted solid, not several
	# independent primitive needles or a color-only change to the old gem.
	assert((live[0].mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()>300)
	assert((live[0].material_override as ShaderMaterial).next_pass!=null)
	assert(art.drawn_start.distance_to(art.drawn_end)>.65)
	assert(live[0].global_basis.z.normalized().dot((row.vel as Vector3).normalized())>.999)
	assert(art.drawn_end.distance_to(row.pos)<6./hz+.04, str([art.drawn_end,row.pos]))
	assert(live[0].mesh.get_aabb().size.x>.1 and live[0].mesh.get_aabb().size.y>.1 and live[0].mesh.get_aabb().size.z>.9)
	await shot("01-short-single-crystal")
	var start:Vector3=row.node.launch
	# physics_frame is emitted before the next simulation tick.
	await physics_frame
	var previous:Vector3=row.pos
	var furthest:=0.
	for i in 3*hz:
		await physics_frame
		if g.projectiles.is_empty():break
		assert(previous.distance_to(row.pos)>.01,"stalled shard")
		previous=row.pos
		furthest=start.distance_to(previous)
	assert(furthest>g.SPELL_REACH and g.projectiles.is_empty(),str(["flight to physical perimeter",furthest]))
	assert(g.ice_ground.groups.is_empty() and g.ice_ground.trace_count==0)
	# Real creature contact produces a translucent enclosure, not ground art.
	for creature in g.foxes.values():
		await ready_spell()
		var spot:Vector3=g.floor_point(w.player.global_position+Vector3(-1.75,0,-.4))
		assert(spot.is_finite() and creature.release_at(spot))
		creature.record.set_parameter("ai_enabled",false);creature.record.set_parameter("behavior_mode","IDLE")
		await frames(ceili(.22*hz))
		var contact:=cursor(creature.global_position+Vector3.UP*(.40*creature.size_current))
		assert(g.target_fox(contact)==creature)
		var hp:int=creature.hp
		await short_at(contact)
		for i in hz:
			await physics_frame
			if g.last_spell_contact==creature.entity_id:break
		assert(g.last_spell_contact==creature.entity_id and creature.frozen>1.)
		await frames(ceili(.18*hz))
		assert(g.ice_ground.groups.is_empty() and g.ice_prisons.has(creature.entity_id))
		var prison:Node3D=g.ice_prisons[creature.entity_id]
		assert(prison.visible and prison.shell.mesh is ImmediateMesh and prison.shell.mesh.get_aabb().size.y>2.)
		assert(prison.material.get_shader_parameter("opacity")>.85)
		assert(creature.hp==hp and prison.target==creature and prison.bounds.size.length()>.5)
		await shot("02-frozen-"+creature.species)
		await frames(ceili(3.1*hz))
		assert(creature.frozen<=0. and not g.ice_prisons.has(creature.entity_id))
		creature.capture()
	# Ordinary held cast maintains the already accepted volume and wand axis
	# but does not deposit any ice on the terrain below its travel.
	await ready_spell()
	target=cursor(w.player.global_position+Vector3(-2.,.76,-.45))
	await long_at(target)
	art=g.channel_fx.elemental_art
	assert(art.drawable and art.vapor_vertices>100 and art.particle_used>=20)
	assert(art.vapor_vertices<3500 and art.cloud_used>=12)
	for particle in art.particle_nodes:
		if particle.visible:assert(particle.mesh==art.flake_shape,"unexpected held crystal")
	assert(g.ice_ground.groups.is_empty() and g.ice_ground.trace_count==0)
	assert(art.drawn_start.distance_to(g._muzzle(g.tool_aim))<.035)
	assert(art.drawn_axis.dot((g.held_mesh.global_basis*g.Grip.WAND_EMITTER).normalized())>.98)
	await shot("03-held-air-no-trace")
	await stop(target)
	# True screen ground aims: choose a near foreground point with physical support.
	await ready_spell()
	var origin:Vector3=w.player.global_position
	var floor:Vector3=g.floor_point(origin+Vector3(-1.4,0.,.9))
	var ground_cursor:=cursor(floor)
	assert(g.spell_aim(ground_cursor).distance_to(floor)<.08,str([floor,g.spell_aim(ground_cursor)]))
	await short_at(ground_cursor)
	await frames(ceili(.64*hz))
	assert(g.ice_ground.impact_count>0 and g.ice_ground.groups.size()>0)
	await shot("04-short-ground-contact")
	await wait_melt()
	# Move the cursor in a curved L through actual ground points. Consecutive
	# physical ray endpoints create a connected, naturally varying pattern.
	await ready_spell()
	await long_at(ground_cursor)
	assert(g.ice_ground.trace_count>0 and g.ice_paint_previous.is_finite())
	var paint_end:=ground_cursor
	for off in [Vector3(-1.58,0.,1.02),Vector3(-1.75,0.,1.16),Vector3(-1.88,0.,1.32),Vector3(-1.80,0.,1.52),Vector3(-1.60,0.,1.64),Vector3(-1.39,0.,1.72),Vector3(-1.18,0.,1.76),Vector3(-.96,0.,1.72),Vector3(-.78,0.,1.65)]:
		var p:Vector3=g.floor_point(origin+off)
		paint_end=cursor(p)
		motion(paint_end);await frames(maxi(1,ceili(.055*hz)))
	assert(g.ice_ground.groups.size()>=4,str(g.ice_ground.groups.size()))
	var traces:Array=g.ice_ground.groups.values()
	for trace in traces:
		assert(not trace.impact and trace.plate is MeshInstance3D and trace.plate.mesh is ImmediateMesh)
		assert((trace.plate_size as Vector3).x>g.ice_ground.SPACING)
		assert(absf(trace.node.global_position.y-floor.y)<.2)
	await stop(paint_end);await shot("05-drawn-ground-pattern")
	await wait_melt()
	await ready_spell()
	tap(KEY_SPACE);await frames(ceili(.08*hz))
	var down:=cursor(w.player.global_position+Vector3(-1.5,-.60,-.24))
	motion(down);key(KEY_SHIFT,true);button(down,true)
	for i in hz:
		await physics_frame
		if g.cast_channel and is_instance_valid(g.channel_fx):break
	await process_frame
	assert(g.channel_fx.elemental_art.drawable and g.channel_fx.elemental_art.drawn_axis.y<-.01)
	await shot("06-air-snow-downward")
	await stop(down);await wait_melt()
	print("PASS ice: real swept prism, direct creature prisons and thaw, free-space beam no trail, actual floor contact and connected painted pattern")
	quit()
