extends SceneTree
# The no-op fast path must be invalidated by live fields, not time, visibility,
# location, or a stale list of active effects. This fixture uses the real F6
# Session, actual color recipe pigment, physics, and save/restore.
const Session=preload("res://scenes/meadows/meadow_session.tscn")
const Clock=preload("res://scripts/meadows/meadow_body_effect_clock.gd")
const Colors=preload("res://scripts/meadows/meadow_color_states.gd")
const Profile=preload("res://scripts/meadows/meadow_profile.gd")
const Travel=preload("res://scripts/meadows/meadow_travel.gd")
const Body=preload("res://scripts/skeleton/entity_body_2d.gd")
var w:Node
var hz:=60
func _initialize():call_deferred("_test")
func frames(seconds:float):
 for i in ceili(seconds*hz):await physics_frame
 await process_frame
func check_guards(b:Body):
 # Verify every potion clock can wake a previously idle food or drink;
 # set/restore the probes synchronously, never persist unsupported leases.
 for key in ["energy_remaining","sink_remaining","root_remaining","magnet_remaining","angel_remaining","alchemy_regen_remaining","consumable_flight_remaining","jet_remaining","glide_remaining","stone_remaining","titan_remaining","life_suspended_remaining","tempo_remaining","consumable_glow_remaining"]:
  assert(float(b.get(key))==0.0,key)
  b.set(key,.25)
  assert(not Clock.idle_body(w,b),key)
  b.set(key,0.)
 for key in ["thermal_state","electric_charge","alchemy_disposition"]:
  b.set(key,{"probe":true})
  assert(not Clock.idle_body(w,b),key)
  b.set(key,{})
 b.ghost_phased=true
 assert(not Clock.idle_body(w,b))
 b.ghost_phased=false
 b.potion_size_mode="GROW"
 assert(not Clock.idle_body(w,b))
 b.potion_size_mode=""
 for key in [Clock.Ashes.VISUAL,Clock.Ashes.SPENT,Clock.Regeneration.PHASE,Colors.META]:
  b.set_meta(key,{} if key==Colors.META else .25)
  assert(not Clock.idle_body(w,b),str(key))
  b.remove_meta(key)
 assert(Clock.idle_body(w,b))
func _test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz
 root.size=Vector2i(1280,800) if OS.get_environment("LUNA_MODULE_VIEWPORT")=="1280" else Vector2i(1024,640)
 var host:=Session.instantiate()
 host.profile_path="user://idle_consumable_%d.json"%OS.get_process_id()
 host.display_path=host.profile_path+".cfg"
 root.add_child(host);current_scene=host
 await frames(.25);w=host.world
 w._fox.set_parameter("ai_enabled",false)
 var donut:Body=w.create_meadow_consumable("QA_CLOCK_DONUT","DONUT",Vector2(650,485),0.)
 var drink:Body=w.create_meadow_consumable("QA_CLOCK_DRINK","ALC-R12",Vector2(725,480),0.)
 assert(is_instance_valid(donut) and is_instance_valid(drink))
 await frames(.15)
 assert(not Clock.idle_consumable(w,w.actor))
 var fox:Body=w._fox
 assert(Clock.idle_body(w,fox) and Clock.idle_body(w,w.actor))
 check_guards(fox)
 check_guards(w.actor)
 # Every representation of a newly granted passive regeneration module
 # wakes the clock immediately; no edit, transfer or stamp needs to notify it.
 var original:=fox.record.get_component("ABILITY_SET")
 var had_component:=fox.record.has_component("ABILITY_SET")
 for modules in [{"ids":["REGENERATION"]},{"instances":{"QA_IDLE_REGEN":{"ability_id":"REGENERATION","enabled":true,"protected":false}}}]:
  assert(fox.record.set_component("ABILITY_SET",modules))
  assert(not Clock.idle_body(w,fox))
 if had_component:assert(fox.record.set_component("ABILITY_SET",original))
 else:fox.record.remove_component("ABILITY_SET")
 assert(Clock.idle_body(w,fox))
 fox.temporary_ability="REGENERATION"
 assert(not Clock.idle_body(w,fox))
 fox.temporary_ability=""
 assert(Clock.idle_body(w,fox))
 for b:Body in [donut,drink]:
  assert(Clock.idle_body(w,b))
  check_guards(b)
 # An ordinary item still moves under real impulses even though there
 # is no body-effect clock work. No region/screen or motion is disabled.
 var pos:=donut.position
 assert(donut.apply_impulse(Vector2(130.,0.)*donut._total_mass()))
 await frames(.22)
 assert(donut.position.distance_to(pos)>3. and Clock.idle_consumable(w,donut))
 # A recipe edit in place must wake the pigment clock immediately.
 donut.food_effects=[{"id":"RAINBOW","value":2}]
 assert(not Clock.idle_consumable(w,donut))
 await frames(.35)
 var current:=Colors.state(donut)
 assert(current.has("item_phase"))
 var p:float=current.item_phase
 var art:Sprite2D=w._visual_for_target(donut.entity_id)
 assert(art.material.get_shader_parameter("temporary_pigment_enabled"))
 await frames(.25)
 assert(not is_equal_approx(Colors.state(donut).item_phase,p))
 donut.food_effects=[]
 assert(not Clock.idle_consumable(w,donut)) # pending cleanup stays awake
 await frames(.06)
 assert(Colors.state(donut).is_empty() and not art.material.get_shader_parameter("temporary_pigment_enabled") and Clock.idle_consumable(w,donut))
 # Clock-bearing effects do not sleep even on an ordinary item.
 drink.consumable_glow_remaining=.6
 drink.tempo_fast=true;drink.tempo_remaining=.6
 assert(not Clock.idle_consumable(w,drink))
 await frames(.15)
 assert(drink.tempo_remaining>0. and drink.tempo_remaining<.6 and drink.consumable_glow_remaining<.6)
 var old:float=drink.tempo_remaining
 assert(w.world_clock.set_pace_scale(0.))
 await frames(.15)
 assert(is_equal_approx(drink.tempo_remaining,old))
 assert(w.world_clock.set_pace_scale(1.))
 await frames(.8)
 assert(drink.tempo_remaining==0. and drink.consumable_glow_remaining==0. and Clock.idle_consumable(w,drink))
 # Ordinary disk-format snapshot restores the live recipe phase and later
 # clears it, with no remembered fast-path bit to go stale after load.
 donut.food_effects=[{"id":"RAINBOW","value":2}]
 await frames(.12)
 var saved:=Profile.make(w)
 assert(w.restore_meadow_profile(saved))
 donut=w.entities.get_entity("QA_CLOCK_DONUT");drink=w.entities.get_entity("QA_CLOCK_DRINK")
 await frames(.08)
 assert(Colors.state(donut).has("item_phase") and not Clock.idle_consumable(w,donut) and Clock.idle_consumable(w,drink))
 donut.food_effects=[]
 await frames(.05)
 assert(Colors.state(donut).is_empty() and Clock.idle_consumable(w,donut))
 print("PASS idle consumables: real impulses, all clock guards, newly edited rainbow and cleanup, tempo, STOP, actual restore ",hz," ",root.size)
 quit()
