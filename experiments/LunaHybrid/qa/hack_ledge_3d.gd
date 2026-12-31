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
var fx:Node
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
func support(center:Vector3,size:Vector3,label:String)->StaticBody3D:
	var b:=StaticBody3D.new();b.name=label;b.collision_layer=1;b.collision_mask=0
	var c:=CollisionShape3D.new();var sh:=BoxShape3D.new();sh.size=size;c.shape=sh;b.add_child(c)
	var m:=MeshInstance3D.new();var q:=BoxMesh.new();q.size=size;m.mesh=q
	var mat:=StandardMaterial3D.new();mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.albedo_color=Color("#a697c4");m.material_override=mat;b.add_child(m);w.add_child(b);b.global_position=center
	return b
func point(body:Node3D)->Vector2:
	for f:float in [.58,.48,.68,.38,.77]:
		var p:Vector2=w.camera.unproject_position(body.global_position+Vector3.UP*body.collider.shape.height*f)
		if root.get_visible_rect().has_point(p) and not ui.is_pointer_over_ui(p) and g.cursor_ray(p).get("collider")==body:return p
	return Vector2.INF
func firing(p:Vector2):
	motion(p);key(KEY_SHIFT,true);await frames(ceili(.19*hz));button(p,true);button(p,false);key(KEY_SHIFT,false)
func launch()->bool:
	for i in hz:
		await physics_frame
		if is_instance_valid(fx.shot):return true
	return false
func finish():
	for i in hz*2:
		await physics_frame
		if not is_instance_valid(fx.shot):break
	await frames(3)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_HACK_LEDGE_PROOF")
	w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
	g=w.gameplay;inv=g.inventory;ws=g.wands;ui=g.hud;fx=g.hidden_hack
	var base:Vector3=w.player.global_position
	var fox:RigidBody3D=g.foxes["MEADOWS_FOX"]
	for b in g.foxes.values():b.capture()
	# Actual physical duplicate and UI slot authorization, not hidden fixture.
	w.player.position=w.lake.gate_point()+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
	await frames(hz/3);tap(KEY_E);await frames(hz/3);assert(w.lake.inside)
	var shoreline:=Lake.shore_y(640.)
	w.player.position=Lake.ground_point(Vector2(640.,shoreline+12.))+Vector3.UP*.08;w.player.velocity=Vector3.ZERO
	await frames(hz/3)
	var wet:Vector2=w.camera.unproject_position(Lake.ground_point(Vector2(640.,shoreline-25.)))
	assert(ws._wet_point(wet).is_finite());await drag_wand(wet)
	assert(ws.duplicate_exists and inv.physical_carried("wand") and not inv.physical_carried("wand-copy"))
	await frames(ceili(hz*.65));await _near_body("wand-copy")
	var cp:=aim_at("wand-copy");w.girl.rotation.y=atan2(inv.records["wand-copy"].body.global_position.x-w.player.global_position.x,inv.records["wand-copy"].body.global_position.z-w.player.global_position.z);tap(KEY_E);await frames(ceili(hz*2.7));assert(ui.editor.visible and ui.editor.id==Pair.DUPLICATE)
	var free_spell:int=ws.magic.loadouts[Pair.DUPLICATE].slots[3]
	await toggle(free_spell);await toggle(11);await save_editor();assert(not ui.editor.visible and ws.magic.loadouts[Pair.DUPLICATE].slots.has(11))
	motion(cp);tap(KEY_F);await frames(3);assert(ws.retained_body=="wand-copy" and inv.physical_carried("wand-copy"))
	var slot:int=ws.magic.slots.find(11);click(ui.hud.spell_center(slot));await frames(2);assert(g.spell==11 and fx.authorized() and fx.profile_fixture==null)
	await clone_check()
	g.mana=100.;g.cooldowns.clear()
	w.player.position=w.lake.gate_point()+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
	await frames(hz/3);tap(KEY_E);await frames(hz/3);assert(not w.lake.inside)
	w.player.position=base+Vector3.UP*.05;w.player.velocity=Vector3.ZERO;await frames(hz/3)
	base=w.player.global_position
	fox.record.set_parameter("behavior_mode","IDLE");fox.record.set_parameter("ai_enabled",false)
	# Nearby ordinary edit genuinely works through the same actual input.
	var pos:=Vector3.INF
	for i in 12:
		var d:=TAU*float(i)/12.;var at:=base+Vector3(cos(d),0.,sin(d))*.85;at.y=w.stage.height_at(Vector2(at.x,at.z),-4.)
		if w.stage.is_walkable(at) and not w.stage.in_water(at) and fox.release_at(at):pos=at;break
	assert(pos.is_finite());await frames(hz/3)
	var near:=point(fox);assert(near.is_finite() and g.ordinary_hack_reachable(fox));w.girl.rotation.y=atan2(fox.global_position.x-w.player.global_position.x,fox.global_position.z-w.player.global_position.z);tap(KEY_E);await frames(ceili(hz*2.7));assert(ui.editor.visible and ui.editor.id==fox.entity_id)
	await shot("01-ordinary-close-editor");ui.close_hack();fox.capture();await frames(3)
	# A real 3D static support in this QA scene only. Existing meadow art is
	# not altered and the fox rests on an actual elevated collision shape.
	var ledge:StaticBody3D
	var screen:=Vector2.INF
	for radius:float in [3.15,3.55,4.0,4.35]:
		if screen.is_finite():break
		for i in 20:
			var a:=TAU*float(i)/20.;var at:=base+Vector3(cos(a),0.,sin(a))*radius
			at.y=w.stage.height_at(Vector2(at.x,at.z),-4.)
			if not w.stage.is_walkable(at) or w.stage.in_water(at):continue
			var top:=at+Vector3.UP*.95
			var test_screen:Vector2=w.camera.unproject_position(top+Vector3.UP*.45)
			if not root.get_visible_rect().has_point(test_screen) or ui.is_pointer_over_ui(test_screen):continue
			var line:=PhysicsRayQueryParameters3D.create(base+Vector3.UP*.82,top+Vector3.UP*.45,1|8)
			line.exclude=[w.player.get_rid()]
			if not w.get_world_3d().direct_space_state.intersect_ray(line).is_empty():continue
			ledge=support(at+Vector3.UP*.475,Vector3(1.05,.95,1.05),"QA_RealElevatedSupport")
			await frames(2)
			if not fox.release_at(top):ledge.queue_free();await frames(2);continue
			await frames(hz/3);screen=point(fox)
			if not screen.is_finite():fox.capture();ledge.queue_free();await frames(2);continue
			break
	assert(screen.is_finite() and fox.grounded and fox.global_position.y>.80 and not g.ordinary_hack_reachable(fox),str([fox.global_position,base,fox.grounded,screen]))
	var rid:=fox.get_rid();var hp:int=fox.hp;var mass:float=fox.mass
	click(screen);await frames(2);assert(not ui.editor.visible);g.click_goal=Vector3.INF;g.click_run=false
	await shot("02-elevated-ordinary-refused")
	# The same actual cursor, with Shift and the selected hidden slot, sends
	# a swept projectile through 3D world space; the editor only opens after contact.
	await firing(screen);assert(await launch());assert(fx.heading.y>.05);await shot("03-upward-projectile")
	await finish();assert(fx.last_receiver==fox.entity_id and ui.editor.visible and ui.editor.id==fox.entity_id and fx.lease_valid(fox),str([fx.last_receiver,fox.global_position,fx.heading,ui.editor.visible]))
	await shot("04-elevated-lease-editor")
	var before_count:int=g.foxes.size();g.copy_entity(fox.entity_id);g.delete_entity(fox.entity_id)
	assert(g.foxes.size()==before_count and g.foxes.get(fox.entity_id)==fox and ui.editor.visible)
	ui.editor.show_tab("Физика");await frames(1);ui.editor.pending["mass"]=1.7;await save_editor()
	assert(not ui.editor.visible and fox.get_rid()==rid and fox.hp==hp and absf(fox.mass-1.7)<.03)
	# Same physical cast but an actual solid wall placed into the true flight
	# after launch. No hit, no editor, and the target's record remains intact.
	g.mana=100.;g.cooldowns.clear();await firing(screen);assert(await launch())
	var obstacle:=support(fx.shot.global_position+fx.heading*.85,Vector3(1.25,1.25,.12),"QA_SolidInterveningWall")
	obstacle.look_at(obstacle.global_position-fx.heading,Vector3.UP);await frames(2);await shot("05-real-obstacle")
	await finish();assert(not ui.editor.visible and fx.last_receiver.is_empty() and fx.last_reflections==0 and fox.get_rid()==rid and absf(fox.mass-1.7)<.03)
	print("PASS real physical wand UI unlock, adjacent ordinary E, elevated ordinary refusal, actual upward projectile lease/commit, solid wall refusal ",hz);quit()

func clone_check():
	# Actual Lake birth, then a dry bank positioning fixture for repeatable
	# mouse aiming. Both the body and its authority are production instances.
	w.player.position=Lake.ground_point(Vector2(610,Lake.shore_y(610)-36.))+Vector3.UP*.06
	w.player.velocity=Vector3.ZERO;await frames(hz);assert(w.lake.clones.size()==1)
	var body:Node3D=w.lake.clones.values()[0];var identity:String=body.entity_id;var rid:RID=body.get_rid()
	w.player.position=Lake.ground_point(Vector2(650,625))+Vector3.UP*.08;w.player.velocity=Vector3.ZERO
	body.position=Lake.ground_point(Vector2(728,610))+Vector3.UP*.08;body.velocity=Vector3.ZERO;body.ai_enabled=false;body.action="ROAM"
	await frames(hz/3)
	var near:=point(body);assert(near.is_finite() and g.ordinary_hack_reachable(body))
	w.girl.rotation.y=atan2(body.global_position.x-w.player.global_position.x,body.global_position.z-w.player.global_position.z);tap(KEY_E);await frames(ceili(hz*2.7));assert(ui.editor.visible and ui.editor.id==identity);ui.close_hack()
	body.position=Lake.ground_point(Vector2(890,610))+Vector3.UP*.08;body.velocity=Vector3.ZERO
	await frames(hz/3)
	var far:=point(body);assert(far.is_finite() and not g.ordinary_hack_reachable(body))
	click(far);await frames(2);assert(not ui.editor.visible);w.girl.rotation.y=atan2(body.global_position.x-w.player.global_position.x,body.global_position.z-w.player.global_position.z);tap(KEY_E);await frames(ceili(hz*2.7));assert(not ui.editor.visible);g.click_goal=Vector3.INF;g.click_run=false
	await firing(far);assert(await launch());await finish()
	assert(fx.last_receiver==identity and ui.editor.visible and ui.editor.id==identity and fx.lease_valid(body),str([fx.last_receiver,identity,ui.editor.visible,fx.heading]))
	await shot("00-clone-physical-lease")
	g.apply_hack(identity,{"ai_enabled":true});assert(not body.ai_enabled and ui.editor.visible)
	ui.editor.show_tab("Физика");await frames(1);ui.editor.pending["speed"]=1.6;await save_editor()
	assert(not ui.editor.visible and body.get_rid()==rid and absf(body.speed-1.6)<.03)
	# A stale editor cannot mutate a different real clone substituted under
	# the same entity key. Recreate only in this test, then restore roster.
	g.mana=100.;g.cooldowns.clear();await firing(far);assert(await launch());await finish();assert(fx.lease_valid(body))
	var Clone=preload("res://mechanics/luna_clone.gd")
	var at:Vector3=body.position+Vector3.RIGHT*.7
	var replacement:Node3D=Clone.new();replacement.setup(identity,at,at,1.,{});replacement.ai_enabled=false;replacement.action="ROAM"
	w.add_child(replacement);w.lake.clones[identity]=replacement
	var previous:float=replacement.speed
	assert(replacement.get_rid()!=rid and not fx.lease_valid(replacement) and not fx.lease_valid(body))
	g.apply_hack(identity,{"speed":3.0});assert(is_equal_approx(replacement.speed,previous) and is_equal_approx(body.speed,1.6))
	await frames(3);assert(not ui.editor.visible)
	w.lake.clones[identity]=body;replacement.queue_free();await frames(2)
	print("PASS real lake clone adjacent ordinary refusal at distance, HACK lease and physical-only edit, stale replacement rejected")
