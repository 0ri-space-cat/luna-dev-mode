extends RefCounted
## One finite shared stock of identity-bearing canonical module instances.
## EntityRecord owns the installed set; the scanner moves that exact token.
## No form, UI card, remote spawn or lake copy implicitly creates a module.
const ProfileDeath=preload("res://mechanics/profile_module_death_3d.gd")
const CatalogHistory=preload("res://mechanics/temporal_catalog_3d.gd")
const Components=preload("res://scripts/core/component_registry.gd")
const Fox=preload("res://mechanics/fox_body.gd")
const Custody=preload("res://mechanics/finite_module_custody_3d.gd")
const NINE_LIVES:="NINE_LIVES"
const REGENERATION:="REGENERATION"
const REGEN_TOKEN:="MEADOWS_AXOLOTL_REGENERATION"
const SLOTS:=4
const INTERVAL:=2.0
var game:Node
var _stock:Dictionary={}
var _stamp_slot:Dictionary={}
var _seeded:=false
# Trusted authored manifest; never assigned from a portable snapshot.
var _manifest:Dictionary={}
var phases:Dictionary={}
# Process-local custody receipt. Only genuine seed/Scanner/Catalog/Stamp or
# validated profile staging and immutable rollback may refresh it.
var history_receipt:Array=[]
# At most one canonical token can be destroyed; retain only its actual
# deleted Catalog body for the bounded in-process rewind lifetime.
const DEATH_RETENTION:=75.
var catalog_death:Dictionary={}
# Disk reload proves logical destruction but has no retained native body.
var portable_death:Dictionary={}
func setup(owner:Node):game=owner
static func supports(id:String)->bool:return id in [REGENERATION,NINE_LIVES]
func stock()->Dictionary:return _stock.duplicate(true)
func stamp_slot()->Dictionary:return _stamp_slot.duplicate(true)
func instances(body:Node)->Dictionary:
	return body.record.get_component("ABILITY_SET").get("instances",{}) if is_instance_valid(body) and body is Fox else {}
func _body_valid(body:Node)->bool:
	return is_instance_valid(body) and body is Fox and not body.is_queued_for_deletion() and game.foxes.get(body.entity_id)==body
func _count(token:String)->int:
	var n:=(1 if _stock.has(token) else 0)+(1 if _stamp_slot.has(token) else 0)
	for b in game.foxes.values():
		if _body_valid(b) and instances(b).has(token):n+=1
	return n
func seed_authored_axolotl(body:Node)->bool:
	if _seeded or not _body_valid(body) or body.species!="axolotl" or _count(REGEN_TOKEN)!=0:return false
	var set:Dictionary=body.record.get_component("ABILITY_SET")
	var modules:Dictionary=set.get("instances",{})
	modules[REGEN_TOKEN]={"ability_id":REGENERATION,"enabled":true,"protected":false};set["instances"]=modules
	if not body.record.set_component("ABILITY_SET",set):return false
	_manifest[REGEN_TOKEN]={"donor":body.entity_id,"module":modules[REGEN_TOKEN].duplicate(true)}
	_seeded=true;_note_history(false);return true
func seed_authored_cat(body:Node)->bool:
	# Only the fixed startup roster may expand the manifest, before play.
	if not game.profile_authored_fauna.is_empty() or not _body_valid(body) or body.species!="cat":return false
	var token:String="NINE_LIVES_"+body.entity_id
	if _manifest.has(token):return false
	var expanded:=_manifest.duplicate(true)
	expanded[token]={"donor":body.entity_id,"module":{"ability_id":NINE_LIVES,"enabled":true,"protected":false}}
	var plan:=Custody.plan_expand_manifest(_manifest,expanded,_custody_state(),[body.entity_id])
	if plan.is_empty():return false
	var set:Dictionary=body.record.get_component("ABILITY_SET")
	set["instances"]=plan.state.hosts[body.entity_id]
	if not body.record.set_component("ABILITY_SET",set):return false
	_manifest=expanded
	_note_history(false)
	return true

func protected_by_nine_lives(body:Node)->bool:
	if not _body_valid(body):return false
	var modules:=instances(body)
	for token:String in modules:
		if modules[token].ability_id==NINE_LIVES and _available(token,modules[token]) and _count(token)==1 and _nine_receipt.get(token)==body.get_instance_id():return true
	return false

func valid_history_partition(stock_value:Dictionary,assignments:Dictionary,dead:bool)->bool:
	var hosts:Dictionary={}
	for id:String in assignments:hosts[id]=assignments[id].get("ABILITY_SET",{}).get("instances",{})
	var destroyed:Dictionary={}
	if dead:destroyed[REGEN_TOKEN]=_manifest[REGEN_TOKEN].module
	return not Custody.partition(_manifest,stock_value,{},hosts,destroyed).is_empty()

func _custody_state()->Dictionary:
	var hosts:Dictionary={}
	for id:String in game.foxes:
		var b:Node=game.foxes[id]
		if not _body_valid(b):return {}
		hosts[id]=instances(b)
	var destroyed:Dictionary={}
	# This slice still has a single legacy death certificate. Only the
	# already verified native/portable tombstone is allowed in the partition.
	if _count(REGEN_TOKEN)==0 and not _manifest.is_empty():
		if _legacy_history_owner().is_empty():return {}
		destroyed[REGEN_TOKEN]=_manifest[REGEN_TOKEN].module.duplicate(true)
	return {"stock":stock(),"stamp":stamp_slot(),"hosts":hosts,"destroyed":destroyed}
func _custody_plan(token:String,source:String,dest:String)->Dictionary:
	return Custody.plan_move(_manifest,_custody_state(),token,source,dest)
func _available(token:String,module:Dictionary)->bool:return Custody.known(_manifest,token,module) and not module.is_empty() and bool(module.get("enabled",false)) and not bool(module.get("protected",true)) and supports(str(module.get("ability_id","")))
func compatible(body:Node,id:String)->bool:
	return supports(id) and _body_valid(body) and not body.stored and not body.portal_pending() and bool(body.get_parameter("alive"))
func accepts(body:Node,id:String)->bool:
	if not compatible(body,id):return false
	if is_instance_valid(game.stamp_runtime) and game.stamp_runtime.temp_active(body.entity_id,id):return false
	var set:Dictionary=body.record.get_component("ABILITY_SET")
	var available:Array=set.get("ids",[])
	var installed:Dictionary=set.get("instances",{})
	if available.size()+installed.size()>=SLOTS or available.has(id):return false
	for module:Dictionary in installed.values():
		if module.get("ability_id")==id:return false
	return true
func can_extract(body:Node,token:String)->bool:
	return _body_valid(body) and not body.nine_lives.recovering() and not body.stored and not body.portal_pending() and _stock.size()<Components.MAX_BANK_INSTANCES and _count(token)==1 and _available(token,instances(body).get(token,{})) and not _custody_plan(token,body.entity_id,Custody.BANK).is_empty()
func can_embed(body:Node,token:String)->bool:
	var module:Dictionary=_stock.get(token,{})
	return _available(token,module) and _count(token)==1 and accepts(body,str(module.get("ability_id",""))) and not _custody_plan(token,Custody.BANK,body.entity_id).is_empty()
func move_instance(body:Node,token:String,extracting:bool)->bool:
	# Only the active Scanner session may commit a permanent transfer. The
	# UI's earlier offer is not an authority receipt: recheck the actual body.
	if not is_instance_valid(game.scanner) or not game.scanner.can_transfer(body):return false
	if not (can_extract(body,token) if extracting else can_embed(body,token)):return false
	var set:Dictionary=body.record.get_component("ABILITY_SET")
	var installed:Dictionary=set.get("instances",{})
	var next_stock:Dictionary=_stock.duplicate(true)
	var source:Dictionary=installed if extracting else next_stock
	var dest:Dictionary=next_stock if extracting else installed
	var module:Dictionary=source[token];source.erase(token);dest[token]=module
	set["instances"]=installed
	# Validate both halves before the single committed record mutation.
	if not Components.validate("ABILITY_SET",set).ok or not Components.validate("ABILITY_BANK",{"instances":next_stock}).ok:return false
	if not body.record.set_component("ABILITY_SET",set):return false
	_stock=next_stock
	if module.ability_id==REGENERATION:phases.erase(body.entity_id)
	if extracting and module.ability_id==NINE_LIVES and body.species=="cat":body.nine_lives.scare(body)
	_note_history()
	return true
func catalog_selection(tokens:Array)->Dictionary:
	# A selection is exclusive, finite and cannot repeat an ability type.
	var chosen:Dictionary={};var types:Dictionary={}
	if tokens.size()>SLOTS:return {}
	for token in tokens:
		if not token is String or chosen.has(token):return {}
		var m:Dictionary=_stock.get(token,{})
		if not _available(token,m) or _count(token)!=1 or types.has(m.ability_id):return {}
		chosen[token]=m;types[m.ability_id]=true
	return chosen.duplicate(true)
func catalog_install(body:Node,selected:Dictionary)->bool:
	if not is_instance_valid(game.catalog) or not game.catalog.install_authorized(body,selected):return false
	var tokens:Array=selected.keys()
	if catalog_selection(tokens)!=selected or not _body_valid(body):return false
	if selected.is_empty():return true
	if Custody.plan_catalog_install(_manifest,_custody_state(),tokens,body.entity_id).is_empty():return false
	var set:Dictionary=body.record.get_component("ABILITY_SET")
	var installed:Dictionary=set.get("instances",{})
	var next_stock:Dictionary=_stock.duplicate(true)
	for token:String in selected:
		var m:Dictionary=selected[token]
		if not accepts(body,m.ability_id):return false
		installed[token]=m;next_stock.erase(token)
	set["instances"]=installed
	if not Components.validate("ABILITY_SET",set).ok or not Components.validate("ABILITY_BANK",{"instances":next_stock}).ok:return false
	if not body.record.set_component("ABILITY_SET",set):return false
	_stock=next_stock;_note_history();return true
func can_reserve_stamp(token:String)->bool:
	return token==REGEN_TOKEN and _stamp_slot.is_empty() and _count(token)==1 and _available(token,_stock.get(token,{})) and not _custody_plan(token,Custody.BANK,Custody.STAMP).is_empty()
func stamp_transfer(token:String,loading:bool)->bool:
	if not is_instance_valid(game.stamp_runtime) or not game.stamp_runtime.can_transfer():return false
	if loading:
		if not can_reserve_stamp(token):return false
	else:
		if not game.stamp_runtime.marks.is_empty() or not _stamp_slot.has(token) or _count(token)!=1 or _stock.size()>=Components.MAX_BANK_INSTANCES or _custody_plan(token,Custody.STAMP,Custody.BANK).is_empty():return false
	var stock_next:=_stock.duplicate(true);var slot_next:=_stamp_slot.duplicate(true)
	var source:Dictionary=stock_next if loading else slot_next;var dest:Dictionary=slot_next if loading else stock_next
	dest[token]=source[token];source.erase(token)
	if not Components.validate("ABILITY_BANK",{"instances":stock_next}).ok or not Components.validate("STAMP_SLOT",{"instances":slot_next}).ok:return false
	_stock=stock_next;_stamp_slot=slot_next;_note_history();return true
func has_permanent(body:Node,id:String)->bool:
	return _body_valid(body) and (body.record.has_enabled_ability_instance(id) or body.record.lists_ability(id))
func _has_regen(body:Node)->bool:
	return has_permanent(body,REGENERATION) or (is_instance_valid(game.stamp_runtime) and game.stamp_runtime.temp_active(body.entity_id,REGENERATION))
func tick(elapsed:float,luna_elapsed:=0.):
	_prune_catalog_death()
	# F6 canonical 1 HP per 2 simulation seconds, no precharged heals, no
	# resurrection. Stored/stasis/portal bodies preserve phase without ticking.
	for id in phases.keys():
		if id!="LUNA" and not _body_valid(game.foxes.get(id)):phases.erase(id)
	for body in game.foxes.values():
		if not _body_valid(body):continue
		var id:String=body.entity_id
		var cap:int=int(body.get_parameter("max_health"))
		if not _has_regen(body) or not bool(body.get_parameter("alive")) or body.hp<=0 or body.hp>=cap:
			phases.erase(id);continue
		if elapsed<=0. or body.stored or body.portal_pending() or body.in_stasis():continue
		var local_elapsed:float=elapsed*(game.alchemy.local_scale(body) if is_instance_valid(game.alchemy) else 1.)
		var progress:=float(phases.get(id,0.))+local_elapsed
		var missing:int=cap-body.hp
		var healed:=mini(missing,floori((progress+.000001)/INTERVAL))
		if healed>0:
			body.hp+=healed;body.record.set_parameter("health",body.hp)
			progress=maxf(0.,progress-healed*INTERVAL)
		if healed>=missing or progress<=0.:phases.erase(id)
		else:phases[id]=progress

	# Hero REGENERATION can only come from the temporary physical Stamp;
	# never a permanent entity module or free innate ability.
	if not is_instance_valid(game.stamp_runtime) or not game.stamp_runtime.temp_active("LUNA",REGENERATION) or game.health<=0. or game.health>=game.max_health:
		phases.erase("LUNA");return
	if luna_elapsed<=0. or game.portals.player_transit.active():return
	var progress:=float(phases.get("LUNA",0.))+luna_elapsed
	var healed:=floori((progress+.000001)/INTERVAL)
	if healed>0:game.health=minf(game.max_health,game.health+healed);progress=maxf(0.,progress-healed*INTERVAL)
	if game.health>=game.max_health or progress<=0.:phases.erase("LUNA")
	else:phases["LUNA"]=progress

# Disk-only restoration in an independent staged world. Validate the entire
# authored partition before any physical record is changed. The current
# portable death certificate/Stamp lease formats remain legacy AXO only
# until their respective migrations land.
func cat_tokens()->Array:
	var tokens:=_manifest.keys()
	tokens.erase(REGEN_TOKEN)
	return tokens

func profile_plan(raw:Dictionary,fresh:Dictionary)->Dictionary:
	if not game.get_meta(&"profile_import_staging",false) or not _seeded or history_owner().is_empty() or not _stamp_slot.is_empty():return {}
	if not raw.get("module_stock") is Dictionary or not raw.get("module_phases") is Dictionary:return {}
	var source_stock:Dictionary=raw.module_stock
	# Legacy cat saves predate this feature. Only migrate the disposable
	# staging copy, never grant new tokens to generated or printed cats.
	for token:String in cat_tokens():
		var donor:String=_manifest[token].donor
		if not raw.fauna.has(donor) and raw.get("deleted_authored",{}).has(donor):
			var old_body:RigidBody3D=game.foxes.get(donor)
			if not _body_valid(old_body) or not old_body.record.set_components({}):return {}
			if not raw.has("profile_nine_lives") or raw.profile_nine_lives==[]:
				_manifest.erase(token)
			continue
		if raw.has("profile_nine_lives"):continue
		var row:Variant=raw.fauna.get(donor)
		if not row is Dictionary or not row.get("components") is Dictionary or row.get("species")!="cat":return {}
		var old_set:Variant=row.components.get("ABILITY_SET",{"ids":[],"instances":{}})
		if not old_set is Dictionary or not old_set.get("instances") is Dictionary or old_set.instances.has(token):return {}
		old_set.instances[token]=_manifest[token].module.duplicate(true)
		row.components["ABILITY_SET"]=old_set
	if raw.has("profile_nine_lives") and raw.profile_nine_lives!=cat_tokens():return {}
	raw.erase("profile_nine_lives")
	var stamp:Dictionary=raw.get("profile_stamp",{"slot":{},"marks":{}})
	if not stamp.get("slot") is Dictionary or not stamp.get("marks") is Dictionary:return {}
	var proposed:Dictionary={};var generated:Dictionary={};var hosts:Dictionary={}
	for id:String in raw.fauna:
		var state:Dictionary=raw.fauna[id]
		if not state.get("components") is Dictionary:return {}
		var existing:bool=fresh.fauna.has(id)
		var baseline:Dictionary={}
		if existing:
			var b:RigidBody3D=game.foxes.get(id)
			if not _body_valid(b):return {}
			baseline=b.record.get_components()
		var desired:Dictionary=state.components.duplicate(true)
		var wanted:Variant=desired.get("ABILITY_SET",null)
		var had_set:=baseline.has("ABILITY_SET")
		desired.erase("ABILITY_SET");baseline.erase("ABILITY_SET")
		if desired!=baseline:return {}
		if wanted==null:
			if had_set or state.components.has("ABILITY_SET"):return {}
			hosts[id]={}
		else:
			if not wanted is Dictionary or wanted.size()!=2 or wanted.get("ids")!=[] or not wanted.get("instances") is Dictionary:return {}
			var modules:Dictionary=wanted.instances
			hosts[id]=modules
			if not Components.validate("ABILITY_SET",wanted).ok:return {}
		if not Components.validate_collection(state.components):return {}
		if existing:proposed[id]=state.components.duplicate(true)
		else:generated[id]=state.components.duplicate(true)
	var death:Dictionary={};var destroyed:Dictionary={}
	if raw.has("profile_module_death"):
		if not ProfileDeath.valid(raw,raw.profile_module_death):return {}
		death=raw.profile_module_death.duplicate(true)
		if fresh.fauna.has(death.carrier) or int(death.print_serial)<=int(fresh.serial):return {}
		destroyed[REGEN_TOKEN]=_manifest[REGEN_TOKEN].module.duplicate(true)
	var owners:=Custody.partition(_manifest,source_stock,stamp.slot,hosts,destroyed)
	if owners.is_empty():return {}
	var holder:String=owners.get(REGEN_TOKEN,"")
	if holder in [Custody.BANK,Custody.STAMP,Custody.DESTROYED]:holder=""
	for id in raw.module_phases:
		var phase:Variant=raw.module_phases[id]
		if (id!=holder and not stamp.marks.has(id)) or not (phase is int or phase is float) or not is_finite(float(phase)) or float(phase)<=0. or float(phase)>=INTERVAL:return {}
		if id=="LUNA":
			if not stamp.marks.has(id) or not (raw.player.get("health") is int or raw.player.get("health") is float) or not (raw.player.get("max_health",100.) is int or raw.player.get("max_health",100.) is float) or float(raw.player.health)<=0. or float(raw.player.health)>=float(raw.player.get("max_health",100.)):return {}
		else:
			if not raw.fauna.has(id):return {}
			var state:Dictionary=raw.fauna[id]
			if not state.get("parameters") is Dictionary or state.parameters.get("alive")!=true or not (state.get("hp") is int or state.get("hp") is float) or not (state.parameters.get("max_health") is float or state.parameters.get("max_health") is int) or float(state.hp)<=0. or float(state.hp)>=float(state.parameters.max_health):return {}
	var reserve:=source_stock.duplicate(true);var staged:=owners.duplicate(true)
	for token:String in owners:
		if generated.has(owners[token]):
			reserve[token]=_manifest[token].module.duplicate(true);staged[token]=Custody.BANK
	return {"existing":proposed,"generated":generated,"stock":source_stock.duplicate(true),"phases":raw.module_phases.duplicate(true),"holder":holder,"stamp":stamp.slot.duplicate(true),"reserve":reserve,"death":death,"destroyed":destroyed,"owners":owners,"staged":staged}

# Normalize only the disposable core plan. The actual saved file still
# carries the complete token and phase; the finite token waits in the
# validated stage bank until the genuine generated body is allocated.
func normalize_profile_creation(raw:Dictionary,plan:Dictionary):
	for id:String in plan.generated:
		raw.fauna[id].components={};raw.module_phases.erase(id)
	raw.module_stock=plan.reserve.duplicate(true)
	raw.erase("profile_module_death")
func _staged_partition(plan:Dictionary)->Dictionary:
	var hosts:Dictionary={}
	for id:String in game.foxes:
		var b:Node=game.foxes[id]
		if not _body_valid(b):return {}
		hosts[id]=instances(b)
	return Custody.partition(_manifest,_stock,_stamp_slot,hosts,plan.destroyed)
func prepare_profile_staging(plan:Dictionary)->bool:
	if not game.get_meta(&"profile_import_staging",false):return false
	for id:String in plan.existing:
		if not game.foxes[id].record.set_components(plan.existing[id]):return false
	_stock=plan.reserve.duplicate(true);_stamp_slot=plan.stamp.duplicate(true)
	return _staged_partition(plan)==plan.staged
func finish_profile_staging(plan:Dictionary)->bool:
	if not game.get_meta(&"profile_import_staging",false) or _staged_partition(plan)!=plan.staged or _stock!=plan.reserve or _stamp_slot!=plan.stamp:return false
	for id:String in plan.generated:
		var b:RigidBody3D=game.foxes.get(id)
		if not _body_valid(b) or not b.record.get_components().is_empty():return false
	for id:String in plan.generated:
		if not game.foxes[id].record.set_components(plan.generated[id]):return false
	_stock=plan.stock.duplicate(true);phases=plan.phases.duplicate(true)
	history_receipt=[];portable_death=plan.death.duplicate(true)
	_nine_receipt=_nine_owners()
	if portable_death.is_empty():_note_history(false)
	else:history_receipt=[int(portable_death.destruction_revision),"DESTROYED",["PORTABLE",portable_death.duplicate(true)]]
	return _staged_partition(plan)==plan.owners


# The canonical token is logical, not a second RigidBody. Its only physical
# owner, if any, must be the same actual body, RID, model and collider.
var _nine_receipt:Dictionary={}
func _nine_owners()->Dictionary:
	var result:Dictionary={}
	for token:String in _manifest:
		if token==REGEN_TOKEN:continue
		if _stock.has(token):result[token]=get_instance_id()
		for b in game.foxes.values():
			if instances(b).has(token):result[token]=b.get_instance_id()
	return result

func history_owner()->Array:
	if _nine_owners()!=_nine_receipt:return []
	# Keep the existing immutable AXO witness wire shape until the full
	# multi-token history and save migration land. The common partition is
	# additionally checked at every capture; no arbitrary foreign token.
	var state:=_custody_state()
	if state.is_empty():return []
	var partition:=Custody.partition(_manifest,state.stock,state.stamp,state.hosts,state.destroyed)
	if partition.is_empty():return []
	var legacy:=_legacy_history_owner()
	return legacy if not legacy.is_empty() and partition.get(REGEN_TOKEN)==legacy[0] else []
func _legacy_history_owner()->Array:
	if not _seeded:return []
	var count:=_count(REGEN_TOKEN)
	if count==0:
		if not portable_death.is_empty():
			if not catalog_death.is_empty() or _stock.has(REGEN_TOKEN) or not _stamp_slot.is_empty() or history_receipt.size()!=3 or history_receipt[0]!=int(portable_death.destruction_revision) or history_receipt[1]!="DESTROYED" or history_receipt[2]!=["PORTABLE",portable_death]:return []
			return ["DESTROYED",["PORTABLE",portable_death.duplicate(true)]]
		return ["DESTROYED",catalog_death.descriptor.duplicate(true)] if _death_valid(false) else []
	if count!=1:return []
	var canonical:Dictionary={REGEN_TOKEN:{"ability_id":REGENERATION,"enabled":true,"protected":false}}
	if _stock.has(REGEN_TOKEN):
		return ["BANK",[str(get_instance_id())]] if _stock[REGEN_TOKEN]==canonical[REGEN_TOKEN] and _stamp_slot.is_empty() else []
	if not _stamp_slot.is_empty():return ["STAMP",[str(get_instance_id())]] if _stamp_slot==canonical else []
	for id:String in game.foxes:
		var b:RigidBody3D=game.foxes[id]
		if not _body_valid(b) or not instances(b).has(REGEN_TOKEN):continue
		if instances(b)[REGEN_TOKEN]!=canonical[REGEN_TOKEN] or not is_instance_valid(b.model) or not is_instance_valid(b.collider) or b.model.get_parent()!=b or b.collider.get_parent()!=b or b.get_parent()!=game or b.model.is_queued_for_deletion() or b.collider.is_queued_for_deletion():return []
		return [id,[str(b.get_instance_id()),str(b.get_rid().get_id()),str(b.model.get_instance_id()),str(b.collider.get_instance_id())]]
	return []
func _note_history(advance:=true):
	_nine_receipt=_nine_owners()
	var owner:=history_owner()
	var revision:int=int(history_receipt[0])+1 if advance and history_receipt.size()==3 else 0
	history_receipt=[revision,owner[0],owner[1]] if not owner.is_empty() else []
func temporal_install(plan:Dictionary):
	# A validated plan is synchronous. Release the single real live token
	# before assigning the sampled custody; no observer or healing tick runs
	# between these record/stock assignments.
	_stock.clear()
	for id:String in plan.assignments:
		var b:RigidBody3D=game.foxes[id]
		var current:Dictionary=b.record.get_components()
		if current.has("ABILITY_SET"):
			var set:Dictionary=current.ABILITY_SET
			var installed:Dictionary=set.get("instances",{})
			if not installed.is_empty():
				installed.clear();set.instances=installed;current.ABILITY_SET=set
				b.record.set_components(current)
	for id:String in plan.assignments:
		var b:RigidBody3D=game.foxes[id]
		b.record.set_components(plan.assignments[id])
	_stock=plan.stock.duplicate(true);phases=plan.phases.duplicate(true);history_receipt=plan.receipt.duplicate(true)
	_nine_receipt=_nine_owners()
	# The validated immutable JSON receipt names the same native destruction;
	# retain the process-local descriptor, not JSON-decoded numeric types.
	if history_receipt[1]=="DESTROYED":
		var descriptor:Array=["PORTABLE",portable_death.duplicate(true)] if not portable_death.is_empty() else catalog_death.descriptor.duplicate(true)
		history_receipt=[int(history_receipt[0]),"DESTROYED",descriptor]


# Actual editor Delete retains the native object only as an invisible,
# collisionless, unregistered lifetime witness. Its token is destroyed
# in live gameplay (no bank refund and no active regeneration).
func retain_catalog_death(b:RigidBody3D)->bool:
	if not catalog_death.is_empty() or not _body_valid(b) or b.stored or b.held or b.hand_carried or b.mounted or b.portal_pending() or not b.visible or b.freeze or b.collision_layer!=4 or not game.direct_hack.authority() or not game.ordinary_hack_reachable(b):return false
	var canonical:Dictionary={REGEN_TOKEN:{"ability_id":REGENERATION,"enabled":true,"protected":false}}
	if b.record.get_components()!={"ABILITY_SET":{"ids":[],"instances":canonical}} or _count(REGEN_TOKEN)!=1 or _stock.has(REGEN_TOKEN) or not _stamp_slot.is_empty():return false
	var owner:=history_owner()
	var mark:=CatalogHistory.mark(game,b)
	if owner.is_empty() or owner[0]!=b.entity_id or history_receipt.size()!=3 or history_receipt[1]!=owner[0] or history_receipt[2]!=owner[1] or mark.is_empty() or not CatalogHistory._valid_birth(b.entity_id,mark,1,game.serial):return false
	var stamp:float=game.world_clock.world_seconds
	var descriptor:Array=[b.entity_id,owner[1].duplicate(true),mark.duplicate(true),stamp]
	var old_receipt:=history_receipt.duplicate(true);var process:int=b.process_mode
	var set:Dictionary=b.record.get_component("ABILITY_SET");set.instances={}
	if not b.record.set_component("ABILITY_SET",set):return false
	b.process_mode=Node.PROCESS_MODE_DISABLED;b.freeze=true;b.collision_layer=0;b.collision_mask=0;b.hide()
	b.linear_velocity=Vector3.ZERO;b.angular_velocity=Vector3.ZERO;b._world_restore_pending.clear()
	game.foxes.erase(b.entity_id);phases.erase(b.entity_id)
	catalog_death={"descriptor":descriptor,"body":b,"owner":old_receipt,"process":process,"expired":false}
	history_receipt=[int(old_receipt[0])+1,"DESTROYED",descriptor.duplicate(true)]
	return true
func _death_valid(require_body:=true)->bool:
	if catalog_death.is_empty() or not catalog_death.get("descriptor") is Array or catalog_death.descriptor.size()!=4 or _stock.has(REGEN_TOKEN) or not _stamp_slot.is_empty() or _count(REGEN_TOKEN)!=0:return false
	var d:Array=catalog_death.descriptor
	if not d[0] is String or not d[1] is Array or d[1].size()!=4 or not d[2] is Array or d[2].size()!=2 or not d[2][0] is Array or d[2][0].size()!=5 or not d[2][1] is Array or d[2][1].size()!=4 or not (d[3] is int or d[3] is float) or not is_finite(float(d[3])) or d[3]<0.:return false
	var id:String=d[0];var owner:Variant=catalog_death.get("owner",[])
	if not owner is Array or owner.size()!=3 or not (owner[0] is int or owner[0] is float) or not is_finite(float(owner[0])) or owner[0]<0 or float(owner[0])!=floorf(float(owner[0])) or owner[1]!=id or owner[2]!=d[1] or not CatalogHistory._valid_birth(id,d[2],1,game.serial):return false
	if game.foxes.has(id) or history_receipt.size()!=3 or history_receipt[0]!=int(owner[0])+1 or history_receipt[1]!="DESTROYED" or history_receipt[2]!=d:return false
	if catalog_death.expired:return not require_body and not is_instance_valid(catalog_death.body)
	var b:RigidBody3D=catalog_death.body
	if not is_instance_valid(b) or b.is_queued_for_deletion() or b.entity_id!=id or b.record.id!=id or b.get_parent()!=game or not is_instance_valid(b.model) or not is_instance_valid(b.collider) or b.model.get_parent()!=b or b.collider.get_parent()!=b or b.visible or not b.freeze or b.collision_layer!=0 or b.collision_mask!=0 or b.process_mode!=Node.PROCESS_MODE_DISABLED or not instances(b).is_empty():return false
	if [str(b.get_instance_id()),str(b.get_rid().get_id()),str(b.model.get_instance_id()),str(b.collider.get_instance_id())]!=d[1] or CatalogHistory.mark(game,b)!=d[2]:return false
	return true
func retained_death()->Dictionary:
	_prune_catalog_death()
	return catalog_death if _death_valid() else {}
func _prune_catalog_death():
	if catalog_death.is_empty() or catalog_death.expired:return
	if game.world_clock.world_seconds-float(catalog_death.descriptor[3])<=DEATH_RETENTION:return
	var b:RigidBody3D=catalog_death.body
	if is_instance_valid(b) and not game.foxes.has(b.entity_id):b.queue_free()
	catalog_death.body=null;catalog_death.expired=true
func finish_catalog_death():
	if catalog_death.is_empty():return
	var b:RigidBody3D=catalog_death.body
	if is_instance_valid(b) and game.foxes.get(b.entity_id)!=b:b.queue_free()
	catalog_death.clear()


# Only the real live native destruction witness or a previously validated
# disk logical absence can be serialized. No process-local RIDs cross disk.
func profile_death_certificate()->Dictionary:
	if _count(REGEN_TOKEN)!=0:return {}
	if not portable_death.is_empty():
		return portable_death.duplicate(true) if not history_owner().is_empty() else {}
	if not _death_valid(false):return {}
	var d:Array=catalog_death.descriptor
	return ProfileDeath.make(d[0],d[2][0][4],int(d[2][1][0]),int(history_receipt[0]),floori(float(d[3])*1000.))
