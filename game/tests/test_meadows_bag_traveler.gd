extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Prefs=preload("res://scripts/meadows/meadow_display_preferences.gd")
const Sockets=preload("res://scripts/meadows/meadow_ability_sockets.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
var cfg="user://bag_traveler_%d.cfg"%OS.get_process_id()
var path="user://bag_traveler_%d.json"%OS.get_process_id()
var s:Node
var w:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(n:int):
	for i in n:await physics_frame
	await process_frame
func sec(t:float):await frames(ceili(hz*t))
func outer(point:Vector2)->Vector2:
	return s.frame.position+point*s.frame.size/Vector2(s.game_viewport.size)
func button(at:Vector2,down:bool):
	var e:=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.position=at
	e.pressed=down
	root.push_input(e,true)
func motion(at:Vector2):
	var e:=InputEventMouseMotion.new()
	e.position=at
	e.button_mask=MOUSE_BUTTON_MASK_LEFT
	root.push_input(e,true)
func click(at:Vector2):
	button(at,true)
	button(at,false)
func double_click(at:Vector2):
	click(at)
	var e:=InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_LEFT
	e.position=at
	e.pressed=true
	e.double_click=true
	root.push_input(e,true)
	button(at,false)
func key_state(key:Key,down:bool):
	var e:=InputEventKey.new()
	e.keycode=key
	e.physical_keycode=key
	e.pressed=down
	root.push_input(e,true)
func press(key:Key):
	for down in [true,false]:key_state(key,down)
func switch(field:String,value:=-1):
	var control:Control=w.editor.controls[field]
	if value>=0:
		var slider:=control as HSlider
		assert(slider!=null)
		slider.value=value
	else:click(outer(control.get_global_rect().get_center()))
	await frames(2)
	for b:Node in w.editor.get_children():
		if b is Button and b.tooltip_text=="Сохранить":
			click(outer(b.get_global_rect().get_center()))
			await frames(2)
			return
	assert(false,"Save button unavailable")
func grab()->Vector2:
	var art:Sprite2D=w.moon._sprite
	return outer(art.get_global_transform_with_canvas()*Sockets.visible_bounds(art).get_center())
func place(p:Vector2):
	w.actor.position=p
	w.actor.motion.reset_on_surface(p,0)
	w.actor.velocity=Vector2.ZERO
	w.actor._impulse_velocity=Vector2.ZERO
	w.actor.direction=Vector2.ZERO
	w.actor._sync_projection()
func slot(i:int)->Vector2:return outer(w.hud.slot_visual_rect(i).get_center())
func drag_to(target:Vector2, expected:bool):
	var start:=grab()
	button(start,true)
	await frames(1)
	print("grab pending ", w.bag_traveler.pending, " expected ",expected)
	assert(w.bag_traveler.pending==expected)
	for i in range(1,9):
		motion(start.lerp(target,i/8.0))
		await frames(1)
	if expected:assert(w.bag_traveler.dragging)
	button(target,false)
	await sec(.17)
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	Prefs.write_mode("WINDOWED",cfg)
	s=Session.instantiate()
	s.profile_path=path
	s.display_path=cfg
	root.add_child(s)
	current_scene=s
	await frames(12)
	w=s.world
	var a:Node=w.actor
	var moon:Node=w.moon
	var ids:Array=w.entities.list_ids()
	w._fox.set_parameter("behavior_mode","IDLE")
	w.cam.position_smoothing_enabled=false
	place(Vector2(500,450))
	await frames(5)
	click(outer(w.hud.screen(w.hud.bag_rect().get_center())))
	await frames(2)
	assert(w.hud.bag_open)
	await drag_to(slot(2),false)
	assert(not w.bag_traveler.active() and w.window_limit)
	if w.editor.visible:press(KEY_ESCAPE)
	if w.hud.bag_open:click(outer(w.hud.screen(w.hud.bag_rect().get_center())))
	await frames(2)
	_aim_action(outer(w.luna_screen()),KEY_H)
	await frames(3)
	assert(w._target=="PLAYER_CURSOR")
	await switch("WINDOW_LIMIT")
	assert(not w.window_limit)
	# The unlocked cursor also reaches the actual capacity editor; the
	# ordinary (single) backpack click remains a bag open/close gesture.
	_aim_action(outer(w.hud.screen(w.hud.bag_rect().get_center())),KEY_H)
	await frames(3)
	assert(w._target=="BACKPACK" and w.editor.controls.has("SLOT_CAPACITY"))
	press(KEY_ESCAPE)
	await frames(2)
	if not w.hud.bag_open:click(outer(w.hud.screen(w.hud.bag_rect().get_center())))
	await frames(3)
	assert(w.hud.bag_open)
	# Occupied/broken cells are not destinations, cancel the visual drag.
	var items:Array=w.backpack.items.duplicate()
	await drag_to(slot(0),true)
	assert(not w.bag_traveler.active() and w.backpack.items==items)
	assert(w.backpack.set_solid(2,false))
	w.hud.locked_slots.assign(w.backpack.broken)
	await drag_to(slot(2),true)
	assert(not w.bag_traveler.active() and w.backpack.items==items)
	assert(w.backpack.set_solid(2,true))
	w.hud.locked_slots.assign(w.backpack.broken)
	# Cancel before release, no move or fake duplicate.
	var old:Vector2=a.position
	# A validated pre-entry checkpoint cannot be loaded over the live HUD session.
	assert(w.save_meadow_profile())
	var pre_entry:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w)))
	button(grab(),true)
	assert(w.bag_traveler.pending)
	motion(grab()+Vector2(70,0))
	await frames(2)
	assert(w.bag_traveler.dragging)
	var full_scale:float=w.bag_traveler._ghost_base.x
	var peak:=0.0
	var pivot:=grab()
	for i in 8:
		motion(pivot+Vector2(70-i*26,0))
		await frames(1)
		peak=maxf(peak,absf(w.bag_traveler._ghost.rotation))
	assert(peak>.008,str([peak,w.bag_traveler._pointer_speed]))
	motion(slot(2))
	await sec(.25)
	assert(w.bag_traveler._ghost.scale.x<full_scale*.65)
	assert(w.bag_traveler._ghost.position.distance_to(w.hud.slot_visual_rect(2).get_center())<1.0)
	press(KEY_ESCAPE)
	assert(not w.bag_traveler.busy() and a.position.distance_to(old)<2.0 and is_equal_approx(moon.modulate.a,1.0))
	# Re-open the bag if Escape followed normal HUD semantics.
	if not w.hud.bag_open:
		click(outer(w.hud.screen(w.hud.bag_rect().get_center())))
		await frames(2)
	old=a.position
	var old_motion:Variant=a.motion
	var old_body_size:float=a.body_size
	var old_location:String=a.location_id
	var old_surf:Array=a.surfaces.duplicate()
	var old_cam:Vector2=w.cam.position
	var old_zoom:Vector2=w.cam.zoom
	await drag_to(slot(2),true)
	assert(w.bag_traveler.active_slot==2, str([w.bag_traveler.active_slot,w.bag_traveler._eligible(),w._profile_quiet()]))
	await sec(.65)
	assert(w.actor==a and a.entity_id==w.ENTITY_ID and w.moon==moon and moon.get_parent()==a and w.entities.list_ids()==ids)
	assert(w.backpack.items==items and not a.stowed and a.body_size==old_body_size and a.location_id==old_location)
	assert(w.bag_traveler._cell.has_point(a.position))
	assert(w.hud.scale.x>2 and w.bag_traveler.screen_cell().size.x>200)
	assert(not w.cam.enabled)
	var bg:Transform2D=w.get_viewport().get_canvas_transform()
	assert(bg.get_scale().x>w.bag_traveler._origin.camera_transform.get_scale().x*2.0)
	assert(bg.is_equal_approx(Transform2D(0.0,w.hud.scale,0.0,w.hud.position)*w.bag_traveler._origin.camera_transform))
	assert(not w.hud.visible and is_instance_valid(w.bag_traveler._inventory_projection))
	# A viewport resize magnifies the live cell again; it is not a second
	# room or a sudden teleport back into the meadow.
	var original_size:Vector2i=root.size
	root.size=Vector2i(1280,800) if original_size.x==1024 else Vector2i(1024,640)
	await frames(5)
	assert(w.bag_traveler.active_slot==2 and w.bag_traveler._cell.has_point(a.position))
	assert(w.bag_traveler.screen_cell().get_center().distance_to(w.get_viewport_rect().size*.5)<2)
	root.size=original_size
	await frames(5)
	assert(w.bag_traveler.active_slot==2 and w.bag_traveler._cell.has_point(a.position))
	assert(not w._profile_quiet() and not w.save_meadow_profile() and not w.restore_meadow_profile(pre_entry))
	var frozen:Dictionary=w.world_clock.snapshot()
	var fox_position:Vector2=w._fox.position
	var fox_speed:Vector2=w._fox.velocity
	w.set_test_input(Vector2.RIGHT)
	await sec(4.0)
	assert(w.bag_traveler.active() and w.bag_traveler._cell.has_point(a.position) and a.position.x>w.bag_traveler._cell.get_center().x)
	assert(w.world_clock.snapshot()==frozen and w._fox.position==fox_position and w._fox.velocity==fox_speed)
	assert(w.utility_artifacts.camera_locked==false and w.cam.position==old_cam and w.cam.zoom==old_zoom)
	# Test the actual painted body, not merely its center or physics hull.
	for direction:Vector2 in [Vector2.UP,Vector2.LEFT,Vector2.DOWN,Vector2.RIGHT]:
		w.set_test_input(direction)
		await sec(2.5)
		var painted:Rect2=w.moon._sprite.get_global_transform_with_canvas()*Sockets.visible_bounds(w.moon._sprite)
		var edge:Rect2=w.bag_traveler.screen_cell().grow(-4.0)
		assert(edge.encloses(painted),str([direction,painted,edge]))
	w.set_test_input(Vector2.ZERO)
	press(KEY_H)
	await frames(3)
	assert(w._target=="BACKPACK_SLOT_2" and w.editor.visible and w.editor.controls.has("MAX_HEALTH") and not w.editor.controls.has("COLLISION"))
	await switch("MAX_HEALTH",0)
	assert(not w.editor.visible and not w.backpack.slot_solid(2) and w.bag_traveler.active() and a.walls.is_empty())
	await sec(.12)
	assert(w.bag_traveler._leaving and a.surfaces.is_empty())
	for i in range(hz*3):
		await physics_frame
		if not w.bag_traveler.active():break
	await frames(2)
	assert(not w.bag_traveler.active(),str([a.position,w.bag_traveler._cell]))
	assert(a.position.distance_to(old)<3.0 and a.motion==old_motion and a.surfaces==old_surf and a.location_id==old_location)
	assert(w.entities.list_ids()==ids and w.backpack.items==items and w.hud.scale.is_equal_approx(Vector2.ONE))
	assert(not w.backpack.slot_solid(2) and w.hud.locked_slots.has(2) and w.hud.bag_open and w.hud.visible and w.bag_traveler._inventory_projection==null)
	assert(w._profile_quiet() and w.save_meadow_profile())
	var serialized:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w)))
	assert(serialized.bag.broken.any(func(i):return int(i)==2) and serialized.bag.items==items,str([serialized.bag,items]))
	var body_row:Dictionary={}
	for row:Dictionary in serialized.world.entities:
		if row.id==a.entity_id:body_row=row
	assert(not body_row.is_empty() and not body_row.stowed and Vector2(body_row.position[0],body_row.position[1]).distance_to(old)<3)
	# Broken slot cannot accept Luna again. Same source, same inventory.
	await drag_to(slot(2),true)
	assert(not w.bag_traveler.active())
	# Repair outside with actual ordinary HUD wand editor.
	_aim_action(slot(2),KEY_H)
	await frames(3)
	assert(w._target=="BACKPACK_SLOT_2" and w.editor.visible)
	await switch("MAX_HEALTH",24)
	assert(w.backpack.slot_solid(2) and not w.hud.locked_slots.has(2) and not w.editor.visible)
	# A repaired cell can be entered again with the same actor and exits by the same law.
	await drag_to(slot(2),true)
	assert(w.bag_traveler.active_slot==2)
	await sec(.65)
	press(KEY_H)
	await frames(3)
	assert(w._target=="BACKPACK_SLOT_2")
	press(KEY_ESCAPE)
	await frames(2)
	assert(w.backpack.slot_solid(2) and w.bag_traveler.active() and not w.editor.visible)
	var displayed:Rect2=w.bag_traveler.screen_cell()
	var here:Vector2=w.bag_traveler._canvas.transform*a.position
	var candidates:=[Vector2(here.x,displayed.end.y-3.0),Vector2(here.x,displayed.position.y+3.0),Vector2(displayed.position.x+3.0,here.y),Vector2(displayed.end.x-3.0,here.y)]
	candidates.sort_custom(func(p:Vector2,q:Vector2):return p.distance_to(here)<q.distance_to(here))
	_aim_action(outer(candidates[0]),KEY_H)
	await frames(3)
	assert(w.editor.visible)
	await switch("MAX_HEALTH",6)
	assert(w.backpack.slot_solid(2) and w.bag_traveler.slot_health(2)==6)
	# Q uses the actual original wand, mana and projectile, not an immediate HP edit.
	var mana:float=w.mana
	var releases:int=w.fire.releases
	var rim:Rect2=w.bag_traveler.screen_cell()
	motion(outer(Vector2(rim.end.x-2,rim.get_center().y)))
	press(KEY_1)
	key_state(KEY_SHIFT,true)
	press(KEY_Q)
	key_state(KEY_SHIFT,false)
	await sec(.12)
	assert(w.bag_traveler.slot_health(2)==6 and w.fire.clock>=0.0)
	for i in range(hz*6):
		await physics_frame
		if not w.bag_traveler.active():break
	w.set_test_input(Vector2.ZERO)
	await frames(2)
	assert(w.fire.releases==releases+1 and w.mana<mana and not w.backpack.slot_solid(2))
	assert(not w.bag_traveler.active() and w.actor==a and w._profile_quiet() and w.backpack.items==items)
	assert(w.cam.enabled and w.bag_traveler.slot_health(2)==0 and w.bag_traveler.slot_max_health(2)==6)
	# A partial, intact HP setting is serializable with old-profile migration.
	_aim_action(slot(2),KEY_H)
	await frames(3)
	await switch("MAX_HEALTH",24)
	_aim_action(slot(2),KEY_H)
	await frames(3)
	await switch("MAX_HEALTH",17)
	assert(w.bag_traveler.slot_health(2)==17)
	assert(w.save_meadow_profile())
	var durable:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w)))
	assert(durable.bag_durability["2"].hp==17)
	var bad:=durable.duplicate(true)
	bad.bag_durability["2"].hp=18
	assert(not w.restore_meadow_profile(bad) and w.bag_traveler.slot_health(2)==17)
	# Selecting the potion in the real inventory before entering carries
	# the equipped dose into the chamber. Hold E to throw it at the wall.
	click(slot(0))
	await frames(3)
	assert(w.hud.slot_selected==0)
	await drag_to(slot(2),true)
	await sec(.65)
	assert(w.bag_traveler._drink_at(0)!=null and w.bag_traveler._drink_slot==0)
	rim=w.bag_traveler.screen_cell()
	motion(outer(Vector2(rim.end.x-2,rim.get_center().y)))
	key_state(KEY_E,true)
	await sec(.40)
	key_state(KEY_E,false)
	await sec(.10)
	assert(w.backpack.items[0].is_empty() and not w.entities.list_ids().has("HEALTH_POTION"))
	await sec(1.8)
	assert(w.bag_traveler.active() and w.bag_traveler.slot_health(2)==13)
	# Destroy from the reached wall of a damaged cell.
	var cell:Rect2=w.bag_traveler.screen_cell()
	var foot_now:Vector2=w.bag_traveler._canvas.transform*a.position
	var walls:Array[Vector2]=[Vector2(foot_now.x,cell.end.y-3.),Vector2(foot_now.x,cell.position.y+3.),Vector2(cell.position.x+3.,foot_now.y),Vector2(cell.end.x-3.,foot_now.y)]
	walls.sort_custom(func(p:Vector2,q:Vector2):return p.distance_to(foot_now)<q.distance_to(foot_now))
	_aim_action(outer(walls[0]),KEY_H)
	await frames(4)
	assert(w.editor.visible)
	await switch("MAX_HEALTH",0)
	await sec(1.0)
	assert(not w.bag_traveler.active() and w._profile_quiet() and w.backpack.items[0].is_empty())
	assert(w.save_meadow_profile())
	var final_state:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w)))
	assert(final_state.bag_durability["2"].hp==0)
	assert(Profile.load_scene(s,path))
	await frames(12)
	assert(current_scene.world.bag_traveler.slot_health(2)==0 and not current_scene.world.backpack.slot_solid(2))
	assert(current_scene.world.backpack.items[0].is_empty())
	print("PASS bag traveler real cursor / cell walls / editor / physical exit / frozen world / save",hz," ",root.size)
	quit()

func _aim_action(point:Vector2,code:Key)->void:
	var move:=InputEventMouseMotion.new()
	move.position=point
	root.push_input(move,true)
	for down in [true,false]:
		var key:=InputEventKey.new()
		key.keycode=code
		key.physical_keycode=code
		key.pressed=down
		root.push_input(key,true)
