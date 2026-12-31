extends "res://qa/wand_pair_profiles.gd"
## Fresh default scene and real second-wand manipulation. No legacy fixture.
const Magic=preload("res://scripts/skeleton/wand_magic_2d.gd")
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
	proof=OS.get_environment("LUNA_SEVEN_PROOF")
	w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
	g=w.gameplay;inv=g.inventory;ws=g.wands;ui=g.hud
	assert(ws.magic.slots==[13,14,0,3] and ui.magic.slots==[13,14,0,3] and g.spell==13)
	assert(ws.magic.catalogue().size()==16 and ws.magic.cooldowns.size()==16)
	for id in 16:assert(ws.supports_spell(id),str(id))
	for slot in 4:
		click(ui.hud.spell_center(slot));await frames(2);assert(g.spell==Magic.STARTER_ELEMENTS[slot])
	click(ui.hud.spell_center(0));await frames(2);tap(KEY_Q);await frames(1);assert(g.spell==12)
	tap(KEY_Q);await frames(1);assert(g.spell==13 and ws.magic.slots==Magic.STARTER_ELEMENTS)
	await shot("01-starter-four")
	# Preserve legacy historical snapshots without renumbering.
	var legacy:=Magic.new(true)
	assert(legacy.restore({"selected":2,"cooldowns":[0.,0.,0.,0.],"shot":{}}))
	assert(legacy.slots==[0,1,2,3] and legacy.selected==2)
	# Actual lake entrance and real wand duplicate by dragging wand in water.
	w.player.position=w.lake.gate_point()+Vector3.UP*.1;w.player.velocity=Vector3.ZERO
	await frames(hz/3);tap(KEY_E);await frames(hz/3);assert(w.lake.inside)
	var shoreline:=Lake.shore_y(640.)
	w.player.position=Lake.ground_point(Vector2(640.,shoreline+12.))+Vector3.UP*.08;w.player.velocity=Vector3.ZERO
	await frames(hz/3)
	var wet:Vector2=w.camera.unproject_position(Lake.ground_point(Vector2(640.,shoreline-25.)))
	assert(ws._wet_point(wet).is_finite());await drag_wand(wet)
	await frames(ceili(hz*.65))
	assert(ws.duplicate_exists and ws.magic.loadouts[Pair.DUPLICATE].slots==Magic.STARTER_ELEMENTS)
	await _near_body("wand-copy")
	var cp:=aim_at("wand-copy")
	w.girl.rotation.y=atan2(inv.records["wand-copy"].body.global_position.x-w.player.global_position.x,inv.records["wand-copy"].body.global_position.z-w.player.global_position.z);tap(KEY_E);await frames(ceili(hz*2.7));assert(ui.editor.visible)
	for id in 16:assert(ui.editor.controls.has("SPELL_ENABLED_"+str(id)))
	await toggle(15);await save_editor()
	assert(ui.editor.visible and not ui.editor.validation_error.is_empty())
	await toggle(13);await toggle(14);await toggle(0);await toggle(1);await toggle(2)
	await save_editor()
	var slots:Array=ws.magic.loadouts[Pair.DUPLICATE].slots
	assert(not ui.editor.visible and slots.size()==4 and slots.has(1) and slots.has(2) and slots.has(15) and slots.has(3),str(slots))
	assert(ws.magic.loadouts[Pair.ORIGINAL].slots==Magic.STARTER_ELEMENTS)
	motion(cp);tap(KEY_F);await frames(3);assert(ws.retained_body=="wand-copy" and ui.magic.slots==slots)
	for id in [1,2,15]:
		click(ui.hud.spell_center(slots.find(id)));await frames(2);assert(g.spell==id)
	await shot("02-unlocked-flora")
	# Real projectile launch using a selected actual slot, not g.spell assignment.
	var screen:Vector2=w.camera.unproject_position(w.player.global_position+Vector3.RIGHT*1.6+Vector3.UP*.55)
	assert(not g.hud.is_pointer_over_ui(screen))
	var releases:int=g.releases
	motion(screen);key(KEY_SHIFT,true);await frames(ceil(.22*hz))
	button(screen,true);button(screen,false);key(KEY_SHIFT,false);await frames(ceil(.2*hz))
	assert(g.releases==releases+1 and not g.flora_spell.flights.is_empty())
	print("PASS fresh seven-element actual slots, all 16 visible in real editor, no fifth, alternate ICE/ELECTRO/FLORA via real second wand; old IDs intact ",hz)
	quit()
