extends SceneTree
const Meadow=preload("res://meadow.tscn")
const ABILITY:="REGENERATION"
const TOKEN:="MEADOWS_AXOLOTL_REGENERATION"
var w:Node
var g:Node
var panel:Control
var bank:RefCounted
var hz:=60
var proof:=""
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func key(k:Key,down:bool):
	var e:=InputEventKey.new();e.keycode=k;e.physical_keycode=k;e.pressed=down;root.push_input(e,true)
func tap(k:Key):key(k,true);key(k,false)
func mouse_button(at:Vector2,down:bool):
	var e:=InputEventMouseButton.new();e.button_index=MOUSE_BUTTON_LEFT;e.position=at;e.pressed=down;e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0;root.push_input(e,true)
func motion(at:Vector2,from:Vector2,down:=false):
	var e:=InputEventMouseMotion.new();e.position=at;e.relative=at-from;e.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0;root.push_input(e,true)
func click(at:Vector2):motion(at,at);mouse_button(at,true);mouse_button(at,false)
func drag(tile:Control,to:Vector2):
	await process_frame;await process_frame
	var start:Vector2=tile.get_global_rect().get_center()
	motion(start,start);mouse_button(start,true);await process_frame
	var tip:=start.lerp(to,.1);motion(tip,start,true);await process_frame
	motion(to,tip,true);await process_frame
	assert(root.gui_is_dragging(),"Native UI drag has started")
	mouse_button(to,false);await process_frame
	assert(not root.gui_is_dragging())
func stamp(side:int)->Dictionary:return {"scanner":panel.get_instance_id(),"revision":panel._revision,"target":panel._target_id,"side":side,"id":ABILITY}
func tile(side:int)->Control:
	for entry:Dictionary in panel._entries:
		if entry.side==side and entry.id==ABILITY:return entry.button
	return null
func shot(name:String):
	if proof.is_empty() or DisplayServer.get_name()=="headless":return
	await process_frame;await RenderingServer.frame_post_draw;DirAccess.make_dir_recursive_absolute(proof)
	assert(root.get_texture().get_image().save_png(proof.path_join(name+".png"))==OK)
func select_scanner():
	if g.active_tool=="scanner":return
	var h:Control=g.hud.hud
	tap(KEY_TAB);await frames(2);assert(h.wheel_open)
	click(h.screen(h.wheel_center()));await frames(2);assert(h.catalog_open)
	var index:int=h.catalog_tools().find("scanner");assert(index>=0)
	var size:Vector2=root.get_visible_rect().size
	var tile_pos:Vector2=size*.5+(h.catalog_tile(index).get_center()-h.DESIGN*.5)*h.vitals_scale(size)
	click(tile_pos);await frames(3);assert(g.active_tool=="scanner" and not h.catalog_open)
func open_body(body:RigidBody3D):
	await select_scanner();await frames(3)
	var p:Vector2=w.camera.unproject_position(body.global_position+Vector3.UP*.33*body.size_current)
	assert(g.target_fox(p)==body,str([p,body.global_position,g.cursor_ray(p)]))
	click(p);await process_frame;await process_frame
	assert(panel.visible and paused and not g.hud.hud.visible and panel._target_id==body.entity_id)
func close_panel():
	tap(KEY_ESCAPE);await process_frame;assert(not paused and not panel.visible and g.hud.hud.visible)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_SCANNER_PROOF")
	w=Meadow.instantiate();root.add_child(w);current_scene=w;await frames(hz/2)
	g=w.gameplay;bank=g.module_bank;panel=g.scanner.panel
	var donor:RigidBody3D;var fox:RigidBody3D
	for b in g.foxes.values():
		if b.species=="axolotl":donor=b
		elif b.species=="fox":fox=b
		b.capture()
	assert(is_instance_valid(donor) and is_instance_valid(fox))
	assert(bank.instances(donor).has(TOKEN) and bank.stock().is_empty() and bank.instances(fox).is_empty())
	assert(donor.release_at(w.player.global_position+Vector3(-1.35,0.,-.25)))
	assert(fox.release_at(w.player.global_position+Vector3(1.05,0.,-.95)))
	for b in [fox,donor]:
		b.record.set_parameter("behavior_mode","IDLE");b.record.set_parameter("ai_enabled",false)
	await frames(hz/3)
	# Native body heals on actual running simulation, not wall time or UI flag.
	donor.damage(10);var hp:int=donor.hp
	await frames(ceili(2.12*hz));assert(donor.hp==hp+1)
	assert(not bank.move_instance(donor,TOKEN,true),"No transfer without scanner authority")
	await open_body(donor);assert(is_instance_valid(tile(0)) and not is_instance_valid(tile(1)))
	click(tile(0).get_global_rect().get_center());await process_frame
	assert(panel._description_panel.visible and bank.stock().is_empty() and bank.instances(donor).has(TOKEN))
	await shot("01-donor-module")
	hp=donor.hp;await frames(ceili(2.12*hz));assert(donor.hp==hp,"Paused scanner cannot regenerate the donor")
	var old:=stamp(0);assert(not panel._can_drop_module(Vector2.ZERO,old,0))
	await drag(tile(0),Vector2(12.,12.));assert(bank.stock().is_empty())
	await drag(tile(0),panel._bank_rows.get_child(0).get_global_rect().get_center())
	assert(not bank.instances(donor).has(TOKEN) and bank.stock().has(TOKEN))
	panel._drop_module(Vector2.ZERO,old,1);assert(bank.stock().size()==1)
	await shot("02-bank-after-extraction")
	await close_panel();hp=donor.hp;await frames(ceili(2.12*hz));assert(donor.hp==hp)
	# Install on another compatible actual creature through original native
	# UI drag. The recipient cannot receive a duplicate or fifth module.
	await open_body(fox);assert(is_instance_valid(tile(1)) and not is_instance_valid(tile(0)))
	var stale:=stamp(1)
	await drag(tile(1),panel._target_rows.get_child(0).get_global_rect().get_center())
	assert(bank.instances(fox).has(TOKEN) and bank.stock().is_empty() and not bank.instances(donor).has(TOKEN))
	panel._drop_module(Vector2.ZERO,stale,0);assert(bank.instances(fox).size()==1 and not bank.accepts(fox,ABILITY))
	click(tile(0).get_global_rect().get_center());await process_frame;await shot("03-fox-installed")
	await close_panel();fox.damage(9);hp=fox.hp;await frames(ceili(2.12*hz));assert(fox.hp==hp+1)
	await shot("04-fox-healed")
	# Stored body cannot heal while in capsule; ordinary awakened state is
	# restored with the same token; no clone/remote spawn mints a second token.
	fox.capture();hp=fox.hp;await frames(ceili(2.20*hz));assert(fox.hp==hp and bank.instances(fox).has(TOKEN))
	assert(fox.release_at(w.player.global_position+Vector3(1.05,0.,-.95)));await frames(5)
	assert(fox.begin_magic_stasis(2.));hp=fox.hp;await frames(ceili(1.1*hz));assert(fox.hp==hp);fox.end_magic_stasis();await frames(3)
	var copy:RigidBody3D
	for i in 12:
		var a:=float(i)*TAU/12.;copy=g.spawn_fox(w.player.global_position+Vector3(cos(a),0.,sin(a))*2.2,{},donor.paint_color,-1.,"axolotl")
		if is_instance_valid(copy):break
	assert(is_instance_valid(copy) and bank.instances(copy).is_empty() and bank._count(TOKEN)==1 and not bank.seed_authored_axolotl(copy))
	# Four-slot limit and protected module rejection on real records (QA-only
	# metadata; not exposed/castable and not saved in production).
	assert(copy.record.set_component("ABILITY_SET",{"ids":["FLY","GLOW","SWIM","STOMP"],"instances":{}}));assert(not bank.accepts(copy,ABILITY))
	assert(copy.record.remove_component("ABILITY_SET"))
	# Deceased carrier never regenerates/resurrects. Same physical token exists.
	fox.damage(1000);assert(fox.hp==0);await frames(ceili(2.1*hz));assert(fox.hp==0 and bank._count(TOKEN)==1)
	print("PASS real scanner native UI drag, conserved token, donor loses regeneration, recipient heals 1/2s, stored/stasis/dead and capacity guards ",hz);quit()
