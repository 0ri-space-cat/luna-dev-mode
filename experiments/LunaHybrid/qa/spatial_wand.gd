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
	proof=OS.get_environment("LUNA_SPATIAL_PROOF")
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
	# Authorize through the actual editor, not by changing a bank in QA.
	w.girl.rotation.y=atan2(inv.records["wand-copy"].body.global_position.x-w.player.global_position.x,inv.records["wand-copy"].body.global_position.z-w.player.global_position.z);tap(KEY_E);await frames(ceili(hz*2.7))
	assert(ui.editor.visible and ui.editor.controls.has("SPELL_ENABLED_4") and ui.editor.controls.has("SPELL_ENABLED_5"))
	await toggle(0);await toggle(1);await toggle(4);await toggle(5)
	var slider:HSlider=ui.editor.controls["SPELL_POWER_4"]
	var scroll:ScrollContainer=ui.editor._scroll
	scroll.scroll_vertical=maxi(0,roundi(slider.get_parent().position.y-scroll.size.y*.42));await frames(2)
	slider.value=135
	await shot("03-spatial-editor")
	await save_editor()
	assert(not ui.editor.visible and ws.magic.loadouts[Pair.DUPLICATE].slots==[4,5,2,3])
	assert(ws.magic.loadouts[Pair.DUPLICATE].powers[4]==135 and ws.magic.loadouts[Pair.ORIGINAL].powers[4]==120)
	motion(cp);tap(KEY_F);await frames(3)
	click(ui.hud.spell_center(0));await frames(2)
	assert(ws.retained_body=="wand-copy" and g.spell==4 and g.spatial_wand.authorized(4))
	# Establish clean dry bank with the two real wand identities retained.
	var start:=Lake.ground_point(Vector2(640.,Lake.shore_y(640.)+105.))
	w.player.global_position=start+Vector3.UP*.045;w.player.velocity=Vector3.ZERO
	await frames(5)
	var d:=_dry_destination(.90)
	assert(d.is_finite())
	var p:Vector2=w.camera.unproject_position(d)
	var before:int=g.releases
	var mana:float=g.mana
	var origin:Vector3=w.player.global_position
	g.click_goal=origin+Vector3.RIGHT*.4;g.click_run=true
	await cast(p)
	assert(g.releases==before+1 and g.mana<mana and g.cooldowns[4]>2.5,str([g.releases,g.spatial_wand.last_rejection,g.spatial_wand.last_result]))
	assert(w.player.global_position.distance_to(d)<.15 and not g.click_goal.is_finite() and not g.click_run)
	await shot("04-blink-arrival")
	var last:Vector3=w.player.global_position
	await cast(w.camera.unproject_position(origin))
	assert(g.releases==before+1 and w.player.global_position.distance_to(last)<.15)
	g.cooldowns[4]=0.
	# Reject visible wet floor rather than substituting a hidden lower hit.
	var edge:=Lake.ground_point(Vector2(640.,Lake.shore_y(640.)+34.))
	w.player.global_position=edge+Vector3.UP*.04;w.player.velocity=Vector3.ZERO;await frames(4)
	var wet_at:=Lake.ground_point(Vector2(640.,Lake.shore_y(640.)-8.))
	var wp:Vector2=w.camera.unproject_position(wet_at)
	await cast(wp)
	assert(g.releases==before+1 and g.spatial_wand.last_rejection in ["support","range","surface"],str([g.spatial_wand.last_result,g.spatial_wand.last_rejection]))
	# Grounded ordinary actual fox, same RID and entity record.
	w.player.global_position=start+Vector3.UP*.04;w.player.velocity=Vector3.ZERO;await frames(4)
	var fox:RigidBody3D=g.foxes["MEADOWS_FOX"]
	fox.record.set_parameter("behavior_mode","IDLE");fox.record.set_parameter("ai_enabled",false)
	fox.capture();await frames(3)
	var target:=_dry_destination(.92)
	assert(target.is_finite() and fox.release_at(target))
	await frames(ceili(hz*.35))
	var screen:=_fox_screen(fox)
	assert(screen.is_finite())
	# BLINK on a nearer actual occupied silhouette is not offered a lower point.
	await cast(screen)
	assert(g.releases==before+1 and g.spatial_wand.last_rejection=="surface")
	click(ui.hud.spell_center(1));await frames(2)
	assert(g.spell==5 and g.spatial_wand.authorized(5))
	var luna_pos:Vector3=w.player.global_position
	var fox_pos:Vector3=fox.global_position
	var rid:RID=fox.get_rid();var identity=fox.record;var size_before:float=fox.size_current
	await cast(screen)
	assert(g.releases==before+2 and g.spatial_wand.last_result.target==fox.entity_id,str([g.releases,g.spatial_wand.last_rejection,luna_pos,fox_pos]))
	await frames(3)
	assert(w.player.global_position.distance_to(fox_pos)<.15 and fox.global_position.distance_to(luna_pos)<.20,str([w.player.global_position,fox_pos,fox.global_position,luna_pos]))
	assert(fox.get_rid()==rid and fox.record==identity and is_equal_approx(fox.size_current,size_before))
	await shot("05-swap-result")
	g.cooldowns[5]=0.;fox.capture();await frames(3)
	await cast(screen);assert(g.releases==before+2)
	# Dry, clear support but ray too distant with actual profile settings.
	click(ui.hud.spell_center(0));await frames(2);g.cooldowns[4]=0.
	var distant:=_dry_destination(2.2);assert(distant.is_finite())
	await cast(w.camera.unproject_position(distant))
	assert(g.releases==before+2 and g.spatial_wand.last_rejection=="range",g.spatial_wand.last_rejection)
	# A layer-8 non-visible perimeter between camera-visible ground points:
	# true full capsule sweep prevents passing through it. Test-only body,
	# not shipped map content.
	var near:=_dry_destination(.90);assert(near.is_finite())
	var block:=StaticBody3D.new();block.collision_layer=8;block.collision_mask=0
	var bc:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(.09,.8,.60);bc.shape=box
	block.add_child(bc);w.add_child(block)
	block.global_position=(w.player.global_position+near)*.5+Vector3.UP*.43
	await frames(2)
	var screen_near:Vector2=w.camera.unproject_position(near)
	var mana_before:float=g.mana
	await cast(screen_near)
	assert(g.releases==before+2 and g.mana>=mana_before and g.spatial_wand.last_rejection=="path",str([g.spatial_wand.last_result,g.spatial_wand.last_rejection]))
	block.queue_free();await frames(2)
	# Valid landing cannot fit if a non-pickable static obstacle occupies
	# headroom there, even though its visible floor ray remains valid.
	var roof:=StaticBody3D.new();roof.collision_layer=8;roof.collision_mask=0
	var rc:=CollisionShape3D.new();var slab:=BoxShape3D.new();slab.size=Vector3(.55,.14,.55);rc.shape=slab;roof.add_child(rc);w.add_child(roof)
	roof.global_position=near+Vector3.UP*.59
	await frames(2);await cast(screen_near)
	assert(g.releases==before+2 and g.spatial_wand.last_rejection=="occupied",g.spatial_wand.last_rejection)
	roof.queue_free();await frames(2)
	# A valid target cannot spend mana when the caster lacks the cost.
	g.mana=11.0
	await cast(screen_near)
	assert(g.releases==before+2 and g.cooldowns[4]==0.)
	print("PASS actual F5 BLINK and SWAP, physical slots and range power, water, occupied, path, cooldown, range and mana rejection, same body RID ",hz)
	quit()

func cast(screen:Vector2):
	motion(screen);key(KEY_SHIFT,true);button(screen,true);button(screen,false);key(KEY_SHIFT,false)
	await frames(3)

func _dry_destination(radius:float)->Vector3:
	var at:Vector3=w.player.global_position
	for i in 12:
		var angle:=TAU*float(i)/12.
		var p:=at+Vector3(cos(angle)*radius,0.,sin(angle)*radius)
		p.y=w.stage.height_at(Vector2(p.x,p.z),-4.)
		var screen:Vector2=w.camera.unproject_position(p)
		if not root.get_visible_rect().has_point(screen) or ui.is_pointer_over_ui(screen):continue
		var h:Dictionary=g.cursor_ray(screen,1|2|4)
		if h.is_empty() or not h.collider is StaticBody3D or h.position.distance_to(p)>.08:continue
		var exclusions:Array[RID]=[w.player.get_rid()]
		var a:bool=g.spatial_wand._dry_support(w.collider.shape,p+Vector3.UP*.045,exclusions);var b:bool=g.spatial_wand._space(w.collider.shape,p+Vector3.UP*.045,exclusions);var c:bool=g.spatial_wand._clear_path(w.collider.shape,at,p+Vector3.UP*.045,exclusions)
		if a and b and c:return p
	return Vector3.INF

func _fox_screen(fox:RigidBody3D)->Vector2:
	for f:float in [.58,.48,.68,.38]:
		var p:Vector2=w.camera.unproject_position(fox.global_position+Vector3.UP*fox.collider.shape.height*f)
		if g.cursor_ray(p,1|2|4).get("collider")==fox and not ui.is_pointer_over_ui(p):return p
	return Vector2.INF
