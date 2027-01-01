extends "res://qa/world_restore_consumed_pockets_3d.gd"
const Recipe=preload("res://mechanics/alchemy_recipes_3d.gd")
var a:Node
func _checkpoint()->Dictionary:
 await _quiet()
 var h:Node=g.world_history
 var prior:float=h.now
 for i in hz*4:
  await frames(1)
  var selected:Dictionary=h.checkpoint(.1)
  if not selected.is_empty() and selected.stamp>=prior and selected.state.core_restore_ready and selected.state.core.has("temporal_pockets"):return selected
 assert(false,"no genuine subsequent quiet world record: "+h.restore_core.last_rejection)
 return {}
func _brew(rune_id:String,shot_name:String)->Dictionary:
 await _quiet();motion(Vector2(900.,200.));g.select_tool("mia-lab");await frames(3);tap(KEY_E);await process_frame
 assert(a.active() and paused)
 var chosen:=false
 for b in a.panel._runes:
  if b.rune_id==rune_id:click(b.get_global_rect().get_center());await process_frame;chosen=true;break
 assert(chosen and not a.panel._brew.disabled);await screenshot(shot_name)
 var count:int=p.records.size();click(a.panel._brew.get_global_rect().get_center());await process_frame;assert(a.panel._mixing)
 await create_timer(.76,true).timeout;await process_frame
 assert(not a.active() and not paused and p.records.size()==count+1 and p.selected())
 var r:Dictionary=p.active_record();assert(r.portions==1 and r.effects==Recipe.effects(Recipe.resolve([rune_id])))
 return r
func test():
 hz=30 if OS.get_environment("LUNA_MODULE_FPS")=="30" else 60
 Engine.physics_ticks_per_second=hz;root.size=Vector2i(1280,720);proof=OS.get_environment("LUNA_BREW_HISTORY_PROOF");shell=OS.get_environment("LUNA_PROFILE_SHELL")=="1"
 await _fresh();a=g.alchemy;var h:Node=g.world_history
 var j:=0
 for b:RigidBody3D in g.foxes.values():await move_fox(b,Stage.ground_point(Vector2(400.+j*62.,565.)));j+=1
 await _ground(Stage.ground_point(Vector2(640.,455.)))
 g.select_tool("mia-lab");await frames(hz);g.health=40.
 var before:=await _checkpoint();var seed:String=str(a.rng.state)
 assert(a.serial==0 and a.learned.is_empty())
 var first:=await _brew("Eterna","01-real-lab-healing-recipe");var native:=PocketHistory.identity(p,first)
 assert(first.id=="BREWED_VIAL_1" and a.serial==1 and a.recipe_brewed("ALC-R12"));await screenshot("02-first-actual-brew-pocket")
 var after_first:=await _checkpoint()
 await _use(first.id);assert(p.retired.has(first.id) and g.health>=65. and p.consumed==1);_same_native(first,native)
 var after_use:=await _checkpoint();await screenshot("03-first-dose-consumed")
 var second:=await _brew("Anemo","04-real-lab-second-recipe");var native2:=PocketHistory.identity(p,second)
 assert(second.id=="BREWED_VIAL_2" and a.serial==2 and a.recipe_brewed("ALC-R04"));await screenshot("05-second-actual-brew-pocket")
 var after_second:=await _checkpoint();assert(after_second.state.core.extensions.alchemy.serial==2);var old_branch:int=h.branch;var seconds:float=g.world_clock.world_seconds
 assert(not h.restore_core.restore(before.state.core,false,true));assert(a.serial==2 and p.owns(second.id))
 for row:Dictionary in h._records:
  if row.stamp!=before.stamp:continue
  var mark:Variant=row.witnesses["POCKET_LIFETIME"];row.witnesses["POCKET_LIFETIME"]=["forged"]
  assert(not h.restore_checkpoint(before) and h.last_restore_rejection=="pocket_witness");row.witnesses["POCKET_LIFETIME"]=mark;break
 var old_core:RefCounted=h.restore_core;var fault:=FaultCore.new();fault.setup(h);h.restore_core=fault
 var old_pockets:=PocketHistory.capture(p)
 assert(not h.restore_checkpoint(before) and h.last_restore_rejection=="postcondition_rollback",h.last_restore_rejection)
 assert(PocketHistory._canon(old_pockets)==PocketHistory._canon(PocketHistory.capture(p)) and h.branch==old_branch and absf(g.world_clock.world_seconds-seconds)<.0001 and a.serial==2 and a.recipe_brewed("ALC-R04"))
 _same_native(first,native);_same_native(second,native2);h.restore_core=old_core
 await frames(3);await _quiet()
 after_use.state.core.extensions.alchemy.serial=99
 assert(h.restore_checkpoint(after_use),h.last_restore_rejection)
 assert(a.serial==1 and a.recipe_brewed("ALC-R12") and not a.recipe_brewed("ALC-R04") and not p.owns(second.id) and not p.retired.has(second.id) and p.retired.has(first.id))
 _same_native(first,native);await frames(3);assert(not is_instance_valid(second.body));await screenshot("06-restored-one-learned-recipe")
 after_first.branch=h.branch;await _quiet();assert(h.restore_checkpoint(after_first),h.last_restore_rejection)
 assert(p.owns(first.id) and first.portions==1 and p.consumed==0 and g.health==40. and a.serial==1);_same_native(first,native)
 await frames(3);await screenshot("07-restored-same-native-first-vial")
 var repeat:=await _brew("Pyro","08-real-lab-rebrew-after-branch");var native3:=PocketHistory.identity(p,repeat)
 assert(repeat.id=="BREWED_VIAL_2" and native3!=native2 and a.recipe_brewed("ALC-R03") and not a.recipe_brewed("ALC-R04"));await screenshot("09-fresh-second-vial-new-branch")
 await _quiet();before.branch=h.branch;assert(h.restore_checkpoint(before),h.last_restore_rejection)
 assert(a.serial==0 and a.learned.is_empty() and str(a.rng.state)==seed and p.consumed==0 and g.health==40. and not p.owns(first.id) and not p.owns(repeat.id))
 await frames(3);assert(not is_instance_valid(first.body) and not is_instance_valid(repeat.body));await screenshot("10-pre-brew-world-restored")
 var again:=await _brew("Eterna","11-real-lab-after-full-rewind");assert(again.id=="BREWED_VIAL_1" and PocketHistory.identity(p,again)!=native and a.serial==1)
 await screenshot("12-fresh-first-vial")
 # Actual Tempo dose advances RNG; restore the real random stream.
 var tempo:=await _brew("Tempo","13-real-tempo-brew");var tempo_id:=PocketHistory.identity(p,tempo)
 var before_tempo:=await _checkpoint();var rng_before:String=str(a.rng.state)
 await _use(tempo.id);assert(p.retired.has(tempo.id) and str(a.rng.state)!=rng_before)
 var tempo_state:=await _checkpoint();var actual_rng:String=str(a.rng.state)
 assert(tempo_state.state.core.extensions.alchemy.rng==actual_rng)
 var factor:float=h.restore_core._status_capture().rows["@LUNA"].tempo.factor
 assert(factor in [a.LOCAL_SLOW,a.LOCAL_FAST]);await screenshot("14-real-tempo-outcome")
 assert(h.restore_checkpoint(before_tempo),h.last_restore_rejection)
 assert(str(a.rng.state)==rng_before and p.owns(tempo.id));_same_native(tempo,tempo_id)
 await frames(3);await _use(tempo.id)
 assert(str(a.rng.state)==actual_rng and h.restore_core._status_capture().rows["@LUNA"].tempo.factor==factor)
 await screenshot("15-repeat-same-tempo-outcome")
 # Mere logical ID is not a genuine lab birth: reject arbitrary factory.
 await _quiet();var choice:=await _checkpoint()
 assert(p.create_consumable("BREWED_VIAL_3","drink",Recipe.effects("ALC-R12"),p.first_free_slot()))
 await _quiet();assert(not h.restore_checkpoint(choice) and h.last_restore_rejection=="unsupported_pocket_change")
 assert(p.owns("BREWED_VIAL_3") and a.serial==2)
 if shell:DirAccess.remove_absolute(ProjectSettings.globalize_path(host.preferences_path))
 print("PASS immutable laboratory birth, normal E brew/UI and use, exact native body/RID/model custody, recipe serial/RNG, repeat branch and rollback, raw refusal ",hz," shell=",shell)
 quit()
