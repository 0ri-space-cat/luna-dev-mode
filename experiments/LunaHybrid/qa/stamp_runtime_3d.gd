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
func select_tool(id:String):
	if g.active_tool==id:return
	var h:Control=g.hud.hud
	tap(KEY_TAB);await frames(2);assert(h.wheel_open)
	click(h.screen(h.wheel_center()));await frames(2);assert(h.catalog_open)
	var index:int=h.catalog_tools().find(id);assert(index>=0)
	var size:Vector2=root.get_visible_rect().size
	var tile_pos:Vector2=size*.5+(h.catalog_tile(index).get_center()-h.DESIGN*.5)*h.vitals_scale(size)
	click(tile_pos);await frames(3);assert(g.active_tool==id and not h.catalog_open)
func open_body(body:RigidBody3D):
	await select_tool("scanner");await frames(3)
	var p:Vector2=w.camera.unproject_position(body.global_position+Vector3.UP*.33*body.size_current)
	assert(g.target_fox(p)==body,str([p,body.global_position,g.cursor_ray(p)]))
	click(p);await process_frame;await process_frame
	assert(panel.visible and paused and not g.hud.hud.visible and panel._target_id==body.entity_id)
func close_panel():
	tap(KEY_ESCAPE);await process_frame;assert(not paused and not panel.visible and g.hud.hud.visible)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60;Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_STAMP_PROOF")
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
	# The original physical tool picker takes the exact same finite token.
	await select_tool("stamp");tap(KEY_ENTER);await process_frame;await process_frame
	var st:Node=g.stamp_runtime;var picker:Control=st.panel
	assert(picker.visible and paused and st.current().is_empty() and st.rows().size()==1)
	await shot("03-stamp-original-picker")
	await drag(picker._grid.get_child(0),picker._slot.get_global_rect().get_center())
	assert(st.current().id==TOKEN and bank.stock().is_empty() and bank.stamp_slot().has(TOKEN))
	assert(bank._count(TOKEN)==1 and not bank.can_embed(fox,TOKEN))
	assert(bank.catalog_selection([TOKEN]).is_empty(),"Reserved Stamp token must not be selectable by Catalogue")
	await shot("04-template-reserved")
	tap(KEY_ESCAPE);await process_frame;assert(not paused and not picker.visible)
	# Real creature contact. No installed module is created, and ordinary
	# duplicate application doesn't renew the timer.
	var fp:Vector2=w.camera.unproject_position(fox.global_position+Vector3.UP*.33*fox.size_current)
	assert(g.target_fox(fp)==fox)
	click(fp);await frames(3)
	assert(st.temp_active(fox.entity_id,ABILITY) and bank.instances(fox).is_empty() and not bank.has_permanent(fox,ABILITY))
	var mark_left:float=st.marks[fox.entity_id].remaining;click(fp);await frames(2);assert(st.marks[fox.entity_id].remaining<mark_left)
	fox.damage(9);hp=fox.hp;await frames(ceili(2.12*hz));assert(fox.hp==hp+1)
	await shot("05-mark-fauna")
	# Scanner sees no extractable temporary projection and the held token is absent.
	await open_body(fox);assert(not is_instance_valid(tile(0)) and not is_instance_valid(tile(1)));await close_panel()
	await select_tool("stamp")
	# Same physical instance can mark another compatible bearer temporarily.
	# A quick click/self hold release never grants or consumes another token.
	var self_at:Vector2=w.camera.unproject_position(w.player.global_position+Vector3.UP*.55*w.physical_size)
	assert(st.self_target(self_at),str(self_at))
	click(self_at);await frames(5);assert(not st.temp_active("LUNA",ABILITY))
	motion(self_at,self_at);key(KEY_E,true);await frames(hz);key(KEY_E,false);await frames(2);assert(not st.temp_active("LUNA",ABILITY))
	motion(self_at,self_at);key(KEY_E,true);await frames(ceili(3.35*hz));key(KEY_E,false);await frames(2)
	assert(st.temp_active("LUNA",ABILITY) and bank._count(TOKEN)==1 and st.marks.size()==2)
	g.health=91.;await frames(ceili(2.12*hz));assert(is_equal_approx(g.health,92.))
	await shot("06-self-mark")
	# UI pause preserves the exact timer and cannot release reserved stock.
	tap(KEY_ENTER);await process_frame;assert(picker.visible and paused and not picker._can_return)
	mark_left=st.marks["LUNA"].remaining;await frames(hz);assert(st.marks["LUNA"].remaining==mark_left)
	assert(not bank.stamp_transfer(TOKEN,false) and bank.stock().is_empty())
	tap(KEY_ESCAPE);await process_frame;assert(not paused)
	# Existing temporary marks survive tool switching and ordinary custody.
	await select_tool("wand");assert(st.temp_active("LUNA",ABILITY) and st.temp_active(fox.entity_id,ABILITY))
	# Advance the actual world clock until both marks expire, using the
	# supported hourglass pace. No direct mutation of a mark's remaining time.
	assert(g.world_clock.set_pace_scale(8.))
	var until:float=g.world_clock.world_seconds+95.
	while not st.marks.is_empty() and g.world_clock.world_seconds<until:await physics_frame
	assert(st.marks.is_empty() and not st.temp_active("LUNA",ABILITY) and bank.instances(fox).is_empty())
	assert(g.world_clock.set_pace_scale(1.));await frames(4)
	g.health=90.;fox.damage(5);hp=fox.hp;await frames(ceili(2.12*hz));assert(g.health==90. and fox.hp==hp)
	await select_tool("stamp");tap(KEY_ENTER);await process_frame;assert(picker.visible and picker._can_return)
	await drag(picker._slot,picker._grid.get_child(0).get_global_rect().get_center())
	assert(st.current().is_empty() and bank.stock().has(TOKEN) and bank._count(TOKEN)==1)
	assert(bank.catalog_selection([TOKEN]).has(TOKEN),"Returned token becomes available to Catalogue exactly once")
	await shot("07-return-template")
	tap(KEY_ESCAPE);await process_frame;assert(not paused)
	print("PASS real scanner extraction, physical Stamp picker reservation, temporary fauna + deliberate self regeneration, pause/expiry/return, no new permanent instance ",hz)
	quit()
