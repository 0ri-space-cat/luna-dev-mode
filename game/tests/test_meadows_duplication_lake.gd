extends SceneTree
const Scene=preload("res://scenes/meadows/interface_demo.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Geometry=preload("res://scripts/meadows/meadow_lake_geometry.gd")
const Lake=preload("res://scripts/meadows/meadow_duplication_lake.gd")
const Pair=preload("res://scripts/skeleton/wand_pair_2d.gd")
const CopyFX=preload("res://scripts/meadows/meadow_lake_copy_fx.gd")
var w: Node

func _initialize() -> void:call_deferred("_test")
func _frames(n: int) -> void:
	for i in n:await physics_frame
	await process_frame
func _key(code: Key,shift:=false) -> void:
	var e:=InputEventKey.new()
	e.keycode=code
	e.shift_pressed=shift
	e.pressed=true
	root.push_input(e,true)
	e.pressed=false
	root.push_input(e,true)
var _test_left:=false
func _mouse(point: Vector2,button: MouseButton,pressed: bool) -> void:
	if button==MOUSE_BUTTON_LEFT:_test_left=pressed
	var e:=InputEventMouseButton.new()
	e.position=point
	e.button_index=button
	e.pressed=pressed
	root.push_input(e,true)
func _motion(point: Vector2) -> void:
	var e:=InputEventMouseMotion.new()
	e.position=point
	e.button_mask=MOUSE_BUTTON_MASK_LEFT if _test_left else 0
	root.push_input(e,true)
func _contact_capture(label:String)->void:
	var path:=OS.get_environment("MEADOWS_LAKE_CONTACT_PROOF")
	if path.is_empty() or DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(path)
	assert(root.get_texture().get_image().save_png(path.path_join(label+".png"))==OK)

func _point(body: Node,p: Vector2) -> void:
	body.position=p
	body.location_id=w._entity_location(p)
	body.motion.reset_on_surface(p,0.0)
	body.velocity=Vector2.ZERO
	body._sync_projection()
func _screen(p: Vector2)->Vector2:return root.get_canvas_transform()*p
func _assign_player(body: Node) -> void:
	var art: Sprite2D=w._visual_for_target(body.entity_id)
	var screen: Vector2=w._hack_pick_rect(body).get_center()
	_hold_at(screen,true)
	assert(w._target==body.entity_id and w.editor.visible,"physical clone must have the ordinary living-body editor")
	assert(w.commit_target(body.entity_id,{"ai_enabled":false,"control_source":"PLAYER"}),"the same normal editor assigns clone control")


func _test() -> void:
	root.size=Vector2i(1024,640) if "--qa-compact" in OS.get_cmdline_user_args() else Vector2i(1280,800)
	w=Scene.instantiate()
	root.add_child(w)
	current_scene=w
	await _frames(8)
	var lake: Lake=w.duplication_lake
	assert(lake.plate.material is ShaderMaterial and lake.plate.material.shader.resource_path.ends_with("duplication_lake.gdshader"),"approved animated lake material in actual scene")
	var original: Node=w.actor
	_point(original,Geometry.MEADOW_GATE-Vector2(45,0))
	_key(KEY_E)
	await _frames(6)
	assert(lake.inside() and original.location_id==Geometry.ID,"ordinary E gate enters a real cave")
	w.world_clock.set_time_of_day(720)
	w.daylight.present()
	assert(w.daylight.night_mix>.7,"cave night independent of exterior time")
	assert(w.entities.get_entity(w.FOX_ID)==w._fox,"same registered meadow world")
	var contact:=Geometry.deep_contact(Geometry.ART.position.x+650)
	_point(original,contact+Vector2(0,64))
	await _frames(4)
	w.access.set_wand_mode("PLAYFUL")
	assert(w.hud.activate_tool("wand"))
	var slot: Vector2=w.hud.tool_center()
	_mouse(slot,MOUSE_BUTTON_LEFT,true)
	_motion(_screen(contact))
	for i in range(40):await process_frame
	_mouse(_screen(contact),MOUSE_BUTTON_LEFT,false)
	await _frames(4)
	# The held HUD gesture is exercised through ordinary input. It must leave
	# one real second wand, not a second selection of the same ProjectionField.
	assert(w.wand_pair.duplicate!=null,"wand dipped through carried HUD drag")
	assert(w.layer.get_children().any(func(child):return child is CopyFX and child.success and is_instance_valid(child.silhouette)),"one successful copy creates a real water cue and matching sprite overlay")
	assert(w.wand_pair.original!=w.wand_pair.duplicate)
	assert(lake.modes[Pair.ORIGINAL]=="PLAYFUL" and lake.modes[Pair.DUPLICATE]=="PLAYFUL")
	var second: Vector2=_screen(w.wand_pair.duplicate.ground_position-Vector2(0,5))
	assert(lake.other_at(second)==Pair.DUPLICATE,"second wand physically targetable")
	_hold_at(second,true)
	w._step_self_hack(1.0)
	_hold_at(second,false)
	assert(lake.modes[Pair.DUPLICATE]=="PLAYFUL","early release does not escalate")
	_hold_at(second,true)
	w._step_self_hack(3.21)
	_hold_at(second,false)
	assert(lake.modes[Pair.DUPLICATE]=="DEVELOPER" and w.access.wand_mode=="PLAYFUL","only target gains authority")
	_point(original,w.wand_pair.duplicate.ground_position+Vector2(20,0))
	_key(KEY_E)
	assert(w.wand_pair.retained==Pair.DUPLICATE and w.access.wand_mode=="DEVELOPER")
	await _frames(2)
	var first: Vector2=_screen(w.wand_pair.original.ground_position-Vector2(0,5))
	_hold_at(first,true)
	assert(w._target==Pair.ORIGINAL and w.editor.visible,"reverse physical target opens actual editor")
	assert(not w.commit_target(Pair.ORIGINAL,{"ACCESS_LEVEL_CODE":"ACCESS_LEVEL = ROOT"}))
	assert(w.editor.entries["Заклинания"].any(func(spec):return spec.id=="SPELL_ENABLED_12"))
	assert(not w.commit_target(Pair.ORIGINAL,{"SPELL_ENABLED_12":true}),"no fifth physical slot")
	assert(w.commit_target(Pair.ORIGINAL,{"ACCESS_LEVEL_CODE":"ACCESS_LEVEL = ORDINARY","SPELL_POWER_0":13,"SPELL_ENABLED_3":false,"SPELL_ENABLED_12":true}))
	assert(w.magic.loadouts[Pair.ORIGINAL].powers[0]==13 and w.magic.loadouts[Pair.DUPLICATE].powers[0]!=13)
	assert(w.magic.loadouts[Pair.ORIGINAL].slots==[0,1,2,12] and w.magic.loadouts[Pair.DUPLICATE].slots==[0,1,2,3])
	assert(lake.modes[Pair.ORIGINAL]=="ORDINARY" and lake.modes[Pair.DUPLICATE]=="DEVELOPER")
	# Move into the same actual water volume. No button or direct copy call.
	_point(original,contact)
	await _frames(4)
	var clone: Node=w.entities.get_entity(Lake.LUNA_COPY)
	assert(is_instance_valid(clone) and clone!=original,"physical contact produced a second Luna")
	assert(clone.record.get_components().is_empty() and not clone.accepts_player_input())
	assert(clone.get_parameter("ai_enabled") and clone.get_parameter("behavior_mode")=="WANDER","new full Luna has independent AI")
	assert(is_equal_approx(clone.get_parameter("size"),original.get_parameter("size")),"no chibi exception")
	assert(w.entities.get_entity(w.ENTITY_ID)==original)
	# A real observer assignment must go through the ordinary wand editor.
	# Re-entering the water does not reset the original's own five-second cooldown.
	_point(clone,Vector2(contact.x-220,660))
	_point(original,clone.position+Vector2(50,0))
	await _frames(3)
	_key(KEY_E)
	assert(w.actor==original and w.access.wand_mode=="DEVELOPER","an autonomous clone is not secretly player-controlled by E")
	_assign_player(clone)
	assert(not lake.clone_acts.has(clone.entity_id) or not clone.get_parameter("ai_enabled"))
	_point(original,contact)
	await _frames(110)
	assert(w.entities.get_entity(Lake.clone_id(2))==null,"re-entry cannot bypass individual five-second cooldown")
	await _frames(220)
	var clone_two: Node=w.entities.get_entity(Lake.clone_id(2))
	assert(is_instance_valid(clone_two) and clone_two!=clone and clone_two.get_parameter("ai_enabled"),"continuous water contact makes another autonomous full Luna")
	var capture:=OS.get_environment("MEADOWS_LAKE_CAPTURE")
	if not capture.is_empty():
		for i in 12:await process_frame
		await RenderingServer.frame_post_draw
		assert(root.get_texture().get_image().save_png(capture)==OK)
	var next: Vector2=clone.position
	_point(original,next+Vector2(50,0))
	await _frames(3)
	_key(KEY_E)
	assert(w.actor==clone and clone.accepts_player_input() and not original.accepts_player_input(),"E switches original observer without moving either")
	await _contact_capture("01-controlled-clone")
	w.return_to_luna()
	assert(w.actor==original and original.accepts_player_input() and not clone.accepts_player_input())
	assert(not w.projection.carried,"switching the observer cannot teleport the physical wand")
	# Move both near one another and away from the floor wand; shift+E selects
	# a second observer while still driving both actual bodies.
	_point(original,Vector2(contact.x-220,660))
	_point(clone,original.position+Vector2(55,0))
	# Recover the physical wand, rather than assigning control without one.
	# Wand is a real falling object. Let it settle, then explicitly aim at
	# the painted floor wand instead of reusing the stale clone cursor.
	for i in 90:
		if w._wand_drop_motion.grounded:break
		await physics_frame
	_point(original,w.projection.ground_position+Vector2(15,0))
	await _frames(3)
	var wand_center:Vector2=w._ground_wand.get_global_transform_with_canvas()*w._ground_wand.get_rect().get_center()
	_motion(wand_center)
	assert(w._interaction_context(wand_center)=="PICK_TOOL",str([wand_center,w._interaction_context(wand_center)]))
	_key(KEY_E)
	assert(w.projection.carried)
	await _contact_capture("02-original-wand-recovered")
	_point(original,Vector2(contact.x-220,660))
	_point(clone,original.position+Vector2(55,0))
	_point(clone_two,original.position+Vector2(110,0))
	await _frames(3)
	_assign_player(clone)
	_assign_player(clone_two)
	# Two valid observers are available; aim at the one actually desired.
	_motion(w._hack_pick_rect(clone).get_center())
	_key(KEY_E,true)
	assert(w.actor==clone and original.accepts_player_input() and clone.accepts_player_input() and lake.dual)
	await _contact_capture("03-dual-observer")
	var a: Vector2=original.position
	var b: Vector2=clone.position
	var c: Vector2=clone_two.position
	w.set_test_input(Vector2.RIGHT)
	await _frames(18)
	w.set_test_input(Vector2.ZERO)
	assert(original.position.x>a.x and clone.position.x>b.x and clone_two.position.x>c.x,"three independently controlled bodies actually move")
	w.return_to_luna()
	assert(w.actor==original and not lake.dual and not clone.accepts_player_input())
	await _frames(125) # allow the earlier Luna copy's lake-wide cooldown to elapse
	# The real fox body enters water, retaining its original identity and not
	# creating a second rare module. Copy uses the species visual constructor.
	var f: Node=w._fox
	f.set_parameter("behavior_mode","IDLE")
	f.set_parameter("ai_enabled",false)
	_point(f,Geometry.deep_contact(contact.x+180))
	await _frames(5)
	var copy: Node=w.entities.get_entity(Lake.COPY_PREFIX+"1")
	assert(is_instance_valid(copy) and copy.record.category=="fox" and copy!=f)
	assert(copy.record.get_components().is_empty())
	assert(lake.lake_cooldown>0.0,"successful copy starts shared lake cooldown")
	# Deeper physical births need time to wade the full shelf, not a shallow 2s limit.
	for frame in 360:
		if not lake.birth_egress.has(copy.entity_id):break
		await physics_frame
	assert(not lake.birth_egress.has(copy.entity_id) and not Geometry.water_touch(copy.position),"a copied fox walks itself out before ordinary AI resumes")
	assert(not copy.get_parameter("ai_enabled"),"emergence did not change copied AI settings")
	# Item drag test: choose a real pocket item then drop it in the same water.
	var item: Node=w._inventory_bodies["DONUT"]
	assert(item.set_parameter("size",.85))
	_point(original,contact+Vector2(-120,65))
	await _frames(3)
	_key(KEY_I)
	var index: int=w.backpack.items.find("DONUT")
	var item_slot: Vector2=w.hud.slot_visual_rect(index).get_center()
	_mouse(item_slot,MOUSE_BUTTON_LEFT,true)
	_motion(_screen(Geometry.deep_contact(contact.x-120)))
	_mouse(_screen(Geometry.deep_contact(contact.x-120)),MOUSE_BUTTON_LEFT,false)
	await _frames(4)
	var item_copy: Node=w.entities.get_entity(Lake.COPY_PREFIX+"2")
	assert(is_instance_valid(item_copy) and not item.stowed,"ordinary bag dip produces another real item")
	assert(is_equal_approx(item_copy.get_parameter("size"),item.get_parameter("size")))
	assert(item_copy.get_meta(&"loose_art").scale.is_equal_approx(item.get_meta(&"loose_art").scale),"duplicated hacked object uses the same canonical visual scale")
	_key(KEY_ESCAPE)
	# Even naturally invisible entities use the same physical water contract.
	# Their copy must not bypass the separate SEE_INVISIBLE/eyes laws.
	var emot: Node=w.entities.get_entity(w.utility_artifacts.antimemetic.EMOT)
	emot.set_parameter("ai_enabled",false)
	emot.set_parameter("behavior_mode","IDLE")
	_point(emot,Geometry.deep_contact(contact.x-260))
	await _frames(4)
	assert(w.entities.get_entity(Lake.COPY_PREFIX+"3")==null,"a second source waits for the shared cooldown instead of instant chain cloning")
	await _frames(125)
	var emot_copy: Node=w.entities.get_entity(Lake.COPY_PREFIX+"3")
	assert(is_instance_valid(emot_copy) and emot_copy.record.category=="emot" and emot_copy.has_meta(&"antimemetic_art"),"copy inherits real invisible species art and identity")
	w.utility_artifacts.antimemetic.present(0.0)
	assert(not emot.visible and not emot_copy.visible,"water copy must not reveal hidden fauna")
	# Round-trip actual JSON state, including active duplicate wand and bodies.
	assert(clone.set_parameter("see_invisible",true) and original.set_parameter("see_invisible",false))
	assert(lake.select_body(clone.entity_id,false))
	var data: Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w)))
	var fresh: Node=Scene.instantiate()
	root.add_child(fresh)
	assert(fresh.restore_meadow_profile(data),"new cave profile restores without migration loss")
	assert(fresh.duplication_lake.inside() and fresh.wand_pair.retained==Pair.DUPLICATE and fresh.duplication_lake.modes[Pair.ORIGINAL]=="ORDINARY")
	assert(fresh.entities.get_entity(Lake.LUNA_COPY)!=null and fresh.entities.get_entity(Lake.COPY_PREFIX+"2")!=null)
	assert(fresh.entities.get_entity(Lake.clone_id(2))!=null and fresh.duplication_lake.hero_art.has(Lake.clone_id(2)),"multiple Luna identities survive profile roundtrip")
	assert(is_equal_approx(fresh.duplication_lake.lake_cooldown, lake.lake_cooldown),"lake cooldown survives save/reload")
	assert(fresh.entities.get_entity(Lake.COPY_PREFIX+"3").has_meta(&"antimemetic_art"),"invisible duplicate restored with correct species renderer")
	assert(fresh.actor.entity_id==Lake.LUNA_COPY and fresh.actor.get_parameter("see_invisible") and not fresh.entities.get_entity(w.ENTITY_ID).get_parameter("see_invisible"))
	assert(not fresh.layer.get_children().any(func(child):return child is CopyFX),"temporary materialization presentation is not persisted")
	fresh.free()
	w.cam.make_current()
	w.return_to_luna()
	# A second independently controlled Luna is a genuine carrier, not
	# a separate copy of the held creature. Both must cross the actual
	# nearby gate with it, even while the selected observer walks alone.
	# Select both before positioning. Otherwise the independent clone's
	# real autonomous motion during these three frames can put the fox
	# outside the native 30-unit pickup reach (34.47 in the prior baseline).
	assert(lake.select_body(clone.entity_id,true))
	assert(lake.select_body(original.entity_id,true))
	assert(lake.dual and clone.accepts_player_input())
	_point(original,Geometry.CAVE_GATE+Vector2(35,0))
	_point(clone,original.position+Vector2(55,0))
	_point(f,clone.position+Vector2(25,0))
	assert(f.set_parameter("pickable",true) and f.set_parameter("size",.7))
	await _frames(3)
	assert(clone.position.distance_to(f.position)<=clone.BOARD_RADIUS,"fixture must be within real pickup reach")
	assert(clone.try_pick_up(f),"real companion attachment")
	var identity_count:int=w.entities.list_ids().size()
	_key(KEY_E)
	assert(not lake.inside() and original.location_id==w.LevelID)
	assert(clone.location_id==w.LevelID and f.location_id==w.LevelID and f.is_carried_by(clone) and clone.position==f.position,"whole nearby companion crosses instead of splitting")
	assert(w.entities.list_ids().size()==identity_count and w._entity_location(f.motion._safe_position)==w.LevelID)
	await _frames(8)
	var held_art:Sprite2D=w._visual_for_target(f.entity_id)
	var held_row:Dictionary=w.carry_interaction.tracks[clone.entity_id]
	assert(lake.hero_art[clone.entity_id].visual_state=="fox_carry" and held_art.pose=="held" and not held_art.ground_contact.visible)
	assert((held_art.position+held_art.carry_contact()).distance_to(held_row.palm)<2.,"inactive controlled clone keeps the actual fox at its own palm")
	assert(clone.try_drop())
	await _frames(2)
	assert(not w.carry_interaction.tracks.has(clone.entity_id) and held_art.z_index==0 and held_art.ground_contact.visible)
	assert(not f.is_attached())
	w.return_to_luna()
	assert(not lake.dual and not clone.accepts_player_input())
	assert(w.world_clock.minute_of_day()>=720 and w.entities.get_entity(Lake.LUNA_COPY)!=null)
	print("MEADOWS DUPLICATION LAKE OK: physical gates, water contact, symmetric independent wands, bodies, item and persistence")
	quit()

func _hold_at(point:Vector2,down:bool)->void:
	var move:=InputEventMouseMotion.new()
	move.position=point
	root.push_input(move,true)
	var event:=InputEventKey.new()
	event.keycode=KEY_H
	event.physical_keycode=KEY_H
	event.pressed=down
	root.push_input(event,true)
