extends SceneTree
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Entry=preload("res://scenes/meadows/interface_demo.tscn")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Lake=preload("res://scripts/meadows/meadow_lake_geometry.gd")
var w:Node
var host:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(seconds:float):
	for i in ceili(seconds*hz):await physics_frame
	await process_frame
func place(b:Node,p:Vector2):
	b.position=p
	b.motion.reset_on_surface(p,0.0)
	b.velocity=Vector2.ZERO
	b._impulse_velocity=Vector2.ZERO
	b._sync_projection()
func key(code:Key):
	for down in [true,false]:
		var e:=InputEventKey.new()
		e.keycode=code
		e.physical_keycode=code
		e.pressed=down
		w._input(e)
func click(at:Vector2):
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT
		e.position=at
		e.pressed=down
		w._input(e)
func open_camera():
	assert(w.hud.activate_tool("wand"))
	assert(w._place_showcase_tool("camera",w.actor.position+Vector2(65,0),0.))
	await frames(1.)
	var icon:Sprite2D=w._showcase_ground["camera"].icon
	var at:=icon.get_global_transform_with_canvas()*icon.get_rect().get_center()
	assert(w._showcase_tool_at(at)=="camera")
	for rights in ["ORDINARY","PLAYFUL"]:
		assert(w.access.set_wand_mode(rights))
		_aim_hack(at)
		assert(w._target.is_empty())
	assert(w.access.set_wand_mode("DEVELOPER"))
	_aim_hack(at)
	assert(w._target=="CAMERA" and w.editor.visible and w.pause_world.mode=="editor")
	assert(w.editor.controls.keys()==["CAMERA_MODE","FOLLOW_TARGET"])
func choose(mode:String,id:String):
	for field in {"CAMERA_MODE":mode,"FOLLOW_TARGET":id}:
		var drop:OptionButton=w.editor.controls[field]
		var found:=false
		for index in drop.item_count:
			if drop.get_item_metadata(index)=={"CAMERA_MODE":mode,"FOLLOW_TARGET":id}[field]:
				drop.select(index)
				drop.item_selected.emit(index)
				found=true
				break
		assert(found)
	w.editor.submitted.emit("CAMERA",w.editor.pending.duplicate())
	assert(w._target.is_empty())
func _test():
	hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
	Engine.physics_ticks_per_second=hz
	root.size=Vector2i(1024,640) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1024" else Vector2i(1280,800)
	if OS.get_environment("LUNA_CAMERA_HOST")=="1":
		host=Session.instantiate()
		host.profile_path="user://camera_target_host_%d_%d.json"%[hz,root.size.x]
		host.display_path="user://camera_target_display_%d_%d.cfg"%[hz,root.size.x]
		root.add_child(host)
		current_scene=host
		await frames(.3)
		w=host.world
	else:
		w=Entry.instantiate()
		w.profile_path="user://camera_target_%d_%d.json"%[hz,root.size.x]
		root.add_child(w)
		current_scene=w
	await frames(.2)
	var u=w.utility_artifacts
	var a=w.actor
	var fox=w._fox
	assert(fox.set_parameter("ai_enabled",false) and fox.set_parameter("control_source","NONE"))
	place(a,Vector2(590,444))
	place(fox,Vector2(390,350))
	w.cam.position_smoothing_enabled=false
	w._update_camera()
	w.cam.force_update_scroll()
	await open_camera()
	assert(not w.commit_target("CAMERA",{"CAMERA_MODE":"LOCKED","FOLLOW_TARGET":"INVALID_ID"}))
	assert(not u.camera_locked and u.camera_target.is_empty() and a.accepts_player_input())
	choose("FOLLOW",fox.entity_id)
	assert(w.camera_subject()==fox and a.get_parameter("ai_enabled") and u.camera_released_luna)
	assert(not fox.accepts_player_input())
	key(KEY_B)
	assert(not w.hud.bag_open)
	key(KEY_M)
	assert(not w.hud.map_large)
	var initial:Vector2=w.cam.position
	place(fox,Vector2(845,440))
	await frames(.2)
	assert(w.cam.position.x>initial.x+20.)
	assert(w.save_meadow_profile())
	var saved:Dictionary=JSON.parse_string(JSON.stringify(Profile.make(w),"",true,true))
	assert(saved.camera_target==fox.entity_id and saved.camera_released_luna)
	var restored=Entry.instantiate()
	root.add_child(restored)
	assert(restored.restore_meadow_profile(saved))
	assert(restored.camera_subject().entity_id==fox.entity_id and restored.actor.get_parameter("ai_enabled"))
	# Missing/dead targets recover the camera-owned autonomy, never delete a body.
	var dead=restored.entities.get_entity(fox.entity_id)
	assert(dead.set_parameter("alive",false))
	restored._update_camera()
	assert(restored.camera_subject()==restored.actor and restored.actor.accepts_player_input())
	restored.queue_free()
	await process_frame
	w.cam.make_current()
	key(KEY_HOME)
	assert(w.camera_subject()==a and a.accepts_player_input() and not u.camera_locked)
	assert(w._pick_showcase_tool("camera"))
	# Existing simultaneous input is not replaced by target selection.
	place(a,Vector2(590,444))
	place(fox,Vector2(390,350))
	assert(fox.set_parameter("control_source","PLAYER"))
	w._update_camera()
	w.cam.force_update_scroll()
	await open_camera()
	choose("LOCKED",fox.entity_id)
	assert(u.camera_locked and a.accepts_player_input() and fox.accepts_player_input())
	assert(w._pick_showcase_tool("camera") and w.hud.activate_tool("camera"))
	var anchor:Vector2=w.cam.position
	var p1:Vector2=a.position
	var p2:Vector2=fox.position
	w.set_test_input(Vector2.RIGHT)
	await frames(.65)
	w.set_test_input(Vector2.ZERO)
	assert(a.position.x>p1.x+15 and fox.position.x>p2.x+15 and w.cam.position.is_equal_approx(anchor))
	key(KEY_E)
	assert(not u.camera_locked and w.camera_subject()==fox and a.accepts_player_input() and fox.accepts_player_input())
	# Explicitly disconnect main Luna: the selected fox still receives jump.
	assert(a.set_parameter("ai_enabled",true))
	key(KEY_SPACE)
	await frames(.15)
	assert(fox.motion.elevation>0 and a.motion.grounded)
	key(KEY_HOME)
	assert(a.accepts_player_input() and fox.accepts_player_input() and w.camera_subject()==a)
	# A fox can be moved via the existing exact-address travel law.
	place(fox,Vector2(760,440))
	assert(Travel.move_to_address(w,fox,Lake.ID))
	place(fox,Vector2(2550,600))
	place(a,Lake.MEADOW_GATE)
	await frames(.12)
	assert(w.hud.activate_tool("wand"))
	key(KEY_E)
	await frames(.3)
	assert(w.duplication_lake.inside() and fox.location_id==Lake.ID)
	w.cam.force_update_scroll()
	assert(w.camera_subject()==a)
	place(a,Vector2(2390,630))
	w._update_camera()
	w.cam.force_update_scroll()
	assert(fox.set_parameter("control_source","NONE"))
	await open_camera()
	choose("FOLLOW",fox.entity_id)
	assert(w.camera_subject()==fox and u.camera_released_luna)
	var lake_anchor:Vector2=w.cam.position
	place(fox,Vector2(3000,630))
	await frames(.2)
	assert(w.cam.position.x>lake_anchor.x+20 and w.cam.limit_left==Lake.ART.position.x)
	assert(w.save_meadow_profile())
	var cave_save:Dictionary=Profile.make(w)
	var cave=Entry.instantiate()
	root.add_child(cave)
	assert(cave.restore_meadow_profile(cave_save))
	assert(cave.duplication_lake.inside() and cave.camera_subject().entity_id==fox.entity_id)
	cave.queue_free()
	await process_frame
	w.cam.make_current()
	# Existing travel of the observed body leaves the camera safely with Luna.
	assert(Travel.move_to_address(w,fox,w.LevelID))
	w._update_camera()
	assert(w.camera_subject()==a and a.accepts_player_input())
	key(KEY_HOME)
	assert(w.camera_subject()==a and a.accepts_player_input())
	var legacy:Dictionary=Profile.make(w)
	legacy.erase("camera_target")
	legacy.erase("camera_released_luna")
	var old=Entry.instantiate()
	root.add_child(old)
	assert(old.restore_meadow_profile(legacy) and old.camera_subject()==old.actor)
	old.queue_free()
	await process_frame
	var malformed:Dictionary=saved.duplicate(true)
	malformed.camera_target=42
	assert(not Profile.valid_envelope(malformed))
	malformed=saved.duplicate(true)
	malformed.camera_locked=true
	assert(not Profile.valid_envelope(malformed))
	print("MEADOWS CAMERA TARGET OK: real editor and rights, independent observation/input, invalid target, profile, fallback, multibody jump ",hz," FPS ",root.size)
	if is_instance_valid(host):host.queue_free()
	else:w.queue_free()
	await process_frame
	quit(0)

func _aim_hack(point:Vector2)->void:
	var move:=InputEventMouseMotion.new()
	move.position=point
	w._input(move)
	key(KEY_H)
