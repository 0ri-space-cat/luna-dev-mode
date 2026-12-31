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
	g=w.gameplay;ui=g.hud;fox=g.foxes.values()[0]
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
	await frames(ceili(.75*hz))
	assert(g.ice_ground.trace_count>0)
	await wait_melt()
	# Real fox contact and a grounded impact cluster; identity remains
	# unchanged and freeze duration comes from the existing spell contact.
	await ready_spell()
	var spot:Vector3=g.floor_point(w.player.global_position+Vector3(-1.75,0,-.4))
	assert(spot.is_finite() and fox.release_at(spot))
	fox.record.set_parameter("ai_enabled",false);fox.record.set_parameter("behavior_mode","IDLE")
	await frames(ceili(.22*hz))
	var contact:=cursor(fox.global_position+Vector3.UP*.43)
	assert(g.target_fox(contact)==fox)
	var impact_before:int=g.ice_ground.impact_count
	await short_at(contact)
	for i in hz:
		await physics_frame
		if g.last_spell_contact==fox.entity_id:break
	assert(g.last_spell_contact==fox.entity_id and fox.frozen>1.)
	assert(g.ice_ground.impact_count>impact_before)
	await frames(ceili(.18*hz))
	var impacts:Array=g.ice_ground.groups.values().filter(func(group):return group.impact)
	assert(impacts.size()>0 and impacts[0].parts.size()==8)
	assert(float(impacts[0].parts[0].length)>.65)
	assert(impacts[0].plate is MeshInstance3D and impacts[0].plate.mesh is ImmediateMesh)
	assert((impacts[0].plate_size as Vector3).x>.6 and (impacts[0].plate_size as Vector3).z>.5)
	for p in impacts[0].parts:
		assert(p.mesh is MeshInstance3D and p.mesh.mesh in [IceArt.crystal_mesh(0),IceArt.crystal_mesh(1),IceArt.crystal_mesh(2)])
	await shot("02-impact-growing-cluster")
	fox.capture()
	await wait_melt()
	# Held stream stays tied to the actual wand axis and leaves a row of
	# grounded crystalline trace groups. All dissolve after release.
	await ready_spell()
	target=cursor(w.player.global_position+Vector3(-2.,.76,-.45))
	var before_trace:int=g.ice_ground.trace_count
	await long_at(target)
	art=g.channel_fx.elemental_art
	assert(art.drawable and art.vapor_vertices>100 and art.particle_used>=20)
	# One short-width continuous core plus actual rounded snow billows:
	# no extra long helix/twin ribbon mesh sneaks back into the spell.
	assert(art.vapor_vertices<3500 and art.cloud_used>=12)
	assert(g.ice_ground.trace_count>before_trace and g.ice_ground.groups.size()>=4)
	var traces:Array=g.ice_ground.groups.values().filter(func(group):return not group.impact)
	assert(traces.size()>=4)
	for trace in traces:
		assert(trace.plate is MeshInstance3D and trace.plate.mesh is ImmediateMesh)
		assert((trace.plate_size as Vector3).x>g.ice_ground.SPACING and (trace.plate_size as Vector3).z>.25)
	assert(art.drawn_start.distance_to(g._muzzle(g.tool_aim))<.035)
	assert(art.drawn_axis.dot((g.held_mesh.global_basis*g.Grip.WAND_EMITTER).normalized())>.98)
	await shot("03-held-snow-helix")
	var diagonal:=cursor(w.player.global_position+Vector3(-.8,.76,-2.0))
	motion(diagonal);await frames(ceili(.26*hz))
	assert(art.drawn_axis.dot((g.held_mesh.global_basis*g.Grip.WAND_EMITTER).normalized())>.98)
	await shot("04-held-diagonal")
	await stop(diagonal);await shot("05-ground-trail-after-release")
	await wait_melt()
	await ready_spell()
	tap(KEY_SPACE);await frames(ceili(.08*hz))
	var down:=cursor(w.player.global_position+Vector3(-1.5,-.60,-.24))
	motion(down);key(KEY_SHIFT,true);button(down,true)
	for i in hz:
		await physics_frame
		if g.cast_channel and is_instance_valid(g.channel_fx):break
	await process_frame
	assert(g.channel_fx.elemental_art.drawable)
	assert(g.channel_fx.elemental_art.drawn_axis.y<-.01)
	await shot("06-air-snow-helix")
	await stop(down)
	await wait_melt()
	print("PASS ice: single swept bevel crystal, original freeze, 8-part physical contact art, turbulent snow volume and lead point, clipped aim, ground traces dissolve")
	quit()
