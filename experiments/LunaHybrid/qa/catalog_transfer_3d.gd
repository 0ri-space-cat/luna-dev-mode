extends SceneTree
const Meadow=preload("res://meadow.tscn")
const TOKEN="MEADOWS_AXOLOTL_REGENERATION"
var w:Node
var g:Node
var panel:Control
var hz:=60
var proof:=""
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func tap(k:Key):
	for down in [true,false]:
		var e:=InputEventKey.new();e.keycode=k;e.physical_keycode=k;e.pressed=down;root.push_input(e,true)
func click(at:Vector2):
	var m:=InputEventMouseMotion.new();m.position=at;root.push_input(m,true)
	for down in [true,false]:
		var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.position=at;e.pressed=down;root.push_input(e,true)
func shot(name:String):
	if proof.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame;await RenderingServer.frame_post_draw;DirAccess.make_dir_recursive_absolute(proof)
	assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func select_tool(id:String):
	var h:Control=g.hud.hud
	tap(KEY_TAB);await frames(2);assert(h.wheel_open)
	click(h.screen(h.wheel_center()));await frames(2);assert(h.catalog_open)
	var index:int=h.catalog_tools().find(id);assert(index>=0)
	var size:Vector2=root.get_visible_rect().size
	var p:Vector2=size*.5+(h.catalog_tile(index).get_center()-h.DESIGN*.5)*h.vitals_scale(size)
	click(p);await frames(2);assert(g.active_tool==id and not h.catalog_open)
func open_catalog():
	await select_tool("catalog");tap(KEY_ENTER);await frames(2);assert(panel.visible and paused and not g.hud.hud.visible)
	await frames(9)
func choose(id:String):
	for i in 4:
		if panel._selected.get("id","")==id:break
		panel._step(1)
	assert(panel._selected.id==id)
	click(panel._open_card.get_global_rect().get_center());await process_frame
	assert(panel._configuring)
func print_selected():
	click(panel._summon.get_global_rect().get_center());await process_frame
	assert(not panel.visible and not paused and not g.catalog.pending.is_empty())
	await frames(ceili(.65*hz))
	assert(g.catalog.pending.is_empty())
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_CATALOG_PROOF")
	w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
	g=w.gameplay;panel=g.catalog.panel
	var donor:RigidBody3D
	for b in g.foxes.values():
		if b.species=="axolotl":donor=b
		b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
	assert(is_instance_valid(donor) and g.module_bank.instances(donor).has(TOKEN))
	assert(not g.catalog.open())
	assert(not g.module_bank.catalog_install(donor,{}))
	await open_catalog();assert(g.catalog.known.has("fox") and not g.catalog.forms().is_empty())
	await shot("01-catalog-deck")
	# Default creature is an ordinary new record, without the donor ability.
	await choose("fox")
	panel._size_slider.value=1.2;panel._speed_slider.value=1.4;panel._palette.value=4
	await shot("02-fox-config")
	var old:int=g.foxes.size()
	await print_selected()
	var body:RigidBody3D=g.foxes.get(g.catalog.last_id)
	assert(is_instance_valid(body) and body.species=="fox" and g.foxes.size()==old+1)
	assert(absf(float(body.get_parameter("size"))-1.2)<.01 and absf(float(body.get_parameter("speed"))-1.4)<.01 and body.remote_hue>=0.)
	assert(g.module_bank.instances(body).is_empty() and g.module_bank.instances(donor).has(TOKEN))
	await shot("03-real-printed-fox")
	# Extract actual original module via the existing scanner authority.
	for b in g.foxes.values():
		if b!=donor:b.capture()
	donor.capture();assert(donor.release_at(w.player.global_position+Vector3(-1.35,0.,-.25)));await frames(5)
	await select_tool("scanner")
	var pos:Vector2=w.camera.unproject_position(donor.global_position+Vector3.UP*.33)
	click(pos);await process_frame;assert(g.scanner.panel.visible)
	assert(g.module_bank.move_instance(donor,TOKEN,true));tap(KEY_ESCAPE);await process_frame;assert(not paused)
	assert(g.module_bank.stock().has(TOKEN))
	await open_catalog()
	await choose("fox")
	assert(panel._abilities.get_child_count()==1)
	click(panel._abilities.get_child(0).get_global_rect().get_center());await process_frame;assert(panel._tokens==[TOKEN])
	await shot("04-explicit-module")
	await print_selected()
	var second:RigidBody3D=g.foxes.get(g.catalog.last_id)
	assert(is_instance_valid(second) and second!=body and g.module_bank.instances(second).has(TOKEN) and not g.module_bank.stock().has(TOKEN))
	assert(g.module_bank._count(TOKEN)==1 and g.module_bank.instances(donor).is_empty())
	second.damage(5);var hp:int=second.hp;await frames(ceili(2.1*hz));assert(second.hp==hp+1)
	print("PASS actual F5 catalog deck, native summon, physical size/color/speed, no implicit module, explicit conserved token and healing ",hz);quit()
