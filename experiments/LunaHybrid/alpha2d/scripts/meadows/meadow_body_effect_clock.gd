extends RefCounted
## The F6 world owns body effects even when no wand is equipped, including
## actors and untracked creatures. Exactly one personal/world-clock tick.
const Body=preload("res://alpha2d/scripts/skeleton/entity_body_2d.gd")
const Colors=preload("res://alpha2d/scripts/meadows/meadow_color_states.gd")
const Thermal=preload("res://alpha2d/scripts/skeleton/thermal_reactions_2d.gd")

const Ashes=preload("res://alpha2d/scripts/meadows/meadow_from_ashes.gd")
const Regeneration=preload("res://alpha2d/scripts/meadows/meadow_regeneration.gd")

# A proven no-op pass, not a sleep/visibility rule. Re-read live state
# every native tick: a new potion, temperature, charge, rainbow recipe or
# restored metadata immediately re-enters the usual path. Regeneration is
# the only body-clock effect that can start via a module without a timer or
# metadata, so its live token/instance/temporary grant is the final guard.
# Food/drink cannot be compatible regeneration recipients.
static func idle_consumable(world:Node,body:Body)->bool:
	return body.record.category in ["food","drink"] and idle_body(world,body)

static func idle_body(world:Node,body:Body)->bool:
	return body.thermal_state.is_empty() and body.electric_charge.is_empty() \
		and body.life_suspended_remaining<=0. and body.tempo_remaining==0. and body.consumable_glow_remaining==0. \
		and body.energy_remaining==0. and body.sink_remaining<=0. and not body.ghost_phased \
		and body.root_remaining==0. and body.magnet_remaining==0. and body.angel_remaining==0. \
		and body.alchemy_regen_remaining<=0. and body.consumable_flight_remaining==0. and body.jet_remaining==0. \
		and body.glide_remaining==0. and body.stone_remaining==0. and body.alchemy_disposition.is_empty() \
		and body.titan_remaining<=0. and body.potion_size_mode.is_empty() \
		and not Colors.needs_tick(body) and not body.has_meta(Ashes.VISUAL) and not body.has_meta(Ashes.SPENT) \
		and not body.has_meta(Regeneration.PHASE) and not world.module_runtime.self_duplicate.groups.has(body.entity_id) \
		and (body.record.category in ["food","drink"] or (body.temporary_ability!=Regeneration.ABILITY and not body.record.has_enabled_ability_instance(Regeneration.ABILITY) and not body.record.lists_ability(Regeneration.ABILITY)))


static func tick(world:Node,dt:float)->void:
	if not world.pause_world.mode.is_empty():return
	var world_delta:float=world.world_clock.sim_delta(dt)
	var luna_delta:float=world.world_clock.luna_delta(dt)
	for candidate:Node in world.entities.live_entities_in_order():
		var body:=candidate as Body
		if not is_instance_valid(body) or body.stowed or body.magic_stasis_remaining>0.0 or body.has_meta(&"temporal_discrete"):continue
		if idle_body(world,body):continue
		var clock:float=luna_delta if body==world.actor else world_delta
		var elapsed:=clock*body.local_time_scale()
		if elapsed<=0.0:continue
		if not body.thermal_state.is_empty():
			var player_damage:Callable=world.player_life.damage if body==world.actor else Callable()
			Thermal.tick_body(body,elapsed,true,player_damage)
		if not body.electric_charge.is_empty():world.fire.electric.tick_body(body,elapsed)
		if body.life_suspended_remaining>0.0:body.tick_life_suspension(elapsed)
		body.tick_body_potions(elapsed,true)
		Colors.tick(world,body,elapsed)
		if body.tempo_remaining!=0.0:body.tick_tempo(clock)
		if body.consumable_glow_remaining!=0.0:body.consumable_glow_remaining=maxf(0.0,body.consumable_glow_remaining-elapsed)
		world.module_runtime.ashes.tick_body(body,elapsed)
		world.module_runtime.regeneration.tick_body(body,elapsed)
		world.module_runtime.self_duplicate.tick_body(body,elapsed)
