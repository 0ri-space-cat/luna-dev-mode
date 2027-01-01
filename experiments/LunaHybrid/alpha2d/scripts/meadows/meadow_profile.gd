extends RefCounted
const Rift=preload("res://alpha2d/scripts/meadows/meadow_rift.gd")
const PropForms=preload("res://alpha2d/scripts/meadows/meadow_prop_forms.gd")
const UtilityArtifacts = preload("res://alpha2d/scripts/meadows/meadow_utility_artifacts.gd")
## F6 only. The Adventure envelope is deliberately never read or overwritten.
const Store = preload("res://alpha2d/scripts/runtime2d/save_store_2d.gd")
const PATH := "user://luna_meadows_prototype.json"
const KIND := "luna_meadows_prototype"
const VERSION := 1
const ENTRY := "res://alpha2d/scenes/meadows/interface_demo.tscn"
const SESSION := "res://alpha2d/scenes/meadows/meadow_session.tscn"
const Body = preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Tools = preload("res://alpha2d/scripts/meadows/meadow_tool_showcase.gd")
const Capsule = preload("res://alpha2d/scripts/meadows/meadow_leia_capsule.gd")
const FaunaBody = preload("res://alpha2d/scripts/skeleton/fauna_body_2d.gd")
const Fauna = preload("res://alpha2d/scripts/meadows/meadow_fox_visual.gd")
const FlowTransit=preload("res://alpha2d/scripts/meadows/meadow_flow_transit.gd")
const DailySchedule=preload("res://alpha2d/scripts/meadows/meadow_daily_schedule.gd")
const AutonomousRoute=preload("res://alpha2d/scripts/meadows/meadow_autonomous_route.gd")
const Colors=preload("res://alpha2d/scripts/meadows/meadow_color_states.gd")
const Hue = preload("res://alpha2d/scripts/meadows/remote_fox_palette.gd")
const Icons = preload("res://alpha2d/scripts/meadows/yuki_icons.gd")
const Lamp = preload("res://alpha2d/scripts/meadows/meadow_reality_stamp.gd")
const Door = preload("res://alpha2d/scripts/meadows/meadow_luna_door.gd")
const DiaryModel = preload("res://alpha2d/scripts/meadows/meadow_diary_model.gd")
const Dial = preload("res://alpha2d/scripts/meadows/meadow_arcade_dial.gd")
const WandProjection=preload("res://alpha2d/scripts/meadows/meadow_wand_projection.gd")
const WandMagic=preload("res://alpha2d/scripts/skeleton/wand_magic_2d.gd")
const Lake=preload("res://alpha2d/scripts/meadows/meadow_duplication_lake.gd")
const Clock = preload("res://alpha2d/scripts/runtime2d/world_clock_2d.gd")
const PlayerProfile=preload("res://alpha2d/scripts/meadows/meadow_player_profile.gd")

# The generic atomic writer keeps the last parseable V2 file. A Meadows
# profile also needs to pass its gameplay validator before it can replace
# a known-good backup. Suppress rotation only for that rejected primary.
class ProfileStore extends "res://alpha2d/scripts/runtime2d/save_store_2d.gd":
	var rejected_primary := ""
	func _read_file(path: String) -> Dictionary:
		if path==rejected_primary: return {}
		return super._read_file(path)

static func pair(v: Vector2) -> Array:
	return [v.x,v.y]

static func point(v: Variant) -> Vector2:
	if not v is Array or v.size()!=2 or not number(v[0],-10000,10000) or not number(v[1],-10000,10000): return Vector2.INF
	return Vector2(v[0],v[1])

static func number(v: Variant, lo: float, hi: float) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and float(v)>=lo and float(v)<=hi

static func integer(v: Variant, lo: int, hi: int) -> bool:
	return number(v,lo,hi) and int(v)==float(v)

static func valid_tool_flight(data:Variant,at:Vector2,height:float)->bool:
	if not data is Dictionary:return false
	if data.is_empty():return true
	var anchor:Variant=data.get("anchor")
	# A real one-way deck can catch an artifact at a marginal contact
	# above its last full-footprint recovery anchor. Such a grounded
	# trajectory is not a fabricated landing and must persist exactly.
	return data.get("grounded") is bool and number(data.get("elevation"),height-.01,height+300.) and number(data.get("vertical_speed"),-1000.,1000.) and (not data.grounded or absf(float(data.vertical_speed))<.001) and anchor is Array and anchor.size()==3 and number(anchor[0],-10000.,10000.) and number(anchor[1],-10000.,10000.) and number(anchor[2],0.,1000.) and Vector2(anchor[0],anchor[1]).distance_to(at)<.1 and absf(float(anchor[2])-height)<.1

static func tool_motion(motion:Body.ElevationMotion,at:Vector2,decks:Array[Dictionary])->Dictionary:
	if motion.grounded and is_equal_approx(motion.elevation,motion._safe_elevation) and motion._safe_position.distance_to(at)<.01:return {}
	return motion.snapshot(at,decks)


static func has_save(path := PATH) -> bool:
	return FileAccess.file_exists(path) or FileAccess.file_exists(path+".bak")

static func make(w: Node, reconcile:=true) -> Dictionary:
	if w.wand_projection.phantom_active():return {}
	w.wand_custody.sync(w)
	if reconcile:
		w.module_runtime.anger.reconcile()
		w.fountain_supply.sync(w)
	var world: Dictionary = w.make_snapshot()
	var u = w.utility_artifacts
	var room := {}
	if w.luna_door.in_room:
		var d = w.luna_door
		room = {"position":pair(w.actor.position),"motion":w.actor.motion.snapshot(w.actor.position,w.actor.surfaces)}
	# A pocket body keeps identity, exact stats and components but has no
	# physical world footprint. Give its serialized motion a safe exterior anchor.
	for entry: Dictionary in world.entities:
		var b: Body = w.entities.get_entity(entry.id)
		entry.components = b.record.get_components()
		var prop_form:=PropForms.form(b)
		if not prop_form.is_empty():entry.prop_form=prop_form
		var colors_state:=Colors.state(b)
		if not colors_state.is_empty():entry.color_states=colors_state.duplicate(true)
		var schedule_state:=DailySchedule.state(b)
		if not schedule_state.is_empty():entry.daily_schedule_state=schedule_state.duplicate(true)
		var patrol_state:=AutonomousRoute.state(b)
		if not patrol_state.is_empty():entry.authored_walk_state=patrol_state.duplicate(true)
		if b.turning_red_recovery>0.0:entry.turning_red=w.module_runtime.anger.save_body(b)
		# Meta exterior parking is never an inventory state in a save.
		entry.stowed = b.stowed and b!=w.actor
		var transit:=FlowTransit.state(b)
		if not transit.is_empty():entry.flow_transit=transit.duplicate(true)
		entry.care = pair(b.get_meta(u.TAMA_CARE,Vector2(.55,.66)))
		if b.get_meta(u.TAMA_CARED,false):entry.tama_cared=true
		entry.dials=b.get_meta("meadow_arcade_dials",{}).duplicate(true)
		entry.seat=b.seat_snapshot()
		if b is FaunaBody:
			entry.fauna={"death":b.death_remaining,"birth_height":b.birth_height}
			if b.record.category=="fox":
				entry.fox_fields={"run_up_distance":b.get_parameter("run_up_distance"),"pounce_power":b.get_parameter("pounce_power")}
		entry.birth = pair(b.birth_point) if b is FaunaBody and b.birth_point.is_finite() else pair(w._entrance)
		var art = w._visual_for_target(entry.id)
		if is_instance_valid(art) and art.has_meta("base_size"): entry.item_base_size=art.get_meta("base_size")
		if art is Fauna:
			# Preserve the actual painted swatches, not merely a named preset.
			var colors := []
			if art.coat_palette != &"original":
				for i in (9 if art.coat_mask_has_trim else 6):
					var c: Color = art.material.get_shader_parameter(Fauna.COAT_SLOTS[i])
					colors.append([c.r,c.g,c.b,c.a])
			entry.coat = {"id":String(art.coat_palette),"colors":colors,"cooling":float(art.material.get_shader_parameter("cream_cooling")) if not colors.is_empty() else 0.0}
		if b==w.actor and b.stowed and is_instance_valid(w.meta_host) and w.meta_host.outside:
			var at: Vector2 = w.meta_host.safe_return_anchor()
			if not at.is_finite(): at=w.meta_host.safe_return_anchor(false)
			if not at.is_finite(): at=w.meta_host._outside_anchor
			var h: float = w.meta_host._outside_height
			entry.position=pair(at)
			entry.location_id=w._entity_location(at)
			entry.motion={"elevation":h,"vertical_speed":0.0,"grounded":true,"anchor":[at.x,at.y,h]}
			entry.dynamics.impulse_velocity=[0,0]
		if b.stowed and b==u.capsule.body:
			var parked:Vector3=w.observation_gates.parked_checkpoint(b)
			if parked.is_finite():
				var point:=Vector2(parked.x,parked.y)
				entry.position=pair(point)
				entry.location_id=w._entity_location(point)
				entry.motion={"elevation":parked.z,"vertical_speed":0.0,"grounded":true,"anchor":[parked.x,parked.y,parked.z]}
				entry.dynamics.impulse_velocity=[0,0]
		if (b.stowed and transit.is_empty() and b!=u.capsule.body and b!=w.actor) or (b==w.actor and not room.is_empty()):
			var at: Vector2 = w.luna_door._return_position if b==w.actor else w._entrance
			var h: float = w.luna_door._return_height if b==w.actor else 0.0
			entry.position = pair(at)
			entry.location_id=w._entity_location(at)
			entry.motion = {"elevation":h,"vertical_speed":0.0,"grounded":true,"anchor":[at.x,at.y,h]}
			entry.dynamics.impulse_velocity = [0,0]
	var ground := {}
	for id in w._showcase_ground:
		var item: Dictionary = w._showcase_ground[id]
		ground[id] = {"point":pair(item.point),"height":item.drop._safe_elevation}
		if id!=Door.ID:
			var trajectory:=tool_motion(item.drop,item.point,w._surfaces)
			if not trajectory.is_empty():ground[id].motion=trajectory
	var second_wand:Dictionary={}
	var other=w.wand_pair.other()
	if other!=null and not other.carried:
		var motion=w.duplication_lake.other_motion
		second_wand={"height":motion.snapshot().anchor[2],"motion":tool_motion(motion,other.ground_position,w._surfaces)}
	var marks := {}
	for id in u.reality_stamp.marks:
		var m: Dictionary = u.reality_stamp.marks[id]
		marks[id] = {"remaining":m.remaining,"token":m.token,"ability":m.ability}
		if m.get("rift",false):marks[id].rift=true
	var encounters := {}
	for id in u._encountered:
		encounters[id] = u._encountered[id].label
	var map_points := {}
	for id in w._known_map_points: map_points[id] = pair(w._known_map_points[id])
	var portals := []
	for i in 2:
		var p: Vector3 = u.portals._points[i]
		var art: Vector3 = u.portals._art_points[i]
		var row:Dictionary={"point":[p.x,p.y,p.z],"art":[art.x,art.y,art.z],"size":u.portals._sizes[i],"wall":u.portals._wall_ends[i],"location_id":u.portals.endpoint_location(i)} if p.is_finite() else {}
		if not row.is_empty() and row.wall:row.surface_id=u.portals.wall_mouth_id(p,art,float(row.size))
		portals.append(row)
	return {"format":Store.FORMAT,"kind":KIND,"version":VERSION,"world":world,"script_recovery":w.script_recovery.snapshot(),"time_direction":u.time_direction,"forward_episodes":u.time_forward.episodes.snapshot(),"reverse_pull_threshold":u.reverse_pull_threshold,
		"loose_tool_velocity":w.loose_tools.snapshot(w),"rift_states":w.rift.snapshot(),"potion_puddles":w.rift.puddles.snapshot(),"observation_gates":w.observation_gates.snapshot(),"observation_surfaces":w.observation_surfaces.snapshot(),"fragile_supports":w.observation_surfaces.fragile_snapshot(),"carrier_heights":w.observation_surfaces.carrier_snapshot(),"breakables":w.breakable_terrain.snapshot(),"ice_cells":w.ice_support.snapshot(),"crystal_defense":w.module_runtime.crystal.snapshot(),"from_ashes":w.module_runtime.ashes.snapshot(),"regeneration":w.module_runtime.regeneration.snapshot(),"self_duplicate":w.module_runtime.self_duplicate.snapshot(),"time_jump":w.module_runtime.time_jump.snapshot(),"burrow":w.module_runtime.burrow.snapshot(),"claw_grip":w.module_runtime.grip.snapshot(),"strong_hug":w.module_runtime.hug.snapshot(),"call_help":w.module_runtime.call_help.snapshot(),"clock":w.world_clock.snapshot(),"diary":w.diary.model.snapshot(),
		"bag":w.backpack.snapshot(),"bag_durability":w.bag_traveler.snapshot_durability(),"capacity":w._bag_capacity,"slot":w.hud.slot_selected,
		"tool":w.hud.active_tool(),"favorites":w.hud.favorites.duplicate(),"ground":ground,
		"duplication_lake":w.duplication_lake.snapshot(),"second_wand":second_wand,"wand":w.projection.snapshot(),"wand_custody":w.wand_custody.snapshot(),"wand_mode":w.access.wand_mode,"wand_height":w._wand_drop_motion.snapshot().anchor[2] if not w.projection.carried and not w.wand_custody.active() else 0.0,"wand_motion":tool_motion(w._wand_drop_motion,w.projection.ground_position,w._surfaces) if not w.projection.carried and not w.wand_custody.active() else {},
		"hero_profile":PlayerProfile.canonical_saved(w.active_character_key()),"mana":w.mana,"stamina":w.stamina,"magic":w.magic.snapshot({}),"wand_illusion":w.wand_projection.snapshot(),
		"zoom":w.hud.zoom_steps,"map_visible":w.hud.map_visible,"map_points":map_points,
		"capsule":u.capsule.body.entity_id if u.capsule.occupied() else "",
		"themes":u.tool_colors._selected.duplicate(),"marks":marks,"encounters":encounters,
		"recipes":u.brewing.learned.duplicate(),"brew_serial":u.brewing._serial,
		"summon_serial":u.summons.serial,"summon_id":u.summons.live_id,
		"scripts":w.notebook.profile_snapshot() if is_instance_valid(w.notebook) else {},
		"gravity":u.committed_gravity_index(),"gravity_groups":u.gravity_groups.duplicate(),"dinosaur_cooldowns":u.antimemetic.snapshot_cooldowns(),"sight_awakened":u.antimemetic.sight_awakened,"see_invisible":w.actor.get_parameter("see_invisible"),"camera_locked":u.camera_locked if room.is_empty() else w.luna_door._return_camera.locked,
		"camera_target":u.camera_target if room.is_empty() else "", "camera_released_luna":u.camera_released_luna if room.is_empty() else false,
		"meadow_zoom_ratio":minf(1.0,u.preferred_zoom()/w.MEADOW_ZOOM),"portal_aim_scale":u.portals.aim_scale,
		"camera":pair(w.cam.position if room.is_empty() else w.luna_door._return_camera.position),"room":room,"address_doors":w.luna_door.addresses.snapshot(),"portals":portals,
		"blind_trials":w.blind_passages.snapshot(),"eyes":w.observer.luna_eyes_open,"observer_direction":String(w.moon.direction),"window_limit":w.window_limit,"game_frame_solid":w.game_frame_solid,"remote":{"created":w.remote.created,"seen":w.remote._seen_props.duplicate(),"hue":w.remote.fox_hue,"painted":w.remote.paint_snapshot()} if is_instance_valid(w.remote) else {},
		"health_seen":w.entities.list_ids().filter(func(id):return w._health_known.has(w.entities.get_entity(id).get_instance_id()))}

static func valid_envelope(d: Dictionary) -> bool:
	if not PlayerProfile.valid(PlayerProfile.canonical_saved(d.get("hero_profile",PlayerProfile.LUNA))):return false
	if not WandProjection.valid_state(d.get("wand_illusion",{})) or not d.get("time_jump",{}) is Dictionary or not d.get("claw_grip",{}) is Dictionary or not d.get("strong_hug",{}) is Dictionary or not d.get("call_help",{}) is Dictionary:return false
	if not preload("res://alpha2d/scripts/meadows/meadow_blind_passages.gd").valid_envelope(d.get("blind_trials",[])):return false
	if not preload("res://alpha2d/scripts/meadows/meadow_script_recovery.gd").valid(d.get("script_recovery",{})):return false
	if d.get("format")!=Store.FORMAT or d.get("kind")!=KIND or d.get("version")!=VERSION: return false
	for key in ["world","clock","diary","bag","ground","wand","magic","themes","marks","encounters","recipes","scripts","map_points","room","remote"]:
		if not d.get(key) is Dictionary: return false
	for key in ["favorites","portals","health_seen"]:
		if not d.get(key) is Array: return false
	for key in ["capacity","tool","capsule","summon_id"]:
		if not d.get(key) is String: return false
	for key in ["map_visible","camera_locked","eyes"]:
		if not d.get(key) is bool: return false
	if d.has("observer_direction") and (not d.observer_direction is String or d.observer_direction not in ["east","south_east","south","south_west","west","north_west","north","north_east"]):return false
	if d.has("lantern") and not d.lantern is bool: return false
	if d.has("sight_awakened") or d.has("see_invisible"):
		if not d.get("sight_awakened") is bool or not d.get("see_invisible") is bool: return false
	elif not d.get("lantern") is bool: return false
	if not number(d.get("meadow_zoom_ratio",1.0),.01,1.0):return false
	if not number(d.get("portal_aim_scale",1.0),UtilityArtifacts.PortalPair.MIN_SCALE,UtilityArtifacts.PortalPair.MAX_SCALE):return false
	if not d.get("camera_target","") is String or not d.get("camera_released_luna",false) is bool:return false
	if d.get("camera_released_luna",false) and (d.get("camera_target","").is_empty() or d.camera_locked):return false
	if not d.get("window_limit",true) is bool or not d.get("game_frame_solid",true) is bool: return false
	if not d.get("dinosaur_cooldowns",{}) is Dictionary:return false
	if not d.get("rift_states",{}) is Dictionary or not d.get("potion_puddles",{}) is Dictionary or not d.get("second_wand",{}) is Dictionary:return false
	if not d.get("carrier_heights",{}) is Dictionary or not d.get("fragile_supports",{}) is Dictionary or not d.get("observation_surfaces",[]) is Array or not d.get("observation_gates",{}) is Dictionary or not d.get("address_doors",{}) is Dictionary:return false
	if not d.get("duplication_lake",{}) is Dictionary or not d.get("breakables",{}) is Dictionary or not d.get("ice_cells",{}) is Dictionary or not d.get("crystal_defense",{}) is Dictionary or not d.get("from_ashes",{}) is Dictionary or not d.get("regeneration",{}) is Dictionary or not d.get("self_duplicate",{}) is Dictionary: return false
	# Retired mode field: known legacy saves load with normal physics; no new mode is serialized.
	if d.has("game_mode") and (not d.game_mode is String or d.game_mode not in ["ADVENTURE","CREATIVE","SPECTATOR","HARDCORE"]):return false
	if not preload("res://alpha2d/scripts/meadows/meadow_forward_episodes.gd").valid_state(d.get("forward_episodes",{})):return false
	if not d.get("time_direction","REWIND") is String or d.get("time_direction","REWIND") not in ["REWIND","FORWARD"]:return false
	if not number(d.get("reverse_pull_threshold",3.0),0.0,10.0):return false
	if not UtilityArtifacts.valid_gravity_groups(d.get("gravity_groups",UtilityArtifacts.GRAVITY_GROUPS)):return false
	if d.get("wand_mode","DEVELOPER") not in ["ORDINARY","PLAYFUL","DEVELOPER"]: return false
	return number(d.get("mana"),0,100) and number(d.get("stamina"),0,100) and integer(d.get("slot"),-1,59) \
		and integer(d.get("zoom"),0,3) and integer(d.get("gravity"),0,UtilityArtifacts.FIELD_STRENGTHS.size()-1) and integer(d.get("brew_serial"),0,1000000) \
		and integer(d.get("summon_serial"),0,1000000) and number(d.get("wand_height"),0,1000) and point(d.get("camera")).is_finite()

static func write(w: Node,path := PATH) -> bool:
	# Do not serialize an in-flight portal, projectile or print as two bodies.
	if not w._profile_quiet(): return false
	if is_instance_valid(w.meta_host) and w.meta_host.outside and not w.meta_host.safe_return_anchor(false).is_finite():
		return false # Never write an outside checkpoint without real dry support.
	var data := make(w)
	if not valid_envelope(data): return false
	# Validate what actually passes through JSON, not the live Variant graph.
	# Stage a restore before committing so an unwritable gameplay state never
	# overwrites the last good save.
	var decoded: Variant=JSON.parse_string(JSON.stringify(data,"",true,true))
	if not decoded is Dictionary: return false
	if not _preflight(w,decoded,path): return false
	var store:=ProfileStore.new()
	# If the primary itself parsed but fails gameplay validation, don't copy
	# it over the last good backup. Read the primary directly, not the fallback.
	var primary:=store._read_file(path)
	if not primary.is_empty() and not _preflight(w,primary,path):
		store.rejected_primary=path
	return store.write_snapshot(data,path)

# Authoring data, not runtime state. A staged world needs the same level
# geometry, authored residents and QA fixture options as the actual source.
static func copy_world_blueprint(source:Node,target:Node)->void:
	for field in ["location_catalog_path","starting_location","qa_placeholder_cat","qa_breakable_enabled","qa_maple_enabled","qa_stone_enabled","qa_wood_enabled","qa_turtle_enabled","qa_turtle_palette_enabled","qa_underside_enabled","qa_profile_enabled","profile_hacking_enabled","developer_demo","tool_showcase_enabled","remote_enabled","notebook_enabled","cursor_aim_enabled"]:
		target.set(field,source.get(field))
	target.authored_console_anchors=source.authored_console_anchors.duplicate(true)
	target.authored_breakable_rocks.assign(source.authored_breakable_rocks)
	target.authored_observation_surfaces.assign(source.authored_observation_surfaces)
	target.authored_observation_gates.assign(source.authored_observation_gates)
	target.authored_static_camera_anchors.assign(source.authored_static_camera_anchors)
	target.authored_dinosaurs.assign(source.authored_dinosaurs)

static func _preflight(w: Node,data: Dictionary,path: String) -> bool:
	if not valid_envelope(data): return false
	var tree:=w.get_tree()
	if tree==null: return false
	var was_paused:=tree.paused
	tree.paused=true
	var trial: Node=load(ENTRY).instantiate()
	trial.profile_path=path
	copy_world_blueprint(w,trial)
	trial.hide()
	tree.root.add_child(trial)
	var ok: bool=trial.restore_meadow_profile(data)
	trial.replacing_entities=true
	trial.free()
	w.cam.make_current()
	tree.paused=was_paused
	return ok

# Restoring is staged on a fresh instance, never on a running player's scene.
# If validation fails, discard this instance and try the last complete backup.
static func load_scene(owner: Node,path := PATH) -> bool:
	var tree := owner.get_tree()
	if tree==null: return false
	var active_scene:=tree.current_scene
	var active_world:Node=active_scene.world if is_instance_valid(active_scene) and active_scene.scene_file_path==SESSION else active_scene
	if is_instance_valid(active_world) and active_world.get("wand_projection")!=null and active_world.wand_projection.phantom_active():return false
	var old_pause := tree.paused
	tree.paused = true
	var store := Store.new()
	for file in [path,path+".bak"]:
		var data := store._read_file(file)
		if not valid_envelope(data): continue
		# A current game hosted in a virtual viewport must be restored into a
		# new complete session, not a bare fixture that loses the desktop.
		# Direct simulation fixtures continue loading the same direct world.
		var active := tree.current_scene
		var hosted := is_instance_valid(active) and active.scene_file_path==SESSION
		var from_title := owner.scene_file_path=="res://alpha2d/scenes/meadows/alpha_title.tscn"
		var use_session := hosted or from_title
		var candidate: Node = load(SESSION if use_session else ENTRY).instantiate()
		candidate.profile_path = path
		if hosted:candidate.location_catalog_path=active.location_catalog_path
		elif not from_title:candidate.location_catalog_path=owner.location_catalog_path
		if use_session:
			candidate.display_path = active.display_path if hosted else owner.display_path
			if hosted:
				candidate.profile_hacking_enabled=active_world.profile_hacking_enabled
				if active_world.qa_profile_enabled:candidate.history_blueprint_source=active_world
		elif is_instance_valid(active_world) and active_world.get("qa_profile_enabled")==true:
			copy_world_blueprint(active_world,candidate)
		candidate.hide()
		tree.root.add_child(candidate)
		var restored_world: Node = candidate.world if use_session else candidate
		if restored_world.restore_meadow_profile(data):
			# Restore physical state first, then reconcile transient player
			# input. Loading from the title cannot leave V latched forever.
			var previous_world: Node = active.world if hosted else active
			if is_instance_valid(previous_world) and previous_world.get("_eyes_held")==true:
				restored_world._begin_eye_hold()
			else:
				restored_world._release_eye_hold(true)
			var old := tree.current_scene
			tree.current_scene = candidate
			candidate.show()
			tree.paused = false
			if is_instance_valid(old) and old!=candidate:
				old.queue_free()
			# Recover a semantically invalid primary without ever replacing the
			# known-good backup with its invalid contents.
			if file!=path:
				var tmp:=ProjectSettings.globalize_path(path+".recover")
				if DirAccess.copy_absolute(ProjectSettings.globalize_path(file),tmp)==OK:
					if DirAccess.rename_absolute(tmp,ProjectSettings.globalize_path(path))!=OK:
						DirAccess.remove_absolute(tmp)
			return true
		if is_instance_valid(restored_world):restored_world.replacing_entities=true
		candidate.free()
		if owner is Node2D and owner.get("cam") is Camera2D: owner.cam.make_current()
	tree.paused = old_pause
	return false

# In-memory time jump. Unlike load_scene this never opens, rotates or
# writes a profile and never falls back to some unrelated disk checkpoint.
# A complete fresh F6 is staged before the current scene or its history
# can change; there is only one authoritative active world at the commit.
static func rewind_scene(owner:Node,choice:Dictionary)->bool:
	if not is_instance_valid(owner) or not owner.history_jump_pending or not owner._profile_quiet():return false
	if owner.utility_artifacts.time_direction!="REWIND" or not owner.actor.accepts_player_input() or owner.world_clock.superposition_active():return false
	if owner.history_jump_ground:
		if owner.rift.ground_source("time-button").is_empty():return false
	elif owner.hud.active_tool()!="time-button" or not owner.tool_is_carried("time-button") or (owner.history_jump_corrupted and owner.rift.held_source("time-button").is_empty()):return false
	var tree:=owner.get_tree()
	if tree==null or tree.paused:return false
	var active:=tree.current_scene
	if not is_instance_valid(active):return false
	var hosted:=active.scene_file_path==SESSION
	if (hosted and active.world!=owner) or (not hosted and active!=owner):return false
	if hosted and not active.history_jump_allowed():return false
	var history=owner.world_history
	if not choice.get("stamp") is float:return false
	var age:float=history.now-choice.stamp
	var span:float=owner.history_jump_span
	if not number(span,8.,history.HOUR) or (not owner.history_jump_corrupted and not is_equal_approx(span,history.HOUR)):return false
	if not is_finite(age) or age<span-.000001 or age>span+history.MAX_GAP+.000001:return false
	var data:Dictionary=history.checkpoint(choice)
	if not valid_envelope(data) or (owner.history_jump_corrupted and data.get("rift_states",{}).has(owner.rift.tool_key("time-button"))):return false
	# Technical incident facts must not disappear or be re-counted from an
	# ordinary historical jump. The final court/meta ledger is not yet in F6.
	data["script_recovery"]=owner.script_recovery.snapshot()
	var candidate:Node=load(SESSION if hosted else ENTRY).instantiate()
	candidate.profile_path=owner.profile_path
	if hosted:
		candidate.location_catalog_path=active.location_catalog_path
		candidate.display_path=active.display_path
		candidate.history_blueprint_source=owner
	else:
		copy_world_blueprint(owner,candidate)
	tree.paused=true
	candidate.hide()
	tree.root.add_child(candidate)
	if hosted:candidate.adopt_history_shell(active)
	var next:Node=candidate.world if hosted else candidate
	if not is_instance_valid(next) or not next.restore_meadow_profile(data) or not history.commit_selection(choice):
		if is_instance_valid(next):next.replacing_entities=true
		candidate.free()
		if is_instance_valid(owner.cam):owner.cam.make_current()
		tree.paused=false
		return false
	next.world_history=history
	# A time jump replaces the scene, not the player's held key.
	if owner._eyes_held:next._begin_eye_hold()
	else:next._release_eye_hold(true)
	if owner.history_jump_corrupted:
		# Restore the true snapshot first. Only the explicit anomalous
		# calendar effect may then select a different daylight phase.
		if number(owner.history_jump_calendar,0.,1439.999) and next.world_clock.phase()==owner.history_departure_phase:
			next.world_clock.set_time_of_day(owner.history_jump_calendar)
		next.present_corrupted_time_arrival()
	# Deferred entry has unwound player input. Detach the old world before
	# unpausing: some of its children use explicit process modes, so hiding
	# the parent alone is not enough to prevent one last physical tick.
	active.hide()
	active.process_mode=Node.PROCESS_MODE_DISABLED
	owner.replacing_entities=true
	tree.current_scene=candidate
	tree.root.remove_child(active)
	active.queue_free()
	candidate.show()
	if hosted:candidate.refresh_cursor_limit()
	tree.paused=false
	return true

const NamedHeroes=preload("res://alpha2d/scripts/meadows/meadow_named_heroes.gd")
const NamedHeroBody=preload("res://alpha2d/scripts/meadows/meadow_named_hero_body.gd")
const NamedHeroPairs=preload("res://alpha2d/scripts/meadows/meadow_named_hero_pairs.gd")

static func restore(w: Node,d: Dictionary) -> bool:
	if not w.profile_key_permitted(PlayerProfile.canonical_saved(d.get("hero_profile",PlayerProfile.LUNA))):return false
	if w.wand_projection.phantom_active():return false
	if not valid_envelope(d) or not is_instance_valid(w.utility_artifacts) or w.passenger_routes.active() or not w.blind_passages.valid_snapshot(d.get("blind_trials",[])) or not d.world.get("entities") is Array: return false
	# Reject a valid generic Adventure loadout containing an unimplemented
	# Meadows spell before touching any live world or active wand.
	var staged_magic:=WandMagic.new(true)
	if not staged_magic.restore(d.get("magic",{})):return false
	for config in staged_magic.loadouts.values():
		if not config.slots.all(func(spell):return spell==-1 or spell in Lake.CASTABLE_SPELLS):return false
	var stopped:=0
	for row:Variant in d.world.get("entities",[]):
		if row is Dictionary and row.has("magic_stasis"):
			if not number(row.magic_stasis,0.,5.):return false
			if row.magic_stasis>0.:
				stopped+=1
				if stopped>1 or row.get("stowed",false) or not row.get("life") is Dictionary or not row.life.get("alive",false):return false
		if row is Dictionary and row.get("category")=="player" and w.passenger_routes.is_internal(str(row.get("location_id",""))):return false
	var u = w.utility_artifacts
	# Legacy handheld visibility migrates to innate perception, never to light.
	d = d.duplicate(true)
	if not d.has("see_invisible"):
		d.sight_awakened = d.lantern or d.encounters.has("emot")
		d.see_invisible = d.sight_awakened
		# A legacy lantern migration wins over any synthesized newer sight
		# metadata; old snapshots predate duplicate Luna bodies.
		if d.get("duplication_lake",{}).get("sight") is Dictionary:
			d.duplication_lake.sight[w.ENTITY_ID]=d.see_invisible
	if d.tool == "lantern": d.tool = "wand"
	for i in d.favorites.size():
		if d.favorites[i] == "lantern": d.favorites[i] = ""
	d.ground.erase("lantern")
	if not Clock.new().restore(d.clock) or not DiaryModel.new().restore(d.diary): return false
	var states: Variant = d.world.get("entities")
	if not states is Array or states.size()>w._entity_limit(): return false
	if not w.WandCustody.valid_state(w,d,states):return false
	if not NamedHeroPairs.valid_state(d.world.get("named_hero_pairs",{}),states) or not preload("res://alpha2d/scripts/meadows/meadow_delayed_echo.gd").valid_state(d.world.get("delayed_echo",{}),states):return false
	var ids := {}
	var modules := {}
	for row in states:
		if not row is Dictionary or not row.get("id") is String or not row.id.is_valid_identifier() or row.id.length()>96 or ids.has(row.id) or not row.get("stowed") is bool or not row.get("components") is Dictionary: return false
		if row.get("category") not in ["player","fox","turtle","cat","food","drink","prop","emot","emot_giant"] and not NamedHeroes.is_named(str(row.get("category",""))): return false
		if not NamedHeroes.valid_identity(row):return false
		if NamedHeroes.is_named(row.category):
			if not NamedHeroBody.valid_walk(row.get("hero_walk")) or row.stowed or row.has("fauna"):return false
			if row.hero_walk.has("warning") and row.category not in ["hero_oni","hero_yuki","hero_miya","hero_ori","hero_toffi","hero_leya"]:return false
			if row.hero_walk.has("warning") and row.category in ["hero_toffi","hero_leya"] and float(row.hero_walk.warning.remaining)>NamedHeroBody.SAFE_REACTION_SECONDS:return false
			if row.hero_walk.has("swat") and row.category!="hero_miya":return false
		elif row.has("hero_walk"):return false
		var authored:Dictionary=w.spatial.population.get(row.id,{})
		if not authored.is_empty() and (authored.form=="emot" or row.category=="emot") and authored.category!=row.category:return false
		if authored.get("form")==u.antimemetic.MONOLITH_FORM:
			if row.category!="prop" or row.get("material")!="STONE" or row.stowed or row.has("prop_form"):return false
			# Fixed authoring geometry and inscription cannot be changed by
			# a save or a different location. The catalog is the source.
			if not point(row.get("position")).is_equal_approx(authored.point) or row.get("location_id")!=authored.location:return false
			if not row.get("motion") is Dictionary or not number(row.motion.get("elevation"),authored.height-.001,authored.height+.001) or row.motion.get("grounded")!=true:return false
			if not row.get("movement") is Dictionary or not number(row.movement.get("size"),u.antimemetic.monolith_size(authored.inscription)-.001,u.antimemetic.monolith_size(authored.inscription)+.001):return false
			if not row.get("dynamics") is Dictionary or not number(row.dynamics.get("mass"),u.antimemetic.MONOLITH_MASS-.001,u.antimemetic.MONOLITH_MASS+.001):return false
			if not row.get("attachment") is Dictionary or row.attachment.get("pickable")!=false or row.attachment.get("rideable")!=false or row.attachment.get("carrier_id")!="":return false
			if not row.get("control") is Dictionary or row.control.get("ai_enabled")!=false or row.control.get("control_source")!="NONE":return false
			if not row.get("life") is Dictionary or row.life.get("alive")!=false or row.life.get("asleep")!=false:return false
		if not authored.is_empty() and PropForms.known(authored.form):
			if row.category!="prop" or row.get("prop_form")!=authored.form:return false
		if row.category=="prop" and row.id.begins_with(w.DuplicationLake.COPY_PREFIX) and not row.has("prop_form"):return false
		if row.has("prop_form"):
			if row.category!="prop" or not PropForms.known(row.prop_form):return false
			# Actual level declaration or the existing physical lake copy
			# namespace. Never let a forged form replace the legacy fixture.
			if authored.is_empty() and not row.id.begins_with(w.DuplicationLake.COPY_PREFIX):return false
			if not authored.is_empty() and authored.form!=row.prop_form:return false
			if row.prop_form=="lamp" and authored.is_empty():return false
			if row.prop_form!="lamp" and row.has("item_base_size") and (not number(row.item_base_size,.01,100) or not is_equal_approx(float(row.item_base_size),PropForms.initial_size(row.prop_form))):return false
		if not Colors.valid_state(row.get("color_states",{}),row.category) or not FlowTransit.valid_state(row,w.spatial.flow_links):return false
		var plan:Array=w.spatial.population.get(row.id,{}).get("daily_schedule",[])
		if not DailySchedule.valid_state(row.get("daily_schedule_state",{}),plan):return false
		if not AutonomousRoute.valid_state(row.get("authored_walk_state",{}),w.spatial.population.get(row.id,{})):return false
		if not point(row.get("birth")).is_finite() or not point(row.get("care")).is_finite() or not row.get("dials") is Dictionary or not row.get("seat") is Dictionary: return false
		for field in row.dials:
			var dial: Variant=row.dials[field]
			if not field is String or not dial is Dictionary or (not (dial.get("dial") is String or dial.get("dial") is int or dial.get("dial") is float) or not is_finite(Dial.numeric(dial.dial))) or not number(dial.get("actual"),-100000,100000): return false
		if row.has("item_base_size") and not number(row.item_base_size,.01,100): return false
		if row.has("fauna"):
			if not row.fauna is Dictionary or not number(row.fauna.get("death"),0,FaunaBody.RESPAWN_SECONDS) or not number(row.fauna.get("birth_height"),0,1000): return false
		var care := point(row.care)
		if care.x<0 or care.x>1 or care.y<0 or care.y>1: return false
		if row.has("tama_cared") and not row.tama_cared is bool:return false
		ids[row.id] = row
		for c in ["ABILITY_SET","ABILITY_BANK","STAMP_SLOT"]:
			var collection: Variant = row.components.get(c,{})
			if not collection is Dictionary or not collection.get("instances",{}) is Dictionary: return false
			if c!="ABILITY_SET" and row.id!=w.ENTITY_ID and not collection.is_empty(): return false
			for token in collection.get("instances",{}):
				if modules.has(token): return false
				modules[token]=true
		if row.has("coat"):
			var coat: Variant = row.coat
			if not coat is Dictionary or not coat.get("id") is String or not coat.get("colors") is Array or coat.colors.size() not in [0,6,9] or not number(coat.get("cooling"),0,1): return false
			for c in coat.colors:
				if not c is Array or c.size()!=4 or not c.all(func(n):return number(n,0,1)): return false
	if not ids.has(w.ENTITY_ID) or ids[w.ENTITY_ID].stowed: return false
	if not preload("res://alpha2d/scripts/meadows/meadow_self_duplicate.gd").valid_state(d.get("self_duplicate",{}),ids):return false
	if not preload("res://alpha2d/scripts/meadows/meadow_regeneration.gd").valid_state(d.get("regeneration",{}),ids,d.get("marks",{}),w.parameters):return false
	if not preload("res://alpha2d/scripts/meadows/meadow_time_jump.gd").valid_state(d.get("time_jump",{}),ids):return false
	if not preload("res://alpha2d/scripts/meadows/meadow_burrow.gd").valid_state(d.get("burrow",{}),ids,w.spatial.burrow_routes):return false
	if not preload("res://alpha2d/scripts/meadows/meadow_claw_grip.gd").valid_state(d.get("claw_grip",{}),ids,d.get("marks",{})):return false
	if not preload("res://alpha2d/scripts/meadows/meadow_strong_hug.gd").valid_state(d.get("strong_hug",{}),ids,d.get("marks",{}),d.get("claw_grip",{})):return false
	if not preload("res://alpha2d/scripts/meadows/meadow_call_help.gd").valid_state(d.get("call_help",{}),ids,d.get("marks",{}),w,str(d.get("duplication_lake",{}).get("active_body",w.ENTITY_ID))):return false
	if not Rift.valid_state(d.get("rift_states",{}),ids,w.spatial.rifts,w.hud.available_tools,w.parameters.get_spec("player","size"),d.get("duplication_lake",{}),w.route.locations.keys(),w.spatial.rift_destinations()):return false
	if not w.rift.puddles.valid_state(d.get("potion_puddles",{}),ids):return false
	if not d.bag.get("items") is Array or not d.bag.get("broken") is Array or d.bag.items.size()>w.Hud.BAG_MAX or d.capacity.length()>65536 or not d.capacity.is_valid_int(): return false
	if w.Hud.visible_slots(d.capacity)>d.bag.items.size(): return false
	var pocket := {}
	for id in d.bag.items:
		if not id is String: return false
		if id.is_empty(): continue
		if pocket.has(id) or not ids.has(id) or not ids[id].stowed: return false
		var row:Dictionary=ids[id]
		if row.category not in ["food","drink","prop"]:
			if not w.supports_pocket_fauna(row.category) or not row.get("life") is Dictionary or row.life.get("alive")!=true:return false
		pocket[id]=true
	var broken := {}
	for i in d.bag.broken:
		if not integer(i,0,d.bag.items.size()-1) or broken.has(int(i)): return false
		broken[int(i)]=true
	if not w.bag_traveler.valid_durability(d.get("bag_durability",{}),d.bag.items,broken):return false
	for i in broken:
		if not d.bag.items[i].is_empty():return false
	if not d.capsule.is_empty():
		if not ids.has(d.capsule) or pocket.has(d.capsule): return false
		var pet: Dictionary = ids[d.capsule]
		if not pet.stowed or not Capsule.supports_kind(pet.category) or not pet.get("life") is Dictionary or pet.life.get("alive") != true: return false
		if u.antimemetic.is_monolith_id(d.capsule): return false
		pocket[d.capsule]=true
	for id in ids:
		var transiting:bool=not ids[id].get("flow_transit",{}).is_empty()
		if transiting and (pocket.has(id) or id=="MAP" or id in [w.Fire.WOOD,w.Fire.STONE] or u.antimemetic.is_monolith_id(id)):return false
		if ids[id].stowed!=(pocket.has(id) or transiting) and not (id=="MAP" and ids[id].category=="prop" and ids[id].stowed):return false
	if d.favorites.size()!=8 or not d.tool in w.hud.available_tools: return false
	for id in d.favorites:
		if not id is String or (not id.is_empty() and not id in w.hud.available_tools): return false
	for id in d.ground:
		var item: Variant = d.ground[id]
		if not Tools.GROUND_EDGE.has(id) or not id in w.hud.available_tools or not item is Dictionary or not point(item.get("point")).is_finite() or not w.spatial.contains(point(item.point)) or not number(item.get("height"),0,1000): return false
		if not valid_tool_flight(item.get("motion",{}),point(item.point),float(item.height)) or (id==Door.ID and not item.get("motion",{}).is_empty()):return false
	for part in ["ball","handheld","window"]:
		if not d.themes.get(part) is String or not u.tool_colors.available(part,d.themes[part]): return false
	if not w.projection.restore(d.wand) or (not w.projection.carried and not w.spatial.contains(w.projection.ground_position)): return false
	if not valid_tool_flight(d.get("wand_motion",{}),w.projection.ground_position,float(d.wand_height)) or (w.projection.carried and not d.get("wand_motion",{}).is_empty()):return false
	if not w.magic.restore(d.magic): return false
	for id in d.map_points:
		if id!="tree" or not point(d.map_points[id]).is_finite(): return false
	for id in d.encounters:
		if id not in ["fox","turtle","cat","deerfox","emot"] or not d.encounters[id] is String: return false
	for id in d.recipes:
		if id!=u.brewing.HEALING or d.recipes[id]!=true: return false
	if not d.remote.is_empty():
		if not integer(d.remote.get("created"),0,w.remote.MAX_CREATED) or not d.remote.get("seen") is Dictionary or not number(d.remote.get("hue"),-1,1): return false
		for id in d.remote.seen:
			if id!="DONUT" or d.remote.seen[id]!=true: return false
		var painted:Variant=d.remote.get("painted",{})
		if not painted is Dictionary:return false
		for id in painted:
			if not ids.has(id) or ids[id].category not in ["food","drink","prop","fox","turtle","emot","player"] or not number(painted[id],0,1):return false
	for id in ids:
		for spec in [["BREWED_VIAL_",d.brew_serial],["CATALOG_",d.summon_serial],["REMOTE_",d.remote.get("created",0)]]:
			if id.begins_with(spec[0]):
				var suffix: String=id.get_slice("_",id.get_slice_count("_")-1)
				if not suffix.is_valid_int() or suffix.to_int()>int(spec[1]): return false
	for id in d.health_seen:
		if not id is String or not ids.has(id): return false
	if not d.room.is_empty():
		if not d.ground.has(Door.ID) or not Door.ROOM.has_point(point(d.room.get("position"))) or not d.room.get("motion") is Dictionary: return false
	if not _portals_valid(d.portals,u.portals): return false
	# The old cat's artwork was rejected. Remove it only from the loaded
	# copy of an otherwise valid profile; reclaim any transferable modules.
	# The on-disk original remains untouched until the player next saves.
	if not w.species_available("cat"):
		d = d.duplicate(true)
		var retired := {}
		var reclaimed := {}
		for id in ids:
			if ids[id].category != "cat": continue
			retired[id] = true
			reclaimed.merge(ids[id].components.get("ABILITY_SET",{}).get("instances",{}))
		if not reclaimed.is_empty():
			var hero: Dictionary = d.world.entities.filter(func(row): return row.id == w.ENTITY_ID)[0]
			var bank: Dictionary = hero.components.get("ABILITY_BANK",{"instances":{}})
			var instances: Dictionary = bank.get("instances",{})
			instances.merge(reclaimed)
			# Never discard the player's earned modules to make room.
			if instances.size()>preload("res://alpha2d/scripts/core/component_registry.gd").MAX_BANK_INSTANCES: return false
			bank.instances=instances
			hero.components["ABILITY_BANK"]=bank
		d.world.entities = d.world.entities.filter(func(row):return not retired.has(row.id))
		ids.clear()
		for row in d.world.entities:
			if row.get("attachment") is Dictionary and retired.has(row.attachment.get("carrier_id")):
				row.attachment.carrier_id=""
				row.attachment.carried=false
			ids[row.id]=row
		if retired.has(d.capsule): d.capsule=""
		if retired.has(d.summon_id): d.summon_id=""
		d.encounters.erase("cat")
		for id in retired:
			d.marks.erase(id)
			if d.get("regeneration",{}) is Dictionary:d.get("regeneration",{}).erase(id)
			d.health_seen.erase(id)
			if d.scripts.get("leases") is Dictionary: d.scripts.leases.erase(id)
		if d.scripts.get("waiting") is Array:
			# A retired QA form cannot be the continuation's recipient.
			# Leave malformed records for the ordinary staged validator.
			d.scripts.waiting=d.scripts.waiting.filter(func(wait):return not wait is Dictionary or not retired.has(wait.get("id","")))
		if d.scripts.get("waves") is Dictionary:
			# No queued cat wave may resurrect the retired fixture.
			if d.scripts.waves.get("created") is Dictionary: d.scripts.waves.created.clear()
			if d.scripts.waves.get("pending") is Dictionary: d.scripts.waves.pending.clear()
	# Base entity restore builds and validates candidates before replacing bodies.
	# This fresh instance is disposable if a later subsystem rejects the record.
	var saved_minute:=float(d.clock.get("day_minute",Clock.START_MINUTE))
	var old_gates:Dictionary=w.observation_gates.snapshot()
	var old_supply=w.fountain_supply.membership(w)
	w.fountain_supply.stage(w,states,int(d.world.get("entity_state_version",0)),saved_minute)
	if not w.breakable_terrain.restore(d.get("breakables",{})) or not w.ice_support.restore(d.get("ice_cells",{})) or not w.observation_surfaces.stage(d.get("observation_surfaces",[])) or not w.observation_surfaces.restore_fragile(d.get("fragile_supports",{})) or not w.observation_gates.stage(d.get("observation_gates",{}),saved_minute):
		w.fountain_supply.restore_membership(w,old_supply)
		return false
	var old_carrier_heights:Dictionary=w.observation_surfaces.carrier_snapshot()
	if not w.observation_surfaces.stage_carriers(d.get("carrier_heights",{})):
		w.fountain_supply.restore_membership(w,old_supply)
		w.observation_gates.stage(old_gates)
		return false
	w.observation_surfaces.stage_calendar(saved_minute)
	w.actor.remove_child(w.moon)
	if not w.apply_snapshot(d.world):
		w.fountain_supply.restore_membership(w,old_supply)
		w.observation_surfaces.stage_carriers(old_carrier_heights)
		w.observation_surfaces.stage_calendar(w.world_clock.precise_minute_of_day())
		w.observation_gates.stage(old_gates)
		w.actor.add_child(w.moon)
		return false
	w.blind_passages.restore(d.get("blind_trials",[]))
	w.fire.clear_tracked_bodies()
	# The accepted snapshot never reconstructs an input hold. This is after
	# the live world swap: rejected saves keep the existing gesture intact.
	w._end_magic_gesture(true)
	w._magic_shift=false
	w.bag_traveler.magic_held=false
	w.comic_nudge.cancel()
	w.swim_control.clear()
	w._attachment_progress=1.
	w._attachment_start=Vector2.ZERO
	w.actor.add_child(w.moon)
	w.duplication_lake.hero_art={w.ENTITY_ID:w.moon}
	w.actor._marker.hide()
	w.actor.self_modulate.a=0.0
	w._inventory_bodies.clear()
	# Only release gestures after the incoming entities have been accepted.
	# An invalid profile must leave the current player's held target alone.
	u.cancel_pull()
	w._cancel_pointer_gesture()
	w._tab_clock = -1.0
	w._consumables.clear()
	w.hud.instance_item_art.clear()
	u.reality_stamp.clear_lamps()
	w._ambient_patrols.clear()
	w._fox=null
	w._fox_cel=null
	w._turtle=null
	w._turtle_cel=null
	for id in ids:
		var b: Body = w.entities.get_entity(id)
		# The validated attachment graph already exists. Ordinary reparent
		# calls _exit_tree, which interprets this as a carrier disappearing.
		# Use the common map migration path; preserve the world transform.
		var old_transform:Transform2D=b.global_transform
		b.reparent_for_map(w.layer)
		b.global_transform=old_transform
		var row: Dictionary = ids[id]
		DailySchedule.restore(b,row.get("daily_schedule_state",{}))
		AutonomousRoute.restore(b,row.get("authored_walk_state",{}))
		if b is FaunaBody:
			b.birth_point=point(row.birth)
			b.birth_height=float(row.get("fauna",{}).get("birth_height",0))
			# Modern life snapshot is authoritative. Legacy fauna data
			# is only a fallback where it was the sole source.
			if not row.get("life",{}).has("respawn_remaining"):
				b.death_remaining=float(row.get("fauna",{}).get("death",0))
		w.sync_location_recovery(b)
		b.set_meta("meadow_arcade_dials",row.dials.duplicate(true))
		b.set_meta(u.TAMA_CARE,point(row.care))
		# Older profiles retain evidence of a real care change, without
		# treating an untouched default meter as a new companion.
		b.set_meta(u.TAMA_CARED,row.get("tama_cared",not point(row.care).is_equal_approx(Vector2(.55,.66))))
		if id!=w.ENTITY_ID:
			if w.DuplicationLake.is_clone_id(id) and b.record.category=="player":
				w.duplication_lake.mount_hero(b)
			elif b is NamedHeroBody:
				if not w.mount_named_hero(b):return false
			elif b.record.category in ["emot","emot_giant"] or u.antimemetic.is_monolith_id(id):
				u.antimemetic.mount(b)
			elif id==Lamp.LAMP_ID or row.get("prop_form","")=="lamp":
				if row.has("prop_form"):b.set_meta(PropForms.META,row.prop_form)
				u.reality_stamp.mount_lamp(b)
			elif row.has("prop_form"):
				if not PropForms.mount_ordinary(w,b,row.prop_form):return false
				b.load_dynamics(row.dynamics)
			elif b.record.category in ["fox","turtle","cat"]:
				if not _mount_fauna(w,b,row): return false
			elif id in [w.Fire.WOOD,w.Fire.STONE]:
				w.fire.add_target(b,load(w.WORLD+("firewood_test.svg" if id==w.Fire.WOOD else "firestone_test.svg")))
			elif b.record.category in ["food","drink","prop"]:
				_mount_item(w,b,row)
		if not row.get("flow_transit",{}).is_empty():b.set_meta(FlowTransit.META,row.flow_transit.duplicate(true))
		b.set_stowed(row.stowed)
		if b.has_meta(&"antimemetic_physical"): b.hide()
		if b is FaunaBody and not row.stowed: b._update_death_visual()
		b._sync_projection()
	w.fountain_supply.sync(w)
	w._health_known.clear()
	for id in d.health_seen: w._health_known[w.entities.get_entity(id).get_instance_id()]=true
	w.set_luna_eyes(d.eyes,false)
	if is_instance_valid(w.remote) and not d.remote.is_empty():
		w.remote.created=int(d.remote.created)
		w.remote._seen_props=d.remote.seen.duplicate()
		w.remote.fox_hue=float(d.remote.hue)
		if not w.remote.restore_paint(d.remote.get("painted",{})):return false
	for id in ids:Colors.present(w,w.entities.get_entity(id),ids[id].category=="player")
	w._luna_tint=PlayerProfile.visual_tint(w.actor.get_parameter("color"))
	if not w.restore_player_profile_key(String(PlayerProfile.canonical_saved(d.get("hero_profile",PlayerProfile.LUNA))),true):return false
	w.moon._sprite.modulate=w._luna_tint
	w._prev=w.actor.position
	w._tool_last_player_position=w.actor.position
	w.backpack.items.assign(d.bag.items)
	w.backpack.broken.assign(d.bag.broken.map(func(i):return int(i)))
	w.bag_traveler.restore_durability(d.get("bag_durability",{}))
	w._bag_capacity=d.capacity
	w.hud.locked_slots.assign(w.backpack.broken)
	w._refresh_bag()
	w.hud.favorites.assign(d.favorites)
	w.hud.tool_index=w.hud.available_tools.find(d.tool)
	w.hud.slot_selected=int(d.slot) if d.slot<w.hud.items.size() else -1
	w.mana=float(d.mana)
	w.stamina=float(d.stamina)
	w.hud.zoom_steps=int(d.zoom)
	w.hud.map_visible=d.map_visible
	w._known_map_points.clear()
	for id in d.map_points: w._known_map_points[id]=point(d.map_points[id])
	w.world_clock.restore(d.clock)
	w.diary.model.restore(d.diary)
	u.capsule.body=w.entities.get_entity(d.capsule) if not d.capsule.is_empty() else null
	u.tool_colors._selected=d.themes.duplicate()
	u.refresh_tool_appearance()
	u.brewing.learned=d.recipes.duplicate()
	u.brewing._serial=int(d.brew_serial)
	u.summons.serial=int(d.summon_serial)
	u.summons.live_id=d.summon_id if ids.has(d.summon_id) else ""
	u._encountered.clear()
	for id in d.encounters:
		u._encountered[id]={"id":id,"label":d.encounters[id],"encountered":true,"icon":Icons.species(id),"portrait":null,
			"description":{"fox":"На прогулке часто останавливается принюхаться.","turtle":"Неторопливо обходит поляну и отдыхает у берега.","emot":"Эфирное существо. Оно всегда здесь, даже когда его невозможно увидеть."}.get(id,""),"traits":[]}
		for b_id in ids:
			if ids[b_id].category==id:
				var art = w._visual_for_target(b_id)
				if is_instance_valid(art): u._encountered[id].portrait=art.texture
				break
		if u._encountered[id].portrait==null: u._encountered[id].portrait=Icons.species(id)
	for id in d.ground:
		var item: Dictionary=d.ground[id]
		var at:=point(item.point)
		var base:=float(item.height)
		var trajectory:Dictionary=item.get("motion",{})
		if id!=Door.ID and trajectory.is_empty() and not w.loose_tools.anchor_valid(w,at,base):
			var migrated:Dictionary=w.loose_tools.migrate_grounded(w,at,base)
			if migrated.is_empty():return false
			base=migrated.height
			trajectory=migrated.motion
		if not w._place_showcase_tool(id,at,base,Vector2.ZERO,0.0,true): return false
		var placed: Dictionary=w._showcase_ground[id]
		placed.drop.reset_on_surface(placed.point,placed.height)
		if not trajectory.is_empty() and not placed.drop.load_snapshot(trajectory,placed.point,w._surfaces,0.):return false
		if placed.drop.grounded:
			placed.height=placed.drop.elevation
			placed.node.position=placed.point-Vector2(0,float(placed.height))
		if placed.has("pose"):placed.pose.present(placed.point,Vector2.ZERO,placed.drop,w._surfaces,1.,float(placed.height))
		else:placed.icon.position=placed.end
	w.wand_custody.clear(w)
	w._ground_wand.hide()
	if not w.projection.carried and d.get("wand_custody",{}).is_empty():
		w._restore_ground_wand(w.projection.ground_position,float(d.wand_height))
		if not d.get("wand_motion",{}).is_empty() and not w._wand_drop_motion.load_snapshot(d.wand_motion,w.projection.ground_position,w._surfaces,0.):return false
		w._wand_pose.present(w.projection.ground_position,w.projection.ground_position,w._wand_drop_motion,w._surfaces)
	u.refresh_tool_appearance()
	u.gravity_index=int(d.gravity)
	u.gravity_groups=d.get("gravity_groups",UtilityArtifacts.GRAVITY_GROUPS).duplicate()
	if not w.actor.set_parameter("see_invisible",d.see_invisible): return false
	u.antimemetic.sight_awakened=d.sight_awakened
	u.camera_locked=d.camera_locked
	if not w.access.set_wand_mode(d.get("wand_mode","DEVELOPER" if w.developer_demo else "PLAYFUL")): return false
	if not w.duplication_lake.restore(d.get("duplication_lake",{})): return false
	if not w.wand_custody.restore(w,d.get("wand_custody",{})):return false
	var second:Variant=d.get("second_wand",{})
	if not second is Dictionary:return false
	var other=w.wand_pair.other()
	if not second.is_empty():
		if second.size()!=2 or other==null or other.carried or not number(second.get("height"),0.,1000.) or not valid_tool_flight(second.get("motion"),other.ground_position,float(second.height)):return false
		var motion=w.duplication_lake.other_motion
		if not motion._has_support(other.ground_position,float(second.height),w._surfaces,false):return false
		motion.reset_on_surface(other.ground_position,float(second.height))
		if not second.motion.is_empty() and not motion.load_snapshot(second.motion,other.ground_position,w._surfaces,0.):return false
		w.duplication_lake._refresh_wands()
	u.camera_target=d.get("camera_target","")
	u.camera_released_luna=d.get("camera_released_luna",false)
	if u.camera_released_luna and not w.actor.get_parameter("ai_enabled"):return false
	u.camera_subject()
	u.time_forward.stop()
	u.time_direction=d.get("time_direction","REWIND")
	if not u.time_forward.episodes.restore(d.get("forward_episodes",{})):return false
	if not u.set_reverse_pull_threshold(d.get("reverse_pull_threshold",3.0)):return false
	u._pull_cooldown=0.0
	w.window_limit=d.get("window_limit",true)
	w.game_frame_solid=d.get("game_frame_solid",true)
	if is_instance_valid(w.meta_host): w.meta_host.refresh_cursor_limit()
	w._update_camera()
	u.fit_locked_meadow(w.MEADOW_ZOOM * float(d.get("meadow_zoom_ratio",1.0)))
	w.cam.position=point(d.camera)
	w.cam.reset_smoothing()
	u.portals.aim_scale=float(d.get("portal_aim_scale",1.0))
	u.portals.update_aim(Vector2.INF)
	_restore_portals(d.portals,u.portals)
	if not u.reality_stamp.restore_marks(d.marks): return false
	if not w.module_runtime.regeneration.restore(d.get("regeneration",{})):return false
	if not w.module_runtime.self_duplicate.restore(d.get("self_duplicate",{})):return false
	if not w.module_runtime.crystal.restore(d.get("crystal_defense",{})) or not w.module_runtime.anger.validate_restored() or not w.module_runtime.ashes.restore(d.get("from_ashes",{})):return false
	w.module_runtime.time_jump.restore(d.get("time_jump",{}))
	w.module_runtime.burrow.restore(d.get("burrow",{}))
	if is_instance_valid(w.notebook) and not w.notebook.restore_profile(d.scripts): return false
	if not w.luna_door.addresses.restore(d.get("address_doors",{})):return false
	if not d.room.is_empty():
		if w.luna_door.addresses.active() or w.luna_door.addresses.root_target()!=Door.ROOM_ID or not w.luna_door.restore_room(point(d.room.position),d.room.motion):return false
	u.antimemetic.ensure_residents()
	if not u.antimemetic.restore_cooldowns(d.get("dinosaur_cooldowns",{})):return false
	u.antimemetic.present(0.0)
	w.moon.direction=StringName(d.get("observer_direction","south"))
	w.cam.force_update_scroll()
	w._sync_observation_surfaces()
	if not w.observation_gates.installed_door_clear() or not w.loose_tools.validate_placed(w) or not w.loose_tools.restore(w,d.get("loose_tool_velocity",{})):return false
	w.rift.restore(d.get("rift_states",{}))
	if not w.rift.puddles.restore(d.get("potion_puddles",{})):return false
	w.airflow.tick()
	if not w.wand_projection.restore(d.get("wand_illusion",{})):return false
	# Unbind both old physical families before binding any restored contact.
	w.module_runtime.grip.clear_runtime()
	w.module_runtime.hug.clear_runtime()
	w.module_runtime.grip.restore(d.get("claw_grip",{}))
	w.module_runtime.hug.restore(d.get("strong_hug",{}))
	w.module_runtime.call_help.restore(d.get("call_help",{}))
	return w.script_recovery.restore(d.get("script_recovery",{}))

static func _mount_item(w: Node,b: Body,row: Dictionary) -> void:
	var icon: String = w.Hud.ITEM_ART.get(b.entity_id,"donut" if b.record.category=="food" else "potion")
	var art := Sprite2D.new()
	art.texture=w.hud.art("inventory/items/"+icon)
	art.position=Vector2(0,-14)
	art.scale=Vector2.ONE*(37.0/maxf(art.texture.get_width(),art.texture.get_height()))
	b.add_child(art)
	b._marker.hide()
	w._register_loose_item_art(b,art)
	art.set_meta("base_size",float(row.get("item_base_size",b.body_size)))
	b.load_dynamics(row.dynamics)
	w._inventory_bodies[b.entity_id]=b
	w.hud.instance_item_art[b.entity_id]=icon
	if b.record.category!="prop": w._consumables[b.entity_id]=b.record

static func _mount_fauna(w: Node,b: Body,row: Dictionary) -> bool:
	if b.record.category=="cat":
		w._add_cat_visual(b)
		return true
	b._marker.hide()
	b.self_modulate.a=0.0
	var shadow: Sprite2D=w._soft_contact(b,Vector2(50,14))
	shadow.position=Vector2(0,1)
	b.set_meta("meadow_ground_contact",shadow)
	var kind: String=b.record.category
	var path: Array=w.FOX_PATH if b.entity_id==w.FOX_ID else (w.TURTLE_PATH if b.entity_id==w.TURTLE_ID else [point(row.birth),point(row.birth),point(row.birth)])
	var authored:Dictionary=w.spatial.population.get(b.entity_id,{})
	if kind=="turtle" and authored.get("form")=="turtle" and authored.point.is_equal_approx(point(row.birth)) and is_equal_approx(float(authored.height),b.birth_height):
		path=authored.path.duplicate()
	w._ambient_patrols[b.entity_id]={"body":b,"kind":kind,"path":path,"leg":1,"rest":.8,"rest_between_legs":1.3}
	var art: Fauna=w._add_fauna_visual(b,kind)
	var coat: Dictionary=row.get("coat",{})
	if not coat.get("colors",[]).is_empty():
		var swatches: Array=[]
		for c in coat.colors: swatches.append(Color(c[0],c[1],c[2],c[3]))
		var palette:=StringName(coat.id)
		art.coat_palettes=art.coat_palettes.duplicate(true)
		art.coat_cooling=art.coat_cooling.duplicate()
		art.coat_palettes[palette]=swatches
		art.coat_cooling[palette]=coat.cooling
		if not art.set_coat_palette(palette): return false
	if b.entity_id==w.FOX_ID:
		w._fox=b
		w._fox_cel=art
		w._fox_contact=shadow
	elif b.entity_id==w.TURTLE_ID:
		w._turtle=b
		w._turtle_cel=art
	w.fire.track_body(b,art)
	return true

static func _portals_valid(rows: Array,p: Node) -> bool:
	if rows.size()!=2: return false
	var first := {}
	for row in rows:
		if not row is Dictionary: return false
		if row.is_empty(): continue
		if not row.get("point") is Array or not row.get("art") is Array or row.point.size()!=3 or row.art.size()!=3 or not row.get("wall") is bool or not number(row.get("size"),p.MIN_SCALE,p.MAX_SCALE): return false
		for v in row.point+row.art:
			if not number(v,-10000,10000): return false
		var point:=Vector2(row.point[0],row.point[1])
		var location:String=p.view._entity_location(point)
		if not p.view.spatial.contains(point) or not p.view.route.locations.has(location):return false
		if row.has("location_id") and (not row.location_id is String or row.location_id!=location):return false
		if p.view._entity_location(Vector2(row.art[0],row.art[1]))!=location:return false
		var foot := Vector3(row.point[0],row.point[1],row.point[2])
		var art := Vector3(row.art[0],row.art[1],row.art[2])
		if row.wall:
			# Old saves may contain a settled portal on the retired giant
			# prototype wall. Keep the profile and its other valid mouth,
			# but do not restore a floating/impossible aperture.
			if not row.has("surface_id") and p.WallSurface.legacy_wall(art,foot,float(row.size)):continue
			var id:String=p.wall_mouth_id(foot,art,float(row.size))
			if id.is_empty() or not row.get("surface_id","") is String or row.get("surface_id","")!=id:return false
		elif row.point!=row.art:return false
		if not first.is_empty():return p.spacing_clear(first,foot,art,row.wall,row.size)
		first={"point":foot,"art":art,"wall":row.wall,"size":row.size}
	return true

static func _restore_portals(rows: Array,p: Node) -> void:
	# Restoring a settled aperture never replays its cosmetic shot reveal.
	p._opening.assign([1.,1.])
	for i in 2:
		var row: Dictionary=rows[i]
		if not row.is_empty() and row.wall and not row.has("surface_id"):
			var foot:=Vector3(row.point[0],row.point[1],row.point[2])
			var art:=Vector3(row.art[0],row.art[1],row.art[2])
			if p.WallSurface.legacy_wall(art,foot,float(row.size)):row={}
		if row.is_empty():
			p._points[i]=Vector3.INF
			p._art_points[i]=Vector3.INF
			p._sizes[i]=1.0
			p._wall_ends[i]=false
			continue
		p._points[i]=Vector3(row.point[0],row.point[1],row.point[2])
		p._art_points[i]=Vector3(row.art[0],row.art[1],row.art[2])
		p._sizes[i]=float(row.size)
		p._wall_ends[i]=row.wall
	p.reset_traveler_trace()
	p._draw_windows()
	p.flow.refresh(0.)
