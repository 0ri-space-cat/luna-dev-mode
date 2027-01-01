extends Node
const AuthorityProfile=preload("res://mechanics/wand_authority_profile_3d.gd")
const StopMotion=preload("res://mechanics/hourglass_stop_motion_3d.gd")
## One carried physical wand, two independent configurations after the
## real lake contact. The copied F6 slot validator remains authoritative;
## only effects already implemented in this 3D runtime can be enabled.
const Magic=preload("res://scripts/skeleton/wand_magic_2d.gd")
const Pair=preload("res://scripts/skeleton/wand_pair_2d.gd")
const Lake=preload("res://world/lake_stage.gd")
const IMPLEMENTED:=[13,14,0,3,2,1,15,4,5,6,7,8,9,12,10,11]
const ORIGINAL_BODY:="wand"
const COPY_BODY:="wand-copy"
const EXCHANGE_REACH:=1.0
var world:Node3D
var gameplay:Node
var inventory:Node3D
var hud:Node
var magic:=Magic.new(true)
var retained_body:=ORIGINAL_BODY
var duplicate_exists:=false
# F5 remains developer demo. A real normal-start world begins basic;
# only actual contact with its second physical wand can unlock the secret.
var modes:Dictionary={Pair.ORIGINAL:"DEVELOPER"}
var upgrade_witness:Dictionary={}
# Explicit terminal permission is per real retained physical wand. The natural
# Lake mode and actual six-second upgrade witness above remain independent.
var terminal_authority:Dictionary={}
var authority_native:Dictionary={}
var upgrade_pulse=preload("res://mechanics/wand_contact_pulse_3d.gd").new()
var legacy_preview:=false
func setup(owner:Node3D,g:Node):
	world=owner;gameplay=g;inventory=g.inventory;hud=g.hud
	name="PhysicalWandPair"
	modes={Pair.ORIGINAL:"DEVELOPER" if world.developer_demo else "PLAYFUL"}
	present_profile()

func identity(body:String)->String:return Pair.DUPLICATE if body==COPY_BODY else Pair.ORIGINAL
func is_identity(id:String)->bool:return id in [Pair.ORIGINAL,Pair.DUPLICATE]
func is_wand_body(id:String)->bool:return id in [ORIGINAL_BODY,COPY_BODY]
func physical(id:String)->String:return retained_body if id==ORIGINAL_BODY else id
func other_body()->String:return COPY_BODY if retained_body==ORIGINAL_BODY else ORIGINAL_BODY

func _authority_record(id:String)->Dictionary:
	if not is_identity(id) or not modes.has(id):return {}
	var physical_id:=AuthorityProfile.body_id(id)
	var row:Dictionary=inventory.records.get(physical_id,{})
	if row.is_empty():return {}
	var b:RigidBody3D=row.get("body");var model:Node3D=row.get("model")
	if not is_instance_valid(b) or not is_instance_valid(model) or b.is_queued_for_deletion() or model.is_queued_for_deletion() or b.get_meta("artifact_id","")!=physical_id or model.get_meta("artifact_id","")!=physical_id or b.get_parent()!=inventory:return {}
	return {"body":weakref(b),"model":weakref(model),"rid":b.get_rid()}
func _authority_live(id:String)->bool:
	var row:Dictionary=authority_native.get(id,{})
	var actual:=_authority_record(id)
	return not row.is_empty() and not actual.is_empty() and row.body.get_ref()==actual.body.get_ref() and row.model.get_ref()==actual.model.get_ref() and row.rid==actual.rid
func authority_quiet()->bool:
	if terminal_authority.size()!=authority_native.size():return false
	for id in terminal_authority:
		if not _authority_live(id):return false
	return true
func authority_snapshot()->Dictionary:return terminal_authority.duplicate(true)
func effective_mode(id:String)->String:
	if terminal_authority.has(id):return str(terminal_authority[id].level) if _authority_live(id) else "ORDINARY"
	return str(modes.get(id,"ORDINARY"))
func _write_authority(id:String,level:String,origin:String,source:String)->bool:
	if level not in AuthorityProfile.LEVELS:return false
	var native:=_authority_record(id)
	if native.is_empty():return false
	terminal_authority[id]={"level":level,"origin":origin,"source":source};authority_native[id]=native
	return true
func set_terminal_mode(level:String,terminal:RefCounted,console:Control)->bool:
	# Only the actual original in-game Yuki console owns this authority
	# source. It changes no host OS setting, avatar tier or natural witness.
	if level not in AuthorityProfile.LEVELS or not is_instance_valid(gameplay.notebook) or gameplay.notebook.terminal!=terminal or not gameplay.notebook.console_eligible(console) or not authority_quiet():return false
	var id:=identity(retained_body)
	if inventory.record(retained_body).is_empty() or not _write_authority(id,level,"TERMINAL",id):return false
	if is_instance_valid(world.shell_host):world.shell_host._refresh_rights()
	hud.hud.queue_redraw()
	return effective_mode(id)==level
func restore_terminal_authority_staging(raw:Dictionary)->bool:
	if not gameplay.get_meta(&"profile_import_staging",false) or not terminal_authority.is_empty() or not authority_native.is_empty():return false
	var value:Variant=raw.get("wand_authority",{})
	if not AuthorityProfile.valid(value,raw):return false
	var native:Dictionary={}
	for id in value:
		var witness:=_authority_record(id)
		if witness.is_empty():return false
		native[id]=witness
	terminal_authority=value.duplicate(true);authority_native=native
	return authority_quiet()

func present_profile():
	legacy_preview=false
	var config:Dictionary=magic.loadouts[identity(retained_body)]
	hud.set_wand_profile(config)
	gameplay.spell=int(config.selected)

func supports_spell(id:int)->bool:
	if id in [Magic.EARTH,Magic.WATER,Magic.FLORA]:return is_instance_valid(gameplay.elemental_service(id)) and gameplay.SPELL_COST.has(id)
	if id==10:return is_instance_valid(gameplay.supernova) and is_instance_valid(gameplay.script_recovery)
	if id==9:return is_instance_valid(gameplay.phantom_wand)
	if id==8:return is_instance_valid(gameplay.illusion_wand)
	if id==6:return is_instance_valid(gameplay.time_echo) and gameplay.time_echo.supports_echo()
	if id==7:return is_instance_valid(gameplay.temporal_wand) and gameplay.temporal_wand.supports_stasis()
	if id in [4,5]:return "spatial_wand" in gameplay and is_instance_valid(gameplay.get("spatial_wand"))
	if id==Magic.HACK:return "hidden_hack" in gameplay and is_instance_valid(gameplay.get("hidden_hack"))
	return id in IMPLEMENTED and gameplay.SPELL_COST.has(id)

func supports_power(id:int)->bool:return id in [4,5,6,7,8,9,10] and supports_spell(id)

func choose_spell(id:int)->bool:
	if not supports_spell(id):return false
	if magic.select_spell(id):
		present_profile()
		return true
	# Existing experimental Q/visual-review shortcut is intentionally
	# isolated. It does not write the physical configuration or unlock
	# any hidden catalogue entries. Returning to a real slot restores it.
	if id==12 and not magic.slots.has(id):
		var preview:Dictionary=magic.loadouts[identity(retained_body)].duplicate(true)
		var empty:int=preview.slots.find(-1)
		preview.slots[3 if empty<0 else empty]=12
		preview.selected=12
		legacy_preview=true;hud.set_wand_profile(preview);gameplay.spell=12
		return true
	return false

func shortcut_return()->int:
	if magic.selected>=0 and magic.selected!=Magic.LOVE:return magic.selected
	for id in magic.slots:
		if id>=0 and id!=12:return id
	return 12 if magic.slots.has(12) else -1

func _wet_point(screen:Vector2)->Vector3:
	if not is_instance_valid(world.lake) or not world.lake.inside or not screen.is_finite() or not get_viewport().get_visible_rect().has_point(screen) or not hud.hud.hit(screen).is_empty():return Vector3.INF
	var hit:Dictionary=gameplay.cursor_ray(screen)
	if hit.is_empty() or not hit.collider is StaticBody3D or (hit.normal as Vector3).y<.65:return Vector3.INF
	var point:Vector3=hit.position
	if not world.stage.in_water(point) or point.distance_to(world.player.global_position)>inventory.REACH or not inventory._clear_line(point+Vector3.UP*.08):return Vector3.INF
	return point

func dip(screen:Vector2)->bool:
	if duplicate_exists or not inventory.physical_carried(retained_body):return false
	var wet:=_wet_point(screen)
	if not wet.is_finite():return false
	var uv:=Lake.source_point(wet)
	var anchor:=Vector3.INF
	# The original returns the one real copy to a dry, unoccupied bank.
	for dx:float in [0.,36.,-36.,72.,-72.,110.,-110.]:
		if anchor.is_finite():break
		for gap:float in [22.,38.,55.,75.]:
			var x:=clampf(uv.x+dx,Lake.BANK.position.x+25.,Lake.BANK.end.x-25.)
			var p:=Lake.ground_point(Vector2(x,Lake.shore_y(x)+gap))
			anchor=inventory.floor_anchor(retained_body,p,2.4)
			if anchor.is_finite():break
	if not anchor.is_finite() or not authority_quiet():return false
	duplicate_exists=true
	magic.sync_pair(identity(retained_body),true)
	modes[Pair.DUPLICATE]=modes[Pair.ORIGINAL]
	var r:Dictionary=inventory.record(COPY_BODY)
	if r.is_empty():return false
	inventory.commit_ground(COPY_BODY,anchor)
	# The original F6 copy inherits the current effective mode at real birth,
	# but an explicitly acquired authority is not a natural Lake upgrade.
	if terminal_authority.has(Pair.ORIGINAL):
		if not _write_authority(Pair.DUPLICATE,effective_mode(Pair.ORIGINAL),"LAKE_COPY",Pair.ORIGINAL):return false
	hud.hud.queue_redraw()
	return true

func _near_ground(body_id:String,limit:float)->bool:
	if not inventory.records.has(body_id) or inventory.physical_carried(body_id):return false
	var r:Dictionary=inventory.records[body_id]
	var b:RigidBody3D=r.body
	if (b.global_position.x>20.)!=(world.player.global_position.x>20.):return false
	var sim_v:Vector3=StopMotion.linear(b,float(r.pace))
	return b.global_position.distance_to(world.player.global_position)<=limit and Vector2(sim_v.x,sim_v.z).length()<=.6 and absf(sim_v.y)<=1. and inventory._grounded(r) and inventory._clear_line(b.global_position)

func _natural_upgrade(source:String,target:String)->bool:
	return modes.get(source)=="PLAYFUL" and modes.get(target)=="PLAYFUL" and upgrade_witness.is_empty() and not world.developer_demo
func can_upgrade_other(body_id:String)->bool:
	if not duplicate_exists or not is_wand_body(body_id) or body_id==retained_body or not inventory.physical_carried(retained_body) or not authority_quiet():return false
	var source:=identity(retained_body);var target:=identity(body_id)
	if effective_mode(source)!="PLAYFUL" or effective_mode(target)=="DEVELOPER":return false
	if not _natural_upgrade(source,target) and not (terminal_authority.has(source) or terminal_authority.has(target)):return false
	return gameplay.active_tool=="wand" and gameplay.eyes_open() and not gameplay.portals.player_transit.active() and _near_ground(body_id,inventory.REACH)
func complete_upgrade(row:Dictionary)->bool:
	var body_id:String=row.get("id","")
	if row.get("kind")!="wand_upgrade" or not can_upgrade_other(body_id) or row.get("token")!=hack_wand_token() or row.get("body")!=inventory.records[body_id].body or float(row.get("elapsed",0.))+.05<float(row.get("duration",6.)):return false
	var source:=identity(retained_body);var target:=identity(body_id)
	if gameplay.direct_hack.last_bonk.get("id")!=body_id:return false
	var natural:=_natural_upgrade(source,target)
	if not natural or terminal_authority.has(target):
		if not _write_authority(target,"DEVELOPER","CONTACT",source):return false
	if natural:modes[target]="DEVELOPER";upgrade_witness={"source":source,"target":target}
	upgrade_pulse.begin(inventory.records[body_id].model)
	return true
func _process(dt:float):upgrade_pulse.step(dt)
func _exit_tree():upgrade_pulse.stop()
# Only the immutable history selector may rewind the actual witnessed
# normal-start upgrade, and only while both physical wand bodies still
# exist. Discoveries are player knowledge and remain outside world time.
func can_rewind_upgrade(raw:Dictionary)->bool:
	var past_witness:Variant=raw.get("wand_upgrade",{})
	if not past_witness is Dictionary:return false
	if world.developer_demo or not duplicate_exists or not raw.get("wand_duplicate",false) or not past_witness.is_empty() or raw.get("wand_modes",{})!={Pair.ORIGINAL:"PLAYFUL",Pair.DUPLICATE:"PLAYFUL"}:return false
	if upgrade_witness.size()!=2 or not upgrade_witness.has_all(["source","target"]):return false
	var source:Variant=upgrade_witness.source;var target:Variant=upgrade_witness.target
	if source==target or source not in [Pair.ORIGINAL,Pair.DUPLICATE] or target not in [Pair.ORIGINAL,Pair.DUPLICATE]:return false
	return modes.size()==2 and modes.get(source)=="PLAYFUL" and modes.get(target)=="DEVELOPER" and inventory.records.has_all([ORIGINAL_BODY,COPY_BODY])
func can_edit(body_id:String)->bool:
	return duplicate_exists and is_wand_body(body_id) and body_id!=retained_body and inventory.physical_carried(retained_body) and effective_mode(identity(retained_body))=="DEVELOPER" and gameplay.active_tool=="wand" and gameplay.eyes_open() and not gameplay.portals.player_transit.active() and _near_ground(body_id,inventory.REACH)

func open_other(screen:Vector2)->bool:
	var body_id:String=inventory.pointed_tool(screen)
	if not is_wand_body(body_id):return false
	if not can_edit(body_id):return true # never click-walk through the physical target
	var id:=identity(body_id)
	gameplay.click_goal=Vector3.INF;gameplay.click_run=false;gameplay.cancel_pointer()
	hud.show_hack(id,editor_spec(id),screen)
	return true

func editor_spec(id:String)->Dictionary:
	if not is_identity(id) or not magic.loadouts.has(id):return {}
	var fields:Array[Dictionary]=[{ "id":"SPELL_CATEGORY_ELEMENTS","label":"Элементальные","kind":"group"}]
	for i:int in IMPLEMENTED:
		if not supports_spell(i):continue
		if i==4:fields.append({"id":"SPELL_CATEGORY_SPACE_TIME","label":"Пространственно-временные","kind":"group"})
		if i==Magic.LOVE:fields.append({"id":"SPELL_CATEGORY_SPECIAL","label":"Особые","kind":"group"})
		if i==Magic.SUPERNOVA:
			fields.append({"id":"SUPERNOVA_WARNING","label":"Нестабильное заклинание.","kind":"warning","value":"Рекомендуем не включать до отладки."})
		elif i==Magic.HACK:fields.append({"id":"SPELL_CATEGORY_UNKNOWN","label":"???","kind":"group"})
		fields.append({"id":"SPELL_ENABLED_"+str(i),"label":magic.catalogue()[i].name,"kind":"bool","glitch":i==Magic.HACK,"value":magic.loadouts[id].slots.has(i)})
		if supports_power(i):fields.append({"id":"SPELL_POWER_"+str(i),"label":magic.catalogue()[i].id,"kind":"int","value":magic.loadouts[id].powers[i],"min":1,"max":magic.catalogue_limits()[i],"step":1})
	var portrait:Texture2D=hud.tool_preview_texture("wand")
	if portrait==null:portrait=preload("res://assets/meadows_slice/ui/tools/art/wand.webp")
	return {"title":"Палочка","portrait":portrait,"tabs":{"Заклинания":fields},"omit_empty_tabs":true,"can_copy":false,"can_delete":false,"hide_identity_actions":true,"compact":true}

func commit_other(id:String,values:Dictionary)->bool:
	var body_id:=COPY_BODY if id==Pair.DUPLICATE else ORIGINAL_BODY
	if not is_identity(id) or not hud.editor.visible or hud.editor.id!=id or not (can_edit(body_id) or gameplay.direct_hack.slot_lease_valid(id)):return false
	if values.is_empty():hud.close_hack();return true
	var enabled:Dictionary={}
	var proposed_powers:Dictionary={}
	for k:String in values:
		if k.begins_with("SPELL_POWER_") and k.trim_prefix("SPELL_POWER_").is_valid_int():
			var p:=int(k.trim_prefix("SPELL_POWER_"))
			if not supports_power(p) or not values[k] is int:return false
			proposed_powers[p]=values[k]
			continue
		if not k.begins_with("SPELL_ENABLED_") or not k.trim_prefix("SPELL_ENABLED_").is_valid_int() or not values[k] is bool:return false
		var i:=int(k.trim_prefix("SPELL_ENABLED_"))
		if not supports_spell(i):return false
		enabled[i]=values[k]
	var staged:=Magic.new(true)
	staged.loadouts[id]=magic.loadouts[id].duplicate(true)
	for i in enabled:
		if not enabled[i] and not staged.set_enabled(id,i,false):return false
	for i in enabled:
		if enabled[i] and not staged.set_enabled(id,i,true):
			hud.editor.reject_value("SPELL_ENABLED_"+str(i),"Сначала освободи один из четырёх слотов.")
			return false
	for i in proposed_powers:
		if not staged.set_power(id,i,proposed_powers[i]):return false
	magic.loadouts[id]=staged.loadouts[id]
	if id==identity(retained_body):present_profile()
	hud.close_hack()
	return true

func nearby_body()->String:
	if not duplicate_exists:return ""
	var other:=other_body()
	if not inventory.physical_carried(retained_body) and _near_ground(retained_body,EXCHANGE_REACH):return retained_body
	if _near_ground(other,EXCHANGE_REACH):return other
	return ""

func pickup(body_id:String)->bool:
	if not is_wand_body(body_id):return false
	if not _near_ground(body_id,EXCHANGE_REACH if duplicate_exists else inventory.REACH) or inventory.records[body_id].body.has_meta("alchemy_rooted"):return true
	var old:=retained_body
	var carrying:bool=inventory.physical_carried(old)
	var anchor:=Vector3.INF
	if carrying:
		if body_id==old or not world.player.is_on_floor() or world.stage.in_water(world.player.global_position):return true
		# The same original is set down on an adjacent legal dry support,
		# never inside Luna or the copy's collider.
		for radius:float in [.58,.78,1.0]:
			if anchor.is_finite():break
			for i in 12:
				var a:=TAU*float(i)/12.
				var p:Vector3=world.player.global_position+Vector3(cos(a)*radius,0.,sin(a)*radius)
				p.y=world.stage.height_at(Vector2(p.x,p.z),-4.)
				anchor=inventory.floor_anchor(old,p,inventory.REACH)
				if anchor.is_finite():break
		if not anchor.is_finite():return true
	gameplay.cancel_pointer()
	if carrying:inventory.commit_ground(old,anchor)
	inventory.take_record(body_id)
	retained_body=body_id
	magic.sync_pair(identity(body_id),duplicate_exists)
	hud.projection.carried=true
	present_profile()
	gameplay.select_tool("wand")
	return true

# Hidden-effect transport consumes authority from the actual physical
# instance and bank slot, never a transient legacy visual preview.
func hack_wand_token()->String:return identity(retained_body)
func hack_wand_basic()->bool:
	return inventory.physical_carried(retained_body) and effective_mode(hack_wand_token()) in ["PLAYFUL","DEVELOPER"]
func hack_wand_developer()->bool:
	return inventory.physical_carried(retained_body) and effective_mode(hack_wand_token())=="DEVELOPER"
func can_cast_profile_spell(id:int)->bool:
	return (duplicate_exists or gameplay.direct_hack.discoveries.get("wand_slot",false)) and gameplay.active_tool=="wand" and inventory.physical_carried(retained_body) and effective_mode(hack_wand_token()) in ["PLAYFUL","DEVELOPER"] and magic.loadouts[hack_wand_token()].slots.has(id)
func can_cast_hidden_hack()->bool:return can_cast_profile_spell(Magic.HACK)

# Fresh disk-stage construction, not a second real Lake dip. Allocate the
# same authored body/mesh and a legitimate temporary ground support before
# the core checks all saved physical positions. No runtime permission or
# existing world is changed, and no new wand modes are unlocked.
func restore_profile_staging(raw:Dictionary)->bool:
	if not gameplay.get_meta(&"profile_import_staging",false) or duplicate_exists or inventory.records.has(COPY_BODY):return false
	if not raw.get("wand_duplicate") is bool or not raw.get("wand_modes") is Dictionary or not raw.get("artifacts") is Dictionary:return false
	var pair:Dictionary={Pair.ORIGINAL:"DEVELOPER" if world.developer_demo else "PLAYFUL"}
	if raw.wand_duplicate:pair[Pair.DUPLICATE]=pair[Pair.ORIGINAL]
	var witness:Variant=raw.get("wand_upgrade",{})
	if not witness is Dictionary:return false
	if not witness.is_empty():
		if world.developer_demo or not raw.wand_duplicate or witness.size()!=2 or not witness.has_all(["source","target"]) or witness.source==witness.target or witness.source not in pair or witness.target not in pair:return false
		pair[witness.target]="DEVELOPER"
	if raw.wand_modes!=pair:return false
	var checked:=Magic.new(true)
	if not checked.restore(raw.get("wand")) or not raw.wand.get("shot",{}).is_empty() or checked.loadouts.size()!=pair.size() or not checked.loadouts.keys().all(func(id):return pair.has(id)):return false
	for id:String in checked.loadouts:
		for spell:int in checked.loadouts[id].slots:
			if spell>=0 and not supports_spell(spell):return false
	var retained:Variant=raw.get("wand_retained")
	if retained not in [ORIGINAL_BODY,COPY_BODY] or checked.retained!=identity(retained):return false
	if not raw.wand_duplicate:return retained==ORIGINAL_BODY and not raw.artifacts.has(COPY_BODY)
	if not raw.artifacts.has_all([ORIGINAL_BODY,COPY_BODY]):return false
	for id:String in [ORIGINAL_BODY,COPY_BODY]:
		if not raw.artifacts[id] is Dictionary or not raw.artifacts[id].get("carried") is bool:return false
	var other:String=COPY_BODY if retained==ORIGINAL_BODY else ORIGINAL_BODY
	if raw.artifacts[other].carried:return false
	duplicate_exists=true;modes=pair;upgrade_witness=witness.duplicate(true);magic.sync_pair(Pair.ORIGINAL,true)
	if inventory.record(COPY_BODY).is_empty():return false
	var anchor:=Vector3.INF
	for radius:float in [.85,1.15,1.45,1.75,2.1]:
		if anchor.is_finite():break
		for i in 12:
			var a:=TAU*float(i)/12.
			var point:Vector3=world.player.global_position+Vector3(cos(a)*radius,0.,sin(a)*radius)
			point.y=world.stage.height_at(Vector2(point.x,point.z),-4.)
			anchor=inventory.floor_anchor(COPY_BODY,point,inventory.REACH)
			if anchor.is_finite():break
	if not anchor.is_finite():return false
	inventory.commit_ground(COPY_BODY,anchor)
	return true
