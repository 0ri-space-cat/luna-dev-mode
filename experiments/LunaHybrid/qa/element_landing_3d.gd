extends SceneTree
# Current F5 game, real HUD selections and Shift+Space, no debug-spawned
# FX. Verify one actual landing event and transient geometry per stance.
const Meadow=preload("res://meadow.tscn")
var w:Node
var g:Node
var ui:CanvasLayer
var hz:=30
var proof:=""
var landed:Array[int]=[]
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func key(k:Key,down:bool):
	var e:=InputEventKey.new();e.keycode=k;e.physical_keycode=k;e.pressed=down
	root.push_input(e,true)
func tap(k:Key):key(k,true);key(k,false)
func click(p:Vector2):
	var m:=InputEventMouseMotion.new();m.position=p;root.push_input(m,true)
	for pressed in [true,false]:
		var e:=InputEventMouseButton.new();e.position=p;e.button_index=MOUSE_BUTTON_LEFT;e.pressed=pressed;root.push_input(e,true)
func shot(name:String):
	if proof.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame;await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(proof)
	assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720)
	proof=OS.get_environment("LUNA_LANDING_PROOF")
	w=Meadow.instantiate();root.add_child(w);current_scene=w
	await frames(hz/2);g=w.gameplay;preload("res://qa/legacy_wand_profile_fixture.gd").install(g);ui=g.hud
	for b in g.foxes.values():b.capture()
	g.select_tool("wand")
	w.magic_landed.connect(func(index:int,_at:Vector3,_size:float):landed.append(index))
	for slot in [0,1,2]:
		click(ui.hud.spell_center(slot));await frames(4);assert(g.spell==slot)
		var hp:int=g.health;var mana:float=g.mana;var identity:int=w.player.get_instance_id()
		var before:=landed.size()
		key(KEY_SHIFT,true);await frames(2);tap(KEY_SPACE)
		await frames(ceili(.12*hz));assert(not w.player.is_on_floor())
		assert(get_nodes_in_group("element_landing_fx").is_empty() and landed.size()==before)
		for j in 2*hz:
			await physics_frame
			if landed.size()>before:break
		assert(landed.size()==before+1 and landed[-1]==slot and w.player.is_on_floor())
		var effects:=get_nodes_in_group("element_landing_fx")
		assert(effects.size()==1)
		var fx:Node3D=effects[0]
		assert(fx.kind==slot and fx.global_position.distance_to(w.player.global_position)<.10)
		await frames(ceili(.18*hz))
		assert(fx.drawable and fx.vertices>1000)
		var bounds:Vector3=fx.solid.get_aabb().size
		assert(bounds.x>.30 and bounds.y>.03 and bounds.z>.30)
		assert(w.player.is_on_floor() and w.player.get_instance_id()==identity and w.physical_size==1.)
		assert(g.health==hp and is_equal_approx(g.mana,mana) and g.projectiles.is_empty())
		await shot("%d-landing"%slot)
		await frames(ceili(.16*hz))
		assert(is_instance_valid(fx) and fx.drawable)
		await shot("%d-landing-late"%slot)
		key(KEY_SHIFT,false);await frames(hz)
		assert(get_nodes_in_group("element_landing_fx").is_empty() and landed.size()==before+1)
	# Ordinary jump never produces elemental landing; releasing the
	# stance halfway through an intended jump also cancels the effect.
	var before:=landed.size()
	tap(KEY_SPACE);await frames(hz)
	assert(landed.size()==before and get_nodes_in_group("element_landing_fx").is_empty())
	key(KEY_SHIFT,true);await frames(2);tap(KEY_SPACE);await frames(ceili(.12*hz))
	key(KEY_SHIFT,false);await frames(hz)
	assert(landed.size()==before and get_nodes_in_group("element_landing_fx").is_empty())
	print("PASS: fire/ice/lightning real held-stance landing only, spatial meshes, transient, ordinary/released jump no effect, no physics/damage/mana changes ",hz)
	quit()
