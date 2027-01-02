extends RefCounted
## Canonical body-control extension, separate from the existing 26-field
## native clone profile. It never writes a RID, instance or current active
## alias into the canonical LUNA row.
const ORIGINAL:="LUNA"
const MAX_EPOCH:=2147483647
const CloneProfile=preload("res://mechanics/profile_clone_state_3d.gd")
const Registry=preload("res://mechanics/luna_control_registry_3d.gd")
static func _num(v:Variant)->bool:return (v is int or v is float) and is_finite(float(v))
static func _bound(v:Variant,a:float,b:float)->bool:return _num(v) and float(v)>=a and float(v)<=b
static func _integer(v:Variant,a:int,b:int)->bool:return _bound(v,a,b) and float(v)==floorf(float(v))
static func _address(at:Vector3)->String:return "DUPLICATION_LAKE" if at.x>20. else "MEADOWS"
static func _eq(a:Variant,b:Variant)->bool:return _num(a) and _num(b) and absf(float(a)-float(b))<.0001

static func capture(world:Node3D)->Dictionary:
	var registry:RefCounted=world.lake.control_foundation
	if registry==null or not registry.selection_enabled:return {}
	if registry.identity(world.player)!=registry.active_id or world.gameplay.portals.player_transit.active() or not world.gameplay.portals.other_routes.is_empty():return {}
	var controls:Dictionary=registry.state()
	var rows:Dictionary={}
	for id:String in controls.rows:
		var body:CharacterBody3D=registry.body(id)
		var state:RefCounted=world.body_state_for(body)
		if state==null or not state.owns(body) or state.passive_portal_in_transit:return {}
		var membership:Dictionary=controls.rows[id]
		rows[id]={"ai":membership.ai,"source":membership.source,"health":state.health,"max_health":state.max_health,"sprint":state.sprint,"air":state.air,"epoch":state.body_history_epoch,"region":_address(body.global_position)}
	return {"schema":1,"active":registry.active_id,"rows":rows}

static func valid(data:Variant,player:Dictionary,clone_state:Dictionary,active_region:String)->bool:
	if not data is Dictionary or data.size()!=3 or data.get("schema")!=1 or not data.get("active") is String or not data.get("rows") is Dictionary:return false
	if not clone_state.get("rows") is Dictionary or not data.rows.has(ORIGINAL) or data.rows.size()!=clone_state.rows.size()+1 or not data.rows.has(data.active):return false
	for id in data.rows:
		if not id is String or id!=ORIGINAL and not clone_state.rows.has(id):return false
		var row:Variant=data.rows[id]
		if not row is Dictionary or row.size()!=8 or not row.has_all(["ai","source","health","max_health","sprint","air","epoch","region"]):return false
		if not row.ai is bool or row.source not in ["NONE","PLAYER"] or not _integer(row.max_health,1,200) or not _bound(row.health,0.,float(row.max_health)) or not _bound(row.sprint,0.,1.) or not _bound(row.air,0.,1.) or not _integer(row.epoch,0,MAX_EPOCH) or row.region not in ["MEADOWS","DUPLICATION_LAKE"]:return false
		if id==ORIGINAL:
			var at:=CloneProfile.vec(player.get("position"))
			if not at.is_finite() or row.region!=_address(at) or not _eq(row.health,player.get("health")) or not _eq(row.max_health,player.get("max_health",100.)) or not _eq(row.sprint,player.get("sprint")) or not _eq(row.air,player.get("air")):return false
		else:
			if not clone_state.rows[id] is Dictionary:return false
			var native:Dictionary=clone_state.rows[id]
			if row.ai!=native.get("ai") or row.epoch!=native.get("epoch") or row.region!=native.get("region"):return false
	for id:String in data.rows:
		var member:Dictionary=data.rows[id]
		if (id==data.active or member.source=="PLAYER" and not member.ai) and float(member.health)<=0.:return false
	return data.rows[data.active].region==active_region

static func legacy(player:Dictionary,clone_state:Dictionary)->Dictionary:
	var at:=CloneProfile.vec(player.get("position"))
	if not at.is_finite() or not clone_state.get("rows") is Dictionary:return {}
	var rows:Dictionary={ORIGINAL:{"ai":false,"source":"PLAYER","health":player.get("health",100.),"max_health":player.get("max_health",100.),"sprint":player.get("sprint",0.),"air":player.get("air",0.),"epoch":0,"region":_address(at)}}
	for id:String in clone_state.rows:
		var r:Dictionary=clone_state.rows[id]
		rows[id]={"ai":r.ai,"source":"NONE","health":100.,"max_health":100.,"sprint":0.,"air":0.,"epoch":r.epoch,"region":r.region}
	return {"schema":1,"active":ORIGINAL,"rows":rows}

# Preflight the actual already-materialized identities. This is intended
# for a world restore transaction only, after the independent body
# roster/geometry validation; it neither creates nor moves a subject.
static func prepare(world:Node3D,state:Dictionary)->Dictionary:
	var registry:RefCounted=world.lake.control_foundation
	if registry==null or not Registry.valid_state({"schema":1,"active":state.get("active"),"rows":_members(state)},[ORIGINAL]+world.lake.clones.keys()):return {}
	var actual:Dictionary={}
	for id:String in state.rows:
		var body:CharacterBody3D=registry.body(id)
		var record:RefCounted=world.body_state_for(body)
		if record==null or not record.owns(body) or record.passive_portal_in_transit:return {}
		actual[id]=body
	return {"state":state.duplicate(true),"bodies":actual}
static func _members(state:Dictionary)->Dictionary:
	var rows:Dictionary={}
	if not state.get("rows") is Dictionary:return rows
	for id in state.rows:
		var row:Variant=state.rows[id]
		if not row is Dictionary:return {}
		rows[id]={"ai":row.get("ai"),"source":row.get("source")}
	return rows

# No body aliases are swapped for observation. The witness stores actual
# in-process identity independently of the portable row and is never exported.
static func witness(world:Node3D)->Array:
	var state:=capture(world)
	if state.is_empty():return []
	var registry:RefCounted=world.lake.control_foundation
	var receipt:Dictionary={}
	for id:String in state.rows:
		var b:CharacterBody3D=registry.body(id)
		receipt[id]=str(b.get_instance_id())
	return [receipt,_fingerprint(state)]
static func _normal(v:Variant)->Variant:
	if v is float or v is int:return "@"+str(roundi(float(v)*1.e7)) if absf(float(v))<1.e9 else "@large:"+String.num(float(v),6)
	if v is Array:
		var out:Array=[]
		for item in v:out.append(_normal(item))
		return out
	if v is Dictionary:
		var out:Dictionary={}
		for key in v:out[str(key)]=_normal(v[key])
		return out
	return v
static func _fingerprint(state:Dictionary)->String:return JSON.stringify(_normal(state),"",true,true).sha256_text()
static func verifies(state:Variant,mark:Variant,original:CharacterBody3D,instances:Dictionary)->bool:
	if not state is Dictionary or not mark is Array or mark.size()!=2 or not mark[0] is Dictionary or mark[1]!=_fingerprint(state):return false
	var receipt:Dictionary=instances.duplicate(true);receipt[ORIGINAL]=str(original.get_instance_id())
	return JSON.stringify(receipt,"",true,true)==JSON.stringify(mark[0],"",true,true)

# Disk imports use a fresh isolated staging game; no live profile can turn
# on experimental body control. The caller has already checked native clone
# geometry, the exact roster and canonical player state in the core.
static func install_staged(world:Node3D,state:Dictionary)->bool:
	var game:Node=world.gameplay
	if not game.get_meta(&"profile_import_staging",false) or not game.get_meta(&"private_luna_control_import",false) or world.lake.control_foundation!=null:return false
	var registry:=Registry.new()
	if not registry.setup(world):return false
	world.lake.control_foundation=registry;registry.selection_enabled=true
	var plan:=prepare(world,state)
	if plan.is_empty():return false
	return install_members(world,plan)
# Restore only after every target native body is allocated and validated.
# Physical poses belong to the separate canonical core and clone rows.
static func install_members(world:Node3D,plan:Dictionary,verify_capture:=true)->bool:
	var registry:RefCounted=world.lake.control_foundation
	if registry==null or plan.is_empty():return false
	var state:Dictionary=plan.state
	for id:String in state.rows:
		var b:CharacterBody3D=plan.bodies[id]
		var local_state:RefCounted=world.body_state_for(b)
		var row:Dictionary=state.rows[id]
		if registry.body(id)!=b or local_state==null:return false
		local_state.health=float(row.health);local_state.max_health=float(row.max_health)
		local_state.sprint=float(row.sprint);local_state.air=float(row.air);local_state.body_history_epoch=int(row.epoch)
		if id==ORIGINAL:
			registry.original_ai=row.ai;registry.original_source=row.source
		else:
			# Exact already-restored clone action, momentum and age must
			# not be reset by the interactive authorization transition.
			b.ai_enabled=row.ai;b.control_source=row.source
	var game:Node=world.gameplay
	var target:CharacterBody3D=plan.bodies[state.active]
	if world.player!=target:
		game._retire_held();game.held_name=""
		if not world.rebind_private_control(target):return false
		registry.active_id=state.active
		game.self_hack.rebind_native()
		game.eyes.release(true)
		game.camera_runtime.return_to_luna()
		game._ensure_held()
	game.alchemy.configure_clock()
	game.hud.set_status([game.health,game.mana,game.stamina],[game.max_health,100.,100.])
	return registry.active_id==state.active and world.player==target and (not verify_capture or _fingerprint(capture(world))==_fingerprint(state))
