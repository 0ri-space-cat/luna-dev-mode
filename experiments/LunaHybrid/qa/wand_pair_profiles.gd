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
	proof=OS.get_environment("LUNA_WAND_PAIR_PROOF")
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
	# Real checkboxes, not a direct state edit. First try a fifth slot.
	await toggle(12);await save_editor()
	assert(ui.editor.visible and not ui.editor.validation_error.is_empty() and ws.magic.loadouts[Pair.DUPLICATE].slots==[0,1,2,3])
	await shot("03-rejected-fifth")
	await toggle(0);await save_editor()
	assert(not ui.editor.visible and ws.magic.loadouts[Pair.DUPLICATE].slots==[12,1,2,3] and ws.magic.loadouts[Pair.ORIGINAL].slots==[0,1,2,3])
	w.girl.rotation.y=atan2(inv.records["wand-copy"].body.global_position.x-w.player.global_position.x,inv.records["wand-copy"].body.global_position.z-w.player.global_position.z);tap(KEY_E);await frames(ceili(hz*2.7))
	assert(ui.editor.visible and ui.editor.controls["SPELL_ENABLED_12"].button_pressed and not ui.editor.controls["SPELL_ENABLED_0"].button_pressed)
	await shot("04-edited-other-four")
	var expected_copy:Array=[12,1,2,3]
	var real_hack:bool=ws.supports_spell(11)
	if real_hack:
		# The actual hidden row appears only with a real effect module.
		# Enable it via the physical other-wand editor (no fixture).
		await toggle(3);await toggle(11);await shot("04b-hidden-slot-enabled")
		await save_editor()
		expected_copy=[12,1,2,11]
		assert(not ui.editor.visible and ws.magic.loadouts[Pair.DUPLICATE].slots==expected_copy,str([ui.editor.visible,ws.magic.loadouts[Pair.DUPLICATE].slots,ui.editor.validation_error,ui.editor.pending]))
	else:tap(KEY_ESCAPE);await frames(1)
	# E exchanges the two persistent bodies; no additional inventory
	# slot or fourth-entry duplication. Recovery remains caster-shared.
	motion(cp);tap(KEY_F);await frames(3)
	assert(ws.retained_body=="wand-copy" and inv.physical_carried("wand-copy") and not inv.physical_carried("wand") and inv.carried("wand"))
	assert(g.held_mesh==copy_model and copy.body.get_rid()==copy_rid and orig.body.get_rid()==orig_rid)
	assert(ui.magic.slots==expected_copy and ws.magic.slots==expected_copy and g.spell==1)
	if real_hack:await _real_hidden_cast()
	click(ui.hud.spell_center(0));await frames(2)
	assert(g.spell==12 and ws.magic.selected==12 and not ws.legacy_preview)
	await shot("05-copy-love-selected")
	# The active logical wand slot really refers to the copy for ordinary
	# dry drag/drop too. Both physical bodies can remain on the floor.
	var dry:=Vector2.INF
	for radius:float in [.72,.95,1.20]:
		if dry.is_finite():break
		for i in 12:
			var a:=TAU*float(i)/12.
			var point:Vector3=w.player.position+Vector3(cos(a)*radius,0.,sin(a)*radius)
			point.y=w.stage.height_at(Vector2(point.x,point.z),-4.)
			var screen:Vector2=w.camera.unproject_position(point)
			if inv._surface("wand",screen).is_finite():dry=screen;break
	assert(dry.is_finite())
	await drag_wand(dry);await frames(ceili(hz*.65))
	assert(not inv.carried("wand") and not inv.physical_carried("wand-copy") and not inv.physical_carried("wand") and g.held_mesh==null and not ui.projection.carried)
	await shot("05b-two-real-ground-wands")
	await _near_body("wand-copy");motion(aim_at("wand-copy"));tap(KEY_E);await frames(3)
	assert(inv.physical_carried("wand-copy") and g.held_mesh==copy_model and g.spell==12 and ws.magic.selected==12)
	await frames(ceili(hz*.6));assert(inv._grounded(orig))
	await _near_body("wand")
	var op:=aim_at("wand")
	w.girl.rotation.y=atan2(inv.records["wand"].body.global_position.x-w.player.global_position.x,inv.records["wand"].body.global_position.z-w.player.global_position.z);tap(KEY_E);await frames(ceili(hz*2.7))
	assert(ui.editor.visible and ui.editor.id==Pair.ORIGINAL and not ui.editor.controls["SPELL_ENABLED_12"].button_pressed)
	tap(KEY_ESCAPE);await frames(1)
	g.cooldowns[12]=.4
	motion(op);tap(KEY_F);await frames(3)
	assert(ws.retained_body=="wand" and g.held_mesh==orig_model and inv.physical_carried("wand") and not inv.physical_carried("wand-copy"))
	assert(orig.body.get_rid()==orig_rid and copy.body.get_rid()==copy_rid and ui.magic.slots==[0,1,2,3] and g.spell==0)
	assert(float(g.cooldowns[12])>0. and ws.magic.loadouts[Pair.DUPLICATE].selected==12)
	await shot("06-original-returned")
	# Actual departure leaves the other physical wand in the same cave;
	# moving to another region never authorizes remote editing.
	w.player.position=w.lake.gate_point()+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
	await frames(hz/3);tap(KEY_E);await frames(hz/3)
	assert(not w.lake.inside and copy.body.position.x>20. and not ws.can_edit("wand-copy"))
	assert(not ws.commit_other(Pair.DUPLICATE,{"SPELL_ENABLED_1":false}))
	assert(ws.magic.loadouts[Pair.DUPLICATE].slots==expected_copy)
	print("PASS actual lake dip/duplicate, original and copy persistent RID/model, authority/site, atomic four-slot original editor, actual E exchange, shared recovery and Love legacy isolated ",hz)
	quit()

func _real_hidden_cast():
	click(ui.hud.spell_center(3));await frames(2)
	assert(g.spell==11 and g.hidden_hack.authorized() and ws.hack_wand_token()==Pair.DUPLICATE)
	assert(g.hidden_hack.profile_fixture==null)
	# Existing real meadow fox enters the actual cave via the already
	# accepted physical capsule capture/release contract for this test.
	var fox:RigidBody3D=g.foxes["MEADOWS_FOX"]
	fox.record.set_parameter("behavior_mode","IDLE");fox.record.set_parameter("ai_enabled",false)
	fox.capture();await frames(3)
	var placed:=false
	for signum:float in [1.,-1.]:
		if placed:break
		for radius:float in [1.50,1.8,2.1]:
			var p:Vector3=w.player.position+Vector3.RIGHT*radius*signum
			p.y=w.stage.height_at(Vector2(p.x,p.z),-4.)
			if w.stage.is_walkable(p) and not w.stage.in_water(p) and fox.release_at(p):
				placed=true;break
	assert(placed)
	await frames(ceili(hz*.35))
	var screen:=Vector2.INF
	for f:float in [.58,.48,.68,.38]:
		var p:Vector2=w.camera.unproject_position(fox.global_position+Vector3.UP*fox.collider.shape.height*f)
		if g.target_fox(p)==fox:screen=p;break
	assert(screen.is_finite())
	var count:int=g.releases;var mana:float=g.mana
	motion(screen);key(KEY_SHIFT,true);button(screen,true);button(screen,false);key(KEY_SHIFT,false)
	await frames(ceili(hz*.31))
	assert(g.releases==count+1 and g.mana<mana and (is_instance_valid(g.hidden_hack.shot) or not g.hidden_hack.last_receiver.is_empty()),str([g.releases,count,g.mana,mana,g.hidden_hack.shot,g.hidden_hack.last_receiver,ui.editor.visible]))
	await shot("04c-real-hidden-launch" if is_instance_valid(g.hidden_hack.shot) else "04c-real-hidden-contact")
	await frames(ceili(hz*.85))
	assert(g.hidden_hack.last_receiver==fox.entity_id and ui.editor.visible and ui.editor.id==fox.entity_id)
	ui.editor.show_tab("Физика");await frames(1)
	ui.editor.pending["mass"]=1.4
	await save_editor()
	assert(not ui.editor.visible and absf(fox.mass-1.4)<.02)
	print("PASS actual HACK slot enabled through other physical wand editor, projectile launches and commits real fox edit without fixture")
