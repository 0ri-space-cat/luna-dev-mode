extends Node
## Unified direct-hack input authority. No cursor-driven world selection
## before the actual PLAYER_CURSOR parameter has been edited.
const Stage=preload("res://world/hybrid_stage.gd")
const CURSOR_ID:="PLAYER_CURSOR"
const FRAME_ID:="GAME_FRAME"
const HUD_IDS:=["VITALS","MINIMAP","CLOCK","BACKPACK","INVENTORY_PANEL","PORTRAIT","WAND_SLOT"]
const INSTANT:=0.
# One secret grammar: ordinary world contact starts now, known
# secrets require a three-second hold, discovery is six (3+3).
const SECRET_HOLD:=3.
const SECRET_DISCOVERY:=6.
const SECRET_SILENCE:=3.
const CURSOR_REACH:=36.*Stage.UNIT
const CREATURE_RETURN_SECONDS:=.32
const CREATURE_SAFE_SAMPLES:=1024
const Fox=preload("res://mechanics/fox_body.gd")
const HookSwing=preload("res://tools3d/hook_swing.gd")
const OUTLINES:=["res://fox/line.gdshader","res://cat/sdf_cat_line.gdshader","res://luna/line.gdshader","res://tools3d/tool_line.gdshader"]
var game:Node
var discoveries:Dictionary={"cursor":false,"interface":false,"self":false,"wand_slot":false,"wand_upgrade":false}
var focus_amount:=0.
var focus_anchor:=Vector2.INF
var focus_base:Dictionary={}
var cursor_camera:Dictionary={}
var cursor_camera_mix:=0.
var cursor_step_distance:=0.
var cursor_step_total:=0.
var flags:Dictionary={"HACK_VIA_CURSOR":false,"DRAG_ENTITIES":false,"DRAG_PLAYER":false}
var pending:Dictionary={}
var lease:Dictionary={}
var e_down:=false
var mouse_down:=false
var mouse_candidate:Dictionary={}
var drag:Dictionary={}
var hud_down:=false
var hud_press:Dictionary={}
var hud_flash:=0.
var highlighted:Node3D
var inks:Array[MeshInstance3D]=[]
var outline:Node
var last_target:=""
var feedback:Node
var last_bonk:Dictionary={}
var last_bonk_failure:Dictionary={}
var recovery_left:=0.
var recovery_target:=Vector3.INF
var recovery_self:=false
var recovery_cursor:=false
var bonk=preload("res://mechanics/hack_bonk_3d.gd").new()
var wand_pulse=preload("res://mechanics/wand_contact_pulse_3d.gd").new()
func setup(g:Node):
	game=g;name="DirectHack";process_mode=Node.PROCESS_MODE_ALWAYS
	bonk.setup(g)
	if is_instance_valid(game.world.shell_host):flags["WINDOW_LIMIT"]=true
	feedback=preload("res://mechanics/wand_hack_feedback_3d.gd").new();add_child(feedback);feedback.setup(g)
	outline=preload("res://mechanics/wand_selection_outline_3d.gd").new();add_child(outline);outline.setup(g)
func authority()->bool:return game.active_tool=="wand" and game.tool_is_carried("wand") and game.wands.hack_wand_basic()
func advanced()->bool:return game.self_hack.authority()
func controls(slot:=false)->bool:return (game.wands.hack_wand_developer() if slot else authority()) and game.self_hack.common_controls() and not game.ride.busy() and not game.slap.busy() and not game.pull_held and not game.cast_button and game.pending_spell<0 and not game.flute.playing
func cursor_enabled()->bool:return bool(flags.HACK_VIA_CURSOR) and advanced()
func busy()->bool:return not pending.is_empty() or not mouse_candidate.is_empty() or hud_down or not drag.is_empty()
func _forward()->Vector3:
	var f:Vector3=game.world.girl.global_basis.z;f.y=0.;return f.normalized()
func _facing(at:Vector3)->bool:
	var d:Vector3=at-game.world.player.global_position;d.y=0.
	return d.length()>.025 and d.normalized().dot(_forward())>=.50
func _hero_id(b:Node3D)->String:
	var id:String=game.world.hero_identity(b)
	return id if not id.is_empty() else str(b.entity_id) if is_instance_valid(b) and "entity_id" in b else ""
func self_id()->String:return _hero_id(game.world.player)
func self_lease_valid()->bool:
	var body:CharacterBody3D=game.world.player
	return bool(lease.get("self",false)) and lease.get("body")==body and lease.get("instance")==body.get_instance_id() and lease.get("id")==self_id() and system_lease_valid(self_id())
func _valid_body(b:Node3D)->bool:
	if b==game.world.player:return false
	if not is_instance_valid(b) or b.is_queued_for_deletion() or not b.is_visible_in_tree() or (b.global_position.x>20.)!=(game.world.player.global_position.x>20.):return false
	if b==game.world.canonical_luna:return advanced() and game.world.hero_state_for(b)!=null and game.world.canonical_luna_state.health>0. and not game.world.hero_in_transit(b)
	if b is Fox:return game.foxes.get(b.entity_id)==b and not b.stored and not b.portal_pending() and not b.earth_encased and not b.hand_carried and not b.mounted
	return game.registered_hack_tree(b) or (advanced() and game.registered_hack_clone(b) and not b.portal_in_transit)
func _screen_of(b:Node3D)->Vector2:
	var state:RefCounted=game.world.hero_state_for(b)
	var shape:CollisionShape3D=state.collider_for(b) if state!=null else b.collider
	return game.world.camera.unproject_position(b.global_position+Vector3.UP*shape.shape.height*.55)
func _screen_reach()->float:
	var cam:Camera3D=game.world.camera
	var center:=game.get_viewport().get_visible_rect().get_center()
	var unit:=cam.project_position(center+Vector2.RIGHT,30.).distance_to(cam.project_position(center,30.))
	return CURSOR_REACH/maxf(.00001,unit)
func _screen_facing(point:Vector2)->bool:
	if not point.is_finite() or not game.get_viewport().get_visible_rect().has_point(point):return false
	var pos:Vector3=game.world.player.global_position+Vector3.UP*.12
	var cam:Camera3D=game.world.camera
	var origin:=cam.unproject_position(pos);var forward:=cam.unproject_position(pos+_forward())-origin
	var d:=point-origin
	return d.length()>6. and d.length()<=_screen_reach() and d.normalized().dot(forward.normalized())>=.45
func _cursor_near()->bool:
	var p:Vector2=game.mouse_pos
	if not p.is_finite() or not game.get_viewport().get_visible_rect().has_point(p) or game.hud.is_pointer_over_ui(p):return false
	if _screen_facing(p):return true
	# Cursor may be on the actual face, hat, torso, or its immediate
	# perimeter. A foot-origin cone alone made those positions impossible.
	var body:Rect2=game.self_hack.bounds()
	return body.has_area() and body.grow(_screen_reach()*.34).has_point(p)
func _cursor_pending_reachable(point:Vector2)->bool:
	if game.mouse_pos.distance_to(point)>=8. or game.hud.is_pointer_over_ui(point) or not game.get_viewport().get_visible_rect().has_point(point):return false
	var body:Rect2=game.self_hack.bounds()
	return body.has_area() and body.grow(_screen_reach()*1.68).has_point(point)
func _hud_contact(id:String,require_facing:=true)->Vector2:
	if id=="WAND_SLOT" and slot_record().is_empty():return Vector2.INF
	var hud:Control=game.hud.hud
	var origin:Vector2=game.world.camera.unproject_position(game.world.player.global_position+Vector3.UP*.12)
	var best:=Vector2.INF;var distance:=INF
	for rect:Rect2 in hud.hack_contact_regions(id):
		var points:Array[Vector2]=[rect.get_center(),origin.clamp(rect.position+Vector2.ONE*2.,rect.end-Vector2.ONE*2.)]
		for x:float in [.05,.25,.5,.75,.95]:
			for y:float in [.20,.50,.80]:points.append(rect.position+rect.size*Vector2(x,y))
		for point:Vector2 in points:
			var d:=point.distance_to(origin)
			if d<distance and (_screen_facing(point) if require_facing else d<=_screen_reach()+3. and game.get_viewport().get_visible_rect().has_point(point)) and hud.hack_hit(point)==id:best=point;distance=d
	return best
func _frame_contact()->Vector2:
	var host:Node=game.world.shell_host
	return host.frame_runtime.local_contact() if is_instance_valid(host) else Vector2.INF
func _hud_target_at(point:Vector2)->String:
	var id:String=game.hud.hud.hack_hit(point)
	var host:Node=game.world.shell_host
	if id.is_empty() and is_instance_valid(host) and host.frame_runtime.border_at(point):return FRAME_ID
	return id
func _is_hud_hack_id(id:String)->bool:
	if id=="WAND_SLOT":return not slot_record().is_empty()
	return id in HUD_IDS or id==FRAME_ID or (id.begins_with("ITEM_") and not game.pockets.hud_edit_record(id).is_empty())
func slot_record()->Dictionary:
	if not game.wands.hack_wand_developer() or game.pockets.selected():return {}
	var tool:String=game.active_tool
	var editor_id:String=""
	match tool:
		"wand":editor_id=game.wands.hack_wand_token()
		"compass":editor_id="GRAVITY_COMPASS"
		"hourglass":editor_id="HOURGLASS"
		"camera":editor_id="CAMERA"
		"gravity-gun":editor_id="GRAVITY_GUN"
		"luna-door":editor_id=game.door_runtime.ROOT
		_:return {}
	if not game.tool_is_carried(tool):return {}
	var physical:String=game.inventory.physical_id(tool)
	var r:Dictionary=game.inventory.record(physical)
	if r.is_empty() or not r.carried or not is_instance_valid(r.body):return {}
	return {"slot_tool":tool,"slot_physical":physical,"slot_instance":r.body.get_instance_id(),"slot_editor":editor_id}
func _slot_same(row:Dictionary)->bool:
	if not row.has("slot_tool"):return true
	var current:=slot_record()
	return not current.is_empty() and current=={"slot_tool":row.slot_tool,"slot_physical":row.slot_physical,"slot_instance":row.slot_instance,"slot_editor":row.slot_editor}
func slot_lease_valid(id:String)->bool:
	return owns_editor(id) and lease.has("slot_tool") and _same(lease) and _slot_same(lease) and game.eyes_open() and game.hud.editor.visible and game.hud.editor.id==id
func _same_hud_item(row:Dictionary)->bool:
	if not String(row.get("id","")).begins_with("ITEM_"):return true
	var r:Dictionary=game.pockets.hud_edit_record(row.id)
	return not r.is_empty() and int(r.slot)==int(row.get("item_slot",-1)) and r.body.get_instance_id()==int(row.get("item_instance",0))
func _bind_hud_item(row:Dictionary):
	if String(row.get("id","")).begins_with("ITEM_"):
		var r:Dictionary=game.pockets.hud_edit_record(row.id)
		if not r.is_empty():
			row.item_slot=r.slot;row.item_instance=r.body.get_instance_id()
func _near_hud()->Dictionary:
	var origin:Vector2=game.world.camera.unproject_position(game.world.player.global_position+Vector3.UP*.12)
	var best:Dictionary={};var d:=INF
	var ids:Array=HUD_IDS.duplicate();ids.append_array(game.pockets.hud_hack_ids())
	for id:String in ids:
		var p:=_hud_contact(id)
		if p.is_finite() and p.distance_to(origin)<d:
			d=p.distance_to(origin);best={"kind":"hud","id":id,"duration":SECRET_HOLD,"point":p}
	return best
func _clock_near()->bool:return _hud_contact("CLOCK").is_finite()
func _artifact_at(b:CollisionObject3D)->Vector2:
	# Use actual first-hit ray and target geometry, never an invisible ID.
	var cam:Camera3D=game.world.camera
	for delta:Vector3 in [Vector3.ZERO,Vector3.UP*.04,Vector3.DOWN*.025,Vector3.RIGHT*.025]:
		var p:=cam.unproject_position(b.global_position+delta)
		if not game.get_viewport().get_visible_rect().has_point(p) or game.hud.is_pointer_over_ui(p):continue
		var h:Dictionary=game.cursor_ray(p)
		if h.get("collider")==b:return p
	return Vector2.INF
func _artifact_candidates(require_facing:=true)->Array[Dictionary]:
	var out:Array[Dictionary]=[]
	for id:String in game.inventory.records:
		var r:Dictionary=game.inventory.records[id];var b:RigidBody3D=r.body
		if r.carried or not is_instance_valid(b) or (require_facing and not _facing(b.global_position)):continue
		var can:bool=false;var upgrade:bool=false
		match id:
			"wand","wand-copy":
				upgrade=game.wands.can_upgrade_other(id);can=upgrade or game.wands.can_edit(id)
			"camera":can=game.camera_runtime._can_edit()
			"gravity-gun":can=game._gravity_gun_edit_allowed()
			"compass","hourglass":can=game._utility_hack_allowed(id)
		if not can:continue
		var screen:=_artifact_at(b)
		if screen.is_finite():out.append({"kind":"wand_upgrade" if upgrade else "tool","id":id,"body":b,"point":screen,"duration":SECRET_DISCOVERY if upgrade else INSTANT})
	for id:String in game.pockets.records:
		var r:Dictionary=game.pockets.records[id];var b:RigidBody3D=r.body
		if r.kind!="food" or not is_instance_valid(b) or (require_facing and not _facing(b.global_position)) or not game.pockets._reachable(r):continue
		var screen:=_artifact_at(b)
		if screen.is_finite():out.append({"kind":"food","id":id,"body":b,"point":screen,"duration":INSTANT})
	for row:Dictionary in [game.door_runtime.root_row]+game.door_runtime.ends:
		if row.is_empty():continue
		var b:CollisionObject3D=row.body
		if not is_instance_valid(b) or (require_facing and not _facing(b.global_position)) or not game.door_runtime._can_edit(row):continue
		var screen:=_artifact_at(b)
		if screen.is_finite():out.append({"kind":"door","id":row.id,"body":b,"point":screen,"duration":INSTANT})
	return out
func _choose()->Dictionary:
	var candidates:Array[Dictionary]=_artifact_candidates()
	for b:Node3D in game.foxes.values()+game.world.lake.clones.values()+game.world.maples.values()+([game.world.canonical_luna] if game.world.player!=game.world.canonical_luna else []):
		if _valid_body(b) and _facing(b.global_position) and game.ordinary_hack_reachable(b):
			candidates.append({"kind":"body","id":_hero_id(b),"body":b,"duration":INSTANT})
	var origin:Vector3=game.world.player.global_position
	candidates.sort_custom(func(a,b):return a.body.global_position.distance_squared_to(origin)<b.body.global_position.distance_squared_to(origin))
	if not candidates.is_empty():return candidates.front()
	if not advanced():return {}
	var hud_target:=_near_hud()
	if not hud_target.is_empty():return hud_target
	var frame_point:=_frame_contact()
	if frame_point.is_finite():return {"kind":"hud","id":FRAME_ID,"duration":SECRET_HOLD,"point":frame_point}
	# The tiny, actual cursor is the fallback system target, never a
	# privilege granted by clicking empty space. No passive hint.
	if _cursor_near():return {"kind":"cursor","id":CURSOR_ID,"duration":SECRET_HOLD,"point":game.mouse_pos}
	return {}
func secret_category(row:Dictionary)->String:
	match String(row.get("kind","")):
		"cursor":return "cursor"
		"wand_upgrade":return "wand_upgrade"
		"hud","hud_mouse":return "interface"
		"self_e","self_mouse":return "self"
	return ""
func _stamp(row:Dictionary):
	game.cancel_pointer()
	if row.id=="WAND_SLOT":row.merge(slot_record(),true)
	var category:=secret_category(row)
	if not category.is_empty():
		row.first_secret=not discoveries[category]
		row.duration=SECRET_DISCOVERY if row.first_secret else SECRET_HOLD
	pending=row.duplicate();pending.elapsed=0.;pending.token=game.wands.hack_wand_token();pending.stage=game.world.stage.get_instance_id();pending.reset=game.world.reset_count;pending.anchor=game.world.player.global_position
	_bind_hud_item(pending)
	game.click_goal=Vector3.INF;game.click_run=false
	recovery_left=0.
	if row.kind=="cursor":cursor_step_distance=0.;cursor_step_total=0.;cursor_camera.clear();cursor_camera_mix=0.
	if row.kind!="hud_mouse":bonk.begin()
func begin_e()->bool:
	if not controls():return false
	e_down=true
	var row:=_choose()
	if row.is_empty():return false
	_stamp(row)
	# Physical E starts the action immediately. The normal strike itself,
	# not a hidden wind-up timer, supplies the contact event.
	return true
func begin_self()->bool:
	if not advanced() or not controls() or not e_down or not _choose().is_empty():return false
	_stamp({"kind":"self_e","id":self_id(),"duration":SECRET_DISCOVERY});return true
func self_progress()->float:
	if pending.get("kind","") in ["self_e","self_mouse"]:
		var lead:float=SECRET_SILENCE if pending.get("first_secret",false) else .5
		if float(pending.elapsed)>=lead:return clampf((float(pending.elapsed)-lead)/(float(pending.duration)-lead),0.,1.)
	return -1.
func restore_secret_camera(cam:Camera3D):
	if not focus_base.is_empty():
		cam.global_transform=focus_base.transform;cam.size=focus_base.size;focus_base.clear()
func apply_secret_focus(cam:Camera3D,dt:float):
	var base:Dictionary={"transform":cam.global_transform,"size":cam.size}
	var cursor_lock:bool=not pending.is_empty() and pending.kind=="cursor" and not cursor_camera.is_empty()
	cursor_camera_mix=move_toward(cursor_camera_mix,1. if cursor_lock else 0.,dt*(7. if cursor_lock else 4.))
	if cursor_camera_mix>0. and not cursor_camera.is_empty():
		cam.global_transform=base.transform.interpolate_with(cursor_camera.transform,cursor_camera_mix)
		cam.size=lerpf(float(base.size),float(cursor_camera.size),cursor_camera_mix)
	elif not cursor_lock:cursor_camera.clear()
	var active_first:bool=not pending.is_empty() and pending.get("first_secret",false)
	var target:=0.
	if active_first:
		var category:=secret_category(pending)
		var lead:=SECRET_SILENCE
		if float(pending.elapsed)>lead:
			target=1.
			focus_anchor=cam.unproject_position(game.world.player.global_position+Vector3.UP*.75*game.world.physical_size) if category=="self" else pending.get("point",Vector2.INF)
	focus_amount=move_toward(focus_amount,target,dt*1.25)
	if cursor_camera_mix>0. or (focus_amount>.0001 and focus_anchor.is_finite()):focus_base=base
	if focus_amount<=.0001 or not focus_anchor.is_finite():return
	var depth:=30.
	var before:=cam.project_position(focus_anchor,depth)
	cam.size*=lerpf(1.,.84,smoothstep(0.,1.,focus_amount))
	var after:=cam.project_position(focus_anchor,depth)
	cam.global_position+=before-after

func cancel():
	bonk.reset()
	if not feedback.active() and is_instance_valid(feedback.cursor_feedback):feedback.cursor_feedback.stop()
	_finish_drag(false)
	pending.clear();mouse_candidate.clear();mouse_down=false;hud_down=false;hud_press.clear()
	_clear_hud_ink()
	_clear_ink()
# Only local ordinary bodies and physical food can retain basic authority.
# Remote cursor, self, cloned avatars, tool-system and HUD leases remain advanced.
func _row_basic(row:Dictionary)->bool:
	if row.get("remote",false) or row.has("slot_tool"):return false
	var kind:String=row.get("kind","")
	var b:Node3D=row.get("body")
	if kind in ["food","wand_upgrade"]:return true
	return (kind=="body" or row.get("ordinary_body",false)) and is_instance_valid(b) and (b is Fox or game.registered_hack_tree(b))
func _same(row:Dictionary)->bool:
	return (game.wands.hack_wand_developer() if row.has("slot_tool") else authority() if _row_basic(row) else advanced()) and _slot_same(row) and row.get("token")==game.wands.hack_wand_token() and row.get("stage")==game.world.stage.get_instance_id() and row.get("reset")==game.world.reset_count
func _valid_pending()->bool:
	if not controls(pending.has("slot_tool")) or not _same(pending) or not _same_hud_item(pending):return false
	var kind:String=pending.kind
	if kind=="body":
		var b:Node3D=pending.body
		return _valid_body(b) and game.ordinary_hack_reachable(b)
	if kind in ["tool","food","door","wand_upgrade"]:
		if kind=="wand_upgrade" and not e_down:return false
		for c:Dictionary in _artifact_candidates(false):
			if c.id==pending.id and c.body==pending.body and c.kind==kind:pending.point=c.point;return true
		return false
	if kind=="cursor":return e_down and _cursor_pending_reachable(pending.point)
	if kind=="hud":
		if not e_down:return false
		var point:=_frame_contact() if pending.id==FRAME_ID else _hud_contact(pending.id,false)
		if point.is_finite():pending.point=point;return true
		return false
	if kind=="hud_mouse":return (flags.HACK_VIA_CURSOR and game.wands.hack_wand_developer() if pending.has("slot_tool") else cursor_enabled()) and hud_down and _hud_target_at(game.mouse_pos)==pending.id and game.mouse_pos.distance_to(pending.point)<16.
	if kind=="self_e":return e_down and _choose().is_empty() and game.world.player.global_position.distance_to(pending.anchor)<.12
	if kind=="self_mouse":return cursor_enabled() and mouse_down and game.self_hack.zone(game.mouse_pos) and not game.self_hack.other_target(game.mouse_pos) and game.world.player.global_position.distance_to(pending.anchor)<.12
	return false
func _open_body(b:Node3D,remote:bool):
	if not _valid_body(b) or not controls():return
	var spec:Dictionary=game._hero_spec(b) if b==game.world.canonical_luna else game.world.lake.clone_spec(b) if game.registered_hack_clone(b) else b.target_schema()
	if remote and not game.ordinary_hack_reachable(b):spec["can_copy"]=false;spec["can_delete"]=false;spec["hide_identity_actions"]=true
	lease={"id":_hero_id(b),"instance":b.get_instance_id(),"body":b,"ordinary_body":b is Fox or game.registered_hack_tree(b),"remote":remote,"token":game.wands.hack_wand_token(),"stage":game.world.stage.get_instance_id(),"reset":game.world.reset_count}
	game.click_goal=Vector3.INF;game.click_run=false
	game.hud.show_hack(_hero_id(b),spec,_screen_of(b))
	last_target=_hero_id(b)
func owns_editor(id:String)->bool:return not lease.is_empty() and lease.id==id
func body_lease_valid(b:Node3D)->bool:
	return not lease.is_empty() and _same(lease) and game.eyes_open() and game.hud.editor.visible and game.hud.editor.id==lease.id and lease.get("body")==b and lease.id==_hero_id(b) and _valid_body(b) and b.get_instance_id()==lease.instance and (cursor_enabled() if lease.remote else game.ordinary_hack_reachable(b))
func _open_cursor():
	var fields:Array[Dictionary]=[]
	for k:String in flags:fields.append({"id":k,"label":k,"kind":"bool","value":flags[k]})
	lease={"id":CURSOR_ID,"token":game.wands.hack_wand_token(),"stage":game.world.stage.get_instance_id(),"reset":game.world.reset_count,"remote":false}
	game.hud.show_hack(CURSOR_ID,{"title":"Курсор","tabs":{"Общее":fields},"omit_empty_tabs":true,"can_copy":false,"can_delete":false,"hide_identity_actions":true,"compact":true},game.mouse_pos)
	last_target=CURSOR_ID
func commit_cursor(values:Dictionary)->bool:
	if not owns_editor(CURSOR_ID) or not _same(lease) or not game.hud.editor.visible or game.hud.editor.id!=CURSOR_ID or not game.eyes_open():return false
	for k:String in values:
		if not flags.has(k) or not values[k] is bool:return false
	flags.merge(values,true)
	game.hud.close_hack();lease.clear();return true
func _open_hud(id:String,point:Vector2,remote:=false,row:Dictionary={}):
	if id=="WAND_SLOT":
		_open_slot(row,point,remote);return
	if id=="CLOCK":
		game._open_clock_hack()
		if game.hud.clock_hack_open():_flash_hud(id)
		return
	var visual:=id
	if id=="INVENTORY_PANEL":id="BACKPACK"
	var spec:Dictionary=game.hud_hack_spec(id)
	if spec.is_empty():return
	lease={"id":id,"token":game.wands.hack_wand_token(),"stage":game.world.stage.get_instance_id(),"reset":game.world.reset_count,"remote":remote,"visual":visual}
	_bind_hud_item(lease)
	game.hud.show_hack(id,spec,point)
	if game.hud.editor.visible and game.hud.editor.id==id:_flash_hud(visual)
func _open_slot(row:Dictionary,point:Vector2,remote:bool):
	if not row.has("slot_tool") or not _slot_same(row) or not game.wands.hack_wand_developer():return
	var tool:String=row.slot_tool;var id:String=row.slot_editor
	var spec:Dictionary={}
	match tool:
		"wand":spec=game.wands.editor_spec(id)
		"compass":spec=game._compass_spec()
		"hourglass":spec=game._hourglass_spec()
		"camera":spec=game.camera_runtime.spec()
		"gravity-gun":spec=game.gravity_gun_spec()
		"luna-door":spec=game.door_runtime.slot_spec()
	if spec.is_empty():return
	lease={"id":id,"visual":"WAND_SLOT","remote":remote,"token":game.wands.hack_wand_token(),"stage":game.world.stage.get_instance_id(),"reset":game.world.reset_count}
	for key:String in ["slot_tool","slot_physical","slot_instance","slot_editor"]:lease[key]=row[key]
	game.hud.show_hack(id,spec,point)
	if game.hud.editor.visible and game.hud.editor.id==id:
		_flash_hud("WAND_SLOT")
		game.script_recovery.show_editor_access("WAND_SLOT")
		if tool=="wand":discoveries.wand_slot=true
func _open_utility(row:Dictionary):
	var id:String=row.id
	if not game._utility_hack_allowed(id) or game.inventory.pointed_tool(row.point)!=id:return
	var editor_id:String="GRAVITY_COMPASS" if id=="compass" else "HOURGLASS"
	lease={"id":editor_id,"tool":id,"body":row.body,"instance":row.body.get_instance_id(),"token":game.wands.hack_wand_token(),"stage":game.world.stage.get_instance_id(),"reset":game.world.reset_count}
	game.show_tool(row.body.global_position)
	var spec:Dictionary=game._compass_spec() if id=="compass" else game._hourglass_spec()
	game.hud.show_hack(editor_id,spec,row.point)
func utility_lease_valid(id:String)->bool:
	if slot_lease_valid(id):return lease.slot_tool in ["compass","hourglass"]
	if not system_lease_valid(id) or not lease.has("tool"):return false
	var body:Node3D=lease.get("body")
	var tool:String=lease.tool
	return is_instance_valid(body) and body.get_instance_id()==lease.instance and game.inventory.records.get(tool,{}).get("body")==body and game._utility_hack_allowed(tool)
func system_lease_valid(id:String)->bool:
	if not owns_editor(id) or not _same(lease) or not _same_hud_item(lease) or not game.eyes_open() or not game.hud.editor.visible or game.hud.editor.id!=id:return false
	if id==FRAME_ID:
		var host:Node=game.world.shell_host
		return is_instance_valid(host) and host.frame_runtime.available() and (cursor_enabled() if bool(lease.get("remote",false)) else _frame_contact().is_finite())
	return true
func _finish():
	var row:=pending.duplicate();pending.clear();_clear_ink();_clear_hud_ink();bonk.active=false
	if row.kind=="hud_mouse":hud_press["finished"]=true
	match String(row.kind):
		"body":_open_body(row.body,false)
		"wand_upgrade":
			if game.wands.complete_upgrade(row):discoveries.wand_upgrade=true
		"cursor":_open_cursor()
		"hud","hud_mouse":_open_hud(row.id,row.point,row.kind=="hud_mouse",row)
		"self_e","self_mouse":
			var actual:CharacterBody3D=game.world.player
			lease={"id":self_id(),"self":true,"body":actual,"instance":actual.get_instance_id(),"token":game.wands.hack_wand_token(),"stage":game.world.stage.get_instance_id(),"reset":game.world.reset_count}
			if row.id!=self_id() or not game.self_hack.open_now():lease.clear()
		"food":game.pockets.open_editor(row.point)
		"door":game.door_runtime.open_editor(row.point)
		"tool":
			match String(row.id):
				"wand","wand-copy":game.wands.open_other(row.point)
				"camera":game.camera_runtime.try_open(row.point)
				"gravity-gun":game._open_gravity_gun(row.point)
				"compass","hourglass":_open_utility(row)
	var category:=secret_category(row)
	if not category.is_empty() and game.hud.editor.visible:
		var expected_id:String=row.get("slot_editor", "BACKPACK" if row.id=="INVENTORY_PANEL" else row.id)
		if game.hud.editor.id==expected_id:discoveries[category]=true

func _pointed_body(screen:Vector2)->Node3D:
	if game.hud.is_pointer_over_ui(screen):return null
	var h:Dictionary=game.hack_scene_ray(screen)
	var b:Node3D=h.get("collider")
	return b if _valid_body(b) else null
# Physical same-region cursor drag. The actual model is temporarily
# previewed at the cursor; the same stationary body reserves its source
# location. Only a real checked dry landing commits a move. No substitute
# sprite, body creation, hidden cross-region transport or early mutation.
func _drag_allowed(b:Node3D)->bool:
	if not advanced() or not controls() or not is_instance_valid(b) or b.has_meta("alchemy_rooted") or b.has_meta("alchemy_sink_active"):return false
	if b==game.world.player:return bool(flags.DRAG_PLAYER) and b.is_on_floor() and not game.world.window_slide.active()
	if not bool(flags.DRAG_ENTITIES) or not _valid_body(b):return false
	if b==game.world.canonical_luna:
		var state:RefCounted=game.world.hero_state_for(b)
		return state!=null and not state.window_slide.active() and b.is_on_floor() and state.portal_flight<=0. and not b.has_meta("temporal_discrete")
	if b is Fox:return b.grounded and not b.held and not b.freeze and not b.in_stasis() and b.frozen<=0. and bool(b.get_parameter("alive"))
	return game.registered_hack_clone(b) and not b.window_slide.active() and b.is_on_floor() and b.action!="BIRTH" and b.portal_flight<=0. and not b.in_stasis()
func dragging_subject(b:Node3D)->bool:return not drag.is_empty() and drag.body==b
func dragging_player()->bool:return dragging_subject(game.world.player)
func dragging_creature()->bool:return not drag.is_empty() and drag.body!=game.world.player
func creature_returning()->bool:return dragging_creature() and drag.get("returning",false)
func creature_pointer_owned()->bool:
	return dragging_creature() or not mouse_candidate.is_empty() and is_instance_valid(mouse_candidate.get("body")) and mouse_candidate.body!=game.world.player
func _creature_host()->Node:
	return game.world.shell_host if is_instance_valid(game.world.shell_host) else null
func _alpha_drag_rect()->Rect2:
	var host:=_creature_host()
	return host.creature_drag_alpha_rect() if is_instance_valid(host) and dragging_creature() else Rect2()
func _drag_foot_screen(screen:Vector2)->Vector2:
	return screen+game.world.camera.unproject_position(drag.body.global_position)-Vector2(drag.point)
func _alpha_blocks_drag(screen:Vector2)->bool:
	var host:=_creature_host()
	return is_instance_valid(host) and dragging_creature() and (host.creature_drag_alpha_blocks(screen) or host.creature_drag_alpha_blocks(_drag_foot_screen(screen)))
func _drag_still_valid()->bool:
	if drag.is_empty() or not _same(drag) or not controls():return false
	var b:Node3D=drag.body
	if not is_instance_valid(b):return false
	if b==game.world.player:return bool(flags.DRAG_PLAYER)
	if not bool(flags.DRAG_ENTITIES) or not _valid_body(b):return false
	if b==game.world.canonical_luna:return not b.has_meta("temporal_discrete") and not game.world.hero_in_transit(b)
	if b.in_stasis():return false
	if b is Fox:return bool(b.get_parameter("alive"))
	return game.registered_hack_clone(b) and b.action!="BIRTH" and not b.portal_in_transit
func _start_drag(row:Dictionary,screen:Vector2)->bool:
	var body:Node3D=row.body
	if not _drag_allowed(body):return false
	var visual:Node3D=feedback.model_for(body)
	var cam:Camera3D=game.world.camera
	var at:Vector3=visual.global_position
	var depth:float=-cam.to_local(at).z
	pending.clear();_clear_ink()
	drag={"body":body,"visual":visual,"visual_parent":visual.get_parent(),"local":visual.transform,"start":at,"basis":visual.global_basis,"point":row.point,"screen":row.point,"depth":depth,"swing":HookSwing.new(),"grab_vector":at-cam.project_position(row.point,depth),"token":game.wands.hack_wand_token(),"stage":game.world.stage.get_instance_id(),"reset":game.world.reset_count,"last_legal":[],"sample_screen":Vector2.INF,"sample_rect":Rect2(),"sample_camera":Transform3D.IDENTITY,"sample_camera_size":-1.}
	if body==game.world.player:
		drag.velocity=body.velocity;body.velocity=Vector3.ZERO;game.world.jump_queued=false
	elif body==game.world.canonical_luna:
		drag.velocity=body.velocity;body.velocity=Vector3.ZERO;game.world.canonical_luna_state.body_history_epoch+=1
	elif game.registered_hack_clone(body):
		drag.velocity=body.velocity;body.velocity=Vector3.ZERO;body.local_history_epoch+=1
	else:
		drag.velocity=body.linear_velocity;drag.angular=body.angular_velocity
		body.held=true;body.local_history_epoch+=1;body.freeze=true;body.linear_velocity=Vector3.ZERO;body.angular_velocity=Vector3.ZERO
	game.click_goal=Vector3.INF;game.click_run=false
	drag.swing.begin(row.point)
	_preview_drag(screen)
	return true
func _preview_drag(screen:Vector2,retarget:=true):
	if drag.is_empty() or not is_instance_valid(drag.visual) or not screen.is_finite() or creature_returning():return
	var cam:Camera3D=game.world.camera
	var host:=_creature_host()
	if dragging_creature() and is_instance_valid(host):
		if _alpha_drag_rect().has_area():host.creature_drag_overlay.begin(drag.visual,drag.visual_parent)
		host.creature_drag_overlay.sync_camera()
	if retarget:drag.swing.retarget(screen);drag.screen=screen
	var rotation:Basis=drag.swing.rotation_in(cam.global_basis)
	var grabbed:=cam.project_position(screen,float(drag.depth))
	var base:Basis=drag.basis
	drag.visual.global_basis=rotation*base
	drag.visual.global_position=grabbed+rotation*Vector3(drag.grab_vector)
	_record_creature_sample(screen)
func _drag_destination(screen:Vector2)->Vector3:
	if not _drag_still_valid() or not screen.is_finite() or game.hud.is_pointer_over_ui(screen) or not game.get_viewport().get_visible_rect().has_point(screen) or _alpha_blocks_drag(screen):return Vector3.INF
	var body:Node3D=drag.body
	if not is_instance_valid(body):return Vector3.INF
	var cam:Camera3D=game.world.camera
	# Preserve the original cursor-to-foot offset for a precise real drop.
	var foot_screen:=_drag_foot_screen(screen)
	if not game.get_viewport().get_visible_rect().has_point(foot_screen):return Vector3.INF
	var excluded:Array[RID]=[body.get_rid()]
	var start:=cam.project_ray_origin(foot_screen)
	var ray:=PhysicsRayQueryParameters3D.create(start,start+cam.project_ray_normal(foot_screen)*70.,1|2|4);ray.exclude=excluded
	var hit:Dictionary=game.world.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty() or not hit.collider is StaticBody3D or (hit.normal as Vector3).y<cos(game.world.player.floor_max_angle):return Vector3.INF
	var at:Vector3=hit.position
	if (at.x>20.)!=(body.global_position.x>20.) or not game.world.stage.is_walkable(at) or game.world.stage.in_water(at):return Vector3.INF
	var dest:Vector3=at+Vector3.UP*game.spatial_wand.CLEARANCE
	if not _drag_world_clear(dest):return Vector3.INF
	return dest
func _drag_world_clear(dest:Vector3)->bool:
	if not _drag_still_valid() or not dest.is_finite():return false
	var body:Node3D=drag.body
	if (dest.x>20.)!=(body.global_position.x>20.) or not game.world.stage.is_walkable(dest) or game.world.stage.in_water(dest):return false
	var excluded:Array[RID]=[body.get_rid()]
	var state:RefCounted=game.world.hero_state_for(body)
	var shape:CapsuleShape3D=state.collider_for(body).shape if state!=null else body.collider.shape
	if not game.spatial_wand._dry_support(shape,dest,excluded) or not game.spatial_wand._space(shape,dest,excluded):return false
	# The cursor can carry the real body around the visible region, but it
	# cannot through-drag a capsule across a solid world wall. Moving
	# creatures do not block the carry; real occupancy at landing still does.
	var origin:Vector3=body.global_position
	var sweep:PhysicsShapeQueryParameters3D=game.spatial_wand._query(shape,origin+Vector3.UP*.055,excluded)
	sweep.collision_mask=1|8;sweep.motion=dest-origin
	var clear:PackedFloat32Array=game.world.get_world_3d().direct_space_state.cast_motion(sweep)
	return clear.size()==2 and clear[0]>=.997
func _record_creature_sample(screen:Vector2):
	var rect:=_alpha_drag_rect()
	if not rect.has_area() or not dragging_creature():return
	var prior:Vector2=drag.sample_screen;var cam:Camera3D=game.world.camera
	if prior.is_finite() and prior.distance_to(screen)<2. and rect==drag.sample_rect and (drag.sample_camera as Transform3D).is_equal_approx(cam.global_transform) and is_equal_approx(float(drag.sample_camera_size),cam.size):return
	drag.sample_screen=screen;drag.sample_rect=rect;drag.sample_camera=cam.global_transform;drag.sample_camera_size=cam.size
	var at:=_drag_destination(screen)
	if at.is_finite():
		var samples:Array=drag.last_legal
		if samples.is_empty() or Vector3(samples[-1].world).distance_to(at)>.006:
			samples.append({"screen":screen,"world":at})
			if samples.size()>CREATURE_SAFE_SAMPLES:samples.pop_front()
func _is_historic_creature_point(at:Vector3)->bool:
	if not _drag_world_clear(at):return false
	var cam:Camera3D=game.world.camera
	if cam.is_position_behind(at):return false
	var foot:=cam.unproject_position(at);var cursor:=foot-cam.unproject_position(drag.body.global_position)+Vector2(drag.point)
	var view:=game.get_viewport().get_visible_rect()
	return view.has_point(foot) and view.has_point(cursor) and not game.hud.is_pointer_over_ui(cursor) and not _alpha_blocks_drag(cursor)
func _last_creature_point()->Vector3:
	var samples:Array=drag.last_legal
	for i in range(samples.size()-1,-1,-1):
		var at:Vector3=samples[i].world
		if _is_historic_creature_point(at):return at
	return Vector3.INF
func _begin_creature_return():
	if not dragging_creature() or not is_instance_valid(drag.visual):_finish_drag(false);return
	drag.return_attempts=0
	_set_creature_return_target(_last_creature_point())
func _set_creature_return_target(at:Vector3):
	drag.returning=true;drag.return_age=0.;drag.return_dest=at
	drag.return_from=drag.visual.global_transform
	var target:Transform3D=drag.body.global_transform*drag.local
	if at.is_finite():target.origin+=at-drag.body.global_position
	drag.return_to=target
func _step_creature_return(dt:float):
	if not creature_returning():return
	if not _drag_still_valid() or not is_instance_valid(drag.visual):_release_drag(Vector3.INF);return
	var host:=_creature_host()
	if is_instance_valid(host):host.creature_drag_overlay.sync_camera()
	drag.return_age=minf(CREATURE_RETURN_SECONDS,float(drag.return_age)+dt)
	var t:=smoothstep(0.,1.,float(drag.return_age)/CREATURE_RETURN_SECONDS)
	var a:Transform3D=drag.return_from;var b:Transform3D=drag.return_to
	var q:=a.basis.get_rotation_quaternion().slerp(b.basis.get_rotation_quaternion(),t)
	var scale_v:=a.basis.get_scale().lerp(b.basis.get_scale(),t)
	drag.visual.global_transform=Transform3D(Basis(q).scaled_local(scale_v),a.origin.lerp(b.origin,t))
	if float(drag.return_age)<CREATURE_RETURN_SECONDS:return
	var target:Vector3=drag.return_dest
	if target.is_finite() and not _is_historic_creature_point(target):
		drag.return_attempts+=1
		_set_creature_return_target(_last_creature_point() if int(drag.return_attempts)<4 else Vector3.INF)
		return
	_release_drag(target)
func _finish_drag(commit:bool,screen:=Vector2.INF):
	if drag.is_empty():return
	if commit and not creature_returning() and _alpha_blocks_drag(screen):
		_preview_drag(screen)
		_begin_creature_return();return
	_release_drag(_drag_destination(screen) if commit else Vector3.INF)
func _release_drag(dest:Vector3):
	var row:=drag.duplicate();drag.clear()
	var b:Node3D=row.body
	var host:=_creature_host()
	if is_instance_valid(host):host.creature_drag_overlay.stop(row.visual)
	if is_instance_valid(row.visual):
		if is_instance_valid(row.visual_parent) and row.visual.get_parent()!=row.visual_parent:row.visual.reparent(row.visual_parent,false)
		row.visual.transform=row.local
	if not is_instance_valid(b):return
	if b==game.world.player:
		if dest.is_finite():game.spatial_wand._move_player(dest)
		else:b.velocity=row.velocity
	elif b==game.world.canonical_luna:
		var state:RefCounted=game.world.canonical_luna_state
		state.body_history_epoch+=1
		if dest.is_finite():
			state.window_slide.clear(b,true);state.magnetic_slide.clear(b,true);b.global_position=dest;b.velocity=Vector3.ZERO;state.portal_flight=0.;state.jump_queued=false;state.magic_jump_kind=-1
			state.amount=0.;state.sprint=0.;state.air=0.;state.last_input=Vector2.ZERO;state.model_for(b).reset_motion();b.reset_physics_interpolation();game.portals.locks[b.get_instance_id()]=b
		elif not state.passive_portal_in_transit:b.velocity=row.velocity
	elif game.registered_hack_clone(b):
		b.local_history_epoch+=1
		if dest.is_finite():
			b.global_position=dest;b.velocity=Vector3.ZERO;b.portal_flight=0.;b.roaming_goal=Vector3.INF;b.turn_time=0.
			b.girl.reset_motion();b.reset_physics_interpolation();game.portals.locks[b.get_instance_id()]=b
		elif not b.portal_in_transit and not b.in_stasis():b.velocity=row.velocity
	else:
		b.held=false;b.freeze=false;b.local_history_epoch+=1;b.sleeping=false
		if dest.is_finite():b.relocate_local(dest);game.portals.locks[b.get_instance_id()]=b
		else:b.linear_velocity=row.velocity;b.angular_velocity=row.angular
func route_world(e:InputEvent)->bool:
	if e is InputEventKey and e.physical_keycode==KEY_E and not e.pressed:
		e_down=false
		if pending.get("kind","") in ["self_e","hud","cursor","wand_upgrade"]:cancel();return true
		return false
	if e is InputEventMouse:game.mouse_pos=e.position
	if creature_returning() and e is InputEventMouse:return true
	if e is InputEventMouseMotion:
		if not drag.is_empty():
			if not (e.button_mask&MOUSE_BUTTON_MASK_LEFT) or not _drag_still_valid():cancel()
			else:_preview_drag(e.position)
			return true
		if not mouse_candidate.is_empty() and e.position.distance_to(mouse_candidate.point)>12.:
			var row:=mouse_candidate.duplicate();mouse_candidate.clear()
			if _start_drag(row,e.position):return true
			if pending.get("kind","")=="self_mouse":cancel()
		return not mouse_candidate.is_empty()
	if not e is InputEventMouseButton or e.button_index!=MOUSE_BUTTON_LEFT:return false
	if not e.pressed:
		if mouse_down:
			mouse_down=false
			if not drag.is_empty():_finish_drag(not e.canceled,e.position);mouse_candidate.clear();return true
			if pending.get("kind","")=="self_mouse":cancel();return true
			var selected:Dictionary=mouse_candidate.duplicate();mouse_candidate.clear()
			if not selected.is_empty() and not e.canceled and cursor_enabled() and controls() and _pointed_body(e.position)==selected.body:_open_body(selected.body,true)
			return true
		return false
	if not advanced() or not controls() or game.hud.is_pointer_over_ui(e.position) or e.shift_pressed:return false
	if not cursor_enabled() and not flags.DRAG_ENTITIES and not flags.DRAG_PLAYER:return false
	var b:=_pointed_body(e.position)
	if is_instance_valid(b) and (cursor_enabled() or _drag_allowed(b)):
		mouse_down=true;mouse_candidate={"body":b,"point":e.position};return true
	if game.self_hack.zone(e.position) and not game.self_hack.other_target(e.position) and (cursor_enabled() or _drag_allowed(game.world.player)):
		if cursor_enabled():_stamp({"kind":"self_mouse","id":self_id(),"duration":SECRET_HOLD})
		mouse_down=true;mouse_candidate={"body":game.world.player,"point":e.position}
		return true
	return false
func _replay_slot_down(point:Vector2)->bool:
	var press:=InputEventMouseButton.new()
	press.button_index=MOUSE_BUTTON_LEFT;press.position=point;press.pressed=true
	return game.inventory.route(press)
func route_hud(e:InputEvent)->bool:
	if e is InputEventMouseMotion and hud_down:
		game.mouse_pos=e.position
		if hud_press.get("id","")=="WAND_SLOT" and not hud_press.get("finished",false) and (e.button_mask&MOUSE_BUTTON_MASK_LEFT) and e.position.distance_to(hud_press.point)>=game.inventory.DRAG_SLOP:
			var start:Vector2=hud_press.point;var valid:=_slot_same(hud_press)
			cancel()
			if valid and _replay_slot_down(start):game.inventory.route(e)
			return true
		if hud_press.get("map_pin",false) and not hud_press.get("finished",false) and (e.button_mask&MOUSE_BUTTON_MASK_LEFT) and e.position.distance_to(hud_press.point)>=game.hud.map_drag.THRESHOLD:
			var start:Vector2=hud_press.point;cancel()
			if game.hud.map_drag.begin_at(start):game.hud.map_drag.route(e)
			return true
		if String(hud_press.get("ordinary_item",hud_press.get("id",""))).begins_with("ITEM_") and not hud_press.get("finished",false) and (e.button_mask&MOUSE_BUTTON_MASK_LEFT) and e.position.distance_to(hud_press.point)>=game.pockets.DRAG_SLOP:
			var press:=hud_press.duplicate()
			press.id=press.get("ordinary_item",press.id)
			var transfer:bool=controls() and _same_hud_item(press)
			cancel()
			if transfer:game.pockets.deferred_slot_pointer(press.id,press.item_instance,press.point,e.position,true,false)
			return true
		if pending.get("kind","")=="hud_mouse" and (not (e.button_mask&MOUSE_BUTTON_MASK_LEFT) or e.position.distance_to(hud_press.point)>=16. or _hud_target_at(e.position)!=hud_press.id):
			pending.clear();hud_press["cancelled"]=true;_clear_hud_ink()
		return true
	if not e is InputEventMouseButton or e.button_index!=MOUSE_BUTTON_LEFT:return false
	game.mouse_pos=e.position
	if not e.pressed:
		if not hud_down:return false
		var press:=hud_press.duplicate()
		hud_down=false;hud_press.clear()
		if press.get("id","")=="WAND_SLOT" and not press.get("finished",false):
			pending.clear();_clear_hud_ink()
			if not e.canceled and not press.get("cancelled",false) and _slot_same(press):
				if _replay_slot_down(press.point):game.inventory.route(e)
				elif e.position.distance_to(press.point)<16. and _hud_target_at(e.position)=="WAND_SLOT":
					game.hud.hud.mouse_down(press.point);game.hud.hud.mouse_up(e.position)
			return true
		if pending.get("kind","")=="hud_mouse":pending.clear();_clear_hud_ink()
		if press.get("map_pin",false) and not press.get("finished",false) and not e.canceled and e.position.distance_to(press.point)>=game.hud.map_drag.THRESHOLD:
			if game.hud.map_drag.begin_at(press.point):game.hud.map_drag.route(e)
			return true
		if String(press.get("ordinary_item",press.get("id",""))).begins_with("ITEM_"):
			var original_target:String=press.id
			press.id=press.get("ordinary_item",press.id)
			if not e.canceled and not press.get("finished",false) and controls() and _same_hud_item(press):
				var dragging:bool=e.position.distance_to(press.point)>=game.pockets.DRAG_SLOP
				if dragging or (not press.get("cancelled",false) and _hud_target_at(e.position)==original_target):
					game.pockets.deferred_slot_pointer(press.id,press.item_instance,press.point,e.position,dragging,true)
			return true
		# The real minimap keeps its familiar ordinary click. Do not execute
		# that click on press while its deliberate secret hold is undecided.
		if not e.canceled and not press.get("finished",false) and not press.get("cancelled",false) and press.get("id","") in ["MINIMAP","BACKPACK","INVENTORY_PANEL"] and controls() and _hud_target_at(e.position)==press.id and e.position.distance_to(press.point)<16.:
			game.hud.hud.mouse_down(e.position);game.hud.hud.mouse_up(e.position)
		return true
	var id:String=_hud_target_at(e.position)
	var slot:bool=id=="WAND_SLOT"
	if not (flags.HACK_VIA_CURSOR and game.wands.hack_wand_developer() if slot else cursor_enabled()) or not controls(slot) or e.shift_pressed or not _is_hud_hack_id(id):return false
	var map_pin:bool=id=="MINIMAP" and game.hud.map_drag.can_begin(e.position)
	_stamp({"kind":"hud_mouse","id":id,"point":e.position,"duration":SECRET_HOLD});hud_down=true
	hud_press={"id":id,"point":e.position,"finished":false,"cancelled":false,"map_pin":map_pin}
	_bind_hud_item(hud_press)
	if slot:hud_press.merge(slot_record(),true)
	var raw:String=game.hud.hud.hit(e.position)
	if id=="INVENTORY_PANEL" and raw.begins_with("ITEM_"):
		var ordinary:Dictionary={"id":raw}
		_bind_hud_item(ordinary)
		if ordinary.has("item_instance"):
			hud_press.ordinary_item=raw;hud_press.item_slot=ordinary.item_slot;hud_press.item_instance=ordinary.item_instance
	return true
func _flash_hud(id:String):
	hud_flash=.32;game.hud._hud_contact_previews.assign([id]);game.hud._hud_contact_phase=0.
	game.hud.hud.queue_redraw()
func _clear_hud_ink():
	hud_flash=0.
	if is_instance_valid(game) and is_instance_valid(game.hud):
		game.hud._hud_contact_previews.clear();game.hud.hud.queue_redraw()
func _cursor_step(dt:float)->Vector2:
	if pending.elapsed<pending.duration-.98 or pending.elapsed>pending.duration-.30 or cursor_step_total>.58:return Vector2.ZERO
	var w:Node=game.world;var cam:Camera3D=w.camera
	var shoulder:Vector3=w.girl.to_global(w.girl.rig.get_bone_global_pose(w.girl.joints.ShoulderR).origin)
	var target:=bonk.contact(pending)
	if not target.is_finite():return Vector2.ZERO
	var projected:=cam.unproject_position(shoulder)
	var gap:float=target.distance_to(shoulder)
	var desired:float=.52*w.physical_size
	var far:bool=gap>.60*w.physical_size
	if gap>=desired and not far:return Vector2.ZERO
	var d:=Vector3(shoulder.x-target.x,0.,shoulder.z-target.z)
	if far:
		# A high or otherwise distant cursor needs a step *toward* its
		# projected position, not a backwards lean or a stretched arm.
		var ray:=cam.project_ray_normal(pending.point)
		var ro:=cam.project_ray_origin(pending.point)
		if absf(ray.y)>.01:
			var projected_target:=ro+ray*((shoulder.y-ro.y)/ray.y)
			d=Vector3(projected_target.x-shoulder.x,0.,projected_target.z-shoulder.z)
	if d.length()<.10:
		# Nearly coincident cursor: choose the side opposite the aimed arm,
		# preferring an actual lateral step over off-screen movement.
		d=Vector3.LEFT if _forward().dot(Vector3.LEFT)<.3 else Vector3.RIGHT
	var original:=d.normalized()
	var speed:=clampf(absf(desired-gap)*4.,.23,.78)
	var here:Vector3=w.player.global_position
	var excluded:Array[RID]=[w.player.get_rid()]
	for angle:float in [0.,.70,-.70,1.35,-1.35]:
		var away:=original.rotated(Vector3.UP,angle)
		var at:Vector3=here+away*.16*w.physical_size
		at.y=w.stage.height_at(Vector2(at.x,at.z),-4.)
		if not w.stage.is_walkable(at) or w.stage.in_water(at) or absf(at.y-here.y)>.12:continue
		if not game.spatial_wand._space(w.collider.shape,at,excluded) or not game.spatial_wand._clear_path(w.collider.shape,here,at,excluded):continue
		if cursor_camera.is_empty():cursor_camera=(focus_base.duplicate(true) if not focus_base.is_empty() else {"transform":cam.global_transform,"size":cam.size});cursor_camera_mix=1.
		cursor_step_total+=dt
		cursor_step_distance+=dt * speed
		return Vector2(away.x,away.z)*speed
	return Vector2.ZERO

func hack_drive(raw:Vector2,dt:float)->Variant:
	if pending.is_empty() or not bonk.active:return null
	if raw.length_squared()>.01:
		cancel();return raw
	if bonk.physical(pending):return bonk.drive(pending,dt)
	if pending.kind=="cursor":return _cursor_step(dt)
	if pending.kind=="hud" and pending.elapsed>=pending.duration-.72 and pending.elapsed<pending.duration-.20:
		var cam:Camera3D=game.world.camera
		var pos:Vector3=game.world.player.global_position+Vector3.UP*.12
		var screen:Vector2=cam.unproject_position(pos)
		var delta:Vector2=pending.point-screen
		var desired:=maxf(10.,_screen_reach()*.43)
		if delta.length()>desired:
			var ro:Vector3=cam.project_ray_origin(pending.point)
			var rd:Vector3=cam.project_ray_normal(pending.point)
			if absf(rd.y)>.01:
				var at:Vector3=ro+rd*((pos.y-ro.y)/rd.y)
				var planar:=Vector2(at.x-pos.x,at.z-pos.z)
				return planar.normalized()*clampf((delta.length()-desired)/_screen_reach()*1.8,.18,.65)
	return Vector2.ZERO
func pose_hack(dt:float)->bool:
	if not pending.is_empty() and bonk.active:return bonk.present(pending,dt)
	if recovery_left>0. and authority() and game.hud.editor.visible and recovery_target.is_finite():
		recovery_left=maxf(0.,recovery_left-dt)
		var strength:=smoothstep(0.,.18,recovery_left)
		game.grip.hack_bonk_pose(game.world.girl,recovery_target,strength,1.,recovery_self,recovery_cursor)
		game.tool_blend=strength
		return true
	recovery_left=0.
	return false
func tick(dt:float):
	if not drag.is_empty():
		if not _drag_still_valid():_finish_drag(false)
		elif creature_returning():_step_creature_return(dt)
		else:drag.swing.tick(dt);_preview_drag(drag.screen,false)
	if pending.is_empty():return
	if not _valid_pending():cancel();return
	pending.elapsed+=dt
	var visible_reaction:bool=not pending.get("first_secret",false) or pending.elapsed>=SECRET_SILENCE
	if pending.kind=="cursor" and visible_reaction and is_instance_valid(feedback.cursor_feedback):
		feedback.cursor_feedback.begin()
	if pending.kind=="body":_set_ink(pending.body)
	elif pending.kind in ["tool","food","door"] or pending.kind=="wand_upgrade" and visible_reaction:_set_ink(pending.body)
	elif pending.kind=="hud" and visible_reaction and pending.id not in ["BACKPACK","INVENTORY_PANEL"]:
		game.hud._hud_contact_previews.assign([pending.id]);game.hud._hud_contact_phase=fposmod(pending.elapsed/3.2,1.)
	if pending.kind=="hud_mouse":
		if pending.id not in ["BACKPACK","INVENTORY_PANEL"] and pending.get("first_secret",false) and visible_reaction:
			game.hud._hud_contact_previews.assign([pending.id]);game.hud._hud_contact_phase=fposmod((pending.elapsed-SECRET_SILENCE)/3.2,1.);game.hud.hud.queue_redraw()
		if pending.elapsed>=pending.duration:_finish()
		return
	if bonk.hit_ready:
		last_bonk={"id":pending.id,"error":bonk.hit_distance,"contact":bonk.hit_point,"pose":bonk.pose.duplicate(true),"elapsed":pending.elapsed}
		if pending.kind in ["cursor","hud"]:
			last_bonk["screen_error"]=game.world.camera.unproject_position(bonk.pose.tip).distance_to(pending.point)
		var recovering_cursor:bool=pending.kind=="cursor"
		var recovering_self:bool=pending.kind in ["self_e","self_mouse"]
		var recovering_point:Vector3=bonk.hit_point
		if game.active_tool=="wand" and is_instance_valid(game.held_mesh):wand_pulse.begin(game.held_mesh)
		_finish()
		if game.hud.editor.visible:recovery_left=.18;recovery_target=recovering_point;recovery_self=recovering_self;recovery_cursor=recovering_cursor
		return
	if bonk.hit_failed or (bonk.physical(pending) and pending.kind!="wand_upgrade" and pending.elapsed>1.3) or ((not bonk.physical(pending) or pending.kind=="wand_upgrade") and pending.elapsed>pending.duration+.10):
		last_bonk_failure={"id":pending.id,"error":bonk.hit_distance,"contact":bonk.hit_point,"pose":bonk.pose.duplicate(true),"elapsed":pending.elapsed,"screen":pending.get("point",Vector2.INF)}
		cancel()

func _clear_ink():
	if is_instance_valid(outline):outline.stop()
	inks.clear();highlighted=null
func _set_ink(b:Node3D):
	if b==highlighted:return
	_clear_ink()
	if not is_instance_valid(b):return
	outline.start(b);inks=outline.meshes();highlighted=b
func begin_editor_feedback(id:String):
	if feedback.start(id):
		outline.reset_clock()
		if is_instance_valid(feedback.target):_set_ink(feedback.target)
func end_editor_feedback():
	recovery_left=0.
	# Closing the actual editor releases the held-wand pulse as well.
	# No registration material may outlive that contact lease.
	wand_pulse.stop()
	if is_instance_valid(feedback):feedback.stop()
	_clear_ink();_clear_hud_ink()
func _process(dt:float):
	if wand_pulse.active() and (wand_pulse.model!=game.held_mesh or not game.wands.hack_wand_basic()):wand_pulse.stop()
	wand_pulse.step(dt)
	if is_instance_valid(outline):outline.step(dt)
	if hud_flash>0.:
		hud_flash-=dt
		if hud_flash<=0.:_clear_hud_ink()
	if game.hud.editor.visible and game.pockets.owns(game.hud.editor.id) and not game.pockets.food_editor_valid(game.hud.editor.id):game.hud.close_hack()
	if not lease.is_empty() and (not game.hud.editor.visible or game.hud.editor.id!=lease.id):lease.clear()
	if (not pending.is_empty() or not drag.is_empty()) and (game.get_tree().paused or game.modal() or (not pending.is_empty() and not _same(pending)) or (not drag.is_empty() and not _same(drag))):cancel()
	if not lease.is_empty() and bool(lease.get("self",false)) and not self_lease_valid():
		if game.hud.editor.visible and game.hud.editor.id==lease.id:game.hud.close_hack()
		lease.clear()
	if not lease.is_empty() and lease.has("ordinary_body") and not body_lease_valid(lease.body):
		if game.hud.editor.visible and game.hud.editor.id==lease.id:game.hud.close_hack()
		lease.clear()
	if not lease.is_empty() and (lease.id in ["LUNA","VITALS","MINIMAP","BACKPACK","PORTRAIT",CURSOR_ID,FRAME_ID] or String(lease.id).begins_with("ITEM_")) and not system_lease_valid(lease.id):
		if game.hud.editor.visible and game.hud.editor.id==lease.id:game.hud.close_hack()
		lease.clear()
	if not lease.is_empty() and lease.has("slot_tool") and not slot_lease_valid(lease.id):
		if game.hud.editor.visible and game.hud.editor.id==lease.id:game.hud.close_hack()
		lease.clear()
	if not lease.is_empty() and lease.id in ["GRAVITY_COMPASS","HOURGLASS"] and not utility_lease_valid(lease.id):
		if game.hud.editor.visible and game.hud.editor.id==lease.id:game.hud.close_hack()
		lease.clear()
	var had_feedback:bool=feedback.active()
	feedback.step(dt)
	if had_feedback and not feedback.active():_clear_hud_ink()
	if feedback.active():
		_set_ink(feedback.target)
		if _is_hud_hack_id(feedback.visual_id):
			game.hud._hud_contact_previews.assign([feedback.visual_id]);game.hud._hud_contact_phase=fposmod(game.hud._hud_contact_phase+dt/3.2,1.);game.hud.hud.queue_redraw()
		return
	if not drag.is_empty():
		if not _drag_still_valid():cancel()
		elif not creature_returning():_preview_drag(game.mouse_pos)
		return
	if not pending.is_empty():return
	if cursor_enabled() and controls():_set_ink(_pointed_body(game.mouse_pos))
	else:_clear_ink()

func _exit_tree():wand_pulse.stop()
