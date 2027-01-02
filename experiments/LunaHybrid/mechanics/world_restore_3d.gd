extends RefCounted
const RiftProfile=preload("res://mechanics/rift_camera_profile_3d.gd")
const WandAuthority=preload("res://mechanics/wand_authority_profile_3d.gd")
const ConsoleState=preload("res://mechanics/eternia_console_state_3d.gd")
const StopMotion=preload("res://mechanics/hourglass_stop_motion_3d.gd")
## Scoped, transactional physical checkpoint restore. No public Time Button
## until all world topology and active transients have real restore adapters.
## Same address; only ordinary provenance-marked Catalog fauna may change roster.
const Electric=preload("res://mechanics/alchemy_electric_3d.gd")
const ItemGlow=preload("res://mechanics/alchemy_item_glow_3d.gd")
const StampProfile=preload("res://mechanics/profile_stamp_state_3d.gd")
const MapleProfile=preload("res://mechanics/profile_maple_state_3d.gd")
const MapleHistory=preload("res://mechanics/temporal_maples_3d.gd")
const ControlProfile=preload("res://mechanics/luna_control_profile_3d.gd")
const LunaMotion=preload("res://mechanics/temporal_luna_motion_3d.gd")
const ModuleHistory=preload("res://mechanics/temporal_modules_3d.gd")
const CatalogHistory=preload("res://mechanics/temporal_catalog_3d.gd")
const LakeFauna=preload("res://mechanics/temporal_lake_fauna_3d.gd")
const PocketHistory=preload("res://mechanics/temporal_pockets_3d.gd")
const DoorProfile=preload("res://mechanics/profile_door_state_3d.gd")
const DoorHistory=preload("res://mechanics/temporal_doors_3d.gd")
const PortalProfile=preload("res://mechanics/profile_portal_state_3d.gd")
const PortalHistory=preload("res://mechanics/temporal_portals_3d.gd")
const CloneProfile=preload("res://mechanics/profile_clone_state_3d.gd")
const CloneHistory=preload("res://mechanics/temporal_clones_3d.gd")
const Magic=preload("res://scripts/skeleton/wand_magic_2d.gd")
const Pair=preload("res://scripts/skeleton/wand_pair_2d.gd")
const Tools=preload("res://tools3d/held_tools.gd")
const Fox=preload("res://mechanics/fox_body.gd")
const Params=preload("res://scripts/skeleton/entity_parameters_2d.gd")
const Record=preload("res://scripts/core/entity_record.gd")
const Pursuit=preload("res://mechanics/fauna_pursuit_3d.gd")
const MASK:=1|2|4|8
var history:Node
var g:Node
var w:Node3D
var last_rejection:=""
func setup(owner:Node):
	history=owner;g=owner.gameplay;w=owner.world
func vec(value:Vector3)->Variant:return [value.x,value.y,value.z] if value.is_finite() else null
func read_vec(value:Variant)->Vector3:
	if not value is Array or value.size()!=3:return Vector3.INF
	for v in value:
		if not number(v):return Vector3.INF
	return Vector3(float(value[0]),float(value[1]),float(value[2]))
func number(v:Variant)->bool:return (v is int or v is float) and is_finite(float(v))
func bound(v:Variant,lo:float,hi:float)->bool:return number(v) and float(v)>=lo and float(v)<=hi
func _canon(v:Variant)->String:return JSON.stringify(JSON.parse_string(JSON.stringify(v,"",true,true)),"",true,true)
func _params(b:RigidBody3D)->Dictionary:
	var out:Dictionary=b.record.parameters.duplicate(true)
	for k:String in out:
		if out[k] is Color:out[k]=(out[k] as Color).to_html()
	return out
# Restricted reversible status passport. No alchemy recipe, inventory
# consumption, RNG, active flight or unsupported transaction is silently
# rewound. Optional health/size leases are backward-compatible with version 1.
const PLAYER_STATUS_KEY:="@LUNA"
const DoseProfile=preload("res://scripts/runtime2d/consumable_profile_2d.gd")
func _hero_status_key(body:Node)->String:
	var id:String=w.hero_identity(body)
	return "@"+id if not id.is_empty() else ""
func _active_status_key()->String:return _hero_status_key(w.player)
func _status_sources()->Dictionary:
	var sources:Dictionary=g.foxes.duplicate()
	for body:Node in w.hero_bodies():
		var id:=_hero_status_key(body)
		if id.is_empty() or sources.has(id):return {}
		sources[id]=body
	return sources
func _passive_status(row:Dictionary)->bool:
	return row.keys().all(func(k):return k in ["music","sleep","social","social_remaining","shove_cooldown","regen","burn","scale_lease","energy","tempo","glow","wet","chill","stone","angel"])
func _target_hero_keys(raw:Dictionary)->Array:
	var keys:Array=[PLAYER_STATUS_KEY]
	var control:Variant=raw.get("body_control",{})
	if control is Dictionary and control.get("rows") is Dictionary:
		for id in control.rows:
			if id is String and id!="LUNA":keys.append("@"+id)
	return keys
func _target_hero_status(raw:Dictionary,key:String)->Dictionary:
	if key==PLAYER_STATUS_KEY:return {"health":raw.player.get("health"),"goal":raw.player.get("size_goal")}
	if not key.begins_with("@"):return {}
	var id:=key.trim_prefix("@")
	var controls:Variant=raw.get("body_control",{})
	if not controls is Dictionary or not controls.get("rows") is Dictionary or not controls.rows.get(id) is Dictionary:return {}
	var clone_rows:Variant=raw.get("profile_clones",{})
	if not raw.has("profile_clones"):
		var temporal:Variant=raw.get("temporal_clones",{})
		if not temporal is Dictionary:return {}
		clone_rows=temporal.get("state",{})
	if not clone_rows is Dictionary or not clone_rows.get("rows") is Dictionary or not clone_rows.rows.get(id) is Dictionary:return {}
	return {"health":controls.rows[id].get("health"),"goal":clone_rows.rows[id].get("goal")}
# The fresh core validates all status rows, but cloned bodies are only
# constructed by the separate native CloneProfile staging transaction.
func _stage_status_rows(raw:Dictionary)->Dictionary:
	var rows:Dictionary=raw.get("temporary_statuses",{}).duplicate(true)
	if g.get_meta(&"profile_import_staging",false) and raw.has("body_control") and w.lake.control_foundation==null:
		for id:String in rows.keys():
			if id.begins_with("@") and id!=PLAYER_STATUS_KEY:rows.erase(id)
	return rows
func _status_capture()->Dictionary:
	var rows:Dictionary={}
	var sources:=_status_sources()
	if sources.is_empty():return {}
	for id:String in sources:
		var b:Node3D=sources[id];var hero:RefCounted=w.hero_state_for(b);var player:bool=hero!=null
		if not is_instance_valid(b) or b.is_queued_for_deletion():return {}
		if not player and (not bound(b.life_suspended_remaining,0.,DoseProfile.DORMANT_LIMIT) or b.life_suspended_remaining>0. and (bool(b.get_parameter("alive")) or b.hp<=0)):return {}
		var a:Dictionary=g.alchemy.state.get(b.get_instance_id(),{})
		var social:Variant=b.get_meta("alchemy_social","")
		var music:float=0. if player else b.music_sleep_remaining
		var nap:float=0. if player else b.voluntary_nap_remaining
		if not bound(nap,0.,30.) or nap>0. and b.species!="fox":return {}
		var sleep_active:bool=b.has_meta("alchemy_sleep_active")
		var cooldown:float=0. if player else b.pursuit.social_shove_cooldown
		var burn_active:bool=b.has_meta("alchemy_burn_active")
		var scale_active:bool=b.has_meta("alchemy_size_active")
		var energy_active:bool=b.has_meta("alchemy_energy_active")
		var glow_active:bool=b.has_meta("alchemy_glow_active")
		var wet_active:bool=b.has_meta("alchemy_wet_active")
		var chill_active:bool=b.has_meta("alchemy_chill_active")
		var charge_active:bool=b.has_meta("alchemy_charge_active")
		var stone_active:bool=b.has_meta("alchemy_stone_active")
		var glide_active:bool=b.has_meta("alchemy_glide_active")
		var jet_active:bool=b.has_meta("alchemy_jet_active")
		var angel_active:bool=b.has_meta("alchemy_angel_active")
		var magnet_active:bool=b.has_meta("alchemy_magnet_active")
		if b.has_meta("alchemy_jet_thrust"):return {}
		if b.has_meta("alchemy_glide_lift"):return {}
		if b.has_meta("alchemy_burn_extend"):return {}
		if not a.is_empty():
			if a.get("body")!=b or not a.keys().all(func(k):return k in ["body","regen","sleep_remaining","social_remaining","burn_remaining","baseline","remaining","mode","expected","energy_remaining","tempo","tempo_factor","tempo_art","glow_remaining","glow_light","wet_remaining","wet_art","chill_remaining","charge","charge_art","stone_remaining","stone_art","glide_remaining","glide_art","jet_remaining","jet_art","angel_remaining","angel_art","magnet_remaining","magnet_art"]) or not bound(a.get("regen"),0.,DoseProfile.REGEN_LIMIT):return {}
			if a.regen<=0. and not a.has("sleep_remaining") and not a.has("social_remaining") and not a.has("burn_remaining") and not a.has("baseline") and not a.has("energy_remaining") and not a.has("tempo") and not a.has("glow_remaining") and not a.has("wet_remaining") and not a.has("chill_remaining") and not a.has("charge") and not a.has("stone_remaining") and not a.has("glide_remaining") and not a.has("jet_remaining") and not a.has("angel_remaining") and not a.has("magnet_remaining"):return {}
		if sleep_active!=a.has("sleep_remaining") or (sleep_active and b.get_meta("alchemy_sleep_active")!=true) or (social!="")!=a.has("social_remaining"):return {}
		if burn_active!=a.has("burn_remaining") or (burn_active and b.get_meta("alchemy_burn_active")!=true):return {}
		if energy_active!=a.has("energy_remaining") or (energy_active and b.get_meta("alchemy_energy_active")!=true):return {}
		if glow_active!=a.has("glow_remaining") or a.has("glow_light")!=glow_active or (glow_active and (b.get_meta("alchemy_glow_active")!=true or not is_instance_valid(a.glow_light) or a.glow_light.get_parent()!=b)):return {}
		if wet_active!=a.has("wet_remaining") or a.has("wet_art")!=wet_active or (wet_active and (b.get_meta("alchemy_wet_active")!=true or not is_instance_valid(a.wet_art) or a.wet_art.get_parent()!=b or burn_active or (not player and (b.burned>0. or b.frozen>0.)))):return {}
		if chill_active!=a.has("chill_remaining") or (chill_active and (b.get_meta("alchemy_chill_active")!=true or wet_active or burn_active or (not player and (b.burned>0. or b.frozen>0.)))):return {}
		if magnet_active!=a.has("magnet_remaining") or a.has("magnet_art")!=magnet_active or (magnet_active and (b.get_meta("alchemy_magnet_active")!=true or not is_instance_valid(a.magnet_art) or a.magnet_art.get_parent()!=b)):return {}
		if angel_active!=a.has("angel_remaining") or a.has("angel_art")!=angel_active or (angel_active and (b.get_meta("alchemy_angel_active")!=true or not is_instance_valid(a.angel_art) or a.angel_art.get_parent()!=b)):return {}
		if jet_active!=a.has("jet_remaining") or a.has("jet_art")!=jet_active or (jet_active and (b.get_meta("alchemy_jet_active")!=true or not is_instance_valid(a.jet_art) or a.jet_art.get_parent()!=b)):return {}
		if glide_active!=a.has("glide_remaining") or a.has("glide_art")!=glide_active or (glide_active and (b.get_meta("alchemy_glide_active")!=true or not is_instance_valid(a.glide_art) or a.glide_art.get_parent()!=b)):return {}
		if stone_active!=a.has("stone_remaining") or a.has("stone_art")!=stone_active or (stone_active and (b.get_meta("alchemy_stone_active")!=true or not is_instance_valid(a.stone_art) or a.stone_art.get_parent()!=b or (not player and not is_equal_approx(b.mass,b.own_mass())))):return {}
		if charge_active!=a.has("charge") or a.has("charge_art")!=charge_active or (charge_active and (b.get_meta("alchemy_charge_active")!=true or not Electric.valid_charge(a.charge) or not is_instance_valid(a.charge_art) or a.charge_art.get_parent()!=b)):return {}
		var titan_active:bool=b.has_meta("alchemy_titan_active")
		if titan_active!=(a.get("mode","")=="TITAN" and float(a.get("remaining",0.))>0.) or (titan_active and (b.get_meta("alchemy_titan_active")!=true or (not player and not is_equal_approx(b.mass,b.own_mass())))):return {}
		if scale_active!=a.has("baseline") or (scale_active and b.get_meta("alchemy_size_active")!=true):return {}
		if ["baseline","remaining","mode","expected"].any(func(k):return a.has(k)!=scale_active):return {}
		var row:Dictionary={"music":music,"sleep":a.get("sleep_remaining",0.),"social":social,"social_remaining":a.get("social_remaining",0.),"shove_cooldown":cooldown}
		if nap>0.:row.nap=nap
		if float(a.get("regen",0.))>0.:row.regen=a.regen
		if burn_active:row.burn=a.burn_remaining
		if energy_active:row.energy=a.energy_remaining
		if glow_active:row.glow=a.glow_remaining
		if wet_active:row.wet=a.wet_remaining
		if chill_active:row.chill=a.chill_remaining
		if charge_active:row.electric=a.charge.duplicate(true)
		if stone_active:row.stone=a.stone_remaining
		if glide_active:row.glide=a.glide_remaining
		if jet_active:row.jet=a.jet_remaining
		if angel_active:row.angel=a.angel_remaining
		if magnet_active:row.magnet=a.magnet_remaining
		if ["tempo_factor","tempo_art"].any(func(k):return a.has(k)!=a.has("tempo")):return {}
		if a.has("tempo"):
			if not is_instance_valid(a.tempo_art) or a.tempo_art.is_queued_for_deletion() or a.tempo_art.get_parent()!=b or not is_equal_approx(a.tempo_art.rate,float(a.tempo_factor)):return {}
			row.tempo={"remaining":a.tempo,"factor":a.tempo_factor}
		if scale_active:
			row.scale_lease={"baseline":a.baseline,"remaining":a.remaining,"mode":a.mode,"expected":a.expected}
			if not _valid_scale_lease(row.scale_lease,hero.size_goal if player else b.size_goal,_scale_limits(b,player)):return {}
		if not _valid_status(row,player) or player and b!=w.player and not _passive_status(row):return {}
		if _has_lease(row):
			if (hero.health<=0. if player else not bool(b.record.get_parameter("alive"))):return {}
			rows[id]=row
	for key in g.alchemy.state:
		var a:Dictionary=g.alchemy.state[key];var b:Node=a.get("body")
		if not is_instance_valid(b) or b.get_instance_id()!=key:return {}
		var id:String=_hero_status_key(b) if w.hero_state_for(b)!=null else str(b.get("entity_id"))
		if sources.get(id)!=b or not rows.has(id):return {}
	return {"rows":rows}
func _has_lease(row:Dictionary)->bool:
	return row.has("nap") or row.music>0. or row.sleep>0. or row.social!="" or row.has("regen") or row.has("burn") or row.has("scale_lease") or row.has("energy") or row.has("tempo") or row.has("glow") or row.has("wet") or row.has("chill") or row.has("electric") or row.has("stone") or row.has("glide") or row.has("jet") or row.has("angel") or row.has("magnet")
func _valid_status(row:Variant,player:=false)->bool:
	if not row is Dictionary or not row.has_all(["music","sleep","social","social_remaining","shove_cooldown"]) or not row.keys().all(func(k):return k in ["music","sleep","social","social_remaining","shove_cooldown","regen","burn","scale_lease","energy","tempo","glow","wet","chill","electric","stone","glide","jet","angel","magnet","nap"]):return false
	if row.has("nap") and (player or not bound(row.nap,.000000001,30.)):return false
	if row.has("regen") and not bound(row.regen,.000000001,DoseProfile.REGEN_LIMIT):return false
	if row.has("burn") and not bound(row.burn,.000000001,DoseProfile.PYRO_LIMIT):return false
	if row.has("energy") and not bound(row.energy,.000000001,DoseProfile.ENERGY_LIMIT):return false
	if row.has("glow") and not bound(row.glow,.000000001,DoseProfile.GLOW_LIMIT):return false
	if row.has("electric") and not Electric.valid_charge(row.electric):return false
	if row.has("stone") and not bound(row.stone,.000000001,DoseProfile.STONE_LIMIT):return false
	if row.has("glide") and not bound(row.glide,.000000001,DoseProfile.GLIDE_LIMIT):return false
	if row.has("jet") and not bound(row.jet,.000000001,DoseProfile.JET_LIMIT):return false
	if row.has("angel") and not bound(row.angel,.000000001,DoseProfile.ANGEL_LIMIT):return false
	if row.has("magnet") and not bound(row.magnet,.000000001,DoseProfile.MAGNET_LIMIT):return false
	if row.has("chill") and (row.has("wet") or row.has("burn") or not bound(row.chill,.000000001,DoseProfile.CHILL_LIMIT)):return false
	if row.has("wet") and (row.has("burn") or not bound(row.wet,.000000001,DoseProfile.HYDRO_LIMIT)):return false
	if row.has("tempo"):
		var tempo:Variant=row.tempo
		if not tempo is Dictionary or tempo.size()!=2 or not bound(tempo.get("remaining"),.000000001,DoseProfile.TEMPO_LIMIT) or not number(tempo.get("factor")) or float(tempo.factor) not in [.55,1.7]:return false
	if not bound(row.music,0.,30.) or not bound(row.sleep,0.,40.) or not row.social is String or row.social not in ["","CHARM","RAGE"]:return false
	if player and (row.music!=0. or row.sleep!=0. or row.social!=""):return false
	if row.social=="":return row.social_remaining==0. and row.shove_cooldown==0.
	return bound(row.social_remaining,.000001,22. if row.social=="CHARM" else 18.) and bound(row.shove_cooldown,0.,1.5 if row.social=="RAGE" else 0.)
func _scale_limits(b:Node3D,player:bool)->Dictionary:
	return {"min":.55,"max":1.55} if player else b.parameters.get_spec(b.species,"size")
func _valid_scale_lease(lease:Variant,goal:Variant,limits:Dictionary)->bool:
	if not lease is Dictionary or lease.size()!=4 or not lease.has_all(["baseline","remaining","mode","expected"]):return false
	var lo:float=limits.min;var hi:float=limits.max
	if not bound(lease.baseline,lo,hi) or not bound(lease.expected,lo,hi) or not bound(lease.remaining,0.,DoseProfile.SIZE_POTION_LIMIT) or not lease.mode in ["SHRINK","GROW","TITAN"] or not number(goal):return false
	var base:float=lease.baseline
	var dose:=clampf(minf(base*.5,.5) if lease.mode=="SHRINK" else maxf(base,base*(1.8 if lease.mode=="TITAN" else 1.6)),lo,minf(hi,3.))
	# Expired leases may still be waiting for enough physical clearance,
	# or returning to their baseline through the original size spring.
	if absf(float(lease.expected)-dose)>.00001 and (lease.remaining>0. or absf(float(lease.expected)-base)>.00001):return false
	return absf(float(goal)-float(lease.expected))<=.01
func _apply_statuses(rows:Dictionary):
	# A validated plan contains no unsupported alchemy state. Restore
	# exactly once after physical identity and persistent fields are set.
	for s:Dictionary in g.alchemy.state.values():
		g.alchemy._finish_tempo(s);g.alchemy._finish_glow(s.get("body"),s);g.alchemy._finish_wet(s.get("body"),s);g.alchemy._finish_chill(s.get("body"),s);g.alchemy.electro._clear(s.get("body"),s);g.alchemy._finish_stone(s.get("body"),s);g.alchemy._set_titan(s.get("body"),false);g.alchemy._finish_glide(s.get("body"),s);g.alchemy._finish_jet(s.get("body"),s);g.alchemy._finish_angel(s.get("body"),s);g.alchemy._finish_magnet(s.get("body"),s)
	g.alchemy.state.clear()
	var sources:=_status_sources()
	for id:String in sources:
		var b:Node3D=sources[id];var player:bool=w.hero_state_for(b)!=null
		for meta in ["alchemy_sleep_active","alchemy_social","alchemy_burn_active","alchemy_size_active","alchemy_energy_active","alchemy_glow_active","alchemy_wet_active","alchemy_chill_active","alchemy_charge_active","alchemy_stone_active","alchemy_titan_active","alchemy_glide_active","alchemy_glide_lift","alchemy_jet_active","alchemy_jet_thrust","alchemy_angel_active","alchemy_magnet_active"]:
			if b.has_meta(meta):b.remove_meta(meta)
		# Discard only stale cosmetic puffs; existing visual follows the
		# restored physical effect on the next frame, without applying damage.
		var smoke:Node3D=g.alchemy.burn_visual_for(b,false) if player else b.burn_smoke
		if is_instance_valid(smoke):smoke.clear_smoke()
		if not player:
			b.music_sleep_remaining=0.;b.voluntary_nap_remaining=0.;b.pursuit.social_shove_cooldown=0.;b.pursuit.social_target_id=""
		if rows.has(id):
			var row:Dictionary=rows[id]
			if row.has("regen"):g.alchemy._binding(b).regen=float(row.regen)
			if row.has("glow"):g.alchemy._start_glow(b,float(row.glow))
			if row.has("wet"):g.alchemy._start_wet(b,float(row.wet))
			if row.has("chill"):g.alchemy._start_chill(b,float(row.chill))
			if row.has("electric"):g.alchemy.electro._restore(b,g.alchemy._binding(b),row.electric)
			if row.has("stone"):g.alchemy._start_stone(b,float(row.stone))
			if row.has("glide"):g.alchemy._start_glide(b,float(row.glide),true)
			if row.has("jet"):g.alchemy._start_jet(b,float(row.jet))
			if row.has("angel"):g.alchemy._start_angel(b,float(row.angel))
			if row.has("magnet"):g.alchemy._start_magnet(b,float(row.magnet))
			if row.has("tempo"):
				g.alchemy._restore_tempo(b,g.alchemy._binding(b),float(row.tempo.remaining),float(row.tempo.factor))
			if row.has("energy"):
				g.alchemy._binding(b).energy_remaining=float(row.energy)
				b.set_meta("alchemy_energy_active",true)
			if row.has("scale_lease"):
				var binding:Dictionary=g.alchemy._binding(b)
				for k in row.scale_lease:binding[k]=row.scale_lease[k]
				b.set_meta("alchemy_size_active",true)
				g.alchemy._set_titan(b,row.scale_lease.mode=="TITAN" and float(row.scale_lease.remaining)>0.)
			if row.has("burn"):
				g.alchemy._binding(b).burn_remaining=float(row.burn)
				b.set_meta("alchemy_burn_active",true)
				if player:g.alchemy.burn_visual_for(b)
			if not player:
				b.music_sleep_remaining=float(row.music)
				b.voluntary_nap_remaining=float(row.get("nap",0.))
				if float(row.sleep)>0.:
					g.alchemy._binding(b).sleep_remaining=float(row.sleep)
					b.set_meta("alchemy_sleep_active",true)
				if row.social!="":
					g.alchemy._binding(b).social_remaining=float(row.social_remaining)
					b.set_meta("alchemy_social",row.social)
					b.pursuit.social_shove_cooldown=float(row.shove_cooldown)
		if not player and bool(b.get_parameter("asleep")) and b.model.has_method("present_sleep"):b.model.present_sleep()
func _tempo_factor(rows:Dictionary,id:String)->float:
	return float(rows.get(id,{}).get("tempo",{}).get("factor",1.))
func _max_fauna_tempo(rows:Dictionary)->float:
	var max_factor:=1.
	for id:String in rows:
		if id!=_active_status_key():max_factor=maxf(max_factor,_tempo_factor(rows,id))
	return max_factor
func _has_tempo(rows:Dictionary)->bool:
	return rows.values().any(func(row):return row.has("tempo"))
func _quiet(portable_profile:=false)->bool:
	if (g.world_clock.superposition_active() and not portable_profile) or (is_instance_valid(w.temporal_realm) and w.temporal_realm.busy()):return false
	if is_instance_valid(g.time_forward) and g.time_forward.active():return false
	if is_instance_valid(g.luna_nap) and g.luna_nap.active():return false
	if w.player_outside:return false
	for tree:Node3D in w.maples.values():
		if not (tree.quiet_root() or tree.portable_motion()):return false
	if w.magnetic_slide.active() or w.window_slide.transient_active() or is_instance_valid(w.shell_host) and w.shell_host.window_inertia.active():return false
	if is_instance_valid(g.hud) and g.hud.map_drag.busy():return false
	if is_instance_valid(g.direct_hack) and g.direct_hack.busy():return false
	if is_instance_valid(g.ride) and g.ride.busy():return false
	for service in [g.earth_spell,g.water_spell,g.flora_spell]:
		if is_instance_valid(service) and service.active():return false
	# Active mechanics without a complete restore contract are not silently
	# cleared or carried through a rewind; both endpoints must be quiet.
	if not is_instance_valid(g.door_runtime) or g.door_runtime.busy():return false
	if not DoorProfile.calm(g.door_runtime):return false
	if g.portals.player_transit.active() or not g.portals.other_routes.is_empty() or not g.portals.reservations.is_empty() or not g.portals.fired.is_empty():return false
	if not PortalProfile.calm(g.portals):return false
	if g.wands.upgrade_pulse.active() or not g.wands.authority_quiet():return false
	if g.cast_button or g.cast_channel or g.pending_spell>=0 or g.magic_held or g.eye_hold or g.modal() or g.wands.legacy_preview or g.pull_held or not g.capsule_flight.is_empty() or not g.projectiles.is_empty():return false
	if g.script_recovery.busy() or g.supernova.age<g.supernova.FLASH_SECONDS or g.illusion_wand.remaining>0. or g.phantom_wand.active() or g.hidden_hack.windup>=0. or is_instance_valid(g.hidden_hack.shot) or not g.hidden_hack.lease.is_empty():return false
	if not g.time_echo.request.is_empty() or not g.spatial_wand.request.is_empty() or g.slap.age>=0. or g.camera_runtime.released_luna:return false
	# A disk profile can explicitly preserve a player-only static camera.
	# The history/rewind contract remains strictly FOLLOW, unchanged.
	if not g.rift_camera.quiet():return false
	if g.camera_runtime.mode!=g.camera_runtime.FOLLOW and not g.rift_camera.owns_lock() and (not portable_profile or g.camera_runtime.mode!=g.camera_runtime.LOCKED or not g.camera_runtime.target_id.is_empty()):return false
	# Disk staging still requires grounded Luna. In-process history can
	# reconcile one real sweep after restoring an ordinary airborne pose.
	if portable_profile:
		if not w.player.is_on_floor() and not w.player.has_meta("alchemy_sink_active"):return false
	elif not LunaMotion.live_ordinary(w):return false
	if not g.ice_ground.groups.is_empty() or not g.ice_prisons.is_empty() or not w.lake.births.is_empty() or w.stage.underlayer_visible or w.magic_jump_kind>=0 or w.portal_flight>0.:return false
	if "pockets" in g and is_instance_valid(g.pockets):
		if g.pockets.busy() or g.pockets.snapshot().get("busy",false) or not g.pockets.active_id().is_empty():return false
	if "stamp_runtime" in g and is_instance_valid(g.stamp_runtime):
		if (not portable_profile and (not g.stamp_runtime.marks.is_empty() or not g.module_bank.stamp_slot().is_empty())) or g.stamp_runtime.hold_elapsed>=0. or g.stamp_runtime.owns_pause:return false
	if is_instance_valid(g.remote_printer) and g.remote_printer.busy():return false
	if "catalog" in g and is_instance_valid(g.catalog):
		if not g.catalog.pending.is_empty() or g.catalog.owns_pause or not g.catalog.printing_fx.is_empty():return false
	if "alchemy" in g and is_instance_valid(g.alchemy):
		if not g.alchemy.electro.flashes.is_empty() or w.player.has_meta("alchemy_ice_active") or g.alchemy.cold_surfaces.active() or not g.alchemy.supports.quiet() or (not g.alchemy.ghost.profile_quiet() if portable_profile else g.alchemy.ghost.active()) or g.alchemy.item_glow.snapshot().is_empty() or (not g.alchemy.sink.profile_quiet() if portable_profile else g.alchemy.sink.active()) or g.alchemy.roots.active() or not g.alchemy.flights.is_empty() or not g.alchemy.shift_visuals.is_empty() or g.alchemy.active() or g.alchemy.mix!=null or g.alchemy.world_haste_remaining>0. or _status_capture().is_empty():return false
		if not is_equal_approx(g.world_clock._world_haste,1.):return false
		var statuses:Dictionary=_status_capture().rows
		if not is_equal_approx(g.world_clock._luna_local,_tempo_factor(statuses,_active_status_key())) or not is_equal_approx(g.world_clock._fauna_local_max,_max_fauna_tempo(statuses)):return false
		# During a solver gear change the old step may still be clipped.
		# Only sample a settled clock while a personal Tempo lease is active.
		if _has_tempo(statuses) and (not is_equal_approx(g.world_clock.simulation_scale(),g.world_clock.scale()) or not is_equal_approx(g.world_clock.luna_base_scale(),g.world_clock.scale() if g.world_clock.affects_luna else 1.)):return false
		for id:String in g.foxes:
			if not is_equal_approx(g.foxes[id].time_pace,g.world_clock.simulation_scale()*_tempo_factor(statuses,id)):return false
	if "tama_runtime" in g and is_instance_valid(g.tama_runtime):
		if g.tama_runtime.owns_pause or g.tama_runtime.busy():return false
	if "flute" in g and is_instance_valid(g.flute) and (g.flute.playing or g.flute.attraction_remaining>0.):return false
	if "notebook" in g and is_instance_valid(g.notebook) and (not g.notebook.profile_quiet() if portable_profile else (g.notebook.owns_pause or g.notebook.has_programs())):return false
	if "prism" in g and is_instance_valid(g.prism) and g.prism.held():return false
	if "hand_carry" in g and is_instance_valid(g.hand_carry) and g.hand_carry.busy():return false
	if "self_hack" in g and is_instance_valid(g.self_hack) and (g.self_hack.elapsed>=0. or g.self_hack.windup>=0.):return false
	if not g.inventory.dragging_id.is_empty() or g.inventory.candidate_id!="":return false
	# Independent clone state is sampled only after the actual birth,
	# transit, stasis and window motion have settled.
	for c:Node3D in w.lake.clones.values():
		if not CloneProfile.calm(c):return false
	for b:Node3D in g.foxes.values():
		if not is_instance_valid(b) or b.is_queued_for_deletion() or b.held or b.portal_pending() or b.in_stasis() or b._local_pending.is_finite() or b._world_restore_pending.size()>0 or b._group_gate_pending.is_finite():return false
		if not b.stored and (not b.window_brace.is_zero_approx() or b.window_knockdown.active() or b.window_knockdown.balance>.01):return false
		if "music_goal" in b and b.music_goal.is_finite():return false
		if is_instance_valid(b.joy_fx) or b.frozen>0. or b.burned>0. or b.wind_spin_elapsed<b.WIND_SPIN_SECONDS or b.color_progress<1. or b.illusion_goal.is_finite():return false
	return true

# Unsupported persistent state is not silently left different after
# rewinding physical data. Unchanged extension records retain identity.
func _extension_fingerprint()->Dictionary:
	var out:Dictionary={}
	if is_instance_valid(w.shell_host) and not w.shell_host.frame_runtime.solid:out.game_frame=false
	if is_instance_valid(g.direct_hack) and g.direct_hack.flags.values().has(true):out.cursor=g.direct_hack.flags.duplicate(true)
	if "catalog" in g and is_instance_valid(g.catalog):out.catalog=g.catalog.known.duplicate(true)
	if is_instance_valid(g.remote_printer):
		var printer:Dictionary=g.remote_printer.snapshot()
		if not printer.is_empty():out.remote_printer=printer
	var lake_items:Dictionary=w.lake.item_birth.snapshot()
	if not lake_items.is_empty():out.lake_items=lake_items
	if "alchemy" in g and is_instance_valid(g.alchemy):
		out.alchemy={"learned":g.alchemy.learned.duplicate(true),"serial":g.alchemy.serial,"initial_bound":g.alchemy.initial_bound,"rng":str(g.alchemy.rng.state)}
	if "tama_runtime" in g and is_instance_valid(g.tama_runtime):
		var pets:Dictionary={}
		for id:String in g.foxes:
			var b:RigidBody3D=g.foxes[id]
			var meters:Vector2=g.tama_runtime.meters(b)
			pets[id]={"care":[meters.x,meters.y],"has_care":b.has_meta(&"handheld_care"),"cared":bool(b.get_meta(&"handheld_cared_pet",false)),"has_cared":b.has_meta(&"handheld_cared_pet")}
		out.tama={"ball":g.tama_runtime.colors.selected("ball"),"handheld":g.tama_runtime.colors.selected("handheld"),"pets":pets}
	return out

func _fauna_snapshot(b:RigidBody3D)->Dictionary:
	var row:Dictionary={"instance":str(b.get_instance_id()),"catalog_printed":bool(b.get_meta(&"catalog_printed",false)),"spawn_origin":str(b.get_meta(&"profile_spawn_origin","")),"spawn_parent":str(b.get_meta(&"profile_spawn_parent","")),"lake_copy_index":int(b.get_meta(&"profile_lake_copy_index",0)),"model_style":int(b.model.body_variant) if b.species=="fox" else -1,"face_style":int(b.model.face_variant) if b.species=="fox" else -1,"species":b.species,"position":vec(b.global_position),"velocity":vec(b.sim_velocity()),"angular":vec(b.sim_angular_velocity()),"yaw":b.model.rotation.y,"parameters":_params(b),"components":b.record.get_components(),"roles":b.record.get_stored_roles(),"tags":b.record.get_tags(),"size":b.size_current,"goal":b.size_goal,"spring":b.size_velocity,"hp":b.hp,"stored":b.stored,"color":b.paint_color.to_html(),"hue":b.remote_hue,"phase":b.phase,"phase_time":b.phase_time,"wander_dir":vec(b.wander_dir),"wander_timer":b.wander_timer,"rng":str(b.rng.state),"grace":b._portal_grace,"comic_grace":b.comic_nudge_grace,"attack_cycle":b.pursuit.snapshot()}
	if b.life_suspended_remaining>0.:row.life_suspended=b.life_suspended_remaining
	return row

# Physical records are lazily allocated for tools already logically carried.
# Retain a materialized hidden cache only if its current logical custody
# agrees with the absent historical record. Never synthesize a past pose.
func _artifact_snapshot(r:Dictionary)->Dictionary:
	var b:RigidBody3D=r.body
	var saved:Dictionary={"instance":str(b.get_instance_id()),"carried":r.carried,"position":vec(b.global_position),"rotation":vec(b.rotation),"velocity":vec(StopMotion.linear(b,float(r.pace))),"angular":vec(StopMotion.angular(b,float(r.pace))),"last_support":vec(r.get("last_support",Vector3.INF))}
	if r.has("legacy_wand_height"):saved.wand_envelope=float(r.collider.shape.size.y)
	return saved
func _lazy_carried_record(id:String,r:Dictionary,door_cache:=false)->bool:
	# Wand pair and capsule have independent custody laws. Only a separate
	# authorized door topology plan may preserve an unmaterialized root.
	if id not in Tools.IDS or id in ["wand","wand-copy","tamagotchi","tamagotchi-care"] or (id=="luna-door" and (not door_cache or not g.door_runtime.root_row.is_empty() or not g.door_runtime.ends.is_empty())) or not r.get("carried",false) or not g.inventory.physical_carried(id):return false
	var b:RigidBody3D=r.get("body");var m:Node3D=r.get("model")
	if not is_instance_valid(b) or not is_instance_valid(m) or b.is_queued_for_deletion() or m.is_queued_for_deletion():return false
	if b.get_parent()!=g.inventory or b.get_meta("artifact_id","")!=id or m.get_meta("artifact_id","")!=id or b.visible or not b.freeze or b.collision_layer!=0 or b.collision_mask!=0:return false
	if m.get_parent()==b:return not m.visible
	return m.get_parent()==w.girl.rig and m==g.held_mesh and g.held_name==id and g.active_tool==id
func capture(portable_profile:=false)->Dictionary:
	if not _quiet(portable_profile):return {}
	var p:CharacterBody3D=w.canonical_luna
	var state:RefCounted=w.canonical_luna_state
	var model:Node3D=state.model_for(p)
	var mat:ShaderMaterial=model.rig.get_node("body").material_override
	var tint:Variant=mat.get_shader_parameter("fabric_tint")
	var strength:Variant=mat.get_shader_parameter("recolor_strength")
	var player:Dictionary={"instance":str(p.get_instance_id()),"position":vec(p.global_position),"velocity":vec(p.velocity),"yaw":model.rotation.y,"size":state.physical_size,"size_goal":state.size_goal,"size_velocity":state.size_velocity,"health":state.health,"max_health":state.max_health,"map_zoom":g.hud.hud.zoom_steps,"mana":g.mana,"stamina":g.stamina,"speed":state.speed,"gravity":state.gravity_scale,"phase":state.phase,"amount":state.amount,"sprint":state.sprint,"air":state.air,"color":(tint if tint is Color else Color(.57,.30,.76,1.)).to_html(),"color_strength":float(strength) if strength!=null else 0.}
	var bodies:Dictionary={}
	for id:String in g.foxes:
		var b:RigidBody3D=g.foxes[id]
		bodies[id]=_fauna_snapshot(b)
	var stored_ids:Array=[]
	for id:String in bodies:
		if bodies[id].stored:stored_ids.append(id)
	if stored_ids.size()>1 or (stored_ids.is_empty() and is_instance_valid(g.capsule)) or (not stored_ids.is_empty() and (not is_instance_valid(g.capsule) or g.capsule.entity_id!=stored_ids[0])):return {}
	var artifacts:Dictionary={}
	for id:String in g.inventory.records:
		var r:Dictionary=g.inventory.records[id];var b:RigidBody3D=r.body
		if not is_instance_valid(b):return {}
		artifacts[id]=_artifact_snapshot(r)
	var saved:Dictionary={"version":1,"region":history.address(w.player.global_position),"player":player,"fauna":bodies,"fauna_order":g.foxes.keys().duplicate(),"artifacts":artifacts,"active_tool":g.active_tool,"capsule":g.capsule.entity_id if is_instance_valid(g.capsule) else "","serial":g.serial,"lake_serial":w.lake.serial,"lake_fauna_count":w.lake.fauna_count,"lake_cooldowns":w.lake.cooldowns.duplicate(true),"lake_global_cooldown":w.lake.global_cooldown,"lake_rng":str(w.lake.rng.state),"wand":g.wands.magic.snapshot({}),"wand_modes":g.wands.modes.duplicate(true),"wand_retained":g.wands.retained_body,"wand_duplicate":g.wands.duplicate_exists,"cooldowns":g.cooldowns.duplicate(true),"clock":{"seconds":g.world_clock.world_seconds,"minute":g.world_clock.day_minute,"rate":g.world_clock.scale(),"effective":g.world_clock.simulation_scale(),"luna_base":g.world_clock.luna_base_scale(),"affects_luna":g.world_clock.affects_luna},"gravity_index":g.gravity_index,"gravity_groups":g.gravity_groups.duplicate(true),"reverse_pull_threshold":g.reverse_pull_threshold,"catalog_last_id":g.catalog.last_id if is_instance_valid(g.catalog) else "","extensions":_extension_fingerprint(),"temporary_statuses":_status_capture().rows,"pockets":g.pockets.snapshot() if "pockets" in g and is_instance_valid(g.pockets) else {},"module_stock":g.module_bank.stock(),"module_phases":g.module_bank.phases.duplicate(true)}
	# Ordinary F6 disk snapshots do retain the special clock flag. History
	# still leaves a real gap and cannot use this portable-only witness.
	if portable_profile and g.world_clock.superposition_active():saved.clock.superposition=true
	# The disk-only outer scripts contract must not disappear unnoticed.
	if portable_profile and g.notebook.has_profile_state():saved.profile_scripts=true
	var rift:Dictionary=g.rift_camera.snapshot()
	if not rift.is_empty():saved.rift_camera=rift
	var console:Dictionary=g.notebook.terminal.snapshot()
	if not ConsoleState.valid(console,bodies,g.serial):return {}
	if not console.is_empty():saved.console_state=console
	if not g.wands.upgrade_witness.is_empty():saved.wand_upgrade=g.wands.upgrade_witness.duplicate(true)
	var wand_authority:Dictionary=g.wands.authority_snapshot()
	if not wand_authority.is_empty():saved.wand_authority=wand_authority
	var mist_clouds:Array=g.alchemy.mist.snapshot()
	if not mist_clouds.is_empty():saved.mist_clouds=mist_clouds
	var potion_puddles:Array=g.alchemy.puddles.snapshot()
	if not potion_puddles.is_empty():saved.potion_puddles=potion_puddles
	var garden:Dictionary=g.alchemy.garden.snapshot()
	if not garden.is_empty():saved.garden=garden
	var supports:Array=g.alchemy.supports.snapshot()
	if not supports.is_empty():saved.alchemy_supports=supports
	var item_glows:Dictionary=g.alchemy.item_glow.snapshot()
	if item_glows.is_empty():return {}
	if item_glows!=ItemGlow.empty_state():saved.item_glows=item_glows
	if not portable_profile:
		var modules:=ModuleHistory.capture(g)
		if modules.is_empty():return {}
		saved.temporal_modules=modules
		var catalog_history:=CatalogHistory.capture(g)
		if catalog_history.is_empty():return {}
		saved.temporal_catalog=catalog_history
		var lake_fauna:=LakeFauna.capture(g)
		if lake_fauna.is_empty():return {}
		saved.temporal_lake_fauna=lake_fauna
		var pocket_history:=PocketHistory.capture(g.pockets)
		if pocket_history.is_empty():return {}
		saved.temporal_pockets=pocket_history
		var luna_motion:=LunaMotion.capture(w,w.canonical_luna)
		if luna_motion.is_empty():return {}
		saved.temporal_luna_motion=luna_motion
		var temporal:=CloneHistory.capture(w)
		if temporal.is_empty():return {}
		if temporal!=CloneHistory.empty_state():saved.temporal_clones=temporal
		var door_history:=DoorHistory.capture(g.door_runtime)
		if door_history.is_empty():return {}
		if door_history!=DoorHistory.empty_state(saved.region):saved.temporal_doors=door_history
		var portal_history:=PortalHistory.capture(g.portals)
		if portal_history.is_empty():return {}
		saved.temporal_portals=portal_history
		var maple_history:=MapleHistory.capture(w)
		if maple_history.is_empty():return {}
		saved.temporal_maples=maple_history
	if portable_profile:
		g.alchemy.sink.normalized_profile(saved)
		var ghost_profile:Dictionary=g.alchemy.ghost.profile_snapshot()
		if not ghost_profile.is_empty():saved.profile_ghost=ghost_profile
		var clones:=CloneProfile.capture(w)
		if clones.is_empty():return {}
		saved.profile_clones=clones
		saved.deleted_authored=g.profile_deleted_authored.duplicate(true)
		var portals:=PortalProfile.capture(g.portals)
		if portals.is_empty():return {}
		saved.profile_portals=portals
		var doors:=DoorProfile.capture(g.door_runtime)
		if doors.is_empty():return {}
		saved.profile_door=doors
		var maples:=MapleProfile.capture(w)
		if maples.size()!=w.maples.size():return {}
		saved.profile_maples=maples
		var stamp:=StampProfile.capture(g)
		if stamp.is_empty():return {}
		saved.profile_stamp=stamp
	if w.lake.control_foundation!=null and w.lake.control_foundation.selection_enabled:
		var controls:=ControlProfile.capture(w)
		var clone_rows:Dictionary=saved.get("profile_clones",saved.get("temporal_clones",CloneHistory.empty_state()).state)
		if not ControlProfile.valid(controls,player,clone_rows,saved.region):return {}
		saved.body_control=controls
		if not portable_profile and w.player!=w.canonical_luna:
			var selected_pose:=LunaMotion.capture(w,w.player)
			if selected_pose.is_empty():return {}
			saved.temporal_selected_motion=selected_pose
	return saved

func _clone_motion_fields(row:Dictionary,control:Dictionary)->Dictionary:
	return {"position":row.position,"velocity":row.velocity,"yaw":row.yaw,"size":row.size,"size_goal":row.goal,"size_velocity":row.spring,"phase":row.phase,"amount":row.amount,"sprint":control.sprint,"air":control.air}

func _numbers(row:Dictionary,keys:Array)->bool:
	for k in keys:
		if not number(row.get(k)):return false
	return true
func _numeric_map(v:Variant)->bool:
	if not v is Dictionary:return false
	for k in v:
		if not bound(v[k],0.,1.e12):return false
	return true
func _same_keys(a:Dictionary,b:Dictionary)->bool:
	return a.size()==b.size() and a.keys().all(func(k):return b.has(k))
func _capsule(radius:float,height:float)->CapsuleShape3D:
	var s:=CapsuleShape3D.new();s.radius=maxf(.01,radius-.012);s.height=maxf(s.radius*2.,height-.024);return s
const RestoreGeometryNarrow=preload("res://mechanics/restore_geometry_narrow_3d.gd")
func _add_geometry(plans:Array[Dictionary],shape:Shape3D,pose:Transform3D,bounds:AABB,excluded:Array[RID])->bool:
	var q:=PhysicsShapeQueryParameters3D.new();q.shape=shape;q.transform=pose;q.collision_mask=MASK;q.exclude=excluded;q.margin=.001
	if not w.get_world_3d().direct_space_state.intersect_shape(q,1).is_empty():return false
	for row:Dictionary in plans:
		var other:AABB=row.bounds
		# Conservative AABB for arbitrary rotated artifact, exact cylinder
		# envelope for vertical capsules. Reject touching envelopes rather
		# than pushing one restored identity away to manufacture a fit.
		if other.grow(-.01).intersects(bounds.grow(-.01)):
			if shape is CapsuleShape3D and row.shape is CapsuleShape3D:
				var p:Vector3=pose.origin;var o:Vector3=row.pose.origin
				var horizontal:=Vector2(p.x-o.x,p.z-o.z).length()
				if horizontal>=shape.radius+row.shape.radius-.012:continue
			# A capsule's rounded corner is not its enclosing rectangle. Only
			# bypass a mixed capsule/box envelope when exact narrow phase
			# proves separation with a conservative contact margin.
			if RestoreGeometryNarrow.disjoint(shape,pose,row.shape,row.pose):continue
			return false
	plans.append({"shape":shape,"pose":pose,"bounds":bounds});return true
func _position(p:Vector3)->bool:
	if not p.is_finite() or p.y< -2. or p.y>20.:return false
	var stage:Node3D=w.lake.cave if p.x>20. else w.lake.meadow
	return stage.is_walkable(p)
func _capsule_geometry(plans:Array[Dictionary],p:Vector3,radius:float,height:float,excluded:Array[RID])->bool:
	if not _position(p):return false
	var shape:=_capsule(radius,height)
	var center:=p+Vector3.UP*(height*.5+.018)
	var bounds:=AABB(center-Vector3(radius,height*.5,radius),Vector3(radius*2.,height,radius*2.))
	return _add_geometry(plans,shape,Transform3D(Basis.IDENTITY,center),bounds,excluded)
func _fail(reason:String)->Dictionary:
	last_rejection=reason;return {}
func _catalog_id(id:String,species:String)->bool:
	var prefix:="MEADOWS_"+species.to_upper()+"_"
	return id.begins_with(prefix) and id.trim_prefix(prefix).is_valid_int() and id.trim_prefix(prefix).to_int()>0
func _catalog_defaults(id:String,species:String)->RefCounted:
	return Record.new(id,species,species,Params.new())
func _ordinary_catalog(id:String,state:Dictionary,address:String,allow_stored:=false)->bool:
	var species:String=state.get("species","")
	if species not in ["fox","turtle","axolotl","cat"] or not _catalog_id(id,species) or state.get("catalog_printed",false)!=true or state.get("spawn_origin","")!="" or state.get("spawn_parent","")!="" or state.get("lake_copy_index",0)!=0 or not state.get("stored") is bool or (state.stored and not allow_stored) or not state.get("components") is Dictionary or not state.components.is_empty():return false
	var at:=read_vec(state.get("position"))
	if not at.is_finite() or history.address(at)!=address:return false
	var record:=_catalog_defaults(id,species)
	return _canon(state.get("roles",[]))==_canon(record.get_stored_roles()) and _canon(state.get("tags",[]))==_canon(record.get_tags())
func _copy_serial(id:String,species:String)->int:
	if species=="fox" and id=="MEADOWS_FOX":return 1
	if not _catalog_id(id,species):return -1
	var suffix:=id.trim_prefix("MEADOWS_"+species.to_upper()+"_")
	var index:=suffix.to_int()
	return index if index>1 and str(index)==suffix else -1
# Copy and Lake birth are genuine separate origins. Only the disk profile
# may reconstruct them; a witnessed later Lake birth may be discarded, never reconstructed.
func _ordinary_copy(id:String,state:Dictionary,address:String,allow_stored:=false)->bool:
	var species:Variant=state.get("species");var origin:Variant=state.get("spawn_origin");var source:Variant=state.get("spawn_parent")
	if not species is String or species not in ["fox","turtle","axolotl","cat"] or origin not in ["lake_copy","hack_copy"] or not source is String or state.get("catalog_printed",true)!=false or not state.get("stored") is bool or (state.stored and not allow_stored) or not state.get("components") is Dictionary or not state.components.is_empty():return false
	var index:=_copy_serial(id,species);var source_index:=_copy_serial(source,species)
	if index<2 or source_index<1 or source_index>=index:return false
	var ordinal:Variant=state.get("lake_copy_index",-1)
	if not number(ordinal) or float(ordinal)!=floorf(float(ordinal)) or (int(ordinal)<=0 if origin=="lake_copy" else int(ordinal)!=0):return false
	var at:=read_vec(state.get("position"))
	if not at.is_finite() or history.address(at)!=address:return false
	var record:=_catalog_defaults(id,species)
	return _canon(state.get("roles",[]))==_canon(record.get_stored_roles()) and _canon(state.get("tags",[]))==_canon(record.get_tags())
# Only a validated portable logical plain birth may allocate this origin.
# Immutable rewind cannot silently reconstruct a deleted console body.
func _ordinary_console(id:String,state:Dictionary,address:String,console:Dictionary,max_serial:Variant,allow_stored:=false)->bool:
	if not ConsoleState.valid_birth(id,state,console.get("births",{}).get(id),max_serial) or not state.get("stored") is bool or (state.stored and not allow_stored) or not state.get("components") is Dictionary or not state.components.is_empty():return false
	var at:=read_vec(state.get("position"))
	if not at.is_finite() or history.address(at)!=address:return false
	var record:=_catalog_defaults(id,state.species)
	return _canon(state.get("roles",[]))==_canon(record.get_stored_roles()) and _canon(state.get("tags",[]))==_canon(record.get_tags())
func _same_spawn_origin(b:RigidBody3D,state:Dictionary)->bool:
	return state.get("catalog_printed",false)==bool(b.get_meta(&"catalog_printed",false)) and state.get("spawn_origin","")==str(b.get_meta(&"profile_spawn_origin","")) and state.get("spawn_parent","")==str(b.get_meta(&"profile_spawn_parent","")) and state.get("lake_copy_index",0)==int(b.get_meta(&"profile_lake_copy_index",0))
func _valid_profile_deletions(raw:Dictionary)->bool:
	var deleted:Variant=raw.get("deleted_authored",{})
	if not deleted is Dictionary:return false
	for id in deleted:
		if not id is String or not g.profile_authored_fauna.has(id) or not g.profile_authored_ordinary.has(id) or deleted[id]!=g.profile_authored_fauna[id] or raw.fauna.has(id):return false
	for id:String in g.profile_authored_fauna:
		if raw.fauna.has(id)==deleted.has(id):return false
	return true
func _authored_profile_removal(b:RigidBody3D,id:String,raw:Dictionary)->bool:
	return raw.get("deleted_authored",{}).has(id) and g.profile_authored_ordinary.has(id) and b.record.get_components().is_empty() and not b.stored and b.species==g.profile_authored_fauna[id] and _same_spawn_origin(b,{})
func _default_care(row:Dictionary)->bool:
	if row.is_empty() or row.get("has_care",true) or row.get("has_cared",true) or row.get("cared",true):return false
	var care:Variant=row.get("care")
	return care is Array and care.size()==2 and number(care[0]) and number(care[1]) and absf(float(care[0])-.55)<.0001 and absf(float(care[1])-.66)<.0001
func _compatible_extensions(raw:Dictionary,creating:Array[String],removing:Array[String],historical:bool)->bool:
	var expected:Dictionary=raw.get("extensions",{}).duplicate(true)
	var current:=_extension_fingerprint()
	# Only default, never-cared ordinary additions/removals can disappear
	# from the Tama fingerprint. Every common identity's persistent
	# metadata, wardrobe and all other extension data remain exact.
	if expected.has("tama")!=current.has("tama"):return false
	if expected.has("tama"):
		for id:String in creating:
			if not _default_care(expected.tama.pets.get(id,{})):return false
			expected.tama.pets.erase(id)
		for id:String in removing:
			if not _default_care(current.tama.pets.get(id,{})):return false
			current.tama.pets.erase(id)
	if historical and not history._active_pocket_witness.is_empty():
		var pocket_lifetime:Variant=raw.get("temporal_pockets")
		if not PocketHistory.verifies(raw.get("pockets"),pocket_lifetime,history._active_pocket_witness) or _canon(expected.get("alchemy"))!=_canon(pocket_lifetime.get("alchemy")):return false
		# With no intervening brew serial, recipe knowledge cannot have changed.
		if expected.alchemy.serial==current.alchemy.serial and _canon(expected.alchemy.learned)!=_canon(current.alchemy.learned):return false
		expected.erase("alchemy");current.erase("alchemy")
		if _canon(expected.get("remote_printer",{}))!=_canon(pocket_lifetime.get("remote",{})):return false
		expected.erase("remote_printer");current.erase("remote_printer")
		if _canon(expected.get("lake_items",{}))!=_canon(pocket_lifetime.get("lake_items",{})):return false
		expected.erase("lake_items");current.erase("lake_items")
	if historical and not history._active_catalog_witness.is_empty():
		if not CatalogHistory.verifies(raw,history._active_catalog_witness):return false
		expected.erase("catalog");current.erase("catalog")
	return _canon(expected)==_canon(current)
# Finite native pockets: immutable lifetime authorization is distinct
# from the existing same-roster mutable custody adapter.
func _pocket_plan(snapshot:Variant,lifetime_data:Variant=null,historical:=false,portable_profile:=false)->Dictionary:
	if not snapshot is Dictionary or not snapshot.has_all(["slots","items","busy"]) or not snapshot.busy is bool or snapshot.busy or not snapshot.slots is Array or snapshot.slots.size()<6 or snapshot.slots.size()>60 or not snapshot.items is Array:return {}
	var pockets:Node=g.pockets
	if not is_instance_valid(pockets):return {}
	var lifetime:Dictionary={}
	if not portable_profile:
		lifetime=PocketHistory.plan(pockets,snapshot,lifetime_data,historical,history._active_pocket_witness)
		if lifetime.is_empty():return {}
	elif snapshot.items.size()!=pockets.records.size():return {}
	var native:Dictionary=pockets.records if portable_profile else lifetime.live
	var rows:Dictionary={};var slots:Array=snapshot.slots
	var capacity:Variant=snapshot.get("capacity",6)
	if not DoseProfile.whole_in_range(capacity,0,slots.size()) or (not snapshot.has("capacity") and slots.size()!=6):return {}
	for state in snapshot.items:
		if not state is Dictionary or not state.has_all(["id","instance","kind","effects","edible","portions","slot","position","rotation","velocity","angular_velocity"]):return {}
		var id:Variant=state.id
		if not id is String or rows.has(id) or not native.has(id):return {}
		var r:Dictionary=native[id];var b:RigidBody3D=r.body;var m:Node3D=r.model
		if not is_instance_valid(b) or not is_instance_valid(m) or b.is_queued_for_deletion() or m.is_queued_for_deletion() or b.get_parent()!=pockets or m.get_parent()!=b or b.get_meta("pocket_id","")!=id:return {}
		if state.instance!=str(b.get_instance_id()) or state.kind!=r.kind or not state.edible is bool or state.edible!=r.edible or not DoseProfile.whole_in_range(state.portions,0,16) or (portable_profile and int(state.portions)!=r.portions) or _canon(state.effects)!=_canon(r.effects):return {}
		var size:Variant=state.get("size",1.)
		if not pockets.valid_food_size(size) or r.kind!="food" and float(size)!=1. or pockets.size_busy(r):return {}
		if not DoseProfile.whole_in_range(state.slot,-1,slots.size()-1):return {}
		if pockets.retired.has(id):
			if not PocketHistory._retired_ok(r):return {}
		elif r.slot>=0:
			if pockets.slots[r.slot]!=id or not b.freeze or b.visible or b.collision_layer!=0 or b.collision_mask!=0:return {}
		elif (b.freeze and not StopMotion.owns(b)) or not b.visible or b.collision_layer!=4 or b.collision_mask!=MASK:return {}
		for k:String in ["position","rotation","velocity","angular_velocity"]:
			if not read_vec(state[k]).is_finite():return {}
		var slot:=int(state.slot)
		if slot>=0 and (slots[slot]!=id or not read_vec(state.velocity).is_zero_approx() or not read_vec(state.angular_velocity).is_zero_approx()):return {}
		var row:Dictionary=state.duplicate(true)
		row.size=float(size)
		# Version-1 snapshots without the recovery anchor are usable only
		# when the entire legacy row is unchanged from the current body.
		if not row.has("last_support") or not row.has("model"):
			var live:Dictionary={}
			for item in pockets.snapshot().items:
				if item.id==id:live=item.duplicate(true);break
			if live.is_empty():return {}
			var current:Dictionary=live.duplicate(true);current.erase("model");current.erase("last_support")
			if _canon(current)!=_canon(row):return {}
			row.model=live.model;row.last_support=live.last_support
		if row.model!=str(m.get_instance_id()) or (row.last_support!=null and not read_vec(row.last_support).is_finite()):return {}
		if slot<0:
			var at:=read_vec(row.position);var anchor:=read_vec(row.last_support)
			if not _position(at) or not _position(anchor) or (at.x>20.)!=(anchor.x>20.):return {}
		rows[id]=row
	for i in slots.size():
		if not slots[i] is String or (slots[i]!="" and (not rows.has(slots[i]) or int(rows[slots[i]].slot)!=i)):return {}
	return {"slots":slots.duplicate(),"capacity":int(capacity),"rows":rows,"native":native,"lifetime":lifetime}
func _pocket_geometry(plan:Dictionary,planned:Array[Dictionary],excluded:Array[RID])->bool:
	for id:String in plan.rows:
		var state:Dictionary=plan.rows[id]
		if int(state.slot)>=0:continue
		var r:Dictionary=plan.native[id];var at:=read_vec(state.position)
		var box:=BoxShape3D.new();box.size=(g.pockets.food_box(r,float(state.size))-Vector3.ONE*.016).max(Vector3.ONE*.02)
		var tr:=Transform3D(Basis.from_euler(read_vec(state.rotation)),at)
		var bounds:=tr*AABB(-box.size*.5,box.size)
		var local_excluded:Array[RID]=excluded.duplicate()
		var ray:=PhysicsRayQueryParameters3D.create(Vector3(at.x,bounds.end.y+.16,at.z),Vector3(at.x,bounds.position.y-.12,at.z),1|2|8)
		ray.exclude=excluded
		var support:=w.get_world_3d().direct_space_state.intersect_ray(ray)
		if not support.is_empty() and support.collider is StaticBody3D and (support.normal as Vector3).y>.7 and absf(float(support.position.y)-bounds.position.y)<=.10:local_excluded.append(support.rid)
		if not _add_geometry(planned,box,tr,bounds,local_excluded):return false
	return true
func _apply_pockets(plan:Dictionary,pace:float):
	var p:Node=g.pockets
	p.deselect()
	if not plan.lifetime.is_empty():PocketHistory.install(p,plan.lifetime)
	p.slots.assign(plan.slots);p.capacity=plan.capacity
	for id:String in plan.lifetime.get("retired",{}):
		var dead:Dictionary=plan.lifetime.retired[id];var state:Dictionary=dead.state;var r:Dictionary=dead.row
		r.last_support=read_vec(state.last_support);r.pace=pace
		if r.kind=="food" and not is_equal_approx(float(r.size),float(state.size)):p.install_food_size(r,float(state.size))
		_rigid_pose(r.body,read_vec(state.position),read_vec(state.rotation),Vector3.ZERO,Vector3.ZERO);r.model.hide()
	for id:String in plan.rows:
		var state:Dictionary=plan.rows[id];var r:Dictionary=p.records[id];var b:RigidBody3D=r.body
		r.slot=int(state.slot);r.pace=pace;r.last_support=read_vec(state.last_support);r.portions=int(state.portions)
		if r.kind=="food" and not is_equal_approx(float(r.size),float(state.size)):p.install_food_size(r,float(state.size))
		StopMotion.discard(b)
		p._park(r);b.freeze=true;b.collision_layer=0 if r.slot>=0 else 4;b.collision_mask=0 if r.slot>=0 else MASK
		b.visible=r.slot<0;b.freeze=r.slot>=0
		_rigid_pose(b,read_vec(state.position),read_vec(state.rotation),read_vec(state.velocity)*pace,read_vec(state.angular_velocity)*pace)
		if pace<=0. and r.slot<0:StopMotion.restore_stopped(b,read_vec(state.velocity),read_vec(state.angular_velocity),true)
		elif r.slot<0:b.sleeping=false
	p.sync_field(0.);p._sync()
func _pockets_match(plan:Dictionary)->bool:
	var p:Node=g.pockets
	if p.slots!=plan.slots or p.capacity!=plan.capacity or p.selected() or p.busy() or not _same_keys(p.records,plan.rows):return false
	if not plan.lifetime.is_empty() and not PocketHistory.matches(p,plan.lifetime):return false
	for id:String in plan.rows:
		var state:Dictionary=plan.rows[id];var r:Dictionary=p.records[id];var b:RigidBody3D=r.body
		if str(b.get_instance_id())!=state.instance or str(r.model.get_instance_id())!=state.model or r.model.get_parent()!=b or r.slot!=int(state.slot) or r.portions!=int(state.portions) or r.kind!=state.kind or r.edible!=state.edible or _canon(r.effects)!=_canon(state.effects) or not is_equal_approx(float(r.size),float(state.size)) or p.size_busy(r):return false
		if b.freeze!=(r.slot>=0 or float(r.pace)<=0.) or b.visible!=(r.slot<0) or b.collision_layer!=(0 if r.slot>=0 else 4) or b.collision_mask!=(0 if r.slot>=0 else MASK):return false
		if b.global_position.distance_to(read_vec(state.position))>.003 or b.global_basis.get_rotation_quaternion().angle_to(Basis.from_euler(read_vec(state.rotation)).get_rotation_quaternion())>.02 or (StopMotion.linear(b,float(r.pace))).distance_to(read_vec(state.velocity))>.02 or (StopMotion.angular(b,float(r.pace))).distance_to(read_vec(state.angular_velocity))>.02:return false
		if _canon(vec(r.last_support))!=_canon(state.last_support):return false
	return true
func _validate(raw:Dictionary,portable_profile:=false,cross_address:=false,historical:=false)->Dictionary:
	last_rejection=""
	if not _quiet(portable_profile):return _fail("unsupported_active_state")
	var current_address:String=history.address(w.player.global_position)
	var target_address:Variant=raw.get("region")
	if raw.has("body_control"):
		if not raw.body_control is Dictionary or not raw.body_control.get("active") is String:return _fail("body_control_schema")
		if portable_profile and not g.get_meta(&"private_luna_control_import",false) and (w.lake.control_foundation==null or not w.lake.control_foundation.selection_enabled):return _fail("private_body_control_import_disabled")
		if not portable_profile and (w.lake.control_foundation==null or not w.lake.control_foundation.selection_enabled):return _fail("private_body_control_restore_disabled")
	elif not portable_profile and w.lake.control_foundation!=null and w.lake.control_foundation.selection_enabled:return _fail("body_control_missing")
	if raw.is_empty() or raw.get("version")!=1 or target_address not in ["MEADOWS","DUPLICATION_LAKE"] or (target_address!=current_address and (portable_profile or not cross_address)) or (not portable_profile and (raw.has("profile_clones") or raw.has("deleted_authored") or raw.has("profile_portals") or raw.has("profile_door") or raw.has("profile_maples") or raw.has("profile_stamp") or raw.has("profile_ghost") or raw.has("profile_sink") or raw.has("profile_scripts"))):return _fail("region_or_schema")
	if not raw.has_all(["player","fauna","fauna_order","artifacts","active_tool","capsule","serial","lake_serial","lake_fauna_count","lake_cooldowns","lake_global_cooldown","lake_rng","wand","wand_modes","wand_retained","wand_duplicate","cooldowns","clock","gravity_index","gravity_groups","module_stock","module_phases"]):return _fail("schema")
	for key:String in ["player","fauna","artifacts","wand","wand_modes","clock","gravity_groups","module_stock","module_phases","cooldowns","lake_cooldowns"]:
		if not raw[key] is Dictionary:return _fail("schema")
	if portable_profile and (raw.has("temporal_clones") or raw.has("temporal_doors") or raw.has("temporal_portals") or raw.has("temporal_maples") or raw.has("temporal_luna_motion") or raw.has("temporal_selected_motion") or raw.has("temporal_pockets") or raw.has("temporal_lake_fauna") or raw.has("temporal_catalog") or raw.has("temporal_modules")):return _fail("temporal_history_not_portable")
	if portable_profile and not _valid_profile_deletions(raw):return _fail("portable_authored_deletion")
	if portable_profile and PortalProfile.plan(g,raw.get("profile_portals",PortalProfile.empty_state())).is_empty():return _fail("portable_portal_geometry")
	var portal_plan:Dictionary={}
	if not portable_profile:
		portal_plan=PortalHistory.plan(g,raw.get("temporal_portals"),historical)
		if portal_plan.is_empty():return _fail("temporal_portal_topology")
	var portal_rows:Array=raw.get("profile_portals",{}).get("mouths",[]) if portable_profile else portal_plan.state.mouths
	if not _numbers(raw,["serial","lake_serial","lake_fauna_count","lake_global_cooldown","gravity_index"]) or not raw.lake_rng is String or not raw.lake_rng.is_valid_int() or not raw.wand_duplicate is bool or not _numeric_map(raw.cooldowns) or not _numeric_map(raw.lake_cooldowns) or not _numeric_map(raw.module_phases):return _fail("schema")
	if not bound(raw.get("reverse_pull_threshold",3.),0.,10.):return _fail("gravity_gun_threshold")
	if not g.alchemy.mist.valid_snapshot(raw.get("mist_clouds",[])):return _fail("mist_cloud_schema")
	if not g.alchemy.garden.valid_snapshot(raw.get("garden",{})):return _fail("garden_schema")
	if not g.alchemy.supports.valid_snapshot(raw.get("alchemy_supports",[]),portal_rows):return _fail("alchemy_support_schema")
	if not _same_keys(raw.gravity_groups,g.gravity_groups) or not raw.gravity_groups.values().all(func(v):return v is bool):return _fail("gravity_groups")
	var bodies:Dictionary=raw.fauna;var artifacts:Dictionary=raw.artifacts;var player:Dictionary=raw.player
	if not g.alchemy.puddles.valid_snapshot(raw.get("potion_puddles",[]),bodies,_target_hero_keys(raw)):return _fail("potion_puddle_schema")
	var rift:Variant=raw.get("rift_camera",{})
	if not RiftProfile.valid(rift,raw) or (not rift.is_empty() and not g.rift_camera._geometry_clear()):return _fail("rift_camera_schema")
	if not RiftProfile.same(rift,g.rift_camera.snapshot()) and not (portable_profile and g.get_meta(&"profile_import_staging",false)) and (not historical or not RiftProfile.verifies(g,rift,history._active_rift_witness)):return _fail("rift_camera_witness")
	var console:Variant=raw.get("console_state",{})
	if not ConsoleState.valid(console,bodies,raw.serial):return _fail("console_schema")
	if _canon(console)!=_canon(g.notebook.terminal.snapshot()) and not (portable_profile and g.get_meta(&"profile_import_staging",false)):return _fail("unsupported_console_change")
	if portable_profile and not g.alchemy.ghost.valid_profile(raw.get("profile_ghost",{}),raw):return _fail("portable_ghost_schema")
	if portable_profile and not g.alchemy.sink.valid_profile(raw.get("profile_sink",{}),raw,self):return _fail("portable_sink_schema")
	var stamp:Variant=raw.get("profile_stamp",StampProfile.empty_state())
	if portable_profile and (not StampProfile.validate(stamp,raw) or _canon(stamp.slot)!=_canon(g.module_bank.stamp_slot())):return _fail("portable_stamp_schema")
	var maples:Variant=raw.get("profile_maples",MapleProfile.default_state(w))
	if portable_profile and not MapleProfile.valid(w,maples):return _fail("portable_maple_schema")
	var maple_plan:Dictionary={}
	if not portable_profile:
		maple_plan=MapleHistory.plan(w,raw.get("temporal_maples"),historical,history._active_maple_witness)
		if maple_plan.is_empty():return _fail("temporal_maple_identity_or_state")
	var doors:Variant=raw.get("profile_door",DoorProfile.empty_state(raw.region))
	if portable_profile and not DoorProfile.validate(doors,raw):return _fail("portable_door_schema")
	var door_plan:Dictionary={}
	if not portable_profile:
		door_plan=DoorHistory.plan(g.door_runtime,raw.get("temporal_doors",DoorHistory.empty_state(raw.region)),raw,historical)
		if door_plan.is_empty():return _fail("temporal_door_topology")
		doors=door_plan.state
	if not player.has_all(["instance","position","velocity","yaw","size","size_goal","size_velocity","health","mana","stamina","speed","gravity","phase","amount","sprint","air","color","color_strength"]) or not _numbers(player,["yaw","speed","gravity","phase","amount","sprint","air","color_strength"]) or not player.color is String or not Color.html_is_valid(player.color):return _fail("player_schema")
	# Absent version-1 records mean a known tool had not yet been rendered/equipped.
	# Never bypass missing historical records, grounded extras, or special custody.
	var materialized:Dictionary={}
	for id:String in artifacts:
		if not g.inventory.records.has(id):return _fail("roster")
	for id:String in g.inventory.records:
		if artifacts.has(id):continue
		var r:Dictionary=g.inventory.records[id]
		var keep_door:bool=id=="luna-door" and not portable_profile and historical and door_plan.get("lazy_root",false)
		if keep_door:
			# Earlier absent native door was still logically in inventory.
			# The real current root has already passed DoorHistory capture;
			# its current transform is only an invisible cache, not claimed
			# as a past world pose. No spawned or grounded substitute.
			if r.carried:
				if not _lazy_carried_record(id,r,true):return _fail("door_cache_ownership")
			elif g.door_runtime.root_row.get("body")!=r.body:return _fail("door_cache_ownership")
		elif not _lazy_carried_record(id,r):return _fail("roster")
		var cached:=_artifact_snapshot(r)
		if keep_door:
			cached.carried=true;cached.velocity=vec(Vector3.ZERO);cached.angular=vec(Vector3.ZERO)
		materialized[id]={"state":cached,"model":r.model.get_instance_id(),"rid":r.body.get_rid(),"door_cache":keep_door}
	if not materialized.is_empty():
		# Only the separately validated apply plan retains the live hidden cache.
		# The immutable historical row remains untouched, including its roster.
		raw=raw.duplicate(true);artifacts=raw.artifacts
		for id:String in materialized:artifacts[id]=materialized[id].state
	if not raw.fauna_order is Array or raw.fauna_order.size()!=bodies.size():return _fail("roster_order")
	var seen:Dictionary={}
	for id in raw.fauna_order:
		if not id is String or not bodies.has(id) or seen.has(id):return _fail("roster_order")
		seen[id]=true
	var lake_fauna_plan:Dictionary={}
	if not portable_profile:
		lake_fauna_plan=LakeFauna.plan(g,raw,historical,history._active_lake_fauna_witness)
		if lake_fauna_plan.is_empty():return _fail("lake_fauna_identity")
	var catalog_plan:Dictionary={}
	if not portable_profile:
		catalog_plan=CatalogHistory.plan(g,raw,historical,history._active_catalog_witness)
		if catalog_plan.is_empty():return _fail("catalog_history_identity")
	var module_plan:Dictionary={}
	if not portable_profile:
		module_plan=ModuleHistory.plan(g,raw,historical,history._active_module_witness,catalog_plan)
		if module_plan.is_empty():return _fail("unsupported_module_or_mode_change")
	elif _canon(raw.module_stock)!=_canon(g.module_bank.stock()):return _fail("unsupported_module_or_mode_change")
	var creating:Array[String]=[];var removing:Array[String]=[]
	for id:String in bodies:
		if g.foxes.has(id):continue
		if not bodies[id] is Dictionary:return _fail("roster")
		# A portable profile is not an in-world rewind. Its isolated,
		# explicitly validated roster may have real printed fauna in either
		# authored region. The ordinary temporal law stays same-region.
		var address:String=history.address(read_vec(bodies[id].get("position"))) if portable_profile or not catalog_plan.is_empty() and catalog_plan.creating.has(id) else raw.region
		var retained:bool=not module_plan.is_empty() and module_plan.recovering.has(id)
		var ordinary_row:Dictionary=bodies[id].duplicate(true)
		if retained:ordinary_row.components={}
		if not (_ordinary_catalog(id,ordinary_row,address,portable_profile) and (portable_profile or not catalog_plan.is_empty() and catalog_plan.creating.has(id)) or portable_profile and (_ordinary_copy(id,bodies[id],address,true) or _ordinary_console(id,ordinary_row,address,console,raw.serial,true))) or (raw.module_phases.has(id) and not retained) or (is_instance_valid(g.get_node_or_null(NodePath(id))) and not retained):return _fail("roster")
		if retained:
			if not catalog_plan.has("retained"):catalog_plan.retained={}
			catalog_plan.retained[id]=true
		creating.append(id)
	for id:String in g.foxes:
		if bodies.has(id):continue
		var b:RigidBody3D=g.foxes[id]
		var later_module_print:bool=not module_plan.is_empty() and module_plan.retiring.has(id)
		var ordinary_row:=_fauna_snapshot(b)
		# Only the separately proved real later module print may have its
		# module component ignored for this *schema* check. The actual
		# native token remains installed until the transaction commit.
		if later_module_print:ordinary_row.components={}
		if not (_ordinary_catalog(id,ordinary_row,history.address(b.global_position)) and (portable_profile or not catalog_plan.is_empty() and catalog_plan.removing.has(id)) or portable_profile and _authored_profile_removal(b,id,raw) or not lake_fauna_plan.is_empty() and lake_fauna_plan.removing.has(id) and _ordinary_copy(id,_fauna_snapshot(b),history.address(b.global_position))) or (g.module_bank.phases.has(id) and not later_module_print) or b==g.capsule:return _fail("roster")
		removing.append(id)
	if (not creating.is_empty() or not removing.is_empty()) and (not is_instance_valid(g.catalog) or bodies.size()>g.catalog.LIMIT):return _fail("roster")
	if player.instance!=str(w.canonical_luna.get_instance_id()) or raw.wand_duplicate!=g.wands.duplicate_exists:return _fail("identity")
	if not _compatible_extensions(raw,creating,removing,historical):return _fail("unsupported_extension_change")
	var statuses:Variant=raw.get("temporary_statuses",{})
	if not statuses is Dictionary:return _fail("status_schema")
	var live_statuses:Dictionary=_status_capture().rows
	# Structural body reconstruction remains independent; a timed lease
	# is allowed only on identities present in both physical plans.
	for id:String in creating:
		if statuses.has(id):return _fail("status_identity")
	for id:String in removing:
		if live_statuses.has(id):return _fail("status_identity")
	for id in statuses:
		if not id is String:return _fail("status_schema")
		if id.begins_with("@"):
			var target:=_target_hero_status(raw,id)
			var active_key:String="@"+str(raw.get("body_control",{}).get("active","LUNA"))
			if target.is_empty() or not _valid_status(statuses[id],true) or not _has_lease(statuses[id]) or not number(target.health) or target.health<=0. or (id!=active_key and not _passive_status(statuses[id])):return _fail("status_schema")
			if statuses[id].has("scale_lease") and not _valid_scale_lease(statuses[id].scale_lease,target.goal,_scale_limits(w.canonical_luna,true)):return _fail("status_schema")
			continue
		if not bodies.has(id) or not g.foxes.has(id) or not bodies[id] is Dictionary or not bodies[id].get("parameters") is Dictionary or not _valid_status(statuses[id]):return _fail("status_schema")
		var status:Dictionary=statuses[id]
		var state:Dictionary=bodies[id]
		if status.has("nap") and g.foxes[id].species!="fox":return _fail("status_schema")
		if not bool(state.get("parameters",{}).get("alive",false)) or not _has_lease(status):return _fail("status_schema")
		if (status.has("wet") or status.has("chill")) and (state.has("burned") or state.has("frozen")):return _fail("status_schema") # ordinary elemental transients are not part of this schema
		if status.has("scale_lease") and not _valid_scale_lease(status.scale_lease,state.get("goal"),_scale_limits(g.foxes[id],false)):return _fail("status_schema")
	var pocket_plan:=_pocket_plan(raw.get("pockets",{}),raw.get("temporal_pockets"),historical,portable_profile)
	if pocket_plan.is_empty():return _fail("unsupported_pocket_change")
	if not g.alchemy.item_glow.valid_snapshot(raw.get("item_glows",ItemGlow.empty_state()),artifacts,pocket_plan.rows):return _fail("item_glow_schema")
	if not WandAuthority.valid(raw.get("wand_authority",{}),raw):return _fail("wand_authority_schema")
	if _canon(raw.get("wand_authority",{}))!=_canon(g.wands.authority_snapshot()):return _fail("unsupported_wand_authority_change")
	var same_wand:bool=_canon(raw.wand_modes)==_canon(g.wands.modes) and _canon(raw.get("wand_upgrade",{}))==_canon(g.wands.upgrade_witness)
	if not same_wand and (portable_profile or not historical or not g.wands.can_rewind_upgrade(raw)):return _fail("unsupported_module_or_mode_change")
	var luna_motion_plan:Dictionary={}
	if not portable_profile:
		luna_motion_plan=LunaMotion.plan(w,player,raw.get("temporal_luna_motion"),historical,history._active_luna_witness,w.canonical_luna)
		if luna_motion_plan.is_empty():return _fail("temporal_luna_motion")
	var clock:Dictionary=raw.clock
	if not clock.has_all(["seconds","minute","rate","effective","affects_luna"]) or not clock.get("superposition",false) is bool:return _fail("clock_schema")
	if not bound(clock.seconds,0.,1.e12) or not bound(clock.minute,0.,1440.) or not bound(clock.rate,0.,8.) or not bound(clock.effective,0.,8.) or not clock.affects_luna is bool:return _fail("clock")
	if bool(clock.get("superposition",false)) and (not portable_profile or not is_equal_approx(float(clock.rate),8.)):return _fail("superposition_clock")
	var stopped:bool=float(clock.rate)==0.
	if stopped and float(clock.effective)!=0. or not stopped and (float(clock.rate)<.10 or float(clock.effective)<.10):return _fail("clock")
	var luna_base:Variant=clock.get("luna_base",clock.effective if clock.affects_luna else 1.)
	if not bound(luna_base,0. if stopped else .000001,8.) or float(luna_base)>float(clock.rate if clock.affects_luna else 1.)+.00001:return _fail("clock")
	if stopped and not is_equal_approx(float(luna_base),0. if clock.affects_luna else 1.):return _fail("clock")
	if _has_tempo(statuses) and (not clock.has("luna_base") or not is_equal_approx(float(clock.effective),float(clock.rate)) or not is_equal_approx(float(luna_base),float(clock.rate if clock.affects_luna else 1.))):return _fail("clock")
	if not bound(player.size,.55,1.55) or not bound(player.size_goal,.55,1.55) or not number(player.size_velocity) or not bound(player.get("max_health",100.),1.,200.) or float(player.get("max_health",100.))!=floorf(float(player.get("max_health",100.))) or not bound(player.get("map_zoom",0),0.,3.) or float(player.get("map_zoom",0))!=floorf(float(player.get("map_zoom",0))) or not bound(player.health,0.,float(player.get("max_health",100.))) or not bound(player.mana,0.,100.) or not bound(player.stamina,0.,100.) or not read_vec(player.velocity).is_finite():return _fail("player")
	var magic:=Magic.new(true)
	if not magic.restore(raw.wand) or raw.wand_retained not in ["wand","wand-copy"] or magic.retained!=(Pair.DUPLICATE if raw.wand_retained=="wand-copy" else Pair.ORIGINAL):return _fail("wand_profile")
	if raw.active_tool not in Tools.IDS or not bound(raw.gravity_index,0.,g.GRAVITY_STRENGTHS.size()-1):return _fail("selection")
	var clone_plan:Dictionary={}
	if not portable_profile:
		clone_plan=CloneHistory.plan(w,raw.get("temporal_clones",CloneHistory.empty_state()),raw.lake_serial,historical)
		if clone_plan.is_empty():return _fail("temporal_clone_identity")
	var excluded:Array[RID]=[w.canonical_luna.get_rid()]
	excluded.append_array(g.alchemy.supports.rids())
	for b:RigidBody3D in g.foxes.values():excluded.append(b.get_rid())
	for b:Node3D in w.lake.clones.values():excluded.append(b.get_rid())
	for row:Dictionary in g.door_runtime.ends:excluded.append(row.body.get_rid())
	for tree:Node3D in w.maples.values():excluded.append(tree.get_rid())
	for r:Dictionary in g.inventory.records.values():excluded.append(r.body.get_rid())
	for r:Dictionary in g.pockets.records.values():excluded.append(r.body.get_rid())
	for dead:Dictionary in g.pockets.retired.values():excluded.append(dead.row.body.get_rid())
	var planned:Array[Dictionary]=[]
	g.alchemy.supports.append_geometry(raw.get("alchemy_supports",[]),planned)
	var p:=read_vec(player.position)
	var original_region:Variant=raw.region
	var controls:Dictionary={};var selected_motion:Dictionary={}
	if raw.has("body_control"):
		var clone_rows:Variant=raw.get("profile_clones",{}) if portable_profile else clone_plan.state
		if not clone_rows is Dictionary or not ControlProfile.valid(raw.body_control,player,clone_rows,raw.region):return _fail("body_control_schema")
		controls=raw.body_control.duplicate(true);original_region=controls.rows.LUNA.region
		if not portable_profile:
			if historical:
				if not ControlProfile.verifies(controls,history._active_control_witness,w.canonical_luna,clone_plan.instances):return _fail("body_control_witness")
			elif ControlProfile._fingerprint(controls)!=ControlProfile._fingerprint(ControlProfile.capture(w)):return _fail("body_control_unwitnessed")
			if controls.active!="LUNA":
				var target:CharacterBody3D=w.lake.control_foundation.body(controls.active)
				var fields:=_clone_motion_fields(clone_rows.rows[controls.active],controls.rows[controls.active])
				if not is_instance_valid(target):
					if not historical or controls.active not in clone_plan.creating:return _fail("selected_motion_identity")
					selected_motion=LunaMotion.plan_recreated(w,fields,raw.get("temporal_selected_motion"),history._active_clone_motion_witness,clone_plan.instances[controls.active])
				else:selected_motion=LunaMotion.plan(w,fields,raw.get("temporal_selected_motion"),historical,history._active_clone_motion_witness,target)
				if selected_motion.is_empty():return _fail("selected_motion")
			elif raw.has("temporal_selected_motion"):return _fail("selected_motion_identity")
	elif raw.has("temporal_selected_motion"):return _fail("selected_motion_identity")
	if not p.is_finite() or history.address(p)!=original_region:return _fail("player_region")
	var factor:float=float(player.size)*w.BASE_SCALE/1.05
	if not luna_motion_plan.is_empty() and not luna_motion_plan.grounded:
		# Airborne history has no supporting floor-contact tolerance: probe
		# the true native capsule at the exact intended transform.
		var air_shape:=CapsuleShape3D.new();air_shape.radius=.21*factor;air_shape.height=1.42*factor
		var air_center:=p+Vector3.UP*(air_shape.height*.5)
		var air_size:=Vector3(air_shape.radius*2.,air_shape.height,air_shape.radius*2.)
		if not _position(p) or not _add_geometry(planned,air_shape,Transform3D(Basis.IDENTITY,air_center),AABB(air_center-air_size*.5,air_size),excluded):return _fail("player_geometry")
	elif not _capsule_geometry(planned,p,.21*factor,1.42*factor,excluded):return _fail("player_geometry")
	var stored_ids:Array[String]=[]
	var normalized:Dictionary={}
	for id:String in bodies:
		if not bodies[id] is Dictionary:return _fail("fauna_schema")
		var b:RigidBody3D=g.foxes.get(id,module_plan.get("recovering",{}).get(id));var state:Dictionary=bodies[id]
		if not state.has_all(["instance","species","position","velocity","angular","yaw","parameters","components","roles","tags","size","goal","spring","hp","stored","color","hue","phase","phase_time","wander_dir","wander_timer","rng","grace","comic_grace"]) or not state.parameters is Dictionary or not _numbers(state,["yaw","hue","phase","phase_time","wander_timer","grace","comic_grace"]) or not state.color is String or not Color.html_is_valid(state.color) or not state.rng is String or not state.rng.is_valid_int() or not read_vec(state.position).is_finite() or not read_vec(state.wander_dir).is_finite():return _fail("fauna_schema")
		# Existing bodies preserve their actual process identity. A truly
		# absent catalog form is validated against the independent schema,
		# not against an invented RID or a hidden substitute physical body.
		if not state.instance is String or not state.instance.is_valid_int():return _fail("identity")
		if is_instance_valid(b) and (state.instance!=str(b.get_instance_id()) or state.species!=b.species or not _same_spawn_origin(b,state)):return _fail("identity")
		var record:RefCounted=b.record if is_instance_valid(b) else _catalog_defaults(id,state.species)
		var registry:RefCounted=b.parameters if is_instance_valid(b) else Params.new()
		if (_canon(state.components)!=_canon(record.get_components()) and (module_plan.is_empty() or not module_plan.changes.has(id))) or _canon(state.roles)!=_canon(record.get_stored_roles()) or _canon(state.tags)!=_canon(record.get_tags()):return _fail("unsupported_components")
		if not _same_keys(state.parameters,record.parameters):return _fail("parameters")
		if state.species=="fox":
			if not bound(state.get("model_style"),0.,4.) or not bound(state.get("face_style"),0.,5.):return _fail("fauna_visual")
			if is_instance_valid(b) and (b.model.body_variant!=int(state.model_style) or b.model.face_variant!=int(state.face_style)):return _fail("unsupported_visual_change")
		var params:Dictionary={}
		for key:String in state.parameters:
			var value:Variant=state.parameters[key]
			# JSON decodes integers as floats. Use authoritative entity
			# normalizer, not unvalidated dictionary replacement.
			if record.parameters[key] is Color and value is String:value=Color.html(value)
			if record.parameters[key] is int and number(value) and floorf(float(value))==float(value):value=int(value)
			var n:Dictionary=registry.normalize(state.species,key,value)
			if not n.get("ok",false):return _fail("parameter_"+key)
			params[key]=float(value) if record.parameters[key] is float else n.value
		if state.has("life_suspended") and (not bound(state.life_suspended,.000000001,DoseProfile.DORMANT_LIMIT) or params.alive or not number(state.get("hp")) or float(state.hp)<=0.):return _fail("life_suspended")
		if not Pursuit.valid_state(state.get("attack_cycle",{"phase":"","remaining":0.})):return _fail("attack_cycle")
		if not state.get("attack_cycle",{}).get("phase","").is_empty() and (params.behavior_mode!="ATTACK" or not params.ai_enabled or state.stored):return _fail("attack_cycle")
		normalized[id]=params
		var spec:Dictionary=registry.get_spec(state.species,"size")
		if not bound(state.size,float(spec.min),float(spec.max)) or not bound(state.goal,float(spec.min),float(spec.max)) or not number(state.spring) or not bound(state.hp,0.,float(params.max_health)) or not state.stored is bool or not read_vec(state.velocity).is_finite() or not read_vec(state.angular).is_finite():return _fail("fauna")
		if state.stored:
			stored_ids.append(id);continue
		var radius:float=Fox.radius_for(state.species)*float(state.size)
		var height:float=Fox.height_for(state.species)*float(state.size)
		if not _capsule_geometry(planned,read_vec(state.position),radius,height,excluded):return _fail("fauna_geometry")
	if stored_ids.size()>1 or (stored_ids.is_empty() and raw.capsule!="") or (not stored_ids.is_empty() and raw.capsule!=stored_ids[0]):return _fail("capsule_custody")
	for id:String in artifacts:
		if not artifacts[id] is Dictionary:return _fail("artifact_schema")
		var state:Dictionary=artifacts[id];var r:Dictionary=g.inventory.records[id]
		if not state.has_all(["instance","carried","position","rotation","velocity","angular","last_support"]):return _fail("artifact_schema")
		if state.instance!=str(r.body.get_instance_id()) or not state.carried is bool:return _fail("artifact_identity")
		if not read_vec(state.position).is_finite() or not read_vec(state.rotation).is_finite() or not read_vec(state.velocity).is_finite() or not read_vec(state.angular).is_finite():return _fail("artifact_state")
		if r.has("legacy_wand_height"):
			if not number(state.get("wand_envelope")) or not is_equal_approx(float(state.wand_envelope),float(r.collider.shape.size.y)):return _fail("wand_envelope")
		elif state.has("wand_envelope"):return _fail("artifact_envelope")
		if state.carried:continue
		if id=="luna-door" and not doors.root.is_empty():continue
		var at:=read_vec(state.position)
		if not _position(at):return _fail("artifact_position_"+id)
		var box:=BoxShape3D.new();box.size=(r.collider.shape.size-Vector3.ONE*.016).max(Vector3.ONE*.02)
		# Permit only the actual upward surface supporting the native box.
		# A tilted wand can contact a triangulated floor at a corner; its
		# resting shape is not a forbidden wall overlap. The probe ignores
		# that one support RID only when its height agrees with the real
		# bottom within the solver's contact tolerance. Other geometry
		# remains blocking, and pair bounds use the real, unlifted pose.
		var tr:=Transform3D(Basis.from_euler(read_vec(state.rotation)),at)
		var bounds:=tr*AABB(-box.size*.5,box.size)
		# A lake wand below the authoritative solid bathymetry is not a
		# legitimate airborne state. In particular never certify a portable
		# tunnel/fallback transient as an actual rest or replay witness.
		if r.has("legacy_wand_height") and at.x>20.:
			var ground:float=w.lake.cave.height_at(Vector2(at.x,at.z),-99.)
			if ground> -98. and at.y<ground-.045:return _fail("artifact_below_floor_"+id)
		var local_excluded:Array[RID]=excluded.duplicate()
		var ray:=PhysicsRayQueryParameters3D.create(Vector3(at.x,bounds.end.y+.16,at.z),Vector3(at.x,bounds.position.y-.12,at.z),1|2|8)
		ray.exclude=excluded
		var support:=w.get_world_3d().direct_space_state.intersect_ray(ray)
		if not support.is_empty() and support.collider is StaticBody3D and (support.normal as Vector3).y>.7 and absf(float(support.position.y)-bounds.position.y)<=.10:
			local_excluded.append(support.rid)
		if not _add_geometry(planned,box,tr,bounds,local_excluded):return _fail("artifact_geometry_"+id)

	if not _pocket_geometry(pocket_plan,planned,excluded):return _fail("pocket_geometry")
	if not portable_profile and not CloneProfile.geometry(self,clone_plan.state,planned,excluded):return _fail("temporal_clone_geometry")
	if not portable_profile and not DoorProfile.geometry(self,doors,planned,excluded):return _fail("temporal_door_geometry")
	if not portable_profile and not MapleProfile.geometry(self,maple_plan.state,planned,excluded):return _fail("temporal_maple_geometry")
	if portable_profile:
		var clones:Variant=raw.get("profile_clones",CloneProfile.empty_state())
		if not CloneProfile.validate(clones,raw.lake_serial,w.lake.MAX_LUNA):return _fail("portable_clone_schema")
		if not CloneProfile.geometry(self,clones,planned,excluded):return _fail("portable_clone_geometry")
		if not DoorProfile.geometry(self,doors,planned,excluded):return _fail("portable_door_geometry")
		if not MapleProfile.geometry(self,maples,planned,excluded):return _fail("portable_maple_geometry")
	var retained:String=raw.wand_retained
	if raw.wand_duplicate and (not artifacts.has("wand") or not artifacts.has("wand-copy") or (not portable_profile and not artifacts[retained].carried) or artifacts["wand-copy" if retained=="wand" else "wand"].carried):return _fail("wand_custody")
	# Active selected slot may be currently grounded; this is legitimate
	# only if its physical record already exists (no hidden new instance).
	var active:String=retained if raw.active_tool=="wand" else raw.active_tool
	if not artifacts.has(active):return _fail("uninstantiated_active_tool")
	return {"raw":raw,"normalized":normalized,"magic":magic,"creating":creating,"removing":removing,"materialized":materialized,"pockets":pocket_plan,"clones":clone_plan,"doors":door_plan,"portals":portal_plan,"maples":maple_plan,"luna_motion":luna_motion_plan,"controls":controls,"selected_motion":selected_motion,"lake_fauna":lake_fauna_plan,"catalog":catalog_plan,"modules":module_plan}

func _rigid_pose(b:RigidBody3D,at:Vector3,rotation:Vector3,v:Vector3,angular:Vector3):
	if b.has_method("reset_rest"):b.reset_rest()
	var tr:=Transform3D(Basis.from_euler(rotation),at)
	b.global_transform=tr;b.linear_velocity=v;b.angular_velocity=angular
	PhysicsServer3D.body_set_state(b.get_rid(),PhysicsServer3D.BODY_STATE_TRANSFORM,tr)
	PhysicsServer3D.body_set_state(b.get_rid(),PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY,v)
	PhysicsServer3D.body_set_state(b.get_rid(),PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY,angular)
	b.reset_physics_interpolation()
func _apply(plan:Dictionary):
	var raw:Dictionary=plan.raw;var clock:Dictionary=raw.clock
	g.cancel_pointer();g._retire_held();g.held_name="";g.tool_show=0.;g.tool_blend=0.
	if g.camera_runtime.region()!=raw.region:
		# The entire destination is already resident in this world, and
		# preflight validated its actual geometry. Reframe the existing
		# region like a genuine portal, not travel() which resets Luna.
		w.lake.arrive_via_portal(w.lake.cave if raw.region=="DUPLICATION_LAKE" else w.lake.meadow)
		g.camera_runtime.return_to_luna()
		# History only samples FOLLOW. Do not trigger the ordinary first
		# visit opening-shot lock when this is an actual historical return.
		g.camera_runtime.previous_region=raw.region
	g.world_clock._rate=float(clock.rate);g.world_clock._superposition=bool(clock.get("superposition",false));g.world_clock._effective_rate=float(clock.effective);g.world_clock.world_seconds=float(clock.seconds);g.world_clock.day_minute=float(clock.minute);g.world_clock.affects_luna=clock.affects_luna;g.world_clock._luna_base_rate=float(clock.get("luna_base",clock.effective if clock.affects_luna else 1.))
	g.gravity_index=int(raw.gravity_index);g.gravity_groups=raw.gravity_groups.duplicate(true);g.reverse_pull_threshold=float(raw.get("reverse_pull_threshold",3.))
	var player:Dictionary=raw.player
	var original:CharacterBody3D=w.canonical_luna
	var native:RefCounted=w.canonical_luna_state
	var model:Node3D=native.model_for(original)
	var shape_node:CollisionShape3D=native.collider_for(original)
	native.physical_size=float(player.size);native.size_goal=float(player.size_goal);native.size_velocity=float(player.size_velocity)
	model.scale=Vector3.ONE*(w.BASE_SCALE*native.physical_size)
	var shape:=shape_node.shape as CapsuleShape3D;shape.radius=.21*native.physical_size*w.BASE_SCALE/1.05;shape.height=1.42*native.physical_size*w.BASE_SCALE/1.05
	shape_node.position.y=shape.height*.5
	original.global_position=read_vec(player.position);original.velocity=read_vec(player.velocity);original.reset_physics_interpolation()
	if not plan.luna_motion.is_empty():native.history_contact_pending=-1 if original.is_on_floor()==bool(plan.luna_motion.grounded) else int(plan.luna_motion.grounded)
	model.rotation.y=float(player.yaw);model.reset_motion()
	native.phase=float(player.phase);native.amount=float(player.amount);native.sprint=float(player.sprint);native.air=float(player.air)
	var mat:ShaderMaterial=model.rig.get_node("body").material_override
	mat.set_shader_parameter("fabric_tint",Color.html(player.color));mat.set_shader_parameter("recolor_strength",float(player.color_strength))
	native.max_health=float(player.get("max_health",100.));native.health=float(player.health);native.speed=float(player.speed);native.gravity_scale=float(player.gravity)
	g.hud.hud.zoom_steps=int(player.get("map_zoom",0));g.mana=float(player.mana);g.stamina=float(player.stamina)
	native.jump_queued=false;native.magic_jump_kind=-1;native.last_input=Vector2.ZERO;native.portal_flight=0.;g.click_goal=Vector3.INF;g.click_run=false
	if not plan.selected_motion.is_empty():
		var selected:RefCounted=w.active_luna_state()
		selected.history_contact_pending=-1 if w.player.is_on_floor()==bool(plan.selected_motion.grounded) else int(plan.selected_motion.grounded)
		selected.jump_queued=false;selected.magic_jump_kind=-1;selected.last_input=Vector2.ZERO;selected.portal_flight=0.

	g.capsule=null
	for id:String in raw.fauna:
		var state:Dictionary=raw.fauna[id];var b:RigidBody3D=g.foxes[id]
		b.record.parameters=plan.normalized[id].duplicate(true);b.hp=int(state.hp);b.life_suspended_remaining=float(state.get("life_suspended",0.));b.size_goal=float(state.goal);b.size_velocity=float(state.spring);b._write_size(float(state.size))
		StopMotion.discard(b);b._world_restore_pending.clear();b.stored=state.stored;b.held=false;b.freeze=b.stored;b.collision_layer=0 if b.stored else 4;b.collision_mask=0 if b.stored else MASK;b.visible=not b.stored
		b.set_time_pace(float(clock.effective)*_tempo_factor(raw.get("temporary_statuses",{}),id));b.gravity_multiplier=g.gravity_for("AFFECTS_CREATURES" if bool(b.get_parameter("alive")) else "AFFECTS_OBJECTS");b._sync_physics()
		var at:=read_vec(state.position);var vel:Vector3=read_vec(state.velocity)*b.time_pace;var ang:Vector3=read_vec(state.angular)*b.time_pace
		_rigid_pose(b,at,Vector3.ZERO,vel,ang);b.previous=at
		if b.time_pace<=0.:StopMotion.restore_stopped(b,read_vec(state.velocity),read_vec(state.angular),not b.stored)
		elif not b.stored:b._world_restore_pending={"position":at,"velocity":vel,"angular":ang};b.sleeping=false
		b.phase=float(state.phase);b.phase_time=float(state.phase_time);b.wander_dir=read_vec(state.wander_dir);b.wander_timer=float(state.wander_timer);b.rng.state=str(state.rng).to_int()
		b._portal_grace=float(state.grace);b.comic_nudge_grace=float(state.comic_grace);b.model.rotation.y=float(state.yaw);b.model.reset_motion()
		b.pursuit.restore(state.get("attack_cycle",{"phase":"","remaining":0.}))
		b.paint_color=Color.html(state.color);b.color_from=b.paint_color;b.color_progress=1.;b.remote_hue=float(state.hue);b.model.set_fur_color(b.paint_color,1. if b.remote_hue>=0. else 0.)
		if b.stored:g.capsule=b
	_apply_statuses(_stage_status_rows(raw));g.alchemy.mist.restore(raw.get("mist_clouds",[]));g.alchemy.supports.restore([]);g.alchemy.garden.restore(raw.get("garden",{}));g.alchemy.supports.restore(raw.get("alchemy_supports",[]));g.alchemy.puddles.set_stage_heroes(_target_hero_keys(raw));g.alchemy.puddles.restore(raw.get("potion_puddles",[]))
	g.alchemy.configure_clock()
	g.wands.magic=plan.magic;g.wands.retained_body=raw.wand_retained;g.wands.modes=raw.wand_modes.duplicate(true);g.wands.upgrade_witness=raw.get("wand_upgrade",{}).duplicate(true)
	for id:String in raw.artifacts:
		var state:Dictionary=raw.artifacts[id];var r:Dictionary=g.inventory.records[id];var b:RigidBody3D=r.body
		r.carried=state.carried;r.pace=float(clock.effective);r.last_support=read_vec(state.last_support)
		var anchored:bool=id=="luna-door" and not plan.doors.is_empty() and not plan.doors.state.root.is_empty()
		if not anchored:g.inventory.park(id,r.model)
		StopMotion.discard(b)
		b.freeze=r.carried or anchored;b.collision_layer=0 if r.carried else 4;b.collision_mask=0 if r.carried else MASK;b.visible=not r.carried;r.model.visible=not r.carried
		_rigid_pose(b,read_vec(state.position),read_vec(state.rotation),read_vec(state.velocity)*r.pace,read_vec(state.angular)*r.pace)
		if float(r.pace)<=0. and not r.carried and not anchored:StopMotion.restore_stopped(b,read_vec(state.velocity),read_vec(state.angular),true)
		elif not r.carried and not anchored:b.sleeping=false
	if not plan.doors.is_empty():DoorHistory.apply(g.door_runtime,plan.doors)
	if not plan.portals.is_empty():PortalHistory.apply(g.portals,plan.portals)
	if not plan.maples.is_empty():MapleHistory.apply(w,plan.maples)
	g.inventory.sync_field()
	_apply_pockets(plan.pockets,float(clock.effective))
	g.alchemy.item_glow.restore(raw.get("item_glows",ItemGlow.empty_state()))
	for b:RigidBody3D in g.foxes.values():
		b.gravity_multiplier=g.gravity_for("AFFECTS_CREATURES" if bool(b.get_parameter("alive")) else "AFFECTS_OBJECTS");b._sync_physics()
	g.active_tool=raw.active_tool;g.wands.present_profile();g._ensure_held()
	g.rift_camera.apply_snapshot(raw.get("rift_camera",{}),raw.region,bool(g.get_meta(&"profile_import_staging",false)))
	if is_instance_valid(g.catalog):g.catalog.last_id=str(raw.get("catalog_last_id",""))
	if not plan.catalog.is_empty():CatalogHistory.install(g,plan.catalog)
	g.cooldowns.clear()
	for k in raw.cooldowns:g.cooldowns[int(k)]=float(raw.cooldowns[k])
	if raw.has("deleted_authored"):g.profile_deleted_authored=raw.deleted_authored.duplicate(true)
	g.serial=int(raw.serial);g.notebook.terminal.apply_snapshot(raw.get("console_state",{}));w.lake.serial=int(raw.lake_serial);w.lake.fauna_count=int(raw.lake_fauna_count);w.lake.cooldowns=raw.lake_cooldowns.duplicate(true);w.lake.global_cooldown=float(raw.lake_global_cooldown);w.lake.rng.state=str(raw.lake_rng).to_int()
	if not plan.modules.is_empty():g.module_bank.temporal_install(plan.modules)
	else:g.module_bank.phases=raw.module_phases.duplicate(true)
	g.hud.select_tool(g.active_tool);g.hud.set_gravity_index(g.gravity_index);g.hud.set_ball_occupied(is_instance_valid(g.capsule));g.hud.projection.carried=g.inventory.carried("wand");g.hud.hud.queue_redraw()
	if "tama_runtime" in g and is_instance_valid(g.tama_runtime):g.tama_runtime.refresh_appearance()
	g.hud.set_status([g.health,g.mana,g.stamina],[g.max_health,100.,100.]);g.hud.set_time(g.world_clock.minute_of_day())
	for id in Magic.MEADOWS_SPELLS.size():g.hud.set_spell_cooldown(id,float(g.cooldowns.get(id,0.)))
	if not plan.luna_motion.is_empty() and not plan.luna_motion.pose.is_empty():LunaMotion.apply(w,plan.luna_motion.pose,w.canonical_luna)
	if not plan.selected_motion.is_empty() and not plan.selected_motion.pose.is_empty():
		if plan.selected_motion.get("recreated",false):
			# Bind the already validated authored pose to the newly allocated
			# real rig, not a recycled historical RID. Raw history is untouched.
			plan.selected_motion.pose.identity=LunaMotion.identity(w,w.player)
		LunaMotion.apply(w,plan.selected_motion.pose,w.player)
# Stage new nodes off-tree only after BOTH complete physical plans
# validate. Their fresh real RID is allocated by Godot, never copied
# from the historical witness. Removed live nodes are parked, not
# freed, until success, so rollback can retain their true identities.
func _prepare_structure(plan:Dictionary)->Dictionary:
	var created:Dictionary={};var recovered:Dictionary={};var recovered_state:Dictionary={}
	for id:String in plan.creating:
		if not plan.modules.is_empty() and plan.modules.recovering.has(id):
			var old:RigidBody3D=plan.modules.recovering[id]
			recovered[id]=old
			recovered_state[id]={"snapshot":_fauna_snapshot(old),"parameters":old.record.parameters.duplicate(true),"pace":old.time_pace,"gravity":old.gravity_multiplier,"color_from":old.color_from,"color_progress":old.color_progress,"previous":old.previous,"sleeping":old.sleeping}
			continue
		var s:Dictionary=plan.raw.fauna[id]
		var b:=Fox.new();b.setup(id,w.player,plan.normalized[id],s.species)
		if b.record.id!=id or not _same_keys(b.record.parameters,plan.normalized[id]):
			b.free()
			for other:Node in created.values():other.free()
			return {}
		b.name=id;b.position=read_vec(s.position)
		if s.get("catalog_printed",false):b.set_meta(&"catalog_printed",true)
		else:
			b.set_meta(&"profile_spawn_origin",s.spawn_origin);b.set_meta(&"profile_spawn_parent",s.spawn_parent)
			if s.spawn_origin=="lake_copy":b.set_meta(&"profile_lake_copy_index",int(s.lake_copy_index))
		b.process_mode=Node.PROCESS_MODE_DISABLED
		created[id]=b
	return {"created":created,"recovered":recovered,"recovered_state":recovered_state,"parked":{},"order":g.foxes.keys().duplicate()}
func _install_structure(plan:Dictionary,tx:Dictionary):
	for id:String in plan.removing:
		var b:RigidBody3D=g.foxes[id]
		tx.parked[id]={"body":b,"process":b.process_mode}
		b.process_mode=Node.PROCESS_MODE_DISABLED;b.freeze=true;b.collision_layer=0;b.collision_mask=0;b.hide()
		if not plan.modules.is_empty() and plan.modules.retiring.has(id):
			# Release the canonical live token from this parked same body,
			# not by forgetting its registry entry. The validated module
			# rollback plan retains its exact original component and phase.
			b.record.set_component("ABILITY_SET",{"ids":[],"instances":{}})
		g.foxes.erase(id)
	for id:String in plan.creating:
		if tx.recovered.has(id):
			var old:RigidBody3D=tx.recovered[id]
			g.foxes[id]=old;old.process_mode=int(g.module_bank.catalog_death.process)
			continue
		var b:RigidBody3D=tx.created[id]
		var s:Dictionary=plan.raw.fauna[id]
		g.add_child(b);g.foxes[id]=b
		if b.species=="fox":
			b.set_body_style(int(s.model_style));b.model.set_face_variant(int(s.face_style))
		if not plan.catalog.is_empty() and plan.catalog.creating.has(id):CatalogHistory.adopt_recreated(g,b,plan.catalog.members[id])
		b.process_mode=Node.PROCESS_MODE_INHERIT
	_order_registry(plan.raw.fauna_order)
func _order_registry(order:Array):
	# Dictionary iteration order belongs to the actual sampled world:
	# preserve ordinary AI/picking order on both commit and rollback.
	var ordered:Dictionary={}
	for id:String in order:ordered[id]=g.foxes[id]
	g.foxes=ordered
func _rollback_structure(tx:Dictionary):
	for id:String in tx.recovered:
		var b:RigidBody3D=tx.recovered[id]
		g.foxes.erase(id);b.process_mode=Node.PROCESS_MODE_DISABLED;b.freeze=true;b.collision_layer=0;b.collision_mask=0;b.hide()
		b.record.set_component("ABILITY_SET",{"ids":[],"instances":{}})
		var old:Dictionary=tx.recovered_state[id];var s:Dictionary=old.snapshot
		b.record.parameters=old.parameters.duplicate(true);b.hp=int(s.hp);b.life_suspended_remaining=float(s.get("life_suspended",0.))
		b.size_goal=float(s.goal);b.size_velocity=float(s.spring);b._write_size(float(s.size))
		b.set_time_pace(float(old.pace));b.gravity_multiplier=float(old.gravity);b._sync_physics()
		_rigid_pose(b,read_vec(s.position),Vector3.ZERO,Vector3.ZERO,Vector3.ZERO);b.previous=old.previous;b.sleeping=old.sleeping
		b.phase=float(s.phase);b.phase_time=float(s.phase_time);b.wander_dir=read_vec(s.wander_dir);b.wander_timer=float(s.wander_timer);b.rng.state=str(s.rng).to_int()
		b._portal_grace=float(s.grace);b.comic_nudge_grace=float(s.comic_grace);b.model.rotation.y=float(s.yaw);b.model.reset_motion()
		b.pursuit.restore(s.get("attack_cycle",{"phase":"","remaining":0.}));b.paint_color=Color.html(s.color);b.color_from=old.color_from;b.color_progress=old.color_progress;b.remote_hue=float(s.hue);b.model.set_fur_color(b.paint_color,1. if b.remote_hue>=0. else 0.)
		b.linear_velocity=Vector3.ZERO;b.angular_velocity=Vector3.ZERO;b._world_restore_pending.clear()
	for id:String in tx.created:
		var b:RigidBody3D=tx.created[id]
		g.foxes.erase(id);b.process_mode=Node.PROCESS_MODE_DISABLED;b.freeze=true;b.collision_layer=0;b.collision_mask=0;b.hide();b.queue_free()
	for id:String in tx.parked:
		var row:Dictionary=tx.parked[id];var b:RigidBody3D=row.body
		g.foxes[id]=b;b.process_mode=row.process
	_order_registry(tx.order)
func _finish_structure(tx:Dictionary):
	for row:Dictionary in tx.parked.values():
		var b:RigidBody3D=row.body
		if is_instance_valid(b):b.queue_free()

func _matches(plan:Dictionary)->bool:
	var raw:Dictionary=plan.raw
	if not plan.catalog.is_empty() and not CatalogHistory.matches(g,plan.catalog):return false
	if not plan.modules.is_empty() and not ModuleHistory.matches(g,plan.modules):return false
	if not plan.lake_fauna.is_empty() and not LakeFauna.matches(g,plan.lake_fauna):return false
	if g.serial!=int(raw.serial) or w.lake.serial!=int(raw.lake_serial) or w.lake.fauna_count!=int(raw.lake_fauna_count) or str(w.lake.rng.state)!=raw.lake_rng or _canon(w.lake.cooldowns)!=_canon(raw.lake_cooldowns) or absf(w.lake.global_cooldown-float(raw.lake_global_cooldown))>.0001:return false
	if not plan.clones.is_empty() and not CloneHistory.matches(w,plan.clones):return false
	if not plan.doors.is_empty() and not DoorHistory.matches(g.door_runtime,plan.doors):return false
	if not plan.portals.is_empty() and not PortalHistory.matches(g.portals,plan.portals):return false
	if not plan.maples.is_empty() and not MapleHistory.matches(w,plan.maples):return false
	if not plan.luna_motion.is_empty() and not plan.luna_motion.pose.is_empty() and not LunaMotion.matches(w,plan.luna_motion.pose,w.canonical_luna):return false
	if not plan.selected_motion.is_empty() and not plan.selected_motion.pose.is_empty() and not LunaMotion.matches(w,plan.selected_motion.pose,w.player):return false
	if not plan.controls.is_empty() and not g.get_meta(&"profile_import_staging",false):
		if not plan.get("control_applied",false) or ControlProfile._fingerprint(ControlProfile.capture(w))!=ControlProfile._fingerprint(plan.controls) or history.address(w.player.global_position)!=raw.region:return false
	if history.address(w.canonical_luna.global_position)!=raw.get("body_control",{}).get("rows",{}).get("LUNA",{}).get("region",raw.region) or g.camera_runtime.region()!=raw.region or g.hud._location_id!=raw.region or w.stage!=(w.lake.cave if raw.region=="DUPLICATION_LAKE" else w.lake.meadow):return false
	if raw.has("deleted_authored") and _canon(g.profile_deleted_authored)!=_canon(raw.deleted_authored):return false
	if not _same_keys(raw.fauna,g.foxes) or g.foxes.keys()!=raw.fauna_order or _canon(raw.get("extensions",{}))!=_canon(_extension_fingerprint()) or _canon(raw.get("console_state",{}))!=_canon(g.notebook.terminal.snapshot()):return false
	if is_instance_valid(g.catalog) and g.catalog.last_id!=str(raw.get("catalog_last_id","")):return false
	var actual_statuses:=_status_capture()
	if actual_statuses.is_empty() or _canon(actual_statuses.rows)!=_canon(_stage_status_rows(raw)):return false
	if _canon(g.alchemy.mist.snapshot())!=_canon(raw.get("mist_clouds",[])):return false
	if _canon(g.alchemy.puddles.snapshot())!=_canon(raw.get("potion_puddles",[])):return false
	if not RiftProfile.same(g.rift_camera.snapshot(),raw.get("rift_camera",{})):return false
	if _canon(g.alchemy.garden.snapshot())!=_canon(raw.get("garden",{})):return false
	if _canon(g.alchemy.supports.snapshot())!=_canon(raw.get("alchemy_supports",[])):return false
	if not g.alchemy.supports.quiet():return false
	if _canon(g.alchemy.item_glow.snapshot())!=_canon(raw.get("item_glows",ItemGlow.empty_state())):return false
	if not is_equal_approx(g.world_clock.simulation_scale(),float(raw.clock.effective)) or not is_equal_approx(g.world_clock.luna_base_scale(),float(raw.clock.get("luna_base",raw.clock.effective if raw.clock.affects_luna else 1.))) or g.world_clock.affects_luna!=raw.clock.affects_luna or g.world_clock.superposition_active()!=bool(raw.clock.get("superposition",false)):return false
	if not is_equal_approx(g.world_clock._luna_local,_tempo_factor(actual_statuses.rows,_active_status_key())) or not is_equal_approx(g.world_clock._fauna_local_max,_max_fauna_tempo(actual_statuses.rows)):return false
	var native:RefCounted=w.canonical_luna_state
	if w.canonical_luna.global_position.distance_to(read_vec(raw.player.position))>.003 or absf(native.physical_size-float(raw.player.size))>.001 or g.active_tool!=raw.active_tool or absf(g.world_clock.world_seconds-float(raw.clock.seconds))>.0001:return false
	var player_factor:float=float(raw.player.size)*w.BASE_SCALE/1.05
	var player_shape:CapsuleShape3D=native.collider_for(w.canonical_luna).shape
	if absf(native.size_goal-float(raw.player.size_goal))>.001 or absf(native.size_velocity-float(raw.player.size_velocity))>.001 or absf(player_shape.radius-.21*player_factor)>.001 or absf(player_shape.height-1.42*player_factor)>.001:return false
	if native.max_health!=float(raw.player.get("max_health",100.)) or g.hud.hud.zoom_steps!=int(raw.player.get("map_zoom",0)) or absf(g.mana-float(raw.player.mana))>.001 or absf(native.health-float(raw.player.health))>.001 or absf(g.stamina-float(raw.player.stamina))>.001 or w.canonical_luna.velocity.distance_to(read_vec(raw.player.velocity))>.005 or g.wands.retained_body!=raw.wand_retained:return false
	if _canon(g.wands.modes)!=_canon(raw.wand_modes) or _canon(g.wands.upgrade_witness)!=_canon(raw.get("wand_upgrade",{})) or _canon(g.wands.authority_snapshot())!=_canon(raw.get("wand_authority",{})):return false
	if _canon(g.wands.magic.snapshot({}))!=_canon(raw.wand) or _canon(g.cooldowns)!=_canon(raw.cooldowns) or absf(g.world_clock.day_minute-float(raw.clock.minute))>.001 or absf(g.world_clock.scale()-float(raw.clock.rate))>.001:return false
	if absf(g.reverse_pull_threshold-float(raw.get("reverse_pull_threshold",3.)))>.001:return false
	if (g.capsule.entity_id if is_instance_valid(g.capsule) else "")!=raw.capsule:return false
	for id:String in raw.fauna:
		var b:RigidBody3D=g.foxes[id];var s:Dictionary=raw.fauna[id]
		if not is_instance_valid(b) or b.entity_id!=id or b.record.id!=id:return false
		if id in plan.creating and not plan.modules.get("recovering",{}).has(id):
			if str(b.get_instance_id())==s.instance:return false
		elif str(b.get_instance_id())!=s.instance:return false
		if not _same_spawn_origin(b,s):return false
		if _canon(b.record.get_components())!=_canon(s.components) or _canon(b.record.get_stored_roles())!=_canon(s.roles) or _canon(b.record.get_tags())!=_canon(s.tags) or _canon(b.pursuit.snapshot())!=_canon(s.get("attack_cycle",{"phase":"","remaining":0.})):return false
		if b.species=="fox" and (b.model.body_variant!=int(s.model_style) or b.model.face_variant!=int(s.face_style)):return false
		if not is_equal_approx(b.time_pace,float(raw.clock.effective)*_tempo_factor(actual_statuses.rows,id)):return false
		if b.paint_color!=Color.html(s.color) or absf(b.remote_hue-float(s.hue))>.001 or absf(b.size_goal-float(s.goal))>.001 or absf(b.size_velocity-float(s.spring))>.001 or absf(wrapf(b.model.rotation.y-float(s.yaw),-PI,PI))>.01 or (b.sim_angular_velocity()).distance_to(read_vec(s.angular))>.02:return false
		var shape:CapsuleShape3D=b.shape_at(float(s.size))
		if absf(b.collider.shape.radius-shape.radius)>.001 or absf(b.collider.shape.height-shape.height)>.001:return false
		if not is_equal_approx(b.life_suspended_remaining,float(s.get("life_suspended",0.))):return false
		if b.global_position.distance_to(read_vec(s.position))>.003 or b.hp!=int(s.hp) or b.stored!=s.stored or absf(b.size_current-float(s.size))>.001 or b.sim_velocity().distance_to(read_vec(s.velocity))>.02 or _canon(_params(b))!=_canon(s.parameters) or b.collision_layer!=(0 if s.stored else 4):return false
	if not _pockets_match(plan.pockets):return false
	if not _same_keys(raw.artifacts,g.inventory.records):return false
	for id:String in plan.materialized:
		var r:Dictionary=g.inventory.records[id];var cache:Dictionary=plan.materialized[id]
		if not _lazy_carried_record(id,r,bool(cache.get("door_cache",false))) or r.body.get_rid()!=cache.rid or r.model.get_instance_id()!=cache.model or r.model.get_parent()!=r.body or r.model.visible:return false
	for id:String in raw.artifacts:
		var r:Dictionary=g.inventory.records[id];var s:Dictionary=raw.artifacts[id]
		if r.carried!=s.carried or r.body.global_position.distance_to(read_vec(s.position))>.003 or r.body.collision_layer!=(0 if s.carried else 4) or (StopMotion.linear(r.body,float(r.pace))).distance_to(read_vec(s.velocity))>.02:return false
	return true
func restore(immutable:Dictionary,portable_profile:=false,cross_address:=false)->bool:
	if portable_profile and not g.get_meta(&"profile_import_staging",false):
		last_rejection="profile_camera_not_staging";return false
	# Only the immutable history selector opts into cross-address.
	# Normal restore and staged portable profiles remain unchanged.
	var cross:bool=cross_address and not portable_profile and immutable.get("region")!=history.address(w.player.global_position)
	var plan:=_validate(immutable,portable_profile,cross,cross_address and not portable_profile)
	if plan.is_empty():return false
	var old_camera:Dictionary={}
	if cross:
		old_camera={"transform":w.camera.global_transform,"size":w.camera.size,"pan":w.camera_pan,"start":w.start_pos,"previous_region":g.camera_runtime.previous_region,"flash":g.camera_runtime.mode_flash,"reset":w.reset_count}
	# Capture and validate current rollback before any mutation. A refused
	# rollback means no mutation is attempted, even if target was valid.
	var rollback:=_validate(capture(portable_profile),portable_profile)
	if rollback.is_empty():last_rejection="rollback_preflight";return false
	var portal_presentation:Dictionary=PortalHistory.presentation(g.portals) if not portable_profile else {}
	var maple_presentation:Dictionary=MapleHistory.presentation(w) if not portable_profile else {}
	var luna_presentation:Dictionary=LunaMotion.presentation(w,w.canonical_luna) if not portable_profile else {}
	var selected_presentation:Dictionary=LunaMotion.presentation(w,w.player) if not portable_profile and w.player!=w.canonical_luna else {}
	var old_history_contact:int=w.canonical_luna_state.history_contact_pending
	var old_selected_contact:int=w.history_contact_pending
	var tx:=_prepare_structure(plan)
	if tx.is_empty():last_rejection="construction_preflight";return false
	var clone_tx:Dictionary={}
	if not portable_profile:
		clone_tx=CloneHistory.prepare(w,plan.clones)
		if clone_tx.is_empty():
			for b:Node in tx.created.values():b.free()
			last_rejection="clone_construction_preflight";return false
	var door_tx:Dictionary={}
	if not portable_profile:
		door_tx=DoorHistory.prepare(g.door_runtime,plan.doors)
		if door_tx.is_empty():
			for b:Node in tx.created.values():b.free()
			for b:Node in clone_tx.made.values():b.free()
			last_rejection="door_construction_preflight";return false
		# All geometry and construction plans have succeeded. Retire a
		# currently held model before the exact physical root gets its hinge.
		g._retire_held();g.held_name=""
		DoorHistory.install(g.door_runtime,plan.doors,door_tx)
		CloneHistory.install(w,plan.clones,clone_tx)
	_install_structure(plan,tx)
	if not portable_profile and not plan.controls.is_empty():
		CloneHistory.apply(w,plan.clones)
		var binding:=ControlProfile.prepare(w,plan.controls)
		plan.control_applied=ControlProfile.install_members(w,binding,false)
	var applied:bool=portable_profile or plan.controls.is_empty() or bool(plan.get("control_applied",false))
	if applied:
		_apply(plan)
		if not portable_profile and plan.controls.is_empty():CloneHistory.apply(w,plan.clones)
	if not applied or not _matches(plan):
		_rollback_structure(tx)
		if not portable_profile:
			CloneHistory.rollback(w,clone_tx)
			g._retire_held();g.held_name=""
			DoorHistory.rollback(g.door_runtime,door_tx)
		if not portable_profile and not rollback.controls.is_empty():
			CloneHistory.apply(w,rollback.clones)
			rollback.control_applied=ControlProfile.install_members(w,ControlProfile.prepare(w,rollback.controls),false)
		var rollback_bound:bool=portable_profile or rollback.controls.is_empty() or bool(rollback.get("control_applied",false))
		if rollback_bound:
			_apply(rollback)
			if not portable_profile and rollback.controls.is_empty():CloneHistory.apply(w,rollback.clones)
		if cross:
			w.camera.global_transform=old_camera.transform;w.camera.size=old_camera.size;w.camera_pan=old_camera.pan;w.start_pos=old_camera.start
			g.camera_runtime.previous_region=old_camera.previous_region;g.camera_runtime.mode_flash=old_camera.flash;w.reset_count=int(old_camera.reset)
		if not portable_profile and rollback_bound:
			PortalHistory.restore_presentation(g.portals,portal_presentation)
			MapleHistory.restore_presentation(w,maple_presentation)
			LunaMotion.apply(w,luna_presentation,w.canonical_luna);w.canonical_luna_state.history_contact_pending=old_history_contact
			if not selected_presentation.is_empty():LunaMotion.apply(w,selected_presentation,w.player);w.history_contact_pending=old_selected_contact
		last_rejection="postcondition_rollback" if rollback_bound and _matches(rollback) else "rollback_integrity"
		return false
	_finish_structure(tx)
	if not plan.modules.is_empty() and plan.modules.consume_death:g.module_bank.finish_catalog_death()
	if not plan.pockets.lifetime.is_empty():PocketHistory.finish(plan.pockets.lifetime)
	if not portable_profile:
		CloneHistory.finish(w,clone_tx)
		DoorHistory.finish(door_tx)
	if cross:w.reset_count+=1
	return true
