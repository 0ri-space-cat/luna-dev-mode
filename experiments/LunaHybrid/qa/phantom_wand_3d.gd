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
	assert(ui.editor._scroll.get_global_rect().has_point(sw.get_global_rect().get_center()),str([id,sw.get_global_rect(),ui.editor._scroll.get_global_rect()]))
	click(sw.get_global_rect().get_center());await process_frame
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
	proof=OS.get_environment("LUNA_PHANTOM_PROOF")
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
	assert(not ws.commit_other(Pair.DUPLICATE,{"SPELL_ENABLED_99":true,"SPELL_ENABLED_0":false}))
	assert(ws.magic.loadouts[Pair.DUPLICATE].slots==[0,1,2,3])
	# Physical editor, one slot only.
	toggle(0)
	var sw:CheckButton=ui.editor.controls["SPELL_ENABLED_9"]
	ui.editor._scroll.ensure_control_visible(sw);await process_frame
	toggle(9);await save_editor()
	assert(ws.magic.loadouts[Pair.DUPLICATE].slots.has(9) and not ws.magic.loadouts[Pair.ORIGINAL].slots.has(9))
	motion(cp);tap(KEY_F);await frames(3);assert(ws.retained_body=="wand-copy")
	click(ui.hud.spell_center(0));await frames(2);assert(g.spell==9)
	w.player.position=w.lake.gate_point()+Vector3.UP*.1;w.player.velocity=Vector3.ZERO;await frames(hz/3);tap(KEY_E);await frames(hz/3);assert(not w.lake.inside)
	w.player.position=preload("res://world/hybrid_stage.gd").ground_point(Vector2(640,420))+Vector3.UP*.08;w.player.velocity=Vector3.ZERO
	# Keep ordinary animals away from the test path, without changing their IDs.
	for body in g.foxes.values():
		body.apply_changes({"ai_enabled":false});body.global_position=preload("res://world/hybrid_stage.gd").ground_point(Vector2(400.+float(body.get_instance_id()%5)*15.,400.))+Vector3.UP*.1
	tap(KEY_2);await frames(hz/2)
	var origin:Vector3=w.player.global_position
	var initial_camera:Vector3=w.camera.position
	var ordinary:=wall(origin+Vector3(.4,.45,0.),true,1)
	var solid:=wall(origin+Vector3(1.3,.45,0.),false,1)
	await frames(2)
	var before:float=g.mana;var count:int=g.foxes.size()
	# Q explicitly self-casts even when cursor is over UI.
	motion(ui.hud.tool_center());key(KEY_SHIFT,true);await frames(1);tap(KEY_Q);key(KEY_SHIFT,false);await frames(2)
	assert(g.phantom_wand.active(),str([g.spell,ws.magic.selected,g.phantom_wand.authorized(),w.player.is_on_floor(),g.mana]))
	assert(g.mana<before-13. and not (g.phantom_wand.visual is CollisionObject3D))
	key(KEY_D,true);await frames(ceili(hz*.75));key(KEY_D,false)
	assert(g.phantom_wand.active() and g.phantom_wand.point.x>origin.x+.48,str([g.phantom_wand.point,origin]))
	assert(w.player.position.distance_to(origin)<.02 and g.foxes.size()==count)
	assert(w.camera.position.distance_to(initial_camera)>.025)
	await shot("01-phantom-scout")
	key(KEY_RIGHT,true);await frames(ceili(hz*.8));key(KEY_RIGHT,false)
	assert(g.phantom_wand.active() and g.phantom_wand.point.x<origin.x+1.3 and g.phantom_wand.point.x>origin.x+1.1,str(g.phantom_wand.point))
	for action:Key in [KEY_E,KEY_H,KEY_1,KEY_SPACE,KEY_M,KEY_TAB,KEY_ENTER,KEY_V,KEY_R,KEY_4]:tap(action)
	await frames(2)
	assert(g.phantom_wand.active() and not ui.editor.visible and not ui.hud.map_large and not ui.hud.wheel_open and g.spell==9 and g.active_tool=="wand" and g.eyes_open() and w.player.position.distance_to(origin)<.02)
	tap(KEY_ESCAPE);await frames(2)
	assert(not g.phantom_wand.active() and not is_instance_valid(g.phantom_wand.visual) and not paused and w.camera.position.distance_to(initial_camera)<.06)
	ordinary.queue_free();solid.queue_free();await frames(2)
	# Next cast with explicit layer-8 protected barrier, deliberately mistagged.
	var boundary:=wall(origin+Vector3(.42,.45,0.),true,8)
	g.cooldowns[9]=0.;g.mana=100.;await frames(2)
	motion(w.camera.unproject_position(origin+Vector3.UP*.5));key(KEY_SHIFT,true);await frames(1);click(w.camera.unproject_position(origin+Vector3.UP*.5));key(KEY_SHIFT,false);await frames(2)
	assert(g.phantom_wand.active())
	key(KEY_D,true);await frames(hz/2);key(KEY_D,false)
	assert(g.phantom_wand.point.x<origin.x+.42)
	boundary.queue_free();await frames(2)
	# Sim clock slows to minimum real shipped supported pace. Projection
	# still expires in five real seconds (not fifty simulated seconds).
	assert(g.world_clock.set_pace_scale(.1));await frames(hz*5)
	assert(not g.phantom_wand.active() and w.player.position.distance_to(origin)<.02)
	assert(g.world_clock.set_pace_scale(1.))
	print("PASS real physical secondary wand Phantom, tagged ordinary geometry, solid/protected barriers, WASD/arrows, action ownership, camera/escape and real expiry ",hz)
	quit()
func wall(at:Vector3,permeable:bool,layer:int)->StaticBody3D:
	var b:=StaticBody3D.new();b.name="QAOrdinaryWall";b.collision_layer=layer;b.collision_mask=0;b.set_meta(&"phantom_permeable",permeable)
	var c:=CollisionShape3D.new();var shape:=BoxShape3D.new();shape.size=Vector3(.12,.9,1.3);c.shape=shape;b.add_child(c);w.add_child(b);b.global_position=at
	return b
