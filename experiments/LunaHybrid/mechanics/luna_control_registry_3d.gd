extends RefCounted
## Private native-body control foundation. Never installed by normal game.
## Canonical original is immutable; selection returns a preflight plan,
## not a camera-only possession or a mutation of world.player.
const Stage=preload("res://world/hybrid_stage.gd")
const ORIGINAL:="LUNA"
const INTERACT_REACH:=105.*Stage.UNIT
const SHARED_REACH:=180.*Stage.UNIT
var world:Node3D
var original:CharacterBody3D
var active_id:=ORIGINAL
var original_ai:=false
var original_source:="PLAYER"
var frame:Dictionary={}

func setup(owner:Node3D)->bool:
	if not is_instance_valid(owner) or not is_instance_valid(owner.player) or not is_instance_valid(owner.lake):return false
	world=owner;original=owner.canonical_luna
	if owner.player!=original or owner.body_state_for(original)==null:return false
	active_id=ORIGINAL;original_ai=false;original_source="PLAYER"
	return true

func body(id:String)->CharacterBody3D:
	if id==ORIGINAL:return original if is_instance_valid(original) else null
	var subject:Node3D=world.lake.clones.get(id) if is_instance_valid(world) else null
	if not is_instance_valid(subject) or subject.is_queued_for_deletion() or subject.entity_id!=id or subject.get_parent()!=world:return null
	return subject as CharacterBody3D

func identity(subject:CharacterBody3D)->String:
	if subject==original:return ORIGINAL
	if is_instance_valid(subject) and "entity_id" in subject and body(subject.entity_id)==subject:return subject.entity_id
	return ""

func state()->Dictionary:
	var rows:Dictionary={ORIGINAL:{"ai":original_ai,"source":original_source}}
	for id:String in world.lake.clones:
		var b:=body(id)
		if is_instance_valid(b):rows[id]={"ai":b.ai_enabled,"source":b.control_source}
	return {"schema":1,"active":active_id,"rows":rows}

static func valid_state(raw:Variant,known_ids:Array)->bool:
	if not raw is Dictionary or raw.size()!=3 or raw.get("schema")!=1 or not raw.get("rows") is Dictionary or not raw.get("active") is String or not raw.rows.has(raw.active) or not raw.rows.has(ORIGINAL):return false
	if raw.rows.size()!=known_ids.size() or not known_ids.all(func(id):return raw.rows.has(id)):return false
	for id in raw.rows:
		if not id is String:return false
		var row:Variant=raw.rows[id]
		if not row is Dictionary or row.size()!=2 or not row.get("ai") is bool or row.get("source") not in ["NONE","PLAYER"]:return false
	return true

func assign_clone(id:String,ai:bool,source:String)->bool:
	# Called only by isolated development tests until the normal editor
	# authorization and snapshot transaction can be migrated atomically.
	var b:=body(id)
	if id==ORIGINAL or not is_instance_valid(b) or source not in ["NONE","PLAYER"] or (ai and source=="PLAYER"):return false
	return b.configure_control(ai,source)

func _receives(row:Dictionary)->bool:return not bool(row.ai) and row.source=="PLAYER"

func _eligible(subject:CharacterBody3D)->bool:
	if not is_instance_valid(subject) or not subject.visible:return false
	if subject==original:return world.body_state_for(subject).health>0. and not world.player_outside
	return world.body_state_for(subject)!=null and world.body_state_for(subject).health>0. and not subject.portal_in_transit and not subject.in_stasis() and subject.action!="BIRTH"

# Read-only F6 selection preflight. The future owner-transfer transaction
# must prove tool drop, per-body bindings, portal/history and save before
# applying this plan. No setter for active_id exists in this foundation.
func selection_plan(target_id:String,together:bool,home:=false)->Dictionary:
	var from:=body(active_id);var target:=body(target_id)
	if not _eligible(from) or not _eligible(target):return {}
	var current:=state();var rows:Dictionary=current.rows
	if not home and target_id!=active_id:
		if not _receives(rows[target_id]) or (from.position.x>20.)!=(target.position.x>20.):return {}
		var gap:=Vector2(from.position.x-target.position.x,from.position.z-target.position.z).length()
		if gap>INTERACT_REACH or (together and gap>SHARED_REACH):return {}
	if home and (target_id!=ORIGINAL or together):return {}
	rows[target_id]={"ai":false,"source":"PLAYER"}
	if not together:
		for id in rows:
			if id!=target_id and _receives(rows[id]):
				rows[id]={"ai":id!=ORIGINAL,"source":"NONE"}
	return {"before":current.active,"after":target_id,"state":{"schema":1,"active":target_id,"rows":rows},"requires_wand_drop":target_id!=active_id and world.gameplay.inventory.carried("wand")}

func begin_tick():
	frame={}

func capture(axis:Vector2,jump:bool,sprint:bool):
	if not is_instance_valid(world) or world.player!=original or active_id!=ORIGINAL or not axis.is_finite():return
	if world.profile_staging or world.player_outside or world.gameplay.modal() or world.gameplay.camera_runtime.released_luna or world.gameplay.phantom_wand.active() or world.gameplay.time_forward.active():return
	frame={"axis":axis.limit_length(),"jump":jump,"sprint":sprint}

func frame_for(subject:CharacterBody3D)->Dictionary:
	var id:=identity(subject)
	if id.is_empty() or id==ORIGINAL or not subject.accepts_player_input():return {}
	# Explicit neutral input when global input is blocked, never stale drive.
	var out:=frame.duplicate()
	out["authorized"]=true
	return out
