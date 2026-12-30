extends "res://tests/test_meadows_cursor_drag.gd"
const AddressDoors=preload("res://scripts/meadows/meadow_address_doors.gd")
const Door=preload("res://scripts/meadows/meadow_luna_door.gd")
var d:Node
var links:AddressDoors

func outer(p:Vector2)->Vector2:
	return s.frame.position+p*s.frame.size/Vector2(s.game_viewport.size)

func at(body:Node,p:Vector2):
	place(body,p)
	body.location_id=w._entity_location(p)
	w.utility_artifacts.portals.forget_traveler(body)
	if body==w.actor:
		w._update_camera()
		w.cam.force_update_scroll()

func aim(at:Vector2):
	var event:=InputEventMouseMotion.new()
	event.position=at
	root.push_input(event,true)

func click_art(id:String):
	var art:Sprite2D=links.visual_for(id)
	assert(is_instance_valid(art))
	aim(outer(art.get_global_transform_with_canvas().origin))
	press(KEY_H)

func open_address(id:String):
	assert(w.hud.activate_tool("wand"))
	click_art(id)
	await frames(3)
	assert(w._target==id and w.editor.visible, str([id,w._target]))
	assert(w.editor.controls.has("TARGET_LOCATION") and w.editor.controls["TARGET_LOCATION"] is LineEdit)

func type_address(value:String):
	var box:LineEdit=w.editor.controls["TARGET_LOCATION"]
	click(outer(box.get_global_rect().get_center()))
	assert(box.has_focus())
	var select:=InputEventKey.new()
	select.keycode=KEY_A
	select.command_or_control_autoremap=true
	select.pressed=true
	root.push_input(select,true)
	select.pressed=false
	root.push_input(select,true)
	assert(box.get_selected_text()==box.text)
	for ch in value:
		var key:=InputEventKey.new()
		key.unicode=ch.unicode_at(0)
		key.keycode=ch.unicode_at(0) as Key
		key.pressed=true
		root.push_input(key,true)
		key.pressed=false
		root.push_input(key,true)
	assert(box.text==value,str([box.text,value]))
	await frames(2)

func save_edit():
	for b in w.editor.get_children():
		if b is Button and b.tooltip_text=="Сохранить":
			click(outer(b.get_global_rect().get_center()))
			await frames(2)
			return
	assert(false,"Save control not found")

func use_to(location:String):
	var a=w.actor
	var before:Vector2=a.position
	var clock_before:float=w.world_clock.snapshot().day_minute
	press(KEY_E)
	assert(links.busy() and a.position==before and not w.save_meadow_profile())
	await seconds(2.6)
	assert(w.world_clock.snapshot().day_minute>clock_before,"other locations keep simulating")
	assert(not links.busy() and a.location_id==location and a.is_physics_processing(),str([a.location_id,location]))

func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	Prefs.write_mode("FULLSCREEN",cfg)
	s=Session.instantiate()
	s.profile_path=save_path
	s.display_path=cfg
	root.add_child(s)
	current_scene=s
	await frames(12)
	w=s.world
	d=w.luna_door
	links=d.addresses
	var a=w.actor
	var fox=w._fox
	fox.set_parameter("ai_enabled",false)
	at(fox,Vector2(860,430))
	at(a,Vector2(590,444))
	w.cam.position_smoothing_enabled=false
	await frames(3)
	var bag=w.backpack.items.duplicate()
	var bodies=w.entities.list_ids()
	assert(links.root_target()==Door.ROOM_ID)
	assert(w.hud.activate_tool(Door.ID))
	aim(outer(w.get_viewport().get_canvas_transform()*Vector2(668,455)))
	press(KEY_E)
	await seconds(.9)
	assert(d.near_home() and not links.active())
	var original:Node=d.ground_door().node
	# PLAYFUL has no hidden editor even when the real door is reachable.
	w.access.set_wand_mode("PLAYFUL")
	assert(w.target_schema(links.ROOT).is_empty())
	w.access.set_wand_mode("DEVELOPER")
	await open_address(links.ROOT)
	assert(w.editor.controls.TARGET_LOCATION.text==Door.ROOM_ID)
	await type_address("UNKNOWN_VOID_X")
	await save_edit()
	assert(w.editor.visible and links.root_target()==Door.ROOM_ID and not links.active())
	await type_address(Lake.ID)
	await save_edit()
	assert(not w.editor.visible and links.root_target()==Lake.ID)
	# With no dry free arrival, use cannot invent an endpoint or a location.
	var surfaces=w._decks.duplicate()
	w._decks.clear()
	press(KEY_E)
	assert(not links.busy() and not links.active() and a.location_id==w.LevelID)
	w._decks.assign(surfaces)
	# If the exit becomes invalid between opening and crossing, the fade
	# completes with the same body at its previous legal location.
	var aborted_at:Vector2=a.position
	press(KEY_E)
	assert(links.busy())
	# Remove only the real prospective destination's supporting surface.
	# Clearing the entire world also deletes the departure floor and makes
	# a legitimate abort immediately fall, unlike an invalid *exit*.
	var target:Dictionary=links.trip.target
	var removed:=0
	for i in range(w._decks.size()-1,-1,-1):
		var surface:Dictionary=w._decks[i]
		if not Door.Body.ElevationMotion.surface_contains(surface,target.point):continue
		assert(not Door.Body.ElevationMotion.surface_contains(surface,aborted_at))
		w._decks.remove_at(i)
		removed+=1
	assert(removed>0 and a.motion._has_support(aborted_at,a.motion.elevation,w._decks,true))
	assert(not a.motion._has_support(target.point,target.height,w._decks,true))
	await seconds(2.6)
	assert(not links.busy() and not links.active() and a.position.distance_to(aborted_at)<2.0,str([a.position,aborted_at,a.location_id,links.busy(),links.active()]))
	w._decks.assign(surfaces)
	# Once programmed, the ordinary crossing does not need editing rights.
	w.access.set_wand_mode("PLAYFUL")
	await use_to(Lake.ID)
	w.access.set_wand_mode("DEVELOPER")
	assert(links.ends.size()==1 and links.ends[0].location==Lake.ID)
	var b:Dictionary=links.ends[0]
	assert(links.nearest()==b.id and w.route.door_destinations[b.id]==w.LevelID)
	assert(w.entities.list_ids()==bodies and w.backpack.items==bag and d.ground_door().node==original)
	assert(w.cam.limit_left==int(Lake.ART.position.x))
	# Ordinary return resolves the exact original door, not a generic meadow spawn.
	await use_to(w.LevelID)
	assert(a.position.distance_to(d.ground_door().point)<d.REACH+a.foot_radius())
	assert(d.ground_door().node==original and links.ends.size()==1)
	await use_to(Lake.ID)
	assert(links.nearest()==b.id)
	# Extend the terminal to a second threshold in the same known region.
	# The two physical test locations are enough to exercise an ordered chain.
	await open_address(b.id)
	await type_address(Lake.ID)
	await save_edit()
	assert(not w.editor.visible)
	await use_to(Lake.ID)
	assert(links.ends.size()==2 and links.ends[1].point.distance_to(b.point)>=116)
	var c:Dictionary=links.ends[1]
	assert(links.nearest()==c.id and w.route.door_destinations[c.id]==Lake.ID)
	await use_to(Lake.ID)
	assert(links.nearest()==b.id and links.ends.size()==2)
	# A middle endpoint can go back but must not silently branch/duplicate.
	await open_address(b.id)
	await type_address(w.LevelID)
	await save_edit()
	assert(not w.editor.visible)
	await use_to(w.LevelID)
	assert(links.ends.size()==2)
	await use_to(Lake.ID)
	assert(links.nearest()==b.id)
	# Open session and configured fields round-trip with the two actual
	# physical source/derived doors; the old profile format remains valid.
	assert(w.save_meadow_profile())
	var saved:Dictionary=Profile.make(w)
	var fresh=Entry.instantiate()
	root.add_child(fresh)
	assert(fresh.restore_meadow_profile(saved))
	assert(fresh.luna_door.addresses.ends.size()==2 and fresh.actor.location_id==Lake.ID)
	assert(fresh.luna_door.addresses.root_target()==Lake.ID)
	assert(fresh.route.door_destinations[b.id]==w.LevelID and fresh.route.door_destinations[c.id]==Lake.ID)
	var bad:=saved.duplicate(true)
	bad.address_doors.ends[1].location="UNKNOWN_DOOR_EXIT"
	var bad_world=Entry.instantiate()
	root.add_child(bad_world)
	assert(not bad_world.restore_meadow_profile(bad))
	bad_world.queue_free()
	var old:=saved.duplicate(true)
	old.erase("address_doors")
	var old_world=Entry.instantiate()
	root.add_child(old_world)
	assert(old_world.restore_meadow_profile(old) and not old_world.luna_door.addresses.active() and old_world.luna_door.addresses.root_target()==Door.ROOM_ID)
	old_world.queue_free()
	fresh.queue_free()
	await process_frame
	w.cam.make_current()
	# Close at the far endpoint: all temporary doors are removed, the
	# original and the player's physical body are not relocated.
	var before:Vector2=a.position
	press(KEY_X)
	await frames(3)
	assert(not links.active() and a.location_id==Lake.ID and a.position.distance_to(before)<2.0)
	assert(not w.route.door_destinations.has(b.id) and not w.route.door_destinations.has(c.id))
	assert(d.ground_door().node==original and links.root_target()==Lake.ID and w.backpack.items==bag)
	# The ordinary geographical exit still works; root configuration persists.
	at(a,Lake.CAVE_GATE)
	press(KEY_E)
	await frames(8)
	assert(a.location_id==w.LevelID)
	at(a,Vector2(590,444))
	await frames(3)
	var icon:Sprite2D=d.ground_door().icon
	var from:=outer(icon.get_global_transform_with_canvas().origin)
	var to:=outer(w.hud.tool_center())
	button(from,true)
	motion(to)
	button(to,false)
	await frames(3)
	assert(w.tool_is_carried(Door.ID) and not links.active() and links.root_target()==Lake.ID)
	aim(outer(w.get_viewport().get_canvas_transform()*Vector2(668,455)))
	press(KEY_E)
	await seconds(.9)
	assert(d.near_home())
	await use_to(Lake.ID)
	assert(links.ends.size()==1)
	print("MEADOWS ADDRESS DOORS OK: real editor, invalid target, placement and chain, return/rewrite, profile and close")
	quit()
